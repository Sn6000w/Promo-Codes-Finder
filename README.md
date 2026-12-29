<div align="center">

<img src="https://raw.githubusercontent.com/Sn6000w/Promo-Codes-Finder/main/assets/banner.png" alt="Promo Codes Finder" width="100%"/>

<br/><br/>

<a href="https://github.com/Sn6000w/Promo-Codes-Finder/releases/latest"><img src="https://raw.githubusercontent.com/Sn6000w/Promo-Codes-Finder/main/assets/badges/version.png" alt="Wersja v2.2.5" height="32"/></a>
<a href="https://github.com/Sn6000w/Promo-Codes-Finder/releases/latest"><img src="https://raw.githubusercontent.com/Sn6000w/Promo-Codes-Finder/main/assets/badges/windows.png" alt="Windows 10 / 11" height="32"/></a>
<a href="https://www.autohotkey.com/"><img src="https://raw.githubusercontent.com/Sn6000w/Promo-Codes-Finder/main/assets/badges/autohotkey.png" alt="AutoHotkey v2.0" height="32"/></a>
<a href="https://github.com/Sn6000w/Promo-Codes-Finder/releases"><img src="https://raw.githubusercontent.com/Sn6000w/Promo-Codes-Finder/main/assets/badges/releases.png" alt="GitHub Releases" height="32"/></a>
<a href="LICENSE"><img src="https://raw.githubusercontent.com/Sn6000w/Promo-Codes-Finder/main/assets/badges/license.png" alt="Licencja MIT" height="32"/></a>

<br/><br/>

**Inteligentna wyszukiwarka i automatyczny weryfikator kodów rabatowych dla Windows.**<br/>
Czysty AutoHotkey v2.0 + wbudowany PowerShell — **działa od razu bez klucza API**, znajduje prawdziwe aktywne kupony bez halucynacji i testuje je na żywo w koszyku sklepu.

<br/>

<a href="https://github.com/Sn6000w/Promo-Codes-Finder/releases/latest"><img src="https://raw.githubusercontent.com/Sn6000w/Promo-Codes-Finder/main/assets/badges/download-btn.png" alt="Pobierz najnowszą wersję" height="48"/></a>

<br/>

[Lista zmian](CHANGELOG.md)
&nbsp;&nbsp;•&nbsp;&nbsp;
[Bezpieczeństwo](SECURITY.md)
&nbsp;&nbsp;•&nbsp;&nbsp;
[Wszystkie wydania](https://github.com/Sn6000w/Promo-Codes-Finder/releases)
&nbsp;&nbsp;•&nbsp;&nbsp;
[Zgłoś problem](https://github.com/Sn6000w/Promo-Codes-Finder/issues)

</div>

---

## Jak działa silnik v2.2.5?

<p align="center">
  <img src="https://raw.githubusercontent.com/Sn6000w/Promo-Codes-Finder/main/assets/pipeline.png" alt="Architektura silnika Promo Codes Finder v2.2.5" width="100%"/>
</p>

## Co potrafi aplikacja?

- **Natychmiastowe wyszukiwanie bez klucza API** — działa od razu po uruchomieniu (silnik hybrydowy: **Bing RSS** bez Base64 `ck/a`, **DuckDuckGo Lite**, cache mapy **`rabatarnia.pl/sitemap.xml`**, **`wskoczpokase.pl`**, **`dontpayfull.com`**, oficjalne podstrony sklepu i opcjonalny **Harvester CDP** omijający Cloudflare).
- **5-warstwowa ekstrakcja do 1,6 MB HTML** — czyta standardowy JSON, **Next.js RSC escaped JSON** (z datą `expiresAt` i statusem `active`), opisy **JSON-LD**, atrybuty `data-copy-code*` oraz tagi `<code>` / `<kbd>` / `.coupon-code` wraz z kontekstem dat ważności.
- **Opcjonalne wsparcie AI (Gemini / Groq / OpenAI / OpenRouter / Ollama)** — jeśli dodasz klucz API (lub uruchomisz lokalne Ollama), AI działa równolegle z ekstraktorem: wyszukuje dodatkowe źródła przez Google Search Grounding, wzbogaca opisy i warunki, a w razie błędu HTTP `404`/`400` samonaprawia wybór modelu.
- **Deterministyczny Strażnik Anty-Halucynacyjny** — odrzuca kody spoza źródła, maski `***` / `…`, wygasłe daty PL/EN/ISO oraz sufiksy dat w nazwach polskich kodów (`-DDMMYY` / `-DDMM`), łączy duplikaty i scala warunki (min. kwota, liczba produktów, kategoria, aplikacja, newsletter).
- **Weryfikator kodów na żywo w koszyku (CDP / WebSocket)** — Edge / Chrome / Brave, obsługa Shadow DOM i `iframe`, blokada przycisków płatności, dwuwalutowy `Parse-Total` (`Norm-Cur`), bezpieczny fallback `Input.insertText` oraz **podgląd 16:9 na żywo**.
- **Interfejs GDI+ Liquid Glass Bento (60–144 FPS)** — 5 motywów (*Aurora*, *Emerald*, *Crimson*, *Arctic*, *Własny*) z Kreatorem własnego motywu, dźwięki UI syntetyzowane w pamięci RAM (`waveOut`) i Konsola zdarzeń.
- **Stały, zweryfikowany Auto-Updater** — fabrycznie zablokowany na oficjalne repozytorium **`Sn6000w/Promo-Codes-Finder`** (bez możliwości podmiany linku w UI ani rejestrze), ze sprawdzaniem sumy **SHA-256**, ochroną **Zip-Slip / Zip-Bomb** oraz skanem lokalnego folderu `Pobrane`.
- **Czysta instalacja i zero zewnętrznych zależności** — zero Pythona; instaluje się w `%LocalAppData%\Promo Codes Finder` z jednym skrótem na Pulpicie.

---

## Obsługiwani dostawcy AI i przeglądarki

| Dostawca | Wyszukiwanie na żywo | Auto-wykrywanie modeli | Uwagi |
| :--- | :---: | :---: | :--- |
| **Wbudowany silnik** *(domyślnie)* | Bing RSS + DDG + sitemap + CDP | — | **Nie wymaga klucza API**, działa natychmiast |
| **Gemini** *(opcjonalnie)* | Google Search Grounding | Tak | Darmowy klucz w Google AI Studio, najwyższe pokrycie |
| **Groq** *(opcjonalnie)* | — | Tak | Darmowy klucz, bardzo szybka ekstrakcja |
| **OpenAI** *(opcjonalnie)* | — | Tak | Pełna obsługa `json_object` (`gpt-4.1` / `gpt-4o`) |
| **OpenRouter** *(opcjonalnie)* | — | Tak | Wiele modeli przez jeden klucz API |
| **Ollama** *(lokalne)* | — | Tak (auto-detekcja) | 100% offline, bez klucza API |
| **Własny endpoint** | — | Tak | Dowolne HTTPS API zgodne z `/chat/completions` |

**Obsługiwane przeglądarki (CDP / Harvester):** Microsoft Edge, Google Chrome, Brave.<br/>
**Waluty i sklepy:** polskie i zagraniczne sklepy internetowe z kontrolą zgodności waluty (`PLN`, `EUR`, `USD`, `GBP` i inne).

---

## Wynik weryfikacji na żywo (v2.2.5)

- **x-kom.pl (`30NASM370D`):** automatyczne zamknięcie banera cookies, wyszukanie `silver monkey`, dodanie produktu do koszyka i realne obniżenie ceny z **`119,00 zł`** do **`83,30 zł`** (**`-35,70 zł` / `-30%`**), a następnie czyste usunięcie kodu.
- **Kody odrzucone / testowe (`50OD500LJH0N`, `PCFZZZTEST999`):** poprawnie wykryty komunikat sklepu `Nie aktywowano kodu. Sprawdź poprawność kodu.` (status `NIE DZIAŁA`).
- **Uczciwość wyników:** kody nieprzetestowane nigdy nie dostają statusu `DZIAŁA`; kody `app-only`, jednorazowe i z newslettera są automatycznie oznaczane oraz pozycjonowane niżej niż uniwersalne kody webowe. Gdy sklep wymaga wyboru rozmiaru lub blokuje przeglądarkę w tle, aplikacja zgłasza `WYMAGA AKCJI` (bez omijania CAPTCHA).

---

## Jak zainstalować? (3 kroki)

1. Pobierz najnowszy plik ZIP ze strony **[Releases](https://github.com/Sn6000w/Promo-Codes-Finder/releases/latest)**.
2. Rozpakuj archiwum do dowolnego folderu.
3. Uruchom **`Zainstaluj_Promo_Codes_Finder.bat`** — gotowe! Aplikacja zainstaluje się w `%LocalAppData%\Promo Codes Finder`, wyczyści stare `.pcf_core.ahk`, utworzy folder aktualizacji oraz skróty na Pulpicie i w Menu Start.

> **Wymagania:** Windows 10 lub Windows 11. Dla wersji `.ahk` oraz kompilacji `.exe` wymagany jest bezpłatny **[AutoHotkey v2.0](https://www.autohotkey.com/)**. Do Harvestera i weryfikacji koszyka używana jest zainstalowana przeglądarka Edge, Chrome lub Brave.

---

## Aktualizacje, bezpieczeństwo i odinstalowanie

- **Automatyczne aktualizacje z GitHuba (domyślne, stałe repo):** aplikacja jest **fabrycznie zablokowana** na oficjalne repozytorium `Sn6000w/Promo-Codes-Finder` — użytkownik nie może zmienić adresu źródła GitHub w interfejsie, zasobniku ani rejestrze. Każda pobrana paczka jest sprawdzana pod kątem hosta HTTPS, limitu rozmiaru (40 MB), **sumy kontrolnej SHA-256** oraz ochrony **Zip-Slip / Zip-Bomb**.
- **Tryb lokalnego ZIP (opcjonalny):** nowsze paczki `Promo Codes Finder X.Y.Z.zip / .exe / .ahk` wrzucone do folderu `Pobrane\Promo Codes Finder Updates` albo bezpośrednio do **`Pobrane` (`%USERPROFILE%\Downloads`)** są wykrywane automatycznie (folder można zmienić przez `Ustaw_Folder_Update.bat`).
- **Bezpieczeństwo:** klucz API jest szyfrowany przez **Windows DPAPI** (`AiApiKeyDpapi`), maskowany w logach, a `jobs.json` jest kasowany natychmiast po wczytaniu do RAM. Wymuszony jest **HTTPS**, blokada SSRF, usunięty wildcard CORS z CDP (`--remote-allow-origins=*`), limity tokenów i rate-limit — pełna lista znajduje się w **[SECURITY.md](SECURITY.md)**.
- **Odinstalowanie:** kliknij *Odinstaluj całkowicie...* w ikonie aplikacji obok zegara albo uruchom `Odinstaluj_Promo_Codes_Finder.bat` — usuwa pliki, skróty, autostart, foldery tymczasowe `PCF_*` oraz wpisy w rejestrze.

<details>
<summary><b>Chcesz samodzielnie zbudować plik <code>.exe</code> lub instalator?</b></summary>

<br/>

1. Zainstaluj **[AutoHotkey v2.0](https://www.autohotkey.com/)** (i opcjonalnie **[Inno Setup 6](https://jrsoftware.org/isinfo.php)**).
2. Rozpakuj paczkę i uruchom **`Zbuduj_EXE_i_Instalator.bat`** (automatycznie wykrywa `Ahk2Exe.exe`, `AutoHotkey64.exe` oraz lokalny plik `promo_codes_finder.ico`).
3. Gotowe pliki pojawią się w folderach `build\Promo Codes Finder 2.2.5.exe` oraz `Output\Promo_Codes_Finder_Setup_2.2.5.exe`.

</details>

<details>
<summary><b>Zawartość paczki wydania (6 plików) i automatyczny Release Pipeline</b></summary>

<br/>

Każde wydanie w zakładce **Releases** zawiera dokładnie 6 plików w płaskiej strukturze ZIP (bez `.ico` i bez plików deweloperskich):

| Plik | Rola | Kodowanie / EOL |
| :--- | :--- | :--- |
| `Promo Codes Finder 2.2.5.ahk` | Główny kod aplikacji (AHK v2.0 + PowerShell CDP w Base64) | UTF-8 bez BOM / CRLF |
| `Promo_Codes_Finder_Installer_2.2.5.iss` | Skrypt instalatora Inno Setup 6 (PL) | UTF-8 z BOM / CRLF |
| `Zbuduj_EXE_i_Instalator.bat` | Kompilacja EXE przez `Ahk2Exe` (z lokalną ikoną) + opcjonalnie `Setup.exe` | 7-bit ASCII / CRLF |
| `Zainstaluj_Promo_Codes_Finder.bat` | Instalacja do `%LocalAppData%\Promo Codes Finder` i skróty | 7-bit ASCII / CRLF |
| `Ustaw_Folder_Update.bat` | Wybór i zapis folderu aktualizacji w rejestrze | 7-bit ASCII / CRLF |
| `Odinstaluj_Promo_Codes_Finder.bat` | Czyste zamknięcie procesów (w tym `PCF_*`) i odinstalowanie | 7-bit ASCII / CRLF |

Każdy `push` na gałąź `main` lub tag `v*` uruchamia dwuetapowy workflow [`.github/workflows/release.yml`](.github/workflows/release.yml):
- **Job `audit` (`contents: read`):** walidacja wersji (`+0.0.5`), kodowań, `CRLF`, Base64 round-trip + AST obu skryptów PowerShell, 22 bloków JS (`vm.Script`), automatyczny **skan sekretów** oraz sprawdzenie niezmienników bezpieczeństwa (DPAPI, brak `Expand-Archive`, brak `--remote-allow-origins=*`, stałe `GITHUB_REPO`).
- **Job `publish` (`contents: write`):** pakuje płaskie archiwum `Promo.Codes.Finder.<wersja>.zip` ze sprawdzonym SHA-256 i publikuje wydanie w **[Releases](https://github.com/Sn6000w/Promo-Codes-Finder/releases/latest)**.

</details>

---

## Najczęstsze pytania (FAQ)

<details>
<summary><b>Czy muszę podawać klucz API AI, żeby wyszukiwać kody rabatowe?</b></summary>

<br/>

**Nie.** Od wersji **v2.2.0** (i ulepszonego weryfikatora **v2.2.5**) wyszukiwanie działa od razu bez żadnego klucza — aplikacja sama pobiera i analizuje aktualne kody m.in. z `rabatarnia.pl`, `wskoczpokase.pl`, `dontpayfull.com`, Bing RSS, DuckDuckGo Lite i oficjalnych stron sklepów (oraz przez Harvester CDP przy blokadach Cloudflare). Klucz AI (np. darmowy Gemini) jest całkowicie opcjonalny i dodatkowo wzbogaca wyniki.

</details>

<details>
<summary><b>Dlaczego antywirus czasem ostrzega przed plikiem <code>.bat</code>, <code>.exe</code> lub skryptem PowerShell?</b></summary>

<br/>

Projekt jest **w 100% otwarty** — cały kod źródłowy leży jawnie w folderze [`source/`](source/) i można go przejrzeć linijka po linijce (włącznie z kodem PowerShell/JS osadzonym w funkcjach `ZbudujSkryptHarvestCDP` oraz `ZbudujSkryptWeryfikacjiPS`).

Ponieważ aplikacja jest darmowym projektem bez płatnego podpisu cyfrowego i wykorzystuje skrypty wsadowe `.bat`, AutoHotkey v2.0 oraz PowerShell (kodowany w Base64 w celu uruchomienia komunikacji CDP/WebSocket z przeglądarką bez zewnętrznych zależności), niektóre skanery heurystyczne (np. Bitdefender `CMD:Heur.BZC.PZQ.Boxter`) potrafią zgłosić **fałszywy alarm**.

</details>

<details>
<summary><b>Czy aplikacja wysyła gdzieś moje dane lub przechowuje klucz API jawnym tekstem?</b></summary>

<br/>

Nie. Ustawienia są zapisywane lokalnie w rejestrze `HKCU\Software\Promo_Codes_Finder`, a opcjonalny klucz API jest szyfrowany lokalnie przez **Windows DPAPI** (`AiApiKeyDpapi`). Sieć wykorzystywana jest wyłącznie do:
- sprawdzania i pobierania wydań wyłącznie z oficjalnego repozytorium `Sn6000w/Promo-Codes-Finder` po HTTPS,
- pobierania publicznych stron promocji, RSS i portali rabatowych oraz weryfikacji kodów w koszyku sklepu przez CDP,
- opcjonalnych zapytań HTTPS do wybranego dostawcy AI (lub lokalnego, offline Ollama).

</details>

<details>
<summary><b>Używam jeszcze starszej wersji (2.1.5 lub starszej) — jak zaktualizować?</b></summary>

<br/>

Pobierz i uruchom raz najnowszą paczkę z **[Releases](https://github.com/Sn6000w/Promo-Codes-Finder/releases/latest)** — starszy klucz `AiApiKey` (jeśli był zapisany) zostanie automatycznie zaszyfrowany przez Windows DPAPI, a stary wpis `GithubRepo` zostanie usunięty.

</details>

---

## Licencja

Projekt udostępniany na licencji **[MIT](LICENSE)** — możesz go swobodnie używać, modyfikować i rozwijać.
