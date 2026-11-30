import FORMACore
import Foundation
import XCTest
import os

@testable import FORMA

/// A synthetic account that accepts sign-in and reads but answers every
/// workspace upload with 401, as an account whose session has just ended does.
/// Nothing leaves URLProtocol; the host is a reserved `.test` name.
private final class UploadsRejectedAccount: URLProtocol, @unchecked Sendable {
  struct State {
    var signOutRequests = 0
    var workspaceJSON = "{}"
  }

  static let state = OSAllocatedUnfairLock(initialState: State())

  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func stopLoading() {}

  override func startLoading() {
    let path = request.url?.path ?? ""
    if path == "/api/auth/sign-out" { Self.state.withLock { $0.signOutRequests += 1 } }
    let (status, body, cookie): (Int, String, String?) =
      switch (request.httpMethod ?? "GET", path) {
      case ("POST", "/api/auth/sign-in/email"):
        (200, "{}", "forma.session_token=synthetic; Path=/; Secure")
      case ("GET", "/api/auth/get-session"):
        (
          200,
          #"{"user":{"id":"mem_first","name":"First","email":"first@example.test","emailVerified":true}}"#,
          nil
        )
      case ("GET", "/api/workspace"):
        (200, Self.state.withLock { $0.workspaceJSON }, nil)
      case ("PUT", "/api/workspace"):
        (401, #"{"code":"UNAUTHORIZED"}"#, nil)
      case ("POST", "/api/auth/sign-out"):
        (200, "{}", nil)
      default:
        (404, "{}", nil)
      }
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
}

@MainActor
final class AccountSignOutRaceTests: XCTestCase {
  private let origin = URL(string: "https://account.example.test")!

  /// OPUS-03 M-2: the member signs out while an unsent edit is flushed and
  /// the account answers that flush with 401. The sync engine's "signed out"
  /// must not run a second, forced sign-out: no interruption alert for a
  /// sign-out the member asked for, and the busy flag stays with signOut.
  func testA401DuringARequestedSignOutDoesNotRaiseAForcedSignOut() async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let storage = AccountStorage(root: directory, origin: origin)
    try FileManager.default.createDirectory(
      at: storage.directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }

    let cloud = Workspace(profile: Profile(name: "Cloud training", goal: 3))
    let cloudJSON = try XCTUnwrap(String(data: JSONEncoder().encode(cloud), encoding: .utf8))
    UploadsRejectedAccount.state.withLock {
      $0 = .init(signOutRequests: 0, workspaceJSON: "{\"data\":\(cloudJSON),\"revision\":3}")
    }
    let jar = CookieJar(vault: MemorySessionVault(), installMarker: nil)
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [UploadsRejectedAccount.self]
    let session = URLSession(configuration: configuration)
    defer { session.invalidateAndCancel() }
    let environment = AccountEnvironment(
      client: AccountClient(origin: origin, jar: jar, session: session), jar: jar,
      storage: storage, restored: nil)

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
    XCTAssertEqual(model.activeMember, "mem_first")

    // An edit that has not been sent, written straight to the member's store
    // so the only upload is the one signing out flushes.
    let store = try XCTUnwrap(model.store)
    var local = try await store.load(seed: cloud)
    local.profile.name = "Not sent yet"
    _ = try await store.save(local, expectedRevision: local.revision, markingDirty: true)

    try await model.account.signOut()
    // Give a late status update every chance to arrive.
    try await Task.sleep(for: .milliseconds(800))

    XCTAssertEqual(model.account.phase, .signedOut)
    XCTAssertNil(model.account.interruption, "the member asked to sign out")
    XCTAssertFalse(model.account.busy)
    XCTAssertFalse(
      model.account.notice?.contains("couldn’t be reached") ?? false,
      "an account that already ended the session is not unreachable")
    XCTAssertEqual(model.workspace?.profile.name, "Guest training")
  }
}
