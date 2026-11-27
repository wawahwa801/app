import CoreGraphics
import CoreVideo
import Foundation
import Vision

/// Recognises on-screen text. Broadcast extensions are killed above about 50 MB, so this feeds
/// Vision a small grayscale image and keeps nothing between frames.
enum FrameReader {
    static let targetHeight = 1000

    static func grayscaleImage(bytes: UnsafeRawPointer, width: Int, height: Int, bytesPerRow: Int) -> CGImage? {
        let step = max(1, height / targetHeight)
        let outWidth = width / step
        let outHeight = height / step
        guard outWidth > 0, outHeight > 0 else { return nil }
        var pixels = [UInt8](repeating: 0, count: outWidth * outHeight)
        let source = bytes.assumingMemoryBound(to: UInt8.self)
        for row in 0..<outHeight {
            let line = source + row * step * bytesPerRow
            for column in 0..<outWidth {
                pixels[row * outWidth + column] = line[column * step]
            }
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(
            width: outWidth,
            height: outHeight,
            bitsPerComponent: 8,
            bitsPerPixel: 8,
            bytesPerRow: outWidth,
            space: CGColorSpaceCreateDeviceGray(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }

    static func recognizeText(in frame: CVPixelBuffer) throws -> [TextBox] {
        // ReplayKit typically supplies a grayscale luma plane. ScreenCaptureKit may supply BGRA.
        guard CVPixelBufferIsPlanar(frame) else {
            return try recognizeText(using: VNImageRequestHandler(cvPixelBuffer: frame, options: [:]))
        }
        guard CVPixelBufferLockBaseAddress(frame, .readOnly) == kCVReturnSuccess else { return [] }
        defer { CVPixelBufferUnlockBaseAddress(frame, .readOnly) }
        guard let luma = CVPixelBufferGetBaseAddressOfPlane(frame, 0),
              let image = grayscaleImage(
                bytes: luma,
                width: CVPixelBufferGetWidthOfPlane(frame, 0),
                height: CVPixelBufferGetHeightOfPlane(frame, 0),
                bytesPerRow: CVPixelBufferGetBytesPerRowOfPlane(frame, 0)
              ) else { return [] }
        return try recognizeText(in: image)
    }

    static func recognizeText(in image: CGImage) throws -> [TextBox] {
        try recognizeText(using: VNImageRequestHandler(cgImage: image, options: [:]))
    }

    private static func recognizeText(using handler: VNImageRequestHandler) throws -> [TextBox] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .fast
        request.usesLanguageCorrection = false
        request.recognitionLanguages = ["en-US"]
        try handler.perform([request])
        return (request.results ?? []).compactMap { observation in
            guard let text = observation.topCandidates(1).first?.string else { return nil }
            // Vision's origin is at the bottom left.
            return TextBox(text: text, x: observation.boundingBox.minX, y: 1 - observation.boundingBox.maxY)
        }
    }
}
