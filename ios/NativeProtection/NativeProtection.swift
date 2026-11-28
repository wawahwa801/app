import FamilyControls
import Foundation
import ManagedSettings

/// Each site gets its own store so releasing Instagram leaves YouTube's shield alone.
struct NativeProtection {
    private let shared = SharedStore()
    private let settings = SharedStore.appGroupDefaults

    static var isAuthorized: Bool {
        if #available(iOS 26.5, *) {
            let status = AuthorizationCenter.shared.authorizationStatus
            return status == .approved || status == .approvedWithDataAccess
        }
        return false
    }

    var isEnabled: Bool {
        get { settings?.bool(forKey: "nativeProtectionEnabled") == true }
        nonmutating set {
            settings?.set(newValue, forKey: "nativeProtectionEnabled")
            if !newValue {
                clearAll()
                settings?.removeObject(forKey: "nativeRequestedWall")
            }
        }
    }

    func token(for site: Site) -> ApplicationToken? {
        guard let data = settings?.data(forKey: "nativeToken_\(site.rawValue)") else { return nil }
        return try? JSONDecoder().decode(ApplicationToken.self, from: data)
    }

    func setToken(_ token: ApplicationToken?, for site: Site) {
        settings?.set(token.flatMap { try? JSONEncoder().encode($0) }, forKey: "nativeToken_\(site.rawValue)")
        clear(site)
    }

    func isConfigured(for site: Site) -> Bool {
        isEnabled && Self.isAuthorized && token(for: site) != nil
    }

    func isReturning(to site: Site) -> Bool {
        Date().timeIntervalSince1970 < (settings?.double(forKey: "nativeReturnUntil_\(site.rawValue)") ?? 0)
    }

    func shield(_ site: Site) -> Bool {
        guard isEnabled, Self.isAuthorized, !shared.isAllowed(site), !isReturning(to: site),
              let token = token(for: site) else { return false }
        let store = shieldStore(for: site)
        if store.shield.applications != [token] {
            store.shield.applications = [token]
            // The owner can disable protection or unlock while the extension is applying it.
            if !isEnabled || shared.isAllowed(site) || isReturning(to: site) || self.token(for: site) != token {
                store.shield.applications = nil
                return false
            }
            shared.recordShield()
        }
        return true
    }

    func clear(_ site: Site) {
        shieldStore(for: site).shield.applications = nil
    }

    func leave(_ site: Site) {
        // Give the app switch or inbox deep link time to move off the triggering screen.
        settings?.set(Date().timeIntervalSince1970 + 6, forKey: "nativeReturnUntil_\(site.rawValue)")
        clear(site)
    }

    func clearAll() {
        for site in Site.allCases { clear(site) }
    }

    func shieldedSite(for token: ApplicationToken) -> Site? {
        Site.allCases.first {
            shieldStore(for: $0).shield.applications?.contains(token) == true || self.token(for: $0) == token
        }
    }

    func activeShieldSite() -> Site? {
        Site.allCases.first {
            isConfigured(for: $0) && !shared.isAllowed($0) && shieldStore(for: $0).shield.applications?.isEmpty == false
        }
    }

    func requestWall(for site: Site) {
        settings?.set(site.rawValue, forKey: "nativeRequestedWall")
    }

    func takeRequestedWall() -> Site? {
        guard let value = settings?.string(forKey: "nativeRequestedWall") else { return nil }
        settings?.removeObject(forKey: "nativeRequestedWall")
        guard let site = Site(rawValue: value), isConfigured(for: site), !shared.isAllowed(site) else { return nil }
        return site
    }

    private func shieldStore(for site: Site) -> ManagedSettingsStore {
        ManagedSettingsStore(named: .init("speedbump.\(site.rawValue)"))
    }
}
