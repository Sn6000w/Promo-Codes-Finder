# Bezpieczeństwo (Security Policy)

`Promo Codes Finder` to lokalna aplikacja desktopowa dla systemu Windows (czysty AutoHotkey v2.0 + wbudowany PowerShell) — **bez własnego serwera, bez bazy danych, bez kont użytkowników i bez zewnętrznych zależności runtime**.

## Zastosowane zabezpieczenia (stan na v2.2.5)

| Obszar | Status | Szczegóły |
| :--- | :---: | :--- |
| **Ukrywanie i szyfrowanie kluczy API** | Wdrożono | Klucz API jest szyfrowany lokalnie przez **Windows DPAPI** (`CryptProtectData` / `CryptUnprotectData`, `CRYPTPROTECT_UI_FORBIDDEN`, powiązany z kontem użytkownika Windows) jako `AiApiKeyDpapi`. Starszy wpis `AiApiKey` w postaci jawnego tekstu jest automatycznie migrowany i usuwany. |
| **Maskowanie sekretów w logach** | Wdrożono | Funkcja `SanityzujSekrety()` maskuje aktywny klucz API oraz wzorce tokenów (`AIza...`, `sk-...`, `gsk_...`, `ghp_...`, `github_pat_...`, `Bearer ...`, `key=...`) w konsoli zdarzeń, pasku statusu, HUD oraz błędach API. |
| **Ochrona przed wyciekiem na dysk (`worker.ps1`)** | Wdrożono | Tymczasowy plik `jobs.json` przekazywany do procesu weryfikacji CDP jest usuwany natychmiast po wczytaniu go do pamięci RAM. |
| **Skan sekretów w Git / CI** | Wdrożono | Pipeline `.github/workflows/release.yml` automatycznie skanuje pliki repozytorium pod kątem kluczy i tokenów oraz blokuje wydanie w razie wykrycia. `.gitignore` blokuje `.env`, `*.key`, `*.pem`, `*.pfx`, `secrets.*` i pliki lokalne. |
| **Wymuszanie HTTPS i TLS 1.2+** | Wdrożono | Wszystkie połączenia zdalne (sklepy, portale, API AI, GitHub Releases) wymagają `https://` i TLS 1.2+ (bez ignorowania błędów certyfikatów). Nieszyfrowane `http://` jest dozwolone **wyłącznie** dla lokalnego loopback Ollama (`127.0.0.1` / `localhost`). |
| **Ochrona przed SSRF i walidacja wejścia** | Wdrożono | Zapytania sklepu są czyszczone ze znaków sterujących, cudzysłowów, metaznaków powłoki oraz schematów `javascript:`/`data:`/`file:`. Adresy prywatne, link-local i loopback (`127.*`, `10.*`, `192.168.*`, `172.16–31.*`, `169.254.*`, `localhost`, `::1`) są blokowane. |
| **Usunięcie CORS wildcard z CDP** | Wdrożono | Usunięto flagę `--remote-allow-origins=*` z obu skryptów CDP (`harvest.ps1` i `worker.ps1`), aby strony otwarte w innych kartach/przeglądarkach nie mogły łączyć się z lokalnym portem debugowania WebSocket. |
| **Ochrona aktualizacji (Zip-Slip / Zip-Bomb / SHA-256)** | Wdrożono | Zastąpiono `Expand-Archive` bezpiecznym ekstraktorem `BezpiecznieRozpakujZip()`, który blokuje `../`, ścieżki bezwzględne i archiwa ponad 500 plików / 120 MB. Pobieranie aktualizacji akceptuje wyłącznie oficjalne hosty GitHub HTTPS, limit 40 MB oraz weryfikuje sumę kontrolną **SHA-256** (`digest` z Releases API / `sha256` z `version.json`). |
| **Blokada manipulacji repozytorium aktualizacji** | Wdrożono | Repozytorium GitHub jest zablokowane na stałe w kodzie jako `GITHUB_REPO := "Sn6000w/Promo-Codes-Finder"` — brak możliwości zmiany linku z UI, zasobnika lub rejestru (legacy klucz `GithubRepo` jest usuwany). |
| **Limitowanie żądań i limit kosztów AI** | Wdrożono | Cooldown skanu `1,5 s`, cooldown ręcznego sprawdzania GitHub `5 s` (w tle `15 min`), maks. 3 wywołania AI na skan oraz twardy limit `maxTokens = 2048` (`512` dla testów). Wszystkie odpowiedzi HTTP mają ścisły limit rozmiaru. |
| **Nagłówki bezpieczeństwa i ucieczka danych** | Wdrożono | Wysyłane jest `Cache-Control: no-store` dla zapytań AI i GitHub. Serializator `JsonEscape()` / `JsonEscapeAscii()` escapuje znaki sterujące, `\r`, `\n`, `\t`, `U+2028` i `U+2029`. |
| **Minimalne uprawnienia CI i brak zewnętrznych zależności** | Wdrożono | Job `audit` w GitHub Actions działa z uprawnieniami tylko do odczytu (`contents: read`); uprawnienie `contents: write` ma wyłącznie job `publish`. Sama aplikacja nie wymaga Pythona ani zewnętrznych bibliotek. |

## Pozycje niedotyczące aplikacji desktopowej (N/A)

Poniższe zagadnienia z list bezpieczeństwa aplikacji webowych nie występują w architekturze `Promo Codes Finder` (brak serwera HTTP, bazy SQL/NoSQL, logowania, ciasteczek sesji i uploadu plików):
- Publiczny klucz DB, Row-Level Security (RLS), reguły DB, parametryzacja zapytań SQL (brak bazy danych).
- Logowanie, autoryzacja serwerowa, ochrona tras admina, role użytkowników, hashowanie haseł, bezpieczne ciasteczka sesji, CSRF (brak backendu i sesji).
- Wyłączony tryb debugowania / serwerowe nagłówki HTTP CSP/HSTS (aplikacja jest klientem desktopowym Windows).

## Zgłaszanie podatności

Jeśli znajdziesz problem bezpieczeństwa, nie publikuj w zgłoszeniu prawdziwych kluczy API ani danych prywatnych — opisz problem w zakładce **[Issues](https://github.com/Sn6000w/Promo-Codes-Finder/issues)**.
