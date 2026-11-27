import ManagedSettings

final class SpeedbumpShieldAction: ShieldActionDelegate {
    override func handle(
        action: ShieldAction,
        for application: ApplicationToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        let protection = NativeProtection()
        guard let site = protection.shieldedSite(for: application) else {
            completionHandler(.close)
            return
        }

        switch action {
        case .primaryButtonPressed:
            if #available(iOS 26.5, *) {
                protection.requestWall(for: site)
                completionHandler(.openParentalControlsApp)
            } else {
                protection.leave(site)
                completionHandler(.close)
            }
        case .secondaryButtonPressed:
            protection.leave(site)
            completionHandler(.close)
        default:
            completionHandler(.none)
        }
    }
}
