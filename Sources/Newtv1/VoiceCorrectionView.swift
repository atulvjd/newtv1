import SwiftUI

private typealias CorrectionState<Value> = SwiftUI.State<Value>

struct VoiceCorrectionView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var speech: SpeechController
    @CorrectionState private var editing = false
    @CorrectionState private var draft = ""
    private var unavailable: Bool { model.busy || model.pending != nil || speech.isListening || model.speechStarting || model.capturingScreen }
    var body: some View {
        if !model.capturedVoiceCommand.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                if editing {
                    TextField("Correct the captured request", text: $draft, axis: .vertical)
                        .lineLimit(1...3).textFieldStyle(.roundedBorder).font(.system(size: 12))
                    HStack {
                        Button("Cancel") { editing = false }
                        Spacer()
                        Button("Run corrected request") { model.retryVoiceTranscript(draft); editing = false }
                            .disabled(unavailable || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || draft.count > 16000)
                    }.font(.system(size: 11))
                } else {
                    Button("Correct last voice request…") { draft = model.capturedVoiceCommand; editing = true }
                        .font(.system(size: 11)).disabled(unavailable)
                }
            }.onChange(of: model.capturedVoiceCommand) { _ in editing = false }
        }
    }
}
