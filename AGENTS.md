# Zasady pracy dla Claude, Codex i Antigravity

GitHub (`origin`) jest wspólnym źródłem prawdy. Z Marcinem rozmawiamy po polsku.

## Gałęzie
- `main` to wspólna, działająca wersja. Nie commituj i nie wysyłaj bezpośrednio do `main`; zmiany trafiają tam po zgodzie Marcina.
- Każde narzędzie pracuje na własnych gałęziach: `claude/<temat>`, `codex/<temat>`, `antigravity/<temat>`.
- Nie wysyłaj zmian na gałąź innego narzędzia i nie używaj `git push --force`.

## Przed pracą
1. Uruchom `git fetch origin` i `git status`.
2. Jeśli są niezapisane zmiany, które nie są Twoje, nie nadpisuj ich, nie odrzucaj i nie chowaj do stash. Zapytaj Marcina.
3. Nową gałąź twórz z aktualnego `origin/main`, chyba że kontynuujesz istniejącą pracę.

## Po pracy
1. Uruchom lokalną walidację (poniżej).
2. Zrób commit tylko swoich plików i wyślij swoją gałąź na GitHuba.
3. Napisz Marcinowi, co zmieniono, czego nie sprawdzono i na której gałęzi to jest.

## Praca równoległa
W jednym folderze pracuje naraz jedno narzędzie. Do pracy równoległej każde używa osobnej kopii (`git worktree` lub osobny klon).

## Walidacja
```powershell
python scripts/validate_project.py
python -m unittest discover -s pytests -v
```
- Na Windowsie testy strefy czasowej wymagają pakietu `tzdata` (`python -m pip install tzdata`).
- Kod Swift kompiluje się tylko w chmurze (AppVeyor lub Codemagic, Xcode 14.3.x). Dopóki build nie przejdzie, pisz, że zmiany w Swift nie były kompilowane.

## Ograniczenia kodu
- Cel: Apple Watch Series 3, watchOS 8, `armv7k`, Swift 5.8. Nie używaj nowszych API.
- Repozytorium jest publiczne: nigdy nie zapisuj w nim kluczy API, haseł ani certyfikatów.
