# Promo Codes Finder

Aplikacja desktopowa dla Windows napisana w czystym **AutoHotkey v2.0** + wbudowany **PowerShell** (zero Pythona i zero zewnętrznych zależności uruchomieniowych).

Wyszukuje prawdziwe, aktywne kody rabatowe w polskich i zagranicznych sklepach internetowych za pomocą 4-etapowego silnika AI, eliminuje halucynacje oraz wygasłe daty, a następnie automatycznie weryfikuje kupony w prawdziwej przeglądarce (Edge / Chrome / Brave przez CDP / WebSocket).

## Najważniejsze funkcje

- **Asynchroniczny silnik zbierania kontekstu:** oficjalne podstrony promocji sklepu, portale rabatowe PL/EN, Bing (z dekoderem Base64 `ck/a`), DuckDuckGo Lite oraz bezgłowy Harvester CDP omijający Cloudflare/SPA (dynamiczny User-Agent, `__NEXT_DATA__` / JSON-LD).
- **Równoległy silnik AI:** Gemini (Google Search Grounding na żywo), OpenAI, Groq, OpenRouter, lokalne Ollama (auto-wykrywanie) oraz własny endpoint — z natywnym parserem JSON RFC-8259 (`JsonParse`, usuwanie `<think>...</think>`) i serializerem ASCII (`JsonEscapeAscii`).
- **Deterministyczny Strażnik Anty-Halucynacyjny:** odrzuca kody spoza korpusu (dopasowanie po granicach znaków), maski `***`/`…`, wygasłe daty (ISO `YYYY-MM-DD`, PL/EN słowne i numeryczne), placeholdery oraz automatycznie łączy duplikaty i warunki.
- **Weryfikator kodów w koszyku CDP + AI:** Shadow DOM, `iframe`, bezpieczna blokada przycisków płatności/zamówienia, fallback `Input.insertText`, dwuwalutowy `Parse-Total` ze sprawdzaniem zgodności waluty (`Norm-Cur`), AI DOM Finder Fallback, AI Cart Verdict Analyzer i podgląd 16:9 na żywo.
- **Interfejs GDI+ (60–144 FPS, Liquid Glass Bento):** 5 motywów + Kreator własnego motywu, syntezator dźwięków w RAM (`waveOut`), banery HUD GDI+, konsola zdarzeń.
- **Podwójny Auto-Updater (GitHub Releases + lokalne Pobrane):**
  - Automatycznie wykrywa nowsze paczki `Promo Codes Finder *.zip / .exe / .ahk` zarówno w skonfigurowanym folderze aktualizacji (`%USERPROFILE%\Downloads\Promo Codes Finder Updates`), jak i bezpośrednio w `%USERPROFILE%\Downloads`.
  - W trybie `GitHub` (domyślnym) asynchronicznie sprawdza `GitHub Releases` oraz fallback `version.json` z repozytorium `Sn6000w/Promo-Codes-Finder`, weryfikuje składnię `.ahk` przez `/validate` przed podmianą i samonaprawia `.pcf_core.ahk`.

```mermaid
flowchart LR
    U[Użytkownik] --> UI["Promo Codes Finder (GDI+ / AHK v2)"]
    UI --> D["Lokalny Auto-Updater (Updates + Downloads)"]
    UI --> G["GitHub Releases + version.json"]
    UI --> S["Zbieranie kontekstu (WinHttp + Harvester CDP)"]
    S --> AI["Silnik AI + Strażnik Anty-Halucynacyjny"]
    AI --> V["Weryfikator koszyka CDP + AI (Edge/Chrome/Brave)"]
```

## Zawartość wydania (6 plików)

1. `Promo Codes Finder 2.1.5.ahk` — główny kod aplikacji (AHK v2.0, UTF-8 bez BOM, CRLF)
2. `Promo_Codes_Finder_Installer_2.1.5.iss` — skrypt instalatora Inno Setup 6 (PL, UTF-8 z BOM, CRLF)
3. `Zbuduj_EXE_i_Instalator.bat` — kompilacja EXE przez `Ahk2Exe` + opcjonalnie Inno Setup 6
4. `Zainstaluj_Promo_Codes_Finder.bat` — instalacja do `%LocalAppData%\Promo Codes Finder`
5. `Ustaw_Folder_Update.bat` — konfiguracja folderu aktualizacji w rejestrze Windows
6. `Odinstaluj_Promo_Codes_Finder.bat` — czyste zamknięcie procesów i odinstalowanie aplikacji

## Instalacja i aktualizacja

1. Pobierz najnowszą paczkę z zakładki [Releases](https://github.com/Sn6000w/Promo-Codes-Finder/releases/latest).
2. Rozpakuj archiwum i uruchom `Zainstaluj_Promo_Codes_Finder.bat` (opcjonalnie wcześniej `Zbuduj_EXE_i_Instalator.bat`, aby zbudować `.exe` / `Setup.exe`).
3. Aplikacja automatycznie wykrywa aktualizacje:
   - lokalnie z folderu aktualizacji lub `%USERPROFILE%\Downloads`,
   - zdalnie z `GitHub Releases` (przełącznik `GitHub` / `ZIP` w pasku statusu; prawy klik otwiera wybór repozytorium).

## Wymagania

- Windows 10 / 11
- AutoHotkey v2.0 (dla wersji `.ahk` oraz kompilacji `.exe`)
- Edge / Chrome / Brave (opcjonalnie dla Harvestera i weryfikacji koszyka CDP)
- Inno Setup 6 (opcjonalnie do budowy pojedynczego `Setup.exe`)
