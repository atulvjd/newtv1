import SwiftUI

struct VoiceDiagnosticsView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var speech: SpeechController
    var compact = false
    private var stage: Int {
        if model.speechStarting { return 0 }
        if speech.isTranscribing { return 2 }
        if speech.isCapturing { return 1 }
        if model.pending != nil { return 4 }
        if model.busy {
            return model.activities.first?.detail.contains("Thinking") == true || model.activities.first?.detail.contains("Planning") == true ? 3 : 5
        }
        if model.error != nil { return 7 }
        return model.voiceCapturedAt == nil ? 0 : 6
    }
    private let labels = ["Ready", "Listening", "Transcribing", "Planning", "Review", "Executing", "Finished", "Needs attention"]
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: model.error != nil ? "exclamationmark.circle" : stage == 6 ? "checkmark.circle" : "waveform")
                    .foregroundStyle(model.error != nil ? Color.orange : WorkspaceTheme.accent)
                Text(model.speechStarting ? "Starting microphone" : labels[stage]).font(.system(size: compact ? 11 : 14, weight: .semibold))
                Spacer()
                if speech.isCapturing { ProgressView(value: Double(speech.level)).frame(width: 60).accessibilityLabel("Microphone level") }
            }
            if !compact {
                HStack(spacing: 4) {
                    ForEach(1..<7) { step in
                        Text(labels[step]).font(.system(size: 9)).foregroundStyle(stage == step ? WorkspaceTheme.text : WorkspaceTheme.secondary)
                            .padding(.horizontal, 7).padding(.vertical, 6)
                            .background(stage == step ? WorkspaceTheme.accent.opacity(0.18) : Color.white.opacity(0.035), in: Capsule())
                    }
                }
            }
            if let error = model.error {
                Text(error).font(.system(size: 11)).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
            } else if speech.isListening || model.speechStarting {
                Text(speech.status).font(.system(size: 11)).foregroundStyle(.secondary)
            } else if model.pending != nil {
                Text("Captured. Review the proposed action before it can run.").font(.system(size: 11)).foregroundStyle(.secondary)
            } else if model.busy, let activity = model.activities.first {
                Text(activity.detail).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(2)
            }
            if !compact, !speech.events.isEmpty {
                DisclosureGroup("Recent voice checks · \(speech.events.count)") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Last 12 requests in memory. Durations include transcription.").foregroundStyle(.secondary)
                        ForEach(Array(speech.events.enumerated()), id: \.offset) { row in
                            Text(row.element).monospacedDigit()
                        }
                        Button("Clear diagnostics") { speech.clearEvents() }
                    }.font(.callout).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if !compact, !model.capturedVoiceCommand.isEmpty {
                Text("Captured: “\(model.capturedVoiceCommand)”").font(.system(size: 12)).textSelection(.enabled)
                if let date = model.voiceCapturedAt { Text(date.formatted(date: .abbreviated, time: .standard)).font(.system(size: 10)).foregroundStyle(.secondary) }
                HStack {
                    Button("Retry captured request") { model.retryVoiceTranscript(model.capturedVoiceCommand) }
                        .disabled(model.busy || model.pending != nil || speech.isListening || model.speechStarting || model.capturingScreen)
                    Button("Permission health") { model.openCommandCenter(page: .settings) }
                }.buttonStyle(WorkspaceButtonStyle())
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}
