import FORMACore
import SwiftUI

/// Counts, sync status, export, and "Bring your phone training".
struct TrainingDataView: View {
  @Environment(AppModel.self) private var model
  @State private var exporting = false
  @State private var document: WorkspaceDocument?
  @State private var error: String?
  @State private var message: String?
  @State private var offer: PhoneTrainingOffer = .none
  @State private var phone: Workspace?
  @State private var reviewing = false

  var body: some View {
    let workspace = model.workspace
    Form {
      if let display = model.syncDisplay {
        Section {
          NavigationLink(value: TrainingRoute.syncDetails) {
            LabeledContent {
              Text(display.title).foregroundStyle(
                display.needsAttention ? FormaTheme.error : FormaTheme.secondary)
            } label: {
              Label("Workout data", systemImage: display.symbol)
            }
          }
        } header: {
          Text("Routines and completed sessions saved to your member account.")
            .textCase(nil)
        }
      }

      Section {
        LabeledContent("Routines", value: "\(workspace?.routines.count ?? 0)")
        LabeledContent("Workouts", value: "\(workspace?.history.count ?? 0)")
        LabeledContent("Training days", value: "\(workspace?.schedule.count ?? 0)")
      }
      .accessibilityIdentifier("training-counts")

      Section {
        Button {
          exportCopy()
        } label: {
          Label("Export my data", systemImage: "square.and.arrow.up")
        }
        .disabled(workspace == nil)
        .accessibilityIdentifier("training-export")
        if let message { FormNotice(text: message, tone: .success) }
        if let error { FormNotice(text: error, tone: .error) }
      }

      switch offer {
      case .none: EmptyView()
      case .importedHere:
        Section {
          Text(
            "This iPhone’s local training is assigned to this account. Check Sync for any changes waiting to send."
          )
        }
      case .importedElsewhere:
        Section {
          Text(
            "This iPhone’s local training was already brought into another account, so it is not offered again."
          )
        }
      case .reservedElsewhere:
        Section {
          Text(
            "An import of this iPhone’s training was started for another account. It can only be reviewed and retried in that account."
          )
        }
      case .unavailable(let message):
        Section {
          FormNotice(text: message, tone: .error)
          Button("Try again") { Task { await loadOffer() } }
            .accessibilityIdentifier("phone-training-retry")
        }
      case .available(let summary), .reservedHere(let summary):
        Section {
          VStack(alignment: .leading, spacing: 8) {
            Text("Bring your phone training").font(.headline)
            if case .reservedHere = offer {
              Text(
                "An earlier import is reserved for this account and may already have changed its training. Save a fresh account copy and review the counts before retrying."
              )
              .font(.subheadline).foregroundStyle(FormaTheme.secondary)
            }
            Text(
              "This iPhone has training recorded before you signed in. Review the counts before bringing it into this account. The training on this iPhone stays in place."
            )
            .font(.subheadline).foregroundStyle(FormaTheme.secondary)
            Text(
              "\(summary.routines == 1 ? "1 routine" : "\(summary.routines) routines") · \(AccountProfileView.workouts(summary.workouts))"
                + (summary.workoutInProgress ? " · 1 in progress" : "")
            )
            .font(.subheadline.weight(.semibold))
          }
          Button("Review phone training") { reviewing = true }
            .accessibilityIdentifier("phone-training-review")
        } header: {
          Text("Training found on this iPhone")
        }
      }
    }
    .scrollContentBackground(.hidden).background(FormaTheme.canvas)
    .navigationTitle("Training data").navigationBarTitleDisplayMode(.inline)
    // Read-only apart from the export; only an export in progress holds a
    // widget link back.
    .protectWidgetNavigation(while: exporting)
    .task { await loadOffer() }
    .navigationDestination(isPresented: $reviewing) {
      if let summary = reviewSummary, let phone {
        PhoneTrainingReview(summary: summary, phone: phone) {
          reviewing = false
          message = "Your phone training was brought into your account."
          Task { await loadOffer() }
        }
      }
    }
    .fileExporter(
      isPresented: $exporting, document: document, contentType: .json,
      defaultFilename: "forma-account-export"
    ) { result in
      if case .failure(let failure) = result {
        error = AppModel.failureMessage("The export couldn’t be saved. Try again.", failure)
      } else {
        message = "Your account data export is ready."
      }
    }
    .onChange(of: exporting) { _, presented in if !presented { document = nil } }
  }

  private func loadOffer() async {
    let result = await model.loadPhoneTraining()
    offer = result.offer
    phone = result.workspace
  }

  private var reviewSummary: PhoneTrainingSummary? {
    switch offer {
    case .available(let summary), .reservedHere(let summary): summary
    default: nil
    }
  }

  private func exportCopy() {
    error = nil
    message = nil
    do {
      document = WorkspaceDocument(data: try model.exportData())
      exporting = true
    } catch {
      self.error = AppModel.exportFailureMessage(error)
    }
  }
}

/// The decision belongs to this guest snapshot and this signed-in session.
/// It never grants permission for another import or for future Watch workouts.
struct PhoneWatchImport: Equatable {
  let count: Int
  private let email: String?
  private let guestRevision: Int
  private let member: String?
  private let generation: Int

  init(phone: Workspace, profile: AccountProfile?, member: String?, generation: Int) {
    count = phone.history.reduce(into: 0) { count, workout in
      if workout.watch != nil { count += 1 }
    }
    guestRevision = phone.revision
    self.member = member
    self.generation = generation
    if let profile, profile.id == member, !profile.id.isEmpty,
      !profile.email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    {
      email = profile.email
    } else {
      email = nil
    }
  }

  var summaryCount: String {
    count == 1 ? "1 Apple Watch summary" : "\(count) Apple Watch summaries"
  }

  var consentText: String? {
    guard count > 0, let email else { return nil }
    return
      "I agree to send \(summaryCount) to my FORMA account (\(email)) for my workout history and progress."
  }

  func missingRequirement(copyReady: Bool, acknowledged: Bool, approval: Self?) -> String? {
    if !copyReady { return "Save a copy of your account data first." }
    if !acknowledged { return "Tick the box once you’ve reviewed the counts." }
    guard count > 0 else { return nil }
    guard email != nil else { return "Reopen the review to confirm your FORMA account." }
    guard approval == self else { return "Review the Apple Watch data and agree to include it." }
    return nil
  }
}

/// Review the guest snapshot, save a copy of the account and confirm replacement.
struct PhoneTrainingReview: View {
  @Environment(AppModel.self) private var model
  let summary: PhoneTrainingSummary
  let phone: Workspace
  let finished: () -> Void

  @State private var exporting = false
  @State private var document: WorkspaceDocument?
  @State private var savedCopyRevision: Int?
  @State private var copyReady = false
  @State private var acknowledged = false
  @State private var watchApproval: PhoneWatchImport?
  @State private var confirming = false
  @State private var working = false
  @State private var error: String?

  private var watchImport: PhoneWatchImport {
    PhoneWatchImport(
      phone: phone, profile: model.account.profile, member: model.activeMember,
      generation: model.syncGeneration)
  }

  private var canSave: Bool {
    if case .idle = model.syncStatus { return model.workspace != nil }
    return false
  }

  var body: some View {
    let watch = watchImport
    let replaceMissing = watch.missingRequirement(
      copyReady: copyReady, acknowledged: acknowledged, approval: watchApproval)
    Form {
      Section {
        Text(
          "This replaces the current cloud training copy with the training on this iPhone. The training on this iPhone stays unchanged."
        )
        LabeledContent("Routines", value: "\(summary.routines)")
        LabeledContent("Workouts", value: "\(summary.workouts)")
        if summary.workoutInProgress {
          LabeledContent("Workout in progress", value: "1")
        }
      } header: {
        Text("Confirm training data")
      }

      if watch.count > 0 {
        Section {
          Text(
            "Each summary includes active time and may include average and peak heart rate and active energy."
          )
          .font(.subheadline).foregroundStyle(FormaTheme.secondary)
          if let consentText = watch.consentText {
            Toggle(
              isOn: Binding(
                get: { watchApproval == watch },
                set: { watchApproval = $0 ? watch : nil })
            ) {
              Text(verbatim: consentText).privacySensitive()
            }
            .toggleStyle(CheckboxToggleStyle())
            .disabled(working)
            .accessibilityIdentifier("phone-training-watch-consent")
          } else {
            Text("Reopen the review to confirm your FORMA account.")
          }
        } header: {
          Text("Apple Watch data")
        } footer: {
          Text("This import includes all summaries. Go back to cancel the import.")
        }
      }

      Section {
        Button {
          Task { await saveCopy() }
        } label: {
          Label(
            copyReady ? "Account copy saved" : "Save a copy of my account data first",
            systemImage: copyReady ? "checkmark.circle" : "square.and.arrow.down")
        }
        .disabled(!canSave || working)
        .accessibilityIdentifier("phone-training-save-copy")
      } footer: {
        if !canSave {
          Text(
            "Your account must be up to date before it can be copied. Open Sync to finish saving first."
          )
        } else {
          Text("Keep this file somewhere safe. It is the only way back if you change your mind.")
        }
      }

      Section {
        Toggle(isOn: $acknowledged) {
          Text("I reviewed the counts and saved a copy of my current cloud training data.")
        }
        .toggleStyle(CheckboxToggleStyle())
        .accessibilityIdentifier("phone-training-acknowledge")
        if let error { FormNotice(text: error, tone: .error) }
        SubmitButton(
          title: "Replace account with this iPhone’s training", working: working,
          identifier: "phone-training-import", hint: replaceMissing
        ) {
          confirming = true
        }
        .disabled(replaceMissing != nil || working)
        if let missing = replaceMissing, !working {
          Text(missing).font(.footnote).foregroundStyle(FormaTheme.secondary)
            .accessibilityIdentifier("phone-training-reason")
        }
      }
    }
    .scrollContentBackground(.hidden).background(FormaTheme.canvas)
    .navigationTitle("Bring your phone training").navigationBarTitleDisplayMode(.inline)
    // A review the member has started holds a widget link back.
    .protectWidgetNavigation(
      while: exporting || copyReady || acknowledged || watchApproval != nil || confirming || working
    )
    .onDisappear { watchApproval = nil }
    .fileExporter(
      isPresented: $exporting, document: document, contentType: .json,
      defaultFilename: "forma-account-copy-before-import"
    ) { result in
      switch result {
      case .success: copyReady = true
      case .failure(let failure):
        copyReady = false
        error = AppModel.failureMessage("The copy couldn’t be saved. Try again.", failure)
      }
    }
    .onChange(of: exporting) { _, presented in if !presented { document = nil } }
    .confirmationDialog(
      "Replace your account’s training with this iPhone’s?", isPresented: $confirming,
      titleVisibility: .visible
    ) {
      Button("Replace account training", role: .destructive) { Task { await bringIn() } }
        .accessibilityIdentifier("phone-training-confirm")
      if watch.count > 0 {
        Button("Cancel", role: .cancel) { watchApproval = nil }
      }
    } message: {
      if watch.count > 0 {
        Text(
          "This replaces your account’s routines and workouts and syncs \(watch.summaryCount) to your FORMA account. You saved a copy first."
        )
      } else {
        Text(
          "Your account’s current routines and workouts will be replaced. You saved a copy first.")
      }
    }
  }

  /// The copy and the revision it was taken at go together: the import is
  /// pinned to that revision and refuses if the account has moved on since.
  private func saveCopy() async {
    error = nil
    copyReady = false
    guard let revision = await model.reviewedAccountRevision() else {
      error = "Your account has not been downloaded on this device yet."
      return
    }
    do {
      document = WorkspaceDocument(data: try model.exportData())
      savedCopyRevision = revision
      exporting = true
    } catch {
      self.error = AppModel.exportFailureMessage(error)
    }
  }

  private func bringIn() async {
    guard !working else { return }
    // The account can change while the confirmation is up. Recheck before
    // bringPhoneTraining reserves the guest data or changes the member store.
    if let reason = watchImport.missingRequirement(
      copyReady: copyReady, acknowledged: acknowledged, approval: watchApproval)
    {
      error = reason
      return
    }
    working = true
    defer {
      watchApproval = nil
      working = false
    }
    error = nil
    let status = await model.bringPhoneTraining(phone, reviewedRevision: savedCopyRevision)
    switch status {
    case .idle:
      model.accountSucceeded()
      finished()
    case .waiting:
      // Replaced here; the upload waits for a connection.
      model.accountSucceeded()
      finished()
    case .failed(let message):
      error = message
      copyReady = false
      acknowledged = false
      model.haptic(.accountWarning)
    case .conflict:
      error = "Your account changed on another device. Review it in Sync, then try again."
      model.haptic(.accountWarning)
    case .saving, .signedOut:
      error =
        "FORMA couldn’t finish bringing your training into the account. Nothing was lost; try again."
      model.haptic(.accountFailure)
    }
  }
}
