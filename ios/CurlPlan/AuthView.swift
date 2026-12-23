import SwiftUI
import UniformTypeIdentifiers

// Onboarding — "First trip down the sheet". Signed-out visitors land here: name and
// position, home ice from the club directory, how the season starts, how the ice
// looks. The season always lives on this device. When the build has an account
// backend, step 4 offers an account (handle + password, no email) that backs the
// season up and syncs it to other devices; "This phone only" keeps it local.
// Mirrors the web ob* steps in index.html.
struct AuthView: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var store: Store
    @EnvironmentObject var accounts: AccountRuntime
    @EnvironmentObject var sync: AccountSync
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum StartMode: String { case account, clean, demo, restore }

    @State private var step = 1
    @State private var name = ""
    @State private var role = "Skip"
    @State private var exp = "A few years"
    @State private var clubId: String?
    @State private var query = ""
    @State private var start: StartMode = .clean
    @State private var importing = false
    @State private var restoreError: String?
    @State private var loaded = false
    // Account path (step 4)
    @State private var handle = ""
    @State private var password = ""
    @State private var accountBusy = false
    @State private var accountError: String?
    @State private var createdAccountID: String?
    @State private var signingIn = false
    // Device-only path: what is already in the device bucket, and whether to pick it up
    @State private var existing = Store.SeasonSummary(owner: nil, clubs: 0, games: 0, records: 0)
    @State private var resumeLocal = false

    private var homeClub: DirectoryClub? { ClubDirectory.club(clubId) }
    private var profile: DeviceProfile? { DeviceProfile.cleaned(name: name, role: role, exp: exp, clubId: clubId) }

    var body: some View {
        Group {
            switch step {
            case 1: OnboardingWelcome(canSignIn: accounts.isConfigured, onStart: { go(2) },
                                      onSignIn: { signingIn = true }, onRestore: { go(4); start = .restore })
            case 2: frame(gameStep, foot: gameFoot)
            case 3: frame(homeStep, foot: homeFoot)
            case 4: frame(startStep, foot: startFoot)
            case 5: frame(lookStep, foot: lookFoot)
            default: OnboardingDone(club: homeClub, role: role,
                                    clubs: resuming ? max(existing.clubs, homeClub == nil ? 0 : 1) : (homeClub == nil ? 0 : 1),
                                    games: resuming ? existing.games : 0,
                                    synced: createdAccountID != nil) { finish() }
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: step)
        .onAppear(perform: prefill)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in restore(result) }
        .sheet(isPresented: $signingIn) {
            AccountCredentialSheet(mode: .signIn, initialHandle: accounts.savedHandle ?? "") { h, p in
                await AccountFlows.signIn(handle: h, password: p, accounts: accounts, sync: sync, store: store)
            }
        }
        .alert("Nothing was restored", isPresented: Binding(get: { restoreError != nil }, set: { if !$0 { restoreError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(restoreError ?? "") }
    }

    // MARK: Flow

    private func prefill() {
        guard !loaded else { return }
        loaded = true
        if let p = store.deviceProfile {
            name = p.name; role = p.role; exp = p.exp; clubId = p.clubId
            query = homeClub?.name ?? ""
        }
        existing = store.localSeasonSummary
        if accounts.isConfigured { start = .account }
    }

    /// Resuming only makes sense when the device bucket has records and the same person
    /// is setting up again; a new name starts fresh and the old records go to recovery.
    private var sameOwner: Bool {
        guard let owner = existing.owner else { return false }
        return owner.caseInsensitiveCompare(name.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame
    }
    private var resuming: Bool { start == .clean && !existing.isEmpty && resumeLocal }

    private func go(_ next: Int) { step = max(1, min(6, next)) }

    private func finish() {
        guard let profile else { go(2); return }
        if let createdAccountID {
            do { try sync.enter(accountID: createdAccountID, device: profile) } catch { go(4) }
        } else {
            store.startLocalSeason(profile, fresh: !resuming)
        }
    }

    private func createAccount() {
        guard let profile, let h = AccountHandle.cleaned(handle) else {
            accountError = "Use 3–30 letters, digits, dots, dashes or underscores for the handle."
            return
        }
        accountBusy = true
        accountError = nil
        Task {
            let result = await accounts.createAccount(handle: h, password: password,
                                                      season: AccountSeasonPayload(profile: AccountSeasonProfile(device: profile)))
            accountBusy = false
            if accounts.isSignedIn, let session = accounts.activeSession {
                createdAccountID = session.accountID
                password = ""
                go(5)
            } else {
                accountError = AccountHandle.message(result.message)
            }
        }
    }

    private func restore(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let granted = url.startAccessingSecurityScopedResource()
            defer { if granted { url.stopAccessingSecurityScopedResource() } }
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard size <= 5_000_000 else { throw BackupError.invalid }
            try store.restoreOnboardingBackup(try Data(contentsOf: url), profile: profile)
        } catch {
            restoreError = profile == nil
                ? "Add the name for your passport first, or check that the file is a CurlPlan iOS backup."
                : error.localizedDescription
        }
    }

    // MARK: Shared frame (steps 2–5): back, progress sheet, body, foot

    private func frame<Body: View, Foot: View>(_ content: Body, foot: Foot) -> some View {
        VStack(spacing: 0) {
            OnboardingTop(step: step) { go(step - 1) }
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) { content }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24)
                    .padding(.top, 14)
                    .padding(.bottom, 20)
            }
            .scrollDismissesKeyboard(.interactively)
            VStack(spacing: 10) { foot }
                .padding(.horizontal, 24)
                .padding(.top, 10)
                .padding(.bottom, 14)
        }
        .background {
            ZStack {
                settings.screen
                PebbleOverlay(opacity: settings.pebbleOpacity)
            }
            .ignoresSafeArea()
        }
    }

    // MARK: 02 · name and position

    private static let positions: [(key: String, desc: String, pips: Int)] = [
        ("Skip", "Stones 7 + 8 · calls it", 0),
        ("Vice", "Stones 5 + 6 · holds broom", 3),
        ("Second", "Stones 3 + 4 · heavy sweep", 2),
        ("Lead", "Stones 1 + 2 · sets guards", 1),
    ]

    @ViewBuilder private var gameStep: some View {
        OnboardingHeading(lead: "How do you", em: "throw?")
        OnboardingSub(text: "Your name goes on the passport. Position sets your default role on every game you log.")
        OnboardingLabel(text: "Name on your passport").padding(.top, 22)
        TextField("Your name", text: $name)
            .textContentType(.name)
            .textInputAutocapitalization(.words)
            .submitLabel(.done)
            .font(.grotesk(17, .semibold))
            .foregroundStyle(settings.ink)
            .padding(.horizontal, 14)
            .frame(minHeight: 52)
            .background(settings.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(settings.line, lineWidth: 1.5))
            .padding(.top, 8)
            .accessibilityIdentifier("curlplan.onboarding.name")
            .onChange(of: name) { _, value in if value.count > 60 { name = String(value.prefix(60)) } }
        OnboardingLabel(text: "Position").padding(.top, 22).padding(.bottom, 10)
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(Self.positions, id: \.key) { p in
                positionCard(p.key, desc: p.desc, pips: p.pips)
            }
        }
        OnboardingLabel(text: "Time on the ice").padding(.top, 22).padding(.bottom, 10)
        HStack(spacing: 6) {
            ForEach(DeviceProfile.experience, id: \.self) { x in
                Button { exp = x } label: {
                    Text(x)
                        .font(.grotesk(13, .semibold))
                        .foregroundStyle(exp == x ? settings.onAccent : settings.ink)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(exp == x ? settings.accent : settings.card,
                                    in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(exp == x ? Color.clear : settings.line, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(exp == x ? [.isSelected] : [])
            }
        }
    }

    private func positionCard(_ key: String, desc: String, pips: Int) -> some View {
        let on = role == key
        return Button { role = key } label: {
            VStack(spacing: 6) {
                if on {
                    RockView(size: 60, full: true)
                } else {
                    HStack(spacing: 4) {
                        ForEach(0..<max(pips, 0), id: \.self) { i in
                            Circle().fill(i == pips - 1 ? settings.accent : settings.muted.opacity(0.45)).frame(width: 9, height: 9)
                        }
                    }
                    .frame(height: 60)
                }
                Text(key).font(.serif(22)).foregroundStyle(settings.ink)
                Text(desc.uppercased())
                    .font(.mono(10, .medium)).foregroundStyle(settings.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14).padding(.horizontal, 8)
            .background(settings.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(on ? settings.accent : settings.line, lineWidth: on ? 2 : 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(key), \(desc)")
        .accessibilityAddTraits(on ? [.isSelected] : [])
    }

    @ViewBuilder private var gameFoot: some View {
        OnboardingCTA(title: "Continue", disabled: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) { go(3) }
    }

    // MARK: 03 · home ice from the club directory

    private var searchResults: [DirectoryClub] { ClubDirectory.search(query) }

    @ViewBuilder private var homeStep: some View {
        OnboardingHeading(lead: "Pick your", em: "home ice.")
        OnboardingSub(text: "It anchors your passport map. Search the club directory by name, city, or state.")
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(settings.muted).accessibilityHidden(true)
            TextField("Club, city, or state", text: $query)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .font(.grotesk(16, .medium))
                .foregroundStyle(settings.ink)
                .accessibilityLabel("Search clubs")
                .accessibilityIdentifier("curlplan.onboarding.search")
            Text(countLabel)
                .font(.mono(10, .medium)).foregroundStyle(settings.muted)
                .accessibilityLabel(countLabel.lowercased())
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 52)
        .background(settings.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(settings.line, lineWidth: 1.5))
        .padding(.top, 18)

        let selected = homeClub
        let rest = Array(searchResults.filter { $0.id != selected?.id }.prefix(selected == nil ? 6 : 5))
        if let selected { OnboardingClubCard(club: selected) { clubId = nil }.padding(.top, 16) }
        ForEach(rest) { c in
            OnboardingClubRow(club: c) { clubId = c.id; query = c.name }.padding(.top, 10)
        }
        if selected == nil && rest.isEmpty {
            OnboardingSub(text: query.trimmingCharacters(in: .whitespaces).isEmpty
                ? "Type a club name, a city, or a state — \(ClubDirectory.all.count) clubs are in the directory."
                : "No clubs match “\(query.trimmingCharacters(in: .whitespaces))”. Try a city or a state.")
                .padding(.top, 16)
        }
    }

    private var countLabel: String {
        query.trimmingCharacters(in: .whitespaces).isEmpty
            ? "\(ClubDirectory.all.count) CLUBS"
            : "\(searchResults.count) OF \(ClubDirectory.all.count)"
    }

    @ViewBuilder private var homeFoot: some View {
        OnboardingCTA(title: "Make it home", disabled: clubId == nil) { go(4) }
        OnboardingLink(title: "No home club yet") { clubId = nil; go(4) }
    }

    // MARK: 04 · how the season starts

    @ViewBuilder private var startStep: some View {
        OnboardingHeading(lead: "How should the season", em: "start?")
        OnboardingSub(text: "Pick one. Signing out from Settings brings you back here.")
        VStack(spacing: 12) {
            if accounts.isConfigured {
                if let createdAccountID {
                    startOption(.account, title: Text("Account ready").font(.serif(26)).foregroundColor(settings.ink),
                                desc: "Signed in as @\(accounts.savedHandle ?? createdAccountID). Your season starts empty and backs up as you log.") { startDots }
                } else {
                    startOption(.account, title: Text("Start with an account").font(.serif(26)).foregroundColor(settings.ink),
                                desc: "Your season lives on this phone and backs up to your account, so it follows you to a new phone. A handle and a password. No email.") {
                        if start == .account {
                            AccountCredentialFields(handle: $handle, password: $password, isNew: true).padding(.top, 8)
                            if let accountError {
                                Text(accountError).font(.grotesk(13, .semibold)).foregroundStyle(settings.houseRed)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .accessibilityIdentifier("curlplan.onboarding.account.error")
                            }
                        }
                        startDots
                    }
                }
            }
            startOption(.clean, title: Text(accounts.isConfigured ? "This phone only" : "Start clean").font(.serif(26)).foregroundColor(settings.ink),
                        desc: existing.isEmpty
                            ? "No account. An empty season that stays on this phone\(homeClub.map { ", opening at " + ClubDirectory.shortName($0.name) } ?? ""). Back it up from Settings."
                            : "No account. The season stays on this phone. Back it up from Settings.") {
                if existing.isEmpty { startDots } else if start == .clean { resumeChoice }
            }
            startOption(.demo, title: (Text("Try the demo").font(.serif(26)).foregroundColor(settings.ink)),
                        badge: "DEMO",
                        desc: "**Demo only.** A sample season of clubs, games, and a roster to follow. Marked as demo everywhere.") { EmptyView() }
            startOption(.restore, title: Text("Restore a season").font(.serif(26)).foregroundColor(settings.ink),
                        desc: "Bring back a CurlPlan iOS backup (.json). It gets checked first, and a file that fails the check is turned away.") { EmptyView() }
        }
        .padding(.top, 22)
    }

    /// The device bucket already has a season: say whose and how much, and let the
    /// person choose. Starting fresh keeps a recovery copy in Backup and restore.
    @ViewBuilder private var resumeChoice: some View {
        let who = existing.owner.map { $0 + "'s" } ?? "A"
        let counts = "\(existing.clubs) \(existing.clubs == 1 ? "CLUB" : "CLUBS") · \(existing.games) \(existing.games == 1 ? "GAME" : "GAMES")"
        VStack(alignment: .leading, spacing: 8) {
            Text("\(who) season is already on this phone · \(counts)")
                .font(.mono(10, .medium)).foregroundStyle(settings.muted)
                .fixedSize(horizontal: false, vertical: true)
            choiceRow("Pick up that season", on: resumeLocal, id: "resume") { resumeLocal = true }
            choiceRow("Start fresh · the old records move to Backup and restore", on: !resumeLocal, id: "fresh") { resumeLocal = false }
        }
        .padding(.top, 8)
        .onAppear { resumeLocal = sameOwner }
    }

    private func choiceRow(_ title: String, on: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 10) {
                OnboardingRadio(on: on).scaleEffect(0.8)
                Text(title).font(.grotesk(13, .semibold)).foregroundStyle(settings.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? [.isSelected] : [])
        .accessibilityIdentifier("curlplan.onboarding.local.\(id)")
    }

    private var startDots: some View {
        HStack(spacing: 5) {
            if homeClub != nil { HouseRing(size: 14) }
            ForEach(0..<(homeClub == nil ? 4 : 3), id: \.self) { _ in
                Circle().strokeBorder(settings.line, style: StrokeStyle(lineWidth: 1.5, dash: [2, 2])).frame(width: 14, height: 14)
            }
            Text(homeClub == nil ? "0 STOPS · 0 GAMES" : "1 STOP · 0 GAMES")
                .font(.mono(10, .medium)).foregroundStyle(settings.muted).padding(.leading, 6)
        }
        .padding(.top, 12)
        .accessibilityHidden(true)
    }

    private func startOption<Extra: View>(_ mode: StartMode, title: Text, badge: String? = nil, desc: String,
                                          @ViewBuilder extra: () -> Extra) -> some View {
        let on = start == mode
        // The card header is the choice; anything under it (fields, sub-choices) stays
        // interactive on its own, outside the button.
        return VStack(alignment: .leading, spacing: 0) {
            Button { start = mode } label: {
                HStack(alignment: .top, spacing: 14) {
                    OnboardingRadio(on: on).padding(.top, 4)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            title
                            if let badge {
                                Text(badge).font(.mono(9, .semibold)).foregroundStyle(.white)
                                    .padding(.horizontal, 6).padding(.vertical, 4)
                                    .background(settings.houseBlue, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                            }
                        }
                        Text(LocalizedStringKey(desc)).font(.grotesk(14)).foregroundStyle(settings.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(on ? [.isSelected] : [])
            .accessibilityIdentifier("curlplan.onboarding.start.\(mode.rawValue)")
            VStack(alignment: .leading, spacing: 0) { extra() }
                .padding(.leading, 36)
        }
        .padding(18)
        .background(settings.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .strokeBorder(on ? settings.accent : settings.line, lineWidth: on ? 2 : 1.5))
    }

    @ViewBuilder private var startFoot: some View {
        VStack(spacing: 3) {
            Text(start == .account ? "ON THIS PHONE · BACKED UP TO YOUR ACCOUNT" : "KEPT ON THIS DEVICE")
                .font(.mono(10, .medium)).foregroundStyle(settings.muted)
            Text(start == .account ? "Handle and password only. No email, no contacts."
                 : "Nothing leaves this phone.").font(.grotesk(11, .medium)).foregroundStyle(settings.muted)
        }
        .multilineTextAlignment(.center)
        switch start {
        case .account:
            if createdAccountID != nil {
                OnboardingCTA(title: "Continue") { go(5) }
            } else {
                OnboardingCTA(title: accountBusy ? "Creating account…" : "Create account",
                              disabled: accountBusy || AccountHandle.cleaned(handle) == nil || password.count < PasswordHasher.minimumLength) {
                    createAccount()
                }
                .accessibilityIdentifier("curlplan.onboarding.account.create")
            }
        case .demo:
            OnboardingCTA(title: "Open the demo") { store.exploreDemo() }
                .accessibilityIdentifier("curlplan.onboarding.demo")
        case .restore:
            OnboardingCTA(title: "Choose a season file") { importing = true }
        case .clean:
            OnboardingCTA(title: "Continue") { go(5) }
        }
    }

    // MARK: 05 · appearance, with a live passport preview

    @ViewBuilder private var lookStep: some View {
        OnboardingHeading(lead: "Choose your", em: "ice.")
        OnboardingSub(text: "Bright club or dark arena, your stone color, and the pebble underfoot.")
        lookPreview.padding(.top, 18)
        OnboardingLabel(text: "Theme").padding(.top, 20).padding(.bottom, 10)
        HStack(spacing: 10) {
            themeOption(.ice, title: "Ice", colors: [Color(hex: 0xFFFFFF), Color(hex: 0xE6EEF2)])
            themeOption(.arena, title: "Arena", colors: [Color(hex: 0x222A31), Color(hex: 0x13181B)])
        }
        HStack {
            OnboardingLabel(text: "Stone color")
            Spacer()
            HStack(spacing: 6) {
                ForEach(AppSettings.accents, id: \.key) { a in
                    Button { settings.accentKey = a.key } label: {
                        Circle().fill(a.color).frame(width: 26, height: 26)
                            .padding(3)
                            .overlay(Circle().strokeBorder(settings.accentKey == a.key ? settings.ink : .clear, lineWidth: 2))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(a.key)
                    .accessibilityAddTraits(settings.accentKey == a.key ? [.isSelected] : [])
                }
            }
        }
        .padding(.top, 16)
        Rectangle().fill(settings.line).frame(height: 1.5).padding(.top, 14)
        Toggle(isOn: Binding(get: { settings.pebble }, set: { settings.pebble = $0 })) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Pebble texture").font(.grotesk(14, .bold)).foregroundStyle(settings.ink)
                Text("That fine frosted grain on the ice").font(.grotesk(12, .medium)).foregroundStyle(settings.muted)
            }
        }
        .tint(settings.accent)
        .padding(.top, 14)
    }

    private var lookPreview: some View {
        ZStack(alignment: .topLeading) {
            settings.card
            PebbleOverlay(opacity: settings.pebbleOpacity)
            // Fixed layout frame: the ring overflows it instead of growing the card past 132pt.
            HouseRing(size: 190).frame(width: 160, height: 132, alignment: .topLeading).offset(x: -30, y: -30)
            RockView(size: 66, full: true).offset(x: 46, y: 40)
            VStack(alignment: .leading, spacing: 2) {
                OnboardingLabel(text: "Passport preview")
                Text("Stop 01").font(.serif(24)).foregroundStyle(settings.ink).padding(.top, 4)
                Text(homeClub.map { ClubDirectory.shortName($0.name) } ?? "Your first club")
                    .font(.grotesk(13, .semibold)).foregroundStyle(settings.muted).lineLimit(1)
                Text("Home ice").font(.grotesk(11, .bold)).foregroundStyle(settings.onAccent)
                    .padding(.horizontal, 11).padding(.vertical, 5)
                    .background(settings.accent, in: Capsule())
                    .padding(.top, 8)
            }
            .padding(.leading, 172).padding(.top, 20).padding(.trailing, 16)
        }
        .frame(height: 132)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(settings.line, lineWidth: 1.5))
        .accessibilityHidden(true)
    }

    private func themeOption(_ theme: AppSettings.AppTheme, title: String, colors: [Color]) -> some View {
        let on = settings.theme == theme
        return Button { settings.theme = theme } label: {
            VStack(alignment: .leading, spacing: 8) {
                ZStack(alignment: .bottomTrailing) {
                    LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                    HouseRing(size: 54).offset(x: 12, y: 14)
                }
                .frame(height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                Text(title).font(.grotesk(14, .bold)).foregroundStyle(settings.ink)
            }
            .padding(10)
            .background(settings.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(on ? settings.accent : settings.line, lineWidth: on ? 2 : 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title) theme")
        .accessibilityAddTraits(on ? [.isSelected] : [])
    }

    @ViewBuilder private var lookFoot: some View {
        Text("Change it later by tapping your avatar.").font(.grotesk(12, .medium)).foregroundStyle(settings.muted)
        OnboardingCTA(title: "Looks good") { go(6) }
    }
}

// MARK: - 01 · welcome

private struct OnboardingWelcome: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var store: Store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let canSignIn: Bool
    let onStart: () -> Void
    let onSignIn: () -> Void
    let onRestore: () -> Void
    @State private var glide = false

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                Color(hex: 0x0A0F12)
                WelcomeSheet(pebble: settings.pebbleOpacity, glow: settings.accent)
                    .frame(width: geo.size.width, height: min(520, geo.size.height * 0.62))
                RockView(size: min(158, geo.size.width * 0.38), full: true)
                    .offset(y: min(262, geo.size.height * 0.31) - (glide ? 40 : 0))
                    .opacity(glide ? 1 : 0.0001)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Spacer(minLength: 0)
                    Text("CURLPLAN · SEASON \(Store.seasonLabel())")
                        .font(.mono(11, .medium)).tracking(2.4).foregroundStyle(.white.opacity(0.72))
                    (Text("Your season,\n") + Text("your circle.").italic().foregroundColor(settings.accentOnDark))
                        .font(.serif(50))
                        .foregroundColor(.white)
                        .padding(.top, 10)
                        .accessibilityLabel("Your season, your circle")
                        .accessibilityAddTraits(.isHeader)
                    Text("Map every club you play. Log every end. Keep every curler you meet. Setup takes about a minute.")
                        .font(.grotesk(15)).foregroundStyle(.white.opacity(0.8))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 14)
                    VStack(spacing: 8) {
                        OnboardingCTA(title: "Start my season", action: onStart)
                            .accessibilityIdentifier("curlplan.onboarding.start")
                        if canSignIn {
                            OnboardingLink(title: "I have an account · Sign in", color: .white, action: onSignIn)
                                .accessibilityIdentifier("curlplan.onboarding.signin")
                        }
                        HStack(spacing: 0) {
                            OnboardingLink(title: "Restore a season file", color: .white.opacity(0.88), action: onRestore)
                            OnboardingLink(title: "Explore the demo", color: .white.opacity(0.88)) { store.exploreDemo() }
                                .accessibilityIdentifier("curlplan.demo.enter")
                        }
                        Text(canSignIn ? "SAVED ON THIS PHONE · ACCOUNT OPTIONAL" : "SAVED ON THIS DEVICE · NO ACCOUNT NEEDED")
                            .font(.mono(10, .medium)).tracking(1.6).foregroundStyle(.white.opacity(0.7))
                            .multilineTextAlignment(.center)
                        Link("Classic calendar & game planner ›",
                             destination: URL(string: "https://davehomeassist.github.io/curl-plan/classic/")!)
                            .font(.grotesk(12, .semibold)).foregroundStyle(.white.opacity(0.75))
                            .underline()
                            .frame(minHeight: 44)
                    }
                    .padding(.top, 22)
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
        }
        .ignoresSafeArea(edges: .top)
        .background(Color(hex: 0x0A0F12).ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .onAppear {
            if reduceMotion { glide = true } else { withAnimation(.easeOut(duration: 1.1)) { glide = true } }
        }
    }
}

/// The sheet in perspective: a stone's-eye view down the ice toward the house.
private struct WelcomeSheet: View {
    let pebble: Double
    let glow: Color

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                RadialGradient(colors: [Color(red: 160 / 255, green: 205 / 255, blue: 230 / 255).opacity(0.38), .clear],
                               center: UnitPoint(x: 0.5, y: 0), startRadius: 0, endRadius: w * 0.7)
                RadialGradient(colors: [glow.opacity(0.5), .clear],
                               center: UnitPoint(x: 0.5, y: 0.78), startRadius: 0, endRadius: w * 0.5)
                ZStack(alignment: .top) {
                    LinearGradient(colors: [Color(hex: 0x6F93A6), Color(hex: 0xBCD6E2), Color(hex: 0xE9F3F7)],
                                   startPoint: .top, endPoint: .bottom)
                    PebbleOverlay(opacity: pebble, tint: Color(red: 60 / 255, green: 90 / 255, blue: 105 / 255))
                    HouseRing(size: 150).scaleEffect(x: 1, y: 0.32).frame(height: 48).padding(.top, 22)
                    Rectangle().fill(Color(hex: 0x1B2227).opacity(0.28)).frame(width: 2)
                    Rectangle().fill(Color(hex: 0x1B2227).opacity(0.3)).frame(height: 2).padding(.top, 45)
                    Rectangle().fill(Color(hex: 0xC0402C).opacity(0.8)).frame(height: 4).padding(.top, 150)
                    LinearGradient(stops: [.init(color: Color(hex: 0x0A0F12).opacity(0.55), location: 0),
                                           .init(color: .clear, location: 0.3), .init(color: .clear, location: 0.7),
                                           .init(color: Color(hex: 0x0A0F12).opacity(0.55), location: 1)],
                                   startPoint: .leading, endPoint: .trailing)
                }
                .frame(height: max(0, h - 64))
                .clipShape(SheetPerspective())
                .offset(y: 32)
                Path { p in
                    p.move(to: CGPoint(x: w * 0.52, y: h * 0.58))
                    p.addCurve(to: CGPoint(x: w * 0.5, y: h * 0.22),
                               control1: CGPoint(x: w * 0.61, y: h * 0.46), control2: CGPoint(x: w * 0.59, y: h * 0.33))
                }
                .stroke(.white.opacity(0.9), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [2, 9]))
                VStack {
                    Spacer()
                    LinearGradient(colors: [Color(hex: 0x0A0F12).opacity(0), Color(hex: 0x0A0F12)], startPoint: .top, endPoint: .bottom)
                        .frame(height: 190)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

private struct SheetPerspective: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.width * 0.36, y: 0))
            p.addLine(to: CGPoint(x: r.width * 0.64, y: 0))
            p.addLine(to: CGPoint(x: r.width * 1.12, y: r.height))
            p.addLine(to: CGPoint(x: r.width * -0.12, y: r.height))
            p.closeSubpath()
        }
    }
}

// MARK: - 06 · on the button — the first passport stamp

private struct OnboardingDone: View {
    @EnvironmentObject var settings: AppSettings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let club: DirectoryClub?
    let role: String
    let clubs: Int
    let games: Int
    let synced: Bool
    let onFinish: () -> Void
    @State private var ripple = false

    private var place: String {
        club.map { "\($0.city) · \(ClubDirectory.stateAbbr($0.state))".uppercased() } ?? "YOUR SEASON"
    }

    var body: some View {
        VStack(spacing: 0) {
            stamp
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    OnboardingHeading(lead: "Right on the", em: "button.", size: 44)
                    OnboardingSub(text: "\(club == nil ? "Season ready." : "Home ice set, season ready.") Every club you log from here gets a stamp of its own.\(synced ? " It backs up to your account as you go." : "")")
                    HStack(spacing: 0) {
                        cell(value: "\(clubs)", label: clubs == 1 ? "CLUB" : "CLUBS")
                        Rectangle().fill(settings.line).frame(width: 1.5)
                        cell(value: role, label: "POSITION")
                        Rectangle().fill(settings.line).frame(width: 1.5)
                        cell(value: "\(games)", label: games == 0 ? "GAMES YET" : (games == 1 ? "GAME" : "GAMES"), accent: true)
                    }
                    .padding(.vertical, 14)
                    .background(settings.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(settings.line, lineWidth: 1.5))
                    .padding(.top, 20)
                }
                .padding(.horizontal, 26).padding(.top, 24)
            }
            VStack(spacing: 16) {
                ProgressSheet(pct: 1, showStone: false).frame(height: 16).padding(.horizontal, 6).accessibilityHidden(true)
                OnboardingCTA(title: "Open my passport →", action: onFinish)
                    .accessibilityIdentifier("curlplan.onboarding.finish")
            }
            .padding(.horizontal, 24).padding(.bottom, 14)
        }
        .background(settings.screen.ignoresSafeArea())
        .onAppear { if !reduceMotion { withAnimation(.easeOut(duration: 2.8).repeatForever(autoreverses: false)) { ripple = true } } }
    }

    private func cell(value: String, label: String, accent: Bool = false) -> some View {
        VStack(spacing: 5) {
            Text(value).font(.serif(28)).italic(accent).foregroundStyle(accent ? settings.accent : settings.ink)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.mono(10, .medium)).tracking(1.2).foregroundStyle(settings.muted)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var stamp: some View {
        ZStack {
            RadialGradient(colors: [settings.accent.opacity(0.85), Color(hex: 0x0D1215)],
                           center: UnitPoint(x: 0.5, y: 0.4), startRadius: 0, endRadius: 330)
            PebbleOverlay(opacity: settings.pebbleOpacity, tint: .white.opacity(0.4))
            ForEach(0..<2, id: \.self) { i in
                Circle().strokeBorder(.white.opacity(0.5), lineWidth: 2)
                    .frame(width: 250, height: 250)
                    .scaleEffect(ripple ? 1.5 + Double(i) * 0.2 : 0.95)
                    .opacity(ripple ? 0 : 0.9)
                    .offset(y: 30)
            }
            ZStack {
                Circle().strokeBorder(.white.opacity(0.92), lineWidth: 3)
                Circle().strokeBorder(.white.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])).padding(9)
                HouseRing(size: 150)
                RockView(size: 92, full: true).offset(y: -12)
                VStack {
                    Text("STOP 01").font(.mono(10, .medium)).tracking(2.4).foregroundStyle(.white)
                    Spacer()
                    Text(place).font(.mono(9, .medium)).tracking(2).foregroundStyle(.white)
                }
                .padding(.vertical, 24)
            }
            .frame(width: 236, height: 236)
            .shadow(color: .black.opacity(0.6), radius: 30, y: 20)
            .offset(y: 30)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 380)
        .clipped()
        .ignoresSafeArea(edges: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Passport stamp: stop 01, \(place.lowercased())")
    }
}

// MARK: - Shared onboarding pieces

/// Back button + the progress sheet: the stone slides toward the house.
private struct OnboardingTop: View {
    @EnvironmentObject var settings: AppSettings
    let step: Int
    let onBack: () -> Void
    private static let pcts: [Double] = [0, 0.06, 0.24, 0.42, 0.60, 0.78, 1]

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onBack) {
                Image(systemName: "chevron.left").font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(settings.ink)
                    .frame(width: 44, height: 44)
                    .background(settings.card, in: Circle())
                    .overlay(Circle().strokeBorder(settings.line, lineWidth: 1.5))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back")
            .accessibilityIdentifier("curlplan.onboarding.back")
            ProgressSheet(pct: Self.pcts[min(max(step, 0), 6)], showStone: true)
                .frame(height: 22)
                .accessibilityElement()
                .accessibilityLabel("Setup progress")
                .accessibilityValue("Step \(step) of 6")
            Text("\(step)/6").font(.mono(11, .medium)).foregroundStyle(settings.muted)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 20)
        .padding(.top, 6)
    }
}

/// A sheet of ice as a progress track: hog line, house at the far end, a stone at pct.
struct ProgressSheet: View {
    @EnvironmentObject var settings: AppSettings
    let pct: Double
    var showStone = true

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack(alignment: .leading) {
                Capsule().fill(settings.panel)
                Capsule().fill(settings.accent.opacity(0.22)).frame(width: max(h, w * pct))
                Rectangle().fill(Color(hex: 0xC0402C).opacity(0.6)).frame(width: 2).offset(x: w * 0.62)
                HouseRing(size: h - 2).offset(x: w - h + 1)
                if showStone {
                    let stone: CGFloat = h + 4
                    let x: CGFloat = min(max(0, w * CGFloat(pct) - stone / 2), w - stone)
                    RockView(size: stone, full: false).offset(x: x)
                }
            }
            .overlay(Capsule().strokeBorder(settings.line, lineWidth: 1))
        }
    }
}

/// A curling stone seen from above: granite body, colored cap and handle.
struct RockView: View {
    @EnvironmentObject var settings: AppSettings
    let size: CGFloat
    var full = true

    var body: some View {
        ZStack {
            Circle().fill(Color.black.opacity(0.25)).offset(y: size * 0.05).blur(radius: size * 0.04)
            Circle().fill(RadialGradient(colors: [Color(hex: 0xA7B0B6), Color(hex: 0x5E686F)],
                                         center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: size * 0.6))
            if full { Circle().strokeBorder(Color(hex: 0x3D464C).opacity(0.6), lineWidth: size * 0.035).padding(size * 0.1) }
            Circle().fill(settings.accent).padding(size * 0.2)
            Circle().fill(Color.white.opacity(0.18)).padding(size * 0.3)
            Capsule().fill(Color(hex: 0x1B2227))
                .frame(width: size * 0.5, height: size * 0.13)
                .offset(x: size * 0.04)
            if full {
                Circle().fill(Color.white.opacity(0.35)).frame(width: size * 0.16).offset(x: -size * 0.22, y: -size * 0.24).blur(radius: size * 0.03)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private struct OnboardingHeading: View {
    @EnvironmentObject var settings: AppSettings
    let lead: String
    let em: String
    var size: CGFloat = 38
    var body: some View {
        (Text(lead + " ") + Text(em).italic().foregroundColor(settings.accent))
            .font(.serif(size))
            .foregroundColor(settings.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct OnboardingSub: View {
    @EnvironmentObject var settings: AppSettings
    let text: String
    var body: some View {
        Text(text).font(.grotesk(15)).foregroundStyle(settings.muted)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 8)
    }
}

private struct OnboardingLabel: View {
    @EnvironmentObject var settings: AppSettings
    let text: String
    var body: some View {
        Text(text.uppercased()).font(.mono(11, .medium)).tracking(1.4).foregroundStyle(settings.muted)
    }
}

private struct OnboardingCTA: View {
    @EnvironmentObject var settings: AppSettings
    let title: String
    var disabled = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.grotesk(16, .bold))
                .foregroundStyle(settings.onAccent)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(settings.accent.opacity(disabled ? 0.4 : 1), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .shadow(color: settings.accent.opacity(disabled ? 0 : 0.45), radius: 12, y: 8)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }
}

private struct OnboardingLink: View {
    @EnvironmentObject var settings: AppSettings
    let title: String
    var color: Color? = nil
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.grotesk(14, .semibold)).foregroundStyle(color ?? settings.ink)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct OnboardingRadio: View {
    @EnvironmentObject var settings: AppSettings
    let on: Bool
    var body: some View {
        Circle()
            .strokeBorder(on ? settings.accent : settings.line, lineWidth: on ? 6 : 2)
            .frame(width: 22, height: 22)
            .accessibilityHidden(true)
    }
}

/// The chosen home club: hero band, name, venue and facility facts.
private struct OnboardingClubCard: View {
    @EnvironmentObject var settings: AppSettings
    let club: DirectoryClub
    let onClear: () -> Void

    private var facts: [String] {
        [club.sheets > 0 ? "\(club.sheets) sheets" : "", club.iceType.isEmpty ? "" : "\(club.iceType) ice",
         club.yearFounded > 0 ? "Est. \(club.yearFounded)" : ""].filter { !$0.isEmpty }
    }

    var body: some View {
        Button(action: onClear) {
            VStack(alignment: .leading, spacing: 0) {
                ZStack(alignment: .topLeading) {
                    LinearGradient(colors: [Color(hex: 0x2F6B8F), Color(hex: 0x1F2D36)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    PebbleOverlay(opacity: settings.pebbleOpacity, tint: .white.opacity(0.35))
                    HouseRing(size: 168).opacity(0.9).frame(maxWidth: .infinity, alignment: .trailing).offset(x: 34, y: -38)
                    RockView(size: 62, full: true).frame(maxWidth: .infinity, alignment: .trailing).padding(.trailing, 30).padding(.top, 24)
                    Text([club.region, club.association].filter { !$0.isEmpty }.joined(separator: " · ").uppercased())
                        .font(.mono(10, .medium)).tracking(1.6).foregroundStyle(.white.opacity(0.9))
                        .padding(.leading, 16).padding(.top, 14)
                    HStack(spacing: 7) {
                        Circle().strokeBorder(.white, lineWidth: 6).frame(width: 20, height: 20)
                        Text("Home ice").font(.grotesk(12, .bold)).foregroundStyle(.white)
                    }
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.leading, 16).padding(.bottom, 12)
                }
                .frame(height: 112)
                .clipped()
                VStack(alignment: .leading, spacing: 4) {
                    Text(club.name).font(.serif(25)).foregroundStyle(settings.ink)
                    Text((club.venue.isEmpty || club.venue == "Dedicated facility" ? "" : club.venue + " · ")
                         + "\(club.city), \(ClubDirectory.stateAbbr(club.state))")
                        .font(.grotesk(13, .medium)).foregroundStyle(settings.muted)
                    if !facts.isEmpty {
                        HStack(spacing: 6) {
                            ForEach(facts, id: \.self) { f in
                                Text(f).font(.mono(10, .medium)).foregroundStyle(settings.ink)
                                    .padding(.horizontal, 8).padding(.vertical, 4)
                                    .background(settings.panel, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                            }
                        }
                        .padding(.top, 8)
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(settings.card)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(settings.accent, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(club.name), home ice, \(club.city), \(club.state)")
        .accessibilityAddTraits(.isSelected)
        .accessibilityHint("Clears the home club")
        .accessibilityIdentifier("curlplan.onboarding.selected")
    }
}

private struct OnboardingClubRow: View {
    @EnvironmentObject var settings: AppSettings
    let club: DirectoryClub
    let onPick: () -> Void

    private var meta: String {
        [club.city, club.sheets > 0 ? "\(club.sheets) sheets" : "", club.iceType,
         club.yearFounded > 0 ? "\(club.yearFounded)" : ""].filter { !$0.isEmpty }.joined(separator: " · ")
            + " · " + ClubDirectory.stateAbbr(club.state)
    }

    var body: some View {
        Button(action: onPick) {
            HStack(spacing: 12) {
                Text(ClubDirectory.code(club.name))
                    .font(.mono(12, .semibold)).foregroundStyle(settings.accent)
                    .frame(width: 44, height: 44)
                    .background(settings.panel, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(club.name).font(.grotesk(15, .bold)).foregroundStyle(settings.ink)
                    Text(meta).font(.mono(10, .medium)).foregroundStyle(settings.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 6)
                OnboardingRadio(on: false)
            }
            .padding(12)
            .background(settings.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(settings.line, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("curlplan.onboarding.club.\(club.id)")
    }
}
