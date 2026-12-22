import Foundation
import XCTest
@testable import CurlPlanCore

// Accounts on a local-first season: the three-way season merge, the Keychain-style
// session vault, demo data staying in the demo, the device-only bucket no longer being
// inherited, and two devices syncing one account season through a fake server that
// enforces the same version check as services/account-backend.
@MainActor
final class AccountSyncTests: XCTestCase {
    private var suites: [String] = []
    private var previous: UserDefaults!

    override func setUp() {
        super.setUp()
        previous = Store.defaults
        Store.defaults = freshDefaults()
    }

    override func tearDown() {
        for s in suites { UserDefaults(suiteName: s)?.removePersistentDomain(forName: s) }
        Store.defaults = previous
        super.tearDown()
    }

    private func freshDefaults() -> UserDefaults {
        let name = "AccountSyncTests-\(UUID().uuidString)"
        suites.append(name)
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    private let pat = DeviceProfile(name: "Pat Lee", role: "Vice", exp: "Veteran", clubId: "rocket-city-curling-club")

    // MARK: Merge

    func testMergeKeepsBothSidesAdditionsAndPropagatesDeletesAndEdits() {
        let v1 = VisitEntry(date: "2026-11-01", note: "base", at: 100)
        let v2 = VisitEntry(date: "2026-11-02", note: "phone", at: 200)
        let v3 = VisitEntry(date: "2026-11-03", note: "tablet", at: 300)
        let gone = VisitEntry(date: "2026-10-01", note: "deleted on phone", at: 50)
        var base = AppState()
        base.visits["kelowna"] = [v1, gone]
        base.follows["sam"] = true
        base.posts = [Post(id: "p1", kind: .note, author: "me", at: 10, body: "first")]

        var local = base
        local.visits["kelowna"] = [v2, v1]          // phone logged v2, deleted `gone`
        local.follows["sam"] = false                 // phone unfollowed
        var remote = base
        remote.visits["kelowna"] = [v3, v1, gone]    // tablet logged v3
        remote.posts = [Post(id: "p1", kind: .note, author: "me", at: 10, body: "first, edited")]
        remote.follows["reid"] = true

        let merged = SeasonMerge.merge(base: base, local: local, remote: remote)
        XCTAssertEqual(merged.visits["kelowna"]?.map(\.note), ["tablet", "phone", "base"], "Union, newest first, delete kept")
        XCTAssertEqual(merged.follows, ["sam": false, "reid": true])
        XCTAssertEqual(merged.posts.first?.body, "first, edited", "Untouched here, edited there: take the edit")

        // Both sides edited the same record: this device wins. Idempotent on a second pass.
        var both = remote
        both.posts = [Post(id: "p1", kind: .note, author: "me", at: 10, body: "phone edit")]
        let conflict = SeasonMerge.merge(base: base, local: both, remote: remote)
        XCTAssertEqual(conflict.posts.first?.body, "phone edit")
        XCTAssertEqual(SeasonMerge.merge(base: merged, local: merged, remote: merged), merged)
    }

    func testProfileMergeTakesTheChangedSideAndPrefersThisDeviceOnConflict() {
        let base = AccountSeasonProfile(device: pat)
        var local = base; local.name = "Alex Curler"
        var remote = base; remote.name = "Sam Ortiz"; remote.role = "Lead"
        XCTAssertEqual(SeasonMerge.profile(base: base, local: base, remote: remote).name, "Sam Ortiz")
        XCTAssertEqual(SeasonMerge.profile(base: base, local: local, remote: base).name, "Alex Curler")
        XCTAssertEqual(SeasonMerge.profile(base: base, local: local, remote: remote).name, "Alex Curler",
                       "When both devices edit the profile, this device wins")
        XCTAssertEqual(SeasonMerge.profile(base: nil, local: local, remote: remote).name, "Alex Curler")
    }

    func testMergeFromEmptyBaseIsAUnion() {
        var local = AppState(); local.visits["a"] = [VisitEntry(date: "d", note: "l", at: 1)]
        var remote = AppState(); remote.visits["b"] = [VisitEntry(date: "d", note: "r", at: 2)]
        let merged = SeasonMerge.merge(base: AppState(), local: local, remote: remote)
        XCTAssertEqual(Set(merged.visits.keys), ["a", "b"])
    }

    // MARK: Demo data stays in the demo (P0-2)

    func testSampleCirclesAndFeedOnlyAppearInTheDemo() throws {
        let store = Store()
        store.exploreDemo()
        XCTAssertFalse(store.curlers.isEmpty)
        XCTAssertFalse(store.spiels.isEmpty)
        XCTAssertFalse(store.allPosts.isEmpty)
        XCTAssertFalse(store.recentStops.isEmpty)

        store.startLocalSeason(pat)
        XCTAssertTrue(store.curlers.isEmpty, "A real season has no sample circle")
        XCTAssertTrue(store.spiels.isEmpty)
        XCTAssertTrue(store.allPosts.isEmpty)
        XCTAssertTrue(store.recentStops.isEmpty)
        XCTAssertFalse(store.isFollowing("sam"), "Seed follow flags are not this person's follows")
        XCTAssertEqual(store.homeStop()?.id, "rocket-city-curling-club")

        try store.enterBackendAccount(accountID: "acct-1", device: pat)
        XCTAssertTrue(store.curlers.isEmpty && store.allPosts.isEmpty)
        XCTAssertEqual(store.homeStop()?.id, "rocket-city-curling-club", "Accounts keep their directory home ice")
        XCTAssertEqual(store.currentUser()?.role, "Vice")

        XCTAssertTrue(store.updateProfile(DeviceProfile(name: "Sam Ortiz", role: "Lead", exp: "First season",
                                                        clubId: "duluth-curling-club")))
        XCTAssertEqual(store.seasonPayload().profile.name, "Sam Ortiz")
        XCTAssertEqual(store.currentUser()?.name, "Sam Ortiz")
        XCTAssertEqual(store.homeStop()?.id, "duluth-curling-club")
    }

    // MARK: Device-only bucket is not inherited (P0-3)

    func testStartingFreshSetsTheOldDeviceSeasonAsideAndResumeKeepsIt() throws {
        let store = Store()
        store.startLocalSeason(pat)
        store.addVisit("kelowna", date: "2026-11-01", note: "Pat's visit")
        XCTAssertEqual(store.localSeasonSummary.clubs, 1)
        XCTAssertEqual(store.localSeasonSummary.owner, "Pat Lee")
        store.signOut()

        // Same person picks it back up.
        store.startLocalSeason(pat, fresh: false)
        XCTAssertEqual(store.visits("kelowna").count, 1)
        store.signOut()

        // Someone new starts fresh: empty season, the old one waits in recovery.
        let sam = DeviceProfile(name: "Sam Ortiz", role: "Lead", exp: "First season", clubId: nil)
        store.startLocalSeason(sam, fresh: true)
        XCTAssertTrue(store.visits("kelowna").isEmpty)
        XCTAssertEqual(store.derivedStats().clubs, 0)
        let recovery = try XCTUnwrap(store.recoveryBackup)
        XCTAssertEqual(try store.previewBackup(recovery).state.visits["kelowna"]?.count, 1)
    }

    func testSavingADeviceSeasonToAnAccountMovesItAndEmptiesTheDeviceBucket() throws {
        let store = Store()
        store.startLocalSeason(pat)
        store.addVisit("kelowna", date: "2026-11-01", note: "Moved")
        try store.moveLocalSeason(toAccount: "acct-move")
        XCTAssertEqual(store.backendAccountID, "acct-move")
        XCTAssertEqual(store.visits("kelowna").count, 1)
        XCTAssertTrue(store.localSeasonSummary.isEmpty, "The next device season starts empty")
    }

    // MARK: Session vault

    func testSavedSessionReopensAfterRelaunchAndSignOutForgetsIt() async throws {
        let server = FakeSeasonServer()
        let defaults = freshDefaults()
        let vault = MemorySessionVault()
        let url = URL(string: "http://127.0.0.1:9")!
        let first = AccountRuntime(baseURL: url, defaults: defaults, loader: server, vault: vault)
        _ = await first.createAccount(handle: "pat", password: "pebble-pass-1",
                                      season: AccountSeasonPayload(profile: AccountSeasonProfile(device: pat)))
        XCTAssertTrue(first.isSignedIn)
        XCTAssertNotNil(vault.session)

        let relaunched = AccountRuntime(baseURL: url, defaults: defaults, loader: server, vault: vault)
        XCTAssertTrue(relaunched.isSignedIn, "A saved, unexpired session reopens without a password")
        XCTAssertEqual(relaunched.activeSession?.accountID, first.activeSession?.accountID)
        let fetched = try await relaunched.fetchSeason()
        XCTAssertNotNil(fetched)

        _ = await relaunched.signOut()
        XCTAssertNil(vault.session)
        XCTAssertFalse(AccountRuntime(baseURL: url, defaults: defaults, loader: server, vault: vault).isSignedIn)

        vault.session = AccountSession(id: "s", accountID: first.activeSession?.accountID ?? "", deviceID: "d",
                                       createdAt: "2020-01-01T00:00:00Z", expiresAt: "2020-02-01T00:00:00.000Z", state: .active)
        XCTAssertFalse(AccountRuntime(baseURL: url, defaults: defaults, loader: server, vault: vault).isSignedIn,
                       "An expired session is dropped")
        XCTAssertNil(vault.session)
    }

    func testBackendCanBeSwitchedOffForTestsAndCI() {
        XCTAssertNil(AccountRuntime.resolveBackendURL(arguments: [], environment: ["CURLPLAN_ACCOUNT_BACKEND_URL": "off"],
                                                      defaults: freshDefaults()))
        XCTAssertEqual(AccountRuntime.resolveBackendURL(arguments: [], environment: ["CURLPLAN_ACCOUNT_BACKEND_URL": "http://h:1"],
                                                        defaults: freshDefaults())?.absoluteString, "http://h:1")
    }

    // MARK: Two devices, one account

    func testTwoDevicesConvergeThroughTheServer() async throws {
        let server = FakeSeasonServer()
        let url = URL(string: "http://127.0.0.1:9")!

        // Phone: create the account and log a visit.
        let phoneDefaults = freshDefaults()
        Store.defaults = phoneDefaults
        let phone = Store()
        let phoneRuntime = AccountRuntime(baseURL: url, defaults: freshDefaults(), loader: server, vault: MemorySessionVault())
        let phoneSync = AccountSync(store: phone, runtime: phoneRuntime)
        _ = await phoneRuntime.createAccount(handle: "pat", password: "pebble-pass-1",
                                             season: AccountSeasonPayload(profile: AccountSeasonProfile(device: pat)))
        let accountID = try XCTUnwrap(phoneRuntime.activeSession?.accountID)
        try phone.enterBackendAccount(accountID: accountID, device: pat)
        phone.addVisit("kelowna", date: "2026-11-01", note: "From the phone")
        await phoneSync.syncNow()
        XCTAssertEqual(server.season?.body.state.visits["kelowna"]?.count, 1)
        XCTAssertFalse(phoneSync.hasUnsyncedChanges(accountID))

        // Tablet: sign in, get the phone's season, add its own visit.
        let tabletDefaults = freshDefaults()
        Store.defaults = tabletDefaults
        let tablet = Store()
        let tabletRuntime = AccountRuntime(baseURL: url, defaults: freshDefaults(), loader: server, vault: MemorySessionVault())
        let tabletSync = AccountSync(store: tablet, runtime: tabletRuntime)
        let signIn = await tabletRuntime.signIn(handle: "pat", password: "pebble-pass-1")
        XCTAssertEqual(signIn.restoredSeason?.profile.device?.clubId, "rocket-city-curling-club",
                       "The second device rebuilds the same passport")
        try tabletSync.enter(accountID: accountID, device: try XCTUnwrap(signIn.restoredSeason?.profile.device))
        await tabletSync.syncNow()
        XCTAssertEqual(tablet.visits("kelowna").first?.note, "From the phone")
        tablet.addVisit("vernon", date: "2026-11-05", note: "From the tablet")

        // Meanwhile the phone (offline copy) deletes nothing and logs another visit.
        Store.defaults = phoneDefaults
        phone.addVisit("calgary", date: "2026-11-06", note: "Phone again")

        Store.defaults = tabletDefaults
        await tabletSync.syncNow()
        Store.defaults = phoneDefaults
        await phoneSync.syncNow()       // version conflict path: fetch, merge, write
        Store.defaults = tabletDefaults
        await tabletSync.syncNow()

        let keys: Set<String> = ["kelowna", "vernon", "calgary"]
        XCTAssertEqual(Set(server.season?.body.state.visits.keys ?? [:].keys), keys)
        XCTAssertEqual(Set(phone.state.visits.keys), keys)
        XCTAssertEqual(Set(tablet.state.visits.keys), keys)
        XCTAssertGreaterThanOrEqual(server.season?.version ?? 0, 4)
        for status in [phoneSync.status, tabletSync.status] {
            if case .synced = status {} else { XCTFail("Expected synced, got \(status)") }
        }

        // Signing out with everything synced removes the account copy from the tablet.
        let message = await tabletSync.signOut()
        XCTAssertTrue(message.contains("no longer keeps a copy"), message)
        XCTAssertNil(tabletDefaults.data(forKey: "cp.state.v2:" + accountID))
        XCTAssertNil(tablet.currentUser())
        XCTAssertNil(tablet.deviceProfile, "The next person's onboarding does not open with Pat's name and club")
    }

    func testARevokedSessionSignsTheDeviceOutButKeepsItsRecords() async throws {
        let server = FakeSeasonServer()
        let runtime = AccountRuntime(baseURL: URL(string: "http://127.0.0.1:9")!, defaults: freshDefaults(),
                                     loader: server, vault: MemorySessionVault())
        let store = Store()
        let sync = AccountSync(store: store, runtime: runtime)
        _ = await runtime.createAccount(handle: "pat", password: "pebble-pass-1",
                                        season: AccountSeasonPayload(profile: AccountSeasonProfile(device: pat)))
        let id = try XCTUnwrap(runtime.activeSession?.accountID)
        try store.enterBackendAccount(accountID: id, device: pat)
        store.addVisit("kelowna", date: "2026-11-01", note: "Offline-safe")
        server.revokeAll()
        await sync.syncNow()
        XCTAssertEqual(sync.status, .signedOut)
        XCTAssertNil(runtime.activeSession)
        XCTAssertEqual(store.visits("kelowna").count, 1, "Nothing on the device is thrown away")
    }

    func testApplyingAnUnchangedSyncedProfileDoesNotRewriteAuth() throws {
        let store = Store()
        try store.enterBackendAccount(accountID: "acct-1", device: pat)
        let before = store.deviceProfile
        store.applySyncedProfile(AccountSeasonProfile(device: pat), accountID: "acct-1")
        XCTAssertEqual(store.deviceProfile, before)
        XCTAssertTrue(store.updateProfile(DeviceProfile(name: "Sam Ortiz", role: "Lead", exp: "First season",
                                                        clubId: "duluth-curling-club")))
        store.applySyncedProfile(AccountSeasonProfile(device: pat), accountID: "acct-1")
        XCTAssertEqual(store.deviceProfile?.name, "Pat Lee", "A different merged profile still applies")
    }

    func testIdleAccountSyncDoesNotKeepFetchingAfterASuccessfulSync() async throws {
        let server = FakeSeasonServer()
        let runtime = AccountRuntime(baseURL: URL(string: "http://127.0.0.1:9")!, defaults: freshDefaults(),
                                     loader: server, vault: MemorySessionVault())
        let store = Store()
        let sync = AccountSync(store: store, runtime: runtime)
        _ = await runtime.createAccount(handle: "pat", password: "pebble-pass-1",
                                        season: AccountSeasonPayload(profile: AccountSeasonProfile(device: pat)))
        let id = try XCTUnwrap(runtime.activeSession?.accountID)
        try store.enterBackendAccount(accountID: id, device: pat)
        sync.start(debounce: 0.05)
        try await Task.sleep(nanoseconds: 250_000_000)
        let fetches = server.seasonFetches
        XCTAssertGreaterThan(fetches, 0)
        try await Task.sleep(nanoseconds: 250_000_000)
        XCTAssertEqual(server.seasonFetches, fetches, "A successful sync must not schedule another one")
        XCTAssertFalse(sync.hasUnsyncedChanges(id))
    }

    func testProfileEditsMadeDuringSyncAreKept() async throws {
        let server = FakeSeasonServer()
        let runtime = AccountRuntime(baseURL: URL(string: "http://127.0.0.1:9")!, defaults: freshDefaults(),
                                     loader: server, vault: MemorySessionVault())
        let store = Store()
        let sync = AccountSync(store: store, runtime: runtime)
        _ = await runtime.createAccount(handle: "pat", password: "pebble-pass-1",
                                        season: AccountSeasonPayload(profile: AccountSeasonProfile(device: pat)))
        let id = try XCTUnwrap(runtime.activeSession?.accountID)
        try store.enterBackendAccount(accountID: id, device: pat)
        await sync.syncNow()
        server.fetchDelayNanoseconds = 200_000_000
        async let syncing: Void = sync.syncNow()
        try await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertTrue(store.updateProfile(DeviceProfile(name: "Sam Ortiz", role: "Lead", exp: "First season",
                                                        clubId: "duluth-curling-club")))
        await syncing
        XCTAssertEqual(store.deviceProfile?.name, "Sam Ortiz", "An edit made while sync was in flight must survive")
        XCTAssertEqual(store.homeStop()?.id, "duluth-curling-club")
        await sync.syncNow()
        XCTAssertEqual(server.season?.body.profile.name, "Sam Ortiz")
    }
}

/// In-memory stand-in for services/account-backend: accounts, sessions and one season
/// per account with the same version check on /v1/me/season/changes.
final class FakeSeasonServer: AccountHTTPDataLoading {
    private struct Account { var id: String; var handle: String; var password: String }
    private var accounts: [Account] = []
    private var sessions: [String: String] = [:]   // session id → account id
    private(set) var seasons: [String: AccountSeasonDocument] = [:]
    private var counter = 0
    var season: AccountSeasonDocument? { seasons.values.first }
    var seasonFetches = 0
    var fetchDelayNanoseconds: UInt64 = 0

    func revokeAll() { sessions.removeAll() }

    private func next(_ prefix: String) -> String { counter += 1; return "\(prefix)-\(counter)" }

    func load(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let path = request.url!.path
        let method = request.httpMethod ?? "GET"
        let body = request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
        let bearer = request.value(forHTTPHeaderField: "Authorization")?.replacingOccurrences(of: "Bearer ", with: "")
        let accountID = bearer.flatMap { sessions[$0] }
        func reply<T: Encodable>(_ status: Int, _ value: T) throws -> (Data, HTTPURLResponse) {
            (try JSONEncoder().encode(value),
             HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: nil)!)
        }
        func fail(_ status: Int, _ code: String) throws -> (Data, HTTPURLResponse) {
            try reply(status, ["error": AccountAPIError(status: status, code: code, message: code, requestID: "fake")])
        }
        switch (method, path) {
        case ("POST", "/v1/accounts"):
            let handle = (body["handle"] as? String ?? "").lowercased()
            if accounts.contains(where: { $0.handle == handle }) { return try fail(409, "HANDLE_TAKEN") }
            let account = Account(id: next("acct"), handle: handle, password: body["password"] as? String ?? "")
            accounts.append(account)
            return try reply(201, CurlPlanAccount(id: account.id, createdAt: "now", status: .active, deletedAt: nil))
        case ("POST", "/v1/auth/sign-in"):
            guard let a = accounts.first(where: { $0.handle == (body["handle"] as? String) && $0.password == (body["password"] as? String) })
            else { return try fail(401, "INVALID_CREDENTIALS") }
            let session = AccountSession(id: next("sess"), accountID: a.id, deviceID: body["deviceID"] as? String ?? "",
                                         createdAt: "2026-12-05T00:00:00.000Z", expiresAt: "2099-01-01T00:00:00.000Z", state: .active)
            sessions[session.id] = a.id
            return try reply(200, session)
        case ("POST", "/v1/auth/sign-out"):
            if let bearer { sessions[bearer] = nil }
            return try reply(200, AccountEmptyResponse())
        default:
            break
        }
        guard let accountID else { return try fail(401, "SESSION_INVALID") }
        switch (method, path) {
        case ("POST", "/v1/me/export"):
            return try reply(200, ["account", "profile"] + (seasons[accountID] == nil ? [] : ["season"]))
        case ("POST", "/v1/me/season/import-local"):
            if seasons[accountID] != nil { return try fail(409, "SEASON_ALREADY_EXISTS") }
            let payload = try JSONDecoder().decode(AccountImportSeasonRequest.self, from: request.httpBody!).season
            let doc = AccountSeasonDocument(id: next("season"), accountID: accountID, schemaVersion: payload.schemaVersion,
                                            version: 1, body: payload, updatedAt: "now")
            seasons[accountID] = doc
            return try reply(201, doc)
        case ("GET", "/v1/me/season"):
            seasonFetches += 1
            if fetchDelayNanoseconds > 0 { try await Task.sleep(nanoseconds: fetchDelayNanoseconds) }
            guard let doc = seasons[accountID] else { return try fail(404, "SEASON_MISSING") }
            return try reply(200, doc)
        case ("POST", "/v1/me/season/changes"):
            guard var doc = seasons[accountID] else { return try fail(404, "SEASON_MISSING") }
            let change = try JSONDecoder().decode(AccountApplySeasonChangeRequest.self, from: request.httpBody!)
            guard change.baseVersion == doc.version else { return try fail(409, "VERSION_CONFLICT") }
            doc.version += 1
            doc.body = change.updatedBody
            seasons[accountID] = doc
            return try reply(200, SeasonChangeReceipt(id: next("change"), seasonID: doc.id, actorID: accountID,
                                                      baseVersion: change.baseVersion, serverVersion: doc.version,
                                                      clientMutationID: change.clientMutationID, domains: change.domains))
        default:
            return try fail(404, "NOT_FOUND")
        }
    }
}
