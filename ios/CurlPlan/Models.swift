import SwiftUI

// ============================================================
// CurlPlan — data models + Store.
// Seed baseline lives in Seed.generated.swift (from data/season-seed.json).
// This file owns the mutable demo state layer and the derivations that mirror
// the web Hi-Fi app (index.html). Public credential collection remains disabled
// until the real account backend is configured and verified.
// ============================================================

// MARK: - Value models

struct GameLine: Identifiable, Hashable, Codable {
    var id = UUID()
    let label: String   // opponent or game label
    let score: String   // "8–4"
    let res: String     // "W" / "L"
}

struct RosterDetails: Codable, Hashable {
    var isSpare = false
    var contact = ""
    var availability = "Unknown"
    var from = ""
    var through = ""
    var notes = ""
    var isValid: Bool {
        guard ["Unknown", "Available", "Unavailable"].contains(availability) else { return false }
        if availability == "Unknown" { return from.isEmpty && through.isEmpty }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian); f.timeZone = TimeZone(secondsFromGMT: 0)
        f.dateFormat = "yyyy-MM-dd"; f.isLenient = false
        guard let start = f.date(from: from), let end = f.date(from: through),
              f.string(from: start) == from, f.string(from: end) == through else { return false }
        return end >= start
    }
    var summary: String {
        let period = availability == "Unknown" ? "Availability unknown" : "\(availability): \(from) to \(through)"
        return (isSpare ? "Spare · " : "") + period + " (your note)"
    }
}

struct Curler: Identifiable, Hashable, Codable {
    let id: String
    var initials: String
    var name: String
    var role: String
    var club: String
    var prov: String
    let metAt: String
    var following: Bool          // seed baseline; live state is Store.isFollowing()
    let record: String
    let win: String
    let clubs: Int
    let mutual: Int
    let sharedClubs: [String]
    let form: [GameLine]
    var rosterDetails: RosterDetails? = nil
    var at: Double? = nil
}

struct Stop: Identifiable, Hashable {
    let id: String
    let code: String
    let name: String
    let club: String
    let prov: String
    let dates: String
    let record: String
    var here: Bool = false
    let x: Double
    let y: Double
    let lat: Double
    let lng: Double
    var big: Bool = false
    var plus: String? = nil
    let iceSpeed: String
    let iceSpeedSec: String
    let iceCurl: String
    let iceRec: String
    let games: [GameLine]
    let met: [String]
    var city: String = ""
    /// Set when this stop is a club from the directory rather than a seeded sample stop.
    var dir: DirectoryClub? = nil
}

// MARK: - Club directory (data/curling-clubs.json via scripts/gen-seed.js)

struct DirectoryClub: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let city: String
    let state: String
    let region: String
    let association: String
    let iceType: String
    let sheets: Int
    let yearFounded: Int
    let venue: String
    let address: String
    let lat: Double
    let lng: Double
}

enum ClubDirectory {
    static let stateCodes: [String: String] = [
        "Alabama": "AL", "Alaska": "AK", "Arizona": "AZ", "Arkansas": "AR", "California": "CA", "Colorado": "CO",
        "Connecticut": "CT", "Delaware": "DE", "District of Columbia": "DC", "Florida": "FL", "Georgia": "GA",
        "Hawaii": "HI", "Idaho": "ID", "Illinois": "IL", "Indiana": "IN", "Iowa": "IA", "Kansas": "KS",
        "Kentucky": "KY", "Louisiana": "LA", "Maine": "ME", "Maryland": "MD", "Massachusetts": "MA",
        "Michigan": "MI", "Minnesota": "MN", "Mississippi": "MS", "Missouri": "MO", "Montana": "MT",
        "Nebraska": "NE", "Nevada": "NV", "New Hampshire": "NH", "New Jersey": "NJ", "New Mexico": "NM",
        "New York": "NY", "North Carolina": "NC", "North Dakota": "ND", "Ohio": "OH", "Oklahoma": "OK",
        "Oregon": "OR", "Pennsylvania": "PA", "Rhode Island": "RI", "South Carolina": "SC", "South Dakota": "SD",
        "Tennessee": "TN", "Texas": "TX", "Utah": "UT", "Vermont": "VT", "Virginia": "VA", "Washington": "WA",
        "West Virginia": "WV", "Wisconsin": "WI", "Wyoming": "WY",
    ]
    private static let byID: [String: DirectoryClub] = Dictionary(Clubs.directory.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })

    static var all: [DirectoryClub] { Clubs.directory }
    static func club(_ id: String?) -> DirectoryClub? { id.flatMap { byID[$0] } }
    static func stateAbbr(_ name: String) -> String { stateCodes[name] ?? String(name.prefix(2)).uppercased() }

    /// "Kamloops Curling Club" -> "Kamloops" (mirrors the web clubShort).
    static func shortName(_ club: String) -> String {
        let short = club.replacingOccurrences(of: #"\s+(Curling Club|CC)$"#, with: "", options: [.regularExpression, .caseInsensitive])
            .trimmingCharacters(in: .whitespaces)
        return short.isEmpty ? club : short
    }

    /// Three-letter code from a club name: "Jersey Pinelands Curling Club" -> "JPC".
    static func code(_ name: String) -> String {
        let skip: Set<String> = ["the", "of", "and", "curling", "club", "cc", "association", "center", "centre"]
        let cleaned = String(name.map { $0.isLetter || $0.isNumber || $0 == " " ? $0 : " " })
        let words = cleaned.split(separator: " ").map(String.init).filter { !skip.contains($0.lowercased()) }
        let code = words.count >= 2 ? words.prefix(3).compactMap { $0.first.map(String.init) }.joined()
            : String((words.first ?? name).prefix(3))
        return code.uppercased()
    }

    /// Clubs whose name, city, state, venue or region contain every search term.
    static func search(_ query: String) -> [DirectoryClub] {
        let terms = query.lowercased().split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard !terms.isEmpty else { return [] }
        return all.filter { c in
            let hay = [c.name, c.city, c.state, stateAbbr(c.state), c.venue, c.region].joined(separator: " ").lowercased()
            return terms.allSatisfy { hay.contains($0) }
        }
    }

    /// A directory club presented as a stop. It carries no sample games, people or record.
    static func stop(_ c: DirectoryClub) -> Stop {
        Stop(id: c.id, code: code(c.name), name: c.name, club: c.name, prov: stateAbbr(c.state),
             dates: "", record: "—", x: 0, y: 0, lat: c.lat, lng: c.lng,
             iceSpeed: "—", iceSpeedSec: "—", iceCurl: "—", iceRec: "—",
             games: [], met: [], city: c.city, dir: c)
    }
}

// MARK: - Device profile (onboarding)

/// A device profile is not an account: a name, position, experience and home club
/// kept on this device only. It never carries an email, password or token.
struct DeviceProfile: Codable, Hashable {
    static let positions = ["Skip", "Vice", "Second", "Lead"]
    static let experience = ["First season", "A few years", "Veteran"]

    var name: String
    var role: String
    var exp: String
    var clubId: String?

    /// Mirrors the web cleanProfile: trims the name, rejects an empty one, and
    /// drops unknown positions, experience levels and club IDs.
    static func cleaned(name: String, role: String, exp: String, clubId: String?) -> DeviceProfile? {
        let trimmed = name.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        guard !trimmed.isEmpty else { return nil }
        return DeviceProfile(name: String(trimmed.prefix(60)),
                             role: positions.contains(role) ? role : "Skip",
                             exp: experience.contains(exp) ? exp : "A few years",
                             clubId: ClubDirectory.club(clubId)?.id)
    }

    var cleaned: DeviceProfile? { DeviceProfile.cleaned(name: name, role: role, exp: exp, clubId: clubId) }
}

/// Season-map totals, as the web seasonMapStats.
/// `km` holds the already-formatted route distance in the user's unit (`distanceLabel`).
struct SeasonMapStats: Equatable {
    let clubs: Int
    let regions: Int
    let regionLabel: String
    let km: String
    let distanceLabel: String
    let met: Int
}

/// The season map's filter, route and framing rules, kept out of the view so they can be tested.
enum SeasonMapRules {
    enum Filter: String, CaseIterable { case all, wins, people, home }
    enum RouteMode: String, CaseIterable {
        case order, home, off
        var label: String { self == .order ? "Travel order" : self == .home ? "From home" : "Off" }
        var next: RouteMode { self == .order ? .home : self == .home ? .off : .order }
    }

    static func matches(_ stop: Stop, filter: Filter, query: String, homeID: String?) -> Bool {
        switch filter {
        case .all: break
        case .wins: guard Store.recordWins(stop) else { return false }
        case .people: guard !stop.met.isEmpty else { return false }
        case .home: guard stop.id == homeID else { return false }
        }
        let hay = [stop.name, stop.club, stop.city, stop.prov].joined(separator: " ").lowercased()
        return query.lowercased().split(whereSeparator: { $0.isWhitespace }).allSatisfy { hay.contains($0) }
    }

    /// The lines to draw between the stops that pass the filter. "From home" always starts
    /// at home ice, even when the filter hides it.
    static func route(_ shown: [Stop], home: Stop?, mode: RouteMode) -> [[Stop]] {
        switch mode {
        case .off: return []
        case .order: return shown.count > 1 ? [shown] : []
        case .home:
            guard let origin = home ?? shown.first else { return [] }
            return shown.filter { $0.id != origin.id }.map { [origin, $0] }
        }
    }

    /// Says why the map has nothing to show for this filter and search.
    static func emptyMessage(filter: Filter, query: String) -> String {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty {
            return filter == .wins ? "No wins recorded at your clubs yet"
                : filter == .people ? "No one met at your clubs yet" : "No stops to show"
        }
        switch filter {
        case .all: return "No clubs match “\(q)”"
        case .wins: return "No clubs with wins match “\(q)”"
        case .people: return "No clubs with people you met match “\(q)”"
        case .home: return "Home ice does not match “\(q)”"
        }
    }

    /// Space the floating controls take from each edge of the map, in points.
    struct Insets: Equatable { var top, leading, bottom, trailing: Double }
    /// A map rectangle in unit web Mercator: (0, 0) is the north-west corner, (1, 1) the south-east.
    struct Frame: Equatable { let x, y, width, height: Double }

    static func unit(lat: Double, lng: Double) -> (x: Double, y: Double) {
        let s = sin(lat * .pi / 180)
        return ((lng + 180) / 360, 0.5 - log((1 + s) / (1 - s)) / (4 * .pi))
    }

    /// The closest view that keeps every stop inside one clear band of the map. With more than
    /// one band (beside the controls, above them), the band that allows the closest view wins.
    /// Very large text can leave no band wide enough to use; `fallback` then frames the stops.
    static func fit(_ stops: [Stop], width: Double, height: Double, bands: [Insets], fallback: Insets? = nil) -> Frame? {
        guard !stops.isEmpty, width > 0, height > 0 else { return nil }
        let pts = stops.map { unit(lat: $0.lat, lng: $0.lng) }
        let minX = pts.map(\.x).min()!, maxX = pts.map(\.x).max()!
        let minY = pts.map(\.y).min()!, maxY = pts.map(\.y).max()!
        let closest = 4.0 / 360 / width   // a lone stop still shows about four degrees across
        let room = 60.0   // anything narrower squeezes a whole season into a sliver
        let fits = bands.compactMap { band -> (scale: Double, frame: Frame)? in
            let w = width - band.leading - band.trailing, h = height - band.top - band.bottom
            guard w >= room, h >= room else { return nil }
            let scale = max((maxX - minX) / w, (maxY - minY) / h, closest)
            return (scale, Frame(x: (minX + maxX) / 2 - (band.leading + w / 2) * scale,
                                 y: (minY + maxY) / 2 - (band.top + h / 2) * scale,
                                 width: width * scale, height: height * scale))
        }
        if let best = fits.min(by: { $0.scale < $1.scale }) { return best.frame }
        return fallback.flatMap { fit(stops, width: width, height: height, bands: [$0]) }
    }
}

struct EventPlanning: Codable, Hashable {
    var format = ""
    var entry = ""
    var organizer = ""
    var draws = ""
    var travel = ""
    var accommodation = ""
    var team = ""

    static let fields: [(String, WritableKeyPath<EventPlanning, String>)] = [
        ("Format", \.format), ("Entry requirements", \.entry), ("Organizer", \.organizer),
        ("Draw schedule", \.draws), ("Travel", \.travel), ("Accommodation", \.accommodation),
        ("Team arrangements", \.team)
    ]
}

struct Spiel: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let whereText: String
    var whenText: String
    var status: String
    var going: [String]
    var startAt: Double? = nil
    var endAt: Double? = nil
    var timeZoneID: String? = nil
    var eventKind: String? = nil
    var planning: EventPlanning? = nil
    var preparation: String? = nil
    var at: Double? = nil

    var scheduleLabel: String {
        guard let startAt, let endAt else { return whenText }
        let f = DateFormatter()
        f.timeZone = timeZoneID.flatMap(TimeZone.init(identifier:)) ?? .current
        f.dateFormat = "MMM d, yyyy h:mm a"
        return f.string(from: Date(timeIntervalSince1970: startAt)) + " – " + f.string(from: Date(timeIntervalSince1970: endAt)) + " · " + (timeZoneID ?? TimeZone.current.identifier)
    }

}

struct MeStats { let clubs: Int; let prov: Int; let games: Int; let win: Int }

struct VisitedStop: Identifiable { let stop: Stop; let count: Int; let at: Double; var id: String { stop.id } }

// Navigation routes for the per-tab NavigationStacks.
enum Route: Hashable, Codable {
    case stop(String)
    case curler(String)

    var url: URL {
        var parts = URLComponents()
        parts.scheme = "curlplan"
        switch self {
        case .stop(let id): parts.host = "stop"; parts.path = "/" + id
        case .curler(let id): parts.host = "curler"; parts.path = "/" + id
        }
        return parts.url!
    }

    init?(url: URL) {
        guard url.scheme?.lowercased() == "curlplan", url.query == nil, url.fragment == nil,
              url.user == nil, url.password == nil, url.port == nil else { return nil }
        let ids = url.pathComponents.filter { $0 != "/" }
        guard ids.count == 1, !ids[0].isEmpty else { return nil }
        switch url.host?.lowercased() {
        case "stop": self = .stop(ids[0])
        case "curler": self = .curler(ids[0])
        default: return nil
        }
    }
}

/// Club share payload for the iOS share sheet. Recipients without the app get a
/// GitHub Pages hash link (`#stop/{id}`) that the web app already opens, plus the
/// club name and city so the sheet is not a bare `curlplan://` URL.
enum ClubShare {
    static let webOrigin = URL(string: "https://davehomeassist.github.io/curl-plan/")!

    struct Payload: Equatable {
        var clubName: String
        var city: String
        var region: String
        var cityLine: String
        var previewTitle: String
        var message: String
        var webURL: URL
    }

    static func cityLine(city: String, region: String) -> String {
        let c = city.trimmingCharacters(in: .whitespacesAndNewlines)
        let r = region.trimmingCharacters(in: .whitespacesAndNewlines)
        if !c.isEmpty && !r.isEmpty { return "\(c), \(r)" }
        if !c.isEmpty { return c }
        return r
    }

    static func webURL(stopID: String) -> URL {
        var components = URLComponents(url: webOrigin, resolvingAgainstBaseURL: false)!
        let id = stopID.trimmingCharacters(in: .whitespacesAndNewlines)
        var allowed = CharacterSet.urlPathAllowed
        allowed.remove(charactersIn: "/")
        let encoded = id.addingPercentEncoding(withAllowedCharacters: allowed) ?? id
        components.percentEncodedFragment = "stop/" + encoded
        return components.url ?? webOrigin
    }

    static func payload(clubName: String, city: String, region: String, stopID: String) -> Payload {
        let name = clubName.trimmingCharacters(in: .whitespacesAndNewlines)
        let cityTrim = city.trimmingCharacters(in: .whitespacesAndNewlines)
        let regionTrim = region.trimmingCharacters(in: .whitespacesAndNewlines)
        let line = cityLine(city: cityTrim, region: regionTrim)
        let title: String
        if name.isEmpty && line.isEmpty { title = "CurlPlan club" }
        else if line.isEmpty { title = name }
        else if name.isEmpty { title = line }
        else { title = "\(name) · \(line)" }
        let url = webURL(stopID: stopID)
        var parts: [String] = []
        if !name.isEmpty { parts.append(name) }
        if !line.isEmpty { parts.append(line) }
        parts.append(url.absoluteString)
        return Payload(clubName: name, city: cityTrim, region: regionTrim, cityLine: line,
                       previewTitle: title, message: parts.joined(separator: "\n"), webURL: url)
    }

    static func payload(for stop: Stop) -> Payload {
        let city = (stop.dir?.city ?? stop.city)
        let region = stop.dir.map { ClubDirectory.stateAbbr($0.state) } ?? stop.prov
        return payload(clubName: stop.club, city: city, region: region, stopID: stop.id)
    }
}

struct MeInfo {
    let name: String
    let initials: String
    let role: String
    let club: String
    let prov: String
    let season: String
    let stats: MeStats
}

// Unified feed post — mirrors the web's uniform dict so seed feed + user posts
// merge trivially and every post carries a stable String id (likes key on it).
struct PracticeLog: Codable, Hashable {
    var date = ""
    var minutes = ""
    var drills = ""
    var focus = ""
    var observations = ""
    var isValid: Bool {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian); f.dateFormat = "yyyy-MM-dd"; f.isLenient = false
        guard let day = f.date(from: date), f.string(from: day) == date,
              let duration = Int(minutes), duration > 0 else { return false }
        return !drills.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
               !focus.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    var summary: String { "Practice · \(date) · \(minutes) minutes\nFocus: \(focus)\nDrills: \(drills)\n\(observations)" }
}

struct Post: Identifiable, Codable, Hashable {
    enum Kind: String, Codable { case result, note, review, spiel, practice }
    let id: String
    let kind: Kind
    var author: String?
    var at: Double?          // epoch seconds; nil => seed, use `time`
    var time: String?        // seed/legacy relative label
    // result / note
    var body: String?
    var practice: PracticeLog? = nil
    var eventID: String? = nil
    var eventName: String? = nil
    var scoreFor: Int?
    var scoreAgainst: Int?
    var res: String?
    var vs: String?
    var likes: Int
    var comments: Int
    // review
    var club: String?
    var stars: Int?
    var note: String?
    // spiel promo
    var title: String?
    var spielName: String?
    var spielId: String?     // links a feed card back to a real Spiel (parity fix)
    var whereText: String?
    var whenText: String?
    var who: [String]?

    init(id: String, kind: Kind, author: String? = nil, at: Double? = nil, time: String? = nil,
         body: String? = nil, scoreFor: Int? = nil, scoreAgainst: Int? = nil, res: String? = nil,
         vs: String? = nil, likes: Int = 0, comments: Int = 0, club: String? = nil, stars: Int? = nil,
         note: String? = nil, title: String? = nil, spielName: String? = nil, spielId: String? = nil,
         whereText: String? = nil, whenText: String? = nil, who: [String]? = nil) {
        self.id = id; self.kind = kind; self.author = author; self.at = at; self.time = time
        self.body = body; self.scoreFor = scoreFor; self.scoreAgainst = scoreAgainst; self.res = res
        self.vs = vs; self.likes = likes; self.comments = comments; self.club = club; self.stars = stars
        self.note = note; self.title = title; self.spielName = spielName; self.spielId = spielId
        self.whereText = whereText; self.whenText = whenText; self.who = who
    }
}

// MARK: - Stop-detail contribution entries + messages

struct VisitEntry: Identifiable, Codable, Hashable { var id = UUID(); let date: String; let note: String; let at: Double }
struct IceReadEntry: Identifiable, Codable, Hashable { var id = UUID(); let speed: String; let curl: String; let note: String; let at: Double; var date: String? = nil; var sheet: String? = nil }
struct ReviewEntry: Identifiable, Codable, Hashable { var id = UUID(); let stars: Int; let note: String; let at: Double }
struct ContributionDraft: Codable, Hashable {
    var visitDate = "Today"
    var date = Date()
    var note = ""
    var speed = "Medium"
    var curl = ""
    var sheet = ""
}

struct EventDraft: Codable, Hashable {
    var name = ""
    var location = ""
    var start = Date()
    var end = Date().addingTimeInterval(7200)
    var kind = "League game"
    var planning: EventPlanning? = nil
    var preparation = ""
    var status = "Going"
    var timeZone = TimeZone.current.identifier
}

struct ReviewDraft: Codable, Hashable {
    var stars = 5
    var note = ""
    /// True after the curler taps a star. A new review needs this or some text.
    var starsTouched = false

    init(stars: Int = 5, note: String = "", starsTouched: Bool = false) {
        self.stars = stars
        self.note = note
        self.starsTouched = starsTouched
    }

    enum CodingKeys: String, CodingKey { case stars, note, starsTouched }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        stars = try c.decodeIfPresent(Int.self, forKey: .stars) ?? 5
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        starsTouched = try c.decodeIfPresent(Bool.self, forKey: .starsTouched) ?? false
    }
}
struct Message: Identifiable, Codable, Hashable { var id = UUID(); let from: String; let text: String; let at: Double }

// MARK: - Identity

struct Account: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let club: String
    let role: String
    let prov: String
    var isDemo: Bool { id == "demo" }

    static let demo = Account(id: "demo", name: Seed.me.name,
                              club: Seed.me.club, role: Seed.me.role, prov: Seed.me.prov)
}

struct AuthState: Codable {
    var session: String? = nil     // "demo", "local" (device profile) or a backend account ID; an account reopens only from the Keychain session (AccountSync.start).
    var profile: DeviceProfile? = nil
}

// Composer drafts are private local state, separate from published posts.
struct PostDraft: Codable, Hashable {
    enum Kind: String, Codable, CaseIterable { case note = "Note", result = "Result", review = "Review", practice = "Practice" }
    var kind: Kind = .note
    var practice: PracticeLog? = nil
    var eventID: String? = nil
    var body = ""
    var opponent = ""
    var scoreFor = ""
    var scoreAgainst = ""
    var club = ""
    var stars = 5
    var note = ""

    init() {}
    init(post: Post) {
        practice = post.practice
        kind = post.kind == .practice ? .practice : post.kind == .result ? .result : post.kind == .review ? .review : .note
        eventID = post.eventID
        body = post.body ?? ""
        opponent = post.vs ?? ""
        if opponent.lowercased().hasPrefix("vs ") { opponent = String(opponent.dropFirst(3)) }
        scoreFor = post.scoreFor.map(String.init) ?? ""
        scoreAgainst = post.scoreAgainst.map(String.init) ?? ""
        club = post.club ?? ""
        stars = post.stars ?? 5
        note = post.note ?? ""
    }

    var isValid: Bool {
        switch kind {
        case .practice: return practice?.isValid == true
        case .note: return !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .review: return !club.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && (1...5).contains(stars)
        case .result:
            guard let f = Int(scoreFor.trimmingCharacters(in: .whitespacesAndNewlines)),
                  let a = Int(scoreAgainst.trimmingCharacters(in: .whitespacesAndNewlines)) else { return false }
            return f >= 0 && a >= 0
        }
    }
}

// MARK: - Per-account mutable state (the "store" blob)

struct AppState: Codable, Hashable {
    var addedCurlers: [Curler] = []
    var addedSpiels: [Spiel] = []
    var follows: [String: Bool] = [:]        // curlerId -> override
    var likes: [String: Bool] = [:]          // postId -> liked
    var joins: [String: String] = [:]        // spielId -> status override
    var posts: [Post] = []                   // user-authored, newest first
    var visits: [String: [VisitEntry]] = [:] // stopId -> entries
    var reviews: [String: [ReviewEntry]] = [:]
    var iceReads: [String: [IceReadEntry]] = [:]
    var threads: [String: [Message]] = [:]   // curlerId -> messages
    var messageDrafts: [String: String] = [:]
    var reviewDrafts: [String: ReviewDraft] = [:]
    // Optional keeps backups created before event drafts valid without rewriting them.
    var contributionDrafts: [String: ContributionDraft]? = nil
    var eventDrafts: [String: EventDraft]? = nil
    var postDrafts: [String: PostDraft] = [:] // "new" or the owned post ID
    var tombstones: [String: [String: Double]] = [:]

    init() {}

    // Tolerant decode: property defaults apply for missing/new keys, so adding a bucket
    // in a later version never wipes an existing account's saved state (web-parity resilience).
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // try? flattens the optional from decodeIfPresent, so a single bind is correct.
        if let v = try? c.decodeIfPresent([Curler].self, forKey: .addedCurlers) { addedCurlers = v }
        if let v = try? c.decodeIfPresent([Spiel].self, forKey: .addedSpiels) { addedSpiels = v }
        if let v = try? c.decodeIfPresent([String: Bool].self, forKey: .follows) { follows = v }
        if let v = try? c.decodeIfPresent([String: Bool].self, forKey: .likes) { likes = v }
        if let v = try? c.decodeIfPresent([String: String].self, forKey: .joins) { joins = v }
        if let v = try? c.decodeIfPresent([Post].self, forKey: .posts) { posts = v }
        if let v = try? c.decodeIfPresent([String: [VisitEntry]].self, forKey: .visits) { visits = v }
        if let v = try? c.decodeIfPresent([String: [ReviewEntry]].self, forKey: .reviews) { reviews = v }
        if let v = try? c.decodeIfPresent([String: [IceReadEntry]].self, forKey: .iceReads) { iceReads = v }
        if let v = try? c.decodeIfPresent([String: [Message]].self, forKey: .threads) { threads = v }
        if let v = try? c.decodeIfPresent([String: String].self, forKey: .messageDrafts) { messageDrafts = v }
        if let v = try? c.decodeIfPresent([String: ReviewDraft].self, forKey: .reviewDrafts) { reviewDrafts = v }
        contributionDrafts = try? c.decodeIfPresent([String: ContributionDraft].self, forKey: .contributionDrafts)
        eventDrafts = try? c.decodeIfPresent([String: EventDraft].self, forKey: .eventDrafts)
        if let v = try? c.decodeIfPresent([String: PostDraft].self, forKey: .postDrafts) { postDrafts = v }
        if let v = try? c.decodeIfPresent([String: [String: Double]].self, forKey: .tombstones) { tombstones = v }
    }
}

// MARK: - Time helpers (mirror web fmtAgo / fmtTime)

enum RelativeTime {
    static func ago(_ at: Double) -> String {
        let s = Int(Date().timeIntervalSince1970 - at)
        if s < 60 { return "NOW" }
        let m = s / 60; if m < 60 { return "\(m)M" }
        let h = m / 60; if h < 24 { return "\(h)H" }
        let d = h / 24; if d < 7 { return "\(d)D" }
        let df = DateFormatter(); df.dateFormat = "MMM d"
        return df.string(from: Date(timeIntervalSince1970: at)).uppercased()
    }
    static func clock(_ at: Double) -> String {
        let df = DateFormatter(); df.dateFormat = "HH:mm"
        return df.string(from: Date(timeIntervalSince1970: at))
    }
}

// MARK: - Store

final class Store: ObservableObject {
    @Published private(set) var auth: AuthState { didSet { persistAuth() } }
    @Published private(set) var state: AppState { didSet { persistState() } }
    // Backend identity is only installed after authentication. A persisted
    // account ID alone must never reopen a private account after app restart.
    @Published private(set) var backendIdentity: Account?

    private static let authKey = "cp.auth.v1"
    private var stateKey: String { "cp.state.v2:" + (auth.session ?? "anon") }

    /// Persistence backing store — override with an ephemeral suite in tests.
    static var defaults: UserDefaults = .standard

    init() {
        let loadedAuth = Store.loadAuth(Store.authKey)
        auth = loadedAuth
        // one-time migrate the pre-parity global blobs into the demo bucket
        Store.migrateLegacyIfNeeded(session: loadedAuth.session)
        state = Store.loadState(key: "cp.state.v2:" + (loadedAuth.session ?? "anon"))
    }

    // MARK: Baselines (immutable seed) + derived collections

    var stops: [Stop] { Seed.stops }
    /// The sample people, events and feed belong to the demo only. A real season
    /// (on this device or in an account) starts with nothing but the user's own records.
    var isDemo: Bool { auth.session == "demo" }
    var curlers: [Curler] { state.addedCurlers + (isDemo ? Seed.curlers : []) }
    var spiels: [Spiel] { state.addedSpiels + (isDemo ? Seed.spiels : []) }
    var allPosts: [Post] { state.posts + (isDemo ? Seed.feed : []) }

    func curler(_ id: String) -> Curler? { curlers.first { $0.id == id } }
    /// Seeded sample stops first, then any club in the directory.
    func stop(_ id: String) -> Stop? {
        stops.first { $0.id == id } ?? ClubDirectory.club(id).map(ClubDirectory.stop)
    }
    func spiel(_ id: String) -> Spiel? { spiels.first { $0.id == id } }

    var recentStops: [Stop] { isDemo ? Seed.recentStopIDs.compactMap { stop($0) } : [] }

    /// Demo map pins that represent completed stops. The `here` seed entry is
    /// an explicit sample-location cue, so it must not inflate logged totals.
    var demoLoggedStops: [Stop] { stops.filter { !$0.here } }

    // MARK: Identity

    static let localSession = "local"

    func currentUser() -> Account? {
        if auth.session == "demo" { return .demo }
        if auth.session == Store.localSession, let p = auth.profile {
            let c = ClubDirectory.club(p.clubId)
            return Account(id: Store.localSession, name: p.name, club: c?.name ?? "No home club yet",
                           role: p.role, prov: c.map { ClubDirectory.stateAbbr($0.state) } ?? "")
        }
        return backendIdentity?.id == auth.session ? backendIdentity : nil
    }
    /// The signed-in account whose season this device is showing, if any.
    var backendAccountID: String? {
        guard let id = backendIdentity?.id, id == auth.session else { return nil }
        return id
    }
    var isSignedIn: Bool { currentUser() != nil }
    var isRealAccount: Bool { currentUser().map { !$0.isDemo } ?? false }
    /// The season lives only on this device (onboarding profile), not in an account.
    var isLocalSeason: Bool { auth.session == Store.localSession && auth.profile != nil }
    /// The last onboarding profile, kept after sign-out so setup can prefill it.
    var deviceProfile: DeviceProfile? { auth.profile }
    var me: MeInfo {
        guard isRealAccount, let account = currentUser() else { return Seed.me }
        let initials = Store.initials(account.name)
        return MeInfo(name: account.name, initials: initials == "··" ? "ME" : initials, role: account.role,
                      club: account.club, prov: account.prov,
                      season: isLocalSeason ? "Season \(Store.seasonLabel()) · on this device"
                          : "Season \(Store.seasonLabel()) · synced to your account",
                      stats: derivedStats())
    }

    /// What the device-only season bucket already holds, so onboarding can offer to
    /// resume it instead of silently reopening someone else's records.
    struct SeasonSummary: Equatable {
        var owner: String?
        var clubs: Int
        var games: Int
        var records: Int
        var isEmpty: Bool { records == 0 }
    }

    static func summary(of s: AppState) -> (clubs: Int, games: Int, records: Int) {
        let clubs = s.visits.filter { !$0.value.isEmpty }.count
        let games = s.posts.filter { $0.kind == .result }.count
        let records = s.visits.values.reduce(0) { $0 + $1.count } + s.posts.count
            + s.reviews.values.reduce(0) { $0 + $1.count } + s.iceReads.values.reduce(0) { $0 + $1.count }
            + s.threads.values.reduce(0) { $0 + $1.count } + s.addedCurlers.count + s.addedSpiels.count
        return (clubs, games, records)
    }

    var localSeasonSummary: SeasonSummary {
        let s = Store.loadState(key: "cp.state.v2:" + Store.localSession)
        let n = Store.summary(of: s)
        return SeasonSummary(owner: auth.profile?.name, clubs: n.clubs, games: n.games, records: n.records)
    }

    /// Update the signed-in device or account profile after onboarding. Season records
    /// stay put; only name, position, experience and home club change.
    @discardableResult
    func updateProfile(_ profile: DeviceProfile) -> Bool {
        guard isRealAccount, let clean = profile.cleaned else { return false }
        auth.profile = clean
        refreshIdentityFromProfile()
        return true
    }

    /// Apply a merged account profile after sync without touching season records.
    /// Unchanged profiles are left alone so `@Published` auth does not retrigger sync.
    func applySyncedProfile(_ profile: AccountSeasonProfile, accountID: String) {
        guard backendAccountID == accountID, let device = profile.device else { return }
        guard auth.profile != device else { return }
        auth.profile = device
        refreshIdentityFromProfile()
    }

    private func refreshIdentityFromProfile() {
        guard let clean = auth.profile?.cleaned, let id = backendIdentity?.id, id == auth.session else { return }
        let club = ClubDirectory.club(clean.clubId)
        backendIdentity = Account(id: id, name: clean.name,
                                  club: club?.name ?? "No home club yet",
                                  role: clean.role,
                                  prov: club.map { ClubDirectory.stateAbbr($0.state) } ?? "")
    }

    /// Finish onboarding without an account: the profile stays on this device and opens
    /// the device season bucket. `fresh` sets the records already in that bucket aside as a
    /// recovery copy (Settings → Backup and restore) and starts empty.
    func startLocalSeason(_ profile: DeviceProfile, fresh: Bool = true) {
        guard let clean = profile.cleaned else { return }
        backendIdentity = nil
        if fresh { archiveAndClear(bucket: Store.localSession) }
        auth.profile = clean
        setSession(Store.localSession)
    }

    /// Moves a non-empty bucket to its recovery slot and empties it.
    private func archiveAndClear(bucket: String) {
        let key = "cp.state.v2:" + bucket
        let old = Store.loadState(key: key)
        guard old != AppState() else { return }
        if let data = try? JSONEncoder().encode(LocalBackup(account: bucket, state: old)) {
            Store.defaults.set(data, forKey: key + ":beforeRestore")
        }
        Store.defaults.removeObject(forKey: key)
    }

    /// Onboarding restore: the backup names its session (demo or this device's
    /// season). A failed check leaves the device signed out and unchanged.
    func restoreOnboardingBackup(_ data: Data, profile: DeviceProfile?) throws {
        guard data.count <= 5_000_000 else { throw BackupError.invalid }
        struct Header: Decodable { let format: String; let account: String }
        guard let header = try? JSONDecoder().decode(Header.self, from: data), header.format == "curlplan-ios",
              header.account == "demo" || header.account == Store.localSession else { throw BackupError.invalid }
        let before = auth
        let clean = profile?.cleaned
        if header.account == Store.localSession {
            guard let clean else { throw BackupError.invalid }
            auth.profile = clean
        }
        backendIdentity = nil
        setSession(header.account)
        do { try restoreBackup(data) } catch {
            auth = before
            state = Store.loadState(key: stateKey)
            throw error
        }
    }

    // MARK: Season map + home ice

    /// The curling season turns over in August: Dec 2026 is "2026–27".
    static func seasonLabel(_ date: Date = Date()) -> String {
        let cal = Calendar(identifier: .gregorian)
        let y = cal.component(.year, from: date), m = cal.component(.month, from: date)
        let start = m >= 8 ? y : y - 1
        return "\(start)–\(String(String(start + 1).suffix(2)))"
    }

    /// The club the passport is anchored to: your directory home ice, or the demo's.
    func homeStop() -> Stop? {
        if isRealAccount { return ClubDirectory.club(auth.profile?.clubId).map(ClubDirectory.stop) }
        let home = ClubDirectory.shortName(Seed.me.club)
        return stops.first { ClubDirectory.shortName($0.club) == home }
    }

    private static let seasonMonths = ["AUG", "SEP", "OCT", "NOV", "DEC", "JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL"]
    private static func monthRank(_ stop: Stop) -> Int {
        seasonMonths.firstIndex(of: String(stop.dates.prefix(3)).uppercased()) ?? 99
    }
    private func firstVisitAt(_ id: String) -> Double { visits(id).map(\.at).min() ?? .infinity }

    /// Map stops in travel order: home first, then the season as it happened.
    func mapStops() -> [Stop] {
        var list: [Stop] = []
        func add(_ s: Stop?) { if let s, !list.contains(where: { $0.id == s.id }) { list.append(s) } }
        if isRealAccount {
            add(homeStop())
            visitedStops().map(\.stop).sorted { firstVisitAt($0.id) < firstVisitAt($1.id) }.forEach(add)
            return list
        }
        stops.enumerated().sorted { a, b in
            let ra = Store.monthRank(a.element), rb = Store.monthRank(b.element)
            return ra == rb ? a.offset < b.offset : ra < rb
        }.forEach { add($0.element) }
        // Directory clubs logged in the demo join the sample season, as they do on the Passport.
        visitedStops().map(\.stop).sorted { firstVisitAt($0.id) < firstVisitAt($1.id) }.forEach(add)
        return list
    }

    static func kmBetween(_ a: Stop, _ b: Stop) -> Double {
        let r = Double.pi / 180
        let dLat = (b.lat - a.lat) * r, dLng = (b.lng - a.lng) * r
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(a.lat * r) * cos(b.lat * r) * sin(dLng / 2) * sin(dLng / 2)
        return 2 * 6371 * asin(min(1, sqrt(h)))
    }

    func seasonMapStats(_ list: [Stop]) -> SeasonMapStats {
        var regions = Set<String>(), met = Set<String>(), km = 0.0
        for (i, s) in list.enumerated() {
            if !s.prov.isEmpty { regions.insert(s.prov) }
            met.formUnion(s.met)
            if i > 0 { km += Store.kmBetween(list[i - 1], s) }
        }
        let miles = usesMiles()
        let distance = miles ? km * Store.milesPerKilometer : km
        let kmText = Store.formatDistance(distance)
        return SeasonMapStats(clubs: list.count, regions: regions.count,
                              regionLabel: list.contains { $0.dir != nil } ? "STATES" : "PROV",
                              km: kmText, distanceLabel: miles ? "MI" : "KM", met: met.count)
    }

    static let milesPerKilometer = 0.621371

    static func formatDistance(_ value: Double) -> String {
        value >= 1000 ? String(format: "%.1fk", value / 1000) : String(Int(value.rounded()))
    }

    /// US users see miles. Home-club country wins; locale is the fallback when no home is set.
    /// Visited destinations do not change the unit.
    func usesMiles(locale: Locale = .current) -> Bool {
        if let home = homeStop() { return home.dir != nil }
        return Store.localeUsesMiles(locale)
    }

    static func localeUsesMiles(_ locale: Locale) -> Bool {
        if locale.region?.identifier == "US" { return true }
        return locale.measurementSystem == .us
    }

    /// Passport WIN cell: an em dash until a result is logged.
    func passportWinLabel(_ stats: MeStats? = nil) -> String {
        let s = stats ?? passportStats()
        return s.games > 0 ? "\(s.win)%" : "—"
    }

    /// Italic accent phrase after "On the ice, ". Coast-to-coast waits until two clubs.
    func passportHeadlineAccent(_ stats: MeStats? = nil) -> String {
        let clubs = (stats ?? passportStats()).clubs
        if clubs <= 0 { return "this season" }
        if clubs == 1 { return "first club" }
        return "coast to coast"
    }

    /// Visit-row subtitle: state/province plus city, never the repeated club name.
    static func stopVisitSubtitle(_ stop: Stop) -> String {
        let place = stop.city.isEmpty ? stop.club : stop.city
        if stop.prov.isEmpty { return place }
        return stop.prov + " · " + place
    }

    /// Map stop-sheet place line. Directory clubs show city; seed stops keep club + dates.
    static func stopSheetPlace(_ stop: Stop) -> String {
        if !stop.city.isEmpty {
            var line = stop.city
            if !stop.prov.isEmpty { line += ", " + stop.prov }
            if !stop.dates.isEmpty { line += " · " + stop.dates }
            return line.uppercased()
        }
        let suffix = stop.dates.isEmpty ? "" : " · " + stop.dates
        return (stop.club + suffix).uppercased()
    }

    /// A stop's record is a win when it reads like "2–0" with more wins than losses.
    static func recordWins(_ stop: Stop) -> Bool {
        let parts = stop.record.split(whereSeparator: { $0 == "–" || $0 == "-" })
            .map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count == 2, let w = Int(parts[0]), let l = Int(parts[1]) else { return false }
        return w > l
    }

    func latestIceRead(_ stopID: String) -> IceReadEntry? { iceReads(stopID).first }

    // MARK: Club follows + reviews

    static func clubFollowKey(_ id: String) -> String { "club:" + id }
    func isFollowingClub(_ id: String) -> Bool { state.follows[Store.clubFollowKey(id)] ?? false }
    func toggleFollowClub(_ id: String) { state.follows[Store.clubFollowKey(id)] = !isFollowingClub(id) }

    struct ClubReview: Identifiable {
        let id: String
        let local: ReviewEntry?
        let post: Post?
        let stars: Int
        let note: String
    }

    /// Every review of this club: your local ones first, then Locker posts that name it.
    func clubReviews(_ stop: Stop) -> [ClubReview] {
        let key = ClubDirectory.shortName(stop.club).lowercased()
        let mine = reviews(stop.id).map {
            ClubReview(id: "local-" + $0.id.uuidString, local: $0, post: nil, stars: max(1, min(5, $0.stars)), note: $0.note)
        }
        let posts = allPosts.filter { $0.kind == .review && ClubDirectory.shortName($0.club ?? "").lowercased() == key }.map {
            ClubReview(id: "post-" + $0.id, local: nil, post: $0, stars: max(0, min(5, $0.stars ?? 0)), note: $0.note ?? "")
        }
        return mine + posts
    }

    /// Personal telemetry comes only from the current local log, including demo additions.
    func derivedStats() -> MeStats {
        let visitedIds = state.visits.filter { !$0.value.isEmpty }.map { $0.key }
        var provs = Set<String>()
        for sid in visitedIds { if let s = stop(sid) { provs.insert(s.prov) } }
        let results = state.posts.filter { $0.kind == .result }
        let games = results.count
        let wins = results.filter { $0.res == "WIN" }.count
        let win = games > 0 ? Int((Double(wins) * 100 / Double(games)).rounded()) : 0
        return MeStats(clubs: visitedIds.count, prov: provs.count, games: games, win: win)
    }

    /// The Passport's totals. A real season counts only what the user logged. The demo shows its
    /// sample season plus anything logged in it, from the same stops as the map, so the two agree.
    func passportStats() -> MeStats {
        guard isDemo else { return derivedStats() }
        let list = mapStops(), map = seasonMapStats(list)
        let sample = list.flatMap(\.games)
        // Screenshot results restate sample games, so they are not counted again.
        let logged = state.posts.filter { $0.kind == .result && !$0.id.hasPrefix(Store.screenshotPostPrefix) }
        let games = sample.count + logged.count
        let wins = sample.filter { $0.res == "W" }.count + logged.filter { $0.res == "WIN" }.count
        return MeStats(clubs: map.clubs, prov: map.regions, games: games,
                       win: games > 0 ? Int((Double(wins) * 100 / Double(games)).rounded()) : 0)
    }

    /// Stops the user has actually logged a visit at, newest visit first.
    func visitedStops() -> [VisitedStop] {
        state.visits.compactMap { (sid, entries) -> VisitedStop? in
            guard !entries.isEmpty, let s = stop(sid) else { return nil }
            let latest = entries.map { $0.at }.max() ?? 0
            return VisitedStop(stop: s, count: entries.count, at: latest)
        }
        .sorted { $0.at > $1.at }
    }

    // MARK: Follow graph

    func isFollowing(_ id: String) -> Bool {
        if let o = state.follows[id] { return o }
        return curler(id)?.following ?? false
    }
    func toggleFollow(_ id: String) { state.follows[id] = !isFollowing(id) }

    // MARK: Likes

    func isLiked(_ postId: String) -> Bool { state.likes[postId] ?? false }
    func likeCount(_ p: Post) -> Int { p.likes + (isLiked(p.id) ? 1 : 0) }
    func toggleLike(_ postId: String) { state.likes[postId] = !isLiked(postId) }

    // MARK: Local attendance intent (unified across Spiels and feed)

    private func attendanceIntent(_ value: String) -> String {
        if value == "You're in" { return "Going" }
        return ["Going", "Considering", "Not going"].contains(value) ? value : "Considering"
    }
    func spielStatus(_ id: String) -> String {
        if let saved = state.joins[id] { return attendanceIntent(saved) }
        // Sample attendees and statuses are not the current user's decision.
        if let owned = state.addedSpiels.first(where: { $0.id == id }) { return attendanceIntent(owned.status) }
        return "Considering"
    }
    func setSpielStatus(_ id: String, _ status: String) {
        guard isSignedIn, spiel(id) != nil,
              ["Going", "Considering", "Not going"].contains(status) else { return }
        state.joins[id] = status
    }
    func withdrawSpiel(_ id: String) { setSpielStatus(id, "Not going") }

    // MARK: Create actions (write to the per-account state)

    func upcomingEvents(now: Double = Store.now()) -> [Spiel] {
        state.addedSpiels.filter { ($0.endAt ?? -1) >= now && spielStatus($0.id) != "Not going" }
            .sorted { ($0.startAt ?? 0) < ($1.startAt ?? 0) }
    }

    func lessonText(_ postID: String) -> String? {
        guard let post = state.posts.first(where: { $0.id == postID && $0.author == "me" }),
              post.kind == .note || post.kind == .practice else { return nil }
        let observation = post.practice?.observations.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let text = post.kind == .practice ? (observation.isEmpty ? post.practice?.focus ?? "" : observation) : post.body ?? ""
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    @discardableResult
    func useLesson(_ postID: String, eventID: String) -> Bool {
        guard isSignedIn, let lesson = lessonText(postID),
              upcomingEvents().contains(where: { $0.id == eventID && $0.eventKind != "Practice" }),
              let index = state.addedSpiels.firstIndex(where: { $0.id == eventID }) else { return false }
        let block = "Lesson for this game: " + lesson
        func appended(_ existing: String) -> String {
            if existing.contains(block) { return existing }
            return existing.isEmpty ? block : existing + "\n\n" + block
        }
        var next = state
        next.addedSpiels[index].preparation = appended(next.addedSpiels[index].preparation ?? "")
        next.addedSpiels[index].at = max(Store.now(), (next.addedSpiels[index].at ?? 0).nextUp)
        if var draft = next.eventDrafts?[eventID] {
            draft.preparation = appended(draft.preparation); next.eventDrafts?[eventID] = draft
        }
        state = next
        return true
    }

    func eventConflicts(start: Double, end: Double, excluding id: String? = nil) -> [Spiel] {
        state.addedSpiels.filter {
            $0.id != id && spielStatus($0.id) != "Not going" &&
            ($0.startAt ?? .infinity) < end && ($0.endAt ?? -.infinity) > start
        }
    }

    func saveEventDraft(_ draft: EventDraft, editingID: String? = nil) {
        guard isSignedIn else { return }
        var drafts = state.eventDrafts ?? [:]
        drafts[editingID ?? "new"] = draft
        state.eventDrafts = drafts
    }

    func discardEventDraft(editingID: String? = nil) {
        state.eventDrafts?.removeValue(forKey: editingID ?? "new")
        if state.eventDrafts?.isEmpty == true { state.eventDrafts = nil }
    }

    @discardableResult
    func saveScheduledEvent(id: String? = nil, name: String, location: String, start: Double, end: Double,
                            timeZone: String, kind: String, preparation: String, status: String, planning: EventPlanning? = nil) -> Bool {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let location = location.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !location.isEmpty, start.isFinite, end.isFinite, end > start,
              TimeZone(identifier: timeZone) != nil,
              ["League game", "Practice", "Bonspiel", "Event"].contains(kind),
              ["Going", "Considering", "Not going"].contains(status) else { return false }
        let existing = id.flatMap { target in state.addedSpiels.first { $0.id == target } }
        if id != nil && existing == nil { return false }
        var event = Spiel(id: id ?? Store.uid("sp"), name: name, whereText: location,
                          whenText: "", status: status, going: existing?.going ?? [])
        event.startAt = start; event.endAt = end; event.timeZoneID = timeZone
        event.planning = planning ?? existing?.planning
        event.eventKind = kind; event.preparation = preparation
        event.at = max(Store.now(), (existing?.at ?? 0) + 0.001)
        event.whenText = event.scheduleLabel
        if let index = state.addedSpiels.firstIndex(where: { $0.id == event.id }) { state.addedSpiels[index] = event }
        else { state.addedSpiels.insert(event, at: 0) }
        state.joins[event.id] = status
        discardEventDraft(editingID: id)
        return true
    }

    @discardableResult
    func deleteScheduledEvent(_ id: String) -> Bool {
        guard let event = state.addedSpiels.first(where: { $0.id == id }) else { return false }
        state.addedSpiels.removeAll { $0.id == id }
        state.joins[id] = nil
        discardEventDraft(editingID: id)
        state.tombstones["addedSpiels", default: [:]][id] = max(Store.now(), (event.at ?? 0) + 0.001)
        return true
    }

    @discardableResult
    func addSpiel(name: String, whereText: String, whenText: String, status: String) -> Spiel {
        let sp = Spiel(id: Store.uid("sp"), name: name,
                       whereText: whereText.isEmpty ? "TBD" : whereText,
                       whenText: whenText.isEmpty ? "DATE TBD" : whenText,
                       status: status, going: [])
        state.addedSpiels.insert(sp, at: 0)
        return sp
    }

    @discardableResult
    func addCurler(name: String, role: String, club: String, prov: String) -> Curler {
        let initials = Store.initials(name)
        let c = Curler(id: Store.uid("c"), initials: initials.isEmpty ? "?" : initials,
                       name: name, role: role.isEmpty ? "Curler" : role,
                       club: club.isEmpty ? "—" : club, prov: prov.isEmpty ? "—" : prov,
                       metAt: "your roster", following: true,
                       record: "0–0", win: "—", clubs: 0, mutual: 0, sharedClubs: [], form: [])
        state.addedCurlers.insert(c, at: 0)
        return c
    }

    @discardableResult
    func saveRosterContact(id: String? = nil, name: String, role: String, club: String, prov: String, details: RosterDetails) -> Bool {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isSignedIn, !name.isEmpty, details.isValid,
              ["Skip", "Third", "Second", "Lead", "Curler", "Spare"].contains(role) else { return false }
        if let id, !state.addedCurlers.contains(where: { $0.id == id }) { return false }
        var c = id.flatMap { curler($0) } ?? Curler(id: Store.uid("c"), initials: "", name: name, role: role,
            club: club, prov: prov, metAt: "your roster", following: true,
            record: "0–0", win: "—", clubs: 0, mutual: 0, sharedClubs: [], form: [])
        c.initials = Store.initials(name); c.name = name; c.role = role
        c.club = club.trimmingCharacters(in: .whitespacesAndNewlines)
        c.prov = prov.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        c.rosterDetails = details; c.at = max(Store.now(), (c.at ?? 0) + 0.001)
        if let index = state.addedCurlers.firstIndex(where: { $0.id == c.id }) { state.addedCurlers[index] = c }
        else { state.addedCurlers.insert(c, at: 0) }
        return true
    }

    @discardableResult
    func deleteRosterContact(_ id: String) -> Bool {
        guard isSignedIn, let contact = state.addedCurlers.first(where: { $0.id == id }) else { return false }
        state.addedCurlers.removeAll { $0.id == id }
        state.follows[id] = nil
        state.tombstones["addedCurlers", default: [:]][id] = max(Store.now(), (contact.at ?? 0) + 0.001)
        return true
    }

    func addResult(body: String, scoreFor: Int, scoreAgainst: Int, vs: String) {
        let res = scoreFor == scoreAgainst ? "TIE" : (scoreFor > scoreAgainst ? "WIN" : "LOSS")
        let opp = vs.trimmingCharacters(in: .whitespaces)
        let vsLabel = opp.isEmpty ? "" : (opp.lowercased().hasPrefix("vs") ? opp : "vs \(opp)")
        let p = Post(id: Store.uid("p"), kind: .result, author: "me", at: Store.now(),
                     body: body, scoreFor: scoreFor, scoreAgainst: scoreAgainst, res: res,
                     vs: vsLabel, likes: 0, comments: 0)
        state.posts.insert(p, at: 0)
    }

    func addNote(body: String) {
        let p = Post(id: Store.uid("p"), kind: .note, author: "me", at: Store.now(), body: body)
        state.posts.insert(p, at: 0)
    }

    func addReview(club: String, stars: Int, note: String) {
        let p = Post(id: Store.uid("p"), kind: .review, author: "me", at: Store.now(),
                     club: club, stars: max(1, min(5, stars)), note: note)
        state.posts.insert(p, at: 0)
    }

    // MARK: Owned posts and drafts

    func canEditPost(_ id: String) -> Bool {
        !Seed.feed.contains { $0.id == id } && state.posts.contains {
            $0.id == id && $0.author == "me" && $0.kind != .spiel
        }
    }

    func savePostDraft(_ draft: PostDraft, editingID: String? = nil) {
        guard currentUser() != nil, editingID.map(canEditPost) ?? true else { return }
        state.postDrafts[editingID ?? "new"] = draft
    }

    func discardPostDraft(editingID: String? = nil) {
        state.postDrafts.removeValue(forKey: editingID ?? "new")
    }

    @discardableResult
    func savePost(_ draft: PostDraft, editingID: String? = nil) -> Bool {
        guard currentUser() != nil, draft.isValid else { return false }
        if let id = editingID, !canEditPost(id) { return false }
        let kind: Post.Kind = draft.kind == .practice ? .practice : draft.kind == .note ? .note : draft.kind == .result ? .result : .review
        let existing = editingID.flatMap { id in state.posts.first { $0.id == id } }
        if let existing, existing.kind != kind { return false }
        var post = existing ?? Post(id: Store.uid("p"), kind: kind, author: "me")
        post.at = max(Store.now(), (existing?.at ?? 0).nextUp)
        post.body = draft.body.trimmingCharacters(in: .whitespacesAndNewlines)
        if kind == .practice {
            post.practice = draft.practice; post.body = draft.practice?.summary
        } else if kind == .result {
            let event = draft.eventID.flatMap { id in state.addedSpiels.first { $0.id == id } }
            if let id = draft.eventID, event == nil && existing?.eventID != id { return false }
            post.eventID = draft.eventID
            post.eventName = draft.eventID == nil ? nil : event?.name ?? existing?.eventName
            guard let f = Int(draft.scoreFor.trimmingCharacters(in: .whitespacesAndNewlines)),
                  let a = Int(draft.scoreAgainst.trimmingCharacters(in: .whitespacesAndNewlines)) else { return false }
            post.scoreFor = f; post.scoreAgainst = a
            post.res = f == a ? "TIE" : f > a ? "WIN" : "LOSS"
            let opponent = draft.opponent.trimmingCharacters(in: .whitespacesAndNewlines)
            post.vs = opponent.isEmpty ? "" : "vs \(opponent)"
        } else if kind == .review {
            post.club = draft.club.trimmingCharacters(in: .whitespacesAndNewlines)
            post.stars = draft.stars
            post.note = draft.note.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        var next = state
        if let index = next.posts.firstIndex(where: { $0.id == post.id }) {
            next.posts[index] = post
        } else { next.posts.insert(post, at: 0) }
        next.postDrafts.removeValue(forKey: editingID ?? "new")
        state = next
        return true
    }

    @discardableResult
    func deletePost(_ id: String) -> Bool {
        guard canEditPost(id), let post = state.posts.first(where: { $0.id == id }) else { return false }
        var next = state
        next.tombstones["posts", default: [:]][id] = max(Store.now(), post.at ?? 0)
        next.posts.removeAll { $0.id == id }
        next.likes.removeValue(forKey: id)
        next.postDrafts.removeValue(forKey: id)
        state = next
        return true
    }

    // MARK: Stop-detail contributions

    func visits(_ stopID: String) -> [VisitEntry] { state.visits[stopID] ?? [] }
    func iceReads(_ stopID: String) -> [IceReadEntry] { state.iceReads[stopID] ?? [] }
    func reviews(_ stopID: String) -> [ReviewEntry] { state.reviews[stopID] ?? [] }

    /// The signed-in curler's local review of this club, if one exists.
    func myReview(_ stopID: String) -> ReviewEntry? {
        reviews(stopID).max(by: { $0.at < $1.at })
    }

    /// A new review needs a star tap or some text. Editing an existing review may keep its rating.
    func reviewCanPublish(_ draft: ReviewDraft, updatingExisting: Bool) -> Bool {
        guard (1...5).contains(draft.stars) else { return false }
        if updatingExisting { return true }
        let note = draft.note.trimmingCharacters(in: .whitespacesAndNewlines)
        return draft.starsTouched || !note.isEmpty
    }

    func contributionDraftKey(_ stopID: String, kind: String) -> String { kind + ":" + stopID }

    func saveContributionDraft(_ stopID: String, kind: String, draft: ContributionDraft) {
        guard isSignedIn, stop(stopID) != nil, ["visit", "ice"].contains(kind) else { return }
        var drafts = state.contributionDrafts ?? [:]
        drafts[contributionDraftKey(stopID, kind: kind)] = draft
        state.contributionDrafts = drafts
    }

    func discardContributionDraft(_ stopID: String, kind: String) {
        state.contributionDrafts?.removeValue(forKey: contributionDraftKey(stopID, kind: kind))
        if state.contributionDrafts?.isEmpty == true { state.contributionDrafts = nil }
    }

    func addVisit(_ stopID: String, date: String, note: String) {
        state.visits[stopID, default: []].insert(VisitEntry(date: date.isEmpty ? "Today" : date, note: note, at: Store.now()), at: 0)
        discardContributionDraft(stopID, kind: "visit")
    }
    func addIceRead(_ stopID: String, speed: String, curl: String, note: String, date: String? = nil, sheet: String? = nil) {
        state.iceReads[stopID, default: []].insert(IceReadEntry(speed: speed.isEmpty ? "Medium" : speed, curl: curl, note: note, at: Store.now(), date: date, sheet: sheet?.trimmingCharacters(in: .whitespacesAndNewlines)), at: 0)
        discardContributionDraft(stopID, kind: "ice")
    }
    func addStopReview(_ stopID: String, stars: Int, note: String) {
        _ = saveReview(stopID, draft: ReviewDraft(stars: max(1, min(5, stars)), note: note, starsTouched: true))
    }

    func reviewDraftKey(_ stopID: String, editingID: UUID? = nil) -> String {
        "\(stopID):\(editingID?.uuidString ?? "new")"
    }

    func saveReviewDraft(_ stopID: String, draft: ReviewDraft, editingID: UUID? = nil) {
        guard currentUser() != nil, stop(stopID) != nil else { return }
        if let id = editingID, !reviews(stopID).contains(where: { $0.id == id }) { return }
        state.reviewDrafts[reviewDraftKey(stopID, editingID: editingID)] = draft
    }

    func discardReviewDraft(_ stopID: String, editingID: UUID? = nil) {
        state.reviewDrafts.removeValue(forKey: reviewDraftKey(stopID, editingID: editingID))
    }

    @discardableResult
    func saveReview(_ stopID: String, draft: ReviewDraft, editingID: UUID? = nil) -> Bool {
        guard currentUser() != nil, stop(stopID) != nil, (1...5).contains(draft.stars) else { return false }
        let existing: ReviewEntry?
        if let editingID {
            existing = reviews(stopID).first { $0.id == editingID }
            if existing == nil { return false }
        } else {
            existing = myReview(stopID)
        }
        let note = draft.note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard reviewCanPublish(ReviewDraft(stars: draft.stars, note: note, starsTouched: draft.starsTouched),
                               updatingExisting: existing != nil) else { return false }
        let review = ReviewEntry(id: existing?.id ?? UUID(), stars: draft.stars,
                                 note: note,
                                 at: max(Store.now(), (existing?.at ?? 0).nextUp))
        var next = state
        let previous = next.reviews[stopID] ?? []
        for extra in previous where extra.id != review.id {
            next.tombstones["reviews", default: [:]][extra.id.uuidString] = max(Store.now(), extra.at)
            next.reviewDrafts.removeValue(forKey: reviewDraftKey(stopID, editingID: extra.id))
        }
        next.reviews[stopID] = [review]
        next.reviewDrafts.removeValue(forKey: reviewDraftKey(stopID, editingID: editingID))
        if let existing { next.reviewDrafts.removeValue(forKey: reviewDraftKey(stopID, editingID: existing.id)) }
        next.reviewDrafts.removeValue(forKey: reviewDraftKey(stopID))
        state = next
        return true
    }

    @discardableResult
    func deleteReview(_ stopID: String, id: UUID) -> Bool {
        guard currentUser() != nil, let review = reviews(stopID).first(where: { $0.id == id }) else { return false }
        var next = state
        next.reviews[stopID]?.removeAll { $0.id == id }
        next.tombstones["reviews", default: [:]][id.uuidString] = max(Store.now(), review.at)
        next.reviewDrafts.removeValue(forKey: reviewDraftKey(stopID, editingID: id))
        state = next
        return true
    }

    // MARK: Messaging

    func thread(_ curlerID: String) -> [Message] { state.threads[curlerID] ?? [] }
    func sendMessage(_ curlerID: String, text: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        var next = state
        next.threads[curlerID, default: []].append(Message(from: "me", text: t, at: Store.now()))
        next.messageDrafts.removeValue(forKey: curlerID)
        state = next
    }

    func saveMessageDraft(_ curlerID: String, text: String) {
        guard currentUser() != nil, curler(curlerID) != nil else { return }
        if text.isEmpty { state.messageDrafts.removeValue(forKey: curlerID) }
        else { state.messageDrafts[curlerID] = text }
    }

    // MARK: Session and account restore

    /// Screenshot runs pass this argument. A normal launch never does, so a fresh
    /// demo still starts with an empty device log.
    static let screenshotSeasonArgument = "--screenshot-season"
    static let screenshotPostPrefix = "shot-"

    func exploreDemo() {
        backendIdentity = nil
        setSession("demo")
        if ProcessInfo.processInfo.arguments.contains(Store.screenshotSeasonArgument) {
            installScreenshotSeasonIfEmpty()
        }
    }

    /// Logged visits and results drawn from the seeded clubs and games. Used only
    /// by the screenshot gallery so Passport, the map, and the feed look lived-in.
    /// A second call does not add another copy.
    func installScreenshotSeasonIfEmpty() {
        guard state.visits.isEmpty, state.posts.isEmpty, state.threads.isEmpty else { return }
        let now = Date().timeIntervalSince1970
        // Noon UTC is still that calendar day in Pacific through Central European time.
        // 6 p.m. Pacific is the next morning in UTC, which is what the simulator was showing.
        func played(_ day: String) -> Double {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            formatter.dateFormat = "yyyy-MM-dd"
            return (formatter.date(from: day)?.timeIntervalSince1970 ?? now) + 12 * 3600
        }
        var next = state
        next.visits = [
            "kelowna": [VisitEntry(date: "2026-01-11", note: "Fast ice, 5–6 ft of curl.", at: played("2026-01-11"))],
            "vernon": [VisitEntry(date: "2025-12-02", note: "Medium ice, 4–5 ft.", at: played("2025-12-02"))],
            "calgary": [VisitEntry(date: "2025-11-16", note: "Keen ice, 6–7 ft.", at: played("2025-11-16"))],
            "winnipeg": [VisitEntry(date: "2025-10-26", note: "Fast ice, 5–6 ft.", at: played("2025-10-26"))],
        ]
        // Newest first: the feed shows device posts ahead of the sample feed.
        // 3 wins and 1 loss → 75%. Four clubs across BC, AB, and MB.
        next.posts = [
            Post(id: "shot-kelowna", kind: .result, author: "me", at: played("2026-01-11"),
                 body: "Took Carter on the Kelowna pebble. Fast all morning.",
                 scoreFor: 8, scoreAgainst: 4, res: "WIN", vs: "vs Carter"),
            Post(id: "shot-vernon", kind: .result, author: "me", at: played("2025-12-02"),
                 body: "Reid had the draw weight at Vernon. We were late all game.",
                 scoreFor: 6, scoreAgainst: 8, res: "LOSS", vs: "vs Reid"),
            Post(id: "shot-calgary", kind: .result, author: "me", at: played("2025-11-16"),
                 body: "Sage Valley was keen. We edged Carter.",
                 scoreFor: 9, scoreAgainst: 7, res: "WIN", vs: "vs Carter"),
            Post(id: "shot-winnipeg", kind: .result, author: "me", at: played("2025-10-26"),
                 body: "Granite City was honest. Clean win.",
                 scoreFor: 8, scoreAgainst: 3, res: "WIN", vs: "vs Olsen"),
        ]
        next.follows["sam"] = true
        next.threads["sam"] = [
            Message(from: "sam", text: "Kelowna was lightning. You in for the Brier Patch?", at: now - 3 * 3600),
            Message(from: "me", text: "I'm in. I'll bring the spare broom.", at: now - 2 * 3600),
        ]
        state = next
    }

    func signOut() {
        backendIdentity = nil
        setSession(nil)
    }

    /// Enter an authenticated account with the onboarding profile that goes with it.
    /// The account's cached season (if this device has one) opens as it was left.
    func enterBackendAccount(accountID: String, device: DeviceProfile) throws {
        guard let clean = device.cleaned else { throw BackupError.invalid }
        try enterBackendAccount(accountID: accountID, profile: AccountSeasonProfile(device: clean))
        auth.profile = clean
        backendIdentity = Account(id: accountID, name: clean.name,
                                  club: ClubDirectory.club(clean.clubId)?.name ?? "No home club yet",
                                  role: clean.role,
                                  prov: ClubDirectory.club(clean.clubId).map { ClubDirectory.stateAbbr($0.state) } ?? "")
    }

    /// The account season document body for the current session.
    func seasonPayload() -> AccountSeasonPayload {
        let profile = auth.profile.map(AccountSeasonProfile.init(device:))
            ?? .blank(name: me.name, homeClub: me.club, province: me.prov)
        return AccountSeasonPayload(profile: profile, state: state)
    }

    /// Sync writes the merged season back. Only for the account that is still open.
    func applySyncedState(_ next: AppState, accountID: String) {
        guard backendAccountID == accountID, next != state else { return }
        state = next
    }

    /// "Save this season to an account": the device-only season becomes the account's
    /// season. A recovery copy of the device bucket is kept, then the bucket is emptied so
    /// the next person to set up a device season does not inherit it.
    func moveLocalSeason(toAccount accountID: String) throws {
        guard isLocalSeason, let profile = auth.profile else { throw BackupError.invalid }
        let records = state
        try enterBackendAccount(accountID: accountID, device: profile)
        if state == AppState() { state = records }
        archiveAndClear(bucket: Store.localSession)
    }

    /// After an account is deleted its records carry on as the device-only season.
    func replaceDeviceSeason(_ records: AppState) {
        guard isLocalSeason else { return }
        state = records
    }

    /// Sign-out on a shared device: drop the cached copy of an account season once
    /// the server has every change. Unsynced records stay so nothing is lost.
    func forgetAccountCache(_ accountID: String) {
        guard backendAccountID != accountID else { return }
        Store.defaults.removeObject(forKey: "cp.state.v2:" + accountID)
        // The profile was the account holder's; with no device-only season to own it,
        // the next person's onboarding should not open with their name and club.
        if auth.session == nil, localSeasonSummary.isEmpty { auth.profile = nil }
    }

    /// Call only after backend authentication; entering an account never copies
    /// the demo or replaces that account's cached records.
    func enterBackendAccount(accountID: String, profile: AccountSeasonProfile) throws {
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_")
        guard !accountID.isEmpty, accountID.count <= 128,
              !["demo", "anon"].contains(accountID.lowercased()),
              accountID.unicodeScalars.allSatisfy({ allowed.contains($0) }),
              !profile.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw BackupError.invalid }
        backendIdentity = Account(id: accountID, name: profile.name, club: profile.homeClub,
                                  role: profile.role ?? "Curler", prov: profile.province)
        if let device = profile.device { auth.profile = device }
        setSession(accountID)
    }

    /// Separate from sign-in so the UI can preview and obtain the user's restore
    /// choice before replacing records. Keep a verified copy for local recovery.
    func restoreBackendSeason(_ season: AccountSeasonPayload, accountID: String) throws {
        guard isRealAccount, currentUser()?.id == accountID else { throw BackupError.invalid }
        let validated = try AccountSeasonPayload.validated(JSONEncoder().encode(season))
        let backup = try JSONEncoder().encode(LocalBackup(account: accountID, state: validated.state))
        try restoreBackup(backup)
        if let device = validated.profile.device { auth.profile = device }
        backendIdentity = Account(id: accountID, name: validated.profile.name, club: validated.profile.homeClub,
                                  role: validated.profile.role ?? "Curler", prov: validated.profile.province)
        refreshIdentityFromProfile()
    }

    /// Switch identity: persist current, repoint the key, load that account's state.
    private func setSession(_ session: String?) {
        auth.session = session
        state = Store.loadState(key: stateKey)
    }

    // MARK: Persistence

    func backupData() throws -> Data {
        guard let account = auth.session else { throw BackupError.invalid }
        let data = try JSONEncoder().encode(LocalBackup(account: account, state: state))
        guard data.count <= 5_000_000 else { throw BackupError.invalid }
        return data
    }

    func previewBackup(_ data: Data) throws -> LocalBackup {
        guard let account = auth.session else { throw BackupError.invalid }
        return try LocalBackup.validate(data, account: account)
    }

    func restoreBackup(_ data: Data) throws {
        let backup = try previewBackup(data)
        let previous = try backupData()
        Store.defaults.set(previous, forKey: stateKey + ":beforeRestore")
        guard Store.defaults.data(forKey: stateKey + ":beforeRestore") == previous else { throw BackupError.invalid }
        state = backup.state
    }

    var recoveryBackup: Data? { Store.defaults.data(forKey: stateKey + ":beforeRestore") }

    private func persistAuth() {
        if let d = try? JSONEncoder().encode(auth) { Store.defaults.set(d, forKey: Store.authKey) }
    }
    private func persistState() {
        if let d = try? JSONEncoder().encode(state) { Store.defaults.set(d, forKey: stateKey) }
    }
    private static func loadAuth(_ key: String) -> AuthState {
        guard let d = Store.defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode(AuthState.self, from: d) else { return AuthState() }
        let profile = decoded.profile?.cleaned
        let session = decoded.session == "demo" ? "demo"
            : (decoded.session == Store.localSession && profile != nil ? Store.localSession : nil)
        let sanitized = AuthState(session: session, profile: profile)
        if let replacement = try? JSONEncoder().encode(sanitized) {
            Store.defaults.set(replacement, forKey: key)
        }
        return sanitized
    }
    private static func loadState(key: String) -> AppState {
        guard let d = Store.defaults.data(forKey: key),
              let s = try? JSONDecoder().decode(AppState.self, from: d) else { return AppState() }
        return s
    }

    /// Migrate the pre-parity global arrays (cp.curlers/spiels/feed.v1) into the demo bucket,
    /// once. Best-effort: seed items are dropped; only user additions carry over.
    private static func migrateLegacyIfNeeded(session: String?) {
        let d = Store.defaults
        let demoKey = "cp.state.v2:demo"
        guard d.data(forKey: demoKey) == nil else { return }
        let hadLegacy = d.data(forKey: "cp.curlers.v1") != nil
            || d.data(forKey: "cp.spiels.v1") != nil
            || d.data(forKey: "cp.feed.v1") != nil
        guard hadLegacy else { return }
        var migrated = AppState()
        let seedCurlerIDs = Set(Seed.curlers.map { $0.id })
        let seedSpielIDs = Set(Seed.spiels.map { $0.id })
        if let cd = d.data(forKey: "cp.curlers.v1"), let cs = try? JSONDecoder().decode([Curler].self, from: cd) {
            migrated.addedCurlers = cs.filter { !seedCurlerIDs.contains($0.id) }
        }
        if let sd = d.data(forKey: "cp.spiels.v1"), let ss = try? JSONDecoder().decode([Spiel].self, from: sd) {
            migrated.addedSpiels = ss.filter { !seedSpielIDs.contains($0.id) }
        }
        // Legacy feed used a different (enum) shape; new Post won't decode it — safe to drop.
        if let data = try? JSONEncoder().encode(migrated) { d.set(data, forKey: demoKey) }
        d.removeObject(forKey: "cp.curlers.v1")
        d.removeObject(forKey: "cp.spiels.v1")
        d.removeObject(forKey: "cp.feed.v1")
    }

    // MARK: Utilities

    static func now() -> Double { Date().timeIntervalSince1970 }
    static func uid(_ prefix: String) -> String { prefix + "-" + UUID().uuidString.prefix(8).lowercased() }
    static func initials(_ name: String) -> String {
        let parts = name.split(separator: " ").filter { !$0.isEmpty }
        guard let first = parts.first?.first else { return "··" }
        let last = parts.count > 1 ? (parts.last?.first).map(String.init) ?? "" : ""
        return (String(first) + last).uppercased()
    }
}

// Versioned, app-specific backups. Public account credentials and preferences are excluded.
enum BackupError: LocalizedError {
    case invalid
    var errorDescription: String? { "This is not a supported CurlPlan iOS backup for the current account, or its records are invalid. Nothing was restored." }
}

struct LocalBackup: Codable {
    var format = "curlplan-ios"
    var version = 1
    let account: String
    var createdAt = Date()
    let state: AppState

    var summary: String {
        let visits = state.visits.values.reduce(0) { $0 + $1.count }
        let ice = state.iceReads.values.reduce(0) { $0 + $1.count }
        let reviews = state.reviews.values.reduce(0) { $0 + $1.count }
        let messages = state.threads.values.reduce(0) { $0 + $1.count }
        let drafts = state.postDrafts.count + state.reviewDrafts.count + state.messageDrafts.count + (state.eventDrafts?.count ?? 0) + (state.contributionDrafts?.count ?? 0)
        return "\(state.posts.count) posts · \(visits) visits · \(ice) ice readings · \(reviews) reviews · \(messages) messages · \(drafts) drafts · \(state.addedSpiels.count) events · \(state.addedCurlers.count) curlers"
    }

    static func validate(_ data: Data, account: String) throws -> LocalBackup {
        guard data.count <= 5_000_000 else { throw BackupError.invalid }
        do {
            let backup = try JSONDecoder().decode(LocalBackup.self, from: data)
            guard backup.format == "curlplan-ios", backup.version == 1, backup.account == account else { throw BackupError.invalid }
            // AppState's normal decoder tolerates old local data. Restore must reject
            // anything it would drop, default, or silently coerce instead.
            let original = try JSONSerialization.jsonObject(with: data) as? NSDictionary
            let roundTrip = try JSONSerialization.jsonObject(with: JSONEncoder().encode(backup)) as? NSDictionary
            guard original == roundTrip else { throw BackupError.invalid }
            for contact in backup.state.addedCurlers {
                if let details = contact.rosterDetails, !details.isValid { throw BackupError.invalid }
            }
            for post in backup.state.posts where post.kind == .practice {
                guard post.practice?.isValid == true else { throw BackupError.invalid }
            }
            for post in backup.state.posts where post.kind == .result {
                guard let f = post.scoreFor, let a = post.scoreAgainst, f >= 0, a >= 0,
                      post.res == (f > a ? "WIN" : f < a ? "LOSS" : "TIE") else { throw BackupError.invalid }
            }
            for event in backup.state.addedSpiels where event.startAt != nil || event.endAt != nil {
                guard let start = event.startAt, let end = event.endAt, start.isFinite, end.isFinite, end > start,
                      let zone = event.timeZoneID, TimeZone(identifier: zone) != nil,
                      let kind = event.eventKind, ["League game", "Practice", "Bonspiel", "Event"].contains(kind) else { throw BackupError.invalid }
            }
            for draft in (backup.state.eventDrafts ?? [:]).values {
                guard draft.end >= draft.start, TimeZone(identifier: draft.timeZone) != nil,
                      ["League game", "Practice", "Bonspiel", "Event"].contains(draft.kind),
                      ["Going", "Considering", "Not going"].contains(draft.status) else { throw BackupError.invalid }
            }
            for reviews in backup.state.reviews.values {
                guard reviews.allSatisfy({ (1...5).contains($0.stars) }) else { throw BackupError.invalid }
            }
            guard Set(backup.state.posts.map(\.id)).count == backup.state.posts.count else { throw BackupError.invalid }
            return backup
        } catch { throw BackupError.invalid }
    }
}
