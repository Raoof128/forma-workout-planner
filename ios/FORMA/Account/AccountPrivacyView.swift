import FORMACore
import SwiftUI

/// Where your data lives, signing out, and deleting the account.
struct AccountPrivacyView: View {
  @Environment(AppModel.self) private var model
  @State private var confirmSignOut = false
  @State private var signingOut = false
  @State private var deleteOpen = false
  @State private var finishOpen = false
  @State private var error: String?

  private var origin: URL? { model.account.origin }

  var body: some View {
    Form {
      Section {
        AdaptiveRow {
          Label("Cloud workout storage", systemImage: "icloud")
        } trailing: {
          Text(model.syncDisplay?.title ?? "")
            .font(.subheadline.weight(.semibold)).foregroundStyle(FormaTheme.accent)
        }
        Text(
          "Your workout data is attached to your signed-in account. Signing out does not delete it. Account deletion removes active account data; operational backups follow the service retention schedule."
        )
        .font(.subheadline)
        Text(
          "This iPhone keeps a saved copy of your training so FORMA works offline. Signing out leaves that copy on this iPhone, ready for next time. Choose “Sign out and remove from this iPhone” to delete it. If some changes haven’t been sent yet, FORMA keeps the copy so they aren’t lost, and you can remove it from the Account section after signing out."
        )
        .font(.subheadline).foregroundStyle(FormaTheme.secondary)
      } header: {
        Text("Your data, your call")
      }

      Section {
        NavigationLink(value: TrainingRoute.privacy) {
          Label("Privacy notice for this app", systemImage: "hand.raised")
        }
        if let origin {
          Link(destination: accountWebsite(origin, fragment: "privacy")) {
            Label("Privacy Policy (website)", systemImage: "safari")
          }
          Link(destination: accountWebsite(origin, fragment: "terms")) {
            Label("Terms of Use (website)", systemImage: "safari")
          }
        }
      }

      Section {
        if let error { FormNotice(text: error, tone: .error) }
        Button {
          confirmSignOut = true
        } label: {
          HStack {
            Text("Sign out")
            if signingOut { ProgressView() }
          }
        }
        .disabled(signingOut)
        .accessibilityIdentifier("account-sign-out")
      } header: {
        Text("Sign out")
      } footer: {
        Text("End this session on this iPhone.")
      }

      Section {
        if let requestedAt = model.account.deletionRequestedAt {
          FormNotice(
            text:
              "Deletion requested \(Self.time(requestedAt)). To finish, copy the link or code from the email and choose Finish deletion from email. It works for an hour. Until you finish, your account stays active.",
            tone: .info, identifier: "account-delete-pending")
        } else {
          Text(
            "You’ll need to confirm your password and type DELETE. A confirmation link and code then go to your email; your account remains active until you use one, here or on the website."
          )
          .font(.subheadline)
        }
        Button(
          model.account.deletionRequestedAt == nil
            ? "Review account deletion" : "Send the confirmation email again",
          role: .destructive
        ) { deleteOpen = true }
        .accessibilityIdentifier("account-delete-review")
        Button("Finish deletion from email") { finishOpen = true }
          .accessibilityIdentifier("account-delete-finish")
      } header: {
        Text("Delete account")
      } footer: {
        Text("Request removal of your account and active workout data.")
      }
    }
    .scrollContentBackground(.hidden).background(FormaTheme.canvas)
    .navigationTitle("Privacy & account").navigationBarTitleDisplayMode(.inline)
    .task { model.account.refreshDeletionRequest() }
    .confirmationDialog(
      "Sign out of FORMA?", isPresented: $confirmSignOut, titleVisibility: .visible
    ) {
      Button("Sign out") { Task { await signOut(removing: false) } }
        .accessibilityIdentifier("account-sign-out-confirm")
      Button("Sign out and remove from this iPhone", role: .destructive) {
        Task { await signOut(removing: true) }
      }
      .accessibilityIdentifier("account-sign-out-remove")
    } message: {
      Text(
        removalMessage
      )
    }
    .sheet(isPresented: $deleteOpen) { DeleteAccountSheet().protectWidgetNavigation() }
    .sheet(isPresented: $finishOpen) { FinishDeletionSheet().protectWidgetNavigation() }
  }

  /// What the sign-out dialog promises, which depends on whether anything is
  /// still waiting to be sent. Removal only happens when nothing is.
  /// Short on purpose: the section above explains the saved copy in full.
  private var removalMessage: String {
    if case .idle = model.syncStatus {
      return "Your training stays in your account. “Sign out and remove from this iPhone” also deletes the copy here."
    }
    return "Your training stays in your account. Some changes haven’t been sent, so the copy here is kept either way."
  }

  /// Sydney time in the website's long form, like every other account date.
  private static func time(_ date: Date) -> String { AccountDates.moment(date) }

  private func signOut(removing: Bool) async {
    signingOut = true
    defer { signingOut = false }
    error = nil
    do {
      try await model.account.signOut(removeLocalCopy: removing)
      model.accountSucceeded(.accountRemoved)
    } catch {
      self.error = error.accountMessage
      model.haptic(error.accountHaptic)
    }
  }
}

private struct DeleteAccountSheet: View {
  @Environment(AppModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @State private var password = ""
  @State private var phrase = ""
  @State private var working = false
  @State private var error: String?
  @State private var requested = false
  @State private var errorRevision = 0
  @FocusState private var focus: Field?

  private enum Field { case password, phrase }

  /// A stray space from the keyboard does not count against the phrase.
  private var phraseMatches: Bool { phrase.trimmingCharacters(in: .whitespaces) == "DELETE" }
  private var canDelete: Bool { !password.isEmpty && phraseMatches }

  /// Why the button is dimmed, shown under it and read as its hint.
  private var missing: String? {
    if password.isEmpty { return "Enter your password first." }
    if !phraseMatches { return "Type DELETE to confirm." }
    return nil
  }


  var body: some View {
    NavigationStack {
      Form {
        if requested {
          Section {
            FormNotice(
              text: "Confirmation email sent. Your account remains active until you confirm.",
              tone: .success, identifier: "account-delete-sent")
            Text(
              "To finish, copy the link or the code from the email, then choose Finish deletion from email in Privacy & account. You can also open the link in a browser and sign in there. It works for an hour. Until you finish, you stay signed in and your training is unchanged."
            )
            .font(.subheadline)
          }
          Section { Button("Close") { dismiss() } }
        } else {
          Section {
            VStack(alignment: .leading, spacing: 6) {
              Text("Once you use the emailed link, this is permanent:")
                .font(.subheadline.weight(.semibold))
              ForEach(DeletionConsequences.lines, id: \.self) { line in
                Label(line, systemImage: "minus.circle")
                  .labelStyle(.titleAndIcon).font(.subheadline)
              }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("account-delete-consequences")
          } header: {
            Text("What will be deleted")
          } footer: {
            Text(
              "Copies in backups are removed within 35 days. The training on this iPhone isn’t changed by this step. When you finish the deletion in this app, FORMA removes this account’s saved copy from the iPhone if everything was already sent; otherwise you can remove it from the Account section. \(DeletionConsequences.kept)"
            )
          }
          Section {
            SecureField("Confirm your password", text: $password)
              .textContentType(.password).accessibilityIdentifier("account-delete-password")
              .submitLabel(.next).focused($focus, equals: .password)
              .onSubmit { focus = .phrase }
            // A label that stays once typing starts; the placeholder is the word.
            LabeledContent("Type DELETE") {
              TextField("DELETE", text: $phrase)
                .multilineTextAlignment(.trailing)
                .textInputAutocapitalization(.characters).autocorrectionDisabled()
                .submitLabel(.go).focused($focus, equals: .phrase)
                .onSubmit { if canDelete { Task { await request() } } }
                .accessibilityLabel("Type DELETE to confirm")
                .accessibilityIdentifier("account-delete-phrase")
            }
            if let error {
              FormNotice(text: error, tone: .error, revision: errorRevision)
            }
          } footer: {
            Text(
              "You’ll need to confirm your password and type DELETE. A confirmation link and code then go to your email; your account remains active until you use one."
            )
          }
          Section {
            Button(role: .destructive) {
              Task { await request() }
            } label: {
              // The button sends the link; deletion happens when it is used.
              HStack {
                Text("Email deletion link")
                if working { ProgressView() }
              }
            }
            .disabled(working || !canDelete)
            .accessibilityHint(missing ?? "")
            .accessibilityIdentifier("account-delete-submit")
            if let missing, !working {
              Text(missing).font(.footnote).foregroundStyle(FormaTheme.secondary)
                .accessibilityIdentifier("account-delete-reason")
            }
          }
        }
      }
      .navigationTitle("Delete account").navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(requested ? "Close" : "Cancel") { dismiss() }.disabled(working)
        }
      }
    }
    .interactiveDismissDisabled(working)
  }

  private func request() async {
    guard canDelete, !working else { return }
    working = true
    defer { working = false }
    error = nil
    let secret = password
    do {
      try await model.account.call { try await $0.deleteAccount(password: secret) }
      password = ""
      // Remembered so a session that then ends can be told apart from an
      // ordinary expiry, and so Privacy shows that a request is outstanding.
      model.account.recordDeletionRequest()
      requested = true
      model.accountSucceeded(.accountSent)
    } catch {
      if error.rejectsCredentials { password = "" }
      self.error = error.accountMessage
      errorRevision += 1
      model.haptic(error.accountHaptic)
    }
  }
}

/// Everything the account holds, per the privacy notice.
private enum DeletionConsequences {
  static let lines = [
    "Your account: name, email address and password",
    "Every signed-in browser and device, and two-step verification",
    "Your cloud routines, workouts, history and weekly goal",
    "Your coach tokens",
  ]

  /// What deletion leaves alone, as the Privacy Policy and the website say.
  static let kept =
    "Not deleted: backup files you already exported, workouts your Apple Watch already saved to Apple Health (delete those in the Health app), and training you keep without an account."
}

/// Finishes a deletion with the link or code from the email, using this
/// iPhone's own session. The emailed page needs a browser session that the app
/// does not share, so without this an iPhone-only member could not finish
/// (App Review 5.1.1(v)). No universal link: the member pastes it.
private struct FinishDeletionSheet: View {
  @Environment(AppModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @State private var pasted = ""
  @State private var confirming = false
  @State private var working = false
  @State private var error: String?
  @State private var errorRevision = 0

  private var token: String? {
    guard let origin = model.account.origin else { return nil }
    return AccountWire.deletionToken(from: pasted, origin: origin)
  }

  /// Why the button is dimmed, shown under it and read as its hint.
  private var missing: String? {
    if pasted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      return "Paste the link or code from the email first."
    }
    if token == nil {
      return "That isn’t a FORMA deletion link or code. Copy the whole link from the email, or the confirmation code under it."
    }
    return nil
  }

  var body: some View {
    NavigationStack {
      Form {
        Section {
          TextField("Link or code from the email", text: $pasted, axis: .vertical)
            .lineLimit(1...4)
            .textInputAutocapitalization(.never).autocorrectionDisabled()
            .accessibilityIdentifier("account-delete-finish-field")
          PasteButton(payloadType: String.self) { strings in
            if let first = strings.first { pasted = first }
          }
          .labelStyle(.titleAndIcon)
          .accessibilityIdentifier("account-delete-finish-paste")
        } header: {
          Text("From your deletion email")
        } footer: {
          Text(
            "Open the email FORMA sent when you asked to delete your account, copy its link or the confirmation code, and paste it here. It works for an hour and only for the account signed in on this iPhone."
          )
        }
        Section {
          VStack(alignment: .leading, spacing: 6) {
            Text("This is permanent and can’t be undone:")
              .font(.subheadline.weight(.semibold))
            ForEach(DeletionConsequences.lines, id: \.self) { line in
              Label(line, systemImage: "minus.circle")
                .labelStyle(.titleAndIcon).font(.subheadline)
            }
          }
          .accessibilityElement(children: .combine)
          .accessibilityIdentifier("account-delete-finish-consequences")
        } header: {
          Text("What will be deleted")
        } footer: {
          Text(
            "Copies in backups are removed within 35 days. Once FORMA confirms the deletion, this account’s saved copy is removed from this iPhone if everything was already sent; otherwise you can remove it from the Account section. Training you keep without an account stays."
          )
        }
        Section {
          if let error {
            FormNotice(text: error, tone: .error, revision: errorRevision)
          }
          Button(role: .destructive) {
            confirming = true
          } label: {
            HStack {
              Text("Permanently delete account")
              if working { ProgressView() }
            }
          }
          .disabled(working || token == nil)
          .accessibilityHint(missing ?? "")
          .accessibilityIdentifier("account-delete-finish-submit")
          if let missing, !working {
            Text(missing).font(.footnote).foregroundStyle(FormaTheme.secondary)
              .accessibilityIdentifier("account-delete-finish-reason")
          }
        }
      }
      .navigationTitle("Finish deletion").navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") { dismiss() }.disabled(working)
        }
      }
      .confirmationDialog(
        "Delete your FORMA account permanently?", isPresented: $confirming,
        titleVisibility: .visible
      ) {
        Button("Delete account", role: .destructive) { Task { await finish() } }
          .accessibilityIdentifier("account-delete-finish-confirm")
      } message: {
        Text(
          "Your account, sign-ins, cloud training and coach tokens are deleted now. This can’t be undone."
        )
      }
    }
    .interactiveDismissDisabled(working)
  }

  private func finish() async {
    guard let token, !working else { return }
    working = true
    defer { working = false }
    error = nil
    do {
      try await model.account.confirmDeletion(token: token)
      pasted = ""
      model.accountSucceeded(.accountRemoved)
      dismiss()
    } catch {
      self.error = error.accountMessage
      errorRevision += 1
      model.haptic(error.accountHaptic)
    }
  }
}
