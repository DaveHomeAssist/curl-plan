import Combine
import Foundation
import Security

/// Where the bearer session lives between launches. The app uses the Keychain; tests
/// pass nothing (no persistence) or an in-memory vault.
protocol AccountSessionVault: AnyObject {
    func load() -> AccountSession?
    func save(_ session: AccountSession)
    func clear()
}

final class MemorySessionVault: AccountSessionVault {
    var session: AccountSession?
    init(_ session: AccountSession? = nil) { self.session = session }
    func load() -> AccountSession? { session }
    func save(_ session: AccountSession) { self.session = session }
    func clear() { session = nil }
}

/// Keychain item, this device only, readable after first unlock so a background
/// relaunch can still sync. Never synced to iCloud Keychain.
final class KeychainSessionVault: AccountSessionVault {
    private let service: String
    private let account = "bearer-session"

    init(service: String = "com.davehomeassist.CurlPlan.account-session") { self.service = service }

    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account]
    }

    func load() -> AccountSession? {
        var q = query
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return try? JSONDecoder().decode(AccountSession.self, from: data)
    }

    func save(_ session: AccountSession) {
        guard let data = try? JSONEncoder().encode(session) else { return }
        SecItemDelete(query as CFDictionary)
        var q = query
        q[kSecValueData as String] = data
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(q as CFDictionary, nil)
    }

    func clear() { SecItemDelete(query as CFDictionary) }
}

enum AccountRuntimeKind: String, Equatable {
    case unconfigured
    case signedOut
    case working
    case signedIn
    case failed
}

struct AccountRuntimeState: Equatable {
    var kind: AccountRuntimeKind
    var title: String
    var detail: String
    var accountID: String?
    var exportSections: [String]
    var seasonVersion: Int?

    static let unconfigured = AccountRuntimeState(kind: .unconfigured,
                                                  title: "Backend unavailable",
                                                  detail: "This build is using local season data only. Export and import remain the recovery path.",
                                                  accountID: nil,
                                                  exportSections: [],
                                                  seasonVersion: nil)

    static func signedOut(accountID: String?) -> AccountRuntimeState {
        AccountRuntimeState(kind: .signedOut,
                            title: accountID == nil ? "No backend session" : "Signed out",
                            detail: accountID == nil ? "Create an account or sign in with your handle and password to use backend restore." : "Sign in with your handle and password to restore this season or delete the account.",
                            accountID: accountID,
                            exportSections: [],
                            seasonVersion: nil)
    }

    static func working(_ detail: String, accountID: String?) -> AccountRuntimeState {
        AccountRuntimeState(kind: .working,
                            title: "Backend request running",
                            detail: detail,
                            accountID: accountID,
                            exportSections: [],
                            seasonVersion: nil)
    }

    static func signedIn(accountID: String,
                         sections: [String],
                         seasonVersion: Int?,
                         detail: String) -> AccountRuntimeState {
        AccountRuntimeState(kind: .signedIn,
                            title: "Backend session active",
                            detail: detail,
                            accountID: accountID,
                            exportSections: sections,
                            seasonVersion: seasonVersion)
    }

    static func failed(_ detail: String, accountID: String?) -> AccountRuntimeState {
        AccountRuntimeState(kind: .failed,
                            title: "Backend request failed",
                            detail: detail,
                            accountID: accountID,
                            exportSections: [],
                            seasonVersion: nil)
    }
}

struct AccountRuntimeResult: Equatable {
    var message: String
    var restoredSeason: AccountSeasonPayload?
    var exportData: Data? = nil
}

@MainActor
final class AccountRuntime: ObservableObject {
    nonisolated static let backendURLEnvironmentKey = "CURLPLAN_ACCOUNT_BACKEND_URL"
    nonisolated static let backendURLArgumentKey = "-curlplan-account-backend-url"
    nonisolated static let accountIDKey = "curlplan.account.backend.accountID"
    nonisolated static let handleKey = "curlplan.account.backend.handle"
    nonisolated static let deviceIDKey = "curlplan.account.backend.deviceID"

    @Published private(set) var state: AccountRuntimeState

    private let baseURL: URL?
    private let defaults: UserDefaults
    private let loader: AccountHTTPDataLoading
    private let vault: AccountSessionVault?
    private var client: AccountHTTPBackendClient?

    init(baseURL: URL? = AccountRuntime.resolveBackendURL(),
         defaults: UserDefaults = .standard,
         loader: AccountHTTPDataLoading = URLSession.shared,
         vault: AccountSessionVault? = nil) {
        self.baseURL = baseURL
        self.defaults = defaults
        self.loader = loader
        self.vault = vault
        state = baseURL == nil ? .unconfigured : .signedOut(accountID: defaults.string(forKey: Self.accountIDKey))
        restoreSavedSession()
    }

    /// The session this device is signed in with, if any.
    var activeSession: AccountSession? { client?.session }

    /// A saved, unexpired session reopens the account offline. The server still has the
    /// final say: the first sync that gets SESSION_INVALID signs the device out.
    private func restoreSavedSession() {
        guard baseURL != nil, let saved = vault?.load() else { return }
        guard saved.state == .active, saved.accountID == savedAccountID,
              Self.isUnexpired(saved.expiresAt) else { vault?.clear(); return }
        guard let client = try? configuredClient() else { return }
        client.adopt(saved)
        state = .signedIn(accountID: saved.accountID, sections: [], seasonVersion: nil,
                          detail: "Signed in on this device as @\(savedHandle ?? "you").")
    }

    nonisolated static func isUnexpired(_ iso: String, now: Date = Date()) -> Bool {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let date = f.date(from: iso) ?? ISO8601DateFormatter().date(from: iso)
        return date.map { $0 > now } ?? false
    }

    private func remember(_ session: AccountSession?) {
        if let session = session ?? client?.session { vault?.save(session) }
    }

    /// Called when the server rejects the saved session: forget it on this device.
    func endSession(_ detail: String = "Your session ended. Sign in again to keep syncing.") {
        vault?.clear()
        client = nil
        state = .signedOut(accountID: savedAccountID)
        state.detail = detail
    }

    // MARK: Season sync (used by AccountSync; the runtime state stays as it was)

    func fetchSeason() async throws -> AccountSeasonDocument? {
        let client = try requireSignedInClient()
        guard let document = try await fetchSeasonIfPresent(client) else { return nil }
        try validateOwner(document, accountID: client.session?.accountID ?? "")
        return document
    }

    func importSeason(_ season: AccountSeasonPayload) async throws -> AccountSeasonDocument {
        let client = try requireSignedInClient()
        let document = try await client.importLocalSeason(season)
        try validateOwner(document, accountID: client.session?.accountID ?? "")
        return document
    }

    /// Writes the season if the server is still at `baseVersion`; returns the new version.
    func pushSeason(baseVersion: Int, body: AccountSeasonPayload) async throws -> Int {
        let client = try requireSignedInClient()
        let receipt = try await client.applySeasonChange(baseVersion: baseVersion, updatedBody: body,
                                                         domains: Set(SeasonDomain.allCases),
                                                         clientMutationID: "ios-" + UUID().uuidString.lowercased())
        return receipt.serverVersion
    }

    var isConfigured: Bool { baseURL != nil }
    var isBusy: Bool { state.kind == .working }
    var isSignedIn: Bool { state.kind == .signedIn }
    var hasSavedAccount: Bool { defaults.string(forKey: Self.accountIDKey) != nil }
    var savedHandle: String? { defaults.string(forKey: Self.handleKey) }

    nonisolated static let infoPlistBackendKey = "CurlPlanAccountBackendURL"
    nonisolated static var bundleBackendURL: String? {
        Bundle.main.object(forInfoDictionaryKey: infoPlistBackendKey) as? String
    }

    nonisolated static func resolveBackendURL(arguments: [String] = ProcessInfo.processInfo.arguments,
                                              environment: [String: String] = ProcessInfo.processInfo.environment,
                                              defaults: UserDefaults = .standard) -> URL? {
        // UI tests and CI (which cannot reach the tailnet) launch with the backend off.
        if environment[backendURLEnvironmentKey] == "off" || arguments.contains("-curlplan-account-backend-off") {
            return nil
        }
        if let raw = environment[backendURLEnvironmentKey], let url = URL(string: raw), url.scheme?.hasPrefix("http") == true {
            return url
        }
        if let index = arguments.firstIndex(of: backendURLArgumentKey),
           arguments.indices.contains(index + 1),
           let url = URL(string: arguments[index + 1]),
           url.scheme?.hasPrefix("http") == true {
            return url
        }
        if let raw = defaults.string(forKey: "curlplan.account.backendURL"),
           let url = URL(string: raw),
           url.scheme?.hasPrefix("http") == true {
            return url
        }
        // The build's own backend (Info.plist). Tests run from a bundle without the key.
        if let raw = bundleBackendURL, let url = URL(string: raw), url.scheme?.hasPrefix("http") == true {
            return url
        }
        return nil
    }

    func createAccount(handle: String, password: String, season: AccountSeasonPayload) async -> AccountRuntimeResult {
        guard isConfigured else { return unavailableResult() }
        guard !isBusy else { return requestInProgressResult() }
        let normalizedHandle = handle.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        state = .working("Creating account, opening a backend session, and importing this local season.", accountID: savedAccountID)
        do {
            let client = try configuredClient()
            let account = try await client.createAccount(handle: normalizedHandle,
                                                         displayName: season.profile.name,
                                                         homeClub: season.profile.homeClub,
                                                         password: password)
            defaults.set(account.id, forKey: Self.accountIDKey)
            defaults.set(normalizedHandle, forKey: Self.handleKey)
            remember(try await client.signIn(handle: normalizedHandle, password: password, deviceID: deviceID()))
            let document = try await client.importLocalSeason(season)
            try validateOwner(document, accountID: account.id)
            let sections = try await client.exportAccountData()
            let message = "Backend account \(shortID(account.id)) imported season version \(document.version)."
            state = .signedIn(accountID: account.id,
                              sections: sections,
                              seasonVersion: document.version,
                              detail: message)
            return AccountRuntimeResult(message: message, restoredSeason: nil)
        } catch {
            return fail(error, fallback: "Backend account creation failed.")
        }
    }

    func signIn(handle: String, password: String) async -> AccountRuntimeResult {
        guard isConfigured else { return unavailableResult() }
        guard !isBusy else { return requestInProgressResult() }
        let normalizedHandle = handle.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        state = .working("Signing in and asking the backend for the account season.", accountID: savedAccountID)
        do {
            let client = try configuredClient()
            let session = try await client.signIn(handle: normalizedHandle, password: password, deviceID: deviceID())
            remember(session)
            defaults.set(session.accountID, forKey: Self.accountIDKey)
            defaults.set(normalizedHandle, forKey: Self.handleKey)
            let document = try await fetchSeasonIfPresent(client)
            if let document { try validateOwner(document, accountID: session.accountID) }
            let sections = try await client.exportAccountData()
            let message: String
            if let document {
                message = "Backend season version \(document.version) downloaded. Review it before replacing local records."
            } else {
                message = "Signed in. No backend season exists yet for this account."
            }
            state = .signedIn(accountID: session.accountID,
                              sections: sections,
                              seasonVersion: document?.version,
                              detail: message)
            return AccountRuntimeResult(message: message, restoredSeason: document?.body)
        } catch {
            return fail(error, fallback: "Backend sign in failed.")
        }
    }

    func exportAccountData() async -> AccountRuntimeResult {
        guard isConfigured else { return unavailableResult() }
        guard !isBusy else { return requestInProgressResult() }
        let seasonVersion = state.seasonVersion
        state = .working("Requesting backend account export sections.", accountID: savedAccountID)
        do {
            let client = try requireSignedInClient()
            let sections = try await client.exportAccountData()
            let accountID = client.session?.accountID ?? savedAccountID ?? ""
            let message = "Backend export includes \(sections.joined(separator: ", "))."
            state = .signedIn(accountID: accountID,
                              sections: sections,
                              seasonVersion: seasonVersion,
                              detail: message)
            return AccountRuntimeResult(message: message, restoredSeason: nil)
        } catch {
            return fail(error, fallback: "Backend export failed.")
        }
    }

    func downloadAccountData() async -> AccountRuntimeResult {
        guard isConfigured else { return unavailableResult() }
        guard !isBusy else { return requestInProgressResult() }
        state = .working("Downloading your account data.", accountID: savedAccountID)
        do {
            let client = try requireSignedInClient()
            let document = try await client.downloadAccountExport()
            guard document.account.id == client.session?.accountID,
                  document.profile.accountID == document.account.id,
                  document.season == nil || document.season?.accountID == document.account.id else {
                throw AccountAPIError(status: 422, code: "EXPORT_ACCOUNT_MISMATCH",
                                      message: "The export does not belong to this account.", requestID: "client")
            }
            let data = try document.jsonData()
            let message = "Account data downloaded. Choose where to save the JSON file."
            state = .signedIn(accountID: document.account.id,
                              sections: ["account", "profile"] + (document.season == nil ? [] : ["season"]),
                              seasonVersion: document.season?.version, detail: message)
            return AccountRuntimeResult(message: message, restoredSeason: nil, exportData: data)
        } catch {
            return fail(error, fallback: "Account data download failed.")
        }
    }

    func signOut() async -> AccountRuntimeResult {
        guard isConfigured else { return unavailableResult() }
        guard !isBusy else { return requestInProgressResult() }
        state = .working("Revoking the backend session.", accountID: savedAccountID)
        do {
            if let client, client.session != nil {
                try await client.signOut()
            }
            vault?.clear()
            let message = "Backend session signed out. Local season data is unchanged."
            state = .signedOut(accountID: savedAccountID)
            return AccountRuntimeResult(message: message, restoredSeason: nil)
        } catch let error as AccountAPIError where error.code == "CLIENT_SIGNED_OUT" || error.status == 401 {
            vault?.clear()
            state = .signedOut(accountID: savedAccountID)
            return AccountRuntimeResult(message: "No active backend session was stored on this device.", restoredSeason: nil)
        } catch {
            return fail(error, fallback: "Backend sign out failed.")
        }
    }

    func deleteAccount() async -> AccountRuntimeResult {
        guard isConfigured else { return unavailableResult() }
        guard !isBusy else { return requestInProgressResult() }
        state = .working("Asking the backend to delete this account and revoke its sessions.", accountID: savedAccountID)
        do {
            let client = try requireSignedInClient()
            try await client.deleteAccount()
            vault?.clear()
            clearSavedAccount()
            state = .signedOut(accountID: nil)
            return AccountRuntimeResult(message: "Backend account deleted. Local season data is unchanged.", restoredSeason: nil)
        } catch let error as AccountAPIError where error.code == "ACCOUNT_DELETED" {
            vault?.clear()
            clearSavedAccount()
            state = .signedOut(accountID: nil)
            return AccountRuntimeResult(message: "Backend already reports this account as deleted.", restoredSeason: nil)
        } catch {
            return fail(error, fallback: "Backend account deletion failed.")
        }
    }

    private var savedAccountID: String? {
        defaults.string(forKey: Self.accountIDKey)
    }

    private func configuredClient() throws -> AccountHTTPBackendClient {
        guard let baseURL else {
            throw AccountAPIError(status: 503,
                                  code: "BACKEND_UNCONFIGURED",
                                  message: "No account backend URL is configured.",
                                  requestID: "client")
        }
        if let client {
            return client
        }
        let next = AccountHTTPBackendClient(transport: AccountHTTPBackendTransport(baseURL: baseURL, loader: loader))
        client = next
        return next
    }

    private func requireSignedInClient() throws -> AccountHTTPBackendClient {
        let client = try configuredClient()
        guard client.session != nil else {
            throw AccountAPIError(status: 401,
                                  code: "CLIENT_SIGNED_OUT",
                                  message: "Sign in to your account before running this action.",
                                  requestID: "client")
        }
        return client
    }

    /// Fetches the account season, treating an absent season as a clean nil so a
    /// freshly created account on a new device signs in without surfacing an error.
    private func fetchSeasonIfPresent(_ client: AccountHTTPBackendClient) async throws -> AccountSeasonDocument? {
        do {
            return try await client.season()
        } catch let error as AccountAPIError where error.code == "SEASON_MISSING" || error.status == 404 {
            return nil
        }
    }

    private func clearSavedAccount() {
        defaults.removeObject(forKey: Self.accountIDKey)
        defaults.removeObject(forKey: Self.handleKey)
    }

    private func validateOwner(_ document: AccountSeasonDocument, accountID: String) throws {
        guard document.accountID == accountID else {
            throw AccountAPIError(status: 422, code: "SEASON_ACCOUNT_MISMATCH",
                                  message: "The season does not belong to this account. Local records were not changed.",
                                  requestID: "client")
        }
    }

    private func deviceID() -> String {
        if let existing = defaults.string(forKey: Self.deviceIDKey) {
            return existing
        }
        let next = "device-\(UUID().uuidString.lowercased())"
        defaults.set(next, forKey: Self.deviceIDKey)
        return next
    }

    private func requestInProgressResult() -> AccountRuntimeResult {
        AccountRuntimeResult(message: "An account request is already running. Wait for it to finish before trying another action.",
                             restoredSeason: nil)
    }

    private func unavailableResult() -> AccountRuntimeResult {
        state = .unconfigured
        return AccountRuntimeResult(message: AccountRuntimeState.unconfigured.detail, restoredSeason: nil)
    }

    private func fail(_ error: Error, fallback: String) -> AccountRuntimeResult {
        let message: String
        if let apiError = error as? AccountAPIError {
            message = "\(fallback) \(apiError.code): \(apiError.message)"
        } else {
            message = fallback
        }
        state = .failed(message, accountID: savedAccountID)
        return AccountRuntimeResult(message: message, restoredSeason: nil)
    }

    private func shortID(_ id: String) -> String {
        String(id.prefix(12))
    }
}
