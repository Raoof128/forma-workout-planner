import FORMACore
import SwiftUI
import UniformTypeIdentifiers

struct YouView: View {
  @Environment(AppModel.self) private var model
  @Environment(\.calendar) private var calendar
  @Environment(\.dynamicTypeSize) private var textSize
  @Environment(\.openURL) private var openURL
  @AccessibilityFocusState private var widgetSharingFocused: Bool
  @State private var profilePresented = false
  @State private var exporting = false
  @State private var document: WorkspaceDocument?
  @State private var deleteConfirmation = false
  @State private var backupFilename = "forma-backup"
  @State private var authMode: AuthMode?

  var body: some View {
    @Bindable var model = model
    Form {
      trainingHeader

      if model.syncDisplay?.needsAttention == true {
        Section { SyncBanner().listRowInsets(EdgeInsets()).listRowBackground(Color.clear) }
      }

      trainingPreferences
      AccountSection(authMode: $authMode)
      trainingData

      Section {
        Picker("Appearance", selection: $model.appearance) {
          ForEach(AppearancePreference.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
        Picker("Motion", selection: $model.motion) {
          ForEach(MotionPreference.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
        Toggle("Haptics", isOn: $model.hapticsEnabled)
      } header: {
        Text("Appearance & feedback")
      } footer: {
        VStack(alignment: .leading, spacing: FormaSpacing.xs) {
          Text(
            "System follows Reduce Motion. Minimal uses brief fades. Off disables FORMA animations."
          )
          Text("Haptics signal saves, rest and errors. Your iPhone settings still apply.")
        }
      }

      Section {
        Toggle(
          "Share training with widgets",
          isOn: Binding(
            get: { model.widgets.sharing },
            set: { model.setWidgetSharing($0) }
          )
        )
        .id(YouFocus.widgetSharing)
        .accessibilityFocused($widgetSharingFocused)
        .accessibilityIdentifier("widget-sharing")
        if let status = model.widgets.status {
          Text(status).font(.footnote).foregroundStyle(FormaTheme.secondary)
            .accessibilityIdentifier("widget-status")
        }
      } header: {
        Text("Widgets")
      } footer: {
        Text(
          "Widgets show your next routine, saved set counts and weekly totals. They hide training details while locked. Sharing starts off for each training space."
        )
      }

      Section {
        Toggle("Show workout on Lock Screen", isOn: $model.liveActivityEnabled)
          .accessibilityIdentifier("live-activity-toggle")
        // HIG Writing: link to a setting rather than describe where it is.
        Button("Live Activity settings for FORMA") {
          if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        }
        .accessibilityHint("Opens FORMA in the Settings app.")
        .accessibilityIdentifier("open-app-settings")
      } header: {
        Text("Live Activities")
      } footer: {
        Text(
          "See your current set and rest timer on the Lock Screen and in the Dynamic Island. You can complete sets and skip rest while locked."
        )
      }

      Section("Support & credits") {
        if let url = URL(string: "mailto:raoof.r12@gmail.com?subject=FORMA%20iOS%20support") {
          Link(destination: url) { Label("Contact FORMA", systemImage: "envelope") }
        }
        NavigationLink(value: TrainingRoute.exerciseLibrary) {
          Label("Exercise sources & licences", systemImage: "text.book.closed")
        }
        NavigationLink(value: TrainingRoute.mediaCredits) {
          Label("Pictures, videos & font", systemImage: "photo.on.rectangle")
        }
        .accessibilityIdentifier("media-credits")
        Text(
          "Train within your ability. Stop if an exercise causes pain. FORMA is a personal training log and does not provide medical advice."
        )
        .font(.footnote).foregroundStyle(FormaTheme.secondary)
        Text("FORMA · \(Self.buildDescription)")
          .font(.caption).foregroundStyle(FormaTheme.secondary)
      }
    }
    .scrollContentBackground(.hidden).background(FormaTheme.canvas)
    .contentMargins(.top, FormaSpacing.sm, for: .scrollContent)
    .formaTabRoot(.you)
    .modifier(YouFocusReveal(focus: $widgetSharingFocused))
    .navigationTitle("You").navigationBarTitleDisplayMode(.inline)
    .sheet(isPresented: $profilePresented) { ProfileEditor().protectWidgetNavigation() }
    .sheet(item: $authMode) { mode in
      AuthFlowView(mode: mode).environment(model).protectWidgetNavigation()
    }
    // Only an account has anything to refresh; a guest gets no pull spinner.
    .modifier(SyncRefresh(enabled: model.isSignedIn))
    .protectWidgetNavigation(while: exporting)
    .fileExporter(
      isPresented: $exporting, document: document, contentType: .json,
      defaultFilename: backupFilename
    ) { result in
      if case .failure(let error) = result {
        // The system's own wording explains nothing here; FORMA says it in its words.
        model.reportFailure(
          "Backup not exported",
          AppModel.failureMessage(
            "The backup couldn’t be saved to the place you chose. Try again, or choose another place.",
            error))
      }
    }
    .onChange(of: exporting) { _, presented in
      // The system sets this to false after finishing or cancelling the export.
      // Release the temporary personal-data snapshot in either case.
      if !presented { document = nil }
    }
    .alert("Delete local training data?", isPresented: $deleteConfirmation) {
      Button("Keep my training", role: .cancel) {}
      Button("Delete training data", role: .destructive) {
        Task { await model.deleteLocalData() }
      }
    } message: {
      Text(
        "This deletes your guest routines, workouts, active session and profile. Export a backup first to keep a copy. Account training, exported files and workouts saved to Apple Health are unaffected."
      )
    }
  }

  private var trainingHeader: some View {
    Section {
      HStack(spacing: FormaSpacing.md) {
        VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
          Text(model.workspace?.profile.name ?? "Training profile")
            .font(FormaDisplayFont.font(size: 36, relativeTo: .largeTitle))
            .foregroundStyle(FormaTheme.primary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
          // The open store identifies whose training this is. Only Sync
          // knows whether the latest changes have reached the account.
          Text(model.isSignedIn ? "FORMA account" : "Saved on this iPhone")
            .font(.subheadline).foregroundStyle(FormaTheme.secondary)
        }
        if !textSize.isAccessibilitySize {
          Spacer(minLength: 0)
          FormaMark().fill(FormaTheme.accent).frame(width: 44, height: 44)
            .accessibilityHidden(true)
        }
      }
      .accessibilityElement(children: .contain)
      .listRowBackground(Color.clear)
      .id(TabScrollAnchor.top)
    }
  }

  private var trainingPreferences: some View {
    Section {
      Button {
        profilePresented = true
      } label: {
        VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
          Text("Profile & weekly goal")
          if let profile = model.workspace?.profile {
            Text(
              "\(countPhrase(profile.goal, "workout")) · Default rest \(restText(profile.restSeconds))"
            )
            .font(.subheadline).monospacedDigit().foregroundStyle(FormaTheme.secondary)
            .fixedSize(horizontal: false, vertical: true)
          }
        }
        .multilineTextAlignment(.leading)
      }
      NavigationLink(value: TrainingRoute.trainingDays) {
        AdaptiveRow {
          Text("Training days")
        } trailing: {
          if let days = model.workspace?.schedule {
            Text(Self.daySummary(days, symbols: calendar.shortStandaloneWeekdaySymbols))
              .font(.subheadline).foregroundStyle(FormaTheme.secondary)
              .fixedSize(horizontal: false, vertical: true)
              .accessibilityLabel(Self.daySummary(days, symbols: calendar.standaloneWeekdaySymbols))
          }
        }
      }
      TrainingGuide()
    } footer: {
      Text("Weights are in kilograms. Dates use Sydney time and weeks start on Monday.")
    }
  }

  static func daySummary(_ days: [Int], symbols: [String]) -> String {
    // The training schedule starts on Monday. Calendar symbols start on Sunday.
    let mondayFirst = Array(symbols.dropFirst()) + Array(symbols.prefix(1))
    let selected = mondayFirst.enumerated().compactMap { day, name in
      days.contains(day) ? name : nil
    }
    if selected.isEmpty { return "None selected" }
    if selected.count == 7 { return "Every day" }
    return selected.joined(separator: ", ")
  }

  private var trainingData: some View {
    Section {
      NavigationLink(value: TrainingRoute.privacy) {
        Label("Privacy & your data", systemImage: "hand.raised")
      }
      Button {
        do {
          document = WorkspaceDocument(data: try model.exportData())
          backupFilename = Self.backupFilename()
          exporting = true
        } catch {
          model.reportFailure(
            "Backup not exported",
            AppModel.failureMessage("FORMA couldn’t prepare the backup. Try again.", error))
        }
      } label: {
        Label("Export training backup", systemImage: "square.and.arrow.up")
      }
      .disabled(model.busy)
      if !model.isSignedIn {
        Button("Delete training data on this iPhone", role: .destructive) {
          deleteConfirmation = true
        }
        .disabled(model.busy)
      }
    } header: {
      Text(model.isSignedIn ? "Privacy & backups" : "Guest data & privacy")
    } footer: {
      VStack(alignment: .leading, spacing: FormaSpacing.xs) {
        if model.isSignedIn {
          Text(
            "Changes save on this iPhone first. Check Sync for updates. Open Privacy & account to sign out or request account deletion."
          )
        } else {
          Text(
            "Guest training is excluded from automatic device backups. Export a copy before changing phones or deleting FORMA."
          )
        }
        Text("Exports can include notes and Apple Watch summaries. Save them somewhere private.")
      }
    }
  }

  private static func backupFilename() -> String {
    // A localized date template can insert slashes, which are path separators.
    // Keep the training date in Sydney while giving Files a portable filename.
    let dateStyle = Date.ISO8601FormatStyle(
      dateSeparator: .dash, timeZone: TrainingDate.calendar.timeZone
    ).year().month().day()
    return "forma-backup-\(Date.now.formatted(dateStyle))"
  }

  /// The bundle's version never changes while the app runs, so read it once
  /// instead of on every render of this form.
  private static let buildDescription: String = {
    let version =
      Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
      ?? "—"
    let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
    return "\(version) (\(build))"
  }()
}

/// Pull to refresh for a signed-in account only. Switching it changes the
/// form's identity, which happens only on sign-in or sign-out.
private struct SyncRefresh: ViewModifier {
  @Environment(AppModel.self) private var model
  let enabled: Bool

  func body(content: Content) -> some View {
    if enabled {
      content.refreshable { await model.syncNow() }
    } else {
      content
    }
  }
}

/// Scrolls the You screen to a control another part of the app pointed at (the
/// widget consent toggle), moves VoiceOver there, then forgets the request.
private struct YouFocusReveal: ViewModifier {
  @Environment(TrainingNavigation.self) private var navigation
  @Environment(\.formaMotion) private var motion
  var focus: AccessibilityFocusState<Bool>.Binding

  func body(content: Content) -> some View {
    ScrollViewReader { proxy in
      content.task(id: navigation.youFocus) {
        guard let target = navigation.youFocus else { return }
        // Let the form lay out first: this also runs as the tab opens.
        try? await Task.sleep(for: .milliseconds(150))
        guard !Task.isCancelled else { return }
        withFormaAnimation(motion, FormaMotion.navigation) {
          proxy.scrollTo(target, anchor: .center)
        }
        if target == .widgetSharing { focus.wrappedValue = true }
        navigation.youFocus = nil
      }
    }
  }
}

/// A rest length as people say it: "90 sec", "2 min", "2 min 30 sec".
func restText(_ seconds: Int) -> String {
  Duration.seconds(seconds).formatted(
    .units(allowed: [.minutes, .seconds], width: .abbreviated))
}

struct ProfileEditor: View {
  @Environment(AppModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @State private var draft = ProfileEditorState()
  @State private var confirmingDiscard = false
  @FocusState private var nameFocused: Bool

  var body: some View {
    // Trimming and counting the name allocates; do it once per keystroke, not
    // once for each of the three places that read the result.
    @Bindable var draft = draft
    let problem = draft.invalid
    NavigationStack {
      Form {
        Section("Your training profile") {
          TextField("Display name", text: $draft.name).textContentType(.nickname)
            .focused($nameFocused)
            .submitLabel(.done)
            .onSubmit { nameFocused = false }
            .accessibilityIdentifier("profile-name")
          Stepper(
            "Weekly goal: \(countPhrase(draft.goal, "workout"))", value: $draft.goal, in: 1...7
          )
          .accessibilityIdentifier("profile-goal")
          // Rests are long jumps (90 s to 3 min), not small steps, so a menu
          // of common values replaces a 118-step stepper (HIG Steppers).
          Picker("Default rest", selection: $draft.rest) {
            ForEach(Self.restChoices(including: draft.rest), id: \.self) { seconds in
              Text(restText(seconds)).tag(seconds)
            }
          }
          .pickerStyle(.menu)
          .accessibilityIdentifier("profile-rest")
        }
        if let problem {
          Section { Text(problem).font(.footnote).foregroundStyle(FormaTheme.primary) }
        }
        if let failure = draft.failure {
          Section {
            Label {
              Text(failure).foregroundStyle(FormaTheme.primary)
            } icon: {
              Image(systemName: "exclamationmark.circle").foregroundStyle(FormaTheme.error)
            }
            .font(.subheadline).accessibilityIdentifier("profile-save-error")
          }
        }
        VStack(alignment: .leading, spacing: FormaSpacing.xs) {
          Text("New workouts use the default rest unless an exercise has its own rest time.")
          Text(
            model.isSignedIn
              ? "Profile changes save on this iPhone before syncing to your account."
              : "Your profile is stored on this iPhone."
          )
        }
        .font(.footnote).foregroundStyle(FormaTheme.secondary)
      }
      .disabled(model.busy)
      .navigationTitle("Your profile").navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") {
            if draft.changed { confirmingDiscard = true } else { dismiss() }
          }
          .disabled(model.busy || draft.saving).accessibilityIdentifier("cancel-profile")
        }
        ToolbarItem(placement: .confirmationAction) {
          Button(draft.saving ? "Saving…" : "Save") {
            Task { await save() }
          }
          .disabled(
            model.busy || draft.saving || problem != nil
              || (!draft.changed && !draft.needsAccountRetry)
          )
          .accessibilityIdentifier("save-profile")
        }
        ToolbarItemGroup(placement: .keyboard) {
          Spacer()
          Button("Done") { nameFocused = false }
        }
      }
    }
    .interactiveDismissDisabled(draft.changed || model.busy || draft.saving)
    .confirmationDialog(
      "Discard your profile changes?", isPresented: $confirmingDiscard, titleVisibility: .visible
    ) {
      Button("Discard changes", role: .destructive) { dismiss() }
        .accessibilityIdentifier("discard-profile-changes")
    }
    .onAppear {
      if let profile = model.workspace?.profile {
        draft.load(profile, owner: model.storeIdentity)
      }
    }
  }

  /// Common rests, plus a saved value that isn't one of them (the website
  /// allows any 10 to 600 seconds), so the menu never shows a blank.
  static func restChoices(including current: Int) -> [Int] {
    let common = [30, 45, 60, 75, 90, 120, 150, 180, 240, 300, 600]
    return common.contains(current) ? common : (common + [current]).sorted()
  }

  private func save() async {
    let shouldDismiss = await draft.save(in: model) { updatedName in
      if let accountName = model.account.profile?.name, accountName != updatedName {
        try await model.account.call { try await $0.updateName(updatedName) }
        await model.account.refreshSession()
      }
    }
    if shouldDismiss { dismiss() }
  }
}

struct WorkspaceDocument: FileDocument {
  static let readableContentTypes: [UTType] = [.json]
  var data: Data
  init(data: Data) { self.data = data }
  init(configuration: ReadConfiguration) throws {
    guard let data = configuration.file.regularFileContents else {
      throw CocoaError(.fileReadCorruptFile)
    }
    self.data = data
  }
  func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
    FileWrapper(regularFileWithContents: data)
  }
}

struct NativePrivacyView: View {
  @State private var notice: LegalNotice?
  @State private var unavailable = false
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        if let notice {
          Text(notice.title).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
          Text("Version \(notice.version) · \(notice.effective)").font(.caption).foregroundStyle(
            FormaTheme.secondary)
          Text(notice.summary).font(.headline)
          ForEach(Array(notice.blocks.enumerated()), id: \.offset) { _, block in
            if let heading = block.h ?? block.h3 {
              Text(heading).font(.title3.bold()).padding(.top, 8)
                .accessibilityAddTraits(.isHeader)
            }
            if let paragraph = block.p { Text(paragraph) }
            if let items = block.ul {
              ForEach(items, id: \.self) { item in
                HStack(alignment: .top) {
                  Text("•").accessibilityHidden(true)
                  Text(item)
                }
                .accessibilityElement(children: .combine)
              }
            }
          }
        } else if unavailable {
          Text(
            "This build couldn't open the bundled privacy notice. Your training is stored on this iPhone. If you sign in to a FORMA account, your name, email address and workout records are also sent to and stored in that account; no advertising or analytics runs in this native build. Contact raoof.r12@gmail.com for help."
          )
        } else {
          ProgressView("Opening privacy notice…")
        }
      }.padding(24).textSelection(.enabled)
    }
    .background(FormaTheme.canvas)
    .navigationTitle("Privacy & your data").navigationBarTitleDisplayMode(.inline)
    .task {
      do {
        guard let url = Bundle.main.url(forResource: "legal", withExtension: "json") else {
          throw AppFailure("Missing privacy notice")
        }
        notice = try JSONDecoder().decode(LegalBundle.self, from: Data(contentsOf: url))
          .nativeGuestNotice
      } catch { unavailable = true }
    }
  }
}

private struct LegalBundle: Decodable { var nativeGuestNotice: LegalNotice }
private struct LegalNotice: Decodable {
  var title: String
  var version: String
  var effective: String
  var summary: String
  var blocks: [LegalBlock]
}
private struct LegalBlock: Decodable {
  var h: String?
  var h3: String?
  var p: String?
  var ul: [String]?
}
