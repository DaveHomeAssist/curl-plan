import SwiftUI
import MapKit

// Full-screen season map. The web draws its own SVG projection; native uses MapKit.
// Pins are the season's stops (seed stops carry lat/lng from data/season-seed.json;
// a device season adds the home club from the directory), joined in travel order.
// Mirrors the web viewMap: filters, search, route modes, locate, summary and stop sheets.
struct SeasonMapView: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Called with a stop ID when the user chooses Open club.
    let onOpenClub: (String) -> Void

    typealias Filter = SeasonMapRules.Filter
    typealias RouteMode = SeasonMapRules.RouteMode

    /// Measured edges of the floating controls, so the first fit can keep every pin clear of them.
    private struct Chrome: Equatable {
        var map = CGRect.zero, top = CGRect.zero, zoom = CGRect.zero, route = CGRect.zero, sheet = CGRect.zero
        var measured: Bool { ![map, top, zoom, route, sheet].contains { $0.isEmpty } }
    }

    @State private var filter: Filter = .all
    @State private var route: RouteMode = .order
    @State private var query = ""
    @State private var selected: String?
    @State private var camera: MapCameraPosition = .automatic
    @State private var region: MKCoordinateRegion?
    @State private var chrome = Chrome()
    @State private var framed = false

    private var list: [Stop] { store.mapStops() }
    private var home: Stop? { store.homeStop() }

    private func visible(_ s: Stop) -> Bool {
        SeasonMapRules.matches(s, filter: filter, query: query, homeID: home?.id)
    }
    private var filtering: Bool { filter != .all || !query.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        let stops = list
        ZStack {
            map(stops)
            let searching = !directoryMatches(stops).isEmpty
            let empty = !searching && !stops.isEmpty && filtering && !stops.contains(where: visible)
            VStack(spacing: 0) {
                VStack(spacing: 0) {
                    topBar
                    if searching { directoryResults(stops) } else { chips }
                }
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { chrome.top = $0 }
                if empty { emptyPill }
                Spacer(minLength: 0)
                // While directory results are up, they get the room; the sheet comes back
                // when the search is cleared.
                if !searching {
                    HStack(alignment: .bottom) {
                        Spacer()
                        controls(stops).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 12)
                    Group {
                        if let id = selected, let st = stops.first(where: { $0.id == id }) {
                            stopSheet(st, stops)
                        } else {
                            summarySheet(stops)
                        }
                    }
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { chrome.sheet = $0 }
                    .layoutPriority(1)
                }
            }
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .background(settings.screen.ignoresSafeArea())
        .onChange(of: chrome) { _, _ in
            guard !framed, chrome.measured else { return }
            framed = true
            camera = fit(stops)
        }
        .onChange(of: filter) { _, _ in filterChanged(stops) }
        .onChange(of: query) { _, _ in filterChanged(stops) }
    }

    private func filterChanged(_ stops: [Stop]) {
        if let id = selected, let st = stops.first(where: { $0.id == id }), !visible(st) { selected = nil }
        if filtering, !stops.isEmpty, !stops.contains(where: visible), directoryMatches(stops).isEmpty {
            AccessibilityNotification.Announcement(SeasonMapRules.emptyMessage(filter: filter, query: query)).post()
        }
    }

    // MARK: Map

    private func coordinate(_ s: Stop) -> CLLocationCoordinate2D { .init(latitude: s.lat, longitude: s.lng) }

    /// Frames every stop clear of the search bar, the controls and the bottom sheet.
    private func fit(_ stops: [Stop]) -> MapCameraPosition {
        let m = chrome.map
        // Room for half a pin and its label on every side.
        let side = 44.0, pin = 24.0, label = 38.0
        let top = chrome.top.maxY - m.minY + label
        let sheet = m.maxY - chrome.sheet.minY + pin
        let bands = [
            // beside the zoom buttons, above the route button, which large text makes wide
            SeasonMapRules.Insets(top: top, leading: side, bottom: m.maxY - chrome.route.minY + pin,
                                  trailing: m.maxX - chrome.zoom.minX + pin),
            // beside all of the controls
            SeasonMapRules.Insets(top: top, leading: side, bottom: sheet, trailing: m.maxX - chrome.route.minX + pin),
            // above all of them
            SeasonMapRules.Insets(top: top, leading: side, bottom: m.maxY - chrome.zoom.minY + pin, trailing: side),
        ]
        let aboveSheet = SeasonMapRules.Insets(top: top, leading: side, bottom: sheet, trailing: side)
        guard let f = SeasonMapRules.fit(stops, width: m.width, height: m.height, bands: bands, fallback: aboveSheet) else { return .automatic }
        let world = MKMapSize.world
        return .rect(MKMapRect(x: f.x * world.width, y: f.y * world.height,
                               width: f.width * world.width, height: f.height * world.height))
    }

    private func map(_ stops: [Stop]) -> some View {
        Map(position: $camera) {
            ForEach(routeLines(stops), id: \.0) { _, coords in
                MapPolyline(coordinates: coords)
                    .stroke(settings.accent.opacity(0.85),
                            style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round, dash: [1, 9]))
            }
            ForEach(stops) { st in
                Annotation(st.name, coordinate: coordinate(st), anchor: .center) {
                    pin(st)
                }
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .mapControls { MapCompass().mapControlVisibility(.hidden) }
        .onMapCameraChange(frequency: .onEnd) { context in region = context.region }
        .ignoresSafeArea()
        .background {
            Color.clear.ignoresSafeArea()
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { chrome.map = $0 }
        }
    }

    private func routeLines(_ stops: [Stop]) -> [(String, [CLLocationCoordinate2D])] {
        SeasonMapRules.route(stops.filter(visible), home: home, mode: route)
            .map { ($0.map(\.id).joined(separator: ">"), $0.map(coordinate)) }
    }

    private func pin(_ st: Stop) -> some View {
        let isHome = home?.id == st.id
        let here = !store.isRealAccount && st.here
        let sel = selected == st.id
        let vis = visible(st)
        let size: CGFloat = sel ? 40 : here ? 24 : 20
        return Button { select(st) } label: {
            HouseRing(size: size)
                .overlay(Circle().strokeBorder(.white, lineWidth: sel ? 0 : (isHome || here) ? 3 : 0))
                .background(Circle().fill(settings.card).padding(sel ? -5 : 0))
                .shadow(color: .black.opacity(0.45), radius: sel ? 9 : 3, y: sel ? 8 : 2)
                .overlay(alignment: .top) {
                    if here || (isHome && !sel) {
                        Text(here ? "Sample stop" : "Home")
                            .font(.grotesk(10, .semibold)).foregroundStyle(.white)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(here ? settings.accent : Color(hex: 0x1B2227), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                            .fixedSize()
                            .offset(y: -26)
                    }
                }
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .opacity(vis ? 1 : 0.14)
        .disabled(!vis)
        .accessibilityHidden(!vis)
        .accessibilityLabel(st.name + (st.dates.isEmpty ? "" : ", " + st.dates))
        .accessibilityAddTraits(sel ? [.isSelected] : [])
        .accessibilityIdentifier("curlplan.map.pin.\(st.id)")
    }

    private func select(_ st: Stop) {
        selected = st.id
        let span = region.map { min($0.span.latitudeDelta, 4) } ?? 4
        withAnimation(.easeInOut(duration: 0.5)) {
            // Center a little south so the pin sits above the bottom sheet.
            camera = .region(MKCoordinateRegion(center: .init(latitude: st.lat - span * 0.18, longitude: st.lng),
                                                span: .init(latitudeDelta: span, longitudeDelta: span)))
        }
    }

    private func zoom(_ factor: Double) {
        guard let r = region else { return }
        let lat = min(max(r.span.latitudeDelta * factor, 0.02), 140)
        let lng = min(max(r.span.longitudeDelta * factor, 0.02), 300)
        withAnimation(.easeInOut(duration: 0.35)) {
            camera = .region(MKCoordinateRegion(center: r.center, span: .init(latitudeDelta: lat, longitudeDelta: lng)))
        }
    }

    private func locate(_ stops: [Stop]) {
        withAnimation(.easeInOut(duration: 0.5)) {
            if let h = home {
                camera = .region(MKCoordinateRegion(center: coordinate(h), span: .init(latitudeDelta: 3, longitudeDelta: 3)))
            } else {
                camera = fit(stops)
            }
        }
    }

    private func step(_ which: String, _ stops: [Stop]) {
        let shown = stops.filter(visible)
        guard !shown.isEmpty else { return }
        let i = shown.firstIndex { $0.id == selected }
        let next = which == "first" || i == nil ? shown[0] : shown[(i! + 1) % shown.count]
        select(next)
    }

    // MARK: Floating chrome

    private var topBar: some View {
        HStack(spacing: 10) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left").font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(settings.ink)
                    .frame(width: 44, height: 44)
                    .background(settings.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .shadow(color: .black.opacity(0.2), radius: 10, y: 6)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back to passport")
            .accessibilityIdentifier("curlplan.map.close")
            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass").foregroundStyle(settings.muted).accessibilityHidden(true)
                TextField("Search \(ClubDirectory.all.count) clubs & cities", text: $query)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .font(.grotesk(14, .medium))
                    .foregroundStyle(settings.ink)
                    .accessibilityLabel("Search clubs and cities")
                    .accessibilityIdentifier("curlplan.map.search")
                    .submitLabel(.search)
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(settings.muted)
                            .frame(width: 32, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                }
            }
            .padding(.horizontal, 13)
            .frame(minHeight: 44)
            .background(settings.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .shadow(color: .black.opacity(0.2), radius: 10, y: 6)
        }
        .padding(.horizontal, 18)
        .padding(.top, 6)
    }

    /// Clubs in the directory that match the search and are not already on the map.
    /// Any club can be opened from here, not only the ones in your season.
    private func directoryMatches(_ stops: [Stop]) -> [DirectoryClub] {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return [] }
        let onMap = Set(stops.map(\.id))
        return ClubDirectory.search(query).filter { !onMap.contains($0.id) }
    }

    private func directoryResults(_ stops: [Stop]) -> some View {
        let matches = directoryMatches(stops)
        let onMap = stops.filter(visible).count
        return VStack(alignment: .leading, spacing: 0) {
            Text("CLUB DIRECTORY · \(matches.count) \(matches.count == 1 ? "MATCH" : "MATCHES")"
                 + (onMap > 0 ? " · \(onMap) ON YOUR MAP" : ""))
                .font(.mono(10, .medium)).tracking(0.8).foregroundStyle(settings.muted)
                .padding(.horizontal, 14).padding(.top, 12).padding(.bottom, 4)
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    ForEach(matches.prefix(25)) { club in
                        Button { onOpenClub(club.id) } label: {
                            HStack(spacing: 12) {
                                HouseRing(size: 20)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(club.name).font(.grotesk(14, .bold)).foregroundStyle(settings.ink)
                                        .multilineTextAlignment(.leading)
                                    Text("\(club.city), \(ClubDirectory.stateAbbr(club.state))"
                                         + (club.sheets > 0 ? " · \(club.sheets) sheets" : ""))
                                        .font(.mono(11, .medium)).foregroundStyle(settings.muted)
                                }
                                Spacer(minLength: 8)
                                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(settings.muted)
                            }
                            .padding(.horizontal, 14)
                            .frame(minHeight: 52)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityHint("Opens the club page")
                        .accessibilityIdentifier("curlplan.map.directory.\(club.id)")
                        Rectangle().fill(settings.line).frame(height: 1).padding(.leading, 46)
                    }
                }
            }
            .frame(height: min(CGFloat(min(matches.count, 25)) * 53, 371))
        }
        .background(settings.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(0.2), radius: 12, y: 6)
        .padding(.horizontal, 18)
        .padding(.top, 10)
    }

    private var chips: some View {
        let options: [(Filter, String)] = [(.all, "All stops"), (.wins, "Wins"), (.people, "People")]
            + (home != nil ? [(.home, "Home ice")] : [])
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(options, id: \.0) { option in
                    let f = option.0, label = option.1
                    let on = filter == f
                    Button { filter = f } label: {
                        Text(label).font(.grotesk(12, .semibold))
                            .foregroundStyle(on ? settings.onAccent : settings.ink)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background(on ? settings.accent : settings.card, in: Capsule())
                            .shadow(color: .black.opacity(0.18), radius: 8, y: 4)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? [.isSelected] : [])
                    .accessibilityIdentifier("curlplan.map.filter.\(f.rawValue)")
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Filter stops")
    }

    /// Says why the map looks empty, and undoes it.
    private var emptyPill: some View {
        HStack(spacing: 4) {
            Text(SeasonMapRules.emptyMessage(filter: filter, query: query))
                .font(.grotesk(13, .semibold)).foregroundStyle(settings.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("curlplan.map.empty")
            Button { filter = .all; query = "" } label: {
                Text("Show all").font(.grotesk(13, .bold)).foregroundStyle(settings.accent)
                    .padding(.horizontal, 10)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Show all stops")
            .accessibilityIdentifier("curlplan.map.empty.reset")
        }
        .padding(.leading, 16).padding(.trailing, 6)
        .background(settings.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.2), radius: 10, y: 6)
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func controls(_ stops: [Stop]) -> some View {
        VStack(alignment: .trailing, spacing: 12) {
            VStack(spacing: 12) {
                VStack(spacing: 0) {
                    Button { zoom(0.5) } label: { Image(systemName: "plus").frame(width: 44, height: 44).contentShape(Rectangle()) }
                        .accessibilityLabel("Zoom in")
                    Rectangle().fill(settings.line).frame(width: 44, height: 1)
                    Button { zoom(2) } label: { Image(systemName: "minus").frame(width: 44, height: 44).contentShape(Rectangle()) }
                        .accessibilityLabel("Zoom out")
                }
                .buttonStyle(.plain)
                .font(.system(size: 18, weight: .regular))
                .foregroundStyle(settings.ink)
                .background(settings.card, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                .shadow(color: .black.opacity(0.2), radius: 10, y: 6)

                Button { locate(stops) } label: {
                    Image(systemName: "location.viewfinder").font(.system(size: 18))
                        .foregroundStyle(settings.accent)
                        .frame(width: 44, height: 44)
                        .background(settings.card, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                        .shadow(color: .black.opacity(0.2), radius: 10, y: 6)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(home != nil ? "Center on home ice" : "Center on your season")
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { chrome.zoom = $0 }

            Button { route = route.next } label: {
                HStack(spacing: 9) {
                    Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                        .foregroundStyle(settings.accent).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("ROUTE").font(.mono(9, .medium)).foregroundStyle(settings.muted)
                        Text(route.label).font(.grotesk(12, .bold)).foregroundStyle(settings.ink)
                    }
                }
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .background(settings.card, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                .shadow(color: .black.opacity(0.2), radius: 10, y: 6)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Route: \(route.label)")
            .accessibilityHint("Changes how stops are joined")
            .accessibilityIdentifier("curlplan.map.route")
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { chrome.route = $0 }
        }
    }

    // MARK: Sheets

    private func sheet<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule().fill(settings.line).frame(width: 38, height: 5)
                .frame(maxWidth: .infinity).padding(.bottom, 14)
                .accessibilityHidden(true)
            // Very large text can outgrow the room left. It scrolls then, so the search bar
            // and back button stay on screen and the buttons at the bottom can be reached.
            ViewThatFits(in: .vertical) {
                VStack(alignment: .leading, spacing: 0) { content() }
                ScrollView { VStack(alignment: .leading, spacing: 0) { content() } }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 16)
        .background(settings.card, in: UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.25), radius: 20, y: -8)
        .background(alignment: .bottom) { settings.card.frame(height: 40).ignoresSafeArea(edges: .bottom) }
    }

    private func summarySheet(_ stops: [Stop]) -> some View {
        let s = store.seasonMapStats(stops)
        let shown = stops.filter(visible).count
        // Totals stay the season's; the line under the title says how much of it is showing.
        let meta = filtering && !stops.isEmpty ? "Showing \(shown) of \(stops.count) \(stops.count == 1 ? "stop" : "stops")"
            : store.isRealAccount
            ? "\(Store.seasonLabel()) · on this device"
            : Seed.me.season.replacingOccurrences(of: "Season ", with: "")
                .replacingOccurrences(of: "in progress", with: "sample season")
        return sheet {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Your season map").font(.serif(24)).foregroundStyle(settings.ink)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text(meta.uppercased()).font(.mono(10, .medium)).foregroundStyle(settings.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("curlplan.map.meta")
                }
                Spacer()
                if shown > 1 {
                    Button { step("first", stops) } label: {
                        Text("Timeline ›").font(.grotesk(12, .semibold)).foregroundStyle(settings.accent)
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Timeline, first stop")
                    .accessibilityIdentifier("curlplan.map.timeline")
                }
            }
            .padding(.bottom, 13)
            HStack(spacing: 0) {
                statCell("\(s.clubs)", "CLUBS")
                    .accessibilityIdentifier("curlplan.map.clubs")
                VRule()
                statCell("\(s.regions)", s.regionLabel)
                VRule()
                statCell(s.km, s.distanceLabel)
                    .accessibilityIdentifier("curlplan.map.distance")
                VRule()
                statCell("\(s.met)", "MET", accent: true)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 12)
            .background(settings.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            Text(stops.isEmpty
                 ? "No stops yet. Log a visit at any club and it lands here."
                 : "Tap any house pin to pull up the stop · drag to pan, pinch to zoom")
                .font(.grotesk(11, .medium)).foregroundStyle(settings.muted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, 12)
        }
    }

    private func statCell(_ value: String, _ label: String, accent: Bool = false) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.serif(22)).foregroundStyle(accent ? settings.accent : settings.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(label).font(.mono(9, .medium)).foregroundStyle(settings.muted)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func stopSheet(_ st: Stop, _ stops: [Stop]) -> some View {
        let read = store.latestIceRead(st.id)
        let speed = read?.speed ?? st.iceSpeed
        let curl = read?.curl ?? st.iceCurl
        let visits = store.visits(st.id).count
        let people = st.met.compactMap { store.curler($0) }
        let names = people.map { $0.name.split(separator: " ").first.map(String.init) ?? $0.name }
        let peopleLabel = names.count > 1 ? names.dropLast().joined(separator: ", ") + " & " + names.last!
            : (names.first ?? "No one logged here yet")
        let shown = stops.filter(visible)
        let idx = shown.firstIndex { $0.id == st.id } ?? 0
        let record = st.record != "—" ? st.record : (visits > 0 ? "\(visits) \(visits == 1 ? "visit" : "visits")" : "—")
        return sheet {
            HStack(alignment: .top, spacing: 13) {
                Text(st.code).font(.mono(13, .semibold)).foregroundStyle(settings.accent)
                    .frame(width: 50, height: 50)
                    .background(settings.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    Text(st.name).font(.serif(25)).foregroundStyle(settings.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(Store.stopSheetPlace(st)).font(.mono(10, .medium)).foregroundStyle(settings.muted)
                        .accessibilityIdentifier("curlplan.map.stop.place")
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                Text(record).font(.serif(22)).foregroundStyle(settings.accent)
            }
            .padding(.bottom, 15)
            HStack(spacing: 8) {
                mini(speed.isEmpty ? "—" : speed, "SPEED")
                mini(curl.isEmpty ? "—" : (curl == "—" ? curl : curl + " ft"), "CURL")
                mini("\(st.games.count)", "GAMES")
                mini("\(people.count)", "MET")
            }
            .padding(.bottom, 14)
            Text("PEOPLE YOU MET HERE").font(.mono(10, .medium)).tracking(1.4).foregroundStyle(settings.muted)
                .padding(.bottom, 9)
            HStack(spacing: 10) {
                if !people.isEmpty {
                    AvatarStack(initials: people.map(\.initials), accessibilityNames: people.map(\.name), size: 32)
                }
                Text(peopleLabel).font(.grotesk(13, .medium)).foregroundStyle(settings.muted)
                Spacer(minLength: 0)
                if shown.count > 1 {
                    Button { step("next", stops) } label: {
                        Text("\(idx + 1)/\(shown.count) ›").font(.grotesk(12, .semibold)).foregroundStyle(settings.accent)
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Next stop, \(idx + 1) of \(shown.count)")
                    .accessibilityIdentifier("curlplan.map.next")
                }
            }
            .padding(.bottom, 16)
            HStack(spacing: 10) {
                Button { onOpenClub(st.id) } label: {
                    Text("Open club").font(.grotesk(15, .bold)).foregroundStyle(settings.onAccent)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(settings.accent, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("curlplan.map.open")
                Button { selected = nil } label: {
                    Image(systemName: "xmark").font(.system(size: 15, weight: .semibold)).foregroundStyle(settings.ink)
                        .frame(width: 52, height: 50)
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(settings.ink, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close stop")
            }
        }
    }

    private func mini(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.serif(18)).foregroundStyle(settings.ink).lineLimit(1).minimumScaleFactor(0.7)
            Text(label).font(.mono(8, .medium)).foregroundStyle(settings.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 9).padding(.horizontal, 11)
        .background(settings.panel, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
