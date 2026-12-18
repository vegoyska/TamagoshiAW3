import SwiftUI

struct HostContentView: View {
    @ObservedObject private var syncManager = WatchSyncManager.shared
    @State private var config: AIConfig = PetPersistence.loadConfig()
    @State private var showAPIKey: Bool = false
    @State private var testStatus: String = "Gotowy do testu"
    @State private var isTesting: Bool = false
    @State private var spriteFrame: Int = 0

    private let animTimer = Timer.publish(every: 0.65, on: .main, in: .common).autoconnect()

    private var previewState: PetState {
        return syncManager.syncedPetState ?? PetState(stage: .teen)
    }

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Podgląd Zwierzaka (Apple Watch Series 3)")) {
                    HStack(spacing: 16) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color(red: 0.06, green: 0.11, blue: 0.09))
                                .frame(width: 84, height: 84)
                            PixelSpriteView(
                                grid: PixelSprites.spriteGrid(
                                    for: previewState.stage,
                                    mood: previewState.currentMood,
                                    frame: spriteFrame
                                ),
                                size: 68
                            )
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(previewState.name) — \(previewState.stage.displayNamePL)")
                                .font(.headline)
                            Text("Sytość: \(Int(previewState.hunger))% • Humor: \(Int(previewState.happiness))%")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Text("Energia: \(Int(previewState.energy))% • Czystość: \(Int(previewState.hygiene))%")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Text("Status Watch: \(syncManager.lastSyncNote)")
                                .font(.caption2)
                                .foregroundColor(syncManager.isReachable ? .green : .orange)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section(header: Text("Szybki Preset Dostawcy AI")) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(AIProviderPreset.allCases) { preset in
                                Button(action: {
                                    config.applyPreset(preset)
                                    PetPersistence.saveConfig(config)
                                }) {
                                    Text(preset.title)
                                        .font(.caption)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(Color.green.opacity(0.18))
                                        .foregroundColor(.primary)
                                        .cornerRadius(8)
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    Picker("Tryb API", selection: $config.provider) {
                        ForEach(AIProviderKind.allCases, id: \.self) { kind in
                            Text(kind.displayName).tag(kind)
                        }
                    }
                }

                Section(header: Text("Parametry Połączenia AI")) {
                    HStack {
                        if showAPIKey {
                            TextField("Klucz API (Gemini / Grok / DeepSeek)", text: $config.apiKey)
                                .autocapitalization(.none)
                                .disableAutocorrection(true)
                        } else {
                            SecureField("Klucz API (Gemini / Grok / DeepSeek)", text: $config.apiKey)
                                .autocapitalization(.none)
                                .disableAutocorrection(true)
                        }
                        Button(action: { showAPIKey.toggle() }) {
                            Image(systemName: showAPIKey ? "eye.slash" : "eye")
                                .foregroundColor(.secondary)
                        }
                    }

                    TextField("Base URL", text: $config.baseURL)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                        .keyboardType(.URL)

                    TextField("Model (np. gemini-2.5-flash)", text: $config.model)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                }

                Section(header: Text("Osobowość i Opcje Zegarka")) {
                    Toggle("Głos zwierzaka (TTS pl-PL)", isOn: $config.ttsEnabled)
                    Toggle("Tuneluj AI przez iPhone'a (5G / 5GHz / Tailscale)", isOn: $config.preferIPhoneRelay)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("System Prompt (charakter Tamagoshi):")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        TextEditor(text: $config.customPersona)
                            .frame(minHeight: 90)
                            .font(.footnote)
                    }

                    Button("Przywróć domyślny charakter Piksela") {
                        config.customPersona = AIConfig.defaultPersonaPL
                        PetPersistence.saveConfig(config)
                    }
                    .foregroundColor(.orange)
                }

                Section(header: Text("Test i Synchronizacja")) {
                    Button(action: runConnectionTest) {
                        HStack {
                            if isTesting {
                                ProgressView()
                            } else {
                                Image(systemName: "bolt.horizontal.circle.fill")
                            }
                            Text("Testuj połączenie z AI")
                        }
                    }
                    .disabled(isTesting)

                    Text(testStatus)
                        .font(.footnote)
                        .foregroundColor(.secondary)

                    Button(action: {
                        PetPersistence.saveConfig(config)
                        syncManager.pushConfigToWatch(config)
                    }) {
                        HStack {
                            Image(systemName: "applewatch.radiowaves.left.and.right")
                            Text("Zapisz i Wyślij na Apple Watch")
                                .font(.system(size: 16, weight: .bold))
                        }
                        .foregroundColor(.green)
                    }
                }
            }
            .navigationTitle("Tamagoshi Bridge")
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .onReceive(animTimer) { _ in
            spriteFrame = (spriteFrame + 1) % 2
        }
    }

    private func runConnectionTest() {
        PetPersistence.saveConfig(config)
        isTesting = true
        testStatus = "Wysyłanie testu do \(config.model)..."
        Task {
            let result = await TamagoshiAIClient.sendChat(
                config: config,
                petState: previewState,
                history: [],
                userMessage: "Przywitaj się krótko ze swoim właścicielem!"
            )
            await MainActor.run {
                isTesting = false
                testStatus = "[\(result.status.badgeText)] \(result.replyText)"
            }
        }
    }
}
