<div align="center">

<img src="https://raw.githubusercontent.com/Sn6000w/Promo-Codes-Finder/main/assets/banner.png" alt="Promo Codes Finder" width="100%"/>

<br/><br/>

[![Najnowsza wersja](https://img.shields.io/github/v/release/Sn6000w/Promo-Codes-Finder?style=for-the-badge&color=EC4899&label=Wersja)](https://github.com/Sn6000w/Promo-Codes-Finder/releases/latest)
[![Pobrania](https://img.shields.io/github/downloads/Sn6000w/Promo-Codes-Finder/total?style=for-the-badge&color=22D3EE&label=Pobra%C5%84)](https://github.com/Sn6000w/Promo-Codes-Finder/releases)
[![Release Pipeline](https://img.shields.io/github/actions/workflow/status/Sn6000w/Promo-Codes-Finder/release.yml?style=for-the-badge&color=8B5CF6&label=Release%20CI)](https://github.com/Sn6000w/Promo-Codes-Finder/actions/workflows/release.yml)
[![Licencja](https://img.shields.io/github/license/Sn6000w/Promo-Codes-Finder?style=for-the-badge&color=34D399&label=Licencja)](LICENSE)
[![Windows](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D6?style=for-the-badge)](https://github.com/Sn6000w/Promo-Codes-Finder/releases/latest)
[![AutoHotkey v2](https://img.shields.io/badge/AutoHotkey-v2.0-334455?style=for-the-badge&logo=autohotkey&logoColor=white)](https://www.autohotkey.com/)

<br/>

**Inteligentna wyszukiwarka i automatyczny weryfikator kodów rabatowych dla Windows.**<br/>
Czysty **AutoHotkey v2.0 + wbudowany PowerShell** — zero Pythona, zero zewnętrznych zależności.<br/>
AI znajduje prawdziwe, aktywne kupony bez halucynacji, a weryfikator CDP sprawdza je na żywo w koszyku sklepu.

<br/>

[**POBIERZ NAJNOWSZĄ WERSJĘ (v2.1.5)**](https://github.com/Sn6000w/Promo-Codes-Finder/releases/latest)
&nbsp;&nbsp;•&nbsp;&nbsp;
[Lista zmian](CHANGELOG.md)
&nbsp;&nbsp;•&nbsp;&nbsp;
[Wszystkie wydania](https://github.com/Sn6000w/Promo-Codes-Finder/releases)
&nbsp;&nbsp;•&nbsp;&nbsp;
[Zgłoś problem](https://github.com/Sn6000w/Promo-Codes-Finder/issues)

</div>

---

## Co potrafi aplikacja?

- **4-etapowy silnik AI wykrywania kuponów (100% async WinHttp):**
  - Zbiera czysty kontekst z oficjalnych podstron promocji sklepu, jawnych portali rabatowych PL/EN, wyszukiwarek **Bing** (dekoder Base64 `ck/a`) i **DuckDuckGo Lite** oraz opcjonalnego bezgłowego **Harvestera CDP** (omija Cloudflare i strony SPA, odczytuje `__NEXT_DATA__` / JSON-LD).
  - Równolegle analizuje strony w AI (z automatycznym wykrywaniem aktywnych modeli, samonaprawianiem błędów HTTP `404`/`400` modelu oraz natywnym parserem JSON RFC-8259 obsługującym bloki `<think>...</think>`).
  - Automatycznie wykrywa kodowanie stron (`UTF-8`, `windows-1250`, `iso-8859-2`, `iso-8859-1`, `windows-1252`) i śledzi przekierowania 301/302 (`req.Option[1]`), żeby nie zanieczyszczać kontekstu innymi sklepami.
- **Deterministyczny Strażnik Anty-Halucynacyjny:**
  - Odrzuca kody spoza pobranego korpusu (dopasowanie po granicach znaków alfanumerycznych), maski `***` / `…`, wygasłe daty (ISO `YYYY-MM-DD`, polskie i angielskie słowne oraz numeryczne), placeholdery i słowa interfejsu.
  - Łączy duplikaty z wielu źródeł, wybiera najbardziej szczegółowy opis i scala warunki (min. kwota, liczba produktów, kategoria, newsletter, aplikacja mobilna, pierwsze zamówienie).
- **Weryfikator kodów w prawdziwej przeglądarce (Edge / Chrome / Brave przez CDP):**
  - Obsługuje **Shadow DOM**, `iframe`, bezpieczne rozwijanie/wpisywanie/zatwierdzanie kodu (z twardą blokadą przycisków płatności i zamówienia), fallback `Input.insertText` dla React/Vue oraz dynamiczny User-Agent dopasowany do zainstalowanej przeglądarki.
  - **Dwuwalutowy `Parse-Total` (`Norm-Cur`)** porównuje sumy koszyka wyłącznie w tej samej walucie (chroni przed fałszywym rabatem typu `PLN` vs `EUR`), a **AI DOM Finder Fallback** i **AI Cart Verdict Analyzer** wspierają trudniejsze koszyki.
  - **Podgląd 16:9 na żywo** w oknie aplikacji pokazuje każdy krok weryfikacji w koszyku.
- **Interfejs GDI+ Liquid Glass Bento (60–144 FPS):**
  - 5 motywów (*Aurora*, *Emerald*, *Crimson*, *Arctic*, *Własny*) + **Kreator własnego motywu** (kolory, duety, styl głębi, przezroczystość okna).
  - Syntetyzator dźwięków UI w pamięci RAM (`waveOut` — zero plików `.wav` na dysku), banery HUD GDI+ i wbudowana Konsola zdarzeń.
- **Podwójny Auto-Updater (GitHub Releases + lokalne Pobrane):**
  - Domyślnie sprawdza lokalny folder `Promo Codes Finder Updates`, katalog `%USERPROFILE%\Downloads` (najwyższy poziom), a następnie **GitHub Releases** oraz manifest `version.json` z tego repozytorium.
  - Przed podmianą weryfikuje składnię `.ahk` przez `/validate` i automatycznie samonaprawia `.pcf_core.ahk`.

---

## Jak to działa?

```mermaid
flowchart LR
    U["Użytkownik"] --> UI["Promo Codes Finder<br/>Liquid Glass Bento GDI+"]
    UI --> UPD["Auto-Updater<br/>Downloads + GitHub Releases"]
    UI --> CTX["Zbieranie kontekstu<br/>WinHttp + Harvester CDP"]
    CTX --> AI["Silnik AI<br/>Gemini / OpenAI / Groq / Ollama"]
    AI --> G["Strażnik Anty-Halucynacyjny<br/>Daty + Deduplikacja"]
    G --> CDP["Weryfikator CDP + AI<br/>Edge / Chrome / Brave"]
    CDP --> R["Wynik + Podgląd 16:9 na żywo"]
```

---

## Obsługiwani dostawcy AI

| Dostawca | Wyszukiwanie na żywo | Auto-wykrywanie modeli | Uwagi |
| :--- | :---: | :---: | :--- |
| **Gemini** *(zalecany)* | Google Search Grounding | Tak | Darmowy klucz w Google AI Studio, wysoka skuteczność |
| **Groq** | — | Tak | Darmowy klucz, bardzo szybka ekstrakcja z pobranych stron |
| **OpenAI** | — | Tak | Pełna obsługa `json_object` i rodziny `gpt-4.1` / `gpt-4o` |
| **OpenRouter** | — | Tak | Dostęp do wielu modeli przez jeden klucz API |
| **Ollama** *(lokalne)* | — | Tak (auto-detekcja) | 100% offline, bez klucza API, limit 1 partii dla oszczędności RAM/GPU |
| **Własny endpoint** | — | Tak | Dowolne API kompatybilne z OpenAI `/chat/completions` |

*Ustawienia (w tym klucz API i repozytorium aktualizacji) są przechowywane lokalnie w rejestrze `HKCU\Software\Promo_Codes_Finder`.*

---

## Jak zainstalować? (3 kroki)

1. Pobierz najnowszy plik ZIP ze strony **[Releases](https://github.com/Sn6000w/Promo-Codes-Finder/releases/latest)**.
2. Rozpakuj archiwum do dowolnego folderu.
3. Uruchom **`Zainstaluj_Promo_Codes_Finder.bat`** — aplikacja zainstaluje się w `%LocalAppData%\Promo Codes Finder`, wyczyści stare pliki `.pcf_core.ahk`, utworzy folder aktualizacji oraz skróty na Pulpicie i w Menu Start.

> **Wymagania:** Windows 10 lub Windows 11. Dla wersji `.ahk` oraz kompilacji `.exe` wymagany jest bezpłatny **[AutoHotkey v2.0](https://www.autohotkey.com/)**. Dla Harvestera i weryfikacji koszyka używana jest zainstalowana przeglądarka Edge, Chrome lub Brave.

---

## Aktualizacje i odinstalowanie

- **Automatyczne aktualizacje z GitHuba (domyślne):** aplikacja ma już wbudowane połączenie z `Sn6000w/Promo-Codes-Finder` (przełącznik `GitHub` / `ZIP` w pasku statusu; prawy klik otwiera konfigurację repozytorium). Gdy w zakładce **Releases** pojawi się nowsza wersja, pobierze ją i zaktualizuje się automatycznie.
- **Automatyczne aktualizacje lokalne:** nowsze paczki `Promo Codes Finder X.Y.Z.zip / .exe / .ahk` wrzucone do folderu `Pobrane\Promo Codes Finder Updates` albo bezpośrednio do **`Pobrane` (`%USERPROFILE%\Downloads`)** są wykrywane i instalowane automatycznie (folder można zmienić przez `Ustaw_Folder_Update.bat`).
- **Odinstalowanie:** wybierz *Odinstaluj całkowicie...* w menu ikony w zasobniku lub uruchom `Odinstaluj_Promo_Codes_Finder.bat` — usuwa pliki, skróty, autostart, foldery tymczasowe `PCF_*` oraz wpisy w rejestrze.

---

<details>
<summary><b>Zawartość paczki wydania (6 plików) i budowa <code>.exe</code> / instalatora</b></summary>

<br/>

Każde wydanie w zakładce **Releases** zawiera dokładnie 6 plików w płaskiej strukturze ZIP (bez `.ico`):

| Plik | Rola | Kodowanie / EOL |
| :--- | :--- | :--- |
| `Promo Codes Finder 2.1.5.ahk` | Główny kod aplikacji (AHK v2.0 + PowerShell CDP w Base64) | UTF-8 bez BOM / CRLF |
| `Promo_Codes_Finder_Installer_2.1.5.iss` | Skrypt instalatora Inno Setup 6 (PL) | UTF-8 z BOM / CRLF |
| `Zbuduj_EXE_i_Instalator.bat` | Kompilacja EXE przez `Ahk2Exe` (z lokalną ikoną) + opcjonalnie `Setup.exe` | 7-bit ASCII / CRLF |
| `Zainstaluj_Promo_Codes_Finder.bat` | Instalacja do `%LocalAppData%\Promo Codes Finder` i skróty | 7-bit ASCII / CRLF |
| `Ustaw_Folder_Update.bat` | Wybór i zapis folderu aktualizacji w rejestrze | 7-bit ASCII / CRLF |
| `Odinstaluj_Promo_Codes_Finder.bat` | Czyste zamknięcie procesów (w tym `PCF_*`) i odinstalowanie | 7-bit ASCII / CRLF |

**Samodzielna budowa pliku `.exe` / `Setup.exe`:**
1. Uruchom `Zbuduj_EXE_i_Instalator.bat` (automatycznie znajduje `Ahk2Exe.exe`, `AutoHotkey64.exe` oraz lokalny plik `promo_codes_finder.ico`).
2. Otrzymasz `build\Promo Codes Finder 2.1.5.exe`. Jeśli masz zainstalowane [Inno Setup 6](https://jrsoftware.org/isinfo.php), powstanie też `Output\Promo_Codes_Finder_Setup_2.1.5.exe`.

</details>

<details>
<summary><b>Automatyczne wydania (GitHub Actions Release Pipeline)</b></summary>

<br/>

Każdy `push` na gałąź `main` lub tag `v*` automatycznie uruchamia workflow [`.github/workflows/release.yml`](.github/workflows/release.yml), który:

1. Sprawdza spójność wersji (`+0.0.5`) między `version.json`, `.ahk`, `.iss`, wszystkimi `.bat` oraz przykładem kolejnej wersji w `Ustaw_Folder_Update.bat`.
2. Audytuje kodowania (UTF-8 bez BOM / z BOM / 7-bit ASCII), końce linii `CRLF`, brak znaków `>U+FFFF` w `.ahk` i limit linii `cmd.exe` (`< 8191`) w `.bat`.
3. Dekoduje oba wbudowane skrypty PowerShell z Base64 i waliduje ich składnię parserem AST PowerShell oraz składnię wszystkich 19 bloków JS przez Node.js `vm.Script`.
4. Pakuje płaskie archiwum `Promo.Codes.Finder.<wersja>.zip` (dokładnie 6 plików) i weryfikuje SHA-256 każdego wpisu.
5. Automatycznie publikuje nowe wydanie w **[GitHub Releases](https://github.com/Sn6000w/Promo-Codes-Finder/releases/latest)** z tabelą integralności i sumą SHA-256.

*Aby wydać nową wersję (np. `2.2.0`), zaktualizuj 6 plików + `version.json` i wypchnij zmianę na `main` (lub tag `v2.2.0`) — reszta wykona się sama.*

</details>

---

<div align="center">
<sub>Projekt rozwijany jako czyste narzędzie desktopowe dla Windows (AutoHotkey v2.0 + PowerShell) • Licencja <a href="LICENSE">MIT</a></sub>
</div>
