import FORMACore
import Foundation
import XCTest
import os

@testable import FORMA

private struct OfflineAccount: WorkspaceTransport {
  func fetch() async throws -> RemoteWorkspace { throw WorkspaceTransportError.offline }
  func put(_ request: WorkspacePut) async throws -> RemoteWorkspace {
    throw WorkspaceTransportError.offline
  }
}

private struct ConflictedAccount: WorkspaceTransport {
  let latest: RemoteWorkspace
  func fetch() async throws -> RemoteWorkspace { latest }
  func put(_ request: WorkspacePut) async throws -> RemoteWorkspace {
    throw WorkspaceTransportError.staleRevision(latest: latest)
  }
}

/// Every request stays inside URLProtocol. Synthetic cookies and .test hosts
/// make these races repeatable without contacting a FORMA service.
private final class HeldAccountRequest: URLProtocol, @unchecked Sendable {
  struct State {
    var pending: HeldAccountRequest?
    var requests: [URLRequest] = []
    var started: XCTestExpectation?
    var immediate = false
    var response: (@Sendable (URLRequest) -> (body: String, cookie: String?))?
    /// A request this answers with an error never gets a reply (a lost answer).
    var failure: (@Sendable (URLRequest) -> URLError?)?
    /// The HTTP status of a `response` answer; 200 when unset.
    var status: (@Sendable (URLRequest) -> Int)?
  }

  static let state = OSAllocatedUnfairLock(initialState: State())

  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

  override func startLoading() {
    let (started, immediate, response, failure, status) = Self.state.withLock { state in
      state.pending = self
      state.requests.append(request)
      return (state.started, state.immediate, state.response, state.failure, state.status)
    }
    started?.fulfill()
    if let error = failure?(request) {
      client?.urlProtocol(self, didFailWithError: error)
    } else if let response {
      let reply = response(request)
      complete(body: reply.body, cookie: reply.cookie, status: status?(request) ?? 200)
    } else if immediate {
      complete(body: "null")
    }
  }

  override func stopLoading() {}

  func complete(body: String, cookie: String? = nil, status: Int = 200) {
    guard let url = request.url,
      let response = HTTPURLResponse(
        url: url, statusCode: status, httpVersion: nil,
        headerFields: cookie.map { ["Set-Cookie": $0] })
    else {
      client?.urlProtocol(self, didFailWithError: URLError(.badURL))
      return
    }
    client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    client?.urlProtocol(self, didLoad: Data(body.utf8))
    client?.urlProtocolDidFinishLoading(self)
  }

  /// The held request never gets its answer.
  func fail(_ error: URLError) {
    client?.urlProtocol(self, didFailWithError: error)
  }
}

@MainActor
final class AccountLifecycleTests: XCTestCase {
  private let origin = URL(string: "https://account.example.test")!
  private let first = AccountProfile(id: "mem_first", name: "First", email: "first@example.test")
  private let second = AccountProfile(
    id: "mem_second", name: "Second", email: "second@example.test")

  override func setUp() {
    super.setUp()
    HeldAccountRequest.state.withLock { $0 = .init() }
  }

  private func environment() async -> AccountEnvironment {
    let jar = CookieJar(vault: MemorySessionVault(), installMarker: nil)
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [HeldAccountRequest.self]
    let session = URLSession(configuration: configuration)
    addTeardownBlock { session.invalidateAndCancel() }
    let client = AccountClient(origin: origin, jar: jar, session: session)
    await client.adopt(first)
    return AccountEnvironment(
      client: client, jar: jar,
      storage: AccountStorage(root: FileManager.default.temporaryDirectory, origin: origin),
      restored: first)
  }

  private func holdNextRequest() -> XCTestExpectation {
    let started = expectation(description: "The request reached the synthetic server")
    HeldAccountRequest.state.withLock { $0.started = started }
    return started
  }

  private func release(body: String, cookie: String? = nil) throws {
    let pending = try XCTUnwrap(HeldAccountRequest.state.withLock { $0.pending })
    pending.complete(body: body, cookie: cookie)
  }

  private func setCookie(_ cookie: String, in jar: CookieJar) async throws {
    let response = try XCTUnwrap(
      HTTPURLResponse(
        url: origin, statusCode: 200, httpVersion: nil, headerFields: ["Set-Cookie": cookie]))
    await jar.absorb(response)
  }

  private func sessionBody(name: String = "First updated") -> String {
    """
    {"user":{"id":"mem_first","name":"\(name)","email":"first@example.test","emailVerified":true}}
    """
  }

  func testLateResponseCannotRestoreCookiesAfterSignOut() async throws {
    let environment = await environment()
    try await setCookie("forma.session_token=first; Path=/; Secure", in: environment.jar)
    let started = holdNextRequest()
    let request = Task { try await environment.client.getSession() }
    await fulfillment(of: [started], timeout: 5)

    await environment.client.endLocalSession()
    try release(body: sessionBody(), cookie: "forma.session_token=late; Path=/; Secure")

    if case .success = await request.result {
      XCTFail("A response from the ended session must be cancelled")
    }
    let header = await environment.jar.header()
    XCTAssertNil(header)
  }

  func testLateResponseCannotReplaceTheNextMembersCookie() async throws {
    let environment = await environment()
    let started = holdNextRequest()
    let request = Task { try await environment.client.getSession() }
    await fulfillment(of: [started], timeout: 5)

    await environment.client.endLocalSession()
    await environment.client.adopt(second)
    try await setCookie("forma.session_token=second; Path=/; Secure", in: environment.jar)
    try release(body: sessionBody(), cookie: "forma.session_token=first; Path=/; Secure")

    _ = await request.result
    let header = await environment.jar.header()
    XCTAssertEqual(header, "forma.session_token=second")
    let member = await environment.client.currentMember()
    XCTAssertEqual(member, second.id)
  }

  func testTransportFromPreviousMemberCannotSendUsingTheNewSession() async throws {
    let environment = await environment()
    await environment.client.endLocalSession()
    await environment.client.adopt(second)
    HeldAccountRequest.state.withLock { $0.immediate = true }

    do {
      _ = try await environment.client.workspace(AccountWire.fetchWorkspace, member: first.id)
      XCTFail("The previous member's transport should be cancelled")
    } catch is CancellationError {
      // Refused before creating a network request.
    } catch {
      XCTFail("Expected cancellation, got \(error)")
    }
    let count = HeldAccountRequest.state.withLock { $0.requests.count }
    XCTAssertEqual(count, 0)
  }

  func testLateSessionRefreshCannotSignInAgainAfterSignOut() async throws {
    let environment = await environment()
    let account = AccountModel()
    account.attach(environment)
    let started = holdNextRequest()
    let refresh = Task { await account.refreshSession() }
    await fulfillment(of: [started], timeout: 5)

    await account.sessionEnded(.sessionEnded)
    try release(body: sessionBody())
    await refresh.value

    XCTAssertEqual(account.phase, .signedOut)
    let profile = await environment.jar.profile
    XCTAssertNil(profile)
  }

  func testDifferentAccountOriginsCannotReadEachOthersSavedSession() throws {
    let root = FileManager.default.temporaryDirectory
    let firstOrigin = try XCTUnwrap(URL(string: "https://first-\(UUID().uuidString).example.test"))
    let otherOrigin = try XCTUnwrap(URL(string: "https://second-\(UUID().uuidString).example.test"))
    let firstStorage = AccountStorage(root: root, origin: firstOrigin)
    let secondStorage = AccountStorage(root: root, origin: otherOrigin)
    let firstVault = KeychainSessionVault(account: firstStorage.keychainAccount)
    let secondVault = KeychainSessionVault(account: secondStorage.keychainAccount)
    defer {
      firstVault.erase()
      secondVault.erase()
    }
    let session = StoredAccountSession(cookies: FormaCookieJar(), profile: first)

    XCTAssertTrue(firstVault.save(session))
    XCTAssertEqual(firstVault.load(), session)
    XCTAssertNil(secondVault.load())
    XCTAssertNotEqual(firstStorage.directory, secondStorage.directory)
  }

  func testStagingCredentialsCannotBeSentToProductionOrAnotherHost() throws {
    let environment = [
      "FORMA_STAGING_ACCESS_ID": "fixture-identifier",
      "FORMA_STAGING_ACCESS_SECRET": "fixture-value",
    ]
    let staging = try XCTUnwrap(URL(string: "https://forma-staging.raoufabedini.dev"))
    let production = try XCTUnwrap(URL(string: "https://forma.raoufabedini.dev"))
    XCTAssertEqual(
      AccountConfiguration.stagingHeaders(for: staging, environment: environment).count, 2)
    XCTAssertTrue(
      AccountConfiguration.stagingHeaders(for: production, environment: environment).isEmpty)
    XCTAssertTrue(
      AccountConfiguration.stagingHeaders(for: origin, environment: environment).isEmpty)
    XCTAssertTrue(AccountConfiguration.stagingHeaders(for: staging, environment: [:]).isEmpty)
  }

  func testAnEditQueuedForThePreviousStoreCannotChangeTheNextMembersTraining() async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let store = try WorkspaceStore(
      url: directory.appendingPathComponent("training.sqlite"), catalog: [])
    let model = AppModel()
    model.workspace = try await store.load(
      seed: Workspace(profile: Profile(name: "Original", goal: 4)))
    model.store = store
    await model.mutationGate.acquire()
    let queued = Task { await model.commit { $0.profile.name = "An old screen's edit" } }
    for _ in 0..<1_000 {
      if model.pendingMutations > 0 { break }
      await Task.yield()
    }
    XCTAssertEqual(model.pendingMutations, 1)
    model.activeMember = "mem_second"
    model.mutationGate.release()

    let saved = await queued.value
    XCTAssertFalse(saved)
    let name = try await store.load(seed: Workspace()).profile.name
    XCTAssertEqual(name, "Original")
  }

  func testSignOutChecksDurableUnsentChangesEvenWhenTheStatusLabelStillSaysSaved() async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let store = try WorkspaceStore(
      url: directory.appendingPathComponent("training.sqlite"), catalog: [])
    let seed = Workspace(profile: Profile(name: "Account", goal: 4))
    _ = try await store.load(seed: seed)
    _ = try await store.replaceWorkspace(with: seed, serverRevision: 3)
    var local = try await store.load(seed: seed)
    local.profile.name = "Not uploaded yet"
    _ = try await store.save(local, expectedRevision: local.revision, markingDirty: true)
    let model = AppModel()
    model.sync = AccountSync(store: store, transport: OfflineAccount())
    model.syncStatus = .idle

    let settled = await model.settleBeforeSignOut()
    XCTAssertFalse(settled)
    let metadata = try await store.syncMetadata()
    XCTAssertTrue(metadata.dirty || metadata.pending != nil)
    await model.sync?.stop()
  }

  func testSignInDownloadsTheAccountUploadsEditsAndSignOutRestoresGuestTraining() async throws {
    let base = await environment()
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let storage = AccountStorage(root: directory, origin: origin)
    try FileManager.default.createDirectory(
      at: storage.directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let environment = AccountEnvironment(
      client: base.client, jar: base.jar, storage: storage, restored: nil)
    let cloud = Workspace(profile: Profile(name: "Cloud training", goal: 3))
    let cloudJSON = try XCTUnwrap(String(data: JSONEncoder().encode(cloud), encoding: .utf8))
    let profileJSON = sessionBody()
    HeldAccountRequest.state.withLock { state in
      state.response = { request in
        switch request.url?.path {
        case "/api/auth/sign-in/email":
          return ("{}", "forma.session_token=synthetic; Path=/; Secure")
        case "/api/auth/get-session": return (profileJSON, nil)
        case "/api/workspace":
          return (
            "{\"data\":\(cloudJSON),\"revision\":\(request.httpMethod == "PUT" ? 4 : 3)}", nil
          )
        default: return ("{}", nil)
        }
      }
    }
    let guest = try WorkspaceStore(
      url: directory.appendingPathComponent("guest.sqlite"), catalog: [])
    let seed = Workspace(profile: Profile(name: "Guest training", goal: 5))
    let model = AppModel()
    model.guestStore = guest
    model.store = guest
    model.workspace = try await guest.load(seed: seed)
    model.seedWorkspace = seed
    model.dataDirectory = directory
    model.accountEnvironment = environment
    model.account.attach(environment)

    try await model.account.signIn(email: "first@example.test", password: "synthetic passphrase")
    await model.syncNow()
    XCTAssertEqual(model.activeMember, first.id)
    XCTAssertEqual(model.workspace?.profile.name, "Cloud training")
    XCTAssertNil(model.accountGate)

    let committed = await model.commit { $0.profile.name = "Training edited on phone" }
    XCTAssertTrue(committed)
    await model.syncNow()
    let requests = HeldAccountRequest.state.withLock { $0.requests }
    let upload = try XCTUnwrap(requests.first { $0.httpMethod == "PUT" })
    XCTAssertEqual(upload.value(forHTTPHeaderField: "Cookie"), "forma.session_token=synthetic")
    XCTAssertEqual(upload.value(forHTTPHeaderField: "X-Forma-Member"), first.id)
    XCTAssertEqual(upload.value(forHTTPHeaderField: "X-Forma-Client"), "ios")
    XCTAssertNil(upload.value(forHTTPHeaderField: "Origin"))
    XCTAssertNil(upload.value(forHTTPHeaderField: "Referer"))

    try await model.account.signOut()
    XCTAssertEqual(model.account.phase, .signedOut)
    XCTAssertNil(model.activeMember)
    XCTAssertEqual(model.workspace?.profile.name, "Guest training")
    let unchangedGuest = try await guest.load(seed: seed)
    XCTAssertEqual(unchangedGuest.profile, seed.profile)
  }

  // MARK: Forced sign-out, saved copies and pending deletion

  func testForcedSignOutRaisesAnAnnouncedInterruptionThatNamesTheCause() async throws {
    let environment = await environment()
    let account = AccountModel()
    account.attach(environment)
    XCTAssertNil(account.interruption)

    await account.sessionEnded(.sessionEnded)

    let interruption = try XCTUnwrap(account.interruption)
    XCTAssertEqual(interruption.title, "You’ve been signed out")
    XCTAssertTrue(interruption.message.contains("30 days"))
    XCTAssertTrue(interruption.message.contains("still saved on this iPhone"))
    account.signInFromInterruption()
    XCTAssertNil(account.interruption)
    XCTAssertEqual(account.requestedAuth, .signIn)
  }

  func testInterruptionSaysWhatHappenedToAnOpenWorkout() {
    let ended = AccountInterruption.make(
      id: 1, reason: .sessionEnded, hadWorkout: true, removedCopy: false)
    XCTAssertTrue(ended.message.contains("workout in progress is saved on this iPhone"))
    let changed = AccountInterruption.make(
      id: 2, reason: .accountChanged, hadWorkout: false, removedCopy: false)
    XCTAssertTrue(changed.message.contains("no longer matched your account"))
    let deleted = AccountInterruption.make(
      id: 3, reason: .accountDeleted, hadWorkout: true, removedCopy: true)
    XCTAssertTrue(deleted.message.contains("removed from this iPhone"))
    XCTAssertTrue(deleted.message.contains("workout you had open"))
    let kept = AccountInterruption.make(
      id: 4, reason: .accountDeleted, hadWorkout: false, removedCopy: false)
    XCTAssertTrue(kept.message.contains("still has a saved copy"))
  }

  func testDeletionRequestsAreRememberedPerMemberAndExpire() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let now = Date()

    XCTAssertNil(AccountDeletionLedger.requestedAt(member: "a", in: directory, now: now))
    AccountDeletionLedger.record(member: "a", in: directory, now: now)
    XCTAssertNotNil(AccountDeletionLedger.requestedAt(member: "a", in: directory, now: now))
    XCTAssertNil(AccountDeletionLedger.requestedAt(member: "b", in: directory, now: now))
    XCTAssertNil(
      AccountDeletionLedger.requestedAt(
        member: "a", in: directory, now: now.addingTimeInterval(AccountDeletionLedger.window + 1)))
    AccountDeletionLedger.clear(member: "a", in: directory)
    XCTAssertNil(AccountDeletionLedger.requestedAt(member: "a", in: directory, now: now))
    XCTAssertFalse(
      FileManager.default.fileExists(
        atPath: directory.appendingPathComponent(AccountDeletionLedger.filename).path))
  }

  private func deletionEnvironment() async throws -> (AccountEnvironment, AccountStorage, URL) {
    let base = await environment()
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let storage = AccountStorage(root: directory, origin: origin)
    try FileManager.default.createDirectory(
      at: storage.directory, withIntermediateDirectories: true)
    try await setCookie("forma.session_token=first; Path=/; Secure", in: base.jar)
    return (
      AccountEnvironment(client: base.client, jar: base.jar, storage: storage, restored: first),
      storage, directory
    )
  }

  /// A13-05 / O10-05: a session that ends after a deletion request is not
  /// proof that the account was deleted (the link may never be used), so the
  /// app neither says so nor removes the saved copy.
  func testSessionEndingAfterADeletionRequestIsNotTakenAsADeletion() async throws {
    let (environment, storage, directory) = try await deletionEnvironment()
    defer { try? FileManager.default.removeItem(at: directory) }
    let account = AccountModel()
    account.attach(environment)
    account.recordDeletionRequest()
    XCTAssertNotNil(account.deletionRequestedAt)

    await account.sessionEnded(.sessionEnded)

    XCTAssertEqual(account.phase, .signedOut)
    let notice = try XCTUnwrap(account.notice)
    XCTAssertTrue(notice.contains("sign in again to keep syncing"))
    XCTAssertTrue(notice.contains(AccountModel.unconfirmedDeletionNote))
    XCTAssertFalse(notice.contains("was deleted"))
    let interruption = try XCTUnwrap(account.interruption)
    XCTAssertEqual(interruption.title, "You’ve been signed out")
    XCTAssertFalse(interruption.message.contains("deleted"))
    XCTAssertFalse(interruption.message.contains("probably"))
    XCTAssertNotNil(
      AccountDeletionLedger.requestedAt(member: first.id, in: storage.directory),
      "an unconfirmed request stays on record")
  }

  func testDeletionRequestsAreOutstandingOnlyAsLongAsTheEmailedLink() {
    XCTAssertEqual(AccountDeletionLedger.window, 60 * 60)
  }

  /// A13-01: the app finishes deletion with its own session through the
  /// native boundary, and signs out only on the account's confirmation.
  func testFinishingDeletionPostsTheTokenNativelyAndSignsOutOnlyOnConfirmation() async throws {
    let (environment, storage, directory) = try await deletionEnvironment()
    defer { try? FileManager.default.removeItem(at: directory) }
    let account = AccountModel()
    account.attach(environment)
    account.recordDeletionRequest()
    let token = "k3v9q0w8e7r6t5y4u3i2o1p0a9s8d7f6"

    // A 200 that is not the account's "User deleted" changes nothing.
    HeldAccountRequest.state.withLock { state in
      state.response = { _ in (#"{"success":true,"message":"Verification email sent"}"#, nil) }
    }
    do {
      try await account.confirmDeletion(token: token)
      XCTFail("An unconfirmed answer must not count as a deletion")
    } catch let failure as AccountFailure {
      XCTAssertEqual(failure.kind, .invalidResponse)
    }
    XCTAssertEqual(account.phase, .signedIn(first))
    XCTAssertNil(account.notice)
    let kept = await environment.jar.header()
    XCTAssertEqual(kept, "forma.session_token=first")

    HeldAccountRequest.state.withLock { state in
      state.requests = []
      state.response = { _ in (#"{"success":true,"message":"User deleted"}"#, nil) }
    }
    try await account.confirmDeletion(token: token)

    let request = try XCTUnwrap(HeldAccountRequest.state.withLock { $0.requests.first })
    XCTAssertEqual(request.httpMethod, "POST")
    XCTAssertEqual(request.url?.path, "/api/auth/delete-user")
    XCTAssertEqual(request.value(forHTTPHeaderField: "X-Forma-Client"), "ios")
    XCTAssertEqual(request.value(forHTTPHeaderField: "X-Forma-Member"), first.id)
    XCTAssertEqual(request.value(forHTTPHeaderField: "Cookie"), "forma.session_token=first")
    XCTAssertNil(request.value(forHTTPHeaderField: "Origin"))
    XCTAssertNil(request.value(forHTTPHeaderField: "Referer"))
    XCTAssertEqual(account.phase, .signedOut)
    XCTAssertTrue(try XCTUnwrap(account.notice).contains("Your FORMA account was deleted"))
    XCTAssertNil(account.interruption, "the member asked for this; no alert")
    XCTAssertNil(account.deletionRequestedAt)
    XCTAssertNil(AccountDeletionLedger.requestedAt(member: first.id, in: storage.directory))
    let header = await environment.jar.header()
    XCTAssertNil(header)
  }

  /// RA-03 (round 3): the deletion's answer is lost and the session is gone.
  /// That is not proof of deletion (it may have expired or been revoked), so
  /// the app signs out but keeps the copy and claims nothing.
  func testALostDeletionReplyWithNoSessionSignsOutButKeepsTheCopy() async throws {
    let (environment, storage, directory) = try await deletionEnvironment()
    defer { try? FileManager.default.removeItem(at: directory) }
    let account = AccountModel()
    account.attach(environment)
    account.recordDeletionRequest()
    HeldAccountRequest.state.withLock { state in
      state.failure = { request in
        request.url?.path == "/api/auth/delete-user" ? URLError(.networkConnectionLost) : nil
      }
      state.response = { _ in ("null", nil) }
    }

    do {
      try await account.confirmDeletion(token: "k3v9q0w8e7r6t5y4u3i2o1p0a9s8d7f6")
      XCTFail("No session is not a confirmed deletion")
    } catch let failure as AccountFailure {
      XCTAssertEqual(failure.kind, .offline)
      XCTAssertEqual(failure.message, AccountModel.unconfirmedDeletionSignOutNotice)
    }

    let paths = HeldAccountRequest.state.withLock { $0.requests.compactMap(\.url?.path) }
    XCTAssertEqual(paths, ["/api/auth/delete-user", "/api/auth/get-session"])
    XCTAssertEqual(account.phase, .signedOut)
    let notice = try XCTUnwrap(account.notice)
    XCTAssertEqual(notice, AccountModel.unconfirmedDeletionSignOutNotice)
    XCTAssertTrue(notice.contains("couldn’t confirm"))
    XCTAssertTrue(notice.contains("copy of its training was kept"))
    XCTAssertTrue(notice.contains("Remove saved account training from this iPhone"))
    XCTAssertFalse(notice.contains("was deleted"))
    XCTAssertNil(account.interruption)
    XCTAssertFalse(account.busy)
    XCTAssertNotNil(
      AccountDeletionLedger.requestedAt(member: first.id, in: storage.directory),
      "an unconfirmed request stays on record")
    let header = await environment.jar.header()
    XCTAssertNil(header, "signed out on this iPhone")
  }

  /// The copy is removed only on the exact "User deleted" answer: with an app
  /// attached, the no-session settlement asks it to keep the copy.
  func testALostDeletionReplyNeverAsksTheAppToRemoveTheCopy() async throws {
    let (environment, _, directory) = try await deletionEnvironment()
    defer { try? FileManager.default.removeItem(at: directory) }
    let guest = try WorkspaceStore(
      url: directory.appendingPathComponent("guest.sqlite"), catalog: [])
    let member = try WorkspaceStore(
      url: directory.appendingPathComponent("member.sqlite"), catalog: [])
    let seed = Workspace(profile: Profile(name: "Guest training", goal: 5))
    let model = AppModel()
    model.guestStore = guest
    model.seedWorkspace = seed
    model.dataDirectory = directory
    model.accountEnvironment = environment
    model.store = member
    model.activeMember = first.id
    model.workspace = try await member.load(seed: Workspace(profile: Profile(name: "Account")))
    // Nothing unsent: a removal request would delete the copy, so keeping it
    // shows that none was made.
    model.sync = AccountSync(store: member, transport: OfflineAccount())
    model.account.attach(environment)
    HeldAccountRequest.state.withLock { state in
      state.failure = { request in
        request.url?.path == "/api/auth/delete-user" ? URLError(.timedOut) : nil
      }
      state.response = { _ in ("null", nil) }
    }

    _ = try? await model.account.confirmDeletion(token: "k3v9q0w8e7r6t5y4u3i2o1p0a9s8d7f6")

    XCTAssertEqual(model.account.phase, .signedOut)
    XCTAssertNil(model.activeMember)
    XCTAssertEqual(model.workspace?.profile.name, "Guest training")
    XCTAssertTrue(
      FileManager.default.fileExists(
        atPath: directory.appendingPathComponent("member.sqlite").path),
      "the member's saved copy is kept")
  }

  /// RA-03: a lost answer while the same member is still signed in removes
  /// nothing here. RA2-03: it does not claim the account still exists either,
  /// because the deletion may still be finishing at the account.
  func testALostDeletionReplyKeepsEverythingWhenTheMemberStillExists() async throws {
    let (environment, storage, directory) = try await deletionEnvironment()
    defer { try? FileManager.default.removeItem(at: directory) }
    let account = AccountModel()
    account.attach(environment)
    account.recordDeletionRequest()
    let stillHere = sessionBody(name: "First")
    HeldAccountRequest.state.withLock { state in
      state.failure = { request in
        request.url?.path == "/api/auth/delete-user" ? URLError(.timedOut) : nil
      }
      state.response = { _ in (stillHere, nil) }
    }

    do {
      try await account.confirmDeletion(token: "k3v9q0w8e7r6t5y4u3i2o1p0a9s8d7f6")
      XCTFail("A lost answer with the account still there is not a deletion")
    } catch let failure as AccountFailure {
      XCTAssertEqual(failure.kind, .offline)
      XCTAssertEqual(failure.message, AccountModel.lostDeletionStillSignedInNotice)
      XCTAssertFalse(failure.message.contains("still exists"))
      XCTAssertTrue(failure.message.contains("may still be finishing"))
    }
    XCTAssertEqual(account.phase, .signedIn(first))
    XCTAssertNil(account.notice)
    XCTAssertFalse(account.busy)
    XCTAssertNotNil(AccountDeletionLedger.requestedAt(member: first.id, in: storage.directory))
    let header = await environment.jar.header()
    XCTAssertEqual(header, "forma.session_token=first")
  }

  /// RA2-03: the deletion was requested on the website, so this iPhone has no
  /// request on record. After a lost answer that still saw the member, the
  /// session's later end may be the deletion finishing, and its note points
  /// at the removal step anyway.
  func testALaterSessionEndAfterALostDeletionReplyCarriesTheDeletionNote() async throws {
    let (environment, storage, directory) = try await deletionEnvironment()
    defer { try? FileManager.default.removeItem(at: directory) }
    let account = AccountModel()
    account.attach(environment)
    let stillHere = sessionBody(name: "First")
    HeldAccountRequest.state.withLock { state in
      state.failure = { request in
        request.url?.path == "/api/auth/delete-user" ? URLError(.timedOut) : nil
      }
      state.response = { _ in (stillHere, nil) }
    }

    _ = try? await account.confirmDeletion(token: "k3v9q0w8e7r6t5y4u3i2o1p0a9s8d7f6")
    XCTAssertEqual(account.phase, .signedIn(first))
    XCTAssertNil(AccountDeletionLedger.requestedAt(member: first.id, in: storage.directory))

    await account.sessionEnded(.sessionEnded)
    XCTAssertEqual(account.phase, .signedOut)
    let notice = try XCTUnwrap(account.notice)
    XCTAssertTrue(notice.hasSuffix(AccountModel.unconfirmedDeletionNote), notice)
    XCTAssertFalse(notice.contains("was deleted"))
  }

  /// RA3-02: a 5xx from delete-user (the edge timed out, or a hook failed
  /// after the delete) is an unknown outcome, like a lost reply: the app asks
  /// who the session belongs to, and a gone session signs out with the
  /// "couldn't confirm" notice and the copy kept.
  func testADeletionAnsweredWithA5xxIsSettledLikeALostReply() async throws {
    let (environment, _, directory) = try await deletionEnvironment()
    defer { try? FileManager.default.removeItem(at: directory) }
    let account = AccountModel()
    account.attach(environment)
    HeldAccountRequest.state.withLock { state in
      state.status = { request in request.url?.path == "/api/auth/delete-user" ? 502 : 200 }
      state.response = { request in
        request.url?.path == "/api/auth/delete-user"
          ? (#"{"message":"Bad gateway"}"#, nil) : ("null", nil)
      }
    }

    do {
      try await account.confirmDeletion(token: "k3v9q0w8e7r6t5y4u3i2o1p0a9s8d7f6")
      XCTFail("A 5xx is not a confirmed deletion")
    } catch let failure as AccountFailure {
      XCTAssertEqual(failure.kind, .server)
      XCTAssertEqual(failure.message, AccountModel.unconfirmedDeletionSignOutNotice)
    }
    let paths = HeldAccountRequest.state.withLock { $0.requests.compactMap(\.url?.path) }
    XCTAssertEqual(paths, ["/api/auth/delete-user", "/api/auth/get-session"])
    XCTAssertEqual(account.phase, .signedOut)
    XCTAssertEqual(account.notice, AccountModel.unconfirmedDeletionSignOutNotice)
    XCTAssertFalse(account.busy)
    let header = await environment.jar.header()
    XCTAssertNil(header)
  }

  /// RA3-02: a 5xx while the session still belongs to the member keeps
  /// everything and says the deletion may still be finishing.
  func testADeletionAnsweredWithA5xxWhileStillSignedInSaysItCannotTell() async throws {
    let (environment, _, directory) = try await deletionEnvironment()
    defer { try? FileManager.default.removeItem(at: directory) }
    let account = AccountModel()
    account.attach(environment)
    let stillHere = sessionBody(name: "First")
    HeldAccountRequest.state.withLock { state in
      state.status = { request in request.url?.path == "/api/auth/delete-user" ? 504 : 200 }
      state.response = { request in
        request.url?.path == "/api/auth/delete-user" ? ("{}", nil) : (stillHere, nil)
      }
    }

    do {
      try await account.confirmDeletion(token: "k3v9q0w8e7r6t5y4u3i2o1p0a9s8d7f6")
      XCTFail("A 5xx is not a confirmed deletion")
    } catch let failure as AccountFailure {
      XCTAssertEqual(failure.kind, .server)
      XCTAssertTrue(failure.message.hasPrefix("FORMA ran into a problem"), failure.message)
      XCTAssertTrue(failure.message.contains("may still be finishing"))
      XCTAssertFalse(failure.message.contains("still exists"))
    }
    XCTAssertEqual(account.phase, .signedIn(first))
    await account.sessionEnded(.sessionEnded)
    XCTAssertTrue(try XCTUnwrap(account.notice).hasSuffix(AccountModel.unconfirmedDeletionNote))
  }

  /// RA3-06: a 2xx that does not confirm the deletion, with a sync sign-out
  /// held meanwhile. The member is signed out, so the message says to sign
  /// in again rather than "try again".
  func testAnUnconfirmedAnswerAfterAHeldSignOutDoesNotSayTryAgain() async throws {
    let (environment, _, directory) = try await deletionEnvironment()
    defer { try? FileManager.default.removeItem(at: directory) }
    let account = AccountModel()
    account.attach(environment)
    let started = holdNextRequest()
    let deleting = Task {
      try await account.confirmDeletion(token: "k3v9q0w8e7r6t5y4u3i2o1p0a9s8d7f6")
    }
    await fulfillment(of: [started], timeout: 5)
    HeldAccountRequest.state.withLock { $0.started = nil }

    await account.sessionEnded(.sessionEnded)
    try release(body: #"{"success":true,"message":"Something else"}"#)

    do {
      try await deleting.value
      XCTFail("An unconfirming answer is not a deletion")
    } catch let failure as AccountFailure {
      XCTAssertEqual(failure.message, AccountModel.deletionSignedOutMeanwhileNotice)
      XCTAssertFalse(failure.message.contains("try again"))
    }
    XCTAssertEqual(account.phase, .signedOut)
    XCTAssertFalse(account.busy)
  }

  /// RA2-04: the deletion's answer is lost, the follow-up check fails too, and
  /// meanwhile the sync engine was told the session is over. That sign-out
  /// was swallowed while the deletion owned the session; it now still runs.
  func testASessionEndReportedDuringALostDeletionStillSignsOut() async throws {
    let (environment, storage, directory) = try await deletionEnvironment()
    defer { try? FileManager.default.removeItem(at: directory) }
    let account = AccountModel()
    account.attach(environment)
    let started = holdNextRequest()
    let deleting = Task {
      try await account.confirmDeletion(token: "k3v9q0w8e7r6t5y4u3i2o1p0a9s8d7f6")
    }
    await fulfillment(of: [started], timeout: 5)
    HeldAccountRequest.state.withLock { state in
      state.started = nil
      state.failure = { request in
        request.url?.path == "/api/auth/get-session" ? URLError(.notConnectedToInternet) : nil
      }
    }

    // The sync engine's 401, while the deletion holds the session.
    await account.sessionEnded(.sessionEnded)
    XCTAssertEqual(account.phase, .signedIn(first), "swallowed for now")
    let pending = try XCTUnwrap(HeldAccountRequest.state.withLock { $0.pending })
    pending.fail(URLError(.networkConnectionLost))

    do {
      try await deleting.value
      XCTFail("An unanswered deletion is not a deletion")
    } catch let failure as AccountFailure {
      XCTAssertTrue(failure.message.contains("can’t tell whether your account was deleted"))
    }
    let paths = HeldAccountRequest.state.withLock { $0.requests.compactMap(\.url?.path) }
    XCTAssertEqual(paths, ["/api/auth/delete-user", "/api/auth/get-session"])
    XCTAssertEqual(account.phase, .signedOut)
    let notice = try XCTUnwrap(account.notice)
    XCTAssertTrue(notice.hasSuffix(AccountModel.unconfirmedDeletionNote), notice)
    XCTAssertFalse(account.busy)
    XCTAssertNil(AccountDeletionLedger.requestedAt(member: first.id, in: storage.directory))
    let header = await environment.jar.header()
    XCTAssertNil(header, "signed out on this iPhone")
  }

  func testASessionEndWhileAnUnconfirmedDeletionStillShowsAMemberSignsOut() async throws {
    let (environment, _, directory) = try await deletionEnvironment()
    defer { try? FileManager.default.removeItem(at: directory) }
    let account = AccountModel()
    account.attach(environment)
    let started = holdNextRequest()
    let confirmationCode = UUID().uuidString.replacingOccurrences(of: "-", with: "")
    let deleting = Task {
      try await account.confirmDeletion(token: confirmationCode)
    }
    await fulfillment(of: [started], timeout: 5)
    let stillSignedIn = sessionBody()
    HeldAccountRequest.state.withLock { state in
      state.started = nil
      state.response = { _ in (stillSignedIn, nil) }
    }

    await account.sessionEnded(.sessionEnded)
    let pending = try XCTUnwrap(HeldAccountRequest.state.withLock { $0.pending })
    pending.fail(URLError(.networkConnectionLost))

    do {
      try await deleting.value
      XCTFail("Expected an unconfirmed deletion error")
    } catch let failure as AccountFailure {
      XCTAssertEqual(failure.message, AccountModel.deletionSignedOutMeanwhileNotice)
    }
    XCTAssertEqual(account.phase, .signedOut)
    XCTAssertTrue(account.notice?.hasSuffix(AccountModel.unconfirmedDeletionNote) == true)
    XCTAssertFalse(account.busy)
    let header = await environment.jar.header()
    XCTAssertNil(header)
  }

  func testASessionEndDuringAFailedSignOutEverywhereClearsLocalSession() async throws {
    let (environment, _, directory) = try await deletionEnvironment()
    defer { try? FileManager.default.removeItem(at: directory) }
    let account = AccountModel()
    account.attach(environment)
    let started = holdNextRequest()
    let revoking = Task { try await account.signOutEverywhere() }
    await fulfillment(of: [started], timeout: 5)

    await account.sessionEnded(.sessionEnded)
    XCTAssertEqual(account.phase, .signedIn(first))
    let pending = try XCTUnwrap(HeldAccountRequest.state.withLock { $0.pending })
    pending.fail(URLError(.networkConnectionLost))

    do {
      try await revoking.value
      XCTFail("Expected the remote revocation error")
    } catch let failure as AccountFailure {
      XCTAssertEqual(failure.kind, .offline)
    }
    XCTAssertEqual(account.phase, .signedOut)
    XCTAssertFalse(account.busy)
    let header = await environment.jar.header()
    XCTAssertNil(header)
  }

  func testRequestedRemovalReportsWhenALateSaveKeepsTheAccountCopy() async throws {
    let (environment, _, directory) = try await deletionEnvironment()
    defer { try? FileManager.default.removeItem(at: directory) }
    let guest = try WorkspaceStore(
      url: directory.appendingPathComponent("guest.sqlite"), catalog: [])
    let memberURL = directory.appendingPathComponent("member.sqlite")
    let member = try WorkspaceStore(url: memberURL, catalog: [])
    let seed = Workspace(profile: Profile(name: "Guest training", goal: 5))
    let model = AppModel()
    model.guestStore = guest
    model.seedWorkspace = seed
    model.dataDirectory = directory
    model.accountEnvironment = environment
    model.store = member
    model.activeMember = first.id
    let original = try await member.load(seed: Workspace(profile: Profile(name: "Account")))
    model.workspace = original
    model.sync = AccountSync(store: member, transport: OfflineAccount())
    model.account.attach(environment)
    let started = holdNextRequest()
    let signingOut = Task { try await model.account.signOut(removeLocalCopy: true) }
    await fulfillment(of: [started], timeout: 5)

    var late = original
    late.profile.name = "Later edit"
    _ = try await member.save(late, expectedRevision: original.revision, markingDirty: true)
    try release(body: "{}")
    _ = try await signingOut.value

    XCTAssertEqual(model.account.phase, .signedOut)
    XCTAssertEqual(model.workspace?.profile.name, "Guest training")
    XCTAssertTrue(FileManager.default.fileExists(atPath: memberURL.path))
    XCTAssertTrue(model.account.notice?.contains("confirm removal") == true)
  }

  /// M-2: while the member's own sign-out is in flight, the sync engine's
  /// "signed out" must not run a second, forced sign-out with an alert.
  func testSessionEndingDuringARequestedSignOutDoesNotForceASecondSignOut() async throws {
    let (environment, _, directory) = try await deletionEnvironment()
    defer { try? FileManager.default.removeItem(at: directory) }
    let account = AccountModel()
    account.attach(environment)
    let started = holdNextRequest()
    let signingOut = Task { try await account.signOut() }
    await fulfillment(of: [started], timeout: 5)

    await account.sessionEnded(.sessionEnded)
    XCTAssertNil(account.interruption)
    XCTAssertTrue(account.busy, "the sign-out still owns the busy flag")

    try release(body: "{}")
    _ = try await signingOut.value
    XCTAssertEqual(account.phase, .signedOut)
    XCTAssertNil(account.interruption)
    XCTAssertNil(account.notice)
    XCTAssertFalse(account.busy)
  }

  /// OPUS-20 F1: hosted unit tests launch the real app; its account must
  /// never be the production origin or Keychain item.
  func testHostedTestLaunchesUseAnIsolatedAccount() async throws {
    XCTAssertTrue(AccountTestIsolation.isHostedTest())
    XCTAssertFalse(AccountTestIsolation.isHostedTest(arguments: [], environment: [:]))
    // Any of the keys LaunchIsolation reads counts, for the account too.
    for key in ["XCTestConfigurationFilePath", "XCTestBundlePath", "XCTestSessionIdentifier"] {
      XCTAssertTrue(
        AccountTestIsolation.isHostedTest(arguments: [], environment: [key: "x"]), key)
    }
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }

    let made = await AccountEnvironment.make(directory: directory, testing: false)
    let environment = try XCTUnwrap(made)

    XCTAssertEqual(environment.storage.origin, AccountTestIsolation.origin)
    XCTAssertNotEqual(environment.storage.origin, AccountConfiguration.origin)
    XCTAssertNotEqual(environment.storage.keychainAccount, "session")
    XCTAssertTrue(
      environment.storage.directory.path.hasPrefix(
        directory.appendingPathComponent(AccountTestIsolation.directoryName).path))
    XCTAssertNil(environment.restored)
    let header = await environment.jar.header()
    XCTAssertNil(header)
  }

  func testSavedMemberCopiesAreFoundAndRemovedWithoutTouchingTheGuestStore() async throws {
    let base = await environment()
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let storage = AccountStorage(root: directory, origin: origin)
    try FileManager.default.createDirectory(
      at: storage.directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let guest = try WorkspaceStore(
      url: storage.directory.appendingPathComponent("workspace.sqlite"), catalog: [])
    _ = try await guest.load(seed: Workspace(profile: Profile(name: "Guest", goal: 4)))
    do {
      let member = try WorkspaceStore(
        url: WorkspaceStore.memberStoreURL(directory: storage.directory, memberReference: "mem_a"),
        catalog: [])
      _ = try await member.load(seed: Workspace(profile: Profile(name: "Member", goal: 3)))
    }

    let model = AppModel()
    model.accountEnvironment = AccountEnvironment(
      client: base.client, jar: base.jar, storage: storage, restored: nil)
    await model.refreshSavedAccountCopy()
    XCTAssertTrue(model.account.hasSavedAccountCopy)

    try await model.removeSavedAccountCopies()

    XCTAssertFalse(model.account.hasSavedAccountCopy)
    XCTAssertTrue(AppModel.savedMemberCopies(directory: storage.directory).isEmpty)
    let name = try await guest.load(seed: Workspace()).profile.name
    XCTAssertEqual(name, "Guest")
  }

  private func savedCopyRemovalFixture() async throws -> (AppModel, URL) {
    let base = await environment()
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let storage = AccountStorage(root: root, origin: origin)
    try FileManager.default.createDirectory(
      at: storage.directory, withIntermediateDirectories: true)
    addTeardownBlock { try FileManager.default.removeItem(at: root) }
    let model = AppModel()
    model.accountEnvironment = AccountEnvironment(
      client: base.client, jar: base.jar, storage: storage, restored: nil)
    return (model, storage.directory)
  }

  func testDamagedSavedCopyRemovalIncludesRecoveryArtifactsAndPreservesUnrelatedFiles()
    async throws
  {
    let (model, directory) = try await savedCopyRemovalFixture()
    let member = WorkspaceStore.memberStoreURL(directory: directory, memberReference: "a")
    let ownNames = [
      member.lastPathComponent,
      member.lastPathComponent + ".recovery-\(UUID().uuidString).json",
      member.lastPathComponent + ".unreadable-1790000000",
      member.lastPathComponent + "-wal.unreadable-1790000000",
      member.lastPathComponent + "-shm.unreadable-1790000000",
    ]
    let preservedNames = [
      "workspace.sqlite", "workspace.sqlite.recovery-\(UUID().uuidString).json",
      "forma-recovery-\(UUID().uuidString).json",
      member.lastPathComponent + ".recovery-not-a-uuid.json",
      member.lastPathComponent + ".unreadable-not-a-timestamp",
    ]
    let raw = Data("synthetic damaged cache and recovery content".utf8)
    for name in ownNames + preservedNames {
      try raw.write(to: directory.appendingPathComponent(name))
    }
    XCTAssertThrowsError(try WorkspaceStore(url: member, catalog: []))

    try await model.removeSavedAccountCopies()

    for name in ownNames {
      XCTAssertFalse(
        FileManager.default.fileExists(atPath: directory.appendingPathComponent(name).path), name)
    }
    for name in preservedNames {
      XCTAssertEqual(try Data(contentsOf: directory.appendingPathComponent(name)), raw, name)
    }
    XCTAssertFalse(model.account.hasSavedAccountCopy)
  }

  func testOrphanedRecoveryCopyRemainsDiscoverableAfterFailedRemovalAndCanBeRetried()
    async throws
  {
    let (model, directory) = try await savedCopyRemovalFixture()
    let member = WorkspaceStore.memberStoreURL(directory: directory, memberReference: "a")
    let recovery = URL(fileURLWithPath: member.path + ".recovery-\(UUID().uuidString).json")
    let unexpected = URL(fileURLWithPath: member.path + ".unreadable-1790000000")
    try Data("synthetic recovery".utf8).write(to: recovery)
    try FileManager.default.createDirectory(at: unexpected, withIntermediateDirectories: false)
    let evidence = unexpected.appendingPathComponent("keep.txt")
    try Data("synthetic unexpected directory content".utf8).write(to: evidence)
    await model.refreshSavedAccountCopy()
    XCTAssertTrue(model.account.hasSavedAccountCopy)
    do {
      try await model.removeSavedAccountCopies()
      XCTFail("An artifact-shaped directory must refuse removal")
    } catch {}
    XCTAssertTrue(model.account.hasSavedAccountCopy)
    XCTAssertTrue(FileManager.default.fileExists(atPath: recovery.path))
    XCTAssertTrue(FileManager.default.fileExists(atPath: evidence.path))

    // Resolve only this synthetic obstruction, then repeat the actual user action.
    try FileManager.default.removeItem(at: unexpected)
    try await model.removeSavedAccountCopies()
    XCTAssertFalse(model.account.hasSavedAccountCopy)
    XCTAssertFalse(FileManager.default.fileExists(atPath: recovery.path))
  }

  func testSavedCopyRemovalQueuedBeforeSignInCannotDeleteTheNewActiveMembersStore()
    async throws
  {
    let (model, directory) = try await savedCopyRemovalFixture()
    let member = WorkspaceStore.memberStoreURL(directory: directory, memberReference: "a")
    let raw = Data("synthetic account data that must survive".utf8)
    try raw.write(to: member)
    await model.mutationGate.acquire()
    let removal = Task { try await model.removeSavedAccountCopies() }
    for _ in 0..<1_000 {
      if model.pendingMutations > 0 { break }
      await Task.yield()
    }
    XCTAssertEqual(model.pendingMutations, 1)
    model.activeMember = "a"
    model.mutationGate.release()

    if case .success = await removal.result {
      XCTFail("Removal must re-check sign-in after acquiring the mutation gate")
    }
    XCTAssertEqual(try Data(contentsOf: member), raw)
  }

  private func conflictedModel() async throws -> (AppModel, WorkspaceStore) {
    let (model, directory) = try await savedCopyRemovalFixture()
    let store = try WorkspaceStore(
      url: directory.appendingPathComponent("member.sqlite"), catalog: [])
    let local = Workspace(profile: Profile(name: "Local synthetic training", goal: 4))
    _ = try await store.load(seed: local)
    _ = try await store.replaceWorkspace(with: local, serverRevision: 1)
    try await store.markDirty()
    let remote = RemoteWorkspace(
      workspace: Workspace(profile: Profile(name: "Cloud synthetic training", goal: 4)), revision: 2
    )
    let sync = AccountSync(store: store, transport: ConflictedAccount(latest: remote))
    let status = await sync.flush()
    guard case .conflict = status else { throw AppFailure("Synthetic conflict fixture failed.") }
    model.store = store
    model.workspace = try await store.load(seed: local)
    model.sync = sync
    model.syncStatus = status
    model.activeMember = "a"
    return (model, store)
  }

  func testConflictResolutionReportsSuccessOnlyAfterTheChosenCopyCommits() async throws {
    let (model, _) = try await conflictedModel()
    defer { model.stopSync() }
    let kept = await model.resolveConflictKeepingLocal()
    XCTAssertNotEqual(kept, .idle, "Another conflict must not trigger success feedback")
    XCTAssertEqual(model.workspace?.profile.name, "Local synthetic training")

    let reloaded = await model.resolveConflictUsingAccount()
    XCTAssertEqual(reloaded, .idle)
    XCTAssertEqual(model.workspace?.profile.name, "Cloud synthetic training")
  }

  func testConflictResolutionDoesNotReportSuccessWhenTheLocalStoreCannotCommit() async throws {
    let (model, store) = try await conflictedModel()
    defer { model.stopSync() }
    try await store.removeLocalFiles()

    let resolved = await model.resolveConflictUsingAccount()

    XCTAssertNotEqual(resolved, .idle, "A failed local transaction must not trigger success feedback")
    XCTAssertEqual(model.workspace?.profile.name, "Local synthetic training")
  }

  func testNoticeWordsForEachForcedSignOut() {
    XCTAssertNil(AccountModel.signedOutNotice(.requested, removedCopy: false))
    XCTAssertTrue(
      try XCTUnwrap(AccountModel.signedOutNotice(.sessionEnded, removedCopy: false))
        .contains("sign in again to keep syncing"))
    XCTAssertTrue(
      try XCTUnwrap(AccountModel.signedOutNotice(.accountDeleted, removedCopy: true))
        .contains("was removed from this iPhone"))
    XCTAssertTrue(
      try XCTUnwrap(AccountModel.signedOutNotice(.accountDeleted, removedCopy: false))
        .contains("remove it below"))
  }

  func testAccountDeletedCodeEndsTheSessionAsADeletion() {
    let failure = AccountFailure(
      kind: .unauthorized, message: "Your session has ended. Sign in again.", status: 401,
      code: "account_deleted")
    XCTAssertEqual(failure.signOutReason, .accountDeleted)
    XCTAssertEqual(
      AccountFailure(kind: .accountChanged, message: "x").signOutReason, .accountChanged)
    XCTAssertEqual(AccountFailure(kind: .unauthorized, message: "x").signOutReason, .sessionEnded)
  }

  func testRejectedCredentialsAreTheOnlyFailuresThatClearATypedPassword() {
    XCTAssertTrue(AccountFailure(kind: .rejected, message: "x").rejectsCredentials)
    XCTAssertTrue(AccountFailure(kind: .unauthorized, message: "x").rejectsCredentials)
    XCTAssertFalse(AccountWire.offlineFailure().rejectsCredentials)
    XCTAssertFalse(AccountFailure(kind: .server, message: "x").rejectsCredentials)
    XCTAssertFalse(AccountFailure(kind: .rateLimited, message: "x").rejectsCredentials)
  }
}
