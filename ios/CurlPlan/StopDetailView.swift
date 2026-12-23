import SwiftUI
import MapKit

// Club page — one page, two layers kept distinct: the club (people and play, blue)
// and its ice and building (facility, red). Mirrors the web viewStop: Overview,
// The Ice and Community tabs. Facility facts come from the club directory
// (data/curling-clubs.json); unknown data (members, amenities, photos) is omitted.
struct StopDetailView: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var heroHeight: CGFloat = 248
    let stopID: String

    enum ClubTab: String, CaseIterable { case overview, ice, community }
    /// Every opening has its own identity. With a fixed one, a form reopened while the last
    /// one was still closing came back with its old fields, even after "Discard draft".
    private struct Opening: Identifiable {
        enum Form { case visit, iceRead, review(ReviewEntry?) }
        let id = UUID()
        let form: Form
    }
    @State private var tab: ClubTab = .overview
    @State private var opening: Opening?
    @State private var deletingReview: ReviewEntry?

    var body: some View {
        Group {
            if let stop = store.stop(stopID) {
                VStack(spacing: 0) {
                    if tab == .overview { hero(stop) } else { collapsedHead(stop) }
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 15) {
                            switch tab {
                            case .overview: overview(stop)
                            case .ice: ice(stop)
                            case .community: community(stop)
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 14)
                        .padding(.bottom, 24)
                    }
                    .clipped()
                    actions(stop)
                }
                .background(settings.screen)
                .ignoresSafeArea(edges: tab == .overview ? .top : [])
            } else {
                settings.screen
            }
        }
        .navigationBarHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $opening) { opening in
            Group {
                switch opening.form {
                case .visit:              LogVisitSheet(stopID: stopID)
                case .iceRead:            AddIceReadSheet(stopID: stopID)
                case .review(let review): WriteReviewSheet(stopID: stopID, editingReview: review)
                }
            }
            .id(opening.id)
        }
        .alert("Delete this review?", isPresented: Binding(
            get: { deletingReview != nil }, set: { if !$0 { deletingReview = nil } }
        )) {
            Button("Delete review", role: .destructive) {
                if let review = deletingReview { store.deleteReview(stopID, id: review.id) }
                deletingReview = nil
            }
            Button("Cancel", role: .cancel) { deletingReview = nil }
        } message: { Text("This removes your local review. This cannot be undone.") }
    }

    // MARK: Derived

    private func isHome(_ stop: Stop) -> Bool { store.isRealAccount && store.homeStop()?.id == stop.id }

    private func rating(_ stop: Stop) -> (avg: String, value: Double, reviews: [Store.ClubReview]) {
        let list = store.clubReviews(stop)
        guard !list.isEmpty else { return ("—", 0, list) }
        let v = Double(list.map(\.stars).reduce(0, +)) / Double(list.count)
        return (String(format: "%.1f", v), v, list)
    }

    private func directionsURL(_ stop: Stop) -> URL {
        let q = stop.dir.map { $0.address.isEmpty ? stop.club + ", " + stop.prov : $0.address } ?? stop.club + ", " + stop.prov
        var c = URLComponents(string: "https://maps.apple.com/")!
        c.queryItems = [URLQueryItem(name: "q", value: q), URLQueryItem(name: "ll", value: "\(stop.lat),\(stop.lng)")]
        return c.url!
    }

    /// "Kelowna Curling Club" -> ("Kelowna", "Curling Club"); the suffix renders in italics.
    private func titleParts(_ name: String) -> (String, String) {
        let pattern = #"^(.*?)\s+(Curling Club|Curling Center|Curling Centre|CC)$"#
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let m = re.firstMatch(in: name, range: NSRange(name.startIndex..., in: name)),
              let a = Range(m.range(at: 1), in: name), let b = Range(m.range(at: 2), in: name) else { return (name, "") }
        return (String(name[a]), String(name[b]))
    }

    // MARK: Hero (Overview) + collapsed head (The Ice, Community)

    private func hero(_ stop: Stop) -> some View {
        let d = stop.dir
        let parts = titleParts(stop.club)
        let badge = d.map { "CLUB" + ($0.yearFounded > 0 ? " · EST. \($0.yearFounded)" : "") } ?? "CLUB · \(stop.prov) · SAMPLE"
        let sub: String = d.map {
            (isHome(stop) ? "Home ice — " : "") + ($0.sheets > 0 ? "\($0.sheets) sheets · " : "") + "\($0.city), \(stop.prov)"
        } ?? stop.name + (stop.dates.isEmpty ? "" : " · " + stop.dates)
        return VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                LinearGradient(colors: [Color(hex: 0x2F6B8F), Color(hex: 0x1F2D36)], startPoint: .topLeading, endPoint: .bottomTrailing)
                PebbleOverlay(opacity: settings.pebbleOpacity, tint: .white.opacity(0.3))
                Rectangle().fill(.white.opacity(0.14)).frame(height: 2).offset(y: -78)
                Rectangle().fill(Color(hex: 0xC0402C).opacity(0.5)).frame(height: 2).offset(y: -78)
                Rectangle().fill(.white.opacity(0.14)).frame(height: 1.5).offset(y: -42)
                HouseRing(size: 210).opacity(0.45)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .offset(x: 54, y: -54)
                LinearGradient(stops: [.init(color: Color(hex: 0x070B0E).opacity(0.86), location: 0),
                                       .init(color: Color(hex: 0x070B0E).opacity(0.42), location: 0.3),
                                       .init(color: Color(hex: 0x070B0E).opacity(0), location: 0.6)],
                               startPoint: .bottom, endPoint: .top)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 7) {
                        Circle().fill(Color(hex: 0x8FC1DE)).frame(width: 6, height: 6)
                        Text(badge).font(.mono(10, .semibold)).tracking(1).foregroundStyle(.white)
                    }
                    .padding(.horizontal, 11).padding(.vertical, 4)
                    .background(Color(hex: 0x2F6F93).opacity(0.5), in: Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(0.28), lineWidth: 1))
                    (Text(parts.0) + Text(parts.1.isEmpty ? "" : " " + parts.1).italic())
                        .font(.serif(33)).foregroundColor(.white)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text(sub).font(.mono(11, .medium)).foregroundStyle(.white.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 38)
            }
            .frame(maxWidth: .infinity)
            .frame(height: heroHeight)
            .clipped()
            .overlay(alignment: .topLeading) {
                CircleBackButton(onDark: true) { dismiss() }
                    .frame(width: 44, height: 44)
                    .padding(.leading, 18).padding(.top, 54)
            }
            .overlay(alignment: .topTrailing) {
                HStack(spacing: 9) {
                    heroFollow(stop)
                    Link(destination: directionsURL(stop)) { heroIcon("arrow.up.right") }
                        .accessibilityLabel("Directions to \(stop.club), opens Maps")
                    clubShareLink(stop)
                }
                .padding(.trailing, 18).padding(.top, 54)
            }

            VStack(spacing: 6) {
                strip(stop).padding(.top, -26)
                tabs(stop)
            }
            .padding(.horizontal, 20)
        }
    }

    private func heroIcon(_ name: String, on: Bool = false) -> some View {
        Image(systemName: name).font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
            .frame(width: 44, height: 44)
            .background(on ? settings.houseBlue : Color.white.opacity(0.18), in: Circle())
    }

    private func heroFollow(_ stop: Stop) -> some View {
        let on = store.isFollowingClub(stop.id)
        return Button { store.toggleFollowClub(stop.id) } label: { heroIcon(on ? "heart.fill" : "heart", on: on) }
            .buttonStyle(.plain)
            .accessibilityLabel(on ? "Unfollow \(stop.club)" : "Follow \(stop.club)")
            .accessibilityAddTraits(on ? [.isSelected] : [])
    }

    private func clubShareLink(_ stop: Stop) -> some View {
        let share = ClubShare.payload(for: stop)
        return ShareLink(item: share.webURL, subject: Text(share.previewTitle), message: Text(share.message),
                         preview: SharePreview(Text(share.previewTitle), icon: Image(systemName: "circle.circle"))) {
            heroIcon("square.and.arrow.up")
        }
        .accessibilityLabel("Share club link")
        .accessibilityValue(share.previewTitle + " · " + share.webURL.absoluteString)
        .accessibilityIdentifier("curlplan.club.share")
        .accessibilityHint("Shares the club name, city, and a web link")
    }

    private func strip(_ stop: Stop) -> some View {
        let d = stop.dir
        let r = rating(stop)
        return HStack(spacing: 0) {
            stripCell((d?.sheets ?? 0) > 0 ? "\(d!.sheets)" : "—", "SHEETS", dot: .ice)
            VRule()
            stripCell("\(store.visits(stop.id).count)", "VISITS", dot: .club)
            VRule()
            stripCell(stop.record, d == nil ? "SAMPLE W–L" : "YOUR W–L", dot: .you)
            VRule()
            stripCell(r.avg, "RATING", dot: .club, accent: true)
        }
        .padding(.vertical, 13)
        .cpCard()
        .shadow(color: .black.opacity(0.18), radius: 14, y: 10)
    }

    private enum Layer { case ice, club, you }
    private func layerColor(_ l: Layer) -> Color {
        switch l { case .ice: return settings.houseRed; case .club: return settings.houseBlue; case .you: return Color(hex: 0x9AA6AD) }
    }

    private func stripCell(_ value: String, _ label: String, dot: Layer, accent: Bool = false) -> some View {
        VStack(spacing: 5) {
            Text(value).font(.serif(22)).foregroundStyle(accent ? settings.accent : settings.ink)
                .lineLimit(1).minimumScaleFactor(0.6)
            HStack(spacing: 4) {
                Circle().fill(layerColor(dot)).frame(width: 5, height: 5).accessibilityHidden(true)
                Text(label).font(.mono(9, .medium)).foregroundStyle(settings.muted).lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func tabs(_ stop: Stop) -> some View {
        let items: [(ClubTab, String, Layer?)] = [(.overview, "Overview", nil), (.ice, "The Ice", .ice), (.community, "Community", .club)]
        return VStack(spacing: 0) {
            HStack(spacing: 20) {
                ForEach(items, id: \.0) { item in
                    let on = tab == item.0
                    Button { tab = item.0 } label: {
                        VStack(spacing: 0) {
                            Text(item.1).font(.grotesk(14, on ? .bold : .medium))
                                .foregroundStyle(on ? settings.ink : settings.muted)
                                .frame(minHeight: 42)
                            Rectangle().fill(on ? (item.2.map(layerColor) ?? settings.ink) : .clear).frame(height: 2.5)
                        }
                        .fixedSize(horizontal: true, vertical: false)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? [.isSelected] : [])
                    .accessibilityIdentifier("curlplan.club.tab.\(item.0.rawValue)")
                }
                Spacer(minLength: 0)
            }
            Rectangle().fill(settings.line).frame(height: 1)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(stop.club)
    }

    private func collapsedHead(_ stop: Stop) -> some View {
        let layerIce = tab == .ice
        return VStack(spacing: 8) {
            HStack(spacing: 12) {
                CircleBackButton { dismiss() }
                    .frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(stop.club.replacingOccurrences(of: #"\s+Curling Club$"#, with: " CC", options: [.regularExpression, .caseInsensitive]))
                        .font(.grotesk(16, .bold)).foregroundStyle(settings.ink)
                    HStack(spacing: 6) {
                        Circle().fill(layerColor(layerIce ? .ice : .club)).frame(width: 6, height: 6)
                        Text(layerIce ? "THE ICE" : "THE CLUB").font(.mono(10, .medium)).foregroundStyle(settings.muted)
                    }
                }
                Spacer(minLength: 6)
                if layerIce {
                    Link(destination: directionsURL(stop)) { headIcon("arrow.up.right", on: false) }
                        .accessibilityLabel("Directions to \(stop.club), opens Maps")
                } else {
                    let on = store.isFollowingClub(stop.id)
                    Button { store.toggleFollowClub(stop.id) } label: { headIcon(on ? "heart.fill" : "heart", on: on) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(on ? "Unfollow \(stop.club)" : "Follow \(stop.club)")
                        .accessibilityAddTraits(on ? [.isSelected] : [])
                }
            }
            tabs(stop)
        }
        .padding(.horizontal, 18)
        .padding(.top, 4)
    }

    private func headIcon(_ name: String, on: Bool) -> some View {
        Image(systemName: name).font(.system(size: 16, weight: .semibold))
            .foregroundStyle(on ? .white : settings.ink)
            .frame(width: 44, height: 44)
            .background(on ? settings.houseBlue : settings.card, in: Circle())
            .overlay(Circle().strokeBorder(on ? settings.houseBlue : settings.line, lineWidth: 1.5))
    }

    // MARK: Shared section pieces

    private func sec(_ dot: Layer, _ label: String, sub: String? = nil, add: (() -> Void)? = nil, addLabel: String = "Ice read") -> some View {
        HStack {
            HStack(spacing: 7) {
                Circle().fill(layerColor(dot)).frame(width: 7, height: 7).accessibilityHidden(true)
                if let sub {
                    Text(label.uppercased() + " ·").font(.mono(11, .medium)).foregroundStyle(settings.muted)
                    Text(sub.uppercased()).font(.mono(11, .medium)).foregroundStyle(settings.muted)
                } else {
                    Text(label.uppercased()).font(.mono(11, .medium)).foregroundStyle(settings.muted)
                }
            }
            .tracking(dynamicTypeSize.isAccessibilitySize ? 0 : 1.2)
            .fixedSize(horizontal: false, vertical: true)
            Spacer()
            if let add {
                Button(action: add) {
                    Text("+ Add").font(.grotesk(12, .semibold)).foregroundStyle(settings.accent)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(addLabel)
                .accessibilityHint("Adds your ice read for this club")
                .padding(.vertical, -10)
            }
        }
    }

    private func iceCells(_ stop: Stop, thirdLabel: String? = nil) -> some View {
        let reads = store.iceReads(stop.id)
        let r = reads.first
        let sample = r == nil && stop.dir == nil
        let speed = r?.speed ?? stop.iceSpeed
        let curl = r?.curl ?? stop.iceCurl
        let speedLabel = r.map { $0.date.map { "SPEED · " + $0 } ?? "SPEED" }
            ?? (sample ? "SPEED · \(stop.iceSpeedSec) · SAMPLE" : "SPEED")
        let layout: AnyLayout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 9)) : AnyLayout(HStackLayout(spacing: 9))
        return layout {
            iceCell(speed.isEmpty ? "—" : speed, speedLabel.uppercased())
            iceCell(curl.isEmpty ? "—" : curl, "CURL", suffix: curl.isEmpty || curl == "—" ? nil : "ft")
            iceCell("\(reads.count)", thirdLabel ?? (reads.count == 1 ? "YOUR READ" : "YOUR READS"), accent: true)
        }
    }

    private func iceCell(_ value: String, _ label: String, suffix: String? = nil, accent: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value).font(.serif(22)).foregroundStyle(accent ? settings.accent : settings.ink)
                if let suffix { Text(suffix).font(.grotesk(12)).foregroundStyle(settings.muted) }
            }
            Text(label).font(.mono(10, .semibold))
                .tracking(dynamicTypeSize.isAccessibilitySize ? 0 : 0.6)
                .foregroundStyle(settings.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 11).padding(.horizontal, 12)
        .cpCard(radius: 14)
        .accessibilityElement(children: .combine)
    }

    private func gameRow(_ g: GameLine) -> some View {
        HStack(spacing: 10) {
            Circle().fill(g.res == "W" ? settings.accent : settings.muted)
                .opacity(g.res == "W" ? 1 : 0.6).frame(width: 7, height: 7)
            Text(g.label).font(.grotesk(13, .semibold)).foregroundStyle(settings.ink)
            Spacer()
            Text(g.score).font(.serif(16)).foregroundStyle(settings.ink)
            ResultBadge(res: g.res)
        }
        .padding(.vertical, 10).padding(.horizontal, 13)
        .accessibilityElement(children: .combine)
    }

    private func visitRow(_ v: VisitEntry) -> some View {
        HStack(spacing: 10) {
            Circle().fill(settings.houseBlue).frame(width: 7, height: 7)
            Text("Visit · \(v.date)").font(.grotesk(13, .semibold)).foregroundStyle(settings.ink)
            Spacer()
            if !v.note.isEmpty {
                Text(v.note).font(.mono(10, .medium)).foregroundStyle(settings.muted)
                    .lineLimit(2).multilineTextAlignment(.trailing).frame(maxWidth: 170, alignment: .trailing)
            }
        }
        .padding(.vertical, 10).padding(.horizontal, 13)
        .accessibilityElement(children: .combine)
    }

    private func divided<Item, Row: View>(_ items: [Item], @ViewBuilder row: @escaping (Item) -> Row) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { i, item in
                row(item)
                if i < items.count - 1 { Rectangle().fill(settings.line).frame(height: 1) }
            }
        }
    }

    // MARK: Overview

    @ViewBuilder private func overview(_ stop: Stop) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            sec(.ice, "The ice", sub: "Ice read", add: { opening = Opening(form: .iceRead) })
            iceCells(stop)
        }
        VStack(alignment: .leading, spacing: 8) {
            sec(.club, "The club", sub: "Your history")
            let visits = store.visits(stop.id)
            VStack(spacing: 0) {
                if stop.games.isEmpty && visits.isEmpty {
                    HStack {
                        Text("No games or visits logged here yet").font(.grotesk(13, .medium)).foregroundStyle(settings.muted)
                        Spacer()
                    }
                    .padding(.vertical, 11).padding(.horizontal, 13)
                } else {
                    divided(stop.games) { gameRow($0) }
                    if !stop.games.isEmpty && !visits.isEmpty { Rectangle().fill(settings.line).frame(height: 1) }
                    divided(visits) { visitRow($0) }
                }
            }
            .cpCard()
            if !stop.games.isEmpty && stop.dir == nil {
                Text("GAMES SHOWN ARE SAMPLE DATA").font(.mono(10, .medium)).foregroundStyle(settings.muted)
            }
        }
        if !stop.met.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                sec(.club, "The club", sub: "People you met here")
                people(stop)
            }
        }
    }

    private func people(_ stop: Stop) -> some View {
        VStack(spacing: 12) {
            ForEach(stop.met, id: \.self) { id in
                if let c = store.curler(id) {
                    Group {
                        if dynamicTypeSize.isAccessibilitySize {
                            VStack(alignment: .leading, spacing: 10) { personLink(c); personFollowButton(c) }
                        } else {
                            HStack(spacing: 11) { personLink(c); Spacer(); personFollowButton(c) }
                        }
                    }
                }
            }
        }
        // On a card, like the history list: rows that rest against the solid tab bar
        // keep one background for the contrast audit.
        .padding(.vertical, 10)
        .padding(.horizontal, 13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cpCard()
    }

    private func personLink(_ curler: Curler) -> some View {
        NavigationLink(value: Route.curler(curler.id)) {
            HStack(spacing: 11) {
                AvatarView(initials: curler.initials, size: 40)
                VStack(alignment: .leading, spacing: 1) {
                    Text(curler.name).font(.grotesk(14, .bold)).foregroundStyle(settings.ink)
                    Text("\(curler.role.uppercased()) · \(curler.club.uppercased())")
                        .font(.mono(11, .medium)).foregroundStyle(settings.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func personFollowButton(_ curler: Curler) -> some View {
        PillButton(title: store.isFollowing(curler.id) ? "Following" : "Follow",
                   filled: !store.isFollowing(curler.id)) {
            store.toggleFollow(curler.id)
        }
        .accessibilityLabel((store.isFollowing(curler.id) ? "Unfollow " : "Follow ") + curler.name)
    }

    // MARK: The Ice

    @ViewBuilder private func ice(_ stop: Stop) -> some View {
        let d = stop.dir
        let reads = store.iceReads(stop.id)
        HStack(spacing: 0) {
            factCell((d?.sheets ?? 0) > 0 ? "\(d!.sheets)" : "—", "SHEETS")
            VRule()
            factCell((d?.yearFounded ?? 0) > 0 ? "\(d!.yearFounded)" : "—", "FOUNDED")
            VRule()
            factCell(d.map { $0.iceType.isEmpty ? "—" : ($0.iceType == "Dedicated" ? "Ded." : $0.iceType) } ?? "—", "ICE")
        }
        .padding(.vertical, 12)
        .cpCard()
        VStack(alignment: .leading, spacing: 8) {
            sec(.ice, "Ice read", sub: "\(reads.count) of your reads", add: { opening = Opening(form: .iceRead) }, addLabel: "Add ice read")
            iceCells(stop, thirdLabel: "READS")
        }
        if !reads.isEmpty {
            VStack(spacing: 0) {
                HStack {
                    Text("Your ice reads").font(.grotesk(12, .semibold)).foregroundStyle(settings.ink)
                    Spacer()
                    Text("\(reads.count)").font(.mono(10, .medium)).foregroundStyle(settings.muted)
                }
                .padding(.vertical, 11).padding(.horizontal, 13)
                Rectangle().fill(settings.line).frame(height: 1)
                divided(reads) { r in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("\(r.speed) · \(r.curl) ft").font(.grotesk(13, .semibold)).foregroundStyle(settings.ink)
                            Spacer()
                            Text("\(r.date ?? "Date not recorded") · \(r.sheet.flatMap { $0.isEmpty ? nil : "Sheet " + $0 } ?? "Sheet not recorded")")
                                .font(.mono(10, .medium)).foregroundStyle(settings.muted)
                        }
                        if !r.note.isEmpty {
                            Text(r.note).font(.mono(10, .medium)).foregroundStyle(settings.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.vertical, 9).padding(.horizontal, 13)
                    .accessibilityElement(children: .combine)
                }
            }
            .cpCard()
        }
        if let d, !d.venue.isEmpty, d.venue != "Dedicated facility" {
            VStack(alignment: .leading, spacing: 8) {
                sec(.ice, "The building")
                VStack(alignment: .leading, spacing: 3) {
                    Text(d.venue).font(.grotesk(14, .semibold)).foregroundStyle(settings.ink)
                    Text([d.iceType.isEmpty ? "" : d.iceType + " ice", d.region].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.mono(11, .medium)).foregroundStyle(settings.muted)
                }
                .padding(.vertical, 12).padding(.horizontal, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .cpCard()
            }
        }
        VStack(alignment: .leading, spacing: 8) {
            sec(.ice, "Getting there")
            gettingThere(stop)
        }
    }

    private func factCell(_ value: String, _ label: String) -> some View {
        VStack(spacing: 5) {
            Text(value).font(.serif(22)).foregroundStyle(settings.ink).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.mono(9, .medium)).foregroundStyle(settings.muted)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func gettingThere(_ stop: Stop) -> some View {
        let coord = CLLocationCoordinate2D(latitude: stop.lat, longitude: stop.lng)
        let address = stop.dir.map { $0.address.isEmpty ? stop.club + ", " + stop.prov : $0.address } ?? stop.club + ", " + stop.prov
        return ZStack(alignment: .bottom) {
            Map(initialPosition: .region(MKCoordinateRegion(center: coord, span: .init(latitudeDelta: 0.03, longitudeDelta: 0.03))),
                interactionModes: []) {
                Annotation(stop.club, coordinate: coord) { HouseRing(size: 20).shadow(color: .black.opacity(0.4), radius: 3, y: 2) }
                    .annotationTitles(.hidden)
            }
            .mapStyle(.standard(pointsOfInterest: .excludingAll))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            HStack(spacing: 8) {
                Text(address).font(.grotesk(11, .semibold)).foregroundStyle(settings.ink)
                    .lineLimit(2)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(settings.card, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                Spacer(minLength: 0)
                Link(destination: directionsURL(stop)) {
                    Text("Directions").font(.grotesk(12, .bold)).foregroundStyle(settings.onAccent)
                        .padding(.horizontal, 13).frame(minHeight: 44)
                        .background(settings.accent, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .accessibilityLabel("Directions to \(stop.club), opens Maps")
            }
            .padding(10)
        }
        .frame(height: 150)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(settings.line, lineWidth: 1))
    }

    // MARK: Community

    @ViewBuilder private func community(_ stop: Stop) -> some View {
        let r = rating(stop)
        HStack(spacing: 16) {
            VStack(spacing: 3) {
                Text(r.avg).font(.serif(46)).foregroundStyle(settings.ink)
                StarsRow(count: Int(r.value.rounded()))
                Text("\(r.reviews.count) \(r.reviews.count == 1 ? "REVIEW" : "REVIEWS")").font(.mono(10, .medium)).foregroundStyle(settings.muted)
            }
            .frame(minWidth: 84)
            .accessibilityElement(children: .combine)
            VStack(spacing: 5) {
                ForEach([5, 4, 3, 2, 1], id: \.self) { n in
                    let c = r.reviews.filter { $0.stars == n }.count
                    HStack(spacing: 7) {
                        Text("\(n)").font(.mono(9, .medium)).foregroundStyle(settings.muted).frame(width: 8)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(settings.line)
                                Capsule().fill(settings.accent)
                                    .frame(width: r.reviews.isEmpty ? 0 : geo.size.width * CGFloat(c) / CGFloat(r.reviews.count))
                            }
                        }
                        .frame(height: 6)
                    }
                }
            }
            .accessibilityHidden(true)
        }
        let mine = store.myReview(stop.id)
        Button {
            opening = Opening(form: .review(mine))
        } label: {
            Text(mine == nil ? "Write a review" : "Edit your review").font(.grotesk(14, .bold)).foregroundStyle(settings.ink)
                .frame(maxWidth: .infinity, minHeight: 48)
                .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(settings.ink, lineWidth: 1.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("curlplan.club.review")
        if r.reviews.isEmpty {
            Text("No reviews of this club yet. Yours stays on this device.")
                .font(.grotesk(14, .medium)).foregroundStyle(settings.muted)
                .padding(14).frame(maxWidth: .infinity, alignment: .leading).cpCard()
        }
        ForEach(r.reviews) { review in reviewCard(review) }
        if !stop.met.isEmpty {
            let following = stop.met.compactMap { store.curler($0) }.filter { store.isFollowing($0.id) }.count
            HStack(spacing: 10) {
                AvatarStack(initials: stop.met.map { store.curler($0)?.initials ?? "?" },
                            accessibilityNames: stop.met.compactMap { store.curler($0)?.name })
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(stop.met.count) \(stop.met.count == 1 ? "curler" : "curlers") you met here")
                        .font(.grotesk(13, .bold)).foregroundStyle(settings.ink)
                    Text("\(following) YOU FOLLOW").font(.mono(10, .medium)).foregroundStyle(settings.muted)
                }
                Spacer()
                Button { tab = .overview } label: {
                    Text("See all").font(.grotesk(12, .semibold)).foregroundStyle(settings.accent)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("See all people you met here")
            }
            .padding(.horizontal, 2)
        }
    }

    private func reviewCard(_ review: Store.ClubReview) -> some View {
        let poster: Curler? = review.local == nil ? (review.post?.author).flatMap { store.curler($0) } : nil
        let initials = review.local != nil ? store.me.initials : (poster?.initials ?? "?")
        let name = review.local != nil ? store.me.name : (poster?.name ?? "Unknown curler")
        let when: String = {
            if let local = review.local {
                let df = DateFormatter(); df.dateFormat = "MMM yyyy"
                return df.string(from: Date(timeIntervalSince1970: local.at)).uppercased() + " · ON THIS DEVICE"
            }
            return review.post.map { $0.at.map(RelativeTime.ago) ?? $0.time ?? "" } ?? ""
        }()
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 9) {
                AvatarView(initials: initials, size: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text(name).font(.grotesk(13, .bold)).foregroundStyle(settings.ink)
                    Text(when).font(.mono(10, .medium)).foregroundStyle(settings.muted)
                }
                Spacer()
                StarsRow(count: review.stars)
                if let local = review.local {
                    Menu {
                        Button("Edit review") { opening = Opening(form: .review(local)) }
                        Button("Delete review", role: .destructive) { deletingReview = local }
                    } label: {
                        Image(systemName: "ellipsis").foregroundStyle(settings.ink)
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .accessibilityLabel("Review actions")
                    .accessibilityIdentifier("curlplan.review.actions.\(local.id)")
                }
            }
            if !review.note.isEmpty {
                Text(review.note).font(.grotesk(14)).foregroundStyle(settings.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cpCard()
    }

    // MARK: Bottom actions

    @ViewBuilder private func actions(_ stop: Stop) -> some View {
        switch tab {
        case .overview:
            let on = store.isFollowingClub(stop.id)
            actionBar {
                Button { store.toggleFollowClub(stop.id) } label: {
                    Text(on ? "Following club" : "Follow club").font(.grotesk(14, .bold))
                        .foregroundStyle(on ? settings.houseBlue : .white)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(on ? Color.clear : settings.houseBlue, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(settings.houseBlue, lineWidth: on ? 1.5 : 0))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? [.isSelected] : [])
                .accessibilityIdentifier("curlplan.club.follow")
                outlineAction("＋ Log visit", label: "Log visit") { opening = Opening(form: .visit) }
            }
        case .ice:
            actionBar {
                Button { opening = Opening(form: .visit) } label: {
                    Text("＋ Log visit").font(.grotesk(14, .bold)).foregroundStyle(settings.onAccent)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(settings.accent, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Log visit")
                outlineAction("Add ice read", label: "Add ice read") { opening = Opening(form: .iceRead) }
            }
        case .community:
            EmptyView()
        }
    }

    private func actionBar<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 0) {
            Rectangle().fill(settings.line).frame(height: 1)
            HStack(spacing: 10) { content() }
                .padding(.horizontal, 20).padding(.vertical, 12)
        }
        .background(settings.card)
    }

    private func outlineAction(_ title: String, label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.grotesk(14, .bold)).foregroundStyle(settings.ink)
                .frame(maxWidth: .infinity, minHeight: 48)
                .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(settings.ink, lineWidth: 1.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

// MARK: - Contribution sheets

private struct LogVisitSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let stopID: String

    @State private var draft = ContributionDraft()

    var body: some View {
        CreateScaffold(title: "Log a visit", subtitle: "Close keeps your draft on this device.",
                       canSave: !draft.visitDate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, onCancel: { dismiss() },
                       onSave: { store.addVisit(stopID, date: draft.visitDate, note: draft.note); dismiss() }, cancelTitle: "Close") {
            CPField(label: "Date", text: $draft.visitDate, placeholder: "Today")
            CPTextArea(label: "Note (optional)", text: $draft.note, placeholder: "Draw weight was up, great hosts…")
        }
        .modifier(ContributionDraftRecovery(stopID: stopID, kind: "visit", draft: $draft))
    }
}

private struct AddIceReadSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let stopID: String

    private var recordedDate: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: draft.date)
    }

    private var canSave: Bool { !draft.curl.trimmingCharacters(in: .whitespaces).isEmpty }

    @State private var draft = ContributionDraft()

    var body: some View {
        CreateScaffold(title: "Add an ice read", subtitle: "Close keeps your draft on this device.",
                       canSave: canSave, onCancel: { dismiss() },
                       onSave: { store.addIceRead(stopID, speed: draft.speed, curl: draft.curl.trimmingCharacters(in: .whitespaces), note: draft.note, date: recordedDate, sheet: draft.sheet); dismiss() }, cancelTitle: "Close") {
            DatePicker("Date", selection: $draft.date, displayedComponents: .date)
            CPField(label: "Sheet (optional)", text: $draft.sheet, placeholder: "e.g. 3 or A")
            CPChips(label: "Speed", options: ["Keen", "Fast", "Medium", "Slow"], selection: $draft.speed)
            CPField(label: "Curl (ft)", text: $draft.curl, placeholder: "4–5")
            CPTextArea(label: "Note (optional)", text: $draft.note, placeholder: "Straight early, more curl after the hog…")
        }
        .modifier(ContributionDraftRecovery(stopID: stopID, kind: "ice", draft: $draft))
    }
}

private struct WriteReviewSheet: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let stopID: String
    var editingReview: ReviewEntry? = nil
    @State private var draft = ReviewDraft()
    @State private var loaded = false
    @State private var confirmingDiscard = false
    @State private var saveFailed = false

    private var updatingExisting: Bool { editingReview != nil || store.myReview(stopID) != nil }

    var body: some View {
        CreateScaffold(title: updatingExisting ? "Edit review" : "Write a review",
                       subtitle: "Saved on this device. Close keeps your draft.",
                       canSave: store.reviewCanPublish(draft, updatingExisting: updatingExisting), onCancel: { dismiss() },
                       onSave: {
                           if store.saveReview(stopID, draft: draft, editingID: editingReview?.id ?? store.myReview(stopID)?.id) { dismiss() }
                           else { saveFailed = true }
                       }, cancelTitle: "Close") {
            VStack(alignment: .leading, spacing: 6) {
                Text("RATING").font(.mono(10, .medium)).tracking(1.5).foregroundStyle(settings.muted)
                StarPicker(rating: $draft.stars) { draft.starsTouched = true }
            }
            CPTextArea(label: "Review", text: $draft.note, placeholder: "Great ice, friendly club, fast bar service.", dimPlaceholder: true)
            Button("Discard draft", role: .destructive) { confirmingDiscard = true }
        }
        .onAppear {
            guard !loaded else { return }
            let existing = editingReview ?? store.myReview(stopID)
            draft = store.state.reviewDrafts[store.reviewDraftKey(stopID, editingID: existing?.id)]
                ?? existing.map { ReviewDraft(stars: $0.stars, note: $0.note, starsTouched: true) }
                ?? store.state.reviewDrafts[store.reviewDraftKey(stopID)]
                ?? ReviewDraft()
            loaded = true
        }
        .onChange(of: draft) { _, value in
            if loaded { store.saveReviewDraft(stopID, draft: value, editingID: editingReview?.id ?? store.myReview(stopID)?.id) }
        }
        .confirmationDialog("Discard this draft?", isPresented: $confirmingDiscard, titleVisibility: .visible) {
            Button("Discard draft", role: .destructive) {
                store.discardReviewDraft(stopID, editingID: editingReview?.id ?? store.myReview(stopID)?.id)
                dismiss()
            }
            .accessibilityIdentifier("curlplan.review.discard.confirm")
            Button("Keep editing", role: .cancel) {}
        } message: { Text("Your published review stays unchanged.") }
        .alert("Could not save review", isPresented: $saveFailed) {
            Button("OK", role: .cancel) {}
        } message: { Text("The review may no longer exist. Your changes have not been published.") }
    }
}

private struct ContributionDraftRecovery: ViewModifier {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let stopID: String
    let kind: String
    @Binding var draft: ContributionDraft
    @State private var loaded = false
    @State private var discard = false

    func body(content: Content) -> some View {
        VStack(spacing: 0) {
            content
            Button("Discard draft", role: .destructive) { discard = true }
                .frame(minHeight: 44)
        }
        .onAppear {
            guard !loaded else { return }
            if let saved = store.state.contributionDrafts?[store.contributionDraftKey(stopID, kind: kind)] { draft = saved }
            loaded = true
        }
        .onChange(of: draft) { _, value in
            if loaded { store.saveContributionDraft(stopID, kind: kind, draft: value) }
        }
        .alert("Discard this draft?", isPresented: $discard) {
            Button("Discard draft", role: .destructive) {
                store.discardContributionDraft(stopID, kind: kind); dismiss()
            }
            Button("Keep draft", role: .cancel) {}
        } message: { Text("Saved visits and ice readings stay unchanged.") }
    }
}
