import Combine
import SwiftUI

struct AimeProblem: Decodable, Identifiable {
    let id: Int
    let text: String
    let answer: Int

    static let all: [AimeProblem] = {
        guard let url = Bundle.main.url(forResource: "aime-problems", withExtension: "json"),
              let data = try? Data(contentsOf: url)
        else { return [] }
        return (try? JSONDecoder().decode([AimeProblem].self, from: data)) ?? []
    }()
}

struct WallView: View {
    let site: Site
    var title: String?
    var onBack: (() -> Void)?
    #if NATIVE_PROTECTION
    var fromNativeShield = false
    @State private var inboxFailed = false
    #endif
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var scheme
    @State private var completed = false
    private let store = SharedStore()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                WallHeader(section: title ?? site.sectionName)
                switch store.mode {
                case .wait: WaitWall { unlock(solved: false) }
                case .aime: AimeWall { unlock(solved: true) }
                }
                Button {
                    goBack()
                } label: {
                    Text("Go back").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                #if NATIVE_PROTECTION
                if fromNativeShield && site == .instagram {
                    Button("Open Instagram inbox") { openInbox() }
                    if inboxFailed {
                        Text("Couldn’t open the inbox. Go back, then open Instagram and tap Messages.")
                            .foregroundStyle(.red)
                    }
                }
                #endif
                Text("Opens for \(store.unlockMinutes) min once you get through.")
                    .font(.footnote)
            }
            .padding(24)
            .modifier(SpeedbumpGlass())
            .padding(18)
        }
        .background { SpeedbumpBackdrop() }
        .tint(SpeedbumpPalette.orange(scheme))
        .interactiveDismissDisabled()
    }

    private func goBack() {
        #if NATIVE_PROTECTION
        if fromNativeShield { NativeProtection().leave(site) }
        #endif
        if let onBack { onBack() } else { dismiss() }
    }

    #if NATIVE_PROTECTION
    private func openInbox() {
        NativeProtection().leave(.instagram)
        openURL(URL(string: "instagram://direct-inbox")!) { opened in
            if opened { dismiss() } else { inboxFailed = true }
        }
    }
    #endif

    private func unlock(solved: Bool) {
        guard !completed else { return }
        completed = true
        if solved { store.recordProblemSolved() }
        store.unlock(site)
        #if NATIVE_PROTECTION
        NativeProtection().clear(site)
        #endif
        // The Shortcuts automation fires again here, finds the section unlocked, and does nothing.
        openURL(site.appURL)
        dismiss()
    }
}

/// Shown when Instagram opens with no unlock active.
struct GateView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showingWall = false
    @State private var safariFailed = false
    @State private var counted = false

    // An undocumented Safari link. It keeps instagram.com from reopening the Instagram app.
    private static let messagesURL = URL(string: "x-safari-https://www.instagram.com/direct/inbox/")!

    var body: some View {
        Group {
            if showingWall {
                WallView(site: .instagram, title: "Instagram", onBack: { showingWall = false })
            } else {
                gate
            }
        }
        .onAppear {
            guard !counted else { return }
            counted = true
            SharedStore().recordGate()
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: showingWall)
    }

    private var gate: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                WallHeader(section: "Instagram")
                Text("What are you here for?")
                Button {
                    openURL(Self.messagesURL) { opened in
                        if opened { dismiss() } else { safariFailed = true }
                    }
                } label: {
                    Text("Messages").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                Button {
                    showingWall = true
                } label: {
                    Text("Full Instagram").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                if safariFailed {
                    Text("Couldn't open Safari. Open instagram.com/direct/inbox there yourself.")
                        .foregroundStyle(.red)
                }
                Text("Messages opens in Safari, where Tendere walls Reels.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Button("Not now") { dismiss() }
                    .frame(maxWidth: .infinity)
            }
            .padding(24)
            .modifier(SpeedbumpGlass())
            .padding(18)
        }
        .background { SpeedbumpBackdrop() }
        .tint(SpeedbumpPalette.orange(scheme))
    }
}

private struct WallHeader: View {
    let section: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            SpeedbumpHeading("Tendere")
            Text(section)
                .font(.title2.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
        }
    }
}

private struct WaitWall: View {
    let onDone: () -> Void
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var scheme
    @State private var end = Date().addingTimeInterval(Double(Friction.waitSeconds))
    @State private var remaining = Friction.waitSeconds
    private let ticker = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()

    var body: some View {
        Text("Still want to go in? Stay on this screen for a minute.")
        Text("\(remaining)s")
            .font(.system(size: 64, weight: .light))
            .monospacedDigit()
            .foregroundStyle(SpeedbumpPalette.teal(scheme))
        ProgressView(value: Double(Friction.waitSeconds - remaining), total: Double(Friction.waitSeconds))
            .tint(SpeedbumpPalette.teal(scheme))
            .accessibilityLabel("Time waited")
        Button(action: onDone) {
            Text(remaining == 0 ? "Continue" : "Wait…").frame(maxWidth: .infinity)
        }
            .buttonStyle(.borderedProminent)
            .disabled(remaining > 0)
            .onReceive(ticker) { _ in
                guard scenePhase == .active else { return }
                remaining = max(0, Int(end.timeIntervalSinceNow.rounded(.up)))
            }
            .onChange(of: scenePhase) { _ in
                // Rebase on return as well, since the app may have been suspended for a full minute.
                end = Date().addingTimeInterval(Double(Friction.waitSeconds))
                remaining = Friction.waitSeconds
            }
    }
}

private struct AimeWall: View {
    let onDone: () -> Void
    @State private var problem = AimeProblem.all.randomElement()
    @State private var input = ""
    @State private var message: String?
    @State private var locked = 0
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Text("Solve this to go in. The answer is an integer from 000 to 999.")
        Text(problem?.text ?? "No problems found.")
        TextField("Answer", text: $input)
            .keyboardType(.numberPad)
            .textFieldStyle(.roundedBorder)
            .onChange(of: input) { value in
                input = String(value.filter(\.isNumber).prefix(3))
            }
        if let message {
            Text(message).foregroundStyle(.red)
        }
        Button {
            guard let problem else { return }
            if Friction.isCorrect(input, answer: problem.answer) {
                onDone()
            } else {
                input = ""
                message = "That's not it."
                locked = Friction.wrongAnswerLockSeconds
            }
        } label: {
            Text(locked > 0 ? "Try again in \(locked)s" : "Submit").frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .disabled(locked > 0 || input.isEmpty)
        Button("Different problem") {
            problem = AimeProblem.all.filter { $0.id != problem?.id }.randomElement()
            input = ""
            message = nil
            locked = Friction.wrongAnswerLockSeconds
        }
        .disabled(locked > 0)
        .onReceive(ticker) { _ in
            if locked > 0 { locked -= 1 }
        }
    }
}
