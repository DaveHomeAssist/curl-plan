import SwiftUI
import UniformTypeIdentifiers

// Account screens: the handle + password sheet (sign in, or save a device season to a
// new account) and the Settings account section. Accounts take a handle and a password
// only. No email is collected. The season itself stays on the device either way.

enum AccountCredentialMode: Identifiable {
    case signIn
    case create

    var id: String { self == .signIn ? "sign-in" : "create" }
    var title: String { self == .signIn ? "Sign in" : "Save to an account" }
    var subtitle: String {
        switch self {
        case .signIn: return "Your season comes down to this phone and stays in step with your other devices."
        case .create: return "Pick a handle and a password. Your season stays on this phone and is backed up to the account, so it follows you to a new phone."
        }
    }
    var confirmTitle: String { self == .signIn ? "Sign in" : "Create account" }
}

enum AccountHandle {
    static let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789-_.")

    /// Lowercased, 3–30 characters of letters, digits, dot, dash or underscore.
    static func cleaned(_ raw: String) -> String? {
        let h = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard (3...30).contains(h.count), h.unicodeScalars.allSatisfy({ allowed.contains($0) }) else { return nil }
        return h
    }

    /// Plain-language versions of the backend's account errors.
    static func message(_ raw: String) -> String {
        if raw.contains("HANDLE_TAKEN") { return "That handle is taken. Try another." }
        if raw.contains("INVALID_CREDENTIALS") { return "Handle or password is incorrect." }
        if raw.contains("WEAK_PASSWORD") { return "Use a password of at least \(PasswordHasher.minimumLength) characters." }
        if raw.contains("NETWORK_UNAVAILABLE") { return "Can't reach the CurlPlan server. Check your connection and try again." }
        if raw.contains("RATE_LIMITED") { return "Too many tries. Wait a minute and try again." }
        return raw
    }
}

struct AccountCredentialSheet: View {
    @EnvironmentObject var settings: AppSettings
    @Environment(\.dismiss) private var dismiss
    let mode: AccountCredentialMode
    /// Returns an error to show, or nil when the sheet can close.
    let onSubmit: (String, String) async -> String?
    @State private var handle: String
    @State private var password = ""
    @State private var errorMessage = ""
    @State private var busy = false

    init(mode: AccountCredentialMode, initialHandle: String = "", onSubmit: @escaping (String, String) async -> String?) {
        self.mode = mode
        self.onSubmit = onSubmit
        _handle = State(initialValue: initialHandle)
    }

    private var canSubmit: Bool {
        AccountHandle.cleaned(handle) != nil && password.count >= PasswordHasher.minimumLength && !busy
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Capsule().fill(settings.line).frame(width: 38, height: 4)
                .frame(maxWidth: .infinity)
                .padding(.top, 12)
            Text(mode.title).font(.serif(26)).foregroundStyle(settings.ink)
            Text(mode.subtitle).font(.grotesk(13)).foregroundStyle(settings.muted)
                .fixedSize(horizontal: false, vertical: true)
            AccountCredentialFields(handle: $handle, password: $password, isNew: mode == .create)
            if !errorMessage.isEmpty {
                Text(errorMessage)
                    .font(.grotesk(13, .semibold)).foregroundStyle(settings.houseRed)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("curlplan.account.credential.error")
            }
            HStack(spacing: 10) {
                Button { dismiss() } label: {
                    Text("Cancel").font(.grotesk(14, .bold)).foregroundStyle(settings.ink)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(settings.ink, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
                Button { submit() } label: {
                    HStack(spacing: 8) {
                        if busy { ProgressView().tint(settings.onAccent) }
                        Text(busy ? "Working…" : mode.confirmTitle)
                    }
                    .font(.grotesk(14, .bold)).foregroundStyle(settings.onAccent)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(canSubmit ? settings.accent : settings.muted.opacity(0.5),
                                in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(!canSubmit)
                .accessibilityIdentifier("curlplan.account.credential.submit")
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 20)
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
        .presentationBackground(settings.card)
        .interactiveDismissDisabled(busy)
    }

    private func submit() {
        guard let h = AccountHandle.cleaned(handle) else { return }
        busy = true
        errorMessage = ""
        Task {
            let error = await onSubmit(h, password)
            busy = false
            if let error { errorMessage = AccountHandle.message(error) } else { dismiss() }
        }
    }
}

/// Handle + password inputs, shared by the sheet and onboarding.
struct AccountCredentialFields: View {
    @EnvironmentObject var settings: AppSettings
    @Binding var handle: String
    @Binding var password: String
    let isNew: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            field("Handle", hint: isNew ? "3–30 letters, digits, . - _" : nil) {
                TextField("your-handle", text: $handle)
                    .textContentType(.username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .accessibilityIdentifier("curlplan.account.handle")
            }
            field("Password", hint: "At least \(PasswordHasher.minimumLength) characters") {
                SecureField("Password", text: $password)
                    .textContentType(isNew ? .newPassword : .password)
                    .accessibilityIdentifier("curlplan.account.password")
            }
        }
    }

    private func field<Field: View>(_ title: String, hint: String?, @ViewBuilder _ content: () -> Field) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title.uppercased()).font(.mono(10, .medium)).tracking(0.6).foregroundStyle(settings.muted)
            content()
                .font(.grotesk(16, .medium)).foregroundStyle(settings.ink)
                .padding(.horizontal, 14).frame(minHeight: 50)
                .background(settings.panel, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(settings.line, lineWidth: 1.5))
            if let hint { Text(hint).font(.grotesk(11, .medium)).foregroundStyle(settings.muted) }
        }
    }
}

/// Signs in and opens the account's season on this device. Shared by onboarding and Settings.
@MainActor
enum AccountFlows {
    static func signIn(handle: String, password: String, accounts: AccountRuntime,
                       sync: AccountSync, store: Store) async -> String? {
        let result = await accounts.signIn(handle: handle, password: password)
        guard accounts.isSignedIn, let session = accounts.activeSession else { return result.message }
        let profile = result.restoredSeason?.profile.device
            ?? (store.deviceProfile?.cleaned)
            ?? DeviceProfile.cleaned(name: handle, role: "Skip", exp: "A few years", clubId: nil)
        guard let profile else { return "This account has no profile yet." }
        do { try sync.enter(accountID: session.accountID, device: profile) } catch { return error.localizedDescription }
        return nil
    }
}

// MARK: - Settings

struct AccountSettingsSection: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var store: Store
    @EnvironmentObject var accounts: AccountRuntime
    @EnvironmentObject var sync: AccountSync
    let onSignedOut: () -> Void

    @State private var credential: AccountCredentialMode?
    @State private var message = ""
    @State private var confirmDelete = false
    @State private var confirmSignOut = false
    @State private var exportDocument = BackupDocument(data: Data())
    @State private var exporting = false
    @State private var working = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Rectangle().fill(settings.line).frame(height: 1)
            if store.backendAccountID != nil {
                signedIn
            } else if store.isLocalSeason && accounts.isConfigured {
                deviceOnly
            }
            if !message.isEmpty {
                Text(message).font(.grotesk(13)).foregroundStyle(settings.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("curlplan.account.message")
            }
        }
        .padding(.vertical, 12)
        .sheet(item: $credential) { mode in
            AccountCredentialSheet(mode: mode, initialHandle: mode == .signIn ? (accounts.savedHandle ?? "") : "") { h, p in
                mode == .signIn ? await signIn(h, p) : await saveToAccount(h, p)
            }
        }
        .confirmationDialog("Delete your account?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete account", role: .destructive) { Task { await deleteAccount() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The server deletes the account and its season. This phone keeps its copy of the season as a device-only backup you can export.")
        }
        .alert("Sign out?", isPresented: $confirmSignOut) {
            Button("Sign out", role: .destructive) {
                Task {
                    working = true
                    message = await sync.signOut()
                    working = false
                    onSignedOut()
                }
            }
            .accessibilityIdentifier("curlplan.signout.confirm")
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your season stays in your account. Unsynced changes remain on this device.")
        }
        .fileExporter(isPresented: $exporting, document: exportDocument, contentType: .json,
                      defaultFilename: "CurlPlan account data") { result in
            if case .failure(let error) = result { message = error.localizedDescription }
        }
    }

    private var syncLine: String {
        switch sync.status {
        case .idle: return "NOT SYNCED YET"
        case .syncing: return "SYNCING…"
        case .synced(let at): return "SYNCED " + at.formatted(date: .omitted, time: .shortened)
        case .offline: return "OFFLINE · CHANGES WAIT ON THIS PHONE"
        case .failed: return "SYNC PAUSED"
        case .signedOut: return "SIGNED OUT"
        }
    }

    @ViewBuilder private var signedIn: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("@" + (accounts.savedHandle ?? "account")).font(.grotesk(15, .bold)).foregroundStyle(settings.ink)
                Text(syncLine).font(.mono(11)).tracking(0.5).foregroundStyle(settings.muted)
                    .accessibilityIdentifier("curlplan.account.sync")
            }
            Spacer()
            pill("Sync now", disabled: sync.status == .syncing) { Task { await sync.syncNow() } }
        }
        if case .failed(let reason) = sync.status {
            Text(reason).font(.grotesk(12)).foregroundStyle(settings.houseRed)
        }
        Text("Your season is saved on this phone and backed up to your account. Changes made offline go up the next time you're online.")
            .font(.grotesk(13)).foregroundStyle(settings.muted)
            .fixedSize(horizontal: false, vertical: true)
        HStack(spacing: 8) {
            pill("Download my data", disabled: working) { Task { await download() } }
            pill("Sign out", disabled: working) { confirmSignOut = true }
            .accessibilityIdentifier("curlplan.account.signout")
        }
        Button("Delete account…", role: .destructive) { confirmDelete = true }
            .font(.grotesk(13, .semibold))
            .frame(minHeight: 44)
            .disabled(working)
    }

    @ViewBuilder private var deviceOnly: some View {
        Text("Back up this season").font(.grotesk(15, .bold)).foregroundStyle(settings.ink)
        Text("Right now it lives only on this phone. Save it to an account to keep it if the phone is lost, and to use it on another device.")
            .font(.grotesk(13)).foregroundStyle(settings.muted)
            .fixedSize(horizontal: false, vertical: true)
        HStack(spacing: 8) {
            pill("Save to an account", filled: true) { credential = .create }
                .accessibilityIdentifier("curlplan.account.create")
            pill("Sign in") { credential = .signIn }
        }
    }

    private func pill(_ title: String, filled: Bool = false, disabled: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.grotesk(12, .bold))
                .foregroundStyle(filled ? settings.onAccent : settings.ink)
                .padding(.horizontal, 14).frame(minHeight: 44)
                .background(filled ? settings.accent : .clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(filled ? .clear : settings.ink, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.5 : 1)
    }

    private func signIn(_ handle: String, _ password: String) async -> String? {
        let error = await AccountFlows.signIn(handle: handle, password: password, accounts: accounts, sync: sync, store: store)
        if error == nil { message = "Signed in. This phone's device-only season is still here if you sign out." }
        return error
    }

    private func saveToAccount(_ handle: String, _ password: String) async -> String? {
        let result = await accounts.createAccount(handle: handle, password: password, season: store.seasonPayload())
        guard accounts.isSignedIn, let session = accounts.activeSession else { return result.message }
        do { try store.moveLocalSeason(toAccount: session.accountID) } catch { return error.localizedDescription }
        await sync.syncNow()
        message = "Saved to @\(handle). This season now syncs to your account."
        return nil
    }

    private func download() async {
        working = true
        let result = await accounts.downloadAccountData()
        working = false
        if let data = result.exportData {
            exportDocument = BackupDocument(data: data)
            exporting = true
        } else {
            message = AccountHandle.message(result.message)
        }
    }

    private func deleteAccount() async {
        guard let id = store.backendAccountID else { return }
        working = true
        let profile = store.deviceProfile
        let records = store.state
        let result = await accounts.deleteAccount()
        working = false
        guard !accounts.isSignedIn, accounts.activeSession == nil else { message = AccountHandle.message(result.message); return }
        // Keep the season on the phone as a device-only season, then drop the account cache.
        store.signOut()
        store.forgetAccountCache(id)
        sync.clearBase(id)
        if let profile {
            store.startLocalSeason(profile, fresh: true)
            store.replaceDeviceSeason(records)
        }
        message = "Account deleted. Your season is still on this phone, now device-only."
    }
}
