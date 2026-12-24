import SwiftUI

/// Settings drawn inside the main screen, turned the same way as the pet.
/// There is nothing to scroll and the close button is always visible, because in the printed case
/// the crown cannot be pressed to leave a system sheet.
struct WatchSettingsView: View {
    @ObservedObject var viewModel: WatchGameViewModel
    @State private var page: Int = 0
    @State private var note: String = ""
    @State private var noteToken: Int = 0

    private let pageCount = 3

    var body: some View {
        RotatedWatchCanvas(orientation: viewModel.aiConfig.orientationMode) { width, height in
            VStack(spacing: 4) {
                header(isWide: width > 150)
                VStack(spacing: 4) {
                    pageContent
                }
                .frame(maxHeight: .infinity)
            }
            .padding(.horizontal, 8)
            .padding(.top, 3)
            .padding(.bottom, 7)
            .frame(width: width, height: height)
        }
    }

    private func header(isWide: Bool) -> some View {
        HStack(spacing: 0) {
            Button(action: { viewModel.closeSettings() }) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 22))
                    .foregroundColor(Color(red: 1.0, green: 0.62, blue: 0.80))
                    .frame(width: 42, height: 30)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Zamknij"))
            .accessibilityIdentifier("settings.close")

            Group {
                if isWide {
                    Text("Ustawienia")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(1)
                } else {
                    // Upright, the word does not fit between the two buttons.
                    KawaiiIconView(.gear, size: 18)
                }
            }
            .frame(maxWidth: .infinity)

            Button(action: { showPage((page + 1) % pageCount) }) {
                HStack(spacing: 3) {
                    Text("\(page + 1)/\(pageCount)")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundColor(Color(red: 1.0, green: 0.86, blue: 0.52))
                .frame(width: 42, height: 30)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Następna strona"))
            .accessibilityIdentifier("settings.next")
        }
    }

    @ViewBuilder
    private var pageContent: some View {
        switch page {
        case 0:
            row("Zwierzak", value: viewModel.aiConfig.petSpecies.displayNamePL, id: "settings.pet") {
                viewModel.togglePetSpecies()
            }
            row("Głos", value: viewModel.aiConfig.ttsEnabled ? "włączony" : "wyłączony", id: "settings.voice") {
                viewModel.toggleTTS()
            }
            row("Ekran", value: viewModel.aiConfig.orientationMode.labelPL, id: "settings.orientation") {
                viewModel.cycleOrientationMode()
            }
        case 1:
            row("AI", value: viewModel.aiConfig.activeProviderShortLabel, id: "settings.provider") {
                viewModel.switchWatchProvider(viewModel.aiConfig.activePreset == .gemini ? .grok : .gemini)
            }
            row("Sieć", value: viewModel.aiConfig.networkMode.shortBadgePL, id: "settings.network") {
                viewModel.cycleNetworkMode()
            }
            row("Klucze", value: "pobierz z iPhone'a", id: "settings.keys") {
                run("Pobieram z iPhone'a...") { finish in
                    viewModel.pullConfigFromPhone { ok in
                        finish(ok ? "Zsynchronizowano!" : "Brak połączenia z iPhone'em")
                    }
                }
            }
        default:
            Text(statusText)
                .font(.system(size: 11, design: .rounded))
                .foregroundColor(.white)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .accessibilityIdentifier("settings.status")
            row("Test", value: "Wi-Fi i AI", id: "settings.test") {
                run("Testuję Wi-Fi i AI...") { finish in
                    viewModel.testDirectAIConnection(completion: finish)
                }
            }
            .frame(maxHeight: 32)
        }
    }

    private var statusText: String {
        if !note.isEmpty { return note }
        let gemini = viewModel.aiConfig.trimmedGeminiKey.isEmpty ? "brak klucza" : "OK"
        let grok = viewModel.aiConfig.trimmedGrokKey.isEmpty ? "brak klucza" : "OK"
        return "Gemini: \(gemini), Grok: \(grok)\n\(viewModel.wifiLatencyNote)\n\(viewModel.aiStatus.badgeText)"
    }

    private func showPage(_ newPage: Int) {
        viewModel.playHaptic("click")
        noteToken += 1
        note = ""
        page = newPage
    }

    /// Shows progress and the result on the status page. A result that comes after the page changed is dropped.
    private func run(_ progress: String, work: (@escaping (String) -> Void) -> Void) {
        page = pageCount - 1
        noteToken += 1
        let token = noteToken
        note = progress
        work { result in
            if token == noteToken {
                note = result
            }
        }
    }

    private func row(_ title: String, value: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                Spacer(minLength: 4)
                Text(value)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(Color(red: 1.0, green: 0.76, blue: 0.88))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color(red: 0.26, green: 0.12, blue: 0.24))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}
