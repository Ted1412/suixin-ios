import AVFoundation
import SwiftUI

struct IdeaComposer: View {
    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var isEditing: Bool
    @State private var voice = VoiceRecorder()
    @State private var showSaveError = false
    @Binding var draft: String
    let placeholder: String
    var canSave = true
    var minimumHeight: CGFloat = 104
    let onSave: () throws -> Void

    private var isSaveEnabled: Bool {
        canSave && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && voice.phase != .recording && voice.phase != .finishing
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack(alignment: .topLeading) {
                TextEditor(text: $draft)
                    .font(.body)
                    .scrollContentBackground(.hidden)
                    .focused($isEditing)
                    .frame(minHeight: minimumHeight, maxHeight: max(220, minimumHeight))
                    .accessibilityLabel(placeholder)
                    .accessibilityIdentifier("idea-draft")

                if draft.isEmpty {
                    Text(placeholder)
                        .foregroundStyle(.secondary)
                        .padding(.leading, 5)
                        .padding(.top, 8)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }

            if !voice.preview.isEmpty {
                Text(voice.preview)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }

            if let status = voice.statusText {
                Text(status)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("voice-status")
            }

            HStack {
                Button(action: toggleVoice) {
                    switch voice.phase {
                    case .preparing: Label("取消", systemImage: "xmark")
                    case .recording: Label("停止", systemImage: "stop.fill")
                    case .idle, .finishing: Label("语音", systemImage: "mic")
                    }
                }
                .buttonStyle(.bordered)
                .tint(voice.phase == .recording ? .red : .primary)
                .disabled(voice.phase == .finishing)
                .accessibilityIdentifier("idea-voice")
                .accessibilityLabel(voice.phase == .preparing ? "取消语音准备" : voice.phase == .recording ? "停止语音" : "语音转文字")

                Spacer()

                Button("保存", action: save)
                    .buttonStyle(.borderedProminent)
                    .tint(Color(red: 0.06, green: 0.39, blue: 0.32))
                    .disabled(!isSaveEnabled)
                    .accessibilityIdentifier("idea-save")
            }
            .controlSize(.large)
        }
        .padding(15)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .alert("记录暂时无法保存", isPresented: $showSaveError) {
            Button("好", role: .cancel) {}
        } message: {
            Text("草稿还在，请稍后重试。")
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { voice.stop(interrupted: true) }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { notification in
            if notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt == AVAudioSession.InterruptionType.began.rawValue {
                voice.stop(interrupted: true)
            }
        }
        .onDisappear { voice.stop(interrupted: true) }
    }

    private func toggleVoice() {
        if voice.phase == .idle {
            isEditing = false
            voice.start { result in
                if !draft.isEmpty && !draft.hasSuffix("\n") { draft += "\n" }
                draft += result
            }
        } else {
            voice.stop()
        }
    }

    private func save() {
        guard isSaveEnabled else { return }
        if voice.phase == .preparing { voice.stop() }
        do {
            try onSave()
            isEditing = false
            voice.clearStatus()
        } catch {
            showSaveError = true
        }
    }
}
