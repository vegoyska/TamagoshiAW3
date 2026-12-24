# Instrukcja Krok po Kroku: Tamagoshi AI na Apple Watch Series 3 (Windows + iPhone 16 Pro, bez Maca)

Ten poradnik przeprowadzi Cię przez pełny proces uruchomienia natywnej aplikacji **TamagoshiAW3** na **Apple Watch Series 3 (`watchOS 8.8.1`, 32-bit `armv7k`)** sparowanym z **iPhonem 16 Pro** — w całości z komputera z **Windows** i bez kupowania Maca.

---

## Krok 1: Parowanie Apple Watch Series 3 z iPhonem 16 Pro
Jeśli zegarek nie jest jeszcze sparowany z Twoim iPhonem 16 Pro:
1. Na samym Apple Watchu wejdź w **Ustawienia → Ogólne → Wyzeruj → Wymaż zawartość i ustawienia**.
2. Po restarcie zbliż zegarek do iPhone'a 16 Pro i uruchom aplikację **Watch**.
3. **WAŻNE:** W kreatorze wybierz **„Skonfiguruj jako nowy Apple Watch”** (nie odtwarzaj starej kopii zapasowej — przy 8 GB pamięci Series 3 kopie często zawieszają parowanie z nowszym iOS).

---

## Krok 2: Wypchnięcie projektu na własne repozytorium GitHub
1. Zaloguj się na [github.com](https://github.com) i utwórz nowe puste repozytorium o nazwie np. `TamagoshiAW3` (może być prywatne lub publiczne).
2. Otwórz PowerShell w katalogu `C:\Users\marci\TamagoshiAW3` i wykonaj:

```powershell
cd C:\Users\marci\TamagoshiAW3
git branch -M main
git remote add origin https://github.com/TWOJ_NICK/TamagoshiAW3.git
git push -u origin main
```

---

## Krok 3: Darmowa kompilacja w chmurze z **Xcode 14.3.1** (generacja `.ipa` z `armv7k`)
Apple Watch Series 3 wymaga 32-bitowej binarki **`armv7k`**, którą obsługuje maksymalnie **Xcode 14.3.1**. W repozytorium masz gotowe pliki dla dwóch darmowych serwisów CI (wybierz jeden):

### Opcja A: Codemagic (zalecane, 500 darmowych minut/mies.)
1. Wejdź na [codemagic.io](https://codemagic.io) i kliknij **Sign in with GitHub**.
2. Dodaj swoje repozytorium `TamagoshiAW3` (typ: *Other / YAML*).
3. Codemagic automatycznie wykryje plik `codemagic.yaml` ustawiony na **`xcode: 14.3.1`**.
4. Kliknij **Start new build** → wybierz workflow `TamagoshiAW3 (Series 3 armv7k + iOS Companion)`.
5. Po ok. 3–4 minutach pobierz z sekcji **Artifacts** gotowy plik:
   **`TamagoshiAW3-Series3-Unsigned.ipa`**

### Opcja B: AppVeyor (alternatywa, darmowe dla publicznych repozytoriów)
1. Wejdź na [ci.appveyor.com](https://ci.appveyor.com) → zaloguj się przez GitHub → dodaj `TamagoshiAW3`.
2. AppVeyor użyje `appveyor.yml` (`image: macos-ventura` z `Xcode 14.3`) i wystawi `TamagoshiAW3-Series3-Unsigned.ipa` w zakładce **Artifacts**.

> Skrypt `scripts/build_unsigned_ipa.sh` automatycznie uruchamia testy jednostkowe `swift test`, sprawdza obecność zagnieżdżonej aplikacji `Watch/TamagoshiWatch.app` oraz weryfikuje poleceniem `lipo -info`, czy binarka na pewno zawiera architekturę **`armv7k`** dla Series 3.

---

## Krok 4: Instalacja na iPhonie 16 Pro i Apple Watch Series 3 z Windowsa przez `WatchBridge`
Zwykły *Sideloadly* i *AltStore* wycinają aplikację zegarka z pliku `.ipa`. Użyjemy darmowego narzędzia open-source na Windowsa: **`WatchBridge`**.

1. **Sterowniki Apple na Windowsie:** Zainstaluj z Microsoft Store aplikację **Apple Devices** (albo klasyczny **iTunes** ze strony Apple).
2. **Pobierz WatchBridge:** Pobierz najnowsze wydanie dla Windowsa z repozytorium GitHub **`AdminZachary/WatchBridge`** (sekcja *Releases*).
3. **Podłącz iPhone'a 16 Pro kablem USB** do Windowsa, odblokuj telefon i kliknij **Zaufaj temu komputerowi**.
4. **Uruchom WatchBridge:**
   - Zaloguj się swoim darmowym kontem Apple ID (zalecane osobne zapasowe Apple ID lub własne — hasło idzie bezpośrednio do serwerów Apple w celu wygenerowania 7-dniowego podpisu).
   - Jeśli `WatchBridge` poprosi o włączenie **Trybu dewelopera (Developer Mode)** na iPhonie 16 Pro: wejdź na iPhonie w **Ustawienia → Prywatność i ochrona → Tryb dewelopera**, włącz i uruchom ponownie telefon.
   - Wskaż pobrany plik **`TamagoshiAW3-Series3-Unsigned.ipa`** i kliknij **Install**.
5. **Zaufaj certyfikatowi na iPhonie 16 Pro:**
   - Wejdź w **Ustawienia → Ogólne → VPN i zarządzanie urządzeniami** → tapnij swój Apple ID → **Zaufaj**.
6. **Sprawdź zegarek:**
   - Aplikacja **Tamagoshi** powinna pojawić się na ekranie aplikacji Apple Watch Series 3 (jeśli nie pojawiła się od razu, otwórz na iPhonie aplikację **Watch**, zjedź na dół do *Dostępne aplikacje* i kliknij **Zainstaluj** przy *Tamagoshi*).
7. **Odnawianie co 7 dni:** Darmowy podpis Apple ID wygasa po 7 dniach — `WatchBridge` potrafi odnawiać go bez kabla po Wi‑Fi, gdy komputer i iPhone są w tej samej sieci.

---

## Krok 5: Konfiguracja AI i tryb „ciągłej zabawki” na zegarku
1. Otwórz aplikację **Tamagoshi Bridge** na iPhonie 16 Pro.
2. Wybierz jeden z presetów: **Gemini**, **Grok**, **DeepSeek**, **OpenAI** albo **LAN / Ollama**.
   - Dla **Google Gemini** wklej swój darmowy klucz z [aistudio.google.com](https://aistudio.google.com) (model `gemini-2.5-flash`).
   - Zostaw włączoną opcję **„Tuneluj AI przez iPhone'a”** — dzięki temu Twój Series 3 (który ma tylko Wi‑Fi 2.4 GHz) będzie korzystać z szybkiego 5G, Wi‑Fi 5 GHz i ewentualnego Tailscale z iPhone'a 16 Pro!
3. Kliknij **Testuj połączenie z AI**, a następnie **Zapisz i Wyślij na Apple Watch**.
4. **Pro-tip (żeby Tamagoshi nie znikało po opuszczeniu ręki):**
   - Na Apple Watch Series 3 wejdź w **Ustawienia → Ogólne → Powrót do tarczy** i zmień na **Po 1 godzinie** (albo skonfiguruj indywidualnie dla aplikacji *Tamagoshi*).

---

## Sterowanie na Apple Watch Series 3
- **Dolny pasek:** obróć koronkę albo przesuń palcem po pasku, a potem dotknij ikony. Kolejno: serduszko (głaskanie), karmienie, gra, bajka, pytanie głosowe, kąpiel, ustawienia.
- **Zwierzak:** dotknięcie głaszcze to miejsce (uszko, nosek, brzuszek), przytrzymanie przytula, przesuwanie palcem drapie. Trzy szybkie dotknięcia usypiają lub budzą, cztery zaczynają pytanie głosowe.
- **Karmienie:** każde dotknięcie to jedna łyżeczka. Na ostatniej jest ulubiony przysmak zwierzaka.
- **Motylek:** czasem przylatuje, gdy zwierzak odpoczywa. Dotknij go, żeby ucieszyć zwierzaka.
- **Pytanie głosowe:** poczekaj na „Słucham Cię!”, zadaj pytanie i chwilę poczekaj. Potrzebny jest klucz Gemini i internet.
- **Ustawienia:** trzy strony, różowy ✕ zawsze zamyka. Na trzeciej stronie jest test Wi-Fi i AI oraz ostatni błąd.
