import SwiftUI
import UniformTypeIdentifiers

struct SettingsSheet: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    @State private var backupOpen = false
    @State private var profileOpen = false
    @State private var confirmSignOut = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Capsule().fill(settings.line).frame(width: 38, height: 4)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 12).padding(.bottom, 14)

                Text("Settings").font(.serif(24)).foregroundStyle(settings.ink)
                    .accessibilityIdentifier("curlplan.settings.title")
                Text("Same season, your circle — tune the ice.")
                    .font(.grotesk(13)).foregroundStyle(settings.muted)
                    .padding(.bottom, 4)

                if store.isRealAccount {
                    settingRow(title: "Profile", sub: profileMeta) {
                        Button { profileOpen = true } label: {
                            Text("Edit profile")
                                .font(.grotesk(12, .bold)).foregroundStyle(settings.ink)
                                .padding(.horizontal, 14).padding(.vertical, 6.5)
                                .frame(minHeight: 44)
                                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(settings.ink, lineWidth: 1.5))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("curlplan.profile.edit")
                    }
                }

                settingRow(title: "Theme", sub: "ICE / ARENA") {
                    HStack(spacing: 6) {
                        seg("Ice", on: settings.theme == .ice) { settings.theme = .ice }
                        seg("Arena", on: settings.theme == .arena) { settings.theme = .arena }
                    }
                }

                settingRow(title: "Accent", sub: "HOUSE COLOUR") {
                    HStack(spacing: 8) {
                        ForEach(AppSettings.accents, id: \.key) { a in
                            Button { settings.accentKey = a.key } label: {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(a.color)
                                    .frame(width: 26, height: 26)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .strokeBorder(settings.ink, lineWidth: settings.accentKey == a.key ? 2 : 0)
                                    )
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Accent: \(a.key)")
                            .accessibilityValue(settings.accentKey == a.key ? "Selected" : "Not selected")
                        }
                    }
                }

                settingRow(title: "Pebble texture", sub: "ICE GRAIN OVERLAY") {
                    Toggle("Pebble texture", isOn: Binding(get: { settings.pebble }, set: { settings.pebble = $0 }))
                        .labelsHidden()
                        .tint(settings.accent)
                }

                settingRow(title: "Account", sub: accountMeta) {
                    if store.backendAccountID == nil {
                    Button {
                        confirmSignOut = true
                    } label: {
                        Text("Sign out")
                            .font(.grotesk(12, .bold)).foregroundStyle(settings.ink)
                            .padding(.horizontal, 14).padding(.vertical, 6.5)
                            .frame(minHeight: 44)
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(settings.ink, lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("curlplan.signout")
                    }
                }

                AccountSettingsSection { dismiss() }

                Button("Backup and restore") { backupOpen = true }.frame(minHeight: 44)

                VStack(alignment: .leading, spacing: 8) {
                    Link("Open Classic calendar and game planner",
                         destination: URL(string: "https://davehomeassist.github.io/curl-plan/classic/")!)
                        .font(.grotesk(14, .semibold)).frame(minHeight: 44)
                        .accessibilityIdentifier("curlplan.classic.open")
                    Text("Opens in Safari. Classic keeps separate browser data; records from this season do not appear there automatically. Use Return to CurlPlan to come back.")
                        .font(.grotesk(13)).foregroundStyle(settings.muted)
                    Button("Close settings") { dismiss() }.frame(minHeight: 44)
                }
                .padding(.top, 12)
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .sheet(isPresented: $backupOpen) { BackupSheet() }
        .sheet(isPresented: $profileOpen) { ProfileEditSheet() }
        .alert("Sign out?", isPresented: $confirmSignOut) {
            Button("Sign out", role: .destructive) {
                store.signOut()
                dismiss()
            }
            .accessibilityIdentifier("curlplan.signout.confirm")
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(signOutMessage)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
        .presentationBackground(settings.card)
    }

    private var signOutMessage: String {
        if store.backendAccountID != nil {
            return "Your season stays in your account. Unsynced changes remain on this device."
        }
        return "Your local season data remains on this device."
    }

    private var profileMeta: String {
        guard let p = store.deviceProfile else { return "NAME, POSITION, HOME CLUB" }
        let club = ClubDirectory.club(p.clubId)?.name ?? "No home club yet"
        return (p.role + " · " + p.exp + " · " + club).uppercased()
    }

    // Canonical team identity: "{Club short} · {Skip}" (see terminology page).
  private var accountMeta: String {
    guard let u = store.currentUser() else { return "SIGNED OUT" }
    let team = clubShort(u.club) + " · " + u.name
    let scope = store.backendAccountID != nil ? "SYNCED ACCOUNT · " : store.isLocalSeason ? "THIS PHONE ONLY · " : "DEMO SESSION · "
    return scope + team
  }
    private func clubShort(_ club: String) -> String {
        club.replacingOccurrences(of: #"\s+(Curling Club|CC)$"#, with: "", options: .regularExpression)
    }

    private func settingRow<Control: View>(title: String, sub: String,
                                           @ViewBuilder control: () -> Control) -> some View {
        VStack(spacing: 0) {
            Rectangle().fill(settings.line).frame(height: 1)
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.grotesk(14, .semibold)).foregroundStyle(settings.ink)
                    Text(sub).font(.mono(11, .regular)).tracking(0.5).foregroundStyle(settings.muted)
                }
                Spacer()
                control()
            }
            .padding(.vertical, 13)
        }
    }

    private func seg(_ label: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.grotesk(12, .semibold))
                .foregroundStyle(on ? settings.onAccent : settings.ink)
                .padding(.vertical, 7).padding(.horizontal, 12)
                .background(on ? settings.accent : settings.panel)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(on ? Color.clear : settings.line, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw BackupError.invalid }
        self.data = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct BackupSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var document = BackupDocument(data: Data())
    @State private var exporting = false
    @State private var importing = false
    @State private var candidate: Data?
    @State private var preview: LocalBackup?
    @State private var message = ""
    @State private var confirm = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Your device records") {
                    Text("Export a private JSON file containing your saved records and drafts. Keep it somewhere safe. This backup restores into CurlPlan iOS for the same account; web and Classic backups are separate.")
                    Button("Export backup") {
                        do { document = BackupDocument(data: try store.backupData()); exporting = true }
                        catch { message = error.localizedDescription }
                    }
                    Button("Choose backup to restore") { candidate = nil; preview = nil; message = ""; importing = true }
                    if let recovery = store.recoveryBackup {
                        Button("Preview previous device records") { inspect(recovery) }
                    }
                }
                if let preview {
                    Section("Restore preview") {
                        Text(preview.createdAt.formatted(date: .abbreviated, time: .shortened))
                        Text(preview.summary)
                        Text("Restoring replaces the current device records, including drafts and messages. A recovery copy of the current records is kept on this device.")
                        Button("Replace device records", role: .destructive) { confirm = true }
                        Button("Cancel preview") { candidate = nil; self.preview = nil }
                    }
                }
                if !message.isEmpty { Section { Text(message).accessibilityIdentifier("curlplan.backup.message") } }
            }
            .navigationTitle("Backup and restore")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .fileExporter(isPresented: $exporting, document: document, contentType: .json, defaultFilename: "CurlPlan iOS Backup") { result in
            switch result {
            case .success: message = "Backup exported."
            case .failure(let error): message = error.localizedDescription
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            do {
                let url = try result.get()
                let granted = url.startAccessingSecurityScopedResource()
                defer { if granted { url.stopAccessingSecurityScopedResource() } }
                let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                guard size <= 5_000_000 else { throw BackupError.invalid }
                inspect(try Data(contentsOf: url))
            } catch { message = error.localizedDescription }
        }
        .confirmationDialog("Replace device records?", isPresented: $confirm, titleVisibility: .visible) {
            Button("Replace device records", role: .destructive) {
                do {
                    guard let candidate else { throw BackupError.invalid }
                    try store.restoreBackup(candidate)
                    self.candidate = nil; preview = nil
                    message = "Records restored. Previous records are available above."
                } catch { message = error.localizedDescription }
            }
            .accessibilityIdentifier("curlplan.backup.confirm")
            Button("Cancel", role: .cancel) {}
        }
    }

    private func inspect(_ data: Data) {
        candidate = nil; preview = nil; message = ""
        do { preview = try store.previewBackup(data); candidate = data }
        catch { message = error.localizedDescription }
    }
}

struct ProfileEditSheet: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var role = "Skip"
    @State private var exp = "A few years"
    @State private var clubId: String?
    @State private var query = ""
    @State private var loaded = false
    @State private var error = ""

    private var homeClub: DirectoryClub? { ClubDirectory.club(clubId) }
    private var searchResults: [DirectoryClub] { ClubDirectory.search(query) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Name, position, experience and home club stay on this device with your season.")
                        .font(.grotesk(13)).foregroundStyle(settings.muted)
                        .padding(.bottom, 16)

                    Text("NAME ON YOUR PASSPORT").font(.mono(11, .medium)).tracking(0.5).foregroundStyle(settings.muted)
                    TextField("Your name", text: $name)
                        .textContentType(.name)
                        .textInputAutocapitalization(.words)
                        .font(.grotesk(16, .semibold))
                        .foregroundStyle(settings.ink)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 48)
                        .background(settings.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(settings.line, lineWidth: 1.5))
                        .padding(.top, 8)
                        .accessibilityIdentifier("curlplan.profile.name")
                        .onChange(of: name) { _, value in if value.count > 60 { name = String(value.prefix(60)) } }

                    Text("POSITION").font(.mono(11, .medium)).tracking(0.5).foregroundStyle(settings.muted)
                        .padding(.top, 18)
                    HStack(spacing: 6) {
                        ForEach(DeviceProfile.positions, id: \.self) { p in
                            chip(p, on: role == p) { role = p }
                                .accessibilityIdentifier("curlplan.profile.role.\(p.lowercased())")
                        }
                    }
                    .padding(.top, 8)

                    Text("TIME ON THE ICE").font(.mono(11, .medium)).tracking(0.5).foregroundStyle(settings.muted)
                        .padding(.top, 18)
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(DeviceProfile.experience, id: \.self) { x in
                            chip(x, on: exp == x) { exp = x }
                                .accessibilityIdentifier("curlplan.profile.exp.\(x.lowercased().replacingOccurrences(of: " ", with: "-"))")
                        }
                    }
                    .padding(.top, 8)

                    Text("HOME CLUB").font(.mono(11, .medium)).tracking(0.5).foregroundStyle(settings.muted)
                        .padding(.top, 18)
                    TextField("Club, city, or state", text: $query)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .font(.grotesk(16, .medium))
                        .foregroundStyle(settings.ink)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 48)
                        .background(settings.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(settings.line, lineWidth: 1.5))
                        .padding(.top, 8)
                        .accessibilityLabel("Search clubs")
                        .accessibilityIdentifier("curlplan.profile.search")

                    if let selected = homeClub {
                        Button { clubId = nil; query = "" } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(selected.name).font(.grotesk(14, .semibold)).foregroundStyle(settings.ink)
                                    Text(selected.city + " · " + selected.state).font(.grotesk(12)).foregroundStyle(settings.muted)
                                }
                                Spacer()
                                Text("Clear").font(.grotesk(12, .bold)).foregroundStyle(settings.accent)
                            }
                            .padding(12)
                            .background(settings.panel, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 10)
                        .accessibilityIdentifier("curlplan.profile.club.selected")
                    }

                    ForEach(searchResults.filter { $0.id != clubId }.prefix(6)) { club in
                        Button { clubId = club.id; query = club.name } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(club.name).font(.grotesk(14, .semibold)).foregroundStyle(settings.ink)
                                Text(club.city + " · " + club.state).font(.grotesk(12)).foregroundStyle(settings.muted)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("curlplan.profile.club.\(club.id)")
                    }

                    Button("No home club yet") { clubId = nil; query = "" }
                        .font(.grotesk(13, .semibold))
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("curlplan.profile.club.none")

                    if !error.isEmpty {
                        Text(error).font(.grotesk(13, .semibold)).foregroundStyle(settings.houseRed)
                            .padding(.top, 8)
                    }
                }
                .padding(22)
            }
            .background(settings.card)
            .navigationTitle("Edit profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("curlplan.profile.save")
                }
            }
        }
        .onAppear(perform: prefill)
        .presentationDetents([.large])
        .presentationBackground(settings.card)
    }

    private func chip(_ label: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.grotesk(12, .semibold))
                .foregroundStyle(on ? settings.onAccent : settings.ink)
                .padding(.vertical, 8).padding(.horizontal, 10)
                .frame(minHeight: 44)
                .background(on ? settings.accent : settings.panel)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(on ? Color.clear : settings.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? [.isSelected] : [])
    }

    private func prefill() {
        guard !loaded else { return }
        loaded = true
        if let p = store.deviceProfile {
            name = p.name; role = p.role; exp = p.exp; clubId = p.clubId
            query = homeClub?.name ?? ""
        }
    }

    private func save() {
        guard store.updateProfile(DeviceProfile(name: name, role: role, exp: exp, clubId: clubId)) else {
            error = "Add the name for your passport."
            return
        }
        dismiss()
    }
}
