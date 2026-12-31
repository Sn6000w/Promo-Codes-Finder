# Changelog

Wszystkie kolejne wersje projektu są podbijane ściśle co `+0.0.5`.

## v3.0.0 (2027-01-01)
### Pełny audyt kodu, czystsza wersja publiczna, poprawki AI / Newslettera / Instalatora
- **Naprawy krytyczne i stabilność:**
  - `ObsluzKlikModala()`: dodano brakujące deklaracje `global nlModWebmail, nlModAssist, nlModStatus, nlModStatusKolor, poleNlUrl, poleNlCode` (naprawia `UnsetError` w oknie *Newsletter i E-mail*).
  - `ZastosujAktualizacjeZPliku()`: obsługa paczek `.exe`-only przy uruchomieniu z nieskompilowanego `.ahk` oraz usunięcie ryzyka pętli aktualizacji tego samego numeru wersji.
  - Bezpieczeństwo plików tymczasowych: kasowanie `jobs.json` / `nl_jobs.json` w `catch` przy błędzie `Run()`, zatrzymywanie `TikFeedbackAI` / `TikNewsletterFill` w `PosprzatajGrafike()` oraz czyszczenie `PCF_Newsletter_*` w `PosprzatajSmieciPoUpdate()`.
  - `newsletter_fill.ps1`: filtr stop-słów w `$JsNlScanWelcomeCode` (brak fałszywych trafień typu `JEST`, `ZOSTANIE`, `EXPIRES`) oraz prawdziwa walidacja JSON `id` w `Send-NlCdp`.
  - `worker.ps1` `Invoke-AiJson`: rzeczywisty retry bez `think: false` przy `HTTP 400`, fallback odczytu z `message.thinking`, obsługa `[::1]` oraz aktualizacja `openrouter` na `google/gemini-3.5-flash-lite`.
  - Walidacja URL/portu (`1..65535`), maskowanie `C:/Users/...`, `CzyBezpiecznyPublicznyUrl` i `\Q...\E` w `PrzetworzOdpowiedzAI()`, unikalne nazwy raportów JSON (`_A_MSec`), usunięta martwa funkcja `KodujBase64UTF16()`.
- **Czysta wersja publiczna:** usunięto zbędne odwołania pomocnicze z publicznego kodu źródłowego i `Zainstaluj_Promo_Codes_Finder.bat` — paczka na GitHubie zawiera 7 w pełni czystych plików.
- **Lista zmian w aplikacji:** nowa pozycja w menu zasobnika *„Lista zmian (wszystkie wydania GitHub)...”* pokazuje historię wszystkich wydań `v2.0.5 → v3.0.0`.
- **Instalator `.iss` i dokumentacja:** poprawiono `UsunKatalogiTmpPoMaski` (`GetTempDir()` zamiast `{tmp}`), odświeżono `assets/pipeline.png` (`v3.0.0`, `CNG SHA-256`, dokładny opis CDP) i `README.md`.

## v2.9.5 (2026-12-31)
### Dynamiczny układ paska statusu i uruchamianie pojedynczej instancji okien pomocniczych
- Poprawiono dynamiczne obliczanie szerokości `stTxtW` w `ObliczUkladUI()`, aby tekst statusu nigdy nie kolidował z przyciskami paska górnego na żadnej szerokości okna.
- Dodano aktywację już otwartego okna pomocniczego zamiast tworzenia duplikatów.
- Zweryfikowano `Promo Codes Finder 2.9.5.ahk` (`14 436` linii, `286` funkcji, `0` błędów AST we wszystkich 3 skryptach PowerShell, `52/52` testów jednostkowych i bezpieczeństwa).
- Paczka publiczna zawiera **7 czystych plików** wraz z ikoną `promo_codes_finder.ico`; w `Ustaw_Folder_Update.bat` przykład kolejnej paczki podbito do `Promo Codes Finder 3.0.0.zip`.

## v2.9.0 (2026-12-31)
### Poprawki z audytu Auto-Updatera i oznaczeń w interfejsie
- Poprawiono `SprawdzIAutoWypakujZZip()` tak, aby przy tej samej wersji nie wybierało wyłącznie nowszej daty pliku (`mtime`), lecz respektowało priorytet lokalnych pakietów tej samej wersji.
- Ulepszono komunikaty w `WykonajSkanAktualizacji()` oraz podpowiedź zasobnika (`OdswiezMenuTray()`), aby status, baner HUD i log jednoznacznie pokazywały aktywny wariant pakietu.
- Przeprowadzono pełny audyt `Promo Codes Finder 2.9.0.ahk` (`14 413` linii, `286` funkcji, zero zduplikowanych funkcji, zero synchronicznych wywołań WinHttp, zero błędów AST we wszystkich 3 wbudowanych skryptach PowerShell/JS, `52/52` testów jednostkowych i bezpieczeństwa).
- Paczka publiczna zawiera **7 plików** wraz z ikoną `promo_codes_finder.ico`; w `Ustaw_Folder_Update.bat` przykład kolejnej paczki podbito do `Promo Codes Finder 2.9.5.zip`.

## v2.8.5 (2026-12-31)
### Ulepszenia lokalnego Auto-Updatera i obsługa dodatkowych modułów
- Poprawiono wykrywanie i wybieranie paczek lokalnych w `SkanujLokalnePaczkiAktualizacji()` (w tym priorytet pakietów lokalnych o tej samej wersji oraz zabezpieczenie przed ponowną instalacją w pętli).
- Wzmocniono `CzyPasujeDoPaczkiAplikacji()` i `ZastosujAktualizacjeZPliku()` tak, aby podczas rozpakowywania ZIP-ów zawsze trafiały wyłącznie na główny plik aplikacji (`Promo Codes Finder X.Y.Z.ahk`).
- Paczka publiczna na GitHubie pozostaje w 100% czysta (**7 plików** wraz z ikoną `promo_codes_finder.ico`; w `Ustaw_Folder_Update.bat` przykład `2.9.0.zip`).

## v2.8.0 (2026-12-30)
### Czysty 3-zakładkowy hub *„Asystent i Pomoc”* (zero funkcji dev, zero IP, zero telemetrii)
- Rozbudowano modal GDI+ Liquid Glass Bento (**`Asystent / Zgłoś`**) do **3 przejrzystych zakładek dla użytkownika publicznego** (bez zakładek deweloperskich, bez podglądu kodu i bez funkcji transferu):
  1. **`✦ Asystent`:** szybkie pytania i konsultacja wyłącznie z własnym skonfigurowanym AI (np. lokalnym Ollama) o warunki kuponów i zachowanie koszyka.
  2. **`Diagnoza`:** lokalny test wersji i ikony `promo_codes_finder.ico`, dostępności silnika AI, przeglądarki CDP (Edge / Chrome / Brave), stanu DPAPI newslettera, liczby błędów w konsoli oraz lokalnych raportów JSON (+ **`Kopiuj diagnozę`** oczyszczoną z sekretów).
  3. **`Zgłoś błąd / pomysł`:** jawne zgłaszanie bez zbierania IP — przycisk **`↗ Zgłoś na GitHub Issues`** otwiera w przeglądarce wstępnie wypełniony formularz (`github.com/Sn6000w/Promo-Codes-Finder/issues/new`) z pełnym podglądem treści przed wysłaniem oraz opcjonalnym, oczyszczonym z sekretów logiem konsoli (**domyślnie `WYŁ.`**) lub zapisem lokalnym JSON.
- Zaktualizowano menu zasobnika, stopkę, etykietę przycisku **`Asystent / Zgłoś`** oraz podbito wersję **`2.7.5 → 2.8.0`** (wraz z ikoną `promo_codes_finder.ico` w paczce 7 plików; w `Ustaw_Folder_Update.bat` przykład `2.8.5.zip`).

## v2.7.5 (2026-12-30)
### Wbudowana wielorozmiarowa ikona `promo_codes_finder.ico` w paczce ZIP
- Dodano plik **`promo_codes_finder.ico`** (`16, 24, 32, 48, 64, 128 px` w formacie 32-bit BGRA DIB + `256 px` PNG, przezroczyste zaokrąglone rogi bez czarnego halo i bez bloków Base64 w kodzie `.ahk`) bezpośrednio do archiwum wydania ZIP (łącznie **7 plików**) oraz folderu `source/` na GitHub.
- `Promo_Codes_Finder_Installer_2.7.5.iss` instaluje teraz `promo_codes_finder.ico` z flagą `skipifsourcedoesntexist`, a `Zainstaluj_Promo_Codes_Finder.bat`, `Zbuduj_EXE_i_Instalator.bat`, `SprawdzIAutoWypakujZZip()` i Auto-Updater automatycznie kopiują i ustawiają ją dla skrótów (Pulpit / Menu Start / Autostart), okna, paska zadań i zasobnika na każdym komputerze.

## v2.7.0 (2026-12-30)
### Naprawa weryfikacji koszyka CDP, modal *„Pomoc i Zgłoszenia”* (zero IP/telemetrii) i profil GitHub
- **Weryfikator koszyka CDP (`worker.ps1`):**
  - Usunięto `"do koszyka"` z `exactWords` w `$JsGoCart` — naprawia błąd podwójnego dodawania produktu zamiast przejścia do koszyka (np. na `mediaexpert.pl` podwajało `319,99 zł` → `639,98 zł` i blokowało przejście do `/koszyk`).
  - Dodano obsługę modali *„Dodano do koszyka”* (`DALEJ`, `Przejdź do koszyka` — z blokadą `Wróć`, `Zamów`, `Zapłać`) oraz sprawdzanie przesłonięcia elementu przez modal (`document.elementFromPoint`).
  - Dodano `$JsIsOnCart` z fallbackiem bezpośredniej nawigacji do koszyka, polskie wzorce 404 (*„Nie mogliśmy znaleźć takiej strony”*), oczekiwanie na przejście wyszukiwarki SPA + wybór produktu po słowach kluczowych (`$JsFindProdKwTpl`), rozszerzone selektory kuponów (`data-test`, `data-cy`, `mam kod rabatowy`, `wykorzystaj kod`) i dokładniejsze komunikaty blokady `Access Denied / WAF`.
- **Nowy modal *„Pomoc i Zgłoszenia”* (`modalTryb = "feedback"`, zero zbierania IP i zero telemetrii):**
  - Pigułka **`Pomoc / Zgłoś`** i wpis w menu zasobnika — wysyła tylko to, co użytkownik sam zatwierdzi w przeglądarce (**GitHub Issues**) albo zapisuje lokalnie do `%LocalAppData%\Promo Codes Finder\Reports\*.json`.
  - Opcjonalny przełącznik dołączania logu konsoli (**domyślnie `WYŁ.`**) z maskowaniem kluczy API (w tym `glpat-`), e-maili oraz nazwy konta Windows w ścieżkach (`SanityzujLogDoRaportu`).
  - Przycisk **`✦ AI: Pomóż w problemie`** — asynchronicznie konsultuje Twoje własne skonfigurowane AI (np. lokalne Ollama).
- **Połączenie z profilem GitHub i poprawki z audytu:**
  - Nowa pigułka **`↗ Sn6000w`** w pasku statusu oraz linki do profilu i wydań w menu zasobnika (repozytorium `Sn6000w/Promo-Codes-Finder` pozostaje fabrycznie zablokowane).
  - Naprawiono `Escape` / `Enter` w kontrolkach `Edit` modali *Newsletter* i *Pomoc* (`OnWM_KeyDown`) oraz dodano szklane krawędzie `1px` highlight bevel GDI+.
- **Zweryfikowane na żywo (`2.7.0`):** `47/47` testów jednostkowych i bezpieczeństwa, `notino.pl` (`SALE` `-20%`), `x-kom.pl` (`30NASM370D` `-30%`), `sephora.pl` (dokładny komunikat `Access Denied / WAF`).

## v2.6.5 (2026-12-30)
### Naprawa krytyczna Ollama (`qwen3.5:4b` / `qwen3.5:9b`), błędów HTTP 400/404 i domen siostrzanych
- **Ollama `think: false` + `num_ctx: 8192`:** modele rozumujące (`qwen3.5:4b` / `qwen3.5:9b`) bez flagi `think: false` zwracały pusty `message.content` (cały budżet tokenów trafiał do `message.thinking`) — dodano `think: false` oraz `num_ctx: 8192` w `WyslijZapytanieAiSurowe()` i `worker.ps1` `Invoke-AiJson` *(retry bez `think` i fallback z `thinking` w `worker.ps1` uzupełnione w `v3.0.0`)*.
- **Eliminacja fałszywego „zwrócił 404” przy `HTTP 400 context length`:** `SprawdzAktywneZadaniaAI()` i `TikTestuAI()` nie traktują już słowa `"model"` w komunikacie błędu długości kontekstu jako brakującego modelu. Zamiast tego automatycznie **skracają partię do 45% i ponawiają analizę** (`ctxRetried`), a log pokazuje realny kod HTTP (np. `HTTP 400`).
- **Bezpieczne porcjowanie korpusu dla Ollama:** zmniejszono rozmiar partii z `18 000 zn. × 1` do **`6 500 zn. × 3`** (max **`2 200 zn./stronę`** z priorytetem linii `[JSON_KOD]` / `[ATTR_KOD]` / `%` / `zł` / `kod`).
- **`TikProbeOllama()`:** sprawdza przy starcie, czy zapisany model Ollama faktycznie istnieje w `/api/tags`.
- **`CzyStronaPasujeDoSklepu()`:** ścisłe granice nazwy marki w hostach i URL-ach — odrzuca siostrzane sklepy o sklejonej nazwie (np. `empikfoto.pl` dla `empik.com`), zachowując `www.empik.com` i portale typu `rabatarnia.pl/sklep/empik`.
- **Potwierdzone na żywo (`qwen3.5:4b`, `6 KB` korpus):** `4,9 s`, `1 592` tokenów, czyste JSON bez błędu `400`/`404`.

## v2.6.0 (2026-12-30)
### Wektorowa ikona koperty w modalu `Newsletter i E-mail`
- Zastąpiono wadliwy glif czcionki Unicode `✉` (`U+2709`, przesunięty w górę i wyświetlany z białą kropką w Segoe UI) ostrą, idealnie wycentrowaną **wektorową ikoną koperty GDI+** (`RysujZaokraglonyRect` + dwie linie klapy `fnDrawLine`).

## v2.5.5 (2026-12-30)
### Interaktywne potwierdzanie newslettera (kod z maila + odświeżanie strony)
- **Nowy krok 2 w szklanym modalu GDI+ `Newsletter i E-mail` (`660×612`):**
  - Pole **„Kod weryfikacji rejestracji”** (`poleNlConfirmCode`) + przycisk **`Wpisz kod`** — przekazuje kod potwierdzający z maila (OTP/aktywacji) przez tymczasowy `nl_otp.txt` (kasowany natychmiast po odczytaniu!) i wpisuje go natywnie przez CDP w widocznym oknie sklepu (`$JsNlFindOtp`).
  - Przycisk **`✓ Zaakceptowałem — odśwież`** — pyta użytkownika, czy zaakceptował już rejestrację do newslettera, a po kliknięciu **Tak** odświeża stronę sklepu (`Page.reload`, `ignoreCache: true`) i skanuje ją pod kątem wyświetlonego kodu powitalnego (`$JsNlScanWelcomeCode`); jeśli znajdzie kod, automatycznie wstawia go do pola **`3. Kod rabatowy`**.
- **Żywa sesja `newsletter_fill.ps1`:** przeglądarka pozostaje otwarta po wpisaniu e-maila (`Sesja aktywna`), obsługując wielokrotne wpisanie kodu potwierdzającego oraz odświeżanie strony (deduplikacja stanów `nlOstatniStan` i licznik `nlRefreshSeq`). Bez omijania CAPTCHA, bez hasła do poczty.

## v2.5.0 (2026-12-30)
### Naprawa dodawania produktów do koszyka + nowy szklany modal GDI+ + klikalne źródła
- **Naprawa dodawania produktów do koszyka (`empik.com` i inne duże sklepy):**
  - `$JsFindProd` rozpoznaje teraz w pierwszej kolejności **rzeczywiste adresy kart produktów** (`,p\d{5,}` Empik, `/p/\d+` x-kom, `.bhtml` RTV Euro AGD, `/dp/` Amazon, `/oferta/` Allegro, `-p-\d+` Notino/Sephora/Hebe, `/produkt/`, `/t/`, `-\d{5,}\.html`), pomijając banery `/wyprzedaz`, `/promocje`, kategorie, abonamenty (`empik-go`) i karty podarunkowe.
  - Dodano **2-etapową nawigację w `worker.ps1`**: jeśli pierwsza strona była listą/kategorią bez przycisku zakupu, automat wchodzi dalej na realną kartę produktu i dopiero dodaje go do koszyka.
  - Rozszerzono `$JsAddCart` o `data-ta="add-to-cart-btn"` / `dodaj do kosza` oraz `$JsGoCart` o `aria-label` i `data-ta*="shopping-cart"`.
- **Nowy modal GDI+ Liquid Glass Bento dla `Newsletter i E-mail`:**
  - Całkowicie zastąpiono stare systemowe okno Win32 (białe przyciski, biały ComboBox, ucięty tekst i zielona ikona `H`) spójnym, animowanym oknem **GDI+ Liquid Glass Bento** z poświatą obrysu (dodana również w modalach AI/Motyw), ikoną nagłówka, pigułką statusu `DPAPI: Zapisano`, szklanymi przyciskami wyboru poczty, ciemnymi bezramkowymi polami `Edit` i zerowym ucięciem tekstu. Nadal bez hasła i bez logowania IMAP.
- **Kopiowanie kodu + przejście do źródła jednym kliknięciem:**
  - Pigułka kodu zawiera teraz ikonę **`⧉`** — kliknięcie kopiuje kod do schowka (z logiem i banerem HUD).
  - Pasek źródła zamieniony na klikalną pigułkę **`↗ Nazwa źródła`** — kliknięcie otwiera w przeglądarce dokładną stronę, z której pochodzi kod (walidacja HTTPS/SSRF). Dodatkowe opisy z duplikatów przeniesiono na osobny przycisk **`Opisy ▾`**.

## v2.4.5 (2026-12-30)
### Weryfikacja według pełnych reguł kodu + moduł Newsletter / E-mail (bez hasła)
- **Rozbudowany analizator regulaminu (`AnalizujWarunkiKodu`):** wykrywa teraz także `memberOnly` (klub, zalogowani, Smart, Premium), `paymentMethod` (`BLIK`, `PayPo`, `Visa`, `Mastercard`, `Apple Pay`, `Google Pay`, `Klarna`, `Twisto`, `PayPal`), `excludeNote` (`z wyłączeniem ...`, `nie dotyczy ...`), `maxDiscount` (`maks. do ...`) oraz szersze wzorce `minSpend` (`co najmniej`, `od kwoty`, `minimum purchase`), `minItems` (`2za1`, `3za2`, `2+ szt`), `firstOrder` i `nonSaleOnly` (`bez wyprzedaży`, `full-price`). Zwiększono zachowany kontekst opisu do `300` znaków.
- **Weryfikator koszyka CDP zgodny z regułami (`jobs.json` + `worker.ps1`):**
  - Przekazuje pełny zestaw reguł każdego kodu (`min_spend_cur`, `non_sale_only`, `first_order`, `member_only`, `payment_method`, `exclude_note`, `requires_newsletter`, `single_use`, `free_shipping`, `user_supplied`).
  - Dla kodów **`nonSaleOnly`** najpierw wybiera produkty bez przekreślonej ceny (`<del>`, `<s>`, `-XX%`, `wyprzedaż`, `outlet`) przez nowy selektor `$JsFindProdFullPrice`.
  - Dla **`minItems > 1`** sprawdza rzeczywiste zwiększenie ilości/wartości koszyka; dla **`minSpend`** porównuje kwoty wyłącznie przy zgodnej walucie i próbuje do **10** kroków zwiększania ilości (z bezpiecznym przerwaniem przy braku przyrostu).
  - Gdy sklep odrzuci kod, którego reguły nie mogły być spełnione w automatycznym teście gościa (np. `min_spend` nieosiągnięte, `requires_app`, `requires_newsletter`, `first_order`, `member_only`, `single_use`, `non_sale_only`), zwraca uczciwy status **`condition_not_met`** z dokładnym wyjaśnieniem (zamiast błędnego `invalid`); fałszywe/nieoznaczone kody dalej zwracają `invalid`.
  - Kolejka `Zweryfikuj wszystkie` testuje najpierw uniwersalne kody webowe (także przed nieprzetestowanymi kodami z newslettera).
- **Nowy moduł `E-mail / NL` (przycisk w oknie głównym + menu zasobnika):**
  - Zapisuje **wyłącznie e-mail** (szyfrowany **Windows DPAPI** w `NewsletterEmailDpapi`, maskowany w logach jako `j***@domena.pl`). **Zero pola na hasło do poczty i zero logowania IMAP.**
  - 1-klikowe otwarcie poczty (`Gmail`, `Outlook`, `WP`, `Onet`, `Interia`, `Proton` lub własny publiczny URL `HTTPS`).
  - Opcjonalne asystowane wypełnianie formularza newslettera (`newsletter_fill.ps1`, czysty PowerShell bez Base64): otwiera sklep w widocznej przeglądarce, zatrzymuje się na CAPTCHA, prosi o **jawne potwierdzenie** przed wpisaniem e-maila i pozostawia zgody marketingowe oraz przycisk wysyłki użytkownikowi.
  - Sekcja **„Wklej kod z maila i sprawdź w koszyku”** (z przyciskiem *Ze schowka*) natychmiast dodaje kod i uruchamia weryfikację CDP w koszyku.

## v2.4.0 (2026-12-30)
### Pełny audyt kodu, zasobów, bezpieczeństwa i repozytorium
- **Bezpieczeństwo i wycieki uchwytów w `.ahk`:**
  - `ObliczSha256Pliku()`: usunięto nieużywaną zmienną `hFile` i przeniesiono `f.Close()` do bloku `finally` (brak wycieku uchwytu pliku przy błędzie `BCryptHashData`).
  - `ZaladujPodgladWeryfikacjiDoRAM()`: dodano górny limit rozmiaru obrazu (`10 MB`) oraz bezpieczne `f.Close()` w `finally`.
  - `TikSkanowania()`: dodano kontrolę `CzyBezpiecznyPublicznyUrl(finalUrl)` również **po przekierowaniu HTTP** (ochrona przed SSRF przez redirect).
  - `ZainstalujAktualizacje()` (`apply_update.ps1`): wszystkie 4 wywołania `[System.IO.File]::SetAttributes(...)` zabezpieczono blokami `try {} catch {}` (zablokowany stary `.pcf_core.ahk` nie przerywa aktualizacji).
- **Porządki i niezawodność skryptów:**
  - `ZbudujSkryptHarvestCDP()` i `ZbudujSkryptWeryfikacjiPS()`: usunięto **1 319** zbędnych wyrażeń warunkowych `((1) ? "\`n" : "")` (plik `.ahk` zmniejszony o ponad `20 KB` bez zmiany logiki).
  - `OdinstalujAplikacjeZGUI()` oraz `Odinstaluj_Promo_Codes_Finder.bat`: poprawiono cytowanie `cmd /c` (podwójne cudzysłowy zewnętrzne) i zastąpiono `timeout /t 2` poleceniem `ping -n 3 127.0.0.1 >nul` (działa niezawodnie również przy przekierowanym wejściu).
  - `Promo_Codes_Finder_Installer_2.4.0.iss`: wprowadzono procedurę `UsunKatalogiTmpPoMaski` (`FindFirst` / `FindNext` / `FindClose`; w `v3.0.0` poprawiona na `GetTempDir()`) i usunięto nieużywaną zmienną `ResultCode`.
- **Repozytorium GitHub:**
  - Uzupełniono zweryfikowaną sumę **`sha256`** w `version.json`.
  - Zaktualizowano `assets/pipeline.png` (usunięto nieaktualną etykietę CI, zastąpiono opisem `Natywny bcrypt SHA-256` i `Kod bez Base64`) oraz `assets/badges/version.png` na `v2.4.0`.
  - Odświeżono `README.md` (nagłówek weryfikacji na żywo oraz prezentacja `assets/icon.png`).

## v2.3.5 (2026-12-30)
### Czystszy, w pełni czytelny kod (mniej fałszywych alarmów heurystycznych)
- **Zero `-EncodedCommand`, zero `-ExecutionPolicy Bypass`, zero `attrib -h -s`:** usunięto wszystkie wywołania z `Promo Codes Finder 2.3.5.ahk`, `Zainstaluj_Promo_Codes_Finder.bat`, `Odinstaluj_Promo_Codes_Finder.bat` oraz `Promo_Codes_Finder_Installer_2.3.5.iss`.
- **Natywny SHA-256 przez Windows CNG (`bcrypt.dll`):** liczenie sumy kontrolnej bez uruchamiania PowerShella.
- **Czytelny kod PowerShell zamiast dużych bloków Base64:** funkcje `ZbudujSkryptHarvestCDP` i `ZbudujSkryptWeryfikacjiPS` oraz rozpakowywanie ZIP i self-updater zapisują zwykłe, jawne skrypty tekstowe (bez kodowania Base64 i bez `Get-CimInstance Win32_Process`).
- **Czyste skrypty `.bat` i `.iss`:** `Odinstaluj_Promo_Codes_Finder.bat` nie używa już w ogóle PowerShella, `Zainstaluj_Promo_Codes_Finder.bat` tworzy skróty natywnie przez `FileCreateShortcut` gdy jest AutoHotkey v2 (i wyświetla czytelny komunikat, gdy AHK nie jest zainstalowany), a `Promo_Codes_Finder_Installer_2.3.5.iss` używa natywnego `DelTree`.
- **Nowy baner GitHub:** prawdziwie zaokrąglone rogi z przezroczystością alpha (`2560×720`).

## v2.3.0 (2026-12-30)
### Weryfikator koszyka CDP i jakość ekstrakcji (2 potwierdzone sklepy na żywo)
- **Potwierdzone na żywo rabaty w prawdziwych koszykach:**
  - **`notino.pl` (`SALE`):** `268,50 zł` → **`214,80 zł`** (**`-53,70 zł` / `-20%`**), a fałszywy kod kontrolny `PCFZZZTEST999` zwrócił `Nie rozpoznano tego kodu`.
  - **`x-kom.pl` (`30NASM370D`):** `119,00 zł` → **`83,30 zł`** (**`-35,70 zł` / `-30%`**), a kody odrzucone (`50OD500LJH0N`, `PCFZZZTEST999`) zwróciły `Nie aktywowano kodu. Sprawdź poprawność kodu.`.
- **Naprawy weryfikatora koszyka:** dodano obsługę podsumowania VAT Notino (`Ceny zawierają podatek VAT`, `wartość całkowita`, `cena całkowita`), rozpoznawanie `Uwzględniony kupon` / `Zaoszczędzisz na zamówieniu`, poprawioną kolejność werdyktów (silne `invalid` jak `Nie rozpoznano tego kodu` sprawdzane przed ogólnym `condition_not_met`), usuwanie zastosowanego kuponu w wierszu Notino oraz polling `8 s`.
- **Czystsze opisy i dokładniejsze słowa kluczowe:** usunięto wycieki fragmentów HTML/JS (`document.addEventListener`, `aria-label="Zamknij okno">`, niedomknięte `<button`), dodano cięcie długich opisów na granicy słów, naprawiono fałszywe trafienie kategorii `dom` z `DOMContentLoaded` oraz odfiltrowano przymiotniki (`najtańszy`, `drugi`, `dowolny`).

## v2.2.5 (2026-12-29)
### Weryfikator koszyka CDP (testy na żywo na polskich sklepach)
- **Potwierdzony na żywo rabat:** na `x-kom.pl` kod **`30NASM370D`** realnie obniżył koszyk z **`119,00 zł`** do **`83,30 zł`** (**`-35,70 zł` / `-30%`**), a fałszywy kod kontrolny `PCFZZZTEST999` i odrzucony `50OD500LJH0N` zwróciły dokładny komunikat sklepu `Nie aktywowano kodu. Sprawdź poprawność kodu.`.
- **Polskie banery cookies (`JsCookies`):** dodano obsługę `Zgoda` (`eobuwie.pl`), `Akceptuję wszystkie` (`x-kom.pl`), `Zaakceptuj zgody` (`empik.com`) oraz dialogów RODO/GDPR po każdej nawigacji.
- **Wyszukiwarka, koszyk i SPA:** obsługa placeholderów `Czego szukasz?` (`x-kom.pl`) z natywnym wpisywaniem CDP, przycisku `Pokaż koszyk` (`eobuwie.pl`), dropdownów ilości `<select>`, detekcji soft-404 (`ta strona już nie istnieje`) + `/checkout/cart`, oczekiwania na zniknięcie spinnera SPA, blokady pustych stron anty-bot oraz limitu 2 prób przy pustym koszyku.
- **React 18/19 i panel kuponów:** obsługa układu `Kody i kupony` + przycisk `Dodaj` (`empik.com`), reset `_valueTracker` i natywne wpisywanie `Input.insertText` + zdarzenia `input`/`change`/`keyup`, bezpieczne usuwanie kuponów po teście (`×` w chipie kuponu + reset `CartReady`), separacja `ProdKey` od `CartKey` (brak podwójnego dodawania produktu) oraz dłuższy polling (`7 s`).
- **Lepsze komunikaty i prywatność:** rozszerzono wykrywanie odpowiedzi PL (`Nie aktywowano kodu`, `sprawdź poprawność`, `już wykorzystany`, `nie obejmuje`, `rabat: -`) i dodano `Cache-Control: no-store` na wywołaniach Gemini/Ollama w `worker.ps1`.

### Jakość, ekstrakcja i ranking kodów
- **Naprawione słowo kluczowe produktu (`AnalizujWarunkiKodu`):** fraza `30% na produkty Silver Monkey` wyciąga teraz **`silver monkey`** zamiast `produkty`.
- **Allowlista zweryfikowanego JSON (`fromVerifiedJson`):** prawdziwe krótkie kody promocyjne ze strukturalnych aktywnych rekordów JSON (np. `MORE`, `SNOW`) przechodzą bezpiecznie przez `WyciagnijKodyZHtml`, `PolaczDuplikatyKodow` i `FormatujSuroweKody` — przy dalszej blokadzie w szumie HTML oraz bezwzględnej blokadzie `KOD`, `TEST`, `DEMO`.
- **Inteligentniejszy ranking i UX:** wykrywanie `singleUse` (`jednorazowy`, `indywidualny`, `przypisany do konta`) oraz fraz `w apce` / `z aplikacji`, obniżenie priorytetu kodów `app-only` (`-12`), `singleUse` (`-8`) i `newsletter` (`-6`), testowanie kodów webowych w pierwszej kolejności (`btnVerifyAll`), automatyczne przełączanie sortowania na **`status`** po znalezieniu kodu **`DZIAŁA`** oraz sortowanie rabatów również po kwocie (`discountAmount`).

## v2.2.0 (2026-12-29)
### Wyszukiwanie kodów rabatowych (naprawa krytyczna)
- **Działa od razu bez klucza API:** usunięto twardą blokadę otwierającą modal konfiguracji AI — bez klucza uruchamiany jest pełny silnik hybrydowy (portale + Bing RSS + DDG Lite + sitemap + CDP Harvester), a AI (gdy skonfigurowane) wzmacnia i weryfikuje wyniki równolegle.
- **Integracja z `rabatarnia.pl/sitemap.xml` (cache sesyjny) + parser RSC escaped JSON:** prawidłowo wykrywa slugi typu `x-kom-pl`, `media-expert`, `rtv-euro-agd`, `eobuwie-pl`, `answear-com`, `komputronik-pl` i wyciąga aktywne kody (`"type":"code","status":"active"`) z pełną datą `expiresAt`.
- **Naprawiono `wskoczpokase.pl` i duże strony (do 1,6 MB):** podniesiono limit odczytu HTTP z `480 KB` na `1,6 MB`, dodano obsługę `data-copy-code\d*`, `<code>`, `<kbd>` oraz szersze okno kontekstu wstecznego (`-760` znaków) dla dat ważności `ważny do DD.MM.RRRR`.
- **Dodano parser opisów JSON-LD (`dontpayfull.com`), czysty Bing RSS (`format=rss` bez Base64 `ck/a`) oraz filtr trafności marki** (eliminuje szum typu `x.com` dla `x-kom`).
- **Lepsze filtrowanie i brak halucynacji:** dodano detekcję wygasłych kodów po sufiksie `-DDMMYY` / `-DDMM`, odrzucanie uszkodzonych ucieczek `\u01xx` (`Dou0142u0105cz`), poprawkę `JsonParse()` dla cytowań `[1]` przed `{"coupons":...}`, poprawkę prefiksu `www.` na subdomenach (`eu.puma.com`) oraz wzbogacenie kontekstu AI o wstępnie wyekstrahowane kody.
- **Ulepszony Harvester CDP:** pobiera realnie zablokowane strony (np. `pepper.pl`, `wethrift.com`, `hotdeals.com`), wykrywa polską blokadę botów i przekazuje strony również do deterministycznego ekstraktora.

### Zablokowane fabryczne repozytorium GitHub
- Usunięto możliwość zmiany adresu repozytorium aktualizacji (stała `GITHUB_REPO := "Sn6000w/Promo-Codes-Finder"`). Usunięto okno dialogowe, wpis w menu zasobnika, obsługę PPM oraz odczyt/zapis `GithubRepo` w rejestrze (stary wpis jest usuwany).

### Bezpieczeństwo
- **Windows DPAPI (`CryptProtectData` / `CryptUnprotectData`):** szyfrowanie klucza API w rejestrze (`AiApiKeyDpapi`) z automatyczną migracją i usunięciem starego jawnego `AiApiKey`.
- **Maskowanie sekretów (`SanityzujSekrety`):** ochrona konsoli, paska statusu, HUD i błędów API.
- **Usuwanie `jobs.json` natychmiast po wczytaniu** w `worker.ps1` + **usunięcie `--remote-allow-origins=*`** w obu skryptach CDP.
- **Wymuszony HTTPS + blokada SSRF** dla wszystkich połączeń zewnętrznych (HTTP tylko dla loopback Ollama `127.0.0.1`).
- **Ochrona aktualizacji:** allowlista hostów GitHub HTTPS, limit 40 MB, weryfikacja **SHA-256** (`digest` / `version.json`), bezpieczny ekstraktor ZIP z ochroną **Zip-Slip / Zip-Bomb** zamiast `Expand-Archive`.
- **Rate-limiting i limit kosztów AI:** cooldown skanu `1,5 s`, ręcznego sprawdzenia `5 s`, limit `maxTokens = 2048` (`512` dla testów), `Cache-Control: no-store`.

## v2.1.5 (2026-12-27)
- Dodano w pełni asynchroniczny auto-updater z **GitHub Releases** + fallback **`version.json`** (`Sn6000w/Promo-Codes-Finder`).
- Rozszerzono lokalny skaner aktualizacji o automatyczne sprawdzanie katalogu **`%USERPROFILE%\Downloads`** obok folderu `Promo Codes Finder Updates`.
- Dodano obsługę nazw paczek z kropkami z GitHub Releases (`Promo.Codes.Finder.X.Y.Z.zip`).
- Dodano przełącznik źródła aktualizacji (`GitHub` / `ZIP`) w pasku statusu, pozycje w menu zasobnika oraz czyszczenie plików `PCF_GH_*`.

## v2.1.0 (2026-12-27)
- Usunięto błędne `SetTimer` w `TikSkanowania()` / `TikWeryfikacji()`, uporządkowano `global`, uzupełniono `PosprzatajGrafike()`.
- Dodano obsługę dat ISO `YYYY-MM-DD`, angielskiego `D Month YYYY` oraz walidację kalendarzową w `ParsujDateWaznosci()`.
- Poprawiono `AnalizujWarunkiKodu()`, `CzyPoprawnyKodKuponu()`, `UsunTagiHtml()`, wykrywanie kodowania (`windows-1250`, `iso-8859-2`), `JsonParse()`, `JsonValBool()`, auto-heal HTTP 400 modelu i normalizację Ollama.
- W obu skryptach CDP: dynamiczny User-Agent z `Browser.getVersion`, `Norm-Cur` + zgodność waluty w `Parse-Total`, ekstrakcja `__NEXT_DATA__` / JSON-LD w Harvesterze, poprawione `/koszyk/`, filtr tabeli rozmiarów i blokada przycisków płatności.

## v2.0.5
- Wersja bazowa: 4-etapowy silnik AI wykrywania kuponów, weryfikator CDP z AI, interfejs Liquid Glass Bento GDI+, syntezator audio RAM, lokalny auto-updater oraz instalator `.iss`/`.bat`.
