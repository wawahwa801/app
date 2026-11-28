import ManagedSettings
import ManagedSettingsUI
import UIKit

final class SpeedbumpShieldConfiguration: ShieldConfigurationDataSource {
    override func configuration(shielding application: Application) -> ShieldConfiguration {
        let title = UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 1, green: 0.68, blue: 0.50, alpha: 1)
                : UIColor(red: 0.61, green: 0.22, blue: 0.08, alpha: 1)
        }
        let symbol = UIImage(systemName: "pause.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 55, weight: .light))
        return ShieldConfiguration(
            backgroundBlurStyle: .systemChromeMaterial,
            backgroundColor: UIColor { traits in
                traits.userInterfaceStyle == .dark
                    ? UIColor(red: 0.14, green: 0.13, blue: 0.13, alpha: 0.82)
                    : UIColor(red: 0.92, green: 0.90, blue: 0.89, alpha: 0.82)
            },
            icon: symbol?.withTintColor(.systemTeal, renderingMode: .alwaysOriginal),
            title: .init(text: "Tendere", color: title),
            subtitle: .init(text: "Short videos are paused. Open Tendere to continue.", color: .secondaryLabel),
            primaryButtonLabel: .init(text: "Open Tendere", color: .white),
            primaryButtonBackgroundColor: UIColor(red: 0.61, green: 0.22, blue: 0.08, alpha: 1),
            secondaryButtonLabel: .init(text: "Leave app", color: .label)
        )
    }
}
