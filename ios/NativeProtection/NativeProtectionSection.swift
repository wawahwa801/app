import FamilyControls
import ManagedSettings
import SwiftUI

struct NativeProtectionSection: View {
    @ObservedObject private var authorization = AuthorizationCenter.shared
    @State private var enabled = NativeProtection().isEnabled
    @State private var selection = FamilyActivitySelection()
    @State private var selecting: Site?
    @State private var showingPicker = false
    @State private var changingAuthorization = false
    @State private var error: String?
    @State private var instagramToken = NativeProtection().token(for: .instagram)
    @State private var youtubeToken = NativeProtection().token(for: .youtube)

    private let protection = NativeProtection()

    var body: some View {
        Section("Block in the native apps") {
            if #available(iOS 26.5, *) {
                if authorization.authorizationStatus == .approved || authorization.authorizationStatus == .approvedWithDataAccess {
                    appPickerRow(.instagram, name: "Instagram", token: instagramToken)
                    appPickerRow(.youtube, name: "YouTube", token: youtubeToken)
                    Toggle("Screen Time shields", isOn: $enabled)
                        .onChange(of: enabled) { protection.isEnabled = $0 }
                    Text("Start screen monitoring below. When Speedbump detects Reels or Shorts, iOS covers that app until you choose how to leave the shield.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    Button("Allow Screen Time access") {
                        changingAuthorization = true
                        Task {
                            defer { changingAuthorization = false }
                            do {
                                try await authorization.requestAuthorization(for: .individual)
                                error = nil
                            } catch {
                                self.error = error.localizedDescription
                            }
                        }
                    }
                    .disabled(changingAuthorization)
                    Text("Screen Time lets Speedbump show a shield when it detects Reels or Shorts.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("Opening the Speedbump challenge from a Screen Time shield requires iOS 26.5 or later.")
            }
            if let error {
                Text(error).font(.footnote).foregroundStyle(.red)
            }
        }
        .familyActivityPicker(
            headerText: selecting == .instagram ? "Select only Instagram under Social." : "Select only YouTube.",
            footerText: "Expand a category to select an individual app.",
            isPresented: $showingPicker,
            selection: $selection
        )
        .onChange(of: showingPicker) { isPresented in
            if !isPresented { saveSelection() }
        }
    }

    private func appPickerRow(_ site: Site, name: String, token: ApplicationToken?) -> some View {
        Button {
            selecting = site
            selection = FamilyActivitySelection()
            if let token { selection.applicationTokens = [token] }
            error = nil
            showingPicker = true
        } label: {
            HStack {
                Text("Choose \(name)")
                Spacer()
                if let token {
                    Label(token).labelStyle(.titleAndIcon).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func saveSelection() {
        guard let site = selecting else { return }
        defer { selecting = nil }
        guard selection.categoryTokens.isEmpty, selection.webDomainTokens.isEmpty,
              selection.applicationTokens.count <= 1 else {
            error = "Select one app without a category or website."
            return
        }
        let token = selection.applicationTokens.first
        let otherToken = site == .instagram ? youtubeToken : instagramToken
        guard token == nil || token != otherToken else {
            error = "Choose a different app for each short-video feed."
            return
        }
        guard token != protection.token(for: site) else { return }
        protection.setToken(token, for: site)
        if site == .instagram {
            instagramToken = token
        } else {
            youtubeToken = token
        }
        if token != nil, !enabled { enabled = true }
    }
}
