<div align="center">

<img src="https://raw.githubusercontent.com/Sn6000w/Promo-Codes-Finder/main/assets/banner.png" alt="Promo Codes Finder" width="100%"/>

<br/><br/>

<a href="https://github.com/Sn6000w/Promo-Codes-Finder/releases/latest"><img src="https://raw.githubusercontent.com/Sn6000w/Promo-Codes-Finder/main/assets/badges/version.png" alt="Wersja v2.1.5" height="32"/></a>
<a href="https://github.com/Sn6000w/Promo-Codes-Finder/releases/latest"><img src="https://raw.githubusercontent.com/Sn6000w/Promo-Codes-Finder/main/assets/badges/windows.png" alt="Windows 10 / 11" height="32"/></a>
<a href="https://www.autohotkey.com/"><img src="https://raw.githubusercontent.com/Sn6000w/Promo-Codes-Finder/main/assets/badges/autohotkey.png" alt="AutoHotkey v2.0" height="32"/></a>
<a href="https://github.com/Sn6000w/Promo-Codes-Finder/releases"><img src="https://raw.githubusercontent.com/Sn6000w/Promo-Codes-Finder/main/assets/badges/releases.png" alt="GitHub Releases" height="32"/></a>
<a href="LICENSE"><img src="https://raw.githubusercontent.com/Sn6000w/Promo-Codes-Finder/main/assets/badges/license.png" alt="Licencja MIT" height="32"/></a>

<br/><br/>

**Inteligentna wyszukiwarka i automatyczny weryfikator kodów rabatowych dla Windows.**<br/>
Czysty AutoHotkey v2.0 + wbudowany PowerShell — AI znajduje prawdziwe, aktywne kupony bez halucynacji, a weryfikator CDP sprawdza je na żywo w koszyku sklepu.

<br/>

<a href="https://github.com/Sn6000w/Promo-Codes-Finder/releases/latest"><img src="https://raw.githubusercontent.com/Sn6000w/Promo-Codes-Finder/main/assets/badges/download-btn.png" alt="Pobierz najnowszą wersję" height="48"/></a>

<br/>

[Lista zmian](CHANGELOG.md)
&nbsp;&nbsp;•&nbsp;&nbsp;
[Wszystkie wydania](https://github.com/Sn6000w/Promo-Codes-Finder/releases)
&nbsp;&nbsp;•&nbsp;&nbsp;
[Zgłoś problem](https://github.com/Sn6000w/Promo-Codes-Finder/issues)

</div>

---

## Co potrafi aplikacja?

- **4-etapowy silnik AI wykrywania kuponów (100% async WinHttp)** — zbiera kontekst ze stron promocji sklepu, jawnych portali rabatowych PL/EN, wyszukiwarek Bing (dekoder Base64 `ck/a`) i DuckDuckGo Lite oraz opcjonalnego bezgłowego Harvestera CDP (omija Cloudflare i SPA, odczytuje `__NEXT_DATA__` / JSON-LD).
- **Równoległa analiza AI i samonaprawianie** — automatycznie wykrywa aktywne modele, naprawia błędy HTTP `404`/`400`, obsługuje kodowanie `UTF-8` / `windows-1250` / `iso-8859-2` / `iso-8859-1` / `windows-1252` i parsuje odpowiedzi natywnym parserem JSON RFC-8259 (w tym bloki `<think>...</think>`).
- **Deterministyczny Strażnik Anty-Halucynacyjny** — odrzuca kody spoza pobranego korpusu, maski `***` / `…`, wygasłe daty (PL/EN/ISO), placeholdery i śmieci. Inteligentnie łączy duplikaty, wybiera najpełniejszy opis i scala warunki (min. kwota, liczba produktów, kategoria, newsletter, aplikacja, pierwsze zamówienie).
- **Weryfikator kodów na żywo w koszyku (CDP / WebSocket)** — obsługuje Shadow DOM, `iframe`, fallback `Input.insertText` (React/Vue), blokadę przycisków płatności/zamówienia, dwuwalutowy `Parse-Total` (`Norm-Cur`), AI DOM Finder Fallback, AI Cart Verdict Analyzer oraz **podgląd 16:9 na żywo**.
- **Nowoczesny interfejs Liquid Glass Bento (GDI+ 60–144 FPS)** — 5 motywów (*Aurora*, *Emerald*, *Crimson*, *Arctic*, *Własny*) z Kreatorem własnego motywu, dźwięki UI syntetyzowane w pamięci RAM (`waveOut`), banery HUD GDI+ i Konsola zdarzeń.
- **Automatyczne aktualizacje** — sprawdza lokalny folder `Promo Codes Finder Updates`, katalog `%USERPROFILE%\Downloads` oraz wydania w **GitHub Releases** (z fallbackiem `version.json`), waliduje składnię `.ahk` przez `/validate` i samonaprawia `.pcf_core.ahk`.
- **Czysta instalacja i brak zależności runtime** — zero Pythona; instaluje się w `%LocalAppData%\Promo Codes Finder` i zostawia na Pulpicie tylko jeden skrót z ikoną.

---

## Obsługiwani dostawcy AI i przeglądarki

| Dostawca | Wyszukiwanie na żywo | Auto-wykrywanie modeli | Uwagi |
| :--- | :---: | :---: | :--- |
| **Gemini** *(zalecany)* | Google Search Grounding | Tak | Darmowy klucz w Google AI Studio, wysoka skuteczność |
| **Groq** | — | Tak | Darmowy klucz, bardzo szybka ekstrakcja z pobranych stron |
| **OpenAI** | — | Tak | Pełna obsługa `json_object` i rodziny `gpt-4.1` / `gpt-4o` |
| **OpenRouter** | — | Tak | Dostęp do wielu modeli przez jeden klucz API |
| **Ollama** *(lokalne)* | — | Tak (auto-detekcja) | 100% offline, bez klucza API, limit 1 partii |
| **Własny endpoint** | — | Tak | Dowolne API kompatybilne z OpenAI `/chat/completions` |

**Obsługiwane przeglądarki (CDP / Harvester):** Microsoft Edge, Google Chrome, Brave.<br/>
**Waluty i sklepy:** polskie i zagraniczne sklepy internetowe z kontrolą zgodności waluty (`PLN`, `EUR`, `USD`, `GBP` i inne).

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

## Jak zainstalować? (3 kroki)

1. Pobierz najnowszy plik ZIP ze strony **[Releases](https://github.com/Sn6000w/Promo-Codes-Finder/releases/latest)**.
2. Rozpakuj archiwum do dowolnego folderu.
3. Uruchom **`Zainstaluj_Promo_Codes_Finder.bat`** — gotowe! Aplikacja zainstaluje się w `%LocalAppData%\Promo Codes Finder`, wyczyści stare `.pcf_core.ahk`, utworzy folder aktualizacji oraz skróty na Pulpicie i w Menu Start.

> **Wymagania:** Windows 10 lub Windows 11. Dla wersji `.ahk` oraz kompilacji `.exe` wymagany jest bezpłatny **[AutoHotkey v2.0](https://www.autohotkey.com/)**. Do weryfikacji w koszyku używana jest przeglądarka Edge, Chrome lub Brave.

---

## Aktualizacje i odinstalowanie

- **Automatyczne aktualizacje z GitHuba (domyślne):** aplikacja ma już wbudowane połączenie z tym repozytorium (`Sn6000w/Promo-Codes-Finder`). Przełącznik `GitHub` / `ZIP` znajduje się w pasku statusu (prawy klik otwiera konfigurację repozytorium). Gdy w zakładce **Releases** pojawi się nowa wersja, możesz zaktualizować program bez ręcznego pobierania.
- **Tryb lokalnego ZIP (automatyczny i opcjonalny):** nowsze paczki `Promo Codes Finder X.Y.Z.zip / .exe / .ahk` wrzucone do folderu `Pobrane\Promo Codes Finder Updates` albo bezpośrednio do **`Pobrane` (`%USERPROFILE%\Downloads`)** są wykrywane automatycznie (folder można zmienić przez `Ustaw_Folder_Update.bat`).
- **Odinstalowanie:** kliknij *Odinstaluj całkowicie...* w ikonie aplikacji obok zegara albo uruchom `Odinstaluj_Promo_Codes_Finder.bat` — usuwa pliki, skróty, autostart, foldery tymczasowe `PCF_*` oraz wpisy w rejestrze.

<details>
<summary><b>Chcesz samodzielnie zbudować plik <code>.exe</code> lub instalator?</b></summary>

<br/>

1. Zainstaluj **[AutoHotkey v2.0](https://www.autohotkey.com/)** (i opcjonalnie **[Inno Setup 6](https://jrsoftware.org/isinfo.php)**).
2. Rozpakuj paczkę i uruchom **`Zbuduj_EXE_i_Instalator.bat`** (automatycznie wykrywa `Ahk2Exe.exe`, `AutoHotkey64.exe` oraz lokalny plik `promo_codes_finder.ico`).
3. Gotowe pliki pojawią się w folderach `build\Promo Codes Finder 2.1.5.exe` oraz `Output\Promo_Codes_Finder_Setup_2.1.5.exe`.

</details>

<details>
<summary><b>Zawartość paczki wydania (6 plików) i automatyczny Release Pipeline</b></summary>

<br/>

Każde wydanie w zakładce **Releases** zawiera dokładnie 6 plików w płaskiej strukturze ZIP (bez `.ico` i bez `Publikuj_Update_GitHub.bat`):

| Plik | Rola | Kodowanie / EOL |
| :--- | :--- | :--- |
| `Promo Codes Finder 2.1.5.ahk` | Główny kod aplikacji (AHK v2.0 + PowerShell CDP w Base64) | UTF-8 bez BOM / CRLF |
| `Promo_Codes_Finder_Installer_2.1.5.iss` | Skrypt instalatora Inno Setup 6 (PL) | UTF-8 z BOM / CRLF |
| `Zbuduj_EXE_i_Instalator.bat` | Kompilacja EXE przez `Ahk2Exe` (z lokalną ikoną) + opcjonalnie `Setup.exe` | 7-bit ASCII / CRLF |
| `Zainstaluj_Promo_Codes_Finder.bat` | Instalacja do `%LocalAppData%\Promo Codes Finder` i skróty | 7-bit ASCII / CRLF |
| `Ustaw_Folder_Update.bat` | Wybór i zapis folderu aktualizacji w rejestrze | 7-bit ASCII / CRLF |
| `Odinstaluj_Promo_Codes_Finder.bat` | Czyste zamknięcie procesów (w tym `PCF_*`) i odinstalowanie | 7-bit ASCII / CRLF |

Każdy `push` na gałąź `main` lub tag `v*` automatycznie uruchamia workflow [`.github/workflows/release.yml`](.github/workflows/release.yml), który waliduje wersje (`+0.0.5`), kodowania, `CRLF`, oba skrypty PowerShell (Base64 round-trip + parser AST) i 19 bloków JS (`vm.Script`), pakuje `Promo.Codes.Finder.<wersja>.zip` ze sprawdzonym SHA-256 i publikuje wydanie w **[Releases](https://github.com/Sn6000w/Promo-Codes-Finder/releases/latest)**.

</details>

---

## Najczęstsze pytania (FAQ)

<details>
<summary><b>Dlaczego antywirus czasem ostrzega przed plikiem <code>.bat</code>, <code>.exe</code> lub skryptem PowerShell?</b></summary>

<br/>

Projekt jest **w 100% otwarty** — cały kod źródłowy leży jawnie w tym repozytorium i można go przejrzeć linijka po linijce (włącznie z kodem PowerShell/JS osadzonym w funkcjach `ZbudujSkryptHarvestCDP` oraz `ZbudujSkryptWeryfikacjiPS`).

Ponieważ aplikacja jest darmowym projektem bez płatnego podpisu cyfrowego i wykorzystuje skrypty wsadowe `.bat`, AutoHotkey v2.0 oraz PowerShell (kodowany w Base64 w celu uruchomienia komunikacji CDP/WebSocket z przeglądarką bez zewnętrznych zależności), niektóre skanery heurystyczne (np. Bitdefender `CMD:Heur.BZC.PZQ.Boxter`) potrafią zgłosić **fałszywy alarm**.

</details>

<details>
<summary><b>Czy aplikacja wysyła gdzieś moje dane?</b></summary>

<br/>

Wszystkie ustawienia (w tym klucz API i adres repozytorium aktualizacji) są przechowywane lokalnie w rejestrze `HKCU\Software\Promo_Codes_Finder`. Sieć wykorzystywana jest wyłącznie do:
- sprawdzania i pobierania nowych wersji z tego repozytorium GitHub Releases,
- pobierania publicznych stron promocji i wyników wyszukiwania (Bing, DuckDuckGo Lite, portale rabatowe) oraz weryfikacji kodów w koszyku sklepu przez CDP,
- zapytań do wybranego dostawcy AI, **tylko jeśli sam podasz klucz API** (lub lokalnie i offline przez Ollamę).

</details>

<details>
<summary><b>Używam jeszcze starej wersji (2.0.5 lub starszej) — jak włączyć auto-update?</b></summary>

<br/>

Pobierz i uruchom raz najnowszą paczkę z **[Releases](https://github.com/Sn6000w/Promo-Codes-Finder/releases/latest)** — od wersji **v2.1.5** aktualizacje z GitHub Releases oraz folderu `Pobrane` działają automatycznie.

</details>

---

## Licencja

Projekt udostępniany na licencji **[MIT](LICENSE)** — możesz go swobodnie używać, modyfikować i rozwijać.
