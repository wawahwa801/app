import CoreMedia
import ReplayKit

final class SampleHandler: RPBroadcastSampleHandler {
    private let monitor = ScreenMonitor()

    override func broadcastStarted(withSetupInfo setupInfo: [String: NSObject]?) {
        monitor.reset()
    }

    override func broadcastPaused() {
        monitor.reset()
    }

    override func broadcastFinished() {
        monitor.reset()
    }

    override func processSampleBuffer(_ sampleBuffer: CMSampleBuffer, with sampleBufferType: RPSampleBufferType) {
        if sampleBufferType == .video { monitor.process(sampleBuffer) }
    }
}
