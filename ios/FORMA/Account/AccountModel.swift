import FORMACore
import Foundation
import Observation
import SwiftUI

enum AccountSignOutReason: Equatable {
  case requested
  /// The account ended the session (expired, revoked from the website, or the
  /// 30-day limit).
  case sessionEnded
  /// The session now belongs to a different member.
  case accountChanged
  /// The account confirmed that the account is gone. Never inferred from a
  /// session merely ending after a deletion request.
  case accountDeleted
}

extension AccountFailure {
  /// Why a failure that ends the session ended it.
  var signOutReason: AccountSignOutReason {
    if kind == .accountChanged { return .accountChanged }
    return code == "account_deleted" ? .accountDeleted : .sessionEnded
  }
}

/// What the root view says when the account signs the member out without being
/// asked: an alert that names the cause, says what happens to the training and
/// the workout that may have been open, and offers Sign in.
struct AccountInterruption: Equatable, Identifiable, Sendable {
  let id: UInt64
  let title: String
  let message: String
  let signInTitle = "Sign in"
  let dismissTitle = "Not now"

  /// `removedCopy`: the saved copy of the member's training was removed from
  /// this iPhone as part of the sign-out.
  static func make(
    id: UInt64, reason: AccountSignOutReason, hadWorkout: Bool, removedCopy: Bool
  ) -> AccountInterruption {
    switch reason {
    case .requested, .sessionEnded, .accountChanged:
      let cause =
        reason == .accountChanged
        ? "This session no longer matched your account."
        : "Your FORMA session ended. This happens after 30 days, or when you sign out from another device or the website."
      let next =
        hadWorkout
        ? "Your workout in progress is saved on this iPhone. Sign in to the same account to pick it up where you left off."
        : "Your training is still saved on this iPhone. Sign in to keep syncing."
      return AccountInterruption(
        id: id, title: "You’ve been signed out", message: "\(cause) \(next)")
    case .accountDeleted:
      let outcome =
        removedCopy
        ? "The saved copy of its training was removed from this iPhone."
          + (hadWorkout ? " That included the workout you had open." : "")
        : "Some changes hadn’t reached the account, so this iPhone still has a saved copy. You can remove it from the Account section."
      return AccountInterruption(
        id: id, title: "Your account was deleted",
        message:
          "FORMA confirmed that this account no longer exists, so you’ve been signed out. \(outcome) Training you keep without an account is unchanged."
      )
    }
  }
}

/// Everything the app needs to talk to the account, made off the main thread at
/// launch.
struct AccountEnvironment: Sendable {
  let client: AccountClient
  let jar: CookieJar
  let storage: AccountStorage
  /// The member whose session was kept from the last launch.
  let restored: AccountProfile?

  static func make(directory: URL, testing: Bool) async -> AccountEnvironment? {
    #if DEBUG
      if AccountTestIsolation.isHostedTest() { return await isolatedForTests(directory: directory) }
    #endif
    guard let origin = AccountConfiguration.origin else { return nil }
    let storage = AccountStorage(root: directory, origin: origin)
    do {
      try FileManager.default.createDirectory(
        at: storage.directory, withIntermediateDirectories: true,
        attributes: [.protectionKey: StoreProtection.level])
    } catch {
      return nil
    }
    let vault: any AccountSessionVault =
      testing
      ? MemorySessionVault() : KeychainSessionVault(account: storage.keychainAccount)
    let jar = CookieJar(
      vault: vault, installMarker: storage.directory.appendingPathComponent("account-session"))
    var restored = await jar.profile
    if restored != nil, !(await jar.hasSession) {
      // The cookies ran out while the app was closed.
      await jar.clear()
      restored = nil
    }
    return AccountEnvironment(
      client: AccountClient(origin: origin, jar: jar, member: restored?.id), jar: jar,
      storage: storage,
      restored: restored)
  }

  #if DEBUG
    /// The account a hosted unit test's app launch gets: an unroutable origin,
    /// its own directory and an in-memory session, never the production
    /// Keychain item or origin (see `AccountTestIsolation`).
    static func isolatedForTests(directory: URL) async -> AccountEnvironment? {
      let storage = AccountStorage(
        root: directory.appendingPathComponent(
          AccountTestIsolation.directoryName, isDirectory: true),
        origin: AccountTestIsolation.origin)
      do {
        try FileManager.default.createDirectory(
          at: storage.directory, withIntermediateDirectories: true)
      } catch {
        return nil
      }
      let jar = CookieJar(
        vault: MemorySessionVault(),
        installMarker: storage.directory.appendingPathComponent("account-session"))
      return AccountEnvironment(
        client: AccountClient(origin: AccountTestIsolation.origin, jar: jar), jar: jar,
        storage: storage, restored: nil)
    }
  #endif
}

/// Who is signed in, and the account actions the screens call. It owns no
/// training data: switching between the guest store and a member's store, and
/// everything about syncing, is `AppModel`'s (see AppModel+Account.swift).
@MainActor @Observable
final class AccountModel {
  enum Phase: Equatable {
    case signedOut
    /// The password was right; the account wants a code.
    case twoFactor(email: String)
    /// An account was just created and its address must be verified.
    case needsVerification(email: String)
    case signedIn(AccountProfile)
  }

  private(set) var phase: Phase = .signedOut
  /// A sign-in, sign-up or sign-out request is in flight.
  private(set) var busy = false
  /// Why the member was signed out, shown in the Account section until they
  /// sign in again.
  var notice: String?
  private(set) var isAvailable = false
  /// Set when the account signs the member out without being asked. The root
  /// view presents it as an alert; see `AccountInterruption`.
  private(set) var interruption: AccountInterruption?
  /// "Sign in" from the alert: the Account section opens the sign-in sheet.
  var requestedAuth: AuthMode?
  /// A signed-out iPhone still holds a member's saved training.
  var hasSavedAccountCopy = false
  /// When the member asked to delete the account from this iPhone, while that
  /// request can still be outstanding.
  private(set) var deletionRequestedAt: Date?
  @ObservationIgnored private var storage: AccountStorage?
  @ObservationIgnored private var interruptionCount: UInt64 = 0
  @ObservationIgnored private var client: AccountClient?
  @ObservationIgnored private var sessionGeneration: UInt64 = 0
  /// A sign-out or deletion the member asked for is ending this session. The
  /// sync engine's own "signed out" (a 401 while unsent changes flush) must not
  /// run a second, forced sign-out alongside it (M-2).
  @ObservationIgnored private var endingSession = false
  /// The account said the session was over while `endingSession` was set.
  @ObservationIgnored private var endedDuringOwnSignOut = false
  /// A deletion from this iPhone whose answer was lost while the session
  /// stayed in place here (the check failed, or still saw the member: the
  /// deletion may still have been finishing). A later end of that session may
  /// be the deletion itself, so its note says so even when the request was
  /// made on the website and is not in this iPhone's ledger (RA2-03).
  @ObservationIgnored private var unconfirmedDeletionMember: String?
  @ObservationIgnored weak var app: AppModel?

  var profile: AccountProfile? {
    if case .signedIn(let profile) = phase { profile } else { nil }
  }
  var isSignedIn: Bool { profile != nil }
  var origin: URL? { AccountConfiguration.origin }

  func attach(_ environment: AccountEnvironment?) {
    sessionGeneration &+= 1
    client = environment?.client
    storage = environment?.storage
    isAvailable = environment != nil
    if let restored = environment?.restored { phase = .signedIn(restored) }
    refreshDeletionRequest()
  }

  // MARK: Interruptions and pending deletion

  func dismissInterruption() { interruption = nil }

  /// The alert's "Sign in".
  func signInFromInterruption() {
    interruption = nil
    requestedAuth = .signIn
  }

  private func present(_ reason: AccountSignOutReason, hadWorkout: Bool, removedCopy: Bool) {
    interruptionCount &+= 1
    let value = AccountInterruption.make(
      id: interruptionCount, reason: reason, hadWorkout: hadWorkout, removedCopy: removedCopy)
    interruption = value
    AccessibilityNotification.Announcement("\(value.title). \(value.message)").post()
  }

  func refreshDeletionRequest() {
    guard let storage, let profile else {
      deletionRequestedAt = nil
      return
    }
    deletionRequestedAt = AccountDeletionLedger.requestedAt(
      member: profile.id, in: storage.directory)
  }

  /// The delete-account request went out; remember it on this iPhone.
  func recordDeletionRequest() {
    guard let storage, let profile else { return }
    AccountDeletionLedger.record(member: profile.id, in: storage.directory)
    refreshDeletionRequest()
  }

  private var unavailable: AccountFailure {
    AccountFailure(kind: .rejected, message: "Accounts are not available in this build.")
  }

  // MARK: Signing up and in

  func signUp(name: String, email: String, password: String) async throws {
    guard let client else { throw unavailable }
    try await working {
      try await client.signUp(name: name, email: email, password: password)
    }
    phase = .needsVerification(email: email)
  }

  func signIn(email: String, password: String) async throws {
    guard let client else { throw unavailable }
    try requireNoWorkoutInProgress("signing in")
    try await working {
      self.sessionGeneration &+= 1
      switch try await client.signIn(email: email, password: password) {
      case .twoFactorRequired: self.phase = .twoFactor(email: email)
      case .signedIn: try await self.finishSignIn(client)
      }
    }
  }

  /// The code from the authenticator app, or one recovery code.
  func submitTwoFactor(code: String, recovery: Bool) async throws {
    guard let client else { throw unavailable }
    try await working {
      try await client.verifyTwoFactor(code: code, recovery: recovery)
      try await self.finishSignIn(client)
    }
  }

  private func finishSignIn(_ client: AccountClient) async throws {
    let signedIn: AccountProfile?
    do {
      signedIn = try await client.getSession()
    } catch {
      await client.endLocalSession()
      phase = .signedOut
      throw error
    }
    guard let signedIn else {
      await client.endLocalSession()
      phase = .signedOut
      throw AccountFailure(
        kind: .rejected, message: "Signing in didn’t finish. Try again.")
    }
    guard app?.canSwitchAccount != false else {
      await client.signOut()
      phase = .signedOut
      throw workoutInProgress("signing in")
    }
    await client.adopt(signedIn)
    guard let app, await app.activateAccount(signedIn) else {
      await client.signOut()
      phase = .signedOut
      throw AccountFailure(
        kind: .rejected,
        message:
          "Your account’s training couldn’t be opened on this iPhone. Nothing was changed. Please try again."
      )
    }
    notice = nil
    interruption = nil
    hasSavedAccountCopy = false
    if let storage { AccountDeletionLedger.clear(member: signedIn.id, in: storage.directory) }
    phase = .signedIn(signedIn)
    refreshDeletionRequest()
  }

  /// Leaving the sign-in sheet part-way: a half-finished challenge is dropped.
  func abandonPending() async {
    switch phase {
    case .twoFactor:
      await client?.endLocalSession()
      phase = .signedOut
    case .needsVerification: phase = .signedOut
    case .signedOut, .signedIn: break
    }
  }

  func resendVerification(email: String) async throws {
    guard let client else { throw unavailable }
    try await working { try await client.resendVerification(email: email) }
  }

  func requestPasswordReset(email: String) async throws {
    guard let client else { throw unavailable }
    try await working { try await client.requestPasswordReset(email: email) }
  }

  // MARK: Signed in

  /// Runs `operation` against the account. An answer that says the session is
  /// gone ends the sign-in here, as on the website.
  func call<T: Sendable>(_ operation: @Sendable (AccountClient) async throws -> T) async throws
    -> T
  {
    guard let client else { throw unavailable }
    let generation = sessionGeneration
    do {
      let result = try await operation(client)
      guard generation == sessionGeneration else { throw CancellationError() }
      return result
    } catch let failure as AccountFailure {
      if failure.endsSession, generation == sessionGeneration {
        await sessionEnded(failure.signOutReason)
      }
      throw failure
    }
  }

  /// Checks the session again (launch, foreground). A definite "no session"
  /// signs out; being offline changes nothing.
  func refreshSession() async {
    guard let client, case .signedIn(let current) = phase else { return }
    let generation = sessionGeneration
    do {
      let refreshed = try await client.getSession()
      guard generation == sessionGeneration, profile?.id == current.id else { return }
      guard let latest = refreshed else {
        await sessionEnded(.sessionEnded)
        return
      }
      guard latest.id == current.id else {
        await sessionEnded(.accountChanged)
        return
      }
      if latest != current {
        await client.adopt(latest)
        guard generation == sessionGeneration else { return }
        phase = .signedIn(latest)
      }
    } catch let failure as AccountFailure {
      if failure.endsSession, generation == sessionGeneration {
        await sessionEnded(failure.signOutReason)
      }
    } catch {}
  }

  /// Ends this sign-in on this iPhone. `removeLocalCopy` also deletes the
  /// member's saved copy of their training from the device.
  @discardableResult
  func signOut(removeLocalCopy: Bool = false) async throws -> Bool {
    guard let client, case .signedIn = phase else { return true }
    try requireNoWorkoutInProgress("signing out")
    guard !busy else { throw actionInProgress }
    busy = true
    endingSession = true
    endedDuringOwnSignOut = false
    defer {
      busy = false
      endingSession = false
    }
    sessionGeneration &+= 1
    let unsent = await app?.settleBeforeSignOut() == false
    let confirmed: Bool
    if endedDuringOwnSignOut {
      // The account already ended it; there is nothing left to sign out there.
      await client.endLocalSession()
      confirmed = true
    } else {
      confirmed = await client.signOut()
    }
    phase = .signedOut
    unconfirmedDeletionMember = nil
    var parts: [String] = []
    if !confirmed {
      parts.append(
        "Signed out on this iPhone. FORMA couldn’t be reached to end the session there; you can sign it out from Security on the website."
      )
    }
    if unsent {
      parts.append(
        removeLocalCopy
          ? "This iPhone still has a saved copy because some changes hadn’t reached your account. They send when you sign in again, or you can remove the copy below."
          : "Some changes hadn’t reached your account. They stay saved on this iPhone and send when you sign in again."
      )
    }
    let shouldRemove = removeLocalCopy && !unsent
    let removed = await app?.accountDidSignOut(removeLocalCopy: shouldRemove)
    await app?.refreshSavedAccountCopy()
    if shouldRemove, removed == false {
      parts.append("FORMA couldn’t confirm removal from this iPhone. Check for a saved account copy below.")
    }
    notice = parts.isEmpty ? nil : parts.joined(separator: " ")
    return confirmed
  }

  /// "Sign out everywhere": the account ends every session, this one included.
  func signOutEverywhere() async throws {
    guard let client, case .signedIn = phase else { return }
    try requireNoWorkoutInProgress("signing out")
    guard !busy else { throw actionInProgress }
    busy = true
    endingSession = true
    endedDuringOwnSignOut = false
    defer {
      busy = false
      endingSession = false
      endedDuringOwnSignOut = false
    }
    sessionGeneration &+= 1
    do {
      try await call { try await $0.signOutEverywhere() }
    } catch let failure as AccountFailure where failure.endsSession {
      // Already over at the account: finish signing out here.
      await client.endLocalSession()
    } catch {
      await settleSessionEndedMeanwhile()
      throw error
    }
    phase = .signedOut
    unconfirmedDeletionMember = nil
    notice = nil
    await app?.accountDidSignOut(removeLocalCopy: false)
    await app?.refreshSavedAccountCopy()
  }

  /// The account (or the sync engine) says this sign-in is over. The open
  /// workout, if there is one, is already saved in the member's copy; the root
  /// view explains what happened instead of the screen changing silently.
  func sessionEnded(_ reason: AccountSignOutReason) async {
    guard case .signedIn(let leaving) = phase else { return }
    guard !endingSession else {
      endedDuringOwnSignOut = true
      return
    }
    // A session that ends after a deletion request is not proof the deletion
    // happened (the link may never be used): keep the saved copy and say so.
    let deletionPending =
      reason == .sessionEnded
      && (unconfirmedDeletionMember == leaving.id
        || storage.map {
          AccountDeletionLedger.requestedAt(member: leaving.id, in: $0.directory) != nil
        } == true)
    unconfirmedDeletionMember = nil
    let hadWorkout = app?.workoutPresented == true || app?.workspace?.active != nil
    sessionGeneration &+= 1
    // Never clear a busy flag another action set.
    let ownsBusy = !busy
    if ownsBusy { busy = true }
    defer { if ownsBusy { busy = false } }
    phase = .signedOut
    await client?.endLocalSession()
    // A deleted account's saved copy goes with it, unless it holds changes the
    // account never received.
    let removed = await app?.accountDidSignOut(removeLocalCopy: reason == .accountDeleted) ?? false
    if reason == .accountDeleted, let storage {
      AccountDeletionLedger.clear(member: leaving.id, in: storage.directory)
    }
    deletionRequestedAt = nil
    notice = Self.signedOutNotice(reason, removedCopy: removed)
    if deletionPending, let text = notice {
      notice = "\(text) \(Self.unconfirmedDeletionNote)"
    }
    await app?.refreshSavedAccountCopy()
    if hadWorkout {
      // The workout screen is still closing; an alert raised now would be lost.
      Task { [weak self] in
        try? await Task.sleep(for: .milliseconds(600))
        self?.present(reason, hadWorkout: true, removedCopy: removed)
      }
    } else {
      present(reason, hadWorkout: false, removedCopy: removed)
    }
  }

  /// The note under Account while signed out after a sign-out the member did
  /// not ask for.
  static func signedOutNotice(_ reason: AccountSignOutReason, removedCopy: Bool) -> String? {
    switch reason {
    case .requested: nil
    case .accountChanged:
      "This session no longer matched your account, so you’ve been signed out. Your training is still saved on this iPhone."
    case .sessionEnded:
      "Your FORMA session ended, so you’ve been signed out. Your training is still saved on this iPhone; sign in again to keep syncing."
    case .accountDeleted:
      removedCopy
        ? "Your FORMA account was deleted. The saved copy of its training was removed from this iPhone."
        : "Your FORMA account was deleted. Some changes hadn’t reached the account, so this iPhone still has a saved copy; you can remove it below."
    }
  }

  /// Added to the session-ended note when a deletion request was outstanding:
  /// the app cannot tell whether it was finished elsewhere.
  static let unconfirmedDeletionNote =
    "If you finished deleting your account, in this app or on the website, you can remove this iPhone’s saved copy below."

  // MARK: Finishing a deletion

  /// Finishes a deletion with the link or code from the email, using this
  /// iPhone's own session (the emailed page needs a browser session the app
  /// does not share; App Review 5.1.1(v)). The member's saved copy is removed
  /// only after the account confirms the deletion, and only when nothing in it
  /// was waiting to be sent.
  func confirmDeletion(token: String) async throws {
    guard let client else { throw unavailable }
    guard case .signedIn(let leaving) = phase else {
      throw AccountFailure(
        kind: .rejected, message: "Sign in to the account you want to delete first.")
    }
    try requireNoWorkoutInProgress("deleting your account")
    guard !busy else { throw actionInProgress }
    busy = true
    endingSession = true
    endedDuringOwnSignOut = false
    defer {
      busy = false
      endingSession = false
    }
    let response: AccountResponse
    do {
      // Pinned to this member, like the sync engine's requests: a session that
      // changes hands meanwhile cannot delete the next member.
      response = try await client.workspace(
        AccountWire.confirmAccountDeletion(token: token), member: leaving.id)
    } catch WorkspaceTransportError.offline {
      try await settleLostDeletion(client, leaving: leaving, kind: .offline)
      return
    } catch WorkspaceTransportError.transient {
      try await settleLostDeletion(client, leaving: leaving, kind: .server)
      return
    } catch is CancellationError {
      try await settleLostDeletion(client, leaving: leaving, kind: .server)
      return
    }
    // A 5xx can come from the edge (Worker, Access, Tunnel) while the API
    // finishes the deletion, or from a hook that fails after it: the outcome
    // is unknown, exactly as with a lost reply (RA3-02).
    if (500..<600).contains(response.status) {
      try await settleLostDeletion(client, leaving: leaving, kind: .server, cause: .serverError)
      return
    }
    guard (200..<300).contains(response.status) else {
      let failure = AccountWire.deletionFailure(
        status: response.status, body: response.body, retryAfter: response.retryAfter)
      if failure.endsSession {
        endingSession = false
        await sessionEnded(failure.signOutReason)
        throw failure
      }
      if await settleSessionEndedMeanwhile() {
        throw AccountFailure(kind: failure.kind, message: Self.deletionSignedOutMeanwhileNotice)
      }
      throw failure
    }
    guard AccountWire.confirmsDeletion(response.body) else {
      // "Try again" cannot work once a held sign-out has run (RA3-06).
      let signedOut = await settleSessionEndedMeanwhile()
      throw AccountFailure(
        kind: .invalidResponse,
        message: signedOut
          ? Self.deletionSignedOutMeanwhileNotice
          : "FORMA didn’t confirm the deletion, so nothing was removed from this iPhone. Check your connection and try again."
      )
    }
    await finishDeletedAccount(client, leaving: leaving)
  }

  /// The deletion request went out but its answer was lost (timeout, dropped
  /// connection, cancellation): the account may already have deleted the
  /// account. Ask the account who this session belongs to now (RA-03).
  /// - No session: the session is over, but that is not proof of deletion (it
  ///   can also have expired or been revoked elsewhere). Sign out here, keep
  ///   this iPhone's copy, and say the outcome could not be confirmed. Only an
  ///   exact "User deleted" answer ever removes local data.
  /// - The same member: nothing was removed here and the session stays, but
  ///   the deletion may still be finishing at the account, so the copy does
  ///   not say the account still exists (RA2-03).
  /// - The check fails: nothing changes here; the outcome is unknown. A
  ///   sign-out the sync engine reported meanwhile still runs (RA2-04).
  /// Either way a later end of this session carries the deletion note.
  private func settleLostDeletion(
    _ client: AccountClient, leaving: AccountProfile, kind: AccountFailure.Kind,
    cause: LostDeletionCause = .dropped
  ) async throws {
    let current: AccountProfile?
    do {
      current = try await client.getSession()
    } catch {
      unconfirmedDeletionMember = leaving.id
      // The sync engine may have been told the session is over while this
      // request held `endingSession`; that sign-out is still owed (RA2-04).
      let signedOut = await settleSessionEndedMeanwhile()
      throw AccountFailure(
        kind: kind,
        message:
          "\(cause.opening), so this iPhone can’t tell whether your account was deleted. Nothing was removed here. "
          + (signedOut
            ? "You’ve been signed out; sign in again to check."
            : "Check again when you’re online.")
      )
    }
    guard let current else {
      await signOutUnconfirmedDeletion(client)
      throw AccountFailure(kind: kind, message: Self.unconfirmedDeletionSignOutNotice)
    }
    guard current.id == leaving.id else {
      endingSession = false
      await sessionEnded(.accountChanged)
      throw AccountFailure(
        kind: .accountChanged,
        message: "This session no longer matches your account. Sign in again.")
    }
    // Still signed in is not proof the account survives: a dropped request
    // can still be running at the account when this check arrives (RA2-03).
    unconfirmedDeletionMember = leaving.id
    if await settleSessionEndedMeanwhile() {
      throw AccountFailure(kind: kind, message: Self.deletionSignedOutMeanwhileNotice)
    }
    throw AccountFailure(
      kind: kind,
      message: cause == .dropped
        ? Self.lostDeletionStillSignedInNotice
        : "\(cause.opening). \(Self.stillSignedInTail)"
    )
  }

  /// Why a deletion's outcome is unknown.
  enum LostDeletionCause {
    /// No answer arrived (timeout, dropped connection, cancellation).
    case dropped
    /// FORMA, or the edge in front of it, answered with a 5xx.
    case serverError

    var opening: String {
      switch self {
      case .dropped: "The connection dropped before FORMA answered"
      case .serverError: "FORMA ran into a problem before it confirmed the deletion"
      }
    }
  }

  private static let stillSignedInTail =
    "FORMA still shows you signed in, so nothing was removed from this iPhone, but the deletion may still be finishing. Try again in a moment; if the code no longer works, send yourself a new deletion email."

  /// A lost deletion reply while FORMA still shows this member signed in.
  static let lostDeletionStillSignedInNotice =
    "\(LostDeletionCause.dropped.opening). \(stillSignedInTail)"

  /// A held sync sign-out ran while the deletion left the session in place:
  /// the member is signed out, so "try again" cannot be the next step.
  static let deletionSignedOutMeanwhileNotice =
    "Your FORMA session ended while the deletion was being checked, so you’ve been signed out and nothing was removed from this iPhone. Sign in again to check whether your account still exists; if it does, finish the deletion again."

  /// Sync reported the session over while another account action held
  /// `endingSession`, and the action left the session in place here: run the
  /// sign-out that report was owed instead of dropping it (RA2-04).
  /// True when it signed out.
  @discardableResult
  private func settleSessionEndedMeanwhile() async -> Bool {
    guard endedDuringOwnSignOut else { return false }
    endedDuringOwnSignOut = false
    endingSession = false
    await sessionEnded(.sessionEnded)
    return true
  }

  /// What the member is told when a lost deletion reply left the session gone
  /// but the deletion unconfirmed.
  static let unconfirmedDeletionSignOutNotice =
    "Your account may have been deleted, but FORMA couldn’t confirm it, so you’ve been signed out and this iPhone’s copy of its training was kept. Sign in again to check. If the account is gone, you can remove the copy below with “Remove saved account training from this iPhone”."

  /// A lost deletion reply, and the session is gone: sign out on this iPhone
  /// without removing anything and without claiming a deletion.
  private func signOutUnconfirmedDeletion(_ client: AccountClient) async {
    sessionGeneration &+= 1
    phase = .signedOut
    unconfirmedDeletionMember = nil
    await client.endLocalSession()
    _ = await app?.accountDidSignOut(removeLocalCopy: false)
    // The request stays on record: it may still be outstanding.
    deletionRequestedAt = nil
    interruption = nil
    notice = Self.unconfirmedDeletionSignOutNotice
    AccessibilityNotification.Announcement(Self.unconfirmedDeletionSignOutNotice).post()
    await app?.refreshSavedAccountCopy()
  }

  /// The account answered exactly "User deleted".
  private func finishDeletedAccount(_ client: AccountClient, leaving: AccountProfile) async {
    sessionGeneration &+= 1
    phase = .signedOut
    unconfirmedDeletionMember = nil
    await client.endLocalSession()
    let removed = await app?.accountDidSignOut(removeLocalCopy: true) ?? false
    if let storage { AccountDeletionLedger.clear(member: leaving.id, in: storage.directory) }
    deletionRequestedAt = nil
    interruption = nil
    let text = Self.signedOutNotice(.accountDeleted, removedCopy: removed)
    notice = text
    if let text { AccessibilityNotification.Announcement(text).post() }
    await app?.refreshSavedAccountCopy()
  }

  // MARK: Plumbing

  private func working(_ body: () async throws -> Void) async throws {
    guard !busy else { throw actionInProgress }
    busy = true
    defer { busy = false }
    try await body()
  }

  private var actionInProgress: AccountFailure {
    AccountFailure(
      kind: .rejected,
      message: "Another account action is still finishing. Try again in a moment.")
  }

  private func workoutInProgress(_ doing: String) -> AccountFailure {
    AccountFailure(
      kind: .rejected,
      message: "Finish or discard your workout in progress before \(doing).")
  }

  private func requireNoWorkoutInProgress(_ doing: String) throws {
    if app?.canSwitchAccount == false { throw workoutInProgress(doing) }
  }
}
