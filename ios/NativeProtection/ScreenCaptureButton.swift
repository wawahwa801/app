import CoreMedia
import ScreenCaptureKit
import SwiftUI

@available(iOS 27.0, *)
struct ScreenCaptureButton: View {
    @StateObject private var capture = ScreenCapture()

    var body: some View {
        if capture.isRunning {
            Button("Stop watching my screen") { capture.stop() }
        } else {
            Button("Start watching my screen") { capture.presentPicker() }
                .disabled(capture.isStarting)
        }
        if let message = capture.message {
            Text(message).font(.footnote).foregroundStyle(.secondary)
        }
    }
}

@available(iOS 27.0, *)
@MainActor
private final class ScreenCapture: NSObject, ObservableObject, SCContentSharingPickerObserver, SCStreamDelegate {
    @Published private(set) var isStarting = false
    @Published private(set) var isRunning = false
    @Published private(set) var message: String?

    private let picker = SCContentSharingPicker.shared
    private var stream: SCStream?
    private var output: ScreenCaptureOutput?

    func presentPicker() {
        guard picker.isAvailable else {
            message = "Screen capture is unavailable on this device."
            return
        }
        message = nil
        isStarting = true
        picker.add(self)
        picker.isActive = true
        picker.present()
    }

    private func finishPicking() {
        picker.remove(self)
        picker.isActive = false
        isStarting = false
    }

    private func start(with filter: SCContentFilter) async {
        let stream = SCStream(filter: filter, configuration: SCStreamConfiguration(), delegate: self)
        let output = ScreenCaptureOutput()
        self.stream = stream
        self.output = output
        do {
            try stream.addStreamOutput(output, type: .screen, sampleHandlerQueue: output.queue)
            try await stream.startCapture()
            guard self.stream === stream else { return }
            isRunning = true
        } catch {
            guard self.stream === stream else { return }
            endStream(message: error.localizedDescription)
        }
        isStarting = false
    }

    func stop() {
        guard let stream else { return }
        Task {
            do {
                try await stream.stopCapture()
                guard self.stream === stream else { return }
                endStream(message: nil)
            } catch {
                if self.stream === stream { message = error.localizedDescription }
            }
        }
    }

    private func endStream(message: String?) {
        output?.finish()
        picker.isActive = false
        stream = nil
        output = nil
        isRunning = false
        isStarting = false
        self.message = message
    }

    nonisolated func contentSharingPicker(_ picker: SCContentSharingPicker, didCancelFor stream: SCStream?) {
        Task { @MainActor in finishPicking() }
    }

    nonisolated func contentSharingPicker(_ picker: SCContentSharingPicker, didUpdateWith filter: SCContentFilter, for stream: SCStream?) {
        Task { @MainActor in
            guard isStarting, self.stream == nil else { return }
            picker.remove(self)
            // Keep the picker active so iOS can manage the running stream from its capture indicator.
            await start(with: filter)
        }
    }

    nonisolated func contentSharingPickerStartDidFailWithError(_ error: Error) {
        Task { @MainActor in
            finishPicking()
            message = error.localizedDescription
        }
    }

    nonisolated func stream(_ stream: SCStream, didStopWithError error: Error) {
        Task { @MainActor in
            guard self.stream === stream else { return }
            endStream(message: "Screen monitoring stopped. Start it again to resume protection.")
        }
    }
}

@available(iOS 27.0, *)
private final class ScreenCaptureOutput: NSObject, SCStreamOutput {
    let queue = DispatchQueue(label: "speedbump.screen-capture")
    private let monitor = ScreenMonitor()
    private var stopped = false

    override init() {
        super.init()
        queue.async { self.monitor.reset() }
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, !stopped else { return }
        monitor.process(sampleBuffer)
    }

    func finish() {
        queue.async {
            self.stopped = true
            self.monitor.reset()
        }
    }
}
