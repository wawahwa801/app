import ReplayKit
import SwiftUI
import UserNotifications

@main
struct SpeedbumpApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var router = WallRouter.shared
    @Environment(\.colorScheme) private var scheme
    #if NATIVE_PROTECTION
    @Environment(\.scenePhase) private var scenePhase
    #endif

    var body: some Scene {
        WindowGroup {
            TabView {
                SetupView()
                    .tabItem { Label("Settings", systemImage: "slider.horizontal.3") }
                StatisticsView()
                    .tabItem { Label("Statistics", systemImage: "chart.bar") }
            }
                .tint(SpeedbumpPalette.orange(scheme))
                .fullScreenCover(item: $router.destination) { destination in
                    switch destination {
                    case .gate: GateView()
                    case .wall(let site): WallView(site: site)
                    #if NATIVE_PROTECTION
                    case .shield(let site): WallView(site: site, fromNativeShield: true)
                    #endif
                    }
                }
                #if NATIVE_PROTECTION
                .onAppear(perform: openRequestedWall)
                .onChange(of: scenePhase) { phase in
                    if phase == .active { openRequestedWall() }
                }
                #endif
                .onOpenURL { url in
                    // speedbump://gate or speedbump://wall?site=instagram
                    if url.host == "gate" {
                        router.destination = .gate
                    } else {
                        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
                        router.destination = items?.first { $0.name == "site" }?.value
                            .flatMap(Site.init(rawValue:))
                            .map(Destination.wall)
                    }
                }
        }
    }

    #if NATIVE_PROTECTION
    private func openRequestedWall() {
        let protection = NativeProtection()
        if let site = protection.takeRequestedWall() ?? protection.activeShieldSite() {
            router.destination = .shield(site)
        }
    }
    #endif
}

enum Destination: Identifiable {
    case gate
    case wall(Site)
    #if NATIVE_PROTECTION
    case shield(Site)
    #endif

    var id: String {
        switch self {
        case .gate: return "gate"
        case .wall(let site): return site.rawValue
        #if NATIVE_PROTECTION
        case .shield(let site): return "shield-\(site.rawValue)"
        #endif
        }
    }
}

final class WallRouter: ObservableObject {
    static let shared = WallRouter()
    @Published var destination: Destination?
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let name = response.notification.request.content.userInfo["site"] as? String
        DispatchQueue.main.async {
            WallRouter.shared.destination = name.flatMap(Site.init(rawValue:)).map(Destination.wall)
        }
        completionHandler()
    }
}

struct SetupView: View {
    private let store = SharedStore()
    @State private var mode = SharedStore().mode
    @State private var unlockMinutes = SharedStore().unlockMinutes
    @State private var notificationsAllowed = false
    @State private var instagram = SharedStore().isEnabled(.instagram)
    @State private var youtube = SharedStore().isEnabled(.youtube)

    var body: some View {
        NavigationStack {
            List {
                SpeedbumpHeading("Tendere")
                    .listRowBackground(Color.clear)
                #if NATIVE_PROTECTION
                NativeProtectionSection()
                #else
                Section("Put a wall in front of Instagram") {
                    Text("1. Open Shortcuts, tap Automation, then +")
                    Text("2. Choose App, select Instagram, and leave Is Opened on")
                    Text("3. Choose Run Immediately, and turn off Notify When Run")
                    Text("4. Tap New Blank Automation, and add Check Instagram with Tendere")
                    Text("Needs iOS 26 or later. Turn on Tendere for Safari too, so Messages can open there with Reels walled.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                #endif
                Section("Screen monitoring") {
                    if !notificationsAllowed {
                        Button("Allow fallback alerts") { requestNotifications() }
                    }
                    #if NATIVE_PROTECTION
                    if #available(iOS 27.0, *) {
                        ScreenCaptureButton()
                    } else {
                        BroadcastButton()
                    }
                    #else
                    BroadcastButton()
                    #endif
                    Text("Tendere reads the screen on your phone. It never saves or uploads frames. If monitoring stops after locking your phone, start it again. To receive fallback alerts during monitoring, enable Screen Sharing under Settings, Notifications.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if let last = store.lastFrameAt {
                        Text("Last checked your screen \(last.formatted(.relative(presentation: .named)))")
                            .font(.footnote)
                    }
                }
                Section("Sections") {
                    Toggle(Site.instagram.sectionName, isOn: $instagram)
                        .onChange(of: instagram) { setEnabled(.instagram, $0) }
                    Toggle(Site.youtube.sectionName, isOn: $youtube)
                        .onChange(of: youtube) { setEnabled(.youtube, $0) }
                }
                Section("To get past the wall") {
                    Picker("Friction", selection: $mode) {
                        Text("Wait one minute").tag(FrictionMode.wait)
                        Text("Solve an AIME-style problem").tag(FrictionMode.aime)
                    }
                    .onChange(of: mode) { store.mode = $0 }
                    Picker("Stay open for", selection: $unlockMinutes) {
                        ForEach([1, 5, 15], id: \.self) { Text("\($0) min").tag($0) }
                    }
                    .onChange(of: unlockMinutes) { store.unlockMinutes = $0 }
                }
                Section("Instagram counts") {
                    Link("Open Instagram", destination: Site.instagram.appURL)
                    Text("In Instagram, open your profile menu, search for Like and share counts, then switch on Hide like & share counts.")
                    Text("Instagram manages that setting. Tendere’s additional count filters, including followers and views, are available in the Safari extension.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Safari extension") {
                    Text("To use Tendere on instagram.com and youtube.com, enable it under Settings, Apps, Safari, Extensions.")
                }
            }
            .scrollContentBackground(.hidden)
            .background { SpeedbumpBackdrop() }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .task { await refreshNotifications() }
        }
    }

    private func setEnabled(_ site: Site, _ enabled: Bool) {
        store.setEnabled(site, enabled)
        #if NATIVE_PROTECTION
        if !enabled { NativeProtection().clear(site) }
        #endif
    }

    private func requestNotifications() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in
            Task { await refreshNotifications() }
        }
    }

    @MainActor
    private func refreshNotifications() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notificationsAllowed = settings.authorizationStatus == .authorized
    }
}

private struct StatisticsView: View {
    @Environment(\.colorScheme) private var scheme
    private let store = SharedStore()

    var body: some View {
        NavigationStack {
            ScrollView {
                TimelineView(.periodic(from: .now, by: 2)) { _ in
                    VStack(alignment: .leading, spacing: 16) {
                        SpeedbumpHeading("Statistics")
                        metric("Clicks prevented", value: store.clicksPrevented, color: SpeedbumpPalette.orange(scheme))
                        metric("Problems solved", value: store.problemsSolved, color: SpeedbumpPalette.teal(scheme))
                        Text("Each time Tendere interrupts an opening counts as one click prevented. Safari has its own totals in the extension.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(24)
                }
            }
            .background { SpeedbumpBackdrop() }
            .navigationTitle("Statistics")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func metric(_ title: String, value: Int, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value.formatted()).font(.system(.largeTitle, weight: .light))
                .monospacedDigit()
                .foregroundStyle(color)
            Text(title).font(.headline)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SpeedbumpGlass())
        .accessibilityElement(children: .combine)
    }
}

/// Apple only lets a broadcast start from its own system picker, which offers no public way to
/// set a label or to be triggered. So the visible button presses the picker's internal one.
struct BroadcastButton: View {
    @State private var picker = BroadcastPicker()
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button("Start watching my screen") {
                failed = !picker.start()
            }
            .background(PickerHost(picker: picker).frame(width: 1, height: 1).opacity(0.01))
            if failed {
                Text("Couldn't open the broadcast picker. In Control Center, press and hold Screen Recording, then choose Tendere.")
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
    }
}

final class BroadcastPicker {
    let view: RPSystemBroadcastPickerView = {
        let picker = RPSystemBroadcastPickerView(frame: CGRect(x: 0, y: 0, width: 44, height: 44))
        picker.preferredExtension = Bundle.main.object(forInfoDictionaryKey: "SpeedbumpBroadcastExtension") as? String
        picker.showsMicrophoneButton = false
        return picker
    }()

    func start() -> Bool {
        guard let button = Self.findButton(in: view) else { return false }
        button.sendActions(for: .touchUpInside)
        return true
    }

    private static func findButton(in view: UIView) -> UIButton? {
        if let button = view as? UIButton { return button }
        for subview in view.subviews {
            if let button = findButton(in: subview) { return button }
        }
        return nil
    }
}

private struct PickerHost: UIViewRepresentable {
    let picker: BroadcastPicker
    func makeUIView(context: Context) -> RPSystemBroadcastPickerView { picker.view }
    func updateUIView(_ uiView: RPSystemBroadcastPickerView, context: Context) {}
}
