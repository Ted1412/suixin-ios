import AVFoundation
import Observation
import Speech

@MainActor
@Observable
final class VoiceRecorder {
    enum Phase { case idle, preparing, recording, finishing }

    private(set) var phase: Phase = .idle
    private(set) var preview = ""
    private var message: String?
    private var finalizedText = ""
    private var interrupted = false
    @ObservationIgnored private var recordingTask: Task<Void, Never>?
    @ObservationIgnored private var microphone: MicrophoneCapture?

    var statusText: String? {
        switch phase {
        case .idle: message
        case .preparing: "正在准备语音，可继续打字。"
        case .recording: "正在听，点「停止」结束。"
        case .finishing: "正在完成转写…"
        }
    }

    func start(onText: @escaping (String) -> Void) {
        guard phase == .idle else { return }
        phase = .preparing
        message = nil
        preview = ""
        finalizedText = ""
        interrupted = false
        recordingTask = Task { await record(onText: onText) }
    }

    func stop(interrupted: Bool = false) {
        switch phase {
        case .preparing:
            recordingTask?.cancel()
            resetSession()
        case .recording:
            self.interrupted = interrupted
            phase = .finishing
            microphone?.stop()
        case .idle, .finishing:
            break
        }
    }

    func clearStatus() {
        message = nil
    }

    private func record(onText: (String) -> Void) async {
        defer {
            // Cancelled preparation already released the editor, possibly for a new session.
            if !Task.isCancelled { resetSession() }
        }

        do {
            try Task.checkCancellation()
            let hasPermission = await AVAudioApplication.requestRecordPermission()
            try Task.checkCancellation()
            guard hasPermission else { throw VoiceError.permission }

            let locale = Locale(identifier: Locale.preferredLanguages.first ?? Locale.current.identifier)
            let transcriber = try await Transcriber.forLocale(locale)
            try Task.checkCancellation()
            let modules = [transcriber.module]
            try await prepareAssets(for: modules)
            try Task.checkCancellation()

            guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: modules) else {
                throw VoiceError.unavailable
            }
            try Task.checkCancellation()
            let analyzer = SpeechAnalyzer(modules: modules)
            try await analyzer.prepareToAnalyze(in: format)
            try Task.checkCancellation()

            let capture = try MicrophoneCapture(format: format)
            microphone = capture
            phase = .recording
            try await analyze(capture, with: analyzer, transcriber: transcriber)

            if finalizedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !interrupted {
                message = "没有听到可转写的内容，可以再试一次。"
            }
        } catch {
            guard !Task.isCancelled else { return }
            if !(error is CancellationError) {
                message = (error as? VoiceError)?.errorDescription ?? "语音暂时无法使用，可以继续打字或稍后重试。"
            }
        }

        let text = finalizedText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty { onText(text) }
        if interrupted { message = "语音已停止，可以继续编辑。" }
    }

    private func resetSession() {
        microphone?.stop()
        microphone = nil
        recordingTask = nil
        preview = ""
        phase = .idle
    }

    private func prepareAssets(for modules: [any SpeechModule]) async throws {
        let status = await AssetInventory.status(forModules: modules)
        try Task.checkCancellation()
        guard status != .unsupported else { throw VoiceError.unavailable }
        do {
            let request = try await AssetInventory.assetInstallationRequest(supporting: modules)
            try Task.checkCancellation()
            if let request {
                try await request.downloadAndInstall()
            }
        } catch {
            try Task.checkCancellation()
            throw VoiceError.modelDownload
        }
        guard await AssetInventory.status(forModules: modules) == .installed else {
            throw VoiceError.modelDownload
        }
    }

    private func analyze(_ capture: MicrophoneCapture, with analyzer: SpeechAnalyzer, transcriber: Transcriber) async throws {
        let results = Task {
            do {
                try await transcriber.consume { text, isFinal in
                    if isFinal {
                        finalizedText += text
                        preview = finalizedText
                    } else {
                        preview = finalizedText + text
                    }
                }
            } catch {
                capture.stop()
                throw error
            }
        }

        do {
            if let end = try await analyzer.analyzeSequence(capture.inputs) {
                try await analyzer.finalizeAndFinish(through: end)
                try await results.value
            } else {
                await analyzer.cancelAndFinishNow()
                results.cancel()
                _ = try? await results.value
            }
        } catch {
            capture.stop()
            await analyzer.cancelAndFinishNow()
            results.cancel()
            _ = try? await results.value
            throw error
        }
    }
}

private enum VoiceError: LocalizedError {
    case permission, unavailable, modelDownload

    var errorDescription: String? {
        switch self {
        case .permission: "可在系统设置中打开麦克风权限，也可以继续打字。"
        case .unavailable: "此设备或当前语言暂不支持语音转写，可以继续打字。"
        case .modelDownload: "语音模型尚未就绪。可以联网重试，或继续打字。"
        }
    }
}

@MainActor
private enum Transcriber {
    case speech(SpeechTranscriber)
    case dictation(DictationTranscriber)

    static func forLocale(_ locale: Locale) async throws -> Self {
        if SpeechTranscriber.isAvailable,
           let supported = await SpeechTranscriber.supportedLocale(equivalentTo: locale) {
            return .speech(SpeechTranscriber(locale: supported, preset: .progressiveTranscription))
        }
        if let supported = await DictationTranscriber.supportedLocale(equivalentTo: locale) {
            return .dictation(DictationTranscriber(locale: supported, preset: .progressiveShortDictation))
        }
        throw VoiceError.unavailable
    }

    var module: any SpeechModule {
        switch self {
        case .speech(let transcriber): transcriber
        case .dictation(let transcriber): transcriber
        }
    }

    func consume(_ update: (String, Bool) -> Void) async throws {
        switch self {
        case .speech(let transcriber):
            for try await result in transcriber.results {
                update(String(result.text.characters), result.isFinal)
            }
        case .dictation(let transcriber):
            for try await result in transcriber.results {
                update(String(result.text.characters), result.isFinal)
            }
        }
    }
}
