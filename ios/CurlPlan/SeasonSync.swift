import Combine
import Foundation

// Local-first account sync. The season always lives on this device (Store, UserDefaults)
// and is usable offline. When an account session is open, every change is merged with
// the server copy and written back with the server's version check, so two devices can
// edit the same season without overwriting each other.

/// Three-way merge of season records. `base` is the season as it was at the last
/// successful sync on this device; anything this device did not touch since then takes
/// the server's value, anything only this device changed keeps its value, and when both
/// changed the same record this device wins. Deleting a record counts as changing it.
enum SeasonMerge {
    static func merge(base: AppState, local: AppState, remote: AppState) -> AppState {
        var out = AppState()
        out.addedCurlers = list(base.addedCurlers, local.addedCurlers, remote.addedCurlers)
        out.addedSpiels = list(base.addedSpiels, local.addedSpiels, remote.addedSpiels)
        out.posts = newestFirst(list(base.posts, local.posts, remote.posts)) { $0.at ?? 0 }
        out.follows = map(base.follows, local.follows, remote.follows)
        out.likes = map(base.likes, local.likes, remote.likes)
        out.joins = map(base.joins, local.joins, remote.joins)
        out.visits = nested(base.visits, local.visits, remote.visits) { newestFirst($0) { $0.at } }
        out.reviews = nested(base.reviews, local.reviews, remote.reviews) { newestFirst($0) { $0.at } }
        out.iceReads = nested(base.iceReads, local.iceReads, remote.iceReads) { newestFirst($0) { $0.at } }
        out.threads = nested(base.threads, local.threads, remote.threads) { oldestFirst($0) { $0.at } }
        out.messageDrafts = map(base.messageDrafts, local.messageDrafts, remote.messageDrafts)
        out.reviewDrafts = map(base.reviewDrafts, local.reviewDrafts, remote.reviewDrafts)
        out.postDrafts = map(base.postDrafts, local.postDrafts, remote.postDrafts)
        let contribution = map(base.contributionDrafts ?? [:], local.contributionDrafts ?? [:], remote.contributionDrafts ?? [:])
        out.contributionDrafts = contribution.isEmpty && local.contributionDrafts == nil && remote.contributionDrafts == nil ? nil : contribution
        let events = map(base.eventDrafts ?? [:], local.eventDrafts ?? [:], remote.eventDrafts ?? [:])
        out.eventDrafts = events.isEmpty && local.eventDrafts == nil && remote.eventDrafts == nil ? nil : events
        // Deletion markers only ever grow; the later deletion time wins.
        var tombs = local.tombstones
        for (bucket, ids) in remote.tombstones {
            for (id, at) in ids { tombs[bucket, default: [:]][id] = max(tombs[bucket]?[id] ?? 0, at) }
        }
        out.tombstones = tombs
        return out
    }

    static func value<V: Equatable>(_ base: V?, _ local: V?, _ remote: V?) -> V? {
        if local == base { return remote }
        if remote == base { return local }
        return local
    }

    /// Profile is a single last-write value. Unchanged sides take the other device;
    /// when both edited, this device wins — the same rule as season records.
    static func profile(base: AccountSeasonProfile?, local: AccountSeasonProfile,
                        remote: AccountSeasonProfile) -> AccountSeasonProfile {
        value(base, local, remote) ?? local
    }

    static func map<K: Hashable, V: Equatable>(_ base: [K: V], _ local: [K: V], _ remote: [K: V]) -> [K: V] {
        var out: [K: V] = [:]
        for key in Set(base.keys).union(local.keys).union(remote.keys) {
            if let v = value(base[key], local[key], remote[key]) { out[key] = v }
        }
        return out
    }

    /// Records with IDs. Order: this device's order, with records that only the server
    /// has placed first (lists here are newest first) before callers re-sort.
    static func list<T: Identifiable & Equatable>(_ base: [T], _ local: [T], _ remote: [T]) -> [T] where T.ID: Hashable {
        func index(_ xs: [T]) -> [T.ID: T] { Dictionary(xs.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }) }
        let b = index(base), l = index(local), r = index(remote)
        var order: [T.ID] = []
        var seen = Set<T.ID>()
        for x in remote where l[x.id] == nil && seen.insert(x.id).inserted { order.append(x.id) }
        for x in local where seen.insert(x.id).inserted { order.append(x.id) }
        for x in base where seen.insert(x.id).inserted { order.append(x.id) }
        return order.compactMap { value(b[$0], l[$0], r[$0]) }
    }

    static func nested<K: Hashable, T: Identifiable & Equatable>(_ base: [K: [T]], _ local: [K: [T]], _ remote: [K: [T]],
                                                                sort: ([T]) -> [T]) -> [K: [T]] where T.ID: Hashable {
        var out: [K: [T]] = [:]
        for key in Set(base.keys).union(local.keys).union(remote.keys) {
            let merged = sort(list(base[key] ?? [], local[key] ?? [], remote[key] ?? []))
            if !merged.isEmpty { out[key] = merged }
        }
        return out
    }

    static func newestFirst<T>(_ xs: [T], at: (T) -> Double) -> [T] {
        xs.enumerated().sorted { a, b in
            let ta = at(a.element), tb = at(b.element)
            return ta == tb ? a.offset < b.offset : ta > tb
        }.map(\.element)
    }

    static func oldestFirst<T>(_ xs: [T], at: (T) -> Double) -> [T] {
        xs.enumerated().sorted { a, b in
            let ta = at(a.element), tb = at(b.element)
            return ta == tb ? a.offset < b.offset : ta < tb
        }.map(\.element)
    }
}

/// Keeps the open account's season in step with the server: on launch, after sign-in,
/// and a moment after every change. Offline is a normal state; changes wait on the
/// device and go up on the next successful sync.
@MainActor
final class AccountSync: ObservableObject {
    enum Status: Equatable {
        case idle
        case syncing
        case synced(Date)
        case offline
        case failed(String)
        case signedOut
    }

    @Published private(set) var status: Status = .idle

    private let store: Store
    private let runtime: AccountRuntime
    private var cancellables = Set<AnyCancellable>()
    private var running = false
    private var pending = false

    init(store: Store, runtime: AccountRuntime) {
        self.store = store
        self.runtime = runtime
    }

    /// Reopen the account saved on this device (offline is fine), then watch for changes.
    func start(debounce: TimeInterval = 1.5) {
        if store.currentUser() == nil, let session = runtime.activeSession {
            let profile = store.deviceProfile ?? DeviceProfile.cleaned(name: runtime.savedHandle ?? "Curler",
                                                                      role: "Skip", exp: "A few years", clubId: nil)
            if let profile { try? store.enterBackendAccount(accountID: session.accountID, device: profile) }
        }
        store.$state
            .dropFirst()
            .debounce(for: .seconds(debounce), scheduler: RunLoop.main)
            .sink { [weak self] _ in Task { await self?.syncNow() } }
            .store(in: &cancellables)
        store.$auth
            .dropFirst()
            .debounce(for: .seconds(debounce), scheduler: RunLoop.main)
            .sink { [weak self] _ in Task { await self?.syncNow() } }
            .store(in: &cancellables)
        Task { await syncNow() }
    }

    /// Open an account that was just created or signed in to, then sync it.
    func enter(accountID: String, device: DeviceProfile) throws {
        try store.enterBackendAccount(accountID: accountID, device: device)
        Task { await syncNow() }
    }

    func hasUnsyncedChanges(_ accountID: String) -> Bool {
        guard store.backendAccountID == accountID else { return false }
        if loadBase(accountID) != store.state { return true }
        return loadProfileBase(accountID) != store.seasonPayload().profile
    }

    /// Sign out of the account. If the server already has every change, the cached copy
    /// is removed from this device too, so the next person to use it starts clean.
    @discardableResult
    func signOut() async -> String {
        guard let accountID = store.backendAccountID else { store.signOut(); return "Signed out." }
        await syncNow()
        let clean = !hasUnsyncedChanges(accountID)
        _ = await runtime.signOut()
        store.signOut()
        status = .signedOut
        if clean {
            store.forgetAccountCache(accountID)
            clearBase(accountID)
            return "Signed out. Your season is in your account; this device no longer keeps a copy."
        }
        return "Signed out. Some changes had not reached the server yet, so this device keeps them until you sign in again."
    }

    func syncNow() async {
        guard let accountID = store.backendAccountID, runtime.activeSession?.accountID == accountID else { return }
        if running { pending = true; return }
        running = true
        status = .syncing
        do {
            try await syncOnce(accountID)
            status = .synced(Date())
        } catch let error as AccountAPIError where error.status == 401 || error.code == "ACCOUNT_DELETED" {
            runtime.endSession()
            status = .signedOut
        } catch let error as AccountAPIError where error.code == "NETWORK_UNAVAILABLE" {
            _ = error
            status = .offline
        } catch let error as AccountAPIError {
            status = .failed(error.message)
        } catch {
            status = .failed("The season could not be checked.")
        }
        running = false
        if pending {
            pending = false
            await syncNow()
        }
    }

    private func syncOnce(_ accountID: String) async throws {
        for _ in 0..<3 {
            let local = store.state
            let payload = store.seasonPayload()
            guard let remote = try await runtime.fetchSeason() else {
                let document = try await runtime.importSeason(payload)
                saveBase(document.body.state, accountID)
                saveProfileBase(document.body.profile, accountID)
                return
            }
            let merged = SeasonMerge.merge(base: loadBase(accountID) ?? AppState(), local: local, remote: remote.body.state)
            let mergedProfile = SeasonMerge.profile(base: loadProfileBase(accountID),
                                                    local: payload.profile, remote: remote.body.profile)
            var next = payload
            next.state = merged
            next.profile = mergedProfile
            if next != remote.body {
                do {
                    _ = try await runtime.pushSeason(baseVersion: remote.version, body: next)
                } catch let error as AccountAPIError where error.code == "VERSION_CONFLICT" {
                    continue
                }
            }
            saveBase(merged, accountID)
            saveProfileBase(mergedProfile, accountID)
            // Edits made while the request was out are replayed on top of the merge.
            let current = store.state
            store.applySyncedState(current == local ? merged : SeasonMerge.merge(base: local, local: current, remote: merged),
                                   accountID: accountID)
            let currentProfile = store.seasonPayload().profile
            let appliedProfile = currentProfile == payload.profile
                ? mergedProfile
                : SeasonMerge.profile(base: payload.profile, local: currentProfile, remote: mergedProfile)
            store.applySyncedProfile(appliedProfile, accountID: accountID)
            return
        }
        throw AccountAPIError(status: 409, code: "VERSION_CONFLICT",
                              message: "The season kept changing on another device. It will try again.", requestID: "client")
    }

    // The season as of the last sync, per account.
    private func baseKey(_ id: String) -> String { "cp.sync.base:" + id }
    private func profileBaseKey(_ id: String) -> String { "cp.sync.base.profile:" + id }
    private func loadBase(_ id: String) -> AppState? {
        Store.defaults.data(forKey: baseKey(id)).flatMap { try? JSONDecoder().decode(AppState.self, from: $0) }
    }
    private func saveBase(_ state: AppState, _ id: String) {
        if let data = try? JSONEncoder().encode(state) { Store.defaults.set(data, forKey: baseKey(id)) }
    }
    private func loadProfileBase(_ id: String) -> AccountSeasonProfile? {
        Store.defaults.data(forKey: profileBaseKey(id)).flatMap { try? JSONDecoder().decode(AccountSeasonProfile.self, from: $0) }
    }
    private func saveProfileBase(_ profile: AccountSeasonProfile, _ id: String) {
        if let data = try? JSONEncoder().encode(profile) { Store.defaults.set(data, forKey: profileBaseKey(id)) }
    }
    func clearBase(_ id: String) {
        Store.defaults.removeObject(forKey: baseKey(id))
        Store.defaults.removeObject(forKey: profileBaseKey(id))
    }
}
