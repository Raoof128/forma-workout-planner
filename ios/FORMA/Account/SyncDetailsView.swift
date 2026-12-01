import FORMACore
import SwiftUI

/// How syncing is going, "Sync now", and the website's two choices when the
/// account changed somewhere else.
struct SyncDetailsView: View {
  @Environment(AppModel.self) private var model
  @State private var working = false
  @State private var acknowledged = false
  @State private var confirmKeepLocal = false
  @State private var exporting = false
  @State private var document: WorkspaceDocument?
  @State private var exportName = "forma-unsynced-changes"
  @State private var error: String?

  var body: some View {
    Form {
      if let display = model.syncDisplay {
        Section {
          Label(display.title, systemImage: display.symbol)
            .font(.headline)
            .foregroundStyle(display.needsAttention ? FormaTheme.error : FormaTheme.primary)
            .accessibilityIdentifier("sync-status-title")
          Text(display.detail).font(.subheadline).foregroundStyle(FormaTheme.secondary)
          if let error { FormNotice(text: error, tone: .error) }
        }

        if case .conflict = model.syncStatus {
          conflict
        } else {
          Section {
            Button {
              Task {
                working = true
                await model.syncNow()
                working = false
              }
            } label: {
              HStack {
                Text("Sync now")
                if working { ProgressView() }
              }
            }
            .disabled(working)
            .accessibilityIdentifier("sync-now")
          } footer: {
            Text(
              "Every change is saved on this iPhone first, then sent to your account. Changes made offline wait and send when you’re back online. Changes from the website arrive when the app opens or you sync."
            )
          }
        }
      } else {
        Section { Text("You’re not signed in.") }
      }
    }
    .scrollContentBackground(.hidden).background(FormaTheme.canvas)
    .navigationTitle("Sync").navigationBarTitleDisplayMode(.inline)
    .fileExporter(
      isPresented: $exporting, document: document, contentType: .json,
      defaultFilename: exportName
    ) { result in
      if case .failure(let failure) = result {
        error = AppModel.failureMessage("The file couldn’t be saved. Try again.", failure)
      }
    }
    .onChange(of: exporting) { _, presented in if !presented { document = nil } }
    .confirmationDialog(
      "Replace your account with this iPhone’s copy?", isPresented: $confirmKeepLocal,
      titleVisibility: .visible
    ) {
      Button("Keep my version", role: .destructive) {
        Task {
          working = true
          let status = await model.resolveConflictKeepingLocal()
          working = false
          settle(status)
        }
      }
      .accessibilityIdentifier("sync-confirm-keep-local")
    } message: {
      Text(
        "Changes made on the other device since you last synced will be replaced by what’s on this iPhone. Export the account’s copy first to keep a backup of them."
      )
    }
  }

  /// The success haptic only when the chosen copy really is the account's now;
  /// otherwise a warning or failure, with the reason shown here as well as in
  /// the status above.
  private func settle(_ status: SyncStatus?) {
    switch status {
    case .idle:
      error = nil
      model.accountSucceeded()
    case .waiting, .saving:
      // Chosen and kept on this iPhone; it is sent when the account answers.
      error = nil
      model.haptic(.accountWarning)
    case .conflict:
      error = "Your account changed again on another device. Choose which copy to keep."
      model.haptic(.accountWarning)
    case .failed(let message):
      error = message
      model.haptic(.accountFailure)
    case .signedOut, nil:
      error = "That couldn’t be finished. Nothing was changed; try again."
      model.haptic(.accountFailure)
    }
  }

  @ViewBuilder
  private var conflict: some View {
    Section {
      Text(
        "Training data changed on another device. Reloading will replace your unsynced edits with the cloud copy."
      )
      Button {
        do {
          document = WorkspaceDocument(data: try model.exportData())
          exportName = "forma-unsynced-changes"
          exporting = true
        } catch {
          self.error = AppModel.exportFailureMessage(error)
        }
      } label: {
        Label("Export my unsynced changes", systemImage: "square.and.arrow.up")
      }
      .accessibilityIdentifier("sync-export-unsynced")
      Toggle(isOn: $acknowledged) {
        Text("I understand reloading replaces my unsynced edits.")
      }
      .toggleStyle(CheckboxToggleStyle())
      .accessibilityIdentifier("sync-acknowledge")
      Button("Reload cloud data", role: .destructive) {
        Task {
          working = true
          let status = await model.resolveConflictUsingAccount()
          working = false
          acknowledged = false
          settle(status)
        }
      }
      .disabled(!acknowledged || working)
      .accessibilityIdentifier("sync-reload-cloud")
    } header: {
      Text("Choose which copy to keep")
    }
    Section {
      // Keeping this iPhone's copy overwrites the account's for good (the
      // server keeps one copy), so its copy can be saved first.
      Button {
        guard let latest = model.syncConflict else { return }
        do {
          document = WorkspaceDocument(data: try WorkspaceExport.encode(latest.workspace))
          exportName = "forma-account-copy"
          exporting = true
        } catch {
          self.error = AppModel.exportFailureMessage(error)
        }
      } label: {
        Label("Export the account’s copy", systemImage: "square.and.arrow.up")
      }
      .disabled(working || model.syncConflict == nil)
      .accessibilityIdentifier("sync-export-account")
      Button("Keep my version…") { confirmKeepLocal = true }
        .disabled(working)
        .accessibilityIdentifier("sync-keep-local")
    } footer: {
      Text(
        "Sends this iPhone’s copy to your account instead, after you confirm. The other device’s changes are replaced, so export the account’s copy first if you may need them."
      )
    }
  }
}
