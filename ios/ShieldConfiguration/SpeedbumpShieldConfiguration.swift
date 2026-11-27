import ManagedSettings
import ManagedSettingsUI
import UIKit

final class SpeedbumpShieldConfiguration: ShieldConfigurationDataSource {
    override func configuration(shielding application: Application) -> ShieldConfiguration {
        ShieldConfiguration(
            backgroundBlurStyle: .systemMaterial,
            icon: UIImage(systemName: "pause.circle.fill"),
            title: .init(text: "Speedbump", color: .label),
            subtitle: .init(text: "Take a pause before watching short videos.", color: .secondaryLabel),
            primaryButtonLabel: .init(text: "Open Speedbump", color: .white),
            primaryButtonBackgroundColor: .systemIndigo,
            secondaryButtonLabel: .init(text: "Leave app", color: .label)
        )
    }
}
