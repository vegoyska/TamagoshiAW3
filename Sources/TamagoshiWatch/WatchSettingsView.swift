import SwiftUI

struct WatchSettingsView: View {
    @ObservedObject var viewModel: WatchGameViewModel
    @State private var wifiTestNote: String = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Text("AI & WI-FI ZEGARKA")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(.green)

                // 1-tap pet switcher: Bunny <-> Turtle!
                Button(action: { viewModel.togglePetSpecies() }) {
                    Text("\(viewModel.aiConfig.petSpecies.icon) Zwierzak: \(viewModel.aiConfig.petSpecies.displayNamePL)")
                        .font(.system(size: 11, weight: .bold))
                        .frame(maxWidth: .infinity)
                }
                .tint(.pink)

                // Key status card
                VStack(alignment: .leading, spacing: 3) {
                    Text("Aktywne: \(viewModel.aiConfig.activeProviderShortLabel)")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(.white)
                    Text("Gemini: \(viewModel.aiConfig.trimmedGeminiKey.isEmpty ? "brak klucza" : "OK")")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(viewModel.aiConfig.trimmedGeminiKey.isEmpty ? .orange : .green)
                    Text("Grok: \(viewModel.aiConfig.trimmedGrokKey.isEmpty ? "brak klucza" : "OK")")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(viewModel.aiConfig.trimmedGrokKey.isEmpty ? .orange : .green)
                    Text("Sieć: \(viewModel.aiConfig.networkMode.shortBadgePL)")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.cyan)
                    Text(viewModel.wifiLatencyNote)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(viewModel.wifiReachable == true ? .green : .orange)
                }
                .padding(6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(red: 0.07, green: 0.14, blue: 0.10))
                .cornerRadius(8)

                // Switch active AI directly on the watch
                HStack(spacing: 4) {
                    Button(action: { viewModel.switchWatchProvider(.gemini) }) {
                        Text("Gemini")
                            .font(.system(size: 11, weight: .bold))
                            .frame(maxWidth: .infinity)
                    }
                    .tint(viewModel.aiConfig.activePreset == .gemini ? .green : .gray)

                    Button(action: { viewModel.switchWatchProvider(.grok) }) {
                        Text("Grok")
                            .font(.system(size: 11, weight: .bold))
                            .frame(maxWidth: .infinity)
                    }
                    .tint(viewModel.aiConfig.activePreset == .grok ? .green : .gray)
                }

                // Toggle standalone Wi-Fi mode (no phone required)
                Button(action: { viewModel.cycleNetworkMode() }) {
                    Text("📶 \(viewModel.aiConfig.networkMode.shortBadgePL)")
                        .font(.system(size: 11, weight: .bold))
                        .frame(maxWidth: .infinity)
                }
                .tint(.blue)

                // Direct Wi-Fi / AI test right from watch
                Button(action: {
                    wifiTestNote = "Testuję Wi-Fi..."
                    viewModel.testDirectAIConnection { note in
                        wifiTestNote = note
                    }
                }) {
                    Text("⚡ Testuj Wi-Fi i AI")
                        .font(.system(size: 11, weight: .bold))
                        .frame(maxWidth: .infinity)
                }
                .tint(.green)

                if !wifiTestNote.isEmpty {
                    Text(wifiTestNote)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.yellow)
                }

                Group {
                    // Toggle screen orientation (landscape 90 / -90 / portrait)
                    Button(action: { viewModel.cycleOrientationMode() }) {
                        Text("🔄 Ekran: \(viewModel.aiConfig.orientationMode.labelPL)")
                            .font(.system(size: 11, weight: .bold))
                            .frame(maxWidth: .infinity)
                    }
                    .tint(.purple)

                    Button(action: { viewModel.toggleCrownAutoConfirm() }) {
                        Text(viewModel.aiConfig.crownAutoConfirm ? "👑 Auto-OK koronką: WŁ" : "👑 Auto-OK koronką: WYŁ")
                            .font(.system(size: 10, weight: .bold))
                            .frame(maxWidth: .infinity)
                    }
                    .tint(.green)

                    Button(action: { viewModel.toggleTTS() }) {
                        Text(viewModel.aiConfig.ttsEnabled ? "🔊 Głos: WŁĄCZONY" : "🔇 Głos: WYŁĄCZONY")
                            .font(.system(size: 11))
                            .frame(maxWidth: .infinity)
                    }

                    // Manual one-time pull from iPhone (before turning off Bluetooth)
                    Button(action: {
                        wifiTestNote = "Pobieram z iPhone..."
                        viewModel.pullConfigFromPhone { ok in
                            wifiTestNote = ok ? "✅ Zsynchronizowano!" : "Brak połączenia z iPhone"
                        }
                    }) {
                        Text("🔄 Pobierz klucze z iPhone")
                            .font(.system(size: 10))
                            .frame(maxWidth: .infinity)
                    }

                    Text("Bez telefonu: po pobraniu kluczy podłącz Wi-Fi 2.4 GHz w Ustawieniach zegarka i wyłącz Bluetooth.")
                        .font(.system(size: 9))
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 4)
        }
    }
}
