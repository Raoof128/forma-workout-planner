import AppIntents
import Foundation

/// A button press on the Lock Screen or in the Dynamic Island.
enum LiveActivityAction: Sendable, Equatable {
  case completeSet(sessionID: String, ownerEpoch: String, revision: Int)
  case skipRest(sessionID: String, ownerEpoch: String, revision: Int)

  var context: (sessionID: String, ownerEpoch: String, revision: Int) {
    switch self {
    case .completeSet(let id, let epoch, let revision), .skipRest(let id, let epoch, let revision):
      (id, epoch, revision)
    }
  }
}

/// Where the intents land. The app installs `handler` at launch; the widget extension never does,
/// so an intent that somehow ran there would do nothing. The extension never writes storage: the
/// system runs a `LiveActivityIntent` in the app's process, and the handler goes through the
/// model's own validated commit path.
@MainActor
enum LiveActivityActions {
  static var handler: (@MainActor (LiveActivityAction) async -> Void)?

  static func run(_ action: LiveActivityAction) async {
    await handler?(action)
  }
}

/// "Complete set": ticks the next unfinished set of the current exercise, as the in-app ✓ does.
struct CompleteSetIntent: LiveActivityIntent {
  static let title: LocalizedStringResource = "Complete set"
  static let description = IntentDescription("Marks the next set of your current exercise done.")
  static let isDiscoverable = false
  /// Runs without unlocking: after the iPhone's first unlock the training store opens while
  /// locked (`StoreProtection`, owner decision 2 December 2026), as for a set ticked on the
  /// Apple Watch. Before that first unlock the press does nothing (the app can't open the store).
  static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

  /// The workout the button was drawn for. A press after that workout ended does nothing.
  @Parameter(title: "Workout") var sessionID: String
  /// A session ID can be preserved by import; only this opaque epoch identifies its owner.
  @Parameter(title: "Training space", default: "") var ownerEpoch: String
  @Parameter(title: "Workout revision", default: -1) var revision: Int

  init() {}
  init(sessionID: String, ownerEpoch: String, revision: Int) {
    self.sessionID = sessionID
    self.ownerEpoch = ownerEpoch
    self.revision = revision
  }

  @MainActor
  func perform() async throws -> some IntentResult {
    await LiveActivityActions.run(
      .completeSet(sessionID: sessionID, ownerEpoch: ownerEpoch, revision: revision))
    return .result()
  }
}

/// "Skip rest": ends the running or paused rest, as the rest dock's Skip does.
struct SkipRestIntent: LiveActivityIntent {
  static let title: LocalizedStringResource = "Skip rest"
  static let description = IntentDescription("Ends the rest between sets.")
  static let isDiscoverable = false
  static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

  @Parameter(title: "Workout") var sessionID: String
  @Parameter(title: "Training space", default: "") var ownerEpoch: String
  @Parameter(title: "Workout revision", default: -1) var revision: Int

  init() {}
  init(sessionID: String, ownerEpoch: String, revision: Int) {
    self.sessionID = sessionID
    self.ownerEpoch = ownerEpoch
    self.revision = revision
  }

  @MainActor
  func perform() async throws -> some IntentResult {
    await LiveActivityActions.run(
      .skipRest(sessionID: sessionID, ownerEpoch: ownerEpoch, revision: revision))
    return .result()
  }
}
