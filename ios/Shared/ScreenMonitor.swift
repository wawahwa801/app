import CoreMedia
import CoreVideo
import UserNotifications

/// Call from a serial capture queue. Recognition and policy state stay in memory.
final class ScreenMonitor {
    private static let sampleInterval: TimeInterval = 1.5
    private let store = SharedStore()
    private var policy = SessionPolicy()
    private var lastSampleAt: TimeInterval = 0

    func reset() {
        policy = SessionPolicy()
        store.removeStoredDetectionState()
        store.lastFrameAt = nil
        lastSampleAt = 0
        #if NATIVE_PROTECTION
        NativeProtection().clearAll()
        #endif
    }

    func process(_ sample: CMSampleBuffer) {
        let now = Date().timeIntervalSince1970
        guard now - lastSampleAt >= Self.sampleInterval,
              let frame = CMSampleBufferGetImageBuffer(sample) else { return }
        lastSampleAt = now

        autoreleasepool {
            guard let boxes = try? FrameReader.recognizeText(in: frame) else { return }
            store.lastFrameAt = Date()
            let store = self.store
            #if NATIVE_PROTECTION
            let protection = NativeProtection()
            #endif
            let site = policy.observe(ScreenClassifier.classify(boxes), now: now) { site in
                #if NATIVE_PROTECTION
                if protection.isReturning(to: site) { return true }
                #endif
                return store.isAllowed(site, now: Date(timeIntervalSince1970: now))
            }
            guard let site else { return }
            #if NATIVE_PROTECTION
            if protection.shield(site) { return }
            #endif
            nudge(site)
        }
    }

    private func nudge(_ site: Site) {
        let content = UNMutableNotificationContent()
        content.title = "You're in \(site.sectionName)"
        content.body = "Tap to go through your Speedbump."
        content.sound = .default
        content.userInfo = ["site": site.rawValue]
        let request = UNNotificationRequest(identifier: "speedbump-\(site.rawValue)", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}
