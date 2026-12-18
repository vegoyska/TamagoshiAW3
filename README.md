# TamagoshiAW3 — Retro Pixel-Art Tamagotchi + AI Assistant for Apple Watch Series 3

Natywna aplikacja **watchOS 8.0 (`armv7k` + `arm64_32`)** oraz aplikacja towarzysząca **iOS 15.0+** (dla iPhone 16 Pro), przekształcająca starego **Apple Watch Series 3** w mówiącego po polsku, zadziornego stworka Tamagoshi podpiętego pod dowolny model AI (**Google Gemini**, **xAI Grok**, **DeepSeek**, **OpenAI** lub lokalny serwer LAN / Tailscale / Ollama).

Zaprojektowana tak, aby można ją było **skompilować w chmurze za darmo (bez posiadania Maca)** za pomocą **Xcode 14.3.1** (Codemagic / AppVeyor) i wgrać na zegarek prosto z **Windowsa** przez **`AdminZachary/WatchBridge`**.

## Architektura
- **`Sources/TamagoshiCore`**: czysty silnik gry w Swift 5.8 (statystyki `0...100`, okno nocne `22:30–07:00` odporne na północ i zmianę czasu DST, ewolucja `Jajko → Piksel-Bobas → Buntownik S3 → Cyber-Mistrz 32-bit`, histereza głaskania, hibernacja + reanimacja, uniwersalny klient AI z tagami nastroju `[MOOD:+N]` i wbudowany tryb offline).
- **`Sources/SharedUI`**: ultralekki renderer pixel-art 16×16 (`CGContext -> CGImage` w 1 węźle SwiftUI dla płynnych 60 FPS na procesorze Apple S3), syntezator mowy `AVSpeechSynthesizer` (`pl-PL`) oraz dwukierunkowy most `WatchConnectivity` z **relayingiem HTTP przez iPhone'a** (dzięki czemu Series 3 z Wi‑Fi 2.4 GHz korzysta z 5G, Wi‑Fi 5 GHz i sieci Tailscale iPhone'a 16 Pro).
- **`Sources/TamagoshiWatch`**: interfejs pod małe ekrany 38mm/42mm ze sterowaniem koronką **Digital Crown**, wibracjami **Taptic Engine**, dyktowaniem głosowym do AI oraz mini-grą **„Złap Bajty”**.
- **`Sources/TamagoshiHost`**: centrum sterowania na iPhone 16 Pro (presety dostawców AI, test połączenia, edycja osobowości, jednoklikowa synchronizacja na zegarek).

## Szybki start na Windowsie (bez Maca)
Przeczytaj pełną polską instrukcję krok po kroku: **[INSTRUKCJA_WINDOWS_WATCHBRIDGE.md](INSTRUKCJA_WINDOWS_WATCHBRIDGE.md)**.

## Lokalna walidacja na Windowsie
```powershell
python scripts/generate_assets.py
python scripts/validate_project.py
python -m unittest discover -s pytests -v
```
