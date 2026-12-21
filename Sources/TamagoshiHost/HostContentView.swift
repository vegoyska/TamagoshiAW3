import SwiftUI

struct HostContentView: View {
    @ObservedObject private var syncManager = WatchSyncManager.shared
    @State private var config: AIConfig = {
        var c = PetPersistence.loadConfig()
        let v18Key = "tamagoshi_v18_force_landscapeLeft"
        if !UserDefaults.standard.bool(forKey: v18Key) {
            UserDefaults.standard.set(true, forKey: v18Key)
            c.orientationMode = .landscapeLeft
            PetPersistence.saveConfig(c)
        }
        return c
    }()
    @State private var showGeminiKey: Bool = false
    @State private var showGrokKey: Bool = false
    @State private var showCustomKey: Bool = false
    @AppStorage("lastPhoneGeminiModel") private var phoneGeminiModel = ""
    @State private var testStatus: String = "Gotowy do testu"
    @State private var saveBanner: String = ""
    @State private var isTesting: Bool = false
    @State private var spriteFrame: Int = 0

    private let animTimer = Timer.publish(every: 0.65, on: .main, in: .common).autoconnect()

    private var previewState: PetState {
        return syncManager.syncedPetState ?? PetState(stage: .teen)
    }

    private var suggestedModels: [String] {
        switch config.activePreset {
        case .gemini:
            return ["gemini-2.5-flash", "gemini-2.0-flash", "gemini-2.5-flash-lite"]
        case .grok:
            return ["grok-3-mini", "grok-3-fast", "grok-2-latest"]
        case .deepseek:
            return ["deepseek-chat", "deepseek-reasoner"]
        case .openai:
            return ["gpt-4o-mini", "gpt-4.1-mini"]
        case .localLAN:
            return ["llama3.2", "qwen2.5:3b", "gemma3:4b"]
        }
    }

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Podgląd Zwierzaka (Apple Watch Series 3)")) {
                    HStack(spacing: 16) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color(red: 0.22, green: 0.11, blue: 0.19))
                                .frame(width: 84, height: 84)
                            KawaiiBunnyView(
                                species: config.petSpecies,
                                stage: previewState.stage,
                                mood: previewState.currentMood,
                                animation: .idle,
                                frame: spriteFrame,
                                size: 74
                            )
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(previewState.name) — \(previewState.stage.displayNamePL)")
                                .font(.headline)
                            Text("Aktywne AI: \(config.activeProviderShortLabel) (\(config.model))")
                                .font(.caption)
                                .foregroundColor(.green)
                            Text("Sieć zegarka: \(config.networkMode.shortBadgePL)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Text("Sync: \(syncManager.lastSyncNote)")
                                .font(.caption2)
                                .foregroundColor(syncManager.isReachable ? .green : .orange)
                        }
                    }
                    .padding(.vertical, 4)

                    Picker("Wybierz zwierzaka", selection: $config.petSpecies) {
                        ForEach(PetSpecies.allCases) { sp in
                            Text("\(sp.icon) \(sp.displayNamePL)").tag(sp)
                        }
                    }
                    .pickerStyle(SegmentedPickerStyle())
                }

                Section(header: Text("1. Wybierz Aktywny Mózg AI")) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(AIProviderPreset.allCases) { preset in
                                let isSelected = config.activePreset == preset && config.provider != .offline
                                Button(action: {
                                    config.applyPreset(preset)
                                    PetPersistence.saveConfig(config)
                                    saveBanner = "Wybrano: \(preset.title) — kliknij Wyślij na zegarek"
                                }) {
                                    Text(preset.title)
                                        .font(.system(size: 13, weight: isSelected ? .bold : .regular))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(isSelected ? Color.green : Color.green.opacity(0.16))
                                        .foregroundColor(isSelected ? .black : .primary)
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

                Section(header: Text("2. Klucze API (Oba trafiają na zegarek)")) {
                    // Google Gemini API Key
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Google Gemini API Key")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Spacer()
                            Text(config.trimmedGeminiKey.isEmpty ? "Brak" : "✅ Zapisany")
                                .font(.caption2)
                                .foregroundColor(config.trimmedGeminiKey.isEmpty ? .orange : .green)
                        }
                        HStack {
                            if showGeminiKey {
                                TextField("AIzaSy...", text: $config.geminiAPIKey)
                                    .autocapitalization(.none)
                                    .disableAutocorrection(true)
                            } else {
                                SecureField("AIzaSy...", text: $config.geminiAPIKey)
                                    .autocapitalization(.none)
                                    .disableAutocorrection(true)
                            }
                            Button(action: { showGeminiKey.toggle() }) {
                                Image(systemName: showGeminiKey ? "eye.slash" : "eye")
                                    .foregroundColor(.secondary)
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }

                    // xAI Grok API Key
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("xAI Grok API Key")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Spacer()
                            Text(config.trimmedGrokKey.isEmpty ? "Brak" : "✅ Zapisany")
                                .font(.caption2)
                                .foregroundColor(config.trimmedGrokKey.isEmpty ? .orange : .green)
                        }
                        HStack {
                            if showGrokKey {
                                TextField("xai-...", text: $config.grokAPIKey)
                                    .autocapitalization(.none)
                                    .disableAutocorrection(true)
                            } else {
                                SecureField("xai-...", text: $config.grokAPIKey)
                                    .autocapitalization(.none)
                                    .disableAutocorrection(true)
                            }
                            Button(action: { showGrokKey.toggle() }) {
                                Image(systemName: showGrokKey ? "eye.slash" : "eye")
                                    .foregroundColor(.secondary)
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }

                    // Optional DeepSeek / OpenAI / LAN key
                    if config.activePreset == .deepseek || config.activePreset == .openai || config.activePreset == .localLAN {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Klucz API dla \(config.activePreset.title) (opcjonalny dla LAN)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            HStack {
                                if showCustomKey {
                                    TextField("sk-...", text: $config.customAPIKey)
                                        .autocapitalization(.none)
                                        .disableAutocorrection(true)
                                } else {
                                    SecureField("sk-...", text: $config.customAPIKey)
                                        .autocapitalization(.none)
                                        .disableAutocorrection(true)
                                }
                                Button(action: { showCustomKey.toggle() }) {
                                    Image(systemName: showCustomKey ? "eye.slash" : "eye")
                                        .foregroundColor(.secondary)
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                    }

                    TextField("Base URL", text: $config.baseURL)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                        .keyboardType(.URL)

                    TextField("Aktywny model (np. gemini-2.5-flash / grok-3-mini)", text: $config.model)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(suggestedModels, id: \.self) { m in
                                Button(action: {
                                    config.model = m
                                    persistConfig()
                                }) {
                                    Text(m)
                                        .font(.system(size: 11, design: .monospaced))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 5)
                                        .background(config.model == m ? Color.green.opacity(0.35) : Color.gray.opacity(0.15))
                                        .cornerRadius(6)
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                    }
                }

                Section(header: Text("3. Praca bez Telefonu (Lokalne Wi-Fi)")) {
                    Picker("Tryb sieci zegarka", selection: $config.networkMode) {
                        ForEach(WatchNetworkMode.allCases, id: \.self) { mode in
                            Text(mode.titlePL).tag(mode)
                        }
                    }

                    Text("Wybierz „Bezpośrednie Wi-Fi”, wyślij klucze na zegarek, a potem możesz wyłączyć Bluetooth na Apple Watchu — zegarek połączy się sam przez domowe Wi-Fi 2.4 GHz bez iPhone'a.")
                        .font(.caption2)
                        .foregroundColor(.secondary)

                    Picker("Orientacja ekranu zegarka", selection: $config.orientationMode) {
                        ForEach(WatchOrientationMode.allCases, id: \.self) { mode in
                            Text(mode.labelPL).tag(mode)
                        }
                    }

                    Text("Na zegarku obróć koronkę, aby wybrać akcję, i stuknij zaznaczoną ikonę.")

                    Toggle("Głos zwierzaka (TTS pl-PL)", isOn: $config.ttsEnabled)
                }

                Section(header: Text("4. Osobowość Piksela")) {
                    TextEditor(text: $config.customPersona)
                        .frame(minHeight: 80)
                        .font(.footnote)

                    Button("Przywróć domyślny charakter Piksela") {
                        config.customPersona = AIConfig.defaultPersonaPL
                        persistConfig()
                    }
                    .foregroundColor(.orange)
                }

                Section(header: Text("Ostatnia odpowiedź Gemini")) {
                    Text("iPhone · \(phoneGeminiModel.isEmpty ? "Brak odpowiedzi" : phoneGeminiModel)")
                    Text("Apple Watch · \(syncManager.watchGeminiModel ?? "Brak danych z zegarka")")
                }

                Section(header: Text("5. Test i Wysłanie na Zegarek")) {
                    Button(action: runConnectionTest) {
                        HStack {
                            if isTesting {
                                ProgressView()
                            } else {
                                Image(systemName: "bolt.horizontal.circle.fill")
                            }
                            Text("Testuj \(config.activeProviderShortLabel) na iPhonie")
                        }
                    }
                    .disabled(isTesting)

                    Text(testStatus)
                        .font(.footnote)
                        .foregroundColor(.secondary)

                    Button(action: saveAndPushToWatch) {
                        HStack {
                            Image(systemName: "applewatch.radiowaves.left.and.right")
                            Text("Zapisz i Wyślij Klucze na Apple Watch")
                                .font(.system(size: 16, weight: .bold))
                        }
                        .foregroundColor(.green)
                    }

                    if !saveBanner.isEmpty {
                        Text(saveBanner)
                            .font(.caption)
                            .foregroundColor(.green)
                    }
                }
            }
            .navigationTitle("Tamagoshi Bridge")
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .onChange(of: config) { _ in
            persistConfig()
        }
        .onReceive(animTimer) { _ in
            spriteFrame = (spriteFrame + 1) % 2
        }
    }

    private func persistConfig() {
        var synced = config
        if synced.activePreset == .gemini {
            synced.geminiModel = synced.model
            synced.apiKey = synced.trimmedGeminiKey
        } else if synced.activePreset == .grok {
            synced.grokModel = synced.model
            synced.apiKey = synced.trimmedGrokKey
        } else {
            synced.apiKey = synced.trimmedCustomKey
        }
        synced.preferIPhoneRelay = (synced.networkMode == .phoneRelayFirst)
        PetPersistence.saveConfig(synced)
    }

    private func saveAndPushToWatch() {
        persistConfig()
        var toSend = config
        if toSend.activePreset == .gemini {
            toSend.geminiModel = toSend.model
            toSend.apiKey = toSend.trimmedGeminiKey
        } else if toSend.activePreset == .grok {
            toSend.grokModel = toSend.model
            toSend.apiKey = toSend.trimmedGrokKey
        } else {
            toSend.apiKey = toSend.trimmedCustomKey
        }
        toSend.preferIPhoneRelay = (toSend.networkMode == .phoneRelayFirst)
        toSend.updatedAt = Date()
        config = toSend
        PetPersistence.saveConfig(toSend)
        syncManager.pushConfigToWatch(toSend)

        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm:ss"
        saveBanner = "Wysłano (\(fmt.string(from: toSend.updatedAt))): \(toSend.activeProviderShortLabel) | Gemini=\(toSend.trimmedGeminiKey.isEmpty ? "brak" : "OK") | Grok=\(toSend.trimmedGrokKey.isEmpty ? "brak" : "OK")"
    }

    private func runConnectionTest() {
        persistConfig()
        isTesting = true
        testStatus = "Wysyłanie testu do \(config.activeProviderShortLabel) (\(config.model))..."
        let snapshot = PetPersistence.loadConfig()
        Task {
            let result = await TamagoshiAIClient.sendChat(
                config: snapshot,
                petState: previewState,
                history: [],
                userMessage: "Przywitaj się krótko ze swoim właścicielem!"
            )
            await MainActor.run {
                if let model = result.geminiModel { phoneGeminiModel = model }
                isTesting = false
                testStatus = "[\(result.status.badgeText)] \(result.replyText)"
            }
        }
    }
}
