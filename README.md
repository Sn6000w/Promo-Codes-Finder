<div align="center">

<img src="https://raw.githubusercontent.com/Sn6000w/Promo-Codes-Finder/main/assets/banner.png" alt="Promo Codes Finder" width="100%"/>

<br/><br/>

<a href="https://github.com/Sn6000w/Promo-Codes-Finder/releases/latest"><img src="https://raw.githubusercontent.com/Sn6000w/Promo-Codes-Finder/main/assets/badges/version.png" alt="Wersja v3.0.0" height="32"/></a>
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
[Wszystkie wydania](https://github.com/Sn6000w/Promo-Codes-Finder/releases)
&nbsp;&nbsp;•&nbsp;&nbsp;
[Zgłoś problem](https://github.com/Sn6000w/Promo-Codes-Finder/issues)

</div>

---

## Jak działa silnik v3.0.0?

<p align="center">
  <img src="https://raw.githubusercontent.com/Sn6000w/Promo-Codes-Finder/main/assets/pipeline.png" alt="Architektura silnika Promo Codes Finder v3.0.0" width="100%"/>
</p>

## Co potrafi aplikacja?

- **Natychmiastowe wyszukiwanie bez klucza API** — działa od razu po uruchomieniu (silnik hybrydowy: **Bing RSS** bez Base64 `ck/a`, **DuckDuckGo Lite**, cache mapy **`rabatarnia.pl/sitemap.xml`**, **`wskoczpokase.pl`**, **`dontpayfull.com`**, oficjalne podstrony sklepu i opcjonalny **Harvester CDP** obsługujący strony SPA i dynamiczny JS).
- **5-warstwowa ekstrakcja do 1,6 MB HTML** — czyta standardowy JSON, **Next.js RSC escaped JSON** (z datą `expiresAt` i statusem `active`), opisy **JSON-LD**, atrybuty `data-copy-code*` oraz tagi `<code>` / `<kbd>` / `.coupon-code` wraz z kontekstem dat ważności.
- **Opcjonalne wsparcie AI (Gemini / Groq / OpenAI / OpenRouter / Ollama)** — jeśli dodasz klucz API (lub uruchomisz lokalne Ollama), AI działa równolegle z ekstraktorem: wyszukuje dodatkowe źródła przez Google Search Grounding, wzbogaca opisy i warunki, a w razie błędu HTTP `404`/`400` samonaprawia wybór modelu.
- **Deterministyczny Strażnik Anty-Halucynacyjny** — odrzuca kody spoza źródła, maski `***` / `…`, wygasłe daty PL/EN/ISO oraz sufiksy dat w nazwach polskich kodów (`-DDMMYY` / `-DDMM`), łączy duplikaty i scala warunki (min. kwota, liczba produktów, kategoria, aplikacja, newsletter).
- **Weryfikator kodów na żywo w koszyku według reguł (CDP / WebSocket)** — Edge / Chrome / Brave, Shadow DOM i `iframe`, blokada przycisków płatności, wybór produktów **full-price** (`nonSaleOnly`), dwuwalutowy `Parse-Total` (`Norm-Cur`), weryfikowane `minItems` i walutowe `minSpend` (do 10 kroków), rozpoznawanie reguł (`firstOrder`, `memberOnly`, `paymentMethod`, `excludeNote`, `maxDiscount`), asystowany przycisk **`E-mail / NL`** (DPAPI e-mail bez hasła + wklejanie kodu z maila do testu w koszyku) oraz **podgląd 16:9 na żywo**.
- **Interfejs GDI+ Liquid Glass Bento (60–144 FPS)** — 5 motywów (*Aurora*, *Emerald*, *Crimson*, *Arctic*, *Własny*) z Kreatorem własnego motywu, dźwięki UI syntetyzowane w pamięci RAM (`waveOut`) i Konsola zdarzeń.
- **Czysty 3-zakładkowy hub *„Asystent i Pomoc”* (zero zbierania IP, zero telemetrii, zero funkcji dev)** — **`Asystent / Zgłoś`** zawiera zakładki **`✦ Asystent`** (pomoc Twojego AI/Ollama w zrozumieniu reguł kuponów), **`Diagnoza`** (lokalny test środowiska i przeglądarki CDP) oraz **`Zgłoś błąd / pomysł`** (wstępnie wypełniony formularz **GitHub Issues** z pełnym podglądem przed kliknięciem Submit i opcjonalnym logiem oczyszczonym z sekretów domyślnie `WYŁ.`).
- **Stały, zweryfikowany Auto-Updater i połączenie z GitHub** — fabrycznie zablokowany na oficjalne repozytorium **`Sn6000w/Promo-Codes-Finder`** (bez możliwości podmiany linku w UI ani rejestrze), ze skrótem do profilu **`↗ Sn6000w`**, sprawdzaniem sumy **SHA-256**, ochroną **Zip-Slip / Zip-Bomb** oraz skanem lokalnego folderu `Pobrane`.
- **Czysta instalacja i zero zewnętrznych zależności** — zero Pythona; `Zainstaluj_Promo_Codes_Finder.bat` instaluje się w `%LocalAppData%\Promo Codes Finder` (instalator Inno Setup w `%LocalAppData%\Programs\Promo Codes Finder`) z jednym skrótem na Pulpicie.

---

## Obsługiwani dostawcy AI i przeglądarki

| Dostawca | Wyszukiwanie na żywo | Auto-wykrywanie modeli | Uwagi |
| :--- | :---: | :---: | :--- |
| **Wbudowany silnik** *(domyślnie)* | Bing RSS + DDG + sitemap + CDP | — | **Nie wymaga klucza API**, działa natychmiast |
| **Gemini** *(opcjonalnie)* | Google Search Grounding | Tak | Darmowy klucz w Google AI Studio, najwyższe pokrycie |
| **Groq** *(opcjonalnie)* | — | Tak | Darmowy klucz, bardzo szybka ekstrakcja |
| **OpenAI** *(opcjonalnie)* | — | Tak | Pełna obsługa `json_object` (`gpt-4o-mini` / `gpt-4.1-mini` / `gpt-4.1`) |
| **OpenRouter** *(opcjonalnie)* | — | Tak | Wiele modeli przez jeden klucz API |
| **Ollama** *(lokalne)* | — | Tak (auto-detekcja) | 100% offline, bez klucza API |
| **Własny endpoint** | — | Tak | Dowolne HTTPS API zgodne z `/chat/completions` |

**Obsługiwane przeglądarki (CDP / Harvester):** Microsoft Edge, Google Chrome, Brave.<br/>
**Waluty i sklepy:** polskie i zagraniczne sklepy internetowe z kontrolą zgodności waluty (`PLN`, `EUR`, `USD`, `GBP` i inne).

---

## Wynik weryfikacji na żywo (silnik v2.7.0)

- **notino.pl (`SALE`):** automatyczne wyszukanie perfum, dodanie do koszyka i realne obniżenie ceny z **`755,00 zł`** do **`604,00 zł`** (**`-151,00 zł` / `-20%`**). Testowy kod `PCFZZZTEST999` poprawnie oznaczony jako `NIE DZIAŁA` (`Nie rozpoznano tego kodu`).
- **x-kom.pl (`30NASM370D`):** automatyczne zamknięcie banera cookies, wyszukanie `silver monkey`, dodanie produktu do koszyka i realne obniżenie ceny z **`119,00 zł`** do **`83,30 zł`** (**`-35,70 zł` / `-30%`**), a następnie czyste usunięcie kodu.
- **sephora.pl (`PCFZZZTEST999`):** poprawnie wykryta blokada sklepu (`Access Denied / WAF`) — brak fałszywego wyniku i brak prób obchodzenia ochrony.
- **empik.com (`PCFZZZTEST999` — test końcowy v2.5.0):** automatyczne znalezienie prawdziwej karty produktu (pominięcie banerów `/wyprzedaz`), **dodanie produktu do koszyka (`Samsung Galaxy S26 5G`, `3079,90 zł`)**, przejście do koszyka, otwarcie panelu `Kody i kupony` i wpisanie kodu w `22 s` *(uwaga: przycisk `Dodaj` dla gościa bez logowania może pozostać nieaktywny — sklep wyświetla komunikat „Zaloguj się lub załóż konto”)*.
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
- **Bezpieczeństwo:** klucz API jest szyfrowany przez **Windows DPAPI** (`AiApiKeyDpapi`), maskowany w logach, a `jobs.json` jest kasowany natychmiast po wczytaniu do RAM. Wymuszony jest **HTTPS / TLS 1.2+**, blokada SSRF (także po przekierowaniach HTTP), limit 10 MB podglądu w RAM, bezpieczne zamykanie uchwytów plików w `finally`, usunięty wildcard CORS z CDP, limity tokenów oraz ochrona **Zip-Slip / Zip-Bomb**.
- **Odinstalowanie:** kliknij *Odinstaluj całkowicie...* w ikonie aplikacji obok zegara albo uruchom `Odinstaluj_Promo_Codes_Finder.bat` — usuwa pliki, skróty, autostart, foldery tymczasowe `PCF_*` oraz wpisy w rejestrze.

<details>
<summary><b>Chcesz samodzielnie zbudować plik <code>.exe</code> lub instalator?</b></summary>

<br/>

1. Zainstaluj **[AutoHotkey v2.0](https://www.autohotkey.com/)** (i opcjonalnie **[Inno Setup 6](https://jrsoftware.org/isinfo.php)**).
2. Rozpakuj paczkę i uruchom **`Zbuduj_EXE_i_Instalator.bat`** (automatycznie wykrywa `Ahk2Exe.exe`, `AutoHotkey64.exe` oraz lokalny plik `promo_codes_finder.ico`).
3. Gotowe pliki pojawią się w folderach `build\Promo Codes Finder 3.0.0.exe` oraz `Output\Promo_Codes_Finder_Setup_3.0.0.exe`.

</details>

<details>
<summary><b>Zawartość paczki wydania (7 plików)</b></summary>

<br/>

Każde wydanie w zakładce **Releases** zawiera dokładnie 7 plików (aplikacja, ikona i skrypty pomocnicze):

| Plik | Rola |
| :--- | :--- |
| `Promo Codes Finder 3.0.0.ahk` | Główny kod aplikacji (AHK v2.0 + czytelny PowerShell CDP) |
| `promo_codes_finder.ico` | Wielorozmiarowa ikona aplikacji (`16–256 px`, przezroczyste rogi) |
| `Promo_Codes_Finder_Installer_3.0.0.iss` | Skrypt instalatora Inno Setup 6 (PL) |
| `Zbuduj_EXE_i_Instalator.bat` | Kompilacja EXE przez `Ahk2Exe` (z lokalną ikoną) + opcjonalnie `Setup.exe` |
| `Zainstaluj_Promo_Codes_Finder.bat` | Instalacja do `%LocalAppData%\Promo Codes Finder` i skróty |
| `Ustaw_Folder_Update.bat` | Wybór i zapis folderu aktualizacji w rejestrze |
| `Odinstaluj_Promo_Codes_Finder.bat` | Czyste zamknięcie procesów (w tym `PCF_*`) i odinstalowanie |

</details>

---

## Najczęstsze pytania (FAQ)

<details>
<summary><b>Czy muszę podawać klucz API AI, żeby wyszukiwać kody rabatowe?</b></summary>

<br/>

**Nie.** Od wersji **v2.2.0** (i ulepszonego weryfikatora **v2.3.0**) wyszukiwanie działa od razu bez żadnego klucza — aplikacja sama pobiera i analizuje aktualne kody m.in. z `rabatarnia.pl`, `wskoczpokase.pl`, `dontpayfull.com`, Bing RSS, DuckDuckGo Lite i oficjalnych stron sklepów (oraz przez Harvester CDP dla stron dynamicznych SPA). Klucz AI (np. darmowy Gemini) jest całkowicie opcjonalny i dodatkowo wzbogaca wyniki.

</details>

<details>
<summary><b>Dlaczego antywirus czasem ostrzega przed plikiem <code>.bat</code>, <code>.exe</code> lub skryptem PowerShell?</b></summary>

<br/>

Projekt jest **w 100% otwarty i czytelny** — cały kod źródłowy leży jawnie w folderze [`source/`](source/) bez bloków Base64, bez `-EncodedCommand` i bez `-ExecutionPolicy Bypass` (sumy SHA-256 liczone są natywnie przez `bcrypt.dll`, a deinstalator działa w czystym `cmd.exe`). Ponieważ aplikacja jest darmowym projektem bez płatnego podpisu cyfrowego, niektóre skanery heurystyczne (np. Bitdefender) mogą mimo wszystko zgłaszać fałszywy alarm dla niepodpisanych skryptów `.bat` / `.ps1` / `.exe`. W razie blokady warto zgłosić plik jako fałszywy alarm do producenta antywirusa (Bitdefender / Microsoft Defender Security Intelligence).

</details>

<details>
<summary><b>Czy aplikacja wysyła gdzieś moje dane lub przechowuje klucz API jawnym tekstem?</b></summary>

<br/>

Nie. Aplikacja **nie zawiera telemetrii ani nie zbiera adresów IP**. Ustawienia są zapisywane lokalnie w rejestrze `HKCU\Software\Promo_Codes_Finder`, opcjonalny klucz API i e-mail do newslettera są szyfrowane lokalnie przez **Windows DPAPI** (`AiApiKeyDpapi`, `NewsletterEmailDpapi`), a zgłoszenia błędów otwierają się wyłącznie jawnie w przeglądarce (GitHub Issues) lub zapisują lokalnie do JSON. Sieć wykorzystywana jest wyłącznie do:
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

<p align="center">
  <img src="https://raw.githubusercontent.com/Sn6000w/Promo-Codes-Finder/main/assets/icon.png" alt="Ikona Promo Codes Finder" width="64" height="64"/>
</p>

Projekt udostępniany na licencji **[MIT](LICENSE)** — możesz go swobodnie używać, modyfikować i rozwijać.
