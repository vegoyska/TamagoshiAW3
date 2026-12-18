import SwiftUI

struct WatchChatView: View {
    @ObservedObject var viewModel: WatchGameViewModel
    @State private var draftMessage: String = ""

    private let quickPrompts: [String] = [
        "Co u Ciebie?",
        "Opowiedz suchara",
        "Daj radę na dziś",
        "Która godzina?"
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(viewModel.aiStatus.badgeText)
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(.green)
                    Spacer()
                    Button(action: { viewModel.toggleTTS() }) {
                        Text(viewModel.aiConfig.ttsEnabled ? "🔊" : "🔇")
                            .font(.system(size: 13))
                    }
                    .buttonStyle(PlainButtonStyle())
                }

                // Tapping TextField on watchOS 8 opens native Polish voice dictation / Scribble
                TextField("🎙️ Powiedz coś...", text: $draftMessage)
                    .font(.system(size: 12))
                    .onSubmit {
                        submitDraft()
                    }

                Button(action: submitDraft) {
                    HStack {
                        if viewModel.isSendingAI {
                            ProgressView()
                        } else {
                            Text("Wyślij do AI")
                                .font(.system(size: 12, weight: .bold))
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .disabled(draftMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || viewModel.isSendingAI)
                .tint(.green)

                // Latest reply card
                VStack(alignment: .leading, spacing: 4) {
                    Text(viewModel.speechBubble)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(.white)
                    Button("🔊 Powtórz głos") {
                        viewModel.speakLastReply()
                    }
                    .font(.system(size: 10))
                }
                .padding(6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(red: 0.08, green: 0.16, blue: 0.12))
                .cornerRadius(8)

                // Quick one-tap prompts
                Text("Szybkie pytania:")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.secondary)

                ForEach(quickPrompts, id: \.self) { prompt in
                    Button(action: {
                        viewModel.sendUserMessage(prompt)
                    }) {
                        Text(prompt)
                            .font(.system(size: 11))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .disabled(viewModel.isSendingAI)
                }
            }
            .padding(.horizontal, 4)
        }
    }

    private func submitDraft() {
        let msg = draftMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !msg.isEmpty else { return }
        draftMessage = ""
        viewModel.sendUserMessage(msg)
    }
}
