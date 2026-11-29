import AVFoundation
import Speech

@MainActor
final class MicrophoneCapture {
    private let engine = AVAudioEngine()
    private let session = AVAudioSession.sharedInstance()
    private let continuation: AsyncThrowingStream<AnalyzerInput, Error>.Continuation
    let inputs: AsyncThrowingStream<AnalyzerInput, Error>
    private var tapInstalled = false
    private var isActive = false

    init(format: AVAudioFormat) throws {
        (inputs, continuation) = AsyncThrowingStream.makeStream(bufferingPolicy: .bufferingOldest(64))
        do {
            try session.setCategory(.record, mode: .measurement)
            try session.setActive(true)
            isActive = true
            let node = engine.inputNode
            try Self.installTap(on: node, targetFormat: format, continuation: continuation)
            tapInstalled = true
            engine.prepare()
            try engine.start()
        } catch {
            stop()
            throw error
        }
    }

    func stop() {
        if tapInstalled {
            engine.inputNode.removeTap(onBus: 0)
            tapInstalled = false
        }
        engine.stop()
        continuation.finish()
        if isActive {
            isActive = false
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    private nonisolated static func installTap(
        on node: AVAudioInputNode,
        targetFormat: AVAudioFormat,
        continuation: AsyncThrowingStream<AnalyzerInput, Error>.Continuation
    ) throws {
        let inputFormat = node.outputFormat(forBus: 0)
        guard inputFormat.sampleRate > 0, inputFormat.channelCount > 0,
              let converter = AVAudioConverter(from: inputFormat, to: targetFormat) else {
            throw CaptureError.invalidFormat
        }

        // The tap owns the converter. The analyzer receives a fresh PCM buffer for each input.
        converter.primeMethod = .none
        node.installTap(onBus: 0, bufferSize: 2_048, format: inputFormat) { buffer, _ in
            guard buffer.frameLength > 0 else { return }
            let frameCount = ceil(Double(buffer.frameLength) * targetFormat.sampleRate / inputFormat.sampleRate)
            guard let output = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: AVAudioFrameCount(frameCount)) else {
                continuation.finish(throwing: CaptureError.invalidFormat)
                return
            }

            var consumedInput = false
            var conversionError: NSError?
            let status = converter.convert(to: output, error: &conversionError) { _, inputStatus in
                if consumedInput {
                    inputStatus.pointee = .noDataNow
                    return nil
                }
                consumedInput = true
                inputStatus.pointee = .haveData
                return buffer
            }

            guard status != .error else {
                continuation.finish(throwing: conversionError ?? CaptureError.invalidFormat)
                return
            }
            guard output.frameLength > 0 else { return }
            if case .dropped = continuation.yield(AnalyzerInput(buffer: output)) {
                continuation.finish(throwing: CaptureError.inputOverrun)
            }
        }
    }

    private enum CaptureError: Error { case invalidFormat, inputOverrun }
}
