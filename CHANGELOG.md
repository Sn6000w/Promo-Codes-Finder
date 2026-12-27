# Changelog

Wszystkie kolejne wersje projektu są podbijane ściśle co `+0.0.5`.

## v2.1.5 (2026-12-27)
- Dodano w pełni asynchroniczny auto-updater z **GitHub Releases** + fallback **`version.json`** (`Sn6000w/Promo-Codes-Finder`).
- Rozszerzono lokalny skaner aktualizacji o automatyczne sprawdzanie katalogu **`%USERPROFILE%\Downloads`** (najwyższy poziom) obok folderu `Promo Codes Finder Updates`.
- Dodano obsługę nazw paczek z kropkami z GitHub Releases (`Promo.Codes.Finder.X.Y.Z.zip`) w `CzyPasujeDoPaczkiAplikacji()`.
- Dodano przełącznik źródła aktualizacji (`GitHub` / `ZIP`) w pasku statusu, pozycje w menu zasobnika oraz okno konfiguracji repozytorium GitHub.
- Dodano czyszczenie tymczasowych plików `PCF_GH_*` oraz zatrzymywanie zapytań GitHub przy zamykaniu aplikacji.
- Utworzono repozytorium GitHub z pipeline wydań `.github/workflows/release.yml`, `version.json`, `.gitattributes`, `.gitignore` i `README.md`.

## v2.1.0 (2026-12-27)
- Usunięto błędne `SetTimer` w `TikSkanowania()` / `TikWeryfikacji()`, uporządkowano `global`, uzupełniono `PosprzatajGrafike()`.
- Dodano obsługę dat ISO `YYYY-MM-DD`, angielskiego `D Month YYYY` oraz walidację kalendarzową w `ParsujDateWaznosci()`.
- Ujednolicono obsługę metadanych i dat AI w `PolaczDuplikatyKodow()` i `FormatujSuroweKody()`.
- Poprawiono `AnalizujWarunkiKodu()` (granica słowa przed `od`, wykluczenie `%`/`produkt`/`szt`), `CzyPoprawnyKodKuponu()`, `UsunTagiHtml()` oraz wykrywanie kodowania znaków (`windows-1250`, `iso-8859-2`) w `WyciagnijTekstUTF8ZResponse()`.
- Wzmocniono `JsonParse()` (`<think>`, bloki `json`), dodano `JsonValBool()`, dopasowanie po granicach znaków w `PrzetworzOdpowiedzAI()`, `maxTokens = 512` dla testów AI, auto-heal HTTP 400 modelu, normalizację `/api/(chat|tags)` dla Ollama i fallback tekstowy w `WyciagnijBladApiAI()`.
- Poprawiono `UruchomHarvestCDP()` dla zagranicznych sklepów (`Wethrift` / `DontPayFull`), `NormalizujKluczUrl()`, regex DDG Lite, przekierowania `req.Option[1]` oraz limit 1 partii dla Ollama.
- W obu skryptach CDP (PowerShell/JS): dynamiczny User-Agent z `Browser.getVersion`, `Norm-Cur` + sprawdzanie zgodności waluty w `Parse-Total`, ekstrakcja `__NEXT_DATA__` / JSON-LD w Harvesterze, poprawione `/koszyk/` w `JsGoCart`, filtr tabeli rozmiarów w `JsAddCart` i pełna blokada przycisków płatności w `JsAiClickIdxTpl`.
- Drobne poprawki bezpieczeństwa i wykrywania rejestru AHK w `.iss` oraz `.bat`.

## v2.0.5
- Wersja bazowa: 4-etapowy silnik AI wykrywania kuponów, weryfikator CDP z AI, interfejs Liquid Glass Bento GDI+, syntezator audio RAM, lokalny auto-updater oraz instalator `.iss`/`.bat`.
