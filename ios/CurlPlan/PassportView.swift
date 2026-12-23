import SwiftUI

struct PassportView: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var store: Store
    @EnvironmentObject var router: Router
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showSettings = false
    @State private var mapOpen = false

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    hero
                    telemetry
                    Text(store.isDemo ? "Totals cover the sample season, plus anything you log in the demo."
                         : "Totals come from the visits and results you log.")
                        .font(.grotesk(13)).foregroundStyle(settings.muted)
                    SeasonMap { mapOpen = true }
                    homeIce
                    findAClub
                    SectionHeader(title: "Your visits")
                    recentStops
                }
                .padding(.horizontal, 20)
                .padding(.top, 6)
                .padding(.bottom, 96)
            }
            .clipped()
        }
        .background(settings.screen)
        .navigationBarHidden(true)
        .sheet(isPresented: $showSettings) { SettingsSheet() }
        .fullScreenCover(isPresented: $mapOpen) {
            SeasonMapView { id in
                mapOpen = false
                // Push after the cover has gone so the club lands on the Passport stack.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    router.paths[.passport, default: []].append(.stop(id))
                }
            }
            .preferredColorScheme(settings.isArena ? .dark : .light)
        }
    }

    /// Every club in the directory is one search away, not only the season's stops.
    private var findAClub: some View {
        Button { mapOpen = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass").font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(settings.accent).frame(width: 36, height: 36)
                    .background(settings.panel, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.isRealAccount && store.homeStop() == nil ? "Find your home ice" : "Find a club")
                        .font(.grotesk(15, .bold)).foregroundStyle(settings.ink)
                    Text("SEARCH \(ClubDirectory.all.count) CLUBS BY NAME, CITY OR STATE")
                        .font(.mono(10, .medium)).foregroundStyle(settings.muted)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(settings.muted)
            }
            .padding(12)
            .cpCard()
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("curlplan.passport.findclub")
    }

    // A device season shows its home club from the directory.
    @ViewBuilder private var homeIce: some View {
        if store.isRealAccount, let home = store.homeStop() {
            SectionHeader(title: "Home ice")
            NavigationLink(value: Route.stop(home.id)) {
                HStack(spacing: 12) {
                    StopCode(home.code)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(home.name).font(.grotesk(15, .bold)).foregroundStyle(settings.ink)
                        Text((home.city.isEmpty ? "" : home.city + ", ") + home.prov
                             + ((home.dir?.sheets ?? 0) > 0 ? " · \(home.dir!.sheets) sheets" : ""))
                            .font(.mono(11, .medium)).foregroundStyle(settings.muted)
                    }
                    Spacer(minLength: 8)
                    let n = store.visits(home.id).count
                    Text("\(n) \(n == 1 ? "visit" : "visits")").font(.serif(17)).foregroundStyle(settings.ink)
                }
                .padding(12)
                .cpCard()
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("curlplan.home.\(home.id)")
        }
    }

    private var header: some View {
        HStack {
            HStack(spacing: 9) {
                HouseRing(size: 22)
                Text("CurlPlan").font(.grotesk(19, .bold)).foregroundStyle(settings.ink)
                DemoBadge()
            }
            Spacer()
            Button { showSettings = true } label: {
                AvatarView(initials: store.me.initials, size: 44)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open settings")
        }
        .padding(.horizontal, 20)
        .padding(.top, 6)
        .padding(.bottom, 12)
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 3) {
            Eyebrow(text: store.isDemo ? "Demo season" : store.backendAccountID != nil ? "Your season" : "Your device log")
            (Text("On the ice, ")
                + Text(store.passportHeadlineAccent()).foregroundColor(settings.accent).italic())
                .font(.serif(34))
                .foregroundColor(settings.ink)
                .lineSpacing(1)
                .accessibilityIdentifier("curlplan.passport.hero")
        }
    }

    private var telemetry: some View {
        let s = store.passportStats()
        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    StatCell(value: "\(s.clubs)", label: "CLUBS")
                        .accessibilityIdentifier("curlplan.stats.clubs")
                    StatCell(value: "\(s.prov)", label: "PROV")
                    StatCell(value: "\(s.games)", label: "GAMES")
                        .accessibilityIdentifier("curlplan.stats.games")
                    StatCell(value: store.passportWinLabel(s), label: "WIN", accent: true)
                        .accessibilityIdentifier("curlplan.stats.win")
                }
                .padding(.horizontal, 8)
            } else {
                HStack(spacing: 0) {
                    StatCell(value: "\(s.clubs)", label: "CLUBS")
                        .accessibilityIdentifier("curlplan.stats.clubs")
                    VRule()
                    StatCell(value: "\(s.prov)", label: "PROV")
                    VRule()
                    StatCell(value: "\(s.games)", label: "GAMES")
                        .accessibilityIdentifier("curlplan.stats.games")
                    VRule()
                    StatCell(value: store.passportWinLabel(s), label: "WIN", accent: true)
                        .accessibilityIdentifier("curlplan.stats.win")
                }
            }
        }
        .padding(.vertical, 13)
        .cpCard()
    }

    // Saved visits and sample clubs are distinct; each destination appears once.
    @ViewBuilder private var recentStops: some View {
        let mine = store.visitedStops()
        if mine.isEmpty {
            Text(store.isDemo ? "No visits logged yet — open a sample club and choose Log visit."
                 : "No visits logged yet. Open your home ice or find a club, then choose Log visit.")
                .font(.grotesk(13)).foregroundStyle(settings.muted)
                .padding(14).cpCard()
        } else {
            ForEach(mine) { entry in
                NavigationLink(value: Route.stop(entry.stop.id)) {
                    VisitedStopTile(stop: entry.stop, count: entry.count)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("curlplan.stop.\(entry.stop.id)")
            }
        }
        let samples = store.recentStops.filter { stop in !mine.contains { $0.id == stop.id } }
        if !samples.isEmpty {
            SectionHeader(title: "Sample clubs and games")
            ForEach(samples) { stop in
                NavigationLink(value: Route.stop(stop.id)) { RecentStopTile(stop: stop) }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("curlplan.stop.\(stop.id)")
            }
        }
    }
}

// MARK: - Recent stop tile (demo: record + met-people)

struct RecentStopTile: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var store: Store
    let stop: Stop

    var body: some View {
        HStack(spacing: 12) {
            StopCode(stop.code)
            VStack(alignment: .leading, spacing: 2) {
                Text(stop.name).font(.grotesk(15, .bold)).foregroundStyle(settings.ink)
                Text("\(stop.prov) · \(stop.dates)").font(.mono(11, .medium)).foregroundStyle(settings.muted)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 6) {
                Text(stop.record).font(.serif(17)).foregroundStyle(settings.ink)
                AvatarStack(
                    initials: stop.met.prefix(2).map { store.curler($0)?.initials ?? "?" },
                    accessibilityNames: stop.met.prefix(2).compactMap { store.curler($0)?.name },
                    size: 20,
                    plus: stop.plus
                )
            }
        }
        .padding(12)
        .cpCard()
    }
}

// MARK: - Visited stop tile (real account: visit count)

struct VisitedStopTile: View {
    @EnvironmentObject var settings: AppSettings
    let stop: Stop
    let count: Int

    var body: some View {
        HStack(spacing: 12) {
            StopCode(stop.code)
            VStack(alignment: .leading, spacing: 2) {
                Text(stop.name).font(.grotesk(15, .bold)).foregroundStyle(settings.ink)
                Text(Store.stopVisitSubtitle(stop)).font(.mono(11, .medium)).foregroundStyle(settings.muted)
            }
            Spacer(minLength: 8)
            Text("\(count) \(count == 1 ? "visit" : "visits")").font(.serif(17)).foregroundStyle(settings.ink)
        }
        .padding(12)
        .cpCard()
    }
}

private struct StopCode: View {
    @EnvironmentObject var settings: AppSettings
    @ScaledMetric(relativeTo: .caption) private var dimension: CGFloat = 42
    let code: String
    init(_ code: String) { self.code = code }
    var body: some View {
        Text(code)
            .font(.mono(12, .semibold))
            .foregroundStyle(settings.accent)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(width: dimension, height: dimension)
            .background(settings.panel)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - Season map (passport card)
// The same travel-order stops as the full-screen map, projected into the card
// (equirectangular, cos-latitude corrected, as the web projectStops). Pins open the
// club; the card and its expand button open the full-screen SeasonMapView.

struct SeasonMap: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var store: Store
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .caption) private var mapHeight: CGFloat = 212
    let onOpen: () -> Void

    private var mapMeta: String {
        if store.isDemo {
            let clubs = store.passportStats().clubs
            return "\(clubs) \(clubs == 1 ? "CLUB" : "CLUBS") · SAMPLE SEASON"
        }
        let n = store.visitedStops().count
        return "\(n) \(n == 1 ? "VISIT LOCATION" : "VISIT LOCATIONS") LOGGED"
    }

    static func project(_ list: [Stop], in size: CGSize, pad: EdgeInsets) -> [String: CGPoint] {
        guard !list.isEmpty else { return [:] }
        let lat0 = list.map(\.lat).reduce(0, +) / Double(list.count)
        let kx = cos(lat0 * .pi / 180)
        let xs = list.map { $0.lng * kx }, ys = list.map { -$0.lat }
        let minX = xs.min()!, maxX = xs.max()!, minY = ys.min()!, maxY = ys.max()!
        let spanX = max(maxX - minX, 1.4), spanY = max(maxY - minY, 0.9)
        let aw = max(size.width - pad.leading - pad.trailing, 40), ah = max(size.height - pad.top - pad.bottom, 40)
        let sc = min(aw / spanX, ah / spanY)
        let cx = (minX + maxX) / 2, cy = (minY + maxY) / 2
        var pts: [String: CGPoint] = [:]
        for (i, s) in list.enumerated() {
            pts[s.id] = CGPoint(x: pad.leading + aw / 2 + (xs[i] - cx) * sc, y: pad.top + ah / 2 + (ys[i] - cy) * sc)
        }
        return pts
    }

    var body: some View {
        let stops = store.mapStops()
        let home = store.homeStop()
        let real = store.isRealAccount
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let pts = SeasonMap.project(stops, in: geo.size, pad: EdgeInsets(top: 44, leading: 30, bottom: 38, trailing: 30))
            ZStack {
                settings.panel
                Path { p in
                    for fy in [14.0, 28, 42] {
                        let y = h * fy / 56
                        p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: w, y: y))
                    }
                    for fx in [25.0, 50, 75] {
                        let x = w * fx / 100
                        p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: h))
                    }
                }
                .stroke(settings.line, lineWidth: 1)
                .opacity(0.7)

                if stops.count > 1 {
                    Path { p in
                        for (i, s) in stops.enumerated() {
                            guard let cp = pts[s.id] else { continue }
                            if i == 0 { p.move(to: cp) } else { p.addLine(to: cp) }
                        }
                    }
                    .stroke(settings.accent, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [4, 4]))
                    .opacity(0.75)
                }

                PebbleOverlay(opacity: settings.pebbleOpacity)

                // The card itself opens the full map; VoiceOver uses the expand button.
                Button(action: onOpen) { Color.clear.contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .accessibilityHidden(true)

                ForEach(stops) { s in
                    let isHome = home?.id == s.id
                    let ringed = real ? isHome : s.here
                    NavigationLink(value: Route.stop(s.id)) {
                        HouseRing(size: (real ? isHome : s.big) ? 21 : 13)
                            .overlay(Circle().strokeBorder(.white.opacity(ringed ? 0.85 : 0), lineWidth: 3))
                            .shadow(color: .black.opacity(0.4), radius: 2, x: 0, y: 1)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(s.name), \(s.prov)")
                    .accessibilityHint("Open club")
                    .position(pts[s.id] ?? CGPoint(x: w / 2, y: h / 2))
                }
            }
        }
        .frame(height: mapHeight)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(settings.line, lineWidth: 1))
        .overlay(alignment: .topLeading) {
            // This is an explicit sample cue, not a live or verified location.
            if let chip = chipText(real: real, home: home) {
                HStack(spacing: 7) {
                    Circle().fill(settings.accent).frame(width: 7, height: 7)
                    Text(chip).font(.grotesk(11, .semibold)).foregroundStyle(settings.ink)
                }
                .padding(.vertical, 5)
                .padding(.horizontal, 11)
                .background(settings.card)
                .clipShape(Capsule())
                .shadow(color: .black.opacity(0.2), radius: 6, y: 2)
                .padding(13)
            }
        }
        .overlay(alignment: .topTrailing) {
            Button(action: onOpen) {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(settings.ink)
                    .frame(width: 44, height: 44)
                    .background(settings.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .shadow(color: .black.opacity(0.25), radius: 6, y: 3)
            }
            .buttonStyle(.plain)
            .padding(.top, 11).padding(.trailing, 12)
            .accessibilityLabel("Open your season map full screen")
            .accessibilityIdentifier("curlplan.map.open.full")
        }
        .overlay(alignment: .bottomTrailing) {
            Text(mapMeta)
                .font(.mono(11, .semibold))
                .tracking(dynamicTypeSize.isAccessibilitySize ? 0 : 1)
                .foregroundStyle(settings.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 5)
                .padding(.horizontal, 9)
                .background(settings.card.opacity(0.92))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .padding(12)
                .allowsHitTesting(false)
        }
    }

    private func chipText(real: Bool, home: Stop?) -> String? {
        if real { return home.map { "Home ice · " + ClubDirectory.shortName($0.club) } }
        return store.stops.first(where: { $0.here }).map { shortName($0) + " · sample stop" }
    }

    private func shortName(_ stop: Stop) -> String {
        stop.club.split(separator: " ").first.map(String.init) ?? stop.name
    }
}
