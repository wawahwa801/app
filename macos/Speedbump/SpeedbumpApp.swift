import AppKit
import SafariServices
import SwiftUI

@main
struct SpeedbumpApp: App {
    var body: some Scene {
        Window("Tendere", id: "setup") {
            BrowserSetupView()
        }
        .windowResizability(.contentSize)
    }
}

private struct BrowserSetupView: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var safariSettingsFailed = false
    @State private var copiedChromePath = false

    private var chromeExtensionFolder: URL? {
        Bundle.main.url(forResource: "WebExtension", withExtension: nil)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                SpeedbumpHeading("Tendere")
                Text("Put a one-minute wait or an AIME-style math problem in front of Instagram Reels and YouTube Shorts.")
                    .foregroundStyle(.secondary)

                browserCard("Safari", icon: "safari") {
                    Text("Enable Tendere in Safari’s Extensions settings, then allow it on instagram.com and youtube.com.")
                    Button("Open Safari Extensions", action: openSafariSettings)
                        .buttonStyle(.borderedProminent)
                    if safariSettingsFailed {
                        Text("Open Safari and choose Settings → Extensions to finish setup.")
                            .foregroundStyle(.secondary)
                    }
                }

                browserCard("Google Chrome", icon: "globe") {
                    Text("Enter `chrome://extensions` in Chrome. Turn on Developer mode and select Load unpacked. Press Shift-Command-G and paste the folder path below.")
                    if let folder = chromeExtensionFolder {
                        Button(copiedChromePath ? "Folder Path Copied" : "Copy Extension Folder Path") {
                            let pasteboard = NSPasteboard.general
                            pasteboard.clearContents()
                            copiedChromePath = pasteboard.setString(folder.path, forType: .string)
                        }
                        .buttonStyle(.borderedProminent)
                    } else {
                        Text("The Chrome extension folder is missing from this build.")
                            .foregroundStyle(.secondary)
                    }
                }

                Text("Open Tendere in either browser’s toolbar to change settings or view Statistics for that browser.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(24)
        }
        .frame(width: 500, height: 515)
        .background { SpeedbumpBackdrop() }
        .tint(SpeedbumpPalette.orange(scheme))
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: safariSettingsFailed)
    }

    private func browserCard<Content: View>(_ title: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Label(title, systemImage: icon)
                .font(.headline)
                .foregroundStyle(SpeedbumpPalette.teal(scheme))
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SpeedbumpGlass())
    }

    private func openSafariSettings() {
        guard let id = Bundle.main.object(forInfoDictionaryKey: "SpeedbumpSafariExtensionID") as? String else {
            safariSettingsFailed = true
            return
        }
        safariSettingsFailed = false
        SFSafariApplication.showPreferencesForExtension(withIdentifier: id) { error in
            if error != nil {
                DispatchQueue.main.async {
                    safariSettingsFailed = true
                }
            }
        }
    }
}
