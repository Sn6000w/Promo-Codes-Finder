#Requires AutoHotkey v2.0
#SingleInstance Off
Persistent(true)
SetWinDelay 0

APP_NAME := "Promo Codes Finder"
APP_VERSION := "3.0.0"
APP_EDITION := ""
GITHUB_REPO := "Sn6000w/Promo-Codes-Finder"
GITHUB_PROFILE_URL := "https://github.com/Sn6000w"
GITHUB_RELEASES_URL := "https://github.com/Sn6000w/Promo-Codes-Finder/releases"
GITHUB_ISSUES_NEW_URL := "https://github.com/Sn6000w/Promo-Codes-Finder/issues/new"
APP_TITLE := APP_NAME " " APP_VERSION
ICON_FILENAME := "promo_codes_finder.ico"

; ============================================================
; ODCZYT ARGUMENTÓW STARTU (/tray = tło, /reload = przeładowanie)
; ============================================================
startWTray := false
startZReload := false
for arg in A_Args {
    if (arg = "/tray" || arg = "-tray")
        startWTray := true
    else if (arg = "/reload" || arg = "-reload")
        startZReload := true
}

; Jeśli uruchomiono .ahk prosto z podglądu ZIP w %TEMP% — automatycznie rozpakuj do %LOCALAPPDATA% i uruchom!
if (!A_IsCompiled && SprawdzIAutoWypakujZZip()) {
    ExitApp()
}

if (A_IsCompiled && UruchomNowszySkryptJesliIstnieje()) {
    ExitApp()
}

if startZReload
    Sleep 350

; ============================================================
; POJEDYNCZA INSTANCJA (AUTO-PODMIANA STARSZYCH WERSJI)
; ============================================================
if ObsluzIstniejaceInstancje() {
    ExitApp()
}

PosprzatajSmieciPoUpdate()

; Oddzielenie ikony aplikacji na pasku zadań Windows od ogólnej ikony AutoHotkey
try DllCall("shell32\SetCurrentProcessExplicitAppUserModelID", "wstr", "PromoCodesFinder.DesktopApp.1")

; ============================================================
; KONFIGURACJA W REJESTRZE (ZERO PLIKÓW OBOK .EXE)
; ============================================================
regUstawienia := "HKCU\Software\Promo_Codes_Finder"
nazwaFolderuUpdate := "Promo Codes Finder Updates"
folderAktualizacji := ""
try folderAktualizacji := Trim(RegRead(regUstawienia, "FolderAktualizacji"))
if (folderAktualizacji = "")
    folderAktualizacji := EnvGet("USERPROFILE") "\Downloads\" nazwaFolderuUpdate

ostatniSprawdzonyPlik := ""
autoUpdateWToku := false
optUpdateZrodlo := "github" ; "github" (fabryczne repo: Sn6000w/Promo-Codes-Finder + lokalne Pobrane) lub "zip"
ghAsyncReq := 0
ghAsyncGen := 0
ghAsyncStart := 0
ghAsyncFaza := ""
ghAsyncRecznie := false
ghAsyncVer := ""
ghAsyncUrl := ""
ghAsyncExt := ""
ghAsyncSha256 := ""
ostatniCheckGitHubTick := 0
ostatniManualGhTick := 0
ostatniSkanStartTick := 0
updAnimTryb := "" ; "", "check", "found", "done"
updAnimT := 0.0
updAnimPhase := 0.0
updVis := 0.0
updOczekujacyPlik := ""
updOczekujacaWersja := ""

; Ikona aplikacji (.ico obok pliku lub zasób z .exe)
ikonaSciezka := ZnajdzPlikIkony()
if !A_IsCompiled {
    if (ikonaSciezka != "" && FileExist(ikonaSciezka)) {
        try TraySetIcon(ikonaSciezka)
    } else if CzyHostSkompilowany() {
        try TraySetIcon(A_AhkPath, 1)
    }
}

; Opcje aplikacji i motywu
optAiTryb := true
optAiWeb := true
optAiCdp := true
optAiCdpFetch := true
aiProvider := "gemini" ; "gemini", "openai", "groq", "openrouter", "ollama", "custom"
aiApiKey := ""
aiModel := "gemini-3.5-flash-lite"
aiBaseUrl := ""
aiOllamaDostepne := false
aiOllamaModele := []
aiLiveModele := Map()
aiTestTask := 0
aiOllamaProbeReq := 0
aiTestStatus := ""
aiTestKolor := 0xFF94A3B8
aiKeyWidoczny := false
aiModProvider := "gemini"
aiModWeb := true
aiModCdp := true
aiModCdpFetch := true
aiEditsWidoczne := false
aiOczekujaceZapytanie := ""

optWszystkieStrony := true
optLaczDuplikaty := true
optWidocznaPrzegl := true
optAutoUpdate := true
optAutostart := false
optHud := true
optDzwiekiUI := true
newsletterEmail := ""
newsletterWebmail := "gmail" ; "gmail", "outlook", "wp", "onet", "interia", "proton", "custom"
newsletterWebmailUrl := ""
optNewsletterAssist := false
nlEditsWidoczne := false
nlModWebmail := "gmail"
nlModAssist := false
nlModStatus := ""
nlModStatusKolor := 0xFF94A3B8
nlAktKat := ""
nlAktPid := 0
nlAktDomena := ""
nlOstatniStan := ""
nlSesjaAktywna := false
nlRefreshSeq := 0
kodySrcMap := Map()
optMotyw := "aurora" ; "aurora", "emerald", "crimson", "arctic", "custom"
customAccent1 := 0xFFEC4899
customAccent2 := 0xFF22D3EE
customStyl := 2 ; 1=Subtelny, 2=Zrównoważony, 3=Żywy
customPrzezr := 0 ; 0..55% przezroczystość okna i szkła dla motywu Własny

; Ostatnie / popularne sklepy (8 kafelków szybkiego wyboru)
ostatnieSklepy := [
    "zalando.pl", "x-kom.pl", "mediaexpert.pl", "empik.com",
    "nike.com", "sephora.pl", "allegro.pl", "amazon.pl"
]

; Stan wyszukiwarki kodów rabatowych
aktualnySklep := 0
listaKodow := []
suroweKody := []
wybranyKod := ""
aktywnyFiltr := "all" ; "all", "valid", "unverified", "invalid"
aktywneSort := "confidence" ; "confidence", "status", "sources", "discount"
rozwinAltKody := Map()

statStrony := 0
statDuplikaty := 0
statSurowe := 0
statUnikalne := 0

skanWToku := false
skanAnulowany := false
skanFaza := "idle" ; "idle", "discover", "crawl", "cdp_harvest", "ai_analyze"
skanKolejka := []
skanOdkryteUrl := Map()
skanAktywne := []
skanOdkrywacze := []
skanKorpus := []
skanAiZadania := []
skanCdpKat := ""
skanCdpPid := 0
skanCdpStartTick := 0
skanCdpUzyte := false
skanTrybAI := false
skanSitemapReq := 0
skanZablokowaneUrl := []
rabatarniaSlugMap := Map()
rabatarniaSitemapLoaded := false
statAiWykryte := 0
statAiOdrzucone := 0
skanMaxRownoleglych := 8
skanPrzeszukano := 0
skanLacznie := 0
skanBranSlug := ""

; Stan automatycznego weryfikatora (Edge/Chrome CDP w tle)
weryfWToku := false
weryfAnulowana := false
weryfKat := ""
weryfPid := 0
weryfStatusTekst := "Bezczynny"
weryfKrokTekst := ""
weryfOdczytaneWyniki := Map()
weryfOstatniPodgladRozm := 0
weryfOstatniPodgladCzas := ""
weryfOstatniStateTekst := ""
weryfBiezacyKod := ""
weryfBiezacyIdx := 0
weryfLacznie := 0
pVerifyBmp := 0
verifyThumbAnim := 1.0

; Przewijanie listy kodów i konsoli
kodyScroll := 0.0
animKodyScroll := 0.0
kodyMaxScroll := 0.0
kodyHitboxes := []

; Status bar
bazaStatusTekst := "Gotowy • Wpisz nazwę lub domenę sklepu (działa od razu, AI opcjonalnie wzmacnia wyniki)"
bazaStatusKolor := 0xFF34D399
animStatusKolor := 0xFF34D399
ostatniStatusTekst := bazaStatusTekst
statusAnim := 1.0

; Syntetyzowane w RAM dźwięki UI (ZERO plików .wav na dysku)
dzwiekiWav := Map()
dzwiekiInitIdx := 0
audioVoices := []
audioVoiceIdx := 0

; HUD Toast GDI+
hudGui := 0
hudTekst := ""
hudKolor := 0xFF34D399
hudAlpha := 0.0
hudSlide := 1.0
hudSlideVel := 0.0
hudLastTime := 0.0
hudFaza := "idle"
hudHoldDo := 0.0
hudMemDC := 0, hudMemBM := 0, hudOldBM := 0, pHudG := 0, hudBufW := 0, hudBufH := 0
pHudPath := 0, pHudBrush := 0, pHudPen := 0

; Konsola zdarzeń
logLista := []
logMax := 120
logScroll := 0
animLogScroll := 0.0
logEntryAnim := 1.0

; Precyzyjny zegar 1ms + QPC
szybkiTimerAktywny := false
qpcFreq := 0.0
DllCall("QueryPerformanceFrequency", "int64*", &qpcFreqInt := 0)
qpcFreq := (qpcFreqInt > 0) ? (qpcFreqInt + 0.0) : 1000.0

oknoZmaksymalizowane := false
oknoOtwarte := false
oknoZminimalizowane := false
oknoPrzeciagane := false
winAnimTryb := "idle"
winAnimT := 1.0
lastWinY := -99999
lastWinAlpha := -1
winBazX := 0
winBazY := 0
winMaPozycje := false
animLastTime := 0.0

WczytajUstawienia()
SynchronizujAutostart()
A_IconHidden := false

; ============================================================
; MENU ZASOBNIKA SYSTEMOWEGO (TRAY)
; ============================================================
menuHud := "Powiadomienia HUD (róg ekranu)"
menuDzwieki := "Efekty dźwiękowe UI"
menuAutoUpd := "Automatyczne sprawdzanie aktualizacji"
menuUpdSrc := "Aktualizacje z GitHub (domyślne)"
menuAutostart := "Autostart z Windows (/tray)"

A_TrayMenu.Delete()
A_TrayMenu.Add("Otwórz " APP_TITLE, (*) => PokazOknoPlynnie())
A_TrayMenu.Add()
A_TrayMenu.Add(menuHud, (*) => PrzelaczOpcje("hud"))
A_TrayMenu.Add(menuDzwieki, (*) => PrzelaczOpcje("dzwieki"))
A_TrayMenu.Add(menuAutoUpd, (*) => PrzelaczOpcje("autoupdate"))
A_TrayMenu.Add(menuUpdSrc, (*) => PrzelaczZrodloAktualizacji())
A_TrayMenu.Add(menuAutostart, (*) => PrzelaczOpcje("autostart"))
A_TrayMenu.Add()
A_TrayMenu.Add("Konfiguracja silnika AI...", (*) => OtworzKonfiguratorAI())
A_TrayMenu.Add("Newsletter i e-mail...", (*) => OtworzModalNewsletter())
A_TrayMenu.Add("Kreator własnego motywu...", (*) => OtworzKreatorMotywu())
A_TrayMenu.Add("Asystent / Diagnoza / Zgłoś błąd...", (*) => OtworzModalFeedback("assistant"))
A_TrayMenu.Add()
A_TrayMenu.Add("Sprawdź aktualizacje", (*) => SprawdzAktualizacje(true))
A_TrayMenu.Add("Otwórz profil GitHub (Sn6000w)", (*) => OtworzProfilGitHub())
A_TrayMenu.Add("Lista zmian (wszystkie wydania GitHub)...", (*) => OtworzOknoChangelogPCF())
A_TrayMenu.Add("Otwórz wydania na GitHub", (*) => OtworzWydaniaGitHub())
A_TrayMenu.Add("Zmień folder aktualizacji", (*) => WybierzFolderAktualizacjiGUI())
A_TrayMenu.Add("Napraw skróty (Pulpit / Menu Start)", (*) => NaprawSkrotyAplikacji())
A_TrayMenu.Add()
A_TrayMenu.Add("Przeładuj", (*) => PrzeladujAplikacje())
A_TrayMenu.Add("Odinstaluj całkowicie...", (*) => OdinstalujAplikacjeZGUI())
A_TrayMenu.Add("KILL — Zamknij całkowicie", (*) => ZabijProcesNatychmiast(false))
A_TrayMenu.Default := "Otwórz " APP_TITLE
A_TrayMenu.ClickCount := 1

; ============================================================
; SILNIK GRAFICZNY GDI+ (BENTO UI + 5 MOTYWÓW + 60-144 FPS)
; ============================================================
logW := 1120
logH := 820
scale := A_ScreenDPI / 96.0
MonitorGetWorkArea(MonitorGetPrimary(), &monL0, &monT0, &monR0, &monB0)
stdW := Min(Round(logW * scale), Round((monR0 - monL0) * 0.94))
stdH := Min(Round(logH * scale), Round((monB0 - monT0) * 0.92))
physW := stdW
physH := stdH
bufCapW := 0
bufCapH := 0
oknoWarstwaAktywna := false
uiScale := scale
uiOffX := 0.0
uiOffY := 0.0
uiW := logW + 0.0
uiH := logH + 0.0
ui := 0
ostatniEditFontPt := 10.0

; Kreator własnego motywu GDI+
modalTryb := ""
modalZamykanie := false
modalAnim := 0.0
modalHoverId := ""
modalHoverAnim := Map()
modalHitboxes := []
modalCardRect := { x: 0, y: 0, w: 0, h: 0 }
modalSwatches := [
    0xFFA855F7, 0xFFEC4899, 0xFFF43F5E, 0xFFF97316, 0xFFF59E0B, 0xFF10B981,
    0xFF14B8A6, 0xFF06B6D4, 0xFF38BDF8, 0xFF3B82F6, 0xFF6366F1, 0xFFE2E8F0
]
modalDuety := [
    { nazwa: "Neon",     c1: 0xFFEC4899, c2: 0xFF22D3EE },
    { nazwa: "Sunset",   c1: 0xFFF97316, c2: 0xFFEC4899 },
    { nazwa: "Cyber",    c1: 0xFFA855F7, c2: 0xFF10B981 },
    { nazwa: "Gold",     c1: 0xFFF59E0B, c2: 0xFFEF4444 },
    { nazwa: "Ocean",    c1: 0xFF0EA5E9, c2: 0xFF6366F1 },
    { nazwa: "Sakura",   c1: 0xFFF472B6, c2: 0xFF818CF8 },
    { nazwa: "Amethyst", c1: 0xFF9333EA, c2: 0xFF38BDF8 },
    { nazwa: "Mint",     c1: 0xFF10B981, c2: 0xFF38BDF8 },
    { nazwa: "Magma",    c1: 0xFFF43F5E, c2: 0xFFF59E0B },
    { nazwa: "Frost",    c1: 0xFF60A5FA, c2: 0xFFC084FC }
]
modC1 := customAccent1
modC2 := customAccent2
modAnimC1 := customAccent1
modAnimC2 := customAccent2
modStyl := customStyl
modPrzezr := customPrzezr
modAnimPrzezr := customPrzezr + 0.0
przeciaganyModPrzezr := false
modPrzezrTrack := { x: 0.0, w: 200.0 }
modOrigMotyw := optMotyw
modOrigC1 := customAccent1
modOrigC2 := customAccent2
modOrigStyl := customStyl
modOrigPrzezr := customPrzezr

gdipToken := 0
gdipLoaded := false
memDC := 0, memBM := 0, memOldBM := 0, pG := 0
bgDC := 0, bgBM := 0, bgOldBM := 0, pBgG := 0
bgPrevDC := 0, bgPrevBM := 0, bgPrevOldBM := 0
pSharedBrush := 0, pSharedPen := 0, pSharedPath := 0
gRcBuf := Buffer(16, 0), gPt1Buf := Buffer(8, 0), gPt2Buf := Buffer(8, 0)
pCardRightPath := 0
pPreviewClipPath := 0
pListClipPath := 0
pConsoleClipPath := 0
pLogoBmp := 0
cursorSprite := 0
hWinIconSmall := 0
hWinIconBig := 0

bokehMotes := [
    { bx: 0.09, by: 0.18, r: 2.0, sp: 0.018, ph: 0.4 },
    { bx: 0.24, by: 0.74, r: 2.4, sp: 0.014, ph: 1.7 },
    { bx: 0.41, by: 0.32, r: 1.8, sp: 0.020, ph: 2.9 },
    { bx: 0.57, by: 0.84, r: 2.2, sp: 0.016, ph: 4.1 },
    { bx: 0.72, by: 0.22, r: 2.0, sp: 0.021, ph: 5.2 },
    { bx: 0.86, by: 0.64, r: 2.5, sp: 0.013, ph: 0.9 },
    { bx: 0.16, by: 0.48, r: 1.9, sp: 0.019, ph: 3.5 },
    { bx: 0.92, by: 0.34, r: 2.1, sp: 0.015, ph: 2.1 }
]

; Wskaźniki funkcji natywnych GDI+ / GDI32 / User32
fnFillPath := 0, fnDrawPath := 0, fnResetPath := 0, fnAddPathArc := 0, fnClosePathFigure := 0
fnSetSolidFillColor := 0, fnSetPenColor := 0, fnSetPenWidth := 0, fnDrawString := 0
fnFillEllipse := 0, fnDrawEllipse := 0, fnDrawImageRect := 0, fnDrawLine := 0, fnDrawBezier := 0
fnGraphicsClear := 0, fnCreateLineBrush := 0, fnDeleteBrush := 0, fnSetClipPath := 0, fnResetClip := 0
fnResetWorldTransform := 0, fnScaleWorldTransform := 0
fnBitBlt := 0, fnAlphaBlend := 0, fnFillRect := 0, fnGetDC := 0, fnReleaseDC := 0
renderWToku := false
zapisanoPrzyWyjsciu := false
ostatniInterwalAnim := 0
czcionki := Map()
formaty := Map()

wavePhase := 0.0
auroraPhase := 0.0
uiReveal := 1.0
hoveredId := ""
myszSledzona := false
mouseLX := -999.0
mouseLY := -999.0
smoothMouseX := -999.0
smoothMouseY := -999.0
cursorGlowAlpha := 0.0
clickX := 0.0
clickY := 0.0
clickPulse := 0.0
scanVis := 0.0
scanPhase := 0.0
themeMix := 1.0
palStart := 0
palCel := 0

velTgl := Map(
    "ai", 0.0, "aiweb", 0.0,
    "wszystkie", 0.0, "duplikaty", 0.0, "przegl", 0.0,
    "hud", 0.0, "dzwieki", 0.0, "autoupdate", 0.0
)
animTgl := Map(
    "ai",         optAiTryb ? 1.0 : 0.0,
    "aiweb",      optAiWeb ? 1.0 : 0.0,
    "wszystkie",  optWszystkieStrony ? 1.0 : 0.0,
    "duplikaty",  optLaczDuplikaty ? 1.0 : 0.0,
    "przegl",     optWidocznaPrzegl ? 1.0 : 0.0,
    "hud",        optHud ? 1.0 : 0.0,
    "dzwieki",    optDzwiekiUI ? 1.0 : 0.0,
    "autoupdate", optAutoUpdate ? 1.0 : 0.0
)

animHover := Map(
    "btnVersion", 0.0, "btnMotyw", 0.0, "btnMotywEdit", 0.0, "btnNewsletter", 0.0, "btnAiConfig", 0.0,
    "navDeep", 0.0, "navAutoUpd", 0.0,
    "btnMin", 0.0, "btnMax", 0.0, "btnCloseBg", 0.0, "btnKill", 0.0,
    "btnHelpReport", 0.0, "btnGhProfile", 0.0, "btnUpdateSrc", 0.0, "btnUpdateDir", 0.0, "btnUpdate", 0.0,
    "btnClear", 0.0, "btnSearch", 0.0, "btnVerifyAll", 0.0,
    "store1", 0.0, "store2", 0.0, "store3", 0.0, "store4", 0.0,
    "store5", 0.0, "store6", 0.0, "store7", 0.0, "store8", 0.0,
    "optAiTryb", 0.0, "optAiWeb", 0.0, "optWszystkie", 0.0, "optDuplikaty", 0.0, "optPrzegl", 0.0, "optHud", 0.0, "optDzwieki", 0.0,
    "fltAll", 0.0, "fltValid", 0.0, "fltUnv", 0.0, "fltInv", 0.0,
    "btnSort", 0.0, "btnCopyList", 0.0,
    "btnLogCopy", 0.0, "btnLogClear", 0.0
)

hitboxes := []

; Główne okno aplikacji (+0x02000000 = WS_CLIPCHILDREN, żeby kontrolka Edit nie migała!)
okno := Gui("-Caption +Border +MaximizeBox +MinimizeBox -DPIScale +0x02000000", APP_TITLE)
lastWinAlpha := 255
okno.BackColor := "060713"
try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", okno.Hwnd, "int", 33, "int*", 2, "int", 4)
ZastosujIkoneOkna(okno.Hwnd)

okno.SetFont("s10 Norm", "Segoe UI")
poleSklep := okno.Add("Edit", Format("x{} y{} w{} h{} -E0x200 Background0B112B cF1F5F9",
    Round(48 * scale), Round(142 * scale), Round(360 * scale), Round(22 * scale)), "")
try DllCall("SendMessageW", "ptr", poleSklep.Hwnd, "uint", 0x1501, "ptr", 1, "wstr", "Wpisz domenę lub nazwę sklepu (np. zalando.pl, x-kom.pl, nike.com)...")

poleAiKey := okno.Add("Edit", "x0 y0 w10 h10 -E0x200 Password Hidden Background0B112B cF1F5F9", "")
poleAiModel := okno.Add("Edit", "x0 y0 w10 h10 -E0x200 Hidden Background0B112B cF1F5F9", "")
poleAiUrl := okno.Add("Edit", "x0 y0 w10 h10 -E0x200 Hidden Background0B112B cF1F5F9", "")
try DllCall("SendMessageW", "ptr", poleAiKey.Hwnd, "uint", 0x1501, "ptr", 1, "wstr", "Wklej klucz API dostawcy AI (szyfrowany lokalnie przez Windows DPAPI)")
try DllCall("SendMessageW", "ptr", poleAiModel.Hwnd, "uint", 0x1501, "ptr", 1, "wstr", "Nazwa modelu AI (np. gemini-3.5-flash-lite)")
try DllCall("SendMessageW", "ptr", poleAiUrl.Hwnd, "uint", 0x1501, "ptr", 1, "wstr", "Endpoint API (domyślny lub własny URL)")

poleNlEmail := okno.Add("Edit", "x0 y0 w10 h10 -E0x200 Hidden Background0B112B cF1F5F9", "")
poleNlUrl := okno.Add("Edit", "x0 y0 w10 h10 -E0x200 Hidden Background0B112B cF1F5F9", "")
poleNlStore := okno.Add("Edit", "x0 y0 w10 h10 -E0x200 Hidden Background0B112B cF1F5F9", "")
poleNlConfirmCode := okno.Add("Edit", "x0 y0 w10 h10 -E0x200 Hidden Background0B112B cF1F5F9", "")
poleNlCode := okno.Add("Edit", "x0 y0 w10 h10 -E0x200 Hidden Uppercase Background0B112B cF1F5F9", "")
try DllCall("SendMessageW", "ptr", poleNlEmail.Hwnd, "uint", 0x1501, "ptr", 1, "wstr", "twoj.email@domena.pl (szyfrowany Windows DPAPI — bez hasła)")
try DllCall("SendMessageW", "ptr", poleNlUrl.Hwnd, "uint", 0x1501, "ptr", 1, "wstr", "Własny publiczny URL poczty HTTPS (tylko dla „Własny”)")
try DllCall("SendMessageW", "ptr", poleNlStore.Hwnd, "uint", 0x1501, "ptr", 1, "wstr", "Domena lub URL sklepu (np. empik.com, notino.pl)")
try DllCall("SendMessageW", "ptr", poleNlConfirmCode.Hwnd, "uint", 0x1501, "ptr", 1, "wstr", "Kod potwierdzający z maila (np. 482910)")
try DllCall("SendMessageW", "ptr", poleNlCode.Hwnd, "uint", 0x1501, "ptr", 1, "wstr", "Wklej kod otrzymany w mailu (np. WELCOME10)")

poleFbStore := okno.Add("Edit", "x0 y0 w10 h10 -E0x200 Hidden Background0B112B cF1F5F9", "")
poleFbMsg := okno.Add("Edit", "x0 y0 w10 h10 -E0x200 Hidden Multi WantReturn VScroll Background0B112B cF1F5F9", "")
try DllCall("SendMessageW", "ptr", poleFbStore.Hwnd, "uint", 0x1501, "ptr", 1, "wstr", "Domena sklepu (opcjonalnie, np. empik.com)")
try DllCall("SendMessageW", "ptr", poleFbMsg.Hwnd, "uint", 0x1501, "ptr", 1, "wstr", "Opisz problem, brak kodu lub pomysł (nie wpisuj haseł ani kluczy API)...")
fbEditsWidoczne := false
fbAttachLog := false
fbStatus := ""
fbStatusKolor := 0xFF94A3B8
fbAiAnswer := ""
fbAiTask := 0
fbAiGen := 0
fbTab := "assistant"
fbDiagRows := []

okno.OnEvent("Close", (*) => SchowajDoTla(false))

InicjalizujGrafike()
SetTimer(InicjalizujDzwiekiUIKrok, 20)
DopasujKontrolkiEdit()
ZastosujMotyw()
OdswiezMenuTray()
try DirCreate(folderAktualizacji)
SetTimer(() => PosprzatajStarePaczkiUpdate(true), -1200)
SetTimer(SprawdzOllamaAsyncStart, -1400)
SetTimer(() => SprawdzAktualizacje(false), -4000)
SetTimer(SprawdzAktualizacje, 30000)

OnMessage(0x0709, OnWM_WakeUp)
OnMessage(0x070A, OnWM_ReplaceSelf)
OnMessage(0x0024, OnWM_GetMinMaxInfo)
OnMessage(0x0100, OnWM_KeyDown)
OnMessage(0x000F, OnWM_Paint)
OnMessage(0x0014, OnWM_EraseBkgnd)
OnMessage(0x0003, OnWM_Move)
OnMessage(0x0005, OnWM_Size)
OnMessage(0x0231, OnWM_EnterSizeMove)
OnMessage(0x0232, OnWM_ExitSizeMove)
OnMessage(0x0200, OnWM_MouseMove)
OnMessage(0x02A3, OnWM_MouseLeave)
OnMessage(0x0201, OnWM_LButtonDown)
OnMessage(0x0203, OnWM_LButtonDown)
OnMessage(0x0202, OnWM_LButtonUp)
OnMessage(0x0204, OnWM_RButtonDown)
OnMessage(0x0215, OnWM_CaptureChanged)
OnMessage(0x020A, OnWM_MouseWheel)
OnMessage(0x0020, OnWM_SetCursor)
OnExit(PosprzatajGrafike)

LogujZdarzenie("OK", "Uruchomiono " APP_TITLE " — gotowy do wyszukiwania kodów rabatowych")

if !startWTray
    PokazOknoPlynnie()

; ============================================================
; AUTO-WYPAKOWYWANIE ZIP (GDY URUCHOMIONO PROSTO Z PODGLĄDU ZIP)
; ============================================================
SprawdzIAutoWypakujZZip() {
    global APP_NAME, APP_VERSION, ICON_FILENAME
    ; Jeśli skrypt odpalono z podglądu ZIP w folderze tymczasowym Eksploratora (np. %TEMP%\Temp1_Promo Codes Finder...)
    if !(InStr(StrLower(A_ScriptDir), StrLower(A_Temp)) && !FileExist(A_ScriptDir "\Zainstaluj_Promo_Codes_Finder.bat")) {
        return false
    }

    szukKaty := [
        EnvGet("USERPROFILE") "\Downloads",
        EnvGet("USERPROFILE") "\Downloads\Promo Codes Finder Updates",
        A_Desktop,
        A_MyDocuments
    ]
    try {
        regUpd := Trim(RegRead("HKCU\Software\Promo_Codes_Finder", "FolderAktualizacji"))
        if (regUpd != "" && DirExist(regUpd)) {
            szukKaty.Push(regUpd)
        }
    }

    znalezionyZip := ""
    najCzas := ""
    najAdmin := false
    for kat in szukKaty {
        if !DirExist(kat) {
            continue
        }
        for patZ in ["\Promo Codes Finder " APP_VERSION "*.zip", "\Promo.Codes.Finder." APP_VERSION "*.zip"] {
            Loop Files, kat . patZ {
                isAdm := CzyPaczkaAdmin(A_LoopFileName)
                if ((isAdm && !najAdmin) || (isAdm = najAdmin && StrCompare(A_LoopFileTimeModified, najCzas) > 0)) {
                    najCzas := A_LoopFileTimeModified
                    znalezionyZip := A_LoopFileFullPath
                    najAdmin := isAdm
                }
            }
        }
    }
    if (znalezionyZip = "") {
        return false
    }

    celKat := EnvGet("LOCALAPPDATA") "\" APP_NAME
    try {
        DirCreate(celKat)
    }
    if !BezpiecznieRozpakujZip(znalezionyZip, celKat) {
        return false
    }

    docAhk := celKat "\" APP_NAME " " APP_VERSION ".ahk"
    if !FileExist(docAhk) {
        return false
    }

    UsunUszkodzonyCoreAhk(celKat "\.pcf_core.ahk")
    UsunUszkodzonyCoreAhk(A_Desktop "\.pcf_core.ahk")

    icoCel := FileExist(celKat "\" ICON_FILENAME) ? (celKat "\" ICON_FILENAME) : ""
    try {
        FileCreateShortcut(A_AhkPath, A_Desktop "\" APP_NAME ".lnk", celKat, '"' docAhk '"', APP_NAME, icoCel)
    }
    try {
        Run('"' A_AhkPath '" "' docAhk '"')
        return true
    }
    return false
}

; ============================================================
; MOTYWY KOLORYSTYCZNE UI (AURORA / EMERALD / CRIMSON / ARCTIC / WŁASNY)
; ============================================================
PobierzDoceloweAlfaOkna() {
    global optMotyw, customPrzezr
    if (optMotyw != "custom" || customPrzezr <= 0)
        return 255
    return Clamp(Round(255.0 * (100.0 - Clamp(customPrzezr, 0, 55)) / 100.0), 110, 255)
}

PobierzPaleteMotywu() {
    global optMotyw, customAccent1, customAccent2, customStyl, customPrzezr
    switch optMotyw {
        case "emerald":
            return {
                nazwa: "Emerald",
                bg1: 0xFF030B0A, bg2: 0xFF071F1D,
                dwmBorder: 0x0081B910,
                orb1: 0x9C10B981, orb2: 0x8A06B6D4, orb3: 0x7C14B8A6, orb4: 0x6E34D399,
                accent1: 0xFF10B981, accent2: 0xFF22D3EE, accent3: 0xFF6EE7B7,
                y1a: 0xD210B981, y1b: 0xD214B8A6, y2a: 0x9E043B2E, y2b: 0x9E074A45, yAccent: 0xFF34D399,
                r1a: 0xD20EA5E9, r1b: 0xD206B6D4, r2a: 0x9E072D4A, r2b: 0x9E0A3D52, rAccent: 0xFF38BDF8,
                l1a: 0xD214B8A6, l1b: 0xD222C55E, l2a: 0x9E063532, l2b: 0x9E084028, lAccent: 0xFF2DD4BF,
                autoAccent: 0xFF34D399,
                cardBg: 0xA8051415, cardBorder: 0x5E34D399, glassBg: 0x72061A1C, trackBg: 0x6C0C2C2E, inputBg: 0xFF071A1C,
                toggleOn: 0xFF10B981, wave1: 0x6210B981, wave2: 0x6206B6D4, waveCore: 0xB06EE7B7
            }
        case "crimson":
            return {
                nazwa: "Crimson",
                bg1: 0xFF0E040A, bg2: 0xFF220816,
                dwmBorder: 0x005E3FF4,
                orb1: 0x9CF43F5E, orb2: 0x8AFB923C, orb3: 0x7CC026D3, orb4: 0x6EEC4899,
                accent1: 0xFFF43F5E, accent2: 0xFFFB923C, accent3: 0xFFFDA4AF,
                y1a: 0xD2F43F5E, y1b: 0xD2E11D48, y2a: 0x9E4D0A22, y2b: 0x9E610F2E, yAccent: 0xFFFB7185,
                r1a: 0xD2F97316, r1b: 0xD2FB923C, r2a: 0x9E501A08, r2b: 0x9E61230D, rAccent: 0xFFFB923C,
                l1a: 0xD2C026D3, l1b: 0xD2EC4899, l2a: 0x9E410A38, l2b: 0x9E540D3E, lAccent: 0xFFF472B6,
                autoAccent: 0xFFFB923C,
                cardBg: 0xA8180712, cardBorder: 0x60FB7185, glassBg: 0x72200A18, trackBg: 0x6C381326, inputBg: 0xFF1E0A16,
                toggleOn: 0xFFF43F5E, wave1: 0x62F43F5E, wave2: 0x62FB923C, waveCore: 0xB0FDA4AF
            }
        case "arctic":
            return {
                nazwa: "Arctic",
                bg1: 0xFF040915, bg2: 0xFF0C1D3A,
                dwmBorder: 0x00F8BD38,
                orb1: 0x9C0284C7, orb2: 0x8A38BDF8, orb3: 0x7C6366F1, orb4: 0x6E06B6D4,
                accent1: 0xFF38BDF8, accent2: 0xFF818CF8, accent3: 0xFFBAE6FD,
                y1a: 0xD23B82F6, y1b: 0xD22563EB, y2a: 0x9E0D2459, y2b: 0x9E142F6E, yAccent: 0xFF60A5FA,
                r1a: 0xD206B6D4, r1b: 0xD20EA5E9, r2a: 0x9E08314D, r2b: 0x9E0C425E, rAccent: 0xFF38BDF8,
                l1a: 0xD26366F1, l1b: 0xD2818CF8, l2a: 0x9E1C1957, l2b: 0x9E26236E, lAccent: 0xFFA5B4FC,
                autoAccent: 0xFF38BDF8,
                cardBg: 0xA8071228, cardBorder: 0x5E7DD3FC, glassBg: 0x720A1834, trackBg: 0x6C162C54, inputBg: 0xFF0A1730,
                toggleOn: 0xFF38BDF8, wave1: 0x6238BDF8, wave2: 0x62818CF8, waveCore: 0xB0BAE6FD
            }
        case "custom":
            return ZbudujPaleteWlasna(customAccent1, customAccent2, customStyl, customPrzezr)
        default:
            return {
                nazwa: "Aurora",
                bg1: 0xFF060716, bg2: 0xFF120D33,
                dwmBorder: 0x00E096F8,
                orb1: 0xA28B5CF6, orb2: 0x8E06B6D4, orb3: 0x86D946EF, orb4: 0x7238BDF8,
                accent1: 0xFFA855F7, accent2: 0xFF38BDF8, accent3: 0xFFE9D5FF,
                y1a: 0xD68B5CF6, y1b: 0xD66366F1, y2a: 0x9E2E1478, y2b: 0x9E1E1B5E, yAccent: 0xFFC4B5FD,
                r1a: 0xD40EA5E9, r1b: 0xD42563EB, r2a: 0x9E0B2D59, r2b: 0x9E0F3B68, rAccent: 0xFF38BDF8,
                l1a: 0xD4C026D3, l1b: 0xD4EC4899, l2a: 0x9E4A1063, l2b: 0x9E590E4D, lAccent: 0xFFF472B6,
                autoAccent: 0xFF34D399,
                cardBg: 0xA80A0E28, cardBorder: 0x5EA5B4FC, glassBg: 0x720C1232, trackBg: 0x6C1F1A48, inputBg: 0xFF0B112B,
                toggleOn: 0xFFA855F7, wave1: 0x648B5CF6, wave2: 0x6438BDF8, waveCore: 0xB2E9D5FF
            }
    }
}

MieszajPalety(p1, p2, t) {
    if (!IsObject(p1) || t >= 0.999)
        return p2
    if (t <= 0.001)
        return p1
    return {
        nazwa: p2.nazwa,
        bg1: MieszajKolor(p1.bg1, p2.bg1, t),
        bg2: MieszajKolor(p1.bg2, p2.bg2, t),
        dwmBorder: p2.dwmBorder,
        orb1: p2.orb1, orb2: p2.orb2, orb3: p2.orb3, orb4: p2.orb4,
        accent1: MieszajKolor(p1.accent1, p2.accent1, t),
        accent2: MieszajKolor(p1.accent2, p2.accent2, t),
        accent3: MieszajKolor(p1.accent3, p2.accent3, t),
        y1a: MieszajKolor(p1.y1a, p2.y1a, t), y1b: MieszajKolor(p1.y1b, p2.y1b, t),
        y2a: MieszajKolor(p1.y2a, p2.y2a, t), y2b: MieszajKolor(p1.y2b, p2.y2b, t),
        yAccent: MieszajKolor(p1.yAccent, p2.yAccent, t),
        r1a: MieszajKolor(p1.r1a, p2.r1a, t), r1b: MieszajKolor(p1.r1b, p2.r1b, t),
        r2a: MieszajKolor(p1.r2a, p2.r2a, t), r2b: MieszajKolor(p1.r2b, p2.r2b, t),
        rAccent: MieszajKolor(p1.rAccent, p2.rAccent, t),
        l1a: MieszajKolor(p1.l1a, p2.l1a, t), l1b: MieszajKolor(p1.l1b, p2.l1b, t),
        l2a: MieszajKolor(p1.l2a, p2.l2a, t), l2b: MieszajKolor(p1.l2b, p2.l2b, t),
        lAccent: MieszajKolor(p1.lAccent, p2.lAccent, t),
        autoAccent: MieszajKolor(p1.autoAccent, p2.autoAccent, t),
        cardBg: MieszajKolor(p1.cardBg, p2.cardBg, t),
        cardBorder: MieszajKolor(p1.cardBorder, p2.cardBorder, t),
        glassBg: MieszajKolor(p1.glassBg, p2.glassBg, t),
        trackBg: MieszajKolor(p1.trackBg, p2.trackBg, t),
        inputBg: MieszajKolor(p1.inputBg, p2.inputBg, t),
        toggleOn: MieszajKolor(p1.toggleOn, p2.toggleOn, t),
        wave1: MieszajKolor(p1.wave1, p2.wave1, t),
        wave2: MieszajKolor(p1.wave2, p2.wave2, t),
        waveCore: MieszajKolor(p1.waveCore, p2.waveCore, t)
    }
}

PobierzAktywnaPalete() {
    global palStart, palCel, themeMix
    if !IsObject(palCel)
        palCel := PobierzPaleteMotywu()
    if (!IsObject(palStart) || themeMix >= 0.999)
        return palCel
    eased := 1.0 - (1.0 - themeMix) ** 3
    return MieszajPalety(palStart, palCel, eased)
}

ZwolnijSpriteyPoswiaty() {
    global cursorSprite
    if cursorSprite {
        try DllCall("gdiplus\GdipDisposeImage", "ptr", cursorSprite)
        cursorSprite := 0
    }
}

ZastosujMotyw(plynnie := false) {
    global okno, poleSklep, poleAiKey, poleAiModel, poleAiUrl, oknoOtwarte, oknoZminimalizowane, modalTryb, winAnimTryb
    global cursorSprite, palStart, palCel, themeMix, bgDC, bgPrevDC, physW, physH, fnBitBlt, fnAlphaBlend
    nowaPal := PobierzPaleteMotywu()

    if (plynnie && bgDC && bgPrevDC && physW > 0 && physH > 0) {
        if (themeMix < 0.99 && fnAlphaBlend) {
            eOld := 1.0 - (1.0 - themeMix) ** 3
            aOld := Clamp(Round(eOld * 255), 0, 255)
            DllCall(fnAlphaBlend, "ptr", bgPrevDC, "int", 0, "int", 0, "int", physW, "int", physH,
                "ptr", bgDC, "int", 0, "int", 0, "int", physW, "int", physH, "uint", (aOld << 16))
        } else if fnBitBlt {
            DllCall(fnBitBlt, "ptr", bgPrevDC, "int", 0, "int", 0, "int", physW, "int", physH,
                "ptr", bgDC, "int", 0, "int", 0, "uint", 0x00CC0020)
        }
    }

    if (plynnie && IsObject(palCel)) {
        palStart := PobierzAktywnaPalete()
        palCel := nowaPal
        themeMix := 0.0
    } else {
        palStart := nowaPal
        palCel := nowaPal
        themeMix := 1.0
    }

    try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", okno.Hwnd, "int", 34, "int*", nowaPal.dwmBorder, "int", 4)
    hexInBg := ArgbNaHex6(nowaPal.inputBg)
    try {
        poleSklep.Opt("+Background" hexInBg)
        poleAiKey.Opt("+Background" hexInBg)
        poleAiModel.Opt("+Background" hexInBg)
        poleAiUrl.Opt("+Background" hexInBg)
    }
    if (modalTryb = "" && oknoOtwarte && !oknoZminimalizowane) {
        try DllCall("RedrawWindow", "ptr", poleSklep.Hwnd, "ptr", 0, "ptr", 0, "uint", 0x0185)
    }

    ZwolnijSpriteyPoswiaty()
    cursorSprite := UtworzSpritePoswiaty(64, (0x26 << 24) | (nowaPal.accent3 & 0xFFFFFF))

    ZbudujStatyczneTlo()
    if (!plynnie && bgDC && bgPrevDC && fnBitBlt && physW > 0 && physH > 0) {
        DllCall(fnBitBlt, "ptr", bgPrevDC, "int", 0, "int", 0, "int", physW, "int", physH,
            "ptr", bgDC, "int", 0, "int", 0, "uint", 0x00CC0020)
    }
    if (!oknoOtwarte || oknoZminimalizowane)
        return
    if (winAnimTryb = "idle")
        UstawAlfaOknaSzybko(okno.Hwnd, PobierzDoceloweAlfaOkna())
    RenderUI()
}

ArgbNaBgr(argb) {
    r := (argb >> 16) & 0xFF
    g := (argb >> 8) & 0xFF
    b := argb & 0xFF
    return (b << 16) | (g << 8) | r
}

ArgbNaHex6(argb) {
    return Format("{:06X}", argb & 0xFFFFFF)
}

HslNaArgb(h, s, l) {
    h := Mod(h, 360.0)
    if (h < 0)
        h += 360.0
    c := (1.0 - Abs(2.0 * l - 1.0)) * s
    x := c * (1.0 - Abs(Mod(h / 60.0, 2.0) - 1.0))
    m := l - c * 0.5
    r := 0.0, g := 0.0, b := 0.0
    if (h < 60) {
        r := c, g := x
    } else if (h < 120) {
        r := x, g := c
    } else if (h < 180) {
        g := c, b := x
    } else if (h < 240) {
        g := x, b := c
    } else if (h < 300) {
        r := x, b := c
    } else {
        r := c, b := x
    }
    ri := Clamp(Round((r + m) * 255), 0, 255)
    gi := Clamp(Round((g + m) * 255), 0, 255)
    bi := Clamp(Round((b + m) * 255), 0, 255)
    return 0xFF000000 | (ri << 16) | (gi << 8) | bi
}

LosujHarmonijnyDuet() {
    h1 := Random(0, 359)
    przes := [38, 52, 68, 125, 155, 205]
    h2 := Mod(h1 + przes[Random(1, przes.Length)], 360)
    return { c1: HslNaArgb(h1, 0.84, 0.60), c2: HslNaArgb(h2, 0.86, 0.56) }
}

ZbudujPaleteWlasna(c1, c2, styl := 2, przezr := 0) {
    a1 := 0xFF000000 | (c1 & 0xFFFFFF)
    a2 := 0xFF000000 | (c2 & 0xFFFFFF)
    a3 := MieszajKolor(a1, 0xFFFFFFFF, 0.44)
    mid := MieszajKolor(a1, a2, 0.52)
    triad := MieszajKolor(mid, 0xFFFFFFFF, 0.14)

    pFrac := Clamp(przezr / 55.0, 0.0, 1.0)
    bgTint1 := (styl = 1) ? 0.05 : ((styl = 3) ? 0.13 : 0.08)
    bgTint2 := (styl = 1) ? 0.09 : ((styl = 3) ? 0.21 : 0.14)
    cardTop := (styl = 1) ? 0.44 : ((styl = 3) ? 0.12 : 0.26)
    cardBot := (styl = 1) ? 0.78 : ((styl = 3) ? 0.52 : 0.66)
    orbA1   := (styl = 1) ? 0x58 : ((styl = 3) ? 0xA2 : 0x82)
    orbA2   := (styl = 1) ? 0x4C : ((styl = 3) ? 0x90 : 0x72)

    bg1 := MieszajKolor(0xFF050714, a1, bgTint1)
    bg2 := MieszajKolor(0xFF0B1026, a2, bgTint2)
    cBgA := Round(0xA8 - 38 * pFrac)
    gBgA := Round(0x72 - 26 * pFrac)
    cardBg := (cBgA << 24) | (MieszajKolor(0xFF070B1E, a1, bgTint1 + 0.03) & 0xFFFFFF)
    glassBg := (gBgA << 24) | (MieszajKolor(0xFF090F26, a2, bgTint1 + 0.04) & 0xFFFFFF)
    trackBg := (0x6C << 24) | (MieszajKolor(0xFF151C36, a1, 0.14) & 0xFFFFFF)
    inputBg := 0xFF000000 | (MieszajKolor(0xFF080D1F, a1, bgTint1 + 0.05) & 0xFFFFFF)

    return {
        nazwa: "Własny",
        bg1: bg1, bg2: bg2,
        dwmBorder: ArgbNaBgr(a1),
        orb1: (Min(255, orbA1 + 24) << 24) | (a1 & 0xFFFFFF),
        orb2: (Min(255, orbA2 + 22) << 24) | (a2 & 0xFFFFFF),
        orb3: (Round(Min(255, orbA2 + 18) * 0.90) << 24) | (mid & 0xFFFFFF),
        orb4: (Round(Min(255, orbA2 + 16) * 0.78) << 24) | (a3 & 0xFFFFFF),
        accent1: a1, accent2: a2, accent3: a3,
        y1a: (0xD4 << 24) | (MieszajKolor(a1, bg2, cardTop * 0.72) & 0xFFFFFF),
        y1b: (0xD4 << 24) | (MieszajKolor(MieszajKolor(a1, mid, 0.45), bg2, cardTop * 0.72) & 0xFFFFFF),
        y2a: (0x9E << 24) | (MieszajKolor(a1, bg1, cardBot * 0.88) & 0xFFFFFF),
        y2b: (0x9E << 24) | (MieszajKolor(mid, bg1, cardBot * 0.88) & 0xFFFFFF),
        yAccent: MieszajKolor(a1, 0xFFFFFFFF, 0.26),
        r1a: (0xD4 << 24) | (MieszajKolor(a2, bg2, cardTop * 0.72) & 0xFFFFFF),
        r1b: (0xD4 << 24) | (MieszajKolor(MieszajKolor(a2, mid, 0.40), bg2, cardTop * 0.72) & 0xFFFFFF),
        r2a: (0x9E << 24) | (MieszajKolor(a2, bg1, cardBot * 0.88) & 0xFFFFFF),
        r2b: (0x9E << 24) | (MieszajKolor(mid, bg1, cardBot * 0.88) & 0xFFFFFF),
        rAccent: MieszajKolor(a2, 0xFFFFFFFF, 0.24),
        l1a: (0xD4 << 24) | (MieszajKolor(mid, bg2, cardTop * 0.75) & 0xFFFFFF),
        l1b: (0xD4 << 24) | (MieszajKolor(MieszajKolor(a1, a2, 0.68), bg2, cardTop * 0.75) & 0xFFFFFF),
        l2a: (0x9E << 24) | (MieszajKolor(mid, bg1, cardBot * 0.90) & 0xFFFFFF),
        l2b: (0x9E << 24) | (MieszajKolor(a1, bg1, cardBot * 0.90) & 0xFFFFFF),
        lAccent: triad,
        autoAccent: a2,
        cardBg: cardBg,
        cardBorder: (0x60 << 24) | (a3 & 0xFFFFFF),
        glassBg: glassBg,
        trackBg: trackBg,
        inputBg: inputBg,
        toggleOn: a1,
        wave1: (0x62 << 24) | (a1 & 0xFFFFFF),
        wave2: (0x62 << 24) | (a2 & 0xFFFFFF),
        waveCore: (0xB0 << 24) | (a3 & 0xFFFFFF)
    }
}

WybierzKolorWindows(domyslnyARGB, ownerHwnd := 0) {
    static custColors := Buffer(64, 0)
    static zainicjowano := false
    if !zainicjowano {
        dom := [0xFFA855F7, 0xFF38BDF8, 0xFF10B981, 0xFFF43F5E, 0xFFF59E0B, 0xFFEC4899, 0xFF6366F1, 0xFF22D3EE,
                0xFFFF2D55, 0xFF0EA5E9, 0xFF9333EA, 0xFFEA580C, 0xFF14B8A6, 0xFF2563EB, 0xFFFB7185, 0xFF34D399]
        for i, col in dom
            NumPut("uint", ArgbNaBgr(col), custColors, (i - 1) * 4)
        zainicjowano := true
    }

    ps := A_PtrSize
    cc := Buffer(9 * ps, 0)
    NumPut("uint", cc.Size, cc, 0)
    NumPut("ptr", ownerHwnd, cc, ps)
    NumPut("uint", ArgbNaBgr(domyslnyARGB), cc, 3 * ps)
    NumPut("ptr", custColors.Ptr, cc, 4 * ps)
    NumPut("uint", 0x103, cc, 5 * ps)

    if !DllCall("comdlg32\ChooseColorW", "ptr", cc, "int")
        return 0

    bgr := NumGet(cc, 3 * ps, "uint")
    r := bgr & 0xFF
    g := (bgr >> 8) & 0xFF
    b := (bgr >> 16) & 0xFF
    return 0xFF000000 | (r << 16) | (g << 8) | b
}

OtworzKreatorMotywu() {
    global okno, oknoOtwarte, oknoZminimalizowane, optMotyw, customAccent1, customAccent2, customStyl, customPrzezr
    global modalTryb, modalZamykanie, modalAnim, modalHoverId, modalHoverAnim
    global modC1, modC2, modAnimC1, modAnimC2, modStyl, modPrzezr, modAnimPrzezr, przeciaganyModPrzezr
    global modOrigMotyw, modOrigC1, modOrigC2, modOrigStyl, modOrigPrzezr
    global poleSklep, ostatniInterwalAnim

    if (!oknoOtwarte || oknoZminimalizowane)
        PokazOknoPlynnie(true)

    OdtworzDzwiekUI("theme")
    if (modalTryb != "motyw") {
        modOrigMotyw := optMotyw
        modOrigC1 := customAccent1
        modOrigC2 := customAccent2
        modOrigStyl := customStyl
        modOrigPrzezr := customPrzezr
    }
    modC1 := customAccent1
    modC2 := customAccent2
    modAnimC1 := customAccent1
    modAnimC2 := customAccent2
    modStyl := customStyl
    modPrzezr := customPrzezr
    modAnimPrzezr := customPrzezr + 0.0
    przeciaganyModPrzezr := false

    modalTryb := "motyw"
    modalZamykanie := false
    modalAnim := 0.0
    modalHoverId := ""
    modalHoverAnim := Map()

    try DllCall("ShowWindow", "ptr", poleSklep.Hwnd, "int", 0)
    try DllCall("SetFocus", "ptr", okno.Hwnd)

    if (ostatniInterwalAnim != 7) {
        ostatniInterwalAnim := 7
        SetTimer(AnimTick, 7)
    }
    RenderUI()
}

UstawModalPrzezrZSuwaka(lx) {
    global okno, optMotyw, customAccent1, customAccent2, customStyl, customPrzezr
    global modC1, modC2, modStyl, modPrzezr, modPrzezrTrack
    if (modPrzezrTrack.w <= 1.0)
        return
    frac := Clamp((lx - modPrzezrTrack.x) / modPrzezrTrack.w, 0.0, 1.0)
    nowy := Clamp(Round(frac * 55.0), 0, 55)
    if (nowy != modPrzezr) {
        modPrzezr := nowy
        customPrzezr := modPrzezr
        customAccent1 := modC1
        customAccent2 := modC2
        customStyl := modStyl
        optMotyw := "custom"
        UstawAlfaOknaSzybko(okno.Hwnd, PobierzDoceloweAlfaOkna())
    }
}

ZakonczPrzeciaganieModPrzezr() {
    global przeciaganyModPrzezr
    if !przeciaganyModPrzezr
        return
    przeciaganyModPrzezr := false
    try DllCall("ReleaseCapture")
    ZastosujMotyw(false)
    OdtworzDzwiekUI("click")
}

ZapiszModalMotyw() {
    global optMotyw, customAccent1, customAccent2, customStyl, customPrzezr, modC1, modC2, modStyl, modPrzezr
    customAccent1 := modC1
    customAccent2 := modC2
    customStyl := modStyl
    customPrzezr := modPrzezr
    optMotyw := "custom"
    ZastosujMotyw(true)
    ZapiszUstawienia()
    LogujZdarzenie("OK", "Zapisano własny motyw (#" ArgbNaHex6(modC1) " + #" ArgbNaHex6(modC2) " • Przezroczystość: " modPrzezr "%)")
    PokazHUD("Zapisano motyw: Własny (" modPrzezr "%)", modC1)
    OdtworzDzwiekUI("update")
    ZamknijModalOverlay(false)
}

ZamknijModalOverlay(anuluj := true, natychmiast := false) {
    global okno, poleSklep, optMotyw, customAccent1, customAccent2, customStyl, customPrzezr
    global modalTryb, modalZamykanie, modalAnim, modalHoverId, modalHoverAnim, modalHitboxes, przeciaganyModPrzezr
    global modOrigMotyw, modOrigC1, modOrigC2, modOrigStyl, modOrigPrzezr, oknoOtwarte, oknoZminimalizowane

    if (modalTryb = "")
        return

    AnulujTestAI(false)
    AnulujFeedbackAI()
    UstawWidocznoscPolAI(false)
    UstawWidocznoscPolNL(false)
    UstawWidocznoscPolFB(false)

    if przeciaganyModPrzezr {
        przeciaganyModPrzezr := false
        try DllCall("ReleaseCapture")
    }

    if (anuluj && modalTryb = "motyw") {
        optMotyw := modOrigMotyw
        customAccent1 := modOrigC1
        customAccent2 := modOrigC2
        customStyl := modOrigStyl
        customPrzezr := modOrigPrzezr
        ZastosujMotyw(true)
    }

    try DllCall("SetFocus", "ptr", okno.Hwnd)

    if natychmiast {
        modalTryb := ""
        modalZamykanie := false
        modalAnim := 0.0
        modalHoverId := ""
        modalHoverAnim := Map()
        modalHitboxes := []
        try DllCall("ShowWindow", "ptr", poleSklep.Hwnd, "int", 5)
        try DllCall("RedrawWindow", "ptr", poleSklep.Hwnd, "ptr", 0, "ptr", 0, "uint", 0x0185)
        if (oknoOtwarte && !oknoZminimalizowane)
            RenderUI()
    } else {
        modalZamykanie := true
        modalHoverId := ""
    }
}

PrzelaczMotyw() {
    global optMotyw
    switch optMotyw {
        case "aurora":  optMotyw := "emerald"
        case "emerald": optMotyw := "crimson"
        case "crimson": optMotyw := "arctic"
        case "arctic":  optMotyw := "custom"
        default:        optMotyw := "aurora"
    }
    ZastosujMotyw(true)
    ZaplanujZapisUstawien()
    pal := PobierzPaleteMotywu()
    OdtworzDzwiekUI("theme")
    LogujZdarzenie("OK", "Zmieniono motyw na: " pal.nazwa)
    PokazHUD("Motyw: " pal.nazwa, pal.accent1)
}


; ============================================================
; KONFIGURACJA SILNIKA AI (GEMINI / OPENAI / GROQ / OPENROUTER / OLLAMA / WŁASNY)
; ============================================================
NazwaDostawcyAI(prov := "") {
    global aiProvider
    p := (prov != "") ? StrLower(prov) : StrLower(aiProvider)
    switch p {
        case "gemini":     return "Gemini"
        case "openai":     return "OpenAI"
        case "groq":       return "Groq"
        case "openrouter": return "OpenRouter"
        case "ollama":     return "Ollama"
        case "custom":     return "Własny"
        default:           return "Gemini"
    }
}

PobierzDomyslnyModelAI(prov) {
    global aiOllamaModele, aiLiveModele
    p := StrLower(prov)
    if (aiLiveModele.Has(p) && aiLiveModele[p].Length > 0) {
        return aiLiveModele[p][1]
    }
    switch p {
        case "gemini":     return "gemini-3.5-flash-lite"
        case "openai":     return "gpt-4o-mini"
        case "groq":       return "llama-3.3-70b-versatile"
        case "openrouter": return "google/gemini-3.5-flash-lite"
        case "ollama":     return (aiOllamaModele.Length > 0) ? aiOllamaModele[1] : "qwen2.5:7b"
        default:           return "gpt-4o-mini"
    }
}

PobierzPresetyModeliAI(prov) {
    global aiOllamaModele, aiLiveModele
    p := StrLower(prov)
    if (aiLiveModele.Has(p) && aiLiveModele[p].Length >= 1) {
        lm := aiLiveModele[p]
        out := []
        Loop Min(3, lm.Length) {
            out.Push(lm[A_Index])
        }
        return out
    }
    switch p {
        case "gemini":     return ["gemini-3.5-flash-lite", "gemini-3.6-flash", "gemini-flash-latest"]
        case "openai":     return ["gpt-4o-mini", "gpt-4.1-mini", "gpt-4.1"]
        case "groq":       return ["llama-3.3-70b-versatile", "llama-3.1-8b-instant", "meta-llama/llama-4-scout-17b-16e-instruct"]
        case "openrouter": return ["google/gemini-3.5-flash-lite", "deepseek/deepseek-chat", "openai/gpt-4o-mini"]
        case "ollama":
            if (aiOllamaModele.Length >= 3) {
                return [aiOllamaModele[1], aiOllamaModele[2], aiOllamaModele[3]]
            } else if (aiOllamaModele.Length = 2) {
                return [aiOllamaModele[1], aiOllamaModele[2], "qwen2.5:7b"]
            } else if (aiOllamaModele.Length = 1) {
                return [aiOllamaModele[1], "qwen2.5:7b", "llama3.2:latest"]
            }
            return ["qwen2.5:7b", "llama3.2:latest", "gemma3:4b"]
        default:           return ["gpt-4o-mini", "deepseek-chat", "llama-3.3-70b-versatile"]
    }
}

PobierzDomyslnyUrlAI(prov) {
    switch StrLower(prov) {
        case "gemini":     return "https://generativelanguage.googleapis.com/v1beta"
        case "openai":     return "https://api.openai.com/v1/chat/completions"
        case "groq":       return "https://api.groq.com/openai/v1/chat/completions"
        case "openrouter": return "https://openrouter.ai/api/v1/chat/completions"
        case "ollama":     return "http://127.0.0.1:11434"
        default:           return "https://api.openai.com/v1/chat/completions"
    }
}

PobierzLinkKluczaAI(prov) {
    switch StrLower(prov) {
        case "gemini":     return "https://aistudio.google.com/apikey"
        case "openai":     return "https://platform.openai.com/api-keys"
        case "groq":       return "https://console.groq.com/keys"
        case "openrouter": return "https://openrouter.ai/keys"
        case "ollama":     return "https://ollama.com/download"
        default:           return "https://aistudio.google.com/apikey"
    }
}

CzyAiGotowe() {
    global aiProvider, aiApiKey, aiModel
    if (Trim(aiModel) = "") {
        return false
    }
    if (StrLower(aiProvider) = "ollama") {
        return true
    }
    return (Trim(aiApiKey) != "")
}

SprawdzOllamaAsyncStart() {
    global aiOllamaProbeReq
    try {
        req := ComObject("WinHttp.WinHttpRequest.5.1")
        req.SetTimeouts(800, 1000, 1000, 1800)
        req.Open("GET", "http://127.0.0.1:11434/api/tags", true)
        req.Send()
        aiOllamaProbeReq := { req: req, startTick: A_TickCount }
        SetTimer(TikProbeOllama, 120)
    }
}

TikProbeOllama() {
    global aiOllamaProbeReq, aiOllamaDostepne, aiOllamaModele, aiApiKey, aiProvider, aiModel, aiBaseUrl
    if !IsObject(aiOllamaProbeReq) {
        SetTimer(TikProbeOllama, 0)
        return
    }
    gotowe := false
    try {
        gotowe := aiOllamaProbeReq.req.WaitForResponse(0)
    } catch {
        aiOllamaProbeReq := 0
        SetTimer(TikProbeOllama, 0)
        return
    }
    if (!gotowe && (A_TickCount - aiOllamaProbeReq.startTick > 2500)) {
        try {
            aiOllamaProbeReq.req.Abort()
        }
        aiOllamaProbeReq := 0
        SetTimer(TikProbeOllama, 0)
        return
    }
    if !gotowe {
        return
    }
    SetTimer(TikProbeOllama, 0)
    try {
        if (aiOllamaProbeReq.req.Status = 200) {
            txt := WyciagnijTekstUTF8ZResponse(aiOllamaProbeReq.req, 120000)
            obj := JsonParse(txt)
            if (IsObject(obj) && (obj is Map) && obj.Has("models") && (obj["models"] is Array)) {
                aiOllamaModele := []
                for m in obj["models"] {
                    if (IsObject(m) && (m is Map) && m.Has("name") && Trim(String(m["name"])) != "") {
                        aiOllamaModele.Push(Trim(String(m["name"])))
                    }
                }
                if (aiOllamaModele.Length > 0) {
                    aiOllamaDostepne := true
                    if (Trim(aiApiKey) = "" && aiProvider = "gemini") {
                        aiProvider := "ollama"
                        aiModel := aiOllamaModele[1]
                        aiBaseUrl := "http://127.0.0.1:11434"
                        LogujZdarzenie("OK", "AI: wykryto lokalne Ollama (" aiModel ") — gotowe do wykrywania kuponów bez klucza API")
                    } else if (StrLower(aiProvider) = "ollama") {
                        mFound := false
                        for om in aiOllamaModele {
                            if (StrLower(om) = StrLower(aiModel)) {
                                mFound := true
                                break
                            }
                        }
                        if (!mFound && aiOllamaModele.Length > 0) {
                            staryM := aiModel
                            aiModel := aiOllamaModele[1]
                            ZapiszUstawienia()
                            LogujZdarzenie("INFO", "Ollama: zapisany model " staryM " nie jest zainstalowany — przełączono na " aiModel)
                        }
                    }
                }
            }
        }
    }
    aiOllamaProbeReq := 0
}

UstawWidocznoscPolAI(pokaz) {
    global poleAiKey, poleAiModel, poleAiUrl, aiEditsWidoczne
    if (pokaz = aiEditsWidoczne) {
        return
    }
    aiEditsWidoczne := pokaz
    cmd := pokaz ? 5 : 0
    try {
        DllCall("ShowWindow", "ptr", poleAiKey.Hwnd, "int", cmd)
        DllCall("ShowWindow", "ptr", poleAiModel.Hwnd, "int", cmd)
        DllCall("ShowWindow", "ptr", poleAiUrl.Hwnd, "int", cmd)
        if pokaz {
            DopasujKontrolkiEdit()
            DllCall("RedrawWindow", "ptr", poleAiKey.Hwnd, "ptr", 0, "ptr", 0, "uint", 0x0185)
            DllCall("RedrawWindow", "ptr", poleAiModel.Hwnd, "ptr", 0, "ptr", 0, "uint", 0x0185)
            DllCall("RedrawWindow", "ptr", poleAiUrl.Hwnd, "ptr", 0, "ptr", 0, "uint", 0x0185)
        }
    }
}

OtworzKonfiguratorAI(zeSkanu := false, oczekujaceQ := "") {
    global okno, oknoOtwarte, oknoZminimalizowane, poleSklep, poleAiKey, poleAiModel, poleAiUrl
    global modalTryb, modalZamykanie, modalAnim, modalHoverId, modalHoverAnim, ostatniInterwalAnim
    global aiProvider, aiApiKey, aiModel, aiBaseUrl, optAiWeb, optAiCdp, optAiCdpFetch
    global aiModProvider, aiModWeb, aiModCdp, aiModCdpFetch, aiTestStatus, aiTestKolor, aiKeyWidoczny, aiOczekujaceZapytanie

    if (!oknoOtwarte || oknoZminimalizowane) {
        PokazOknoPlynnie(true)
    }

    AnulujTestAI(false)
    OdtworzDzwiekUI("preset")
    aiOczekujaceZapytanie := zeSkanu ? oczekujaceQ : ""
    aiModProvider := aiProvider
    aiModWeb := optAiWeb
    aiModCdp := optAiCdp
    aiModCdpFetch := optAiCdpFetch
    aiKeyWidoczny := false

    try {
        poleAiKey.Value := aiApiKey
        poleAiModel.Value := (Trim(aiModel) != "") ? aiModel : PobierzDomyslnyModelAI(aiModProvider)
        poleAiUrl.Value := (Trim(aiBaseUrl) != "") ? aiBaseUrl : PobierzDomyslnyUrlAI(aiModProvider)
        DllCall("SendMessageW", "ptr", poleAiKey.Hwnd, "uint", 0x00CC, "ptr", 0x25CF, "ptr", 0)
    }

    if zeSkanu {
        aiTestStatus := "Wklej darmowy klucz Gemini / Groq lub wybierz Ollama (lokalne), aby AI wykrywało kupony"
        aiTestKolor := 0xFFFBBF24
    } else if CzyAiGotowe() {
        aiTestStatus := "Skonfigurowano: " NazwaDostawcyAI(aiModProvider) " • Model: " poleAiModel.Value
        aiTestKolor := 0xFF34D399
    } else {
        aiTestStatus := "Opcjonalne: aplikacja działa też bez klucza! Gemini daje dodatkowo Google Search na żywo."
        aiTestKolor := 0xFF94A3B8
    }

    modalTryb := "ai"
    modalZamykanie := false
    modalAnim := 0.0
    modalHoverId := ""
    modalHoverAnim := Map()
    UstawWidocznoscPolAI(false)

    try {
        DllCall("ShowWindow", "ptr", poleSklep.Hwnd, "int", 0)
    }
    DopasujKontrolkiEdit()

    if (ostatniInterwalAnim != 7) {
        ostatniInterwalAnim := 7
        SetTimer(AnimTick, 7)
    }
    RenderUI()
}

ZmienDostawceWModalAI(nowyProv) {
    global aiModProvider, poleAiModel, poleAiUrl, aiTestStatus, aiTestKolor
    AnulujTestAI(false)
    aiModProvider := StrLower(nowyProv)
    try {
        poleAiModel.Value := PobierzDomyslnyModelAI(aiModProvider)
        poleAiUrl.Value := PobierzDomyslnyUrlAI(aiModProvider)
    }
    if (aiModProvider = "gemini") {
        aiTestStatus := "Gemini obsługuje darmowy klucz + Google Search na żywo (najwyższa skuteczność!)"
        aiTestKolor := 0xFF38BDF8
    } else if (aiModProvider = "ollama") {
        aiTestStatus := "Ollama działa w 100% lokalnie bez klucza API (wymaga uruchomionego serwera Ollama)"
        aiTestKolor := 0xFF34D399
    } else {
        aiTestStatus := "Wybrano " NazwaDostawcyAI(aiModProvider) " • Wklej klucz API i kliknij Testuj AI"
        aiTestKolor := 0xFF94A3B8
    }
    OdtworzDzwiekUI("click")
}

ZapiszModalAI() {
    global aiProvider, aiApiKey, aiModel, aiBaseUrl, optAiTryb, optAiWeb, optAiCdp, optAiCdpFetch
    global aiModProvider, aiModWeb, aiModCdp, aiModCdpFetch, poleAiKey, poleAiModel, poleAiUrl
    global aiTestStatus, aiTestKolor, aiOczekujaceZapytanie
    AnulujTestAI(false)

    prov := StrLower(Trim(aiModProvider))
    kVal := Trim(poleAiKey.Value)
    mVal := Trim(poleAiModel.Value)
    uVal := Trim(poleAiUrl.Value)

    if (mVal = "") {
        mVal := PobierzDomyslnyModelAI(prov)
    }
    if (uVal = "") {
        uVal := PobierzDomyslnyUrlAI(prov)
    }
    if !CzyBezpiecznyAiUrl(uVal, prov) {
        aiTestStatus := "Niebezpieczny URL API — wymagany HTTPS (lub HTTP tylko dla lokalnego Ollama 127.0.0.1)"
        aiTestKolor := 0xFFF43F5E
        OdtworzDzwiekUI("warn")
        return
    }
    if (prov != "ollama" && kVal = "") {
        aiTestStatus := "Wklej klucz API dla " NazwaDostawcyAI(prov) " albo wybierz Ollama / Tryb lokalny"
        aiTestKolor := 0xFFF43F5E
        OdtworzDzwiekUI("warn")
        return
    }

    aiProvider := prov
    aiApiKey := kVal
    aiModel := mVal
    aiBaseUrl := uVal
    optAiTryb := true
    optAiWeb := aiModWeb
    optAiCdp := aiModCdp
    optAiCdpFetch := aiModCdpFetch
    ZapiszUstawienia()
    OdtworzDzwiekUI("update")
    LogujZdarzenie("OK", "Zapisano silnik AI: " NazwaDostawcyAI(aiProvider) " (" aiModel ")")
    PokazHUD("Silnik AI gotowy: " NazwaDostawcyAI(aiProvider), 0xFF34D399)

    qNext := aiOczekujaceZapytanie
    aiOczekujaceZapytanie := ""
    ZamknijModalOverlay(false, true)
    if (qNext != "") {
        SetTimer(() => RozpocznijWyszukiwanie(qNext), -80)
    }
}

WyciagnijBladApiAI(body, maxLen := 140) {
    body := SanityzujSekrety(body)
    jErr := JsonParse(body)
    if (IsObject(jErr) && (jErr is Map) && jErr.Has("error")) {
        eo := jErr["error"]
        if (IsObject(eo) && (eo is Map) && eo.Has("message") && !IsObject(eo["message"])) {
            return SubStr(OczyscTekst(String(eo["message"])), 1, maxLen)
        } else if !IsObject(eo) {
            return SubStr(OczyscTekst(String(eo)), 1, maxLen)
        }
    }
    plain := UsunTagiHtml(SubStr(body, 1, 1500))
    if (plain != "") {
        return SubStr(plain, 1, maxLen)
    }
    return ""
}

WyciagnijZalecanyModelZBledu(errMsg, failedModel := "") {
    if (errMsg = "") {
        return ""
    }
    if RegExMatch(errMsg, "i)(?:use|try|switch\s+to|migrate\s+to|replace\s+with)\s+(?:models/)?([A-Za-z0-9][A-Za-z0-9._-]{3,64})", &m1) {
        cand := RTrim(m1[1], ".,;:!?)")
        if (cand != "" && StrLower(cand) != StrLower(failedModel)) {
            return cand
        }
    }
    pos := 1
    while RegExMatch(errMsg, "i)models/([A-Za-z0-9][A-Za-z0-9._-]{3,64})", &m2, pos) {
        pos := m2.Pos + m2.Len
        cand := RTrim(m2[1], ".,;:!?)")
        if (cand != "" && StrLower(cand) != StrLower(failedModel)) {
            return cand
        }
    }
    return ""
}

OcenModelAI(prov, id) {
    low := StrLower(Trim(id))
    score := 0.0
    if (prov = "gemini") {
        if (SubStr(low, 1, 6) = "gemini") {
            score += 200.0
        } else if (SubStr(low, 1, 5) = "gemma") {
            score += 20.0
        } else {
            score -= 100.0
        }
        ; Wycofane generacje 1.x / 2.0 / 2.5 dla nowych kluczy — spychamy na sam koniec
        if RegExMatch(low, "^gemini-(?:1\.|2\.0|2\.5)") {
            score -= 450.0
        }
        if RegExMatch(low, "gemini-(\d+)(?:\.(\d+))?", &mv) {
            maj := Integer(mv[1])
            mn := (mv[2] != "") ? Integer(mv[2]) : 0
            score += maj * 100.0 + mn * 10.0
        }
        if (low = "gemini-3.5-flash-lite") {
            score += 65.0
        } else if (low = "gemini-3.6-flash") {
            score += 55.0
        } else if (low = "gemini-flash-latest") {
            score += 360.0
        } else if (low = "gemini-flash-lite-latest") {
            score += 370.0
        } else if (low = "gemini-pro-latest") {
            score += 265.0
        }
        if InStr(low, "flash") {
            score += InStr(low, "lite") ? 64.0 : 54.0
        } else if InStr(low, "pro") {
            score += 22.0
        }
        if (InStr(low, "-preview") || InStr(low, "-exp") || InStr(low, "-beta")) {
            score -= 95.0
        }
        if RegExMatch(low, "-\d{2}-\d{2}|-\d{3}$") {
            score -= 35.0
        }
        if InStr(low, "thinking") {
            score -= 40.0
        }
        return score
    }
    if (prov = "openai") {
        if InStr(low, "gpt-5-mini") {
            score += 320.0
        } else if InStr(low, "gpt-4.1-mini") {
            score += 305.0
        } else if InStr(low, "gpt-4o-mini") {
            score += 295.0
        } else if InStr(low, "gpt-4.1") {
            score += 280.0
        } else if InStr(low, "gpt-4o") {
            score += 270.0
        } else if InStr(low, "gpt-") {
            score += 180.0
        }
        if RegExMatch(low, "-\d{4}-\d{2}-\d{2}$") {
            score -= 30.0
        }
        return score
    }
    if (prov = "groq") {
        if InStr(low, "llama-3.3-70b") {
            score += 310.0
        } else if InStr(low, "llama-4") {
            score += 295.0
        } else if InStr(low, "llama-3.1-8b") {
            score += 275.0
        } else if InStr(low, "qwen") {
            score += 250.0
        } else {
            score += 120.0
        }
        return score
    }
    if (InStr(low, "gemini") || InStr(low, "flash") || InStr(low, "gpt-4") || InStr(low, "deepseek") || InStr(low, "llama")) {
        score += 200.0
    }
    return score
}

WyslijAsyncListeModeliAI(prov, apiKey, baseUrl := "") {
    p := StrLower(Trim(prov))
    if (p != "ollama" && Trim(apiKey) = "") {
        return 0
    }
    url := ""
    hdrs := Map()
    if (p = "gemini") {
        ep := (Trim(baseUrl) != "") ? RTrim(Trim(baseUrl), "/") : "https://generativelanguage.googleapis.com/v1beta"
        url := ep "/models?pageSize=100&key=" UrlEncodeUTF8(apiKey)
    } else if (p = "ollama") {
        ep := (Trim(baseUrl) != "") ? RTrim(Trim(baseUrl), "/") : "http://127.0.0.1:11434"
        ep := RegExReplace(ep, "i)/api/(?:chat|tags)$", "")
        url := ep "/api/tags"
    } else {
        b := (Trim(baseUrl) != "") ? Trim(baseUrl) : PobierzDomyslnyUrlAI(p)
        b := RegExReplace(b, "i)/chat/completions$", "")
        b := RegExReplace(b, "i)/completions$", "")
        url := RTrim(b, "/") "/models"
        hdrs["Authorization"] := "Bearer " apiKey
    }
    if !CzyBezpiecznyAiUrl(url, p) {
        return 0
    }
    try {
        req := ComObject("WinHttp.WinHttpRequest.5.1")
        req.SetTimeouts(3000, 5000, 5000, 10000)
        if (SubStr(StrLower(url), 1, 8) = "https://") {
            try {
                req.Option[9] := 0x00002800
            } catch {
                try {
                    req.Option[9] := 0x00000800
                }
            }
        }
        req.Open("GET", url, true)
        req.SetRequestHeader("Accept", "application/json")
        req.SetRequestHeader("Cache-Control", "no-store")
        for hk, hv in hdrs {
            req.SetRequestHeader(hk, hv)
        }
        req.Send()
        return req
    }
    return 0
}

ParsujListeModeliAI(prov, body) {
    global aiLiveModele, aiOllamaModele
    p := StrLower(Trim(prov))
    j := JsonParse(body)
    if (!IsObject(j) || !(j is Map)) {
        return []
    }
    scored := []
    seen := Map()
    if (p = "gemini") {
        if (j.Has("models") && (j["models"] is Array)) {
            for mo in j["models"] {
                if (!IsObject(mo) || !(mo is Map)) {
                    continue
                }
                rawName := Trim(JsonValStr(mo, "name"))
                if (rawName = "") {
                    continue
                }
                id := RegExReplace(rawName, "i)^models/", "")
                hasGen := false
                if (mo.Has("supportedGenerationMethods") && (mo["supportedGenerationMethods"] is Array)) {
                    for mth in mo["supportedGenerationMethods"] {
                        if (!IsObject(mth) && StrLower(String(mth)) = "generatecontent") {
                            hasGen := true
                            break
                        }
                    }
                }
                if !hasGen {
                    continue
                }
                if RegExMatch(id, "i)(?:embedding|imagen|veo|tts|image|audio|aqa|robotics|computer-use|learnlm|deep-research|nano-banana|lyria|vision|native-audio|live-)") {
                    continue
                }
                if !seen.Has(id) {
                    seen[id] := true
                    scored.Push({ id: id, sc: OcenModelAI(p, id) })
                }
            }
        }
    } else if (p = "ollama") {
        if (j.Has("models") && (j["models"] is Array)) {
            aiOllamaModele := []
            for mo in j["models"] {
                id := Trim(JsonValStr(mo, "name"))
                if (id != "" && !seen.Has(id)) {
                    seen[id] := true
                    aiOllamaModele.Push(id)
                    scored.Push({ id: id, sc: 100.0 })
                }
            }
        }
    } else if (j.Has("data") && (j["data"] is Array)) {
        for mo in j["data"] {
            id := Trim(JsonValStr(mo, "id"))
            if (id = "" || RegExMatch(id, "i)(?:whisper|tts|dall-e|embedding|moderation|audio|realtime|transcribe|guard|safeguard|sora|omni-moderation|babbage|davinci)")) {
                continue
            }
            if !seen.Has(id) {
                seen[id] := true
                scored.Push({ id: id, sc: OcenModelAI(p, id) })
            }
        }
    }

    if (scored.Length = 0) {
        return []
    }
    SortujTabliceMalejaco(scored, (a, b) => (a.sc > b.sc))
    out := []
    for item in scored {
        out.Push(item.id)
    }
    aiLiveModele[p] := out
    return out
}

AnulujTestAI(pokazStatus := false) {
    global aiTestTask, aiTestStatus, aiTestKolor
    SetTimer(TikTestuAI, 0)
    if IsObject(aiTestTask) {
        try {
            if aiTestTask.req {
                aiTestTask.req.Abort()
            }
        }
        aiTestTask := 0
        if pokazStatus {
            aiTestStatus := "Anulowano test połączenia AI"
            aiTestKolor := 0xFFFBBF24
            OdtworzDzwiekUI("click")
        }
    }
}

WykryjModeleWModalAI() {
    global aiModProvider, poleAiKey, poleAiModel, poleAiUrl, aiTestStatus, aiTestKolor, aiTestTask, ostatniInterwalAnim
    AnulujTestAI(false)
    prov := StrLower(Trim(aiModProvider))
    kVal := Trim(poleAiKey.Value)
    uVal := Trim(poleAiUrl.Value)
    if (uVal = "") {
        uVal := PobierzDomyslnyUrlAI(prov)
    }
    if (prov != "ollama" && kVal = "") {
        aiTestStatus := "Najpierw wklej klucz API, aby pobrać listę aktywnych modeli"
        aiTestKolor := 0xFFF43F5E
        OdtworzDzwiekUI("warn")
        return
    }

    req := WyslijAsyncListeModeliAI(prov, kVal, uVal)
    if !req {
        aiTestStatus := "Błąd inicjalizacji połączenia HTTP z API"
        aiTestKolor := 0xFFF43F5E
        OdtworzDzwiekUI("warn")
        return
    }

    aiTestTask := {
        mode: "detect",
        phase: "detect_only",
        prov: prov,
        key: kVal,
        model: Trim(poleAiModel.Value),
        url: uVal,
        req: req,
        startTick: A_TickCount,
        baseMsg: "Pobieranie listy aktywnych modeli z " NazwaDostawcyAI(prov) "...",
        lastSec: 0,
        candidates: [],
        candIdx: 0,
        origStatus: 0,
        origErr: ""
    }
    aiTestStatus := aiTestTask.baseMsg
    aiTestKolor := 0xFF38BDF8
    OdtworzDzwiekUI("check")
    if (ostatniInterwalAnim != 7) {
        ostatniInterwalAnim := 7
        SetTimer(AnimTick, 7)
    }
    SetTimer(TikTestuAI, 60)
}

TestujPolaczenieAI() {
    global aiModProvider, poleAiKey, poleAiModel, poleAiUrl, aiTestStatus, aiTestKolor, aiTestTask, ostatniInterwalAnim
    AnulujTestAI(false)
    prov := StrLower(Trim(aiModProvider))
    kVal := Trim(poleAiKey.Value)
    mVal := Trim(poleAiModel.Value)
    uVal := Trim(poleAiUrl.Value)
    if (mVal = "") {
        mVal := PobierzDomyslnyModelAI(prov)
    }
    if (uVal = "") {
        uVal := PobierzDomyslnyUrlAI(prov)
    }
    if (prov != "ollama" && kVal = "") {
        aiTestStatus := "Najpierw wklej klucz API (lub wybierz Ollama)"
        aiTestKolor := 0xFFF43F5E
        OdtworzDzwiekUI("warn")
        return
    }

    sysP := 'Respond ONLY with valid JSON: {"ok":true}'
    usrP := 'Return {"ok":true}'
    req := WyslijZapytanieAiSurowe(prov, kVal, mVal, uVal, sysP, usrP, false, true, 24000, 512)
    if !req {
        aiTestStatus := "Błąd inicjalizacji połączenia HTTP z API"
        aiTestKolor := 0xFFF43F5E
        OdtworzDzwiekUI("warn")
        return
    }

    aiTestTask := {
        mode: "test",
        phase: "test_primary",
        prov: prov,
        key: kVal,
        model: mVal,
        url: uVal,
        req: req,
        startTick: A_TickCount,
        baseMsg: "Testowanie połączenia z " NazwaDostawcyAI(prov) " (" mVal ")...",
        lastSec: 0,
        candidates: [],
        candIdx: 0,
        origStatus: 0,
        origErr: ""
    }
    aiTestStatus := aiTestTask.baseMsg
    aiTestKolor := 0xFF38BDF8
    OdtworzDzwiekUI("check")
    if (ostatniInterwalAnim != 7) {
        ostatniInterwalAnim := 7
        SetTimer(AnimTick, 7)
    }
    SetTimer(TikTestuAI, 60)
}

UruchomKolejnegoKandydataTestuAI() {
    global aiTestTask, aiTestStatus, aiTestKolor
    if !IsObject(aiTestTask) {
        return false
    }
    t := aiTestTask
    while (t.candIdx < t.candidates.Length && t.candIdx < 5) {
        t.candIdx += 1
        cand := t.candidates[t.candIdx]
        sysP := 'Respond ONLY with valid JSON: {"ok":true}'
        usrP := 'Return {"ok":true}'
        req := WyslijZapytanieAiSurowe(t.prov, t.key, cand, t.url, sysP, usrP, false, true, 24000, 512)
        if req {
            t.phase := "fallback_test"
            t.curCand := cand
            t.req := req
            t.startTick := A_TickCount
            t.lastSec := 0
            t.baseMsg := "Sprawdzam aktywny model (" t.candIdx "/" Min(5, t.candidates.Length) "): " cand "..."
            aiTestStatus := t.baseMsg
            aiTestKolor := 0xFFFBBF24
            return true
        }
    }
    SetTimer(TikTestuAI, 0)
    aiTestStatus := "Błąd HTTP " t.origStatus (t.origErr != "" ? (": " t.origErr) : " — brak aktywnego modelu dla klucza")
    aiTestKolor := 0xFFF43F5E
    aiTestTask := 0
    OdtworzDzwiekUI("warn")
    return false
}

TikTestuAI() {
    global aiTestTask, aiTestStatus, aiTestKolor, aiLiveModele, poleAiModel
    if !IsObject(aiTestTask) {
        SetTimer(TikTestuAI, 0)
        return
    }
    t := aiTestTask
    elapsed := A_TickCount - t.startTick
    maxMs := (t.phase = "detect_only" || t.phase = "fallback_list" || t.phase = "bg_models") ? 11000 : 25000

    gotowe := false
    try {
        gotowe := t.req.WaitForResponse(0)
    } catch as err {
        if (t.phase = "bg_models") {
            SetTimer(TikTestuAI, 0)
            aiTestTask := 0
            return
        }
        if (t.phase = "fallback_test") {
            UruchomKolejnegoKandydataTestuAI()
            return
        }
        if (t.phase = "fallback_list") {
            t.candidates := (t.prov = "gemini") ? ["gemini-3.5-flash-lite", "gemini-3.6-flash", "gemini-flash-latest"] : []
            UruchomKolejnegoKandydataTestuAI()
            return
        }
        SetTimer(TikTestuAI, 0)
        aiTestStatus := "Błąd połączenia: " SubStr(OczyscTekst(err.Message), 1, 95)
        aiTestKolor := 0xFFF43F5E
        aiTestTask := 0
        OdtworzDzwiekUI("warn")
        return
    }

    if !gotowe {
        if (elapsed > maxMs) {
            try {
                t.req.Abort()
            }
            if (t.phase = "bg_models") {
                SetTimer(TikTestuAI, 0)
                aiTestTask := 0
                return
            }
            if (t.phase = "fallback_test") {
                UruchomKolejnegoKandydataTestuAI()
                return
            }
            if (t.phase = "fallback_list") {
                t.candidates := (t.prov = "gemini") ? ["gemini-3.5-flash-lite", "gemini-3.6-flash", "gemini-flash-latest"] : []
                UruchomKolejnegoKandydataTestuAI()
                return
            }
            SetTimer(TikTestuAI, 0)
            aiTestStatus := "Przekroczono czas odpowiedzi serwera (" Round(elapsed / 1000.0) " s) — sprawdź internet lub klucz"
            aiTestKolor := 0xFFF43F5E
            aiTestTask := 0
            OdtworzDzwiekUI("warn")
            return
        }
        sec := Floor(elapsed / 1000)
        if (t.phase != "bg_models" && sec != t.lastSec && sec >= 1) {
            t.lastSec := sec
            aiTestStatus := t.baseMsg " (" sec " s)"
        }
        return
    }

    st := 0
    body := ""
    try {
        st := t.req.Status
        body := WyciagnijTekstUTF8ZResponse(t.req, (t.phase = "detect_only" || t.phase = "fallback_list" || t.phase = "bg_models") ? 500000 : 60000)
    } catch as err {
        SetTimer(TikTestuAI, 0)
        if (t.phase != "bg_models") {
            aiTestStatus := "Błąd odczytu odpowiedzi API: " SubStr(OczyscTekst(err.Message), 1, 90)
            aiTestKolor := 0xFFF43F5E
            OdtworzDzwiekUI("warn")
        }
        aiTestTask := 0
        return
    }

    if (t.phase = "bg_models") {
        if (st = 200) {
            ParsujListeModeliAI(t.prov, body)
        }
        SetTimer(TikTestuAI, 0)
        aiTestTask := 0
        return
    }

    if (t.phase = "detect_only") {
        SetTimer(TikTestuAI, 0)
        aiTestTask := 0
        if (st != 200) {
            errMsg := WyciagnijBladApiAI(body, 110)
            aiTestStatus := "Błąd HTTP " st (errMsg != "" ? (": " errMsg) : " — nie udało się pobrać modeli")
            aiTestKolor := 0xFFF43F5E
            OdtworzDzwiekUI("warn")
            return
        }
        modele := ParsujListeModeliAI(t.prov, body)
        if (modele.Length = 0) {
            aiTestStatus := "Nie znaleziono tekstowych modeli dla tego klucza API"
            aiTestKolor := 0xFFFBBF24
            OdtworzDzwiekUI("warn")
            return
        }
        curM := ""
        try {
            curM := Trim(poleAiModel.Value)
        }
        jestNaLiscie := false
        for mm in modele {
            if (StrLower(mm) = StrLower(curM)) {
                jestNaLiscie := true
                break
            }
        }
        if (!jestNaLiscie || curM = "" || RegExMatch(curM, "i)^gemini-(?:1\.|2\.0|2\.5)")) {
            try {
                poleAiModel.Value := modele[1]
            }
            curM := modele[1]
        }
        aiTestStatus := "✓ Wykryto " modele.Length " modeli dla Twojego klucza • Wybrano: " curM
        aiTestKolor := 0xFF34D399
        OdtworzDzwiekUI("on")
        LogujZdarzenie("OK", "AI: wykryto " modele.Length " dostępnych modeli " NazwaDostawcyAI(t.prov) " (top: " modele[1] ")")
        return
    }

    if (t.phase = "test_primary") {
        if (st = 200) {
            txt := WyciagnijTekstZOdpowiedziAI(t.prov, body)
            if (txt != "") {
                aiTestStatus := "✓ Połączono z " t.model " (" elapsed " ms) — silnik AI gotowy!"
                aiTestKolor := 0xFF34D399
                OdtworzDzwiekUI("on")
                if !aiLiveModele.Has(t.prov) {
                    reqBg := WyslijAsyncListeModeliAI(t.prov, t.key, t.url)
                    if reqBg {
                        t.phase := "bg_models"
                        t.req := reqBg
                        t.startTick := A_TickCount
                        return
                    }
                }
                SetTimer(TikTestuAI, 0)
                aiTestTask := 0
                return
            }
            SetTimer(TikTestuAI, 0)
            aiTestStatus := "Połączono (HTTP 200), ale pusta odpowiedź modelu — sprawdź nazwę modelu"
            aiTestKolor := 0xFFFBBF24
            aiTestTask := 0
            OdtworzDzwiekUI("warn")
            return
        }

        errMsg := WyciagnijBladApiAI(body, 220)
        if (errMsg != "") {
            LogujZdarzenie("WARN", "AI Test HTTP " st " (" t.model "): " errMsg)
        }
        errLowT := StrLower(errMsg)
        jestCtxT := (st = 400 && RegExMatch(errLowT, "context length|longer than|too long|token limit|num_ctx|maximum context|exceeds.*context"))
        jestThinkT := (st = 400 && RegExMatch(errLowT, "\bthink\b"))
        if (jestThinkT && !(t.HasProp("noThinkRetried") && t.noThinkRetried)) {
            t.noThinkRetried := true
            reqNoT := WyslijZapytanieAiSurowe(t.prov, t.key, t.model, t.url, 'Respond ONLY with valid JSON: {"ok":true}', 'Return {"ok":true}', false, true, 24000, 512, false)
            if reqNoT {
                t.req := reqNoT
                t.startTick := A_TickCount
                t.lastSec := 0
                return
            }
        }
        if (st = 404 || (st = 400 && !jestCtxT && !jestThinkT && RegExMatch(errLowT, "model.*(?:not found|does not exist|deprecated|retired|unavailable|no longer|unknown|invalid)|unknown model|invalid model|deprecated|no longer available"))) {
            t.origStatus := st
            t.origErr := errMsg
            t.hintModel := WyciagnijZalecanyModelZBledu(errMsg, t.model)
            t.baseMsg := (t.hintModel != "")
                ? ("Model " t.model " wycofany — przełączam na zalecany " t.hintModel "...")
                : ("Model " t.model " niedostępny (" st ") — szukam aktywnego modelu...")
            aiTestStatus := t.baseMsg
            aiTestKolor := 0xFFFBBF24
            if (t.hintModel != "") {
                cands := [t.hintModel]
                for fb in ((t.prov = "gemini") ? ["gemini-3.5-flash-lite", "gemini-3.6-flash", "gemini-flash-latest"] : []) {
                    if (StrLower(fb) != StrLower(t.hintModel) && StrLower(fb) != StrLower(t.model)) {
                        cands.Push(fb)
                    }
                }
                t.candidates := cands
                t.candIdx := 0
                UruchomKolejnegoKandydataTestuAI()
                return
            }
            reqList := WyslijAsyncListeModeliAI(t.prov, t.key, t.url)
            if reqList {
                t.phase := "fallback_list"
                t.req := reqList
                t.startTick := A_TickCount
                t.lastSec := 0
                return
            }
            t.candidates := (t.prov = "gemini") ? ["gemini-3.5-flash-lite", "gemini-3.6-flash", "gemini-flash-latest"] : []
            UruchomKolejnegoKandydataTestuAI()
            return
        }

        SetTimer(TikTestuAI, 0)
        aiTestStatus := "Błąd HTTP " st (errMsg != "" ? (": " errMsg) : " — sprawdź klucz API / model")
        aiTestKolor := 0xFFF43F5E
        aiTestTask := 0
        OdtworzDzwiekUI("warn")
        return
    }

    if (t.phase = "fallback_list") {
        wsz := (st = 200) ? ParsujListeModeliAI(t.prov, body) : []
        if (wsz.Length = 0 && t.prov = "gemini") {
            wsz := ["gemini-3.5-flash-lite", "gemini-3.6-flash", "gemini-flash-latest"]
        }
        cands := []
        for mm in wsz {
            if (StrLower(mm) != StrLower(t.model)) {
                cands.Push(mm)
            }
        }
        t.candidates := cands
        t.candIdx := 0
        UruchomKolejnegoKandydataTestuAI()
        return
    }

    if (t.phase = "fallback_test") {
        if (st = 200 && WyciagnijTekstZOdpowiedziAI(t.prov, body) != "") {
            try {
                poleAiModel.Value := t.curCand
            }
            SetTimer(TikTestuAI, 0)
            aiTestStatus := "✓ Auto-wybrano aktywny model: " t.curCand " (" elapsed " ms) — kliknij Zapisz!"
            aiTestKolor := 0xFF34D399
            OdtworzDzwiekUI("on")
            LogujZdarzenie("OK", "AI auto-przełączono niedostępny model " t.model " → " t.curCand " (" elapsed " ms)")
            if !aiLiveModele.Has(t.prov) {
                reqBg := WyslijAsyncListeModeliAI(t.prov, t.key, t.url)
                if reqBg {
                    t.phase := "bg_models"
                    t.req := reqBg
                    t.startTick := A_TickCount
                    SetTimer(TikTestuAI, 60)
                    return
                }
            }
            aiTestTask := 0
            return
        }
        UruchomKolejnegoKandydataTestuAI()
    }
}
; ============================================================
; SUBTELNE EFEKTY DŹWIĘKOWE UI W RAM (ZERO PLIKÓW NA DYSKU)
; ============================================================
ZbudujMajestatycznyChime(nuty, durMs, masterAmp := 0.38, attackMs := 6.0) {
    sr := 44100
    nSamples := Max(512, Round(sr * durMs / 1000.0))
    dataSize := nSamples * 4
    buf := Buffer(44 + dataSize, 0)

    StrPut("RIFF", buf.Ptr + 0, 4, "CP0")
    NumPut("uint", 36 + dataSize, buf, 4)
    StrPut("WAVE", buf.Ptr + 8, 4, "CP0")
    StrPut("fmt ", buf.Ptr + 12, 4, "CP0")
    NumPut("uint", 16, buf, 16)
    NumPut("ushort", 1, buf, 20)
    NumPut("ushort", 2, buf, 22)
    NumPut("uint", sr, buf, 24)
    NumPut("uint", sr * 4, buf, 28)
    NumPut("ushort", 4, buf, 32)
    NumPut("ushort", 16, buf, 34)
    StrPut("data", buf.Ptr + 36, 4, "CP0")
    NumPut("uint", dataSize, buf, 40)

    pi := 3.14159265359
    twoPi := 6.28318530718
    invSr := 1.0 / sr
    mixL := Buffer(nSamples * 4, 0)
    mixR := Buffer(nSamples * 4, 0)
    attS := Max(88, Round(sr * attackMs / 1000.0))

    for n in nuty {
        wL := twoPi * (n.f * 0.9987)
        wR := twoPi * (n.f * 1.0013)
        w2 := twoPi * (n.f * 2.0)
        w3 := twoPi * (n.f * 3.0)
        wSub := twoPi * (n.f * 0.5)
        startI := Max(0, Round(sr * n.del / 1000.0))
        dec := n.dec
        dec2 := dec * 2.15
        dec3 := dec * 3.60
        decSub := dec * 1.25
        wgt := n.w
        shim := n.sh
        subW := n.HasOwnProp("sub") ? n.sub : 0.16
        airW := shim * 0.28
        panL := n.HasOwnProp("pan") ? Clamp(0.76 - n.pan * 0.34, 0.36, 1.0) : 0.74
        panR := n.HasOwnProp("pan") ? Clamp(0.76 + n.pan * 0.34, 0.36, 1.0) : 0.74
        count := nSamples - startI
        Loop count {
            loc := A_Index - 1
            idx := startI + loc
            t := loc * invSr
            att := (loc < attS) ? (0.5 * (1.0 - Cos(pi * loc / attS))) : 1.0
            env := att * Exp(-dec * t)
            body := subW * Sin(wSub * t) * Exp(-decSub * t)
            over := shim * Sin(w2 * t) * Exp(-dec2 * t) + airW * Sin(w3 * t) * Exp(-dec3 * t)
            sL := (0.72 * Sin(wL * t) + body + over) * wgt * env * panL
            sR := (0.72 * Sin(wR * t + 0.08) + body + over) * wgt * env * panR
            off := idx * 4
            NumPut("float", NumGet(mixL, off, "float") + sL, mixL, off)
            NumPut("float", NumGet(mixR, off, "float") + sR, mixR, off)
        }
    }

    peak := 0.001
    Loop nSamples {
        off := (A_Index - 1) * 4
        v := Max(Abs(NumGet(mixL, off, "float")), Abs(NumGet(mixR, off, "float")))
        if (v > peak)
            peak := v
    }
    norm := masterAmp / Max(peak, 0.85)
    tailStart := Floor(nSamples * 0.66)
    tailLen := Max(1, nSamples - tailStart)

    Loop nSamples {
        idx := A_Index - 1
        off := idx * 4
        fade := (idx >= tailStart) ? (0.5 * (1.0 + Cos(pi * (idx - tailStart) / tailLen))) : 1.0
        xL := NumGet(mixL, off, "float") * norm * fade
        xR := NumGet(mixR, off, "float") * norm * fade
        softL := xL / (1.0 + 0.14 * Abs(xL))
        softR := xR / (1.0 + 0.14 * Abs(xR))
        NumPut("short", Clamp(Round(softL * 32767.0), -32767, 32767), buf, 44 + idx * 4)
        NumPut("short", Clamp(Round(softR * 32767.0), -32767, 32767), buf, 46 + idx * 4)
    }
    return buf
}

OtworzSilnikAudioUI() {
    global audioVoices
    if (audioVoices.Length > 0)
        return true
    wfx := Buffer(18, 0)
    NumPut("ushort", 1, wfx, 0)
    NumPut("ushort", 2, wfx, 2)
    NumPut("uint", 44100, wfx, 4)
    NumPut("uint", 44100 * 4, wfx, 8)
    NumPut("ushort", 4, wfx, 12)
    NumPut("ushort", 16, wfx, 14)
    NumPut("ushort", 0, wfx, 16)
    hdrSize := (A_PtrSize = 8) ? 48 : 32
    Loop 4 {
        hOut := 0
        res := DllCall("winmm\waveOutOpen", "ptr*", &hOut, "uint", 0xFFFFFFFF, "ptr", wfx.Ptr, "uptr", 0, "uptr", 0, "uint", 0, "uint")
        if (res = 0 && hOut)
            audioVoices.Push({ hOut: hOut, hdr: Buffer(hdrSize, 0), prepared: false, bufRef: 0 })
        else
            break
    }
    return (audioVoices.Length > 0)
}

ZamknijSilnikAudioUI() {
    global audioVoices
    hdrSize := (A_PtrSize = 8) ? 48 : 32
    for v in audioVoices {
        if v.hOut {
            try DllCall("winmm\waveOutReset", "ptr", v.hOut)
            if v.prepared {
                try DllCall("winmm\waveOutUnprepareHeader", "ptr", v.hOut, "ptr", v.hdr.Ptr, "uint", hdrSize)
                v.prepared := false
            }
            try DllCall("winmm\waveOutClose", "ptr", v.hOut)
            v.hOut := 0
        }
    }
    audioVoices := []
}

ZbudujPojedynczyDzwiekUI(nazwa) {
    global dzwiekiWav
    if dzwiekiWav.Has(nazwa)
        return
    switch nazwa {
        case "click":
            dzwiekiWav["click"] := ZbudujMajestatycznyChime([
                { f: 739.99, del: 0, w: 0.72, dec: 18.0, sh: 0.20, sub: 0.24, pan: -0.16 },
                { f: 1108.73, del: 6, w: 0.34, dec: 21.0, sh: 0.14, sub: 0.08, pan: 0.16 }
            ], 155, 0.32, 2.5)
        case "stepUp":
            dzwiekiWav["stepUp"] := ZbudujMajestatycznyChime([
                { f: 783.99, del: 0, w: 0.72, dec: 17.5, sh: 0.22, sub: 0.22, pan: -0.20 },
                { f: 1174.66, del: 7, w: 0.38, dec: 20.0, sh: 0.15, sub: 0.08, pan: 0.22 }
            ], 165, 0.33, 2.5)
        case "stepDown":
            dzwiekiWav["stepDown"] := ZbudujMajestatycznyChime([
                { f: 659.25, del: 0, w: 0.72, dec: 17.5, sh: 0.18, sub: 0.24, pan: 0.18 },
                { f: 987.77, del: 7, w: 0.32, dec: 20.5, sh: 0.12, sub: 0.08, pan: -0.18 }
            ], 165, 0.32, 2.5)
        case "check":
            dzwiekiWav["check"] := ZbudujMajestatycznyChime([
                { f: 587.33, del: 0, w: 0.60, dec: 7.4, sh: 0.18, sub: 0.18, pan: -0.32 },
                { f: 880.00, del: 32, w: 0.50, dec: 8.0, sh: 0.16, sub: 0.10, pan: 0.00 },
                { f: 1318.51, del: 64, w: 0.36, dec: 8.8, sh: 0.14, sub: 0.04, pan: 0.32 }
            ], 360, 0.35, 5.0)
        case "on":
            dzwiekiWav["on"] := ZbudujMajestatycznyChime([
                { f: 523.25, del: 0, w: 0.66, dec: 6.4, sh: 0.18, sub: 0.26, pan: -0.32 },
                { f: 783.99, del: 24, w: 0.58, dec: 6.9, sh: 0.17, sub: 0.14, pan: 0.26 },
                { f: 987.77, del: 48, w: 0.44, dec: 7.5, sh: 0.14, sub: 0.06, pan: -0.16 },
                { f: 1174.66, del: 72, w: 0.32, dec: 8.2, sh: 0.11, sub: 0.04, pan: 0.30 }
            ], 440, 0.38, 4.5)
        case "off":
            dzwiekiWav["off"] := ZbudujMajestatycznyChime([
                { f: 783.99, del: 0, w: 0.54, dec: 8.2, sh: 0.12, sub: 0.14, pan: 0.24 },
                { f: 587.33, del: 24, w: 0.60, dec: 7.5, sh: 0.10, sub: 0.22, pan: -0.18 },
                { f: 523.25, del: 48, w: 0.46, dec: 6.9, sh: 0.08, sub: 0.26, pan: 0.10 }
            ], 370, 0.34, 4.5)
        case "preset":
            dzwiekiWav["preset"] := ZbudujMajestatycznyChime([
                { f: 659.25, del: 0, w: 0.62, dec: 6.4, sh: 0.18, sub: 0.22, pan: -0.26 },
                { f: 987.77, del: 22, w: 0.50, dec: 7.2, sh: 0.16, sub: 0.10, pan: 0.28 },
                { f: 1479.98, del: 46, w: 0.30, dec: 8.6, sh: 0.11, sub: 0.04, pan: -0.12 }
            ], 400, 0.36, 4.5)
        case "theme":
            dzwiekiWav["theme"] := ZbudujMajestatycznyChime([
                { f: 349.23, del: 0, w: 0.58, dec: 5.0, sh: 0.14, sub: 0.18, pan: -0.36 },
                { f: 523.25, del: 24, w: 0.56, dec: 5.4, sh: 0.16, sub: 0.14, pan: 0.34 },
                { f: 783.99, del: 48, w: 0.48, dec: 6.0, sh: 0.15, sub: 0.08, pan: -0.22 },
                { f: 880.00, del: 72, w: 0.36, dec: 6.6, sh: 0.12, sub: 0.04, pan: 0.24 },
                { f: 1318.51, del: 96, w: 0.26, dec: 7.4, sh: 0.10, sub: 0.02, pan: 0.00 }
            ], 540, 0.39, 7.0)
        case "update":
            dzwiekiWav["update"] := ZbudujMajestatycznyChime([
                { f: 523.25, del: 0, w: 0.58, dec: 4.1, sh: 0.17, sub: 0.26, pan: -0.38 },
                { f: 659.25, del: 42, w: 0.54, dec: 4.3, sh: 0.17, sub: 0.18, pan: 0.34 },
                { f: 783.99, del: 84, w: 0.54, dec: 4.6, sh: 0.17, sub: 0.12, pan: -0.28 },
                { f: 987.77, del: 126, w: 0.46, dec: 4.9, sh: 0.15, sub: 0.06, pan: 0.28 },
                { f: 1174.66, del: 168, w: 0.42, dec: 5.2, sh: 0.13, sub: 0.04, pan: -0.14 },
                { f: 1567.98, del: 210, w: 0.32, dec: 5.8, sh: 0.10, sub: 0.02, pan: 0.14 }
            ], 720, 0.42, 7.5)
        case "warn":
            dzwiekiWav["warn"] := ZbudujMajestatycznyChime([
                { f: 392.00, del: 0, w: 0.64, dec: 8.4, sh: 0.08, sub: 0.20, pan: -0.18 },
                { f: 329.63, del: 76, w: 0.58, dec: 8.0, sh: 0.06, sub: 0.22, pan: 0.18 }
            ], 340, 0.34, 5.0)
    }
}

InicjalizujDzwiekiUIKrok() {
    global dzwiekiInitIdx
    static kolejnosc := ["click", "stepUp", "stepDown", "on", "off", "preset", "check", "theme", "warn", "update"]
    if (dzwiekiInitIdx = 0)
        OtworzSilnikAudioUI()
    dzwiekiInitIdx += 1
    if (dzwiekiInitIdx > kolejnosc.Length) {
        SetTimer(InicjalizujDzwiekiUIKrok, 0)
        return
    }
    ZbudujPojedynczyDzwiekUI(kolejnosc[dzwiekiInitIdx])
    if (dzwiekiInitIdx >= kolejnosc.Length)
        SetTimer(InicjalizujDzwiekiUIKrok, 0)
}

OdtworzDzwiekUI(nazwa := "click") {
    global optDzwiekiUI, dzwiekiWav, audioVoices, audioVoiceIdx
    if !optDzwiekiUI
        return
    if !dzwiekiWav.Has(nazwa)
        ZbudujPojedynczyDzwiekUI(nazwa)
    if !dzwiekiWav.Has(nazwa)
        return
    buf := dzwiekiWav[nazwa]

    if (audioVoices.Length = 0)
        OtworzSilnikAudioUI()
    if (audioVoices.Length > 0) {
        hdrSize := (A_PtrSize = 8) ? 48 : 32
        flagOff := (A_PtrSize = 8) ? 24 : 16
        wybrany := 0
        for v in audioVoices {
            if (!v.prepared || (NumGet(v.hdr, flagOff, "uint") & 1)) {
                wybrany := v
                break
            }
        }
        if !wybrany {
            audioVoiceIdx := Mod(audioVoiceIdx, audioVoices.Length) + 1
            wybrany := audioVoices[audioVoiceIdx]
        }
        if wybrany.prepared {
            if !(NumGet(wybrany.hdr, flagOff, "uint") & 1) {
                try DllCall("winmm\waveOutReset", "ptr", wybrany.hOut)
            }
            try DllCall("winmm\waveOutUnprepareHeader", "ptr", wybrany.hOut, "ptr", wybrany.hdr.Ptr, "uint", hdrSize)
            wybrany.prepared := false
        }
        NumPut("ptr", buf.Ptr + 44, wybrany.hdr, 0)
        NumPut("uint", buf.Size - 44, wybrany.hdr, A_PtrSize)
        NumPut("uint", 0, wybrany.hdr, flagOff)
        NumPut("uint", 0, wybrany.hdr, flagOff + 4)
        wybrany.bufRef := buf
        if (DllCall("winmm\waveOutPrepareHeader", "ptr", wybrany.hOut, "ptr", wybrany.hdr.Ptr, "uint", hdrSize, "uint") = 0) {
            wybrany.prepared := true
            if (DllCall("winmm\waveOutWrite", "ptr", wybrany.hOut, "ptr", wybrany.hdr.Ptr, "uint", hdrSize, "uint") = 0)
                return
        }
    }
    try DllCall("winmm\PlaySoundW", "ptr", 0, "ptr", 0, "uint", 0)
    try DllCall("winmm\PlaySoundW", "ptr", buf.Ptr, "ptr", 0, "uint", 0x0007)
}

; ============================================================
; KONSOLA ZDARZEŃ + WŁASNY HUD TOAST GDI+
; ============================================================
LogujZdarzenie(typ, tekst) {
    global logLista, logMax, logScroll, logEntryAnim
    tekst := SanityzujSekrety(tekst)
    czas := Format("{:02}:{:02}:{:02}", A_Hour, A_Min, A_Sec)
    kolor := 0xFFCBD5E1
    switch typ {
        case "SCAN":   kolor := 0xFF38BDF8
        case "MERGE":  kolor := 0xFFC084FC
        case "VERIFY": kolor := 0xFFE9D5FF
        case "OK":     kolor := 0xFF34D399
        case "WARN":   kolor := 0xFFFBBF24
        case "ERR":    kolor := 0xFFF43F5E
    }
    logLista.Push({ czas: czas, typ: typ, tekst: tekst, kolor: kolor })
    while (logLista.Length > logMax)
        logLista.RemoveAt(1)
    logScroll := 0
    logEntryAnim := 0.0
}

WyczyscKonsole() {
    global logLista, logScroll, animLogScroll
    logLista := []
    logScroll := 0
    animLogScroll := 0.0
    OdtworzDzwiekUI("click")
    LogujZdarzenie("OK", "Wyczyszczono konsolę zdarzeń")
}

KopiujKonsole() {
    global logLista
    if (logLista.Length = 0) {
        PokazHUD("Konsola jest pusta", 0xFFFBBF24)
        return
    }
    out := ""
    for item in logLista
        out .= "[" item.czas "] [" item.typ "] " item.tekst "`r`n"
    A_Clipboard := out
    OdtworzDzwiekUI("click")
    LogujZdarzenie("OK", "Skopiowano logi (" logLista.Length " wpisów) do schowka")
    PokazHUD("Skopiowano logi do schowka", 0xFF34D399)
}

UstawStatusBazy(tekst, kolor := 0) {
    global bazaStatusTekst, bazaStatusKolor, ostatniStatusTekst, statusAnim
    tekst := SanityzujSekrety(tekst)
    bazaStatusTekst := tekst
    if (kolor != 0)
        bazaStatusKolor := kolor
    if (bazaStatusTekst != ostatniStatusTekst) {
        ostatniStatusTekst := bazaStatusTekst
        statusAnim := 0.0
    }
}

PobierzCzasSek() {
    global qpcFreq
    cnt := 0
    DllCall("QueryPerformanceCounter", "int64*", &cnt)
    return cnt / qpcFreq
}

UstawSzybkiTimer(wlacz) {
    global szybkiTimerAktywny, oknoOtwarte, oknoZminimalizowane, hudFaza
    potrzebny := wlacz || (oknoOtwarte && !oknoZminimalizowane) || (hudFaza != "idle")
    if (potrzebny && !szybkiTimerAktywny) {
        try DllCall("winmm\timeBeginPeriod", "uint", 1)
        szybkiTimerAktywny := true
    } else if (!potrzebny && szybkiTimerAktywny) {
        try DllCall("winmm\timeEndPeriod", "uint", 1)
        szybkiTimerAktywny := false
    }
}

KrokSprezyny(&pos, &vel, target, stiffness, damping, dt) {
    force := (target - pos) * stiffness
    vel := (vel + force * dt) * Exp(-damping * dt)
    pos += vel * dt
    if (Abs(target - pos) < 0.0015 && Abs(vel) < 0.01) {
        pos := target
        vel := 0.0
    }
}

PrzesunOknoSzybko(hwnd, x, y) {
    global lastWinY
    iy := Round(y)
    if (iy = lastWinY)
        return
    lastWinY := iy
    DllCall("SetWindowPos", "ptr", hwnd, "ptr", 0, "int", Round(x), "int", iy, "int", 0, "int", 0, "uint", 0x0015)
}

UstawWarstweOkna(hwnd, wlacz) {
    global oknoWarstwaAktywna
    if (wlacz = oknoWarstwaAktywna)
        return
    fnGet := (A_PtrSize = 8) ? "GetWindowLongPtrW" : "GetWindowLongW"
    fnSet := (A_PtrSize = 8) ? "SetWindowLongPtrW" : "SetWindowLongW"
    ex := DllCall(fnGet, "ptr", hwnd, "int", -20, "ptr")
    noweEx := wlacz ? (ex | 0x80000) : (ex & ~0x80000)
    if (noweEx != ex)
        DllCall(fnSet, "ptr", hwnd, "int", -20, "ptr", noweEx, "ptr")
    oknoWarstwaAktywna := wlacz
}

UstawAlfaOknaSzybko(hwnd, alfa) {
    global lastWinAlpha, oknoWarstwaAktywna
    a := (alfa = "Off") ? 255 : Clamp(Round(alfa), 0, 255)
    if (a = lastWinAlpha && ((a < 255) = oknoWarstwaAktywna))
        return
    lastWinAlpha := a
    if (a < 255) {
        UstawWarstweOkna(hwnd, true)
        DllCall("SetLayeredWindowAttributes", "ptr", hwnd, "uint", 0, "uchar", a, "uint", 2)
    } else if oknoWarstwaAktywna {
        DllCall("SetLayeredWindowAttributes", "ptr", hwnd, "uint", 0, "uchar", 255, "uint", 2)
        UstawWarstweOkna(hwnd, false)
    }
}

UkryjHUDNatychmiast() {
    global hudGui, hudAlpha, hudSlide, hudSlideVel, hudFaza
    SetTimer(HudTick, 0)
    hudAlpha := 0.0
    hudSlide := 1.0
    hudSlideVel := 0.0
    hudFaza := "idle"
    if hudGui {
        try hudGui.Hide()
    }
    UstawSzybkiTimer(false)
}

PokazHUD(tekst, kolor := 0) {
    global optHud, hudGui, hudTekst, hudKolor, hudAlpha, hudSlide, hudSlideVel, hudLastTime, hudFaza, hudHoldDo
    tekst := SanityzujSekrety(tekst)
    if !optHud
        return
    if (kolor = 0)
        kolor := PobierzPaleteMotywu().accent1

    hudTekst := tekst
    hudKolor := kolor
    if (hudFaza = "idle" || hudFaza = "out") {
        hudSlide := 1.0
        hudSlideVel := 0.0
    }
    hudFaza := "in"
    hudLastTime := PobierzCzasSek()
    hudHoldDo := hudLastTime + 2.35

    if !hudGui
        hudGui := Gui("-Caption +AlwaysOnTop +ToolWindow +E0x80000 +E0x20 -DPIScale", "Promo Codes Finder HUD")

    UstawSzybkiTimer(true)
    RenderHUD()
    if !DllCall("IsWindowVisible", "ptr", hudGui.Hwnd) {
        try hudGui.Show("NA")
    }
    SetTimer(HudTick, 7)
}

ZwolnijBuforHUD() {
    global hudMemDC, hudMemBM, hudOldBM, pHudG, hudBufW, hudBufH, pHudPath, pHudBrush, pHudPen
    if pHudPath {
        try DllCall("gdiplus\GdipDeletePath", "ptr", pHudPath)
        pHudPath := 0
    }
    if pHudBrush {
        try DllCall("gdiplus\GdipDeleteBrush", "ptr", pHudBrush)
        pHudBrush := 0
    }
    if pHudPen {
        try DllCall("gdiplus\GdipDeletePen", "ptr", pHudPen)
        pHudPen := 0
    }
    if pHudG {
        try DllCall("gdiplus\GdipDeleteGraphics", "ptr", pHudG)
        pHudG := 0
    }
    if hudMemDC {
        if hudOldBM {
            try DllCall("SelectObject", "ptr", hudMemDC, "ptr", hudOldBM)
        }
        if hudMemBM {
            try DllCall("DeleteObject", "ptr", hudMemBM)
        }
        try DllCall("DeleteDC", "ptr", hudMemDC)
        hudMemDC := 0, hudMemBM := 0, hudOldBM := 0
    }
    hudBufW := 0, hudBufH := 0
}

ZapewnijBuforHUD(screenDC, pw, ph) {
    global hudMemDC, hudMemBM, hudOldBM, pHudG, hudBufW, hudBufH, pHudPath, pHudBrush, pHudPen, scale
    static bi := Buffer(40, 0)

    if (hudMemDC && pHudG && pHudPath && pHudBrush && pHudPen && hudBufW = pw && hudBufH = ph)
        return true

    ZwolnijBuforHUD()
    hudMemDC := DllCall("CreateCompatibleDC", "ptr", screenDC, "ptr")
    if !hudMemDC
        return false

    NumPut("uint", 40, bi, 0)
    NumPut("int", pw, bi, 4)
    NumPut("int", -ph, bi, 8)
    NumPut("ushort", 1, bi, 12)
    NumPut("ushort", 32, bi, 14)

    pBits := 0
    hudMemBM := DllCall("CreateDIBSection", "ptr", hudMemDC, "ptr", bi, "uint", 0, "ptr*", &pBits, "ptr", 0, "uint", 0, "ptr")
    if !hudMemBM {
        ZwolnijBuforHUD()
        return false
    }
    hudOldBM := DllCall("SelectObject", "ptr", hudMemDC, "ptr", hudMemBM, "ptr")

    DllCall("gdiplus\GdipCreateFromHDC", "ptr", hudMemDC, "ptr*", &pHudG)
    if !pHudG {
        ZwolnijBuforHUD()
        return false
    }
    DllCall("gdiplus\GdipSetSmoothingMode", "ptr", pHudG, "int", 4)
    DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", pHudG, "int", 4)
    if (scale != 1.0)
        DllCall("gdiplus\GdipScaleWorldTransform", "ptr", pHudG, "float", scale, "float", scale, "int", 0)

    DllCall("gdiplus\GdipCreatePath", "int", 0, "ptr*", &pHudPath)
    DllCall("gdiplus\GdipCreateSolidFill", "uint", 0xFFFFFFFF, "ptr*", &pHudBrush)
    DllCall("gdiplus\GdipCreatePen1", "uint", 0xFFFFFFFF, "float", 1.25, "int", 2, "ptr*", &pHudPen)
    hudBufW := pw
    hudBufH := ph
    return true
}

HudTick() {
    global hudGui, hudAlpha, hudSlide, hudSlideVel, hudLastTime, hudFaza, hudHoldDo
    if (!hudGui || hudFaza = "idle") {
        SetTimer(HudTick, 0)
        UstawSzybkiTimer(false)
        return
    }
    teraz := PobierzCzasSek()
    dt := Clamp(teraz - hudLastTime, 0.002, 0.033)
    hudLastTime := teraz

    if (hudFaza = "in") {
        KrokSprezyny(&hudSlide, &hudSlideVel, 0.0, 290.0, 22.0, dt)
        hudAlpha := Min(1.0, hudAlpha + dt * 6.4)
        if (hudAlpha >= 0.995 && Abs(hudSlide) < 0.004) {
            hudAlpha := 1.0, hudSlide := 0.0, hudSlideVel := 0.0, hudFaza := "hold"
        }
    } else if (hudFaza = "hold") {
        if (teraz >= hudHoldDo) {
            hudFaza := "out", hudSlideVel := 0.0
        }
    } else if (hudFaza = "out") {
        KrokSprezyny(&hudSlide, &hudSlideVel, 1.0, 210.0, 20.0, dt)
        hudAlpha := Max(0.0, hudAlpha - dt * 4.8)
        if (hudAlpha <= 0.005) {
            hudAlpha := 0.0, hudSlide := 1.0, hudSlideVel := 0.0, hudFaza := "idle"
            try hudGui.Hide()
            SetTimer(HudTick, 0)
            UstawSzybkiTimer(false)
            return
        }
    }
    RenderHUD()
}

RenderHUD() {
    global hudGui, hudTekst, hudKolor, hudAlpha, hudSlide, hudHoldDo, hudFaza, scale, czcionki, formaty, gdipLoaded
    global hudMemDC, pHudG, pHudPath, pHudBrush, pHudPen, renderWToku
    global fnGraphicsClear, fnCreateLineBrush, fnFillPath, fnDeleteBrush, fnSetPenColor, fnSetPenWidth, fnDrawPath
    global fnSetSolidFillColor, fnFillEllipse, fnDrawString
    static ptSrc := Buffer(8, 0), ptDst := Buffer(8, 0), sz := Buffer(8, 0), blend := Buffer(4, 0)
    static hPt1 := Buffer(8, 0), hPt2 := Buffer(8, 0), hRc := Buffer(16, 0)

    if (!hudGui || !gdipLoaded || renderWToku)
        return
    Critical("On")
    screenDC := 0
    try {
        pal := PobierzAktywnaPalete()
        lw := Clamp(Round(StrLen(hudTekst) * 7.8 + 74), 228, 464)
        lh := 44
        pw := Round(lw * scale)
        ph := Round(lh * scale)

        MonitorGetWorkArea(MonitorGetPrimary(), &wL, &wT, &wR, &wB)
        slideOffset := Round(hudSlide * 54 * scale)
        posX := wR - pw - Round(20 * scale) + slideOffset
        posY := wB - ph - Round(20 * scale)

        screenDC := DllCall("GetDC", "ptr", 0, "ptr")
        if !screenDC
            return
        if !ZapewnijBuforHUD(screenDC, pw, ph)
            return

        DllCall(fnGraphicsClear, "ptr", pHudG, "uint", 0x00000000)
        WypelnijSciezkeZaokraglona(pHudPath, 2.0, 2.0, lw - 4.0, lh - 4.0, 15.0)
        NumPut("float", 2.0, "float", 2.0, hPt1)
        NumPut("float", lw - 2.0, "float", lh - 2.0, hPt2)
        pB1 := 0
        DllCall(fnCreateLineBrush, "ptr", hPt1, "ptr", hPt2,
            "uint", (0xEC << 24) | (pal.bg1 & 0xFFFFFF),
            "uint", (0xEC << 24) | (pal.bg2 & 0xFFFFFF), "int", 3, "ptr*", &pB1)
        if pB1 {
            DllCall(fnFillPath, "ptr", pHudG, "ptr", pB1, "ptr", pHudPath)
            DllCall(fnDeleteBrush, "ptr", pB1)
        }
        DllCall(fnSetPenColor, "ptr", pHudPen, "uint", (0xB8 << 24) | (hudKolor & 0xFFFFFF))
        DllCall(fnSetPenWidth, "ptr", pHudPen, "float", 1.25)
        DllCall(fnDrawPath, "ptr", pHudG, "ptr", pHudPen, "ptr", pHudPath)

        DllCall(fnSetSolidFillColor, "ptr", pHudBrush, "uint", (0x48 << 24) | (hudKolor & 0xFFFFFF))
        DllCall(fnFillEllipse, "ptr", pHudG, "ptr", pHudBrush, "float", 14.0, "float", 14.0, "float", 16.0, "float", 16.0)
        DllCall(fnSetSolidFillColor, "ptr", pHudBrush, "uint", hudKolor)
        DllCall(fnFillEllipse, "ptr", pHudG, "ptr", pHudBrush, "float", 18.0, "float", 18.0, "float", 8.0, "float", 8.0)

        NumPut("float", 34.0, "float", 2.0, "float", lw - 46.0, "float", lh - 7.0, hRc)
        DllCall(fnSetSolidFillColor, "ptr", pHudBrush, "uint", 0xFFF8FAFC)
        DllCall(fnDrawString, "ptr", pHudG, "wstr", hudTekst, "int", -1, "ptr", czcionki["pill"], "ptr", hRc, "ptr", formaty["leftM"], "ptr", pHudBrush)

        pozostalo := Clamp((hudHoldDo - PobierzCzasSek()) / 2.35, 0.0, 1.0)
        if (hudFaza = "out")
            pozostalo := 0.0
        if (pozostalo > 0.005) {
            barW := Max(5.0, (lw - 28.0) * pozostalo)
            WypelnijSciezkeZaokraglona(pHudPath, 14.0, lh - 6.0, barW, 2.5, 1.25)
            NumPut("float", 14.0, "float", lh - 6.0, hPt1)
            NumPut("float", 14.0 + barW, "float", lh - 3.5, hPt2)
            pB2 := 0
            DllCall(fnCreateLineBrush, "ptr", hPt1, "ptr", hPt2,
                "uint", (0x95 << 24) | (hudKolor & 0xFFFFFF),
                "uint", (0xE8 << 24) | (MieszajKolor(hudKolor, 0xFFFFFFFF, 0.45) & 0xFFFFFF), "int", 3, "ptr*", &pB2)
            if pB2 {
                DllCall(fnFillPath, "ptr", pHudG, "ptr", pB2, "ptr", pHudPath)
                DllCall(fnDeleteBrush, "ptr", pB2)
            }
        }

        NumPut("int", posX, "int", posY, ptDst)
        NumPut("int", pw, "int", ph, sz)
        NumPut("uchar", 0, "uchar", 0, "uchar", Round(Clamp(hudAlpha, 0.0, 1.0) * 248), "uchar", 1, blend)

        DllCall("UpdateLayeredWindow", "ptr", hudGui.Hwnd, "ptr", screenDC, "ptr", ptDst, "ptr", sz,
            "ptr", hudMemDC, "ptr", ptSrc, "uint", 0, "ptr", blend, "uint", 2)
    } finally {
        if screenDC {
            try DllCall("ReleaseDC", "ptr", 0, "ptr", screenDC)
        }
        Critical("Off")
    }
}
; ============================================================
; SILNIK WYSZUKIWARKI KODÓW RABATOWYCH (CAŁY INTERNET + DEDUPLIKACJA)
; ============================================================
; ============================================================
; BEZPIECZEŃSTWO: DPAPI, MASKOWANIE SEKRETÓW, HTTPS, SSRF, ZIP-SLIP, SHA-256
; ============================================================
KodujBase64Proste(buf, byteLen) {
    if (byteLen <= 0) {
        return ""
    }
    outLen := 0
    if !DllCall("crypt32\CryptBinaryToStringW", "ptr", buf, "uint", byteLen, "uint", 0x40000001, "ptr", 0, "uint*", &outLen) {
        return ""
    }
    strBuf := Buffer(outLen * 2, 0)
    if !DllCall("crypt32\CryptBinaryToStringW", "ptr", buf, "uint", byteLen, "uint", 0x40000001, "ptr", strBuf, "uint*", &outLen) {
        return ""
    }
    return StrGet(strBuf, "UTF-16")
}

SzyfrujDPAPI(plain) {
    if (plain = "") {
        return ""
    }
    cb := StrPut(plain, "UTF-8") - 1
    if (cb <= 0) {
        return ""
    }
    inData := Buffer(cb, 0)
    StrPut(plain, inData, cb, "UTF-8")
    blobSize := A_PtrSize * 2
    blobIn := Buffer(blobSize, 0)
    blobOut := Buffer(blobSize, 0)
    NumPut("uint", cb, blobIn, 0)
    NumPut("ptr", inData.Ptr, blobIn, A_PtrSize)
    ; CRYPTPROTECT_UI_FORBIDDEN = 0x1
    ok := DllCall("crypt32\CryptProtectData", "ptr", blobIn, "ptr", 0, "ptr", 0, "ptr", 0, "ptr", 0, "uint", 0x1, "ptr", blobOut)
    DllCall("RtlZeroMemory", "ptr", inData.Ptr, "uptr", cb)
    if !ok {
        return ""
    }
    outCb := NumGet(blobOut, 0, "uint")
    outPtr := NumGet(blobOut, A_PtrSize, "ptr")
    res := ""
    if (outPtr && outCb > 0) {
        res := KodujBase64Proste(outPtr, outCb)
        DllCall("RtlZeroMemory", "ptr", outPtr, "uptr", outCb)
    }
    if outPtr {
        DllCall("kernel32\LocalFree", "ptr", outPtr)
    }
    return res
}

OdszyfrujDPAPI(b64) {
    s := RegExReplace(Trim(b64), "\s+", "")
    if (s = "") {
        return ""
    }
    outLen := 0
    if !DllCall("crypt32\CryptStringToBinaryW", "wstr", s, "uint", 0, "uint", 1, "ptr", 0, "uint*", &outLen, "ptr", 0, "ptr", 0) {
        return ""
    }
    if (outLen <= 0 || outLen > 65536) {
        return ""
    }
    inBuf := Buffer(outLen, 0)
    if !DllCall("crypt32\CryptStringToBinaryW", "wstr", s, "uint", 0, "uint", 1, "ptr", inBuf, "uint*", &outLen, "ptr", 0, "ptr", 0) {
        return ""
    }
    blobSize := A_PtrSize * 2
    blobIn := Buffer(blobSize, 0)
    blobOut := Buffer(blobSize, 0)
    NumPut("uint", outLen, blobIn, 0)
    NumPut("ptr", inBuf.Ptr, blobIn, A_PtrSize)
    ok := DllCall("crypt32\CryptUnprotectData", "ptr", blobIn, "ptr", 0, "ptr", 0, "ptr", 0, "ptr", 0, "uint", 0x1, "ptr", blobOut)
    if !ok {
        return ""
    }
    outCb := NumGet(blobOut, 0, "uint")
    outPtr := NumGet(blobOut, A_PtrSize, "ptr")
    res := ""
    if (outPtr && outCb > 0 && outCb <= 65536) {
        tmp := Buffer(outCb + 1, 0)
        DllCall("RtlMoveMemory", "ptr", tmp.Ptr, "ptr", outPtr, "uptr", outCb)
        res := StrGet(tmp, outCb, "UTF-8")
        DllCall("RtlZeroMemory", "ptr", tmp.Ptr, "uptr", outCb)
        DllCall("RtlZeroMemory", "ptr", outPtr, "uptr", outCb)
    }
    if outPtr {
        DllCall("kernel32\LocalFree", "ptr", outPtr)
    }
    return res
}

SanityzujSekrety(tekst) {
    global aiApiKey, newsletterEmail
    s := String(tekst)
    if (s = "") {
        return ""
    }
    if (aiApiKey != "" && StrLen(aiApiKey) >= 6) {
        s := StrReplace(s, aiApiKey, "[UKRYTY_KLUCZ]")
    }
    if (newsletterEmail != "" && InStr(newsletterEmail, "@")) {
        s := StrReplace(s, newsletterEmail, MaskujEmail(newsletterEmail))
    }
    s := RegExReplace(s, "i)(Authorization\s*:\s*Bearer\s+)[^\s\x22\x27]+", "$1[UKRYTO]")
    s := RegExReplace(s, "i)(Bearer\s+)[A-Za-z0-9._~+/=-]{12,}", "$1[UKRYTO]")
    s := RegExReplace(s, "i)([?&]|\b)(key=)[^\s&\x22\x27,;]+", "$1$2[UKRYTO]")
    s := RegExReplace(s, "(?<![A-Za-z0-9])(?:AIza[0-9A-Za-z_-]{20,}|sk-[0-9A-Za-z_-]{16,}|gsk_[0-9A-Za-z_-]{16,}|ghp_[0-9A-Za-z]{20,}|github_pat_[0-9A-Za-z_]{20,}|glpat-[0-9A-Za-z_-]{16,}|xox[baprs]-[0-9A-Za-z-]{10,})", "[UKRYTY_KLUCZ]")
    return s
}

SanityzujLogDoRaportu(tekst) {
    s := SanityzujSekrety(tekst)
    if (s = "") {
        return ""
    }
    s := RegExReplace(s, "(?<![A-Za-z0-9._%+-])[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}(?![A-Za-z0-9])", "[EMAIL]")
    s := RegExReplace(s, "i)([A-Za-z]:[\\/]Users[\\/])[^\\/\r\n]+", "$1<USER>")
    s := RegExReplace(s, "i)(/Users/)[^/\r\n]+", "$1<USER>")
    return s
}

CzyHostPrywatnyLubLoopback(host) {
    h := StrLower(Trim(host, " []"))
    if (h = "" || h = "localhost" || h = "::1" || h = "0.0.0.0" || h = "metadata.google.internal" || InStr(h, "@")) {
        return true
    }
    if (SubStr(h, -6) = ".local" || SubStr(h, -10) = ".localhost") {
        return true
    }
    ; Blokuj dziesiętne, heksadecymalne i skrócone IP (np. 2130706433, 0x7f000001, 127.1)
    if RegExMatch(h, "i)^(?:0x[0-9a-f.]+|\d+(?:\.\d+){0,2})$") {
        return true
    }
    if RegExMatch(h, "^(\d+)\.(\d+)\.(\d+)\.(\d+)$", &mIp) {
        ; Odrzuć notację ósemkową z zerem wiodącym (np. 0177.0.0.1) lub wartości > 255
        if RegExMatch(h, "(?:^|\.)0\d") {
            return true
        }
        a := Integer(mIp[1]), b := Integer(mIp[2]), c := Integer(mIp[3]), d := Integer(mIp[4])
        if (a > 255 || b > 255 || c > 255 || d > 255) {
            return true
        }
        if (a = 0 || a = 10 || a = 127 || (a = 169 && b = 254) || (a = 192 && b = 168) || (a = 172 && b >= 16 && b <= 31) || (a = 100 && b >= 64 && b <= 127)) {
            return true
        }
    }
    if InStr(h, ":") {
        if RegExMatch(h, "i)^(?:fe80:|fc|fd|::1$|::ffff:|::)") {
            return true
        }
    }
    return false
}

CzyBezpiecznyPublicznyUrl(url) {
    u := Trim(String(url))
    if (u = "" || StrLen(u) > 2048 || RegExMatch(u, "[\r\n\t\x00-\x1F]")) {
        return false
    }
    if !RegExMatch(u, "i)^https://([^/\?#]+)(?:/|\?|#|$)", &mAuth) {
        return false
    }
    auth := mAuth[1]
    ; Odrzuć userinfo '@' (np. https://github.com@evil.com/)
    if InStr(auth, "@") {
        return false
    }
    if !RegExMatch(auth, "i)^([^:]+)(?::(\d{1,5}))?$", &mHost) {
        return false
    }
    if (mHost[2] != "" && (Integer(mHost[2]) < 1 || Integer(mHost[2]) > 65535)) {
        return false
    }
    h := StrLower(mHost[1])
    if (h = "" || !InStr(h, ".") || !RegExMatch(h, "^[a-z0-9.-]+$") || CzyHostPrywatnyLubLoopback(h)) {
        return false
    }
    return true
}

CzyBezpiecznyAiUrl(url, prov := "") {
    u := Trim(String(url))
    if (u = "" || StrLen(u) > 1024 || RegExMatch(u, "[\r\n\t\x00-\x1F]")) {
        return false
    }
    if CzyBezpiecznyPublicznyUrl(u) {
        return true
    }
    ; Tylko lokalne Ollama może używać nieszyfrowanego HTTP na loopback 127.0.0.1 / localhost
    if (StrLower(Trim(prov)) = "ollama" && RegExMatch(u, "i)^http://(?:127\.0\.0\.1|localhost|\[::1\])(?::\d{1,5})?(?:/|$)")) {
        return true
    }
    return false
}

CzyHostGitHubAktualizacji(url) {
    if !CzyBezpiecznyPublicznyUrl(url) {
        return false
    }
    h := StrLower(WyciagnijHostZUrl(url))
    static allowed := Map("github.com",1,"api.github.com",1,"raw.githubusercontent.com",1,"objects.githubusercontent.com",1,"release-assets.githubusercontent.com",1,"codeload.github.com",1)
    return allowed.Has(h)
}

ObliczSha256Pliku(sciezkaPliku) {
    if (!FileExist(sciezkaPliku)) {
        return ""
    }
    hAlg := 0, hHash := 0, f := 0
    try {
        if (DllCall("bcrypt\BCryptOpenAlgorithmProvider", "ptr*", &hAlg, "wstr", "SHA256", "ptr", 0, "uint", 0, "int") != 0 || !hAlg) {
            return ""
        }
        if (DllCall("bcrypt\BCryptCreateHash", "ptr", hAlg, "ptr*", &hHash, "ptr", 0, "uint", 0, "ptr", 0, "uint", 0, "uint", 0, "int") != 0 || !hHash) {
            return ""
        }
        f := FileOpen(sciezkaPliku, "r")
        if !IsObject(f) {
            return ""
        }
        buf := Buffer(65536, 0)
        while ((nRead := f.RawRead(buf, 65536)) > 0) {
            if (DllCall("bcrypt\BCryptHashData", "ptr", hHash, "ptr", buf.Ptr, "uint", nRead, "uint", 0, "int") != 0) {
                return ""
            }
        }
        digest := Buffer(32, 0)
        if (DllCall("bcrypt\BCryptFinishHash", "ptr", hHash, "ptr", digest.Ptr, "uint", 32, "uint", 0, "int") != 0) {
            return ""
        }
        hex := ""
        Loop 32 {
            hex .= Format("{:02x}", NumGet(digest, A_Index - 1, "uchar"))
        }
        return hex
    } catch {
        return ""
    } finally {
        if IsObject(f) {
            try f.Close()
        }
        if hHash {
            DllCall("bcrypt\BCryptDestroyHash", "ptr", hHash)
        }
        if hAlg {
            DllCall("bcrypt\BCryptCloseAlgorithmProvider", "ptr", hAlg, "uint", 0)
        }
    }
}

BezpiecznieRozpakujZip(zipPath, destDir) {
    if (!FileExist(zipPath) || destDir = "") {
        return false
    }
    zEsc := StrReplace(zipPath, "'", "''")
    dEsc := StrReplace(destDir, "'", "''")
    psFile := A_Temp "\PCF_Unzip_" A_TickCount "_" Random(1000, 9999) ".ps1"
    ps := "$ErrorActionPreference='Stop'`r`n"
        . "Add-Type -AssemblyName System.IO.Compression`r`n"
        . "Add-Type -AssemblyName System.IO.Compression.FileSystem`r`n"
        . "$dest=[System.IO.Path]::GetFullPath('" dEsc "')`r`n"
        . "if(-not $dest.EndsWith('\')){$dest+='\'}`r`n"
        . "$z=[System.IO.Compression.ZipFile]::OpenRead('" zEsc "')`r`n"
        . "try {`r`n"
        . "  if($z.Entries.Count -gt 500){ throw 'Too many entries' }`r`n"
        . "  $tot=0L; $buf=New-Object byte[] 65536`r`n"
        . "  foreach($e in $z.Entries){`r`n"
        . "    $n=$e.FullName; if([string]::IsNullOrEmpty($n)){ continue }`r`n"
        . "    if($n -match '[\x00-\x1F]' -or $n.Contains(':') -or $n.StartsWith('/') -or $n.StartsWith('\') -or $n -match '(^|[\\/])\.\.([\\/]|$)'){ throw 'Unsafe zip entry' }`r`n"
        . "    $tp=[System.IO.Path]::GetFullPath([System.IO.Path]::Combine($dest, $n))`r`n"
        . "    if(-not $tp.StartsWith($dest, [System.StringComparison]::OrdinalIgnoreCase)){ throw 'Zip slip blocked' }`r`n"
        . "    if($n.EndsWith('/') -or $n.EndsWith('\')){ [System.IO.Directory]::CreateDirectory($tp) | Out-Null; continue }`r`n"
        . "    $pd=[System.IO.Path]::GetDirectoryName($tp); if($pd){ [System.IO.Directory]::CreateDirectory($pd) | Out-Null }`r`n"
        . "    $in=$e.Open(); $out=[System.IO.File]::Open($tp,[System.IO.FileMode]::Create,[System.IO.FileAccess]::Write)`r`n"
        . "    try { while(($read=$in.Read($buf,0,$buf.Length)) -gt 0){ $tot+=$read; if($tot -gt 125829120){ throw 'Zip bomb blocked' }; $out.Write($buf,0,$read) } } finally { $out.Dispose(); $in.Dispose() }`r`n"
        . "  }`r`n"
        . "} finally { $z.Dispose() }`r`n"
    try {
        fPs := FileOpen(psFile, "w", "UTF-8")
        fPs.Write(ps)
        fPs.Close()
        return (RunWait('powershell.exe -NoProfile -WindowStyle Hidden -File "' psFile '"', , "Hide") = 0)
    } catch {
        return false
    } finally {
        if FileExist(psFile) {
            try FileDelete(psFile)
        }
    }
}

UrlEncodeUTF8(str) {
    bajty := StrPut(str, "UTF-8") - 1
    if (bajty <= 0)
        return ""
    buf := Buffer(bajty + 1, 0)
    StrPut(str, buf, "UTF-8")
    out := ""
    Loop bajty {
        b := NumGet(buf, A_Index - 1, "uchar")
        if ((b >= 48 && b <= 57) || (b >= 65 && b <= 90) || (b >= 97 && b <= 122) || b = 45 || b = 95 || b = 46 || b = 126)
            out .= Chr(b)
        else if (b = 32)
            out .= "+"
        else
            out .= Format("%{:02X}", b)
    }
    return out
}

UrlDecodeUTF8(str) {
    s := StrReplace(str, "+", " ")
    bajty := []
    i := 1
    len := StrLen(s)
    while (i <= len) {
        ch := SubStr(s, i, 1)
        if (ch = "%" && i + 2 <= len && RegExMatch(SubStr(s, i + 1, 2), "^[0-9A-Fa-f]{2}$")) {
            bajty.Push(Integer("0x" SubStr(s, i + 1, 2)))
            i += 3
        } else {
            cLen := StrPut(ch, "UTF-8") - 1
            tBuf := Buffer(cLen + 1, 0)
            StrPut(ch, tBuf, "UTF-8")
            Loop cLen
                bajty.Push(NumGet(tBuf, A_Index - 1, "uchar"))
            i += 1
        }
    }
    if (bajty.Length = 0)
        return ""
    outBuf := Buffer(bajty.Length + 1, 0)
    for idx, b in bajty
        NumPut("uchar", b, outBuf, idx - 1)
    return StrGet(outBuf, "UTF-8")
}

DekodujBase64UrlUTF8(b64) {
    s := RegExReplace(StrReplace(StrReplace(b64, "-", "+"), "_", "/"), "\s+", "")
    rem := Mod(StrLen(s), 4)
    if (rem = 2)
        s .= "=="
    else if (rem = 3)
        s .= "="
    outLen := 0
    if !DllCall("crypt32\CryptStringToBinaryW", "wstr", s, "uint", 0, "uint", 1, "ptr", 0, "uint*", &outLen, "ptr", 0, "ptr", 0)
        return ""
    if (outLen <= 0)
        return ""
    buf := Buffer(outLen + 1, 0)
    if !DllCall("crypt32\CryptStringToBinaryW", "wstr", s, "uint", 0, "uint", 1, "ptr", buf, "uint*", &outLen, "ptr", 0, "ptr", 0)
        return ""
    return StrGet(buf, "UTF-8")
}

DekodujEncjeHTML(tekst) {
    static nazwy := Map(
        "amp", "&", "quot", '"', "apos", "'", "lt", "<", "gt", ">",
        "nbsp", " ", "ndash", "–", "mdash", "—", "hellip", "…",
        "laquo", "«", "raquo", "»", "copy", "©", "reg", "®", "trade", "™",
        "euro", "€", "pound", "£"
    )
    wynik := ""
    pos := 1
    while RegExMatch(tekst, "&(?:#(\d+)|#[xX]([0-9A-Fa-f]+)|([A-Za-z]+));", &m, pos) {
        wynik .= SubStr(tekst, pos, m.Pos - pos)
        if (m[1] != "") {
            kod := 0
            if (StrLen(m[1]) <= 7) {
                try kod := Integer(m[1])
            }
            wynik .= (kod > 0 && kod <= 0x10FFFF) ? Chr(kod) : m[0]
        } else if (m[2] != "") {
            kod := 0
            if (StrLen(m[2]) <= 6) {
                try kod := Integer("0x" m[2])
            }
            wynik .= (kod > 0 && kod <= 0x10FFFF) ? Chr(kod) : m[0]
        } else {
            klucz := StrLower(m[3])
            wynik .= nazwy.Has(klucz) ? nazwy[klucz] : m[0]
        }
        pos := m.Pos + m.Len
    }
    wynik .= SubStr(tekst, pos)
    return wynik
}

WyciagnijTekstUTF8ZResponse(req, maxChars := 0) {
    html := ""
    stream := 0
    try {
        ct := ""
        try {
            ct := StrLower(req.GetResponseHeader("Content-Type"))
        }
        if (ct != "" && RegExMatch(ct, "^(?:image|audio|video|font)/|application/(?:pdf|zip|x-gzip|gzip|x-rar|x-7z|octet-stream)")) {
            return ""
        }
        cs := "utf-8"
        if RegExMatch(ct, "charset\s*=\s*['\x22]?([a-z0-9._-]+)", &mCs) {
            csRaw := StrLower(mCs[1])
            if (csRaw = "windows-1250" || csRaw = "cp1250") {
                cs := "windows-1250"
            } else if (csRaw = "iso-8859-2" || csRaw = "latin-2" || csRaw = "latin2") {
                cs := "iso-8859-2"
            } else if (csRaw = "iso-8859-1" || csRaw = "latin-1" || csRaw = "latin1") {
                cs := "iso-8859-1"
            } else if (csRaw = "windows-1252" || csRaw = "cp1252") {
                cs := "windows-1252"
            }
        }
        stream := ComObject("ADODB.Stream")
        stream.Type := 1
        stream.Open()
        stream.Write(req.ResponseBody)
        stream.Position := 0
        stream.Type := 2
        stream.Charset := cs
        html := (maxChars > 0) ? stream.ReadText(maxChars) : stream.ReadText()
    } catch {
        try {
            html := (maxChars > 0) ? SubStr(req.ResponseText, 1, maxChars) : req.ResponseText
        }
    } finally {
        if IsObject(stream) {
            try {
                stream.Close()
            }
        }
    }
    return html
}

NormalizujZapytanieSklepu(rawQuery) {
    static znaneDomeny := Map(
        "zalando", "zalando.pl", "zalando-lounge", "zalando-lounge.pl", "zalandolounge", "zalando-lounge.pl",
        "x-kom", "x-kom.pl", "xkom", "x-kom.pl", "mediaexpert", "mediaexpert.pl", "media-expert", "mediaexpert.pl",
        "mediamarkt", "mediamarkt.pl", "media-markt", "mediamarkt.pl", "rtveuroagd", "euro.com.pl", "euro", "euro.com.pl",
        "empik", "empik.com", "nike", "nike.com", "adidas", "adidas.pl", "puma", "eu.puma.com", "reebok", "reebok.eu",
        "sephora", "sephora.pl", "douglas", "douglas.pl", "notino", "notino.pl", "hebe", "hebe.pl", "rossmann", "rossmann.pl",
        "allegro", "allegro.pl", "amazon", "amazon.pl", "morele", "morele.net", "komputronik", "komputronik.pl",
        "eobuwie", "eobuwie.com.pl", "modivo", "modivo.pl", "answear", "answear.com", "hm", "hm.com", "zara", "zara.com",
        "reserved", "reserved.com", "sinsay", "sinsay.com", "cropp", "cropp.com", "house", "housebrand.com", "mohito", "mohito.com",
        "ccc", "ccc.eu", "decathlon", "decathlon.pl", "4f", "4f.com.pl", "sizeer", "sizeer.com", "smyk", "smyk.com",
        "ikea", "ikea.com", "castorama", "castorama.pl", "leroymerlin", "leroymerlin.pl", "obi", "obi.pl",
        "shein", "shein.com", "temu", "temu.com", "aliexpress", "aliexpress.com", "asos", "asos.com",
        "booking", "booking.com", "ubereats", "ubereats.com", "pyszne", "pyszne.pl", "glovo", "glovoapp.com",
        "wittchen", "wittchen.com", "apart", "apart.pl", "yes", "yes.pl", "kruk", "wkruk.pl", "zooplus", "zooplus.pl",
        "media-expert", "mediaexpert.pl", "rtv-euro-agd", "euro.com.pl", "media-markt", "mediamarkt.pl",
        "x-kom-pl", "x-kom.pl", "e-obuwie", "eobuwie.com.pl", "leroy-merlin", "leroymerlin.pl"
    )
    static globalCom := Map(
        "nike", "nike.com", "adidas", "adidas.com", "amazon", "amazon.com", "zara", "zara.com",
        "hm", "hm.com", "sephora", "sephora.com", "shein", "shein.com", "temu", "temu.com",
        "aliexpress", "aliexpress.com", "asos", "asos.com", "booking", "booking.com", "ikea", "ikea.com",
        "ubereats", "ubereats.com", "puma", "puma.com", "newbalance", "newbalance.com", "underarmour", "underarmour.com"
    )
    static subPrefix := Map("eu",1,"pl",1,"en",1,"de",1,"us",1,"uk",1,"shop",1,"sklep",1,"store",1,"m",1)

    q := Trim(RegExReplace(rawQuery, "[\r\n\t\x00-\x1F\x22\x27\x60;<>|&$]", " "))
    if RegExMatch(q, "i)^(?:javascript|data|file|vbscript|ftp):") {
        q := ""
    }
    qNoProto := Trim(RegExReplace(q, "i)^https?://"), "/")
    domena := ""
    marka := ""

    if (InStr(qNoProto, ".") && !InStr(qNoProto, " ")) {
        host := StrLower(StrSplit(qNoProto, "/")[1])
        if (SubStr(host, 1, 4) = "www.") {
            host := SubStr(host, 5)
        }
        if (CzyHostPrywatnyLubLoopback(host) || !RegExMatch(host, "^[a-z0-9.-]+\.[a-z]{2,}$")) {
            host := ""
        }
        domena := host
        czesci := StrSplit(host, ".")
        if (czesci.Length >= 3 && subPrefix.Has(czesci[1])) {
            marka := czesci[2]
        } else {
            marka := (czesci.Length >= 2) ? czesci[1] : host
        }
    } else {
        slugRaw := Trim(RegExReplace(StrLower(q), "[^a-z0-9]+", "-"), "-")
        slugFlat := RegExReplace(StrLower(q), "[^a-z0-9]+", "")
        marka := q
        if znaneDomeny.Has(slugRaw) {
            domena := znaneDomeny[slugRaw]
        } else if znaneDomeny.Has(slugFlat) {
            domena := znaneDomeny[slugFlat]
        } else {
            domena := (slugRaw != "") ? (slugRaw ".pl") : ""
        }
    }

    brandSlug := RegExReplace(StrLower(marka), "[^a-z0-9]+", "")
    brandDash := Trim(RegExReplace(StrLower(marka), "[^a-z0-9]+", "-"), "-")
    domainDash := RegExReplace(StrLower(domena), "\.", "-")
    globalDomain := globalCom.Has(brandSlug) ? globalCom[brandSlug] : domena
    isPolish := (RegExMatch(domena, "i)\.pl$") > 0)
    isApex := (domena != "" && StrSplit(domena, ".").Length = 2)
    storeUrl := (domena != "") ? ("https://" domena) : ("https://www.bing.com/search?q=" UrlEncodeUTF8(marka))

    return {
        raw: q,
        domain: domena,
        globalDomain: globalDomain,
        domainDash: domainDash,
        isPolish: isPolish,
        isApex: isApex,
        brand: marka,
        brandSlug: brandSlug,
        brandDash: brandDash,
        storeUrl: storeUrl,
        httpOk: 0,
        httpBlocked: 0,
        httpFail: 0
    }
}

WyciagnijHostZUrl(url) {
    if RegExMatch(url, "i)^https?://([^/\?#\s]+)", &mA) {
        if InStr(mA[1], "@") {
            return ""
        }
    }
    if RegExMatch(url, "i)^https?://([^/\?#:\s]+)", &m) {
        h := StrLower(m[1])
        return (SubStr(h, 1, 4) = "www.") ? SubStr(h, 5) : h
    }
    return url
}

NormalizujKluczUrl(url) {
    u := Trim(url)
    if (u = "") {
        return ""
    }
    u := RegExReplace(u, "#.*$", "")
    if RegExMatch(u, "i)^https?://([^/\?#:\s]+)(.*)$", &m) {
        h := StrLower(m[1])
        if (SubStr(h, 1, 4) = "www.") {
            h := SubStr(h, 5)
        }
        rest := RTrim(m[2], "/")
        return h rest
    }
    return StrLower(RTrim(u, "/"))
}

OczyscTekst(s) {
    t := DekodujEncjeHTML(s)
    t := RegExReplace(t, "\s+", " ")
    return Trim(t)
}

NormalizujKod(raw) {
    if (raw = "") {
        return ""
    }
    t := Trim(raw)
    ; Krytyczne: natychmiast odrzuć kody zamaskowane gwiazdkami, wielokropkiem lub kropkami maskującymi
    if RegExMatch(t, "\*|…|\.\.\.|•") {
        return ""
    }
    c := RegExReplace(t, "^[^A-Za-z0-9]+|[^A-Za-z0-9]+$", "")
    if (c = "" || InStr(c, " ")) {
        return ""
    }
    return StrUpper(c)
}

CzyPoprawnyKodKuponu(kod, brandSlug := "", fromVerifiedJson := false) {
    static jsonAllowWords := Map(
        "MORE",1,"SNOW",1,"SAVE",1,"FREE",1,"SALE",1,"EXTRA",1,"HELLO",1,
        "WINTER",1,"SUMMER",1,"SPRING",1,"AUTUMN",1,"START",1,"PLUS",1,"BONUS",1,"MEMBER",1
    )
    static stopWords := Map(
        "PROMOCJA",1,"PROMOCJE",1,"PROMOCYJNY",1,"PROMOCYJNE",1,"RABAT",1,"RABATY",1,"RABATOWY",1,"RABATOWE",1,"RABATU",1,"RABATEM",1,
        "KUPON",1,"KUPONY",1,"KUPONU",1,"VOUCHER",1,"VOUCHERY",1,"DISCOUNT",1,"COUPON",1,"COUPONS",1,"PROMO",1,"OFFER",1,"OFFERS",1,
        "DEAL",1,"DEALS",1,"SALE",1,"SALES",1,"CODE",1,"CODES",1,"KOD",1,"KODY",1,"KODU",1,"KODEM",1,"KODTESTOWY",1,"TESTOWY",1,"TESTCODE",1,
        "ZNIZKA",1,"ZNIZKI",1,"ZNIZKOWY",1,"SKLEP",1,"SKLEPU",1,"SKLEPIE",1,"SHOP",1,"STORE",1,"ONLINE",1,"OFFLINE",1,
        "HTTPS",1,"HTTP",1,"HTML",1,"JSON",1,"SCRIPT",1,"STYLE",1,"CLASS",1,"VALUE",1,"BUTTON",1,"CLICK",1,"COPY",1,"KOPIUJ",1,
        "POKAZ",1,"ODKRYJ",1,"SPRAWDZ",1,"AKTYWUJ",1,"PRZEJDZ",1,"ZOBACZ",1,"ODBIERZ",1,"SKORZYSTAJ",1,"ZYSKAJ",1,"ZGARNIJ",1,
        "ZASTOSUJ",1,"WPISZ",1,"WKLEJ",1,"PODAJ",1,"DODAJ",1,"WYBIERZ",1,"ZAMOW",1,"KUPUJ",1,"PLAC",1,"ZAKUP",1,"ZAKUPY",1,"ZAKUPOW",1,
        "ZAMOWIENIE",1,"ZAMOWIENIA",1,"PRODUKT",1,"PRODUKTY",1,"PRODUKTOW",1,"ASORTYMENT",1,"OFERTA",1,"OFERTY",1,"OKAZJA",1,"OKAZJE",1,
        "WYPRZEDAZ",1,"PRZECENA",1,"PRZECENY",1,"PRZECENIONE",1,"NIEPRZECENIONE",1,"WYBRANE",1,"WSZYSTKIE",1,"WSZYSTKO",1,"CALY",1,"CALE",1,
        "PIERWSZE",1,"PIERWSZY",1,"DRUGI",1,"TRZECI",1,"DODATKOWE",1,"DODATKOWY",1,"NOWE",1,"NOWOSC",1,"NOWOSCI",1,"KLIENT",1,"KLIENTOW",1,
        "LOGIN",1,"LOGOWANIE",1,"ZALOGUJ",1,"SIGNUP",1,"REGISTER",1,"REJESTRACJA",1,"NEWSLETTER",1,"SUBSKRYPCJA",1,
        "COOKIE",1,"COOKIES",1,"PRIVACY",1,"POLICY",1,"TERMS",1,"REGULAMIN",1,"SEARCH",1,"SZUKAJ",1,"KOSZYK",1,"KOSZYKA",1,"KOSZYKU",1,
        "CART",1,"CHECKOUT",1,"ORDER",1,"ORDERS",1,"DOSTAWA",1,"DOSTAWY",1,"WYSYLKA",1,"DARMOWA",1,"BEZPLATNA",1,"GRATIS",1,
        "SHIPPING",1,"DELIVERY",1,"POLSKA",1,"POLAND",1,"EUROPE",1,"WORLD",1,"TODAY",1,"DZISIAJ",1,"TERAZ",1,"AKTUALNE",1,"AKTYWNY",1,
        "ACTIVE",1,"VERIFIED",1,"ZWERYFIKOWANY",1,"SPRAWDZONY",1,"EXPIRED",1,"WYGASL",1,"WYGASLA",1,"WYGASLE",1,"ARCHIWALNE",1,
        "UTF8",1,"UTF-8",1,"WIDTH",1,"HEIGHT",1,"COLOR",1,"BACKGROUND",1,"BORDER",1,"MARGIN",1,"PADDING",1,"DISPLAY",1,"BLOCK",1,
        "WINDOW",1,"DOCUMENT",1,"FUNCTION",1,"RETURN",1,"TRUE",1,"FALSE",1,"NULL",1,"UNDEFINED",1,"NONE",1,"DEFAULT",1,"AUTO",1,
        "INDEX",1,"PAGES",1,"ABOUT",1,"CONTACT",1,"ADMIN",1,"SHARE",1,"TWEET",1,"EMAIL",1,"PHONE",1,"PRICE",1,"CENA",1,"CENY",1,"TANIEJ",1,
        "COUPONCODE",1,"PROMOCODE",1,"VOUCHERCODE",1,"DISCOUNTCODE",1,"GIFT",1,"CARDS",1,"CARD",1,"KARTA",1,"KARTY",1,
        "TOTAL",1,"ITEMS",1,"BRAND",1,"BRANDS",1,"MARKA",1,"MARKI",1,"KATEGORIE",1,"CATEGORY",1,"HOME",1,"MENU",1,"CLOSE",1,"OPEN",1,
        "MORE",1,"WIECEJ",1,"LESS",1,"MNIEJ",1,"NEXT",1,"PREV",1,"BACK",1,"SUBMIT",1,"APPLY",1,"ENTER",1,"INPUT",1,"LABEL",1,"TITLE",1,
        "IMAGE",1,"VIDEO",1,"AUDIO",1,"ERROR",1,"SUCCESS",1,"FAILED",1,"OKAY",1,"STATUS",1,"TOKEN",1,"VALID",1,"INVALID",1,"LOADING",1,
        "CONTENT",1,"HEADER",1,"FOOTER",1,"WRAPPER",1,"CONTAINER",1,"MODAL",1,"POPUP",1,"BANNER",1,"WIDGET",1,"IFRAME",1,"LINK",1,
        "PLN",1,"EUR",1,"USD",1,"GBP",1,"CHF",1,"CZK",1,"PL-PL",1,"EN-US",1,"EN-GB",1,"DE-DE",1,"FR-FR",1,"HTTP2",1,"HTML5",1,"CSS3",1,
        "STYCZEN",1,"STYCZNIA",1,"LUTY",1,"LUTEGO",1,"MARZEC",1,"MARCA",1,"KWIECIEN",1,"KWIETNIA",1,"MAJA",1,"CZERWIEC",1,"CZERWCA",1,
        "LIPIEC",1,"LIPCA",1,"SIERPIEN",1,"SIERPNIA",1,"WRZESIEN",1,"WRZESNIA",1,"PAZDZIERNIK",1,"PAZDZIERNIKA",1,"LISTOPAD",1,"LISTOPADA",1,"GRUDZIEN",1,"GRUDZIE",1,"GRUDNIA",1,
        "JANUARY",1,"FEBRUARY",1,"MARCH",1,"APRIL",1,"JUNE",1,"JULY",1,"AUGUST",1,"SEPTEMBER",1,"OCTOBER",1,"NOVEMBER",1,"DECEMBER",1,
        "BLACK",1,"FRIDAY",1,"CYBER",1,"MONDAY",1,"WEEKEND",1,"WEEKS",1,"OUTLET",1,"LOUNGE",1,"PREMIUM",1,"EXTRA",1,"BONUS",1,
        "CASHBACK",1,"APP",1,"MOBILE",1,"APLIKACJA",1,"APLIKACJI",1,"PREZENTY",1,"SWIETA",1,"SWIATECZNY",1,"JESIEN",1,"ZIMA",1,
        "WIOSNA",1,"LATO",1,"SUMMER",1,"WINTER",1,"SPRING",1,"AUTUMN",1,"MEMBER",1,"MEMBERS",1,"PLUS",1,"START",1,"FREE",1,"SAVE",1,
        "SELECT",1,"SELECTED",1,"SPECIAL",1,"LIMITED",1,"EXCLUSIVE",1,"TYLKO",1,"NAJLEPSZE",1,"POPULARNE",1,"GORACY",1,"STRZAL",1,
        "WARUNKI",1,"SZCZEGOLY",1,"ODWOLANIA",1,"DOSTEPNYCH",1,"UZYTO",1,"TESTOWANO",1,"ZWERYFIKOWANO",1,"EXAMPLE",1,"SAMPLE",1,"PLACEHOLDER",1,
        "TEST",1,"DEMO",1,"DUMMY",1,"YOURCODE",1,"TUTAJ",1,"WPISZKOD",1,"LOREM",1,"IPSUM",1,"TODO",1,"DOLACZ",1,"DOŁĄCZ",1,"BON",1,"BONY",1,"KODEM",1,"ZOBACZKOD",1,"POKAZKOD",1,"SKOPIUJ",1,"SPRAWDŹ",1,"STYCZEŃ",1,"KWIECIEŃ",1,"WRZESIEŃ",1,"PAŹDZIERNIK",1,"GRUDZIEŃ",1,"ZNIŻKA",1,"WYPRZEDAŻ",1,"ŚWIĘTA",1,"DARMOWY",1
    )
    if (kod = "" || StrLen(kod) < 3 || StrLen(kod) > 26) {
        return false
    }
    if !RegExMatch(kod, "^[A-Z0-9][A-Z0-9_-]{1,24}[A-Z0-9]$") {
        return false
    }
    if (stopWords.Has(kod) && !(fromVerifiedJson && jsonAllowWords.Has(kod))) {
        return false
    }
    if RegExMatch(kod, "^\d+$") {
        return false
    }
    if RegExMatch(kod, "^(?:19|20)\d{2}$") {
        return false
    }
    if RegExMatch(kod, "i)u0[01][0-9a-f]{2}") {
        return false
    }
    if RegExMatch(kod, "^[0-9A-F]{12,}$") {
        return false
    }
    if RegExMatch(kod, "(.)\1{3,}") {
        return false
    }
    if !RegExMatch(kod, "[A-Z]") {
        return false
    }
    if (StrLen(kod) <= 3 && !RegExMatch(kod, "\d")) {
        return false
    }
    if (brandSlug != "" && kod = StrUpper(brandSlug) && StrLen(kod) >= 4) {
        return false
    }
    if RegExMatch(kod, "^(?:GTM-[A-Z0-9]+|UA-\d+(?:-\d+)?|AW-\d+|G-[A-Z0-9]{8,})$") {
        return false
    }
    if (RegExMatch(kod, "^(?:GA4|UTM|FBCLID|GCLID|SHA256|MD5|UUID|API|CDN|IMG|SVG|CSS|DIV|SPAN|BTN|NAV|WEB|SEO|TAG|SKU|EAN|ISBN|OFFER|COUPON|VOUCHER|DEAL|CARD|ITEM|PROD)[_-]?[A-Z0-9_-]*$") && !RegExMatch(kod, "^(?:APP|FREE|SAVE|DEAL|OFFER|COUPON|VOUCHER|CARD)\d{1,2}$")) {
        return false
    }
    if RegExMatch(kod, "^[A-Z]+_[0-9]+_[0-9]+$") {
        return false
    }
    if RegExMatch(kod, "(?:POKAZ|ODKRYJ|KOPIUJ|ZOBACZ)KOD|KOD(?:POKAZ|ODKRYJ|KOPIUJ|TESTOW)") {
        return false
    }
    ; Filtr spamu (długie ciągi czysto literowe o nienaturalnej strukturze spółgłosek)
    if (RegExMatch(kod, "^[A-Z]{10,}$") && !RegExMatch(kod, "\d")) {
        if RegExMatch(kod, "[BCDFGHJKLMNPQRSTVWXZ]{5,}") {
            return false
        }
        vow := StrLen(RegExReplace(kod, "[^AEIOUY]", ""))
        if ((vow / StrLen(kod)) < 0.22) {
            return false
        }
    }
    return true
}

ParsujDateWaznosci(tekst) {
    static mies := Map(
        "sty",1,"stycznia",1,"styczen",1,"styczeń",1,"lut",2,"lutego",2,"luty",2,
        "mar",3,"marca",3,"marzec",3,"kwi",4,"kwietnia",4,"kwiecien",4,"kwiecień",4,
        "maj",5,"maja",5,"cze",6,"czerwca",6,"czerwiec",6,"lip",7,"lipca",7,"lipiec",7,
        "sie",8,"sierpnia",8,"sierpien",8,"sierpień",8,"wrz",9,"wrzesnia",9,"września",9,"wrzesien",9,"wrzesień",9,
        "paz",10,"paź",10,"pazdziernika",10,"października",10,"pazdziernik",10,"październik",10,
        "lis",11,"listopada",11,"listopad",11,"gru",12,"grudnia",12,"grudzien",12,"grudzień",12,
        "jan",1,"january",1,"feb",2,"february",2,"march",3,"apr",4,"april",4,"may",5,
        "jun",6,"june",6,"jul",7,"july",7,"aug",8,"august",8,"sep",9,"sept",9,"september",9,
        "oct",10,"october",10,"nov",11,"november",11,"dec",12,"december",12
    )
    low := StrLower(tekst)
    todayInt := Integer(A_YYYY A_MM A_DD)
    curYear := Integer(A_YYYY)

    ZbudujWynikDaty(y, mo, d) {
        static maxDni := [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
        if (y < 100) {
            y += 2000
        }
        if (y >= 2100) {
            return { label: "Bezterminowo", ymd: 0, expired: false }
        }
        if (y < 1990 || mo < 1 || mo > 12 || d < 1 || d > maxDni[mo]) {
            return { label: "", ymd: 0, expired: false }
        }
        ymd := y * 10000 + mo * 100 + d
        return { label: Format("{:02d}.{:02d}.{:04d}", d, mo, y), ymd: ymd, expired: (ymd < todayInt) }
    }

    ; 0. Format ISO YYYY-MM-DD / YYYY.MM.DD / YYYY/MM/DD (częsty w JSON i odpowiedziach AI)
    if RegExMatch(low, "(?:ważn[a-ząćęłńóśźż]*\s+(?:jest\s+)?do|ważność\s+kuponu|obowiązuje\s+do|trwa\s+do|do\s+dnia|wygasa|wygasła|wygasł|expired?|valid\s+(?:until|through)|ends)\s*:?\s*(\d{4})[./-](\d{1,2})[./-](\d{1,2})(?!\d)", &mIso) {
        resIso := ZbudujWynikDaty(Integer(mIso[1]), Integer(mIso[2]), Integer(mIso[3]))
        if (resIso.label != "") {
            return resIso
        }
    }

    ; 1. Format numeryczny DD.MM.YYYY / DD/MM/YYYY / DD-MM-YYYY (z opcjonalnym rokiem)
    if RegExMatch(low, "(?:ważn[a-ząćęłńóśźż]*\s+(?:jest\s+)?do|ważność\s+kuponu|obowiązuje\s+do|trwa\s+do|do\s+dnia|wygasa|wygasła|wygasł|expired?|valid\s+(?:until|through)|ends)\s*:?\s*(\d{1,2})[./-](\d{1,2})(?:[./-](\d{2,4}))?(?!\d)", &m1) {
        y := (m1[3] != "") ? Integer(m1[3]) : curYear
        res1 := ZbudujWynikDaty(y, Integer(m1[2]), Integer(m1[1]))
        if (res1.label != "") {
            return res1
        }
    }

    ; 2. Data słowna PL/EN: "13 maja 2026", "31 gru", "9 January 2027"
    if RegExMatch(low, "(?:ważn[a-ząćęłńóśźż]*\s+(?:jest\s+)?do|obowiązuje\s+do|trwa\s+do|do\s+dnia|wygasa|wygasła|wygasł|expired?|valid\s+(?:until|through)|ends)\s*:?\s*(\d{1,2})\s+([a-ząćęłńóśźż]{3,14})(?:\s+(\d{4}))?", &m2) {
        mStr := m2[2]
        mo := mies.Has(mStr) ? mies[mStr] : (mies.Has(SubStr(mStr, 1, 3)) ? mies[SubStr(mStr, 1, 3)] : 0)
        y := (m2[3] != "") ? Integer(m2[3]) : curYear
        if (mo > 0) {
            res2 := ZbudujWynikDaty(y, mo, Integer(m2[1]))
            if (res2.label != "") {
                return res2
            }
        }
    }

    ; 3. Angielska data słowna: "Dec 2, 2026", "Ends Jan 9, 2027"
    if RegExMatch(low, "(?:expired?|ends|valid\s+through|valid\s+until)\s*:?\s*([a-z]{3,9})\s+(\d{1,2}),?(?:\s+(\d{4}))?", &m3) {
        mStr := m3[1]
        mo := mies.Has(mStr) ? mies[mStr] : (mies.Has(SubStr(mStr, 1, 3)) ? mies[SubStr(mStr, 1, 3)] : 0)
        y := (m3[3] != "") ? Integer(m3[3]) : curYear
        if (mo > 0) {
            res3 := ZbudujWynikDaty(y, mo, Integer(m3[2]))
            if (res3.label != "") {
                return res3
            }
        }
    }
    return { label: "", ymd: 0, expired: false }
}

CzyKontekstWygasly(tekst) {
    low := StrLower(tekst)
    if RegExMatch(low, "(?:oferta\s+wygasła|kupon\s+wygasł|kod\s+wygasł|kod\s+jest\s+nieaktywny|promocja\s+zakończona|has\s+expired|\bexpired\s+(?:on|jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec|\d))") {
        return true
    }
    dt := ParsujDateWaznosci(tekst)
    return dt.expired
}

CzyKodWygaslPoNazwie(kod) {
    todayInt := Integer(A_YYYY A_MM A_DD)
    curYear := Integer(A_YYYY)
    curMonth := Integer(A_MM)
    ; Polskie kody typu ME3011-311226 / CM2512-030127 / PNS0212-241226
    if RegExMatch(kod, "-(\d{2})(\d{2})(\d{2})$", &m1) {
        dd := Integer(m1[1]), mm := Integer(m1[2]), yy := Integer(m1[3])
        if (dd >= 1 && dd <= 31 && mm >= 1 && mm <= 12 && yy >= 24 && yy <= 35) {
            ymd := (2000 + yy) * 10000 + mm * 100 + dd
            return { expired: (ymd < todayInt), label: Format("{:02d}.{:02d}.{:04d}", dd, mm, 2000 + yy), ymd: ymd }
        }
    }
    ; Polskie kody typu PNS1812-2412 (DDMM w nazwie startu i konca)
    if RegExMatch(kod, "\d{4}-(\d{2})(\d{2})$", &m2) {
        dd := Integer(m2[1]), mm := Integer(m2[2])
        if (dd >= 1 && dd <= 31 && mm >= 1 && mm <= 12) {
            yr := curYear
            if (curMonth = 12 && mm <= 2) {
                yr += 1
            } else if (curMonth <= 2 && mm >= 11) {
                yr -= 1
            }
            ymd := yr * 10000 + mm * 100 + dd
            return { expired: (ymd < todayInt), label: Format("{:02d}.{:02d}.{:04d}", dd, mm, yr), ymd: ymd }
        }
    }
    return { expired: false, label: "", ymd: 0 }
}

AnalizujWarunkiKodu(opis, kod := "") {
    static kategorie := [
        { nazwa: "buty",        slowa: ["buty", "obuwie", "sneakers", "trampki", "shoes", "footwear", "kozaki", "sandały"] },
        { nazwa: "odzież",      slowa: ["odzież", "ubrania", "kurtki", "bluzy", "sukienki", "spodnie", "koszulki", "clothing", "apparel", "fashion", "moda"] },
        { nazwa: "elektronika", slowa: ["elektronika", "smartfon", "telefon", "laptop", "komputer", "telewizor", "słuchawki", "gaming", "electronics", "tech", "agd", "rtv", "monitor"] },
        { nazwa: "kosmetyki",   slowa: ["kosmetyki", "perfumy", "makijaż", "pielęgnacja", "uroda", "beauty", "skincare", "makeup", "fragrance"] },
        { nazwa: "książki",     slowa: ["książki", "ebook", "audiobook", "lektury", "books", "muzyka", "płyty"] },
        { nazwa: "dom i ogród", slowa: ["meble", "ogród", "kuchnia", "dekoracje", "home", "furniture", "decor", "ekspres", "odkurzacz"] },
        { nazwa: "sport",       slowa: ["sport", "fitness", "rower", "siłownia", "bieganie", "outdoor", "running"] },
        { nazwa: "dziecko",     slowa: ["zabawki", "dziecko", "dziecięce", "lego", "toys", "kids", "baby"] },
        { nazwa: "biżuteria",   slowa: ["biżuteria", "zegarki", "pierścionki", "jewelry", "watches"] },
        { nazwa: "akcesoria",   slowa: ["akcesoria", "plecak", "torba", "torebki", "etui", "accessories", "bags"] }
    ]

    tekst := opis " " kod
    low := StrLower(tekst)

    req := {
        discountLabel: "",
        discountPercent: 0,
        discountAmount: 0.0,
        discountCurrency: "",
        freeShipping: false,
        minSpend: 0.0,
        minSpendCurrency: "PLN",
        minItems: 1,
        category: "",
        searchKeyword: "",
        requiresNewsletter: false,
        requiresApp: false,
        singleUse: false,
        firstOrder: false,
        nonSaleOnly: false,
        memberOnly: false,
        paymentMethod: "",
        excludeNote: "",
        maxDiscount: "",
        expiry: "",
        expiryYmd: 0,
        isExpired: false,
        actionPlan: []
    }

    if RegExMatch(tekst, "(?<!\d)(-?\d{1,2})\s*%", &mPct) {
        pct := Abs(Integer(mPct[1]))
        if (pct >= 1 && pct <= 95) {
            req.discountPercent := pct
            req.discountLabel := "-" pct "%"
        }
    }

    if RegExMatch(low, "(?:rabat|zniżk[a-ząćęłńóśźż]*|taniej\s+o|oszczędź|save|off|kupon\s+na|bon\s+na|-)\s*(\d{1,4}(?:[.,]\d{1,2})?)\s*(zł|pln|eur|€|\$|usd|gbp|£)", &mAmt) {
        amt := Number(StrReplace(mAmt[1], ",", "."))
        cur := StrReplace(StrUpper(mAmt[2]), "ZŁ", "zł")
        req.discountAmount := amt
        req.discountCurrency := cur
        if (req.discountLabel = "") {
            req.discountLabel := "-" (amt = Floor(amt) ? Integer(amt) : Format("{:.2f}", amt)) " " cur
        }
    } else if RegExMatch(low, "(\d{1,4})\s*(zł|pln)\s*(?:rabatu|zniżki|taniej|mniej)", &mAmt2) {
        amt := Number(mAmt2[1])
        cur := StrReplace(StrUpper(mAmt2[2]), "ZŁ", "zł")
        req.discountAmount := amt
        req.discountCurrency := cur
        if (req.discountLabel = "") {
            req.discountLabel := "-" Integer(amt) " " cur
        }
    } else if RegExMatch(low, "(\$|€|£)\s*(\d{1,4})\s*(?:off|discount)", &mAmt3) {
        amt := Number(mAmt3[2])
        req.discountAmount := amt
        req.discountCurrency := mAmt3[1]
        if (req.discountLabel = "") {
            req.discountLabel := "-" Integer(amt) mAmt3[1]
        }
    }

    if (InStr(low, "darmowa dostawa") || InStr(low, "darmową dostawę") || InStr(low, "bezpłatna dostawa") || InStr(low, "free shipping") || InStr(low, "free delivery") || InStr(low, "0 zł za dostawę")) {
        req.freeShipping := true
        if (req.discountLabel = "") {
            req.discountLabel := "Darmowa dostawa"
        }
    }

    curMap := Map("zł", "PLN", "zl", "PLN", "pln", "PLN", "€", "EUR", "eur", "EUR", "$", "USD", "usd", "USD", "£", "GBP", "gbp", "GBP")
    if RegExMatch(low, "(?<![a-ząćęłńóśźż])(?:min\.?|minimum|co\s+najmniej|powyżej|powyzej|od\s+kwoty|od|za\s+min\.?|za\s+minimum|na\s+zakupy\s+(?:za|od|powyżej)|wartość\s+koszyka\s+(?:min\.?|od|powyżej)|przekroczy|przy\s+zakupach\s+(?:za|od|powyżej)|minimum\s+purchase|min\s+spend|orders?\s+over|spend\s+at\s+least|spend|min\.\s*kwota|wartości\s+min\.?|minimalna\s+wartość\s+zamówienia\s*:?)\s*(\d{1,5}(?:[.,]\d{1,2})?)(?!\s*%|\s*(?:produkt|szt|item|artyk))\s*(zł|pln|zl|eur|€|\$|usd|gbp|£)?", &mMin) {
        val := Number(StrReplace(mMin[1], ",", "."))
        if (val >= 10 && val <= 50000) {
            cRaw := (mMin[2] != "") ? StrLower(mMin[2]) : "pln"
            req.minSpend := val
            req.minSpendCurrency := curMap.Has(cRaw) ? curMap[cRaw] : "PLN"
        }
    } else if RegExMatch(low, "(?:over|above|min\.?)\s*(\$|€|£)\s*(\d{1,5}(?:[.,]\d{1,2})?)", &mMin2) {
        val := Number(StrReplace(mMin2[2], ",", "."))
        if (val >= 10 && val <= 50000) {
            cRaw := StrLower(mMin2[1])
            req.minSpend := val
            req.minSpendCurrency := curMap.Has(cRaw) ? curMap[cRaw] : "PLN"
        }
    }

    if RegExMatch(low, "(?:drugi\s+produkt|2\s*za\s*1|2\+\s*szt|2\s+sztuk|2\s+produkt|2\s+szt|min\.?\s*2\s+(?:szt|rzecz)|przy\s+zakupie\s+(?:2|dwóch)|w\s+zestawie\s+2|buy\s+2|2\+\s*items|2\s+items|dwóch\s+produktów)") {
        req.minItems := 2
    } else if RegExMatch(low, "(?:trzeci\s+produkt|3\s*za\s*2|3\+\s*szt|3\s+sztuk|3\s+produkt|3\s+szt|min\.?\s*3\s+(?:szt|rzecz)|przy\s+zakupie\s+(?:3|trzech)|buy\s+3|3\+\s*items|trzech\s+produktów|trzy\s+różne\s+produkty)") {
        req.minItems := 3
    } else if RegExMatch(low, "(?:min\.?|minimum|co\s+najmniej|przy\s+zakupie|buy)\s*(\d)\s*(?:produkt|sztuk|szt\.?|artyk|items?)", &mQty) {
        req.minItems := Clamp(Integer(mQty[1]), 1, 6)
    }

    if RegExMatch(low, "(?<![a-ząćęłńóśźż])(?:do\s+domu|dla\s+domu|dom\s+i\s+ogród|artykuły\s+domowe)(?![a-ząćęłńóśźż])") {
        req.category := "dom i ogród"
        req.searchKeyword := "dom"
    }
    if (req.category = "") {
    for kat in kategorie {
        for kw in kat.slowa {
            if RegExMatch(low, "(?<![a-ząćęłńóśźż])" RegExReplace(kw, "([\\.*?+[\]{}|()^$])", "\$1") "[a-ząćęłńóśźż]*") {
                req.category := kat.nazwa
                req.searchKeyword := kw
                break 2
            }
        }
    }
    }

    if (req.searchKeyword = "" && RegExMatch(low, "(?:produkty\s+marki|produkty|marki|sprzęt\s+marki|sprzęt)\s+([a-z0-9ąćęłńóśźż-]+(?:\s+[a-z0-9-]+)?)", &mBr)) {
        static ignBr := Map("wybrane",1,"wszystkie",1,"nieprzecenione",1,"objęte",1,"objete",1,"z",1,"w",1,"do",1,"na",1,"ze",1,"i",1,"lub",1,"dla",1,"sklepu",1,"marki",1,"dostępne",1,"dostepne",1,"nowe",1,"przecenione",1,"najtańszy",1,"najtanszy",1,"drugi",1,"trzeci",1,"kolejny",1,"dowolny",1,"każdy",1,"kazdy",1,"pierwszy",1,"w",1,"koszyku",1)
        brTok1 := StrSplit(Trim(mBr[1]), " ")[1]
        if (StrLen(brTok1) >= 2 && !ignBr.Has(brTok1) && !RegExMatch(brTok1, "^\d+$")) {
            req.searchKeyword := Trim(RegExReplace(mBr[1], "\s+(?:w|z|na|do|od|przy|oraz|i|lub|tylko|za|dla|ważn.*|do|obniż.*)$", ""))
        }
    }
    if (req.searchKeyword = "" && RegExMatch(low, "(?:na\s+(?:wszystkie\s+)?|only\s+on\s+)([a-ząćęłńóśźż0-9-]{4,20})", &mOn)) {
        static ignKw := Map("cały",1,"caly",1,"całe",1,"cale",1,"całą",1,"cala",1,"wszystko",1,"wszystkie",1,"zakupy",1,"zamówienie",1,"zamowienie",1,"zamówienia",1,"asortyment",1,"pierwsze",1,"wybrane",1,"nowości",1,"nowosci",1,"nieprzecenione",1,"kolejne",1,"swoje",1,"produkty",1,"product",1,"products",1,"markę",1,"marke",1,"marki",1,"zestaw",1,"drugi",1,"nowe",1,"kolekcję",1,"kolekcje",1,"ofertę",1,"oferte",1,"sprzęt",1,"sprzet",1,"modele",1,"pozycje",1,"wyprzedaż",1,"wyprzedaz",1,"wyprzedaży",1,"promocję",1,"promocji",1,"start",1,"aplikacji",1,"kategorii",1)
        if !ignKw.Has(mOn[1]) {
            req.searchKeyword := mOn[1]
        }
    }

    if (InStr(low, "newsletter") || InStr(low, "zapisz się") || InStr(low, "subskrypcj")) {
        req.requiresNewsletter := true
    }
    if (InStr(low, "w aplikacji") || InStr(low, "aplikacji mobilnej") || InStr(low, "w apce") || InStr(low, "z aplikacji") || InStr(low, "app only") || InStr(low, "in the app") || InStr(low, "on the app") || InStr(low, "mobile app") || InStr(low, "nike app")) {
        req.requiresApp := true
    }
    if RegExMatch(low, "(?:jednorazow|indywidualn|unikaln|osobist|przypisan\w+\s+do\s+konta|single[- ]use|one[- ]time\s+code|unique\s+code|personal\s+code)") {
        req.singleUse := true
    }
    if (RegExMatch(low, "(?:pierwsz\w+\s+zamówieni|pierwsz\w+\s+zakup|nowi\s+klienci|nowych\s+klientów|dla\s+nowych|po\s+rejestracji|first\s+order|new\s+customers?|new\s+members?)")) {
        req.firstOrder := true
    }
    if (RegExMatch(low, "(?:nieprzecenion|pełnowartościow|produkty\s+regularne|bez\s+wyprzedaży|z\s+wyłączeniem\s+promocji|full[- ]price|regular\s+price|excludes?\s+sale)")) {
        req.nonSaleOnly := true
    }
    if (RegExMatch(low, "(?:dla\s+zalogowanych|członk[oó]w\s+klubu|klubowicz|ccc\s+klub|modivo\s+club|zalando\s+plus|empik\s+premium|allegro\s+smart|loyalty\s+program|members?\s+only|logged[- ]in\s+users?)")) {
        req.memberOnly := true
    }
    if RegExMatch(low, "(?<!\w)(blik|paypo|visa|mastercard|apple\s+pay|google\s+pay|klarna|twisto|paypal)(?!\w)", &mPay) {
        req.paymentMethod := StrUpper(mPay[1])
    }
    if RegExMatch(low, "(?:z\s+wyłączeniem|nie\s+dotyczy|excludes?)\s+([^|.,;]{3,60})", &mEx) {
        req.excludeNote := Trim(mEx[1])
    }
    if RegExMatch(low, "(?:maks\.?\s*(?:rabat\s*)?(?:do\s+)?|do\s+maksymalnie\s+|up\s+to\s+)(\d{1,5}(?:[.,]\d{1,2})?\s*(?:zł|pln|eur|€|\$|usd|gbp|£))", &mMax) {
        req.maxDiscount := Trim(mMax[1])
    }

    dt := ParsujDateWaznosci(opis)
    if (dt.label != "") {
        req.expiry := dt.label
        req.expiryYmd := dt.ymd
        req.isExpired := dt.expired
    } else if (kod != "") {
        dtKod := CzyKodWygaslPoNazwie(kod)
        if (dtKod.label != "") {
            req.expiry := dtKod.label
            req.expiryYmd := dtKod.ymd
            req.isExpired := dtKod.expired
        }
    }

    kroki := []
    if (req.category != "") {
        kroki.Push("Wyszukaj produkt z kategorii: " req.category)
    } else if (req.searchKeyword != "") {
        kroki.Push("Wyszukaj produkt: " req.searchKeyword)
    } else {
        kroki.Push("Wybierz dostępny produkt ze sklepu")
    }
    if (req.minItems > 1) {
        kroki.Push("Dodaj min. " req.minItems " szt. do koszyka")
    }
    if (req.minSpend > 0) {
        kroki.Push("Osiągnij wartość koszyka ≥ " Round(req.minSpend) " " req.minSpendCurrency)
    }
    if req.nonSaleOnly {
        kroki.Push("Wybieraj wyłącznie produkty nieprzecenione (full-price)")
    }
    if req.firstOrder {
        kroki.Push("Warunek: tylko na pierwsze zamówienie / dla nowych klientów")
    }
    if req.memberOnly {
        kroki.Push("Warunek: wymaga logowania / członkostwa w klubie sklepu")
    }
    if (req.paymentMethod != "") {
        kroki.Push("Warunek płatności: " req.paymentMethod)
    }
    if (req.maxDiscount != "") {
        kroki.Push("Maks. rabat według regulaminu: " req.maxDiscount)
    }
    if (req.excludeNote != "") {
        kroki.Push("Wykluczenia: " req.excludeNote)
    }
    if req.requiresNewsletter {
        kroki.Push("Wymaga zapisu na newsletter (użyj przycisku E-mail)")
    }
    if req.requiresApp {
        kroki.Push("Uwaga: kod oznaczony jako do aplikacji mobilnej")
    }
    if req.singleUse {
        kroki.Push("Uwaga: kod może być jednorazowy / przypisany do konta")
    }
    kroki.Push(Trim("Przejdź do koszyka i wpisz kod " kod))
    req.actionPlan := kroki
    return req
}

OcenOpisKodu(opis) {
    d := Trim(opis)
    if (d = "") {
        return 0.0
    }
    low := StrLower(d)
    len := StrLen(d)
    score := 0.0
    if (len >= 25 && len <= 220) {
        score += 25.0 + Min(len, 140) * 0.12
    } else if (len > 220) {
        score += 22.0
    } else {
        score += len * 0.7
    }
    if RegExMatch(d, "\d+\s*%") {
        score += 22.0
    }
    if RegExMatch(low, "\d+\s*(?:zł|pln|eur|€|\$|usd|£)") {
        score += 18.0
    }
    if RegExMatch(low, "(?:min\.?|minimum|powyżej|od\s+\d+|produkt|szt|pierwsz|nieprzecen|kategor|darmow|obowiązuje\s+do|ważny\s+do)") {
        score += 18.0
    }
    if (RegExMatch(low, "[ąćęłńóśźż]") || InStr(low, "rabat") || InStr(low, "zniżk") || InStr(low, "zamówien") || InStr(low, "dostaw") || InStr(low, "koszyk")) {
        score += 14.0
    }
    static ogolne := Map("kod rabatowy",1,"kupon rabatowy",1,"promo code",1,"discount code",1,"sprawdź kod",1,"odbierz kod",1,"zobacz kod",1)
    if (ogolne.Has(low) || StrSplit(d, " ").Length <= 2) {
        score -= 20.0
    }
    if (d == StrUpper(d) && len > 15) {
        score -= 10.0
    }
    return score
}

OczyscOpisKodu(opis) {
    if (opis = "") {
        return ""
    }
    t := OczyscTekst(opis)
    t := RegExReplace(t, "i)^(?:kod\s+rabatowy|promo\s+code|kupon)\s*[:\-–|]\s*", "")
    t := RegExReplace(t, "i)(?:document\.addEventListener|window\.addEventListener|addEventListener\s*\().*$", "")
    t := RegExReplace(t, 'i)^[^<]{0,90}"\s*(?:aria-label|class|data-[a-z-]+)\s*=[^>]*>\s*', "")
    t := RegExReplace(t, "<[^>]*$", "")
    t := RegExReplace(t, "i)Twój\s+kod\s+do\s+[^.]{1,50}?Kod\s+możesz\s+skopiować\s+ręcznie\.?(?:\s*Wklej\s+go\s+[^.]{1,80}\.?)?", "")
    t := RegExReplace(t, "^[>\s✂️•|–-]+", "")
    t := OczyscTekst(t)
    return Trim(SubStr(t, 1, 300), " -–|•:>.")
}

PolaczDuplikatyKodow(rawItems, brandSlug := "") {
    grouped := Map()
    rawValid := 0

    for item in rawItems {
        kod := NormalizujKod(item.code)
        if !CzyPoprawnyKodKuponu(kod, brandSlug, item.HasProp("fromVerifiedJson") && item.fromVerifiedJson) {
            continue
        }
        rawValid += 1
        if !grouped.Has(kod) {
            grouped[kod] := []
        }
        grouped[kod].Push(item)
    }

    mergedList := []
    dupRemoved := 0

    for kod, entries in grouped {
        if (entries.Length > 1) {
            dupRemoved += entries.Length - 1
        }
        descCands := []
        seenDesc := Map()
        sources := []
        seenHosts := Map()
        bestTierScore := 44
        isAi := false
        bestAiConf := 0
        bestAiReason := ""
        bestAiEntry := 0

        for e in entries {
            srcUrl := Trim(e.sourceUrl)
            srcName := (Trim(e.sourceName) != "") ? Trim(e.sourceName) : WyciagnijHostZUrl(srcUrl)
            if (srcName = "") {
                srcName := "Internet"
            }
            host := WyciagnijHostZUrl(srcUrl)
            if (host = "") {
                host := StrLower(srcName)
            }
            hostKey := StrLower(srcName) "|" host
            if !seenHosts.Has(hostKey) {
                seenHosts[hostKey] := true
                sources.Push({ name: srcName, url: srcUrl, host: host })
            }

            if (e.HasProp("aiDetected") && e.aiDetected) {
                isAi := true
                cVal := e.HasProp("aiConfidence") ? e.aiConfidence : 84
                if (cVal > bestAiConf) {
                    bestAiConf := cVal
                    bestAiEntry := e
                    if (e.HasProp("aiReason") && e.aiReason != "") {
                        bestAiReason := e.aiReason
                    }
                }
            }

            sTier := e.HasProp("sourceTier") ? e.sourceTier : "portal"
            eTier := e.HasProp("extractTier") ? e.extractTier : "text"
            tScore := (sTier = "official") ? 82 : ((sTier = "ai_live" || sTier = "ai_extract") ? 76 : ((eTier = "json" || eTier = "verified_log") ? 62 : ((eTier = "box" || eTier = "attr") ? 54 : 44)))
            if (tScore > bestTierScore) {
                bestTierScore := tScore
            }

            cd := OczyscOpisKodu(e.description)
            if (cd != "") {
                nd := StrLower(cd)
                if !seenDesc.Has(nd) {
                    seenDesc[nd] := true
                    descCands.Push({ score: OcenOpisKodu(cd) + ((e.HasProp("aiDetected") && e.aiDetected) ? 18.0 : 0.0), text: cd, src: srcName })
                }
            }
        }

        SortujTabliceMalejaco(descCands, (a, b) => (a.score > b.score))

        if (descCands.Length > 0) {
            bestDesc := descCands[1].text
            altDescs := []
            Loop Min(4, descCands.Length - 1) {
                altDescs.Push(descCands[A_Index + 1].text)
            }
        } else {
            bestDesc := "Kod rabatowy " kod " znaleziony dla tego sklepu"
            altDescs := []
        }

        combined := bestDesc
        for ad in altDescs {
            combined .= " | " ad
        }

        reqs := AnalizujWarunkiKodu(combined, kod)
        if IsObject(bestAiEntry) {
            if (bestAiEntry.HasProp("aiDiscountLabel") && bestAiEntry.aiDiscountLabel != "" && reqs.discountLabel = "") {
                reqs.discountLabel := bestAiEntry.aiDiscountLabel
            }
            if (bestAiEntry.HasProp("aiMinSpend") && bestAiEntry.aiMinSpend > 0) {
                reqs.minSpend := bestAiEntry.aiMinSpend
                reqs.minSpendCurrency := bestAiEntry.aiMinSpendCur
            }
            if (bestAiEntry.HasProp("aiMinItems") && bestAiEntry.aiMinItems > reqs.minItems) {
                reqs.minItems := bestAiEntry.aiMinItems
            }
            if (bestAiEntry.HasProp("aiCategory") && bestAiEntry.aiCategory != "") {
                reqs.category := bestAiEntry.aiCategory
            }
            if (bestAiEntry.HasProp("aiKeyword") && bestAiEntry.aiKeyword != "") {
                reqs.searchKeyword := bestAiEntry.aiKeyword
            }
            if (bestAiEntry.HasProp("aiReqApp") && bestAiEntry.aiReqApp) {
                reqs.requiresApp := true
            }
            if (bestAiEntry.HasProp("aiReqNews") && bestAiEntry.aiReqNews) {
                reqs.requiresNewsletter := true
            }
            if (bestAiEntry.HasProp("aiFirstOrd") && bestAiEntry.aiFirstOrd) {
                reqs.firstOrder := true
            }
            if (bestAiEntry.HasProp("aiNonSale") && bestAiEntry.aiNonSale) {
                reqs.nonSaleOnly := true
            }
            if (bestAiEntry.HasProp("aiExpiry") && bestAiEntry.aiExpiry != "") {
                dtAi := ParsujDateWaznosci("ważny do " bestAiEntry.aiExpiry)
                if (dtAi.expired || RegExMatch(StrLower(bestAiEntry.aiExpiry), "wygas|expired|nieaktywn|zakończon")) {
                    reqs.isExpired := true
                } else if (reqs.expiry = "") {
                    reqs.expiry := (dtAi.label != "") ? dtAi.label : bestAiEntry.aiExpiry
                    reqs.expiryYmd := dtAi.ymd
                }
            }
            kroki := []
            if (bestAiReason != "") {
                kroki.Push("AI: " bestAiReason)
            }
            if (reqs.searchKeyword != "") {
                kroki.Push("Wyszukaj produkt: " reqs.searchKeyword)
            } else if (reqs.category != "") {
                kroki.Push("Wyszukaj z kategorii: " reqs.category)
            } else {
                kroki.Push("Wybierz dostępny produkt ze sklepu")
            }
            if (reqs.minItems > 1) {
                kroki.Push("Dodaj min. " reqs.minItems " szt. do koszyka")
            }
            if (reqs.minSpend > 0) {
                kroki.Push("Osiągnij wartość koszyka ≥ " Round(reqs.minSpend) " " reqs.minSpendCurrency)
            }
            if reqs.nonSaleOnly {
                kroki.Push("Wybieraj wyłącznie produkty nieprzecenione (full-price)")
            }
            if reqs.firstOrder {
                kroki.Push("Warunek: tylko na pierwsze zamówienie / dla nowych klientów")
            }
            if reqs.memberOnly {
                kroki.Push("Warunek: wymaga logowania / członkostwa w klubie sklepu")
            }
            if (reqs.paymentMethod != "") {
                kroki.Push("Warunek płatności: " reqs.paymentMethod)
            }
            if (reqs.maxDiscount != "") {
                kroki.Push("Maks. rabat według regulaminu: " reqs.maxDiscount)
            }
            if (reqs.excludeNote != "") {
                kroki.Push("Wykluczenia: " reqs.excludeNote)
            }
            if reqs.requiresNewsletter {
                kroki.Push("Wymaga zapisu na newsletter (użyj przycisku E-mail)")
            }
            if reqs.requiresApp {
                kroki.Push("Uwaga: kod oznaczony jako do aplikacji mobilnej")
            }
            if reqs.singleUse {
                kroki.Push("Uwaga: kod może być jednorazowy / przypisany do konta")
            }
            kroki.Push(Trim("Przejdź do koszyka i wpisz kod " kod))
            reqs.actionPlan := kroki
        }

        if reqs.isExpired {
            continue
        }
        bestReqs := AnalizujWarunkiKodu(bestDesc, kod)

        dodatki := []
        if (reqs.discountLabel != "" && bestReqs.discountLabel = "") {
            dodatki.Push("Rabat: " reqs.discountLabel)
        }
        if (reqs.minSpend > 0 && bestReqs.minSpend <= 0) {
            dodatki.Push("min. " Round(reqs.minSpend) " " reqs.minSpendCurrency)
        }
        if (reqs.minItems > 1 && bestReqs.minItems <= 1) {
            dodatki.Push("min. " reqs.minItems " produkty")
        }
        if (reqs.category != "" && bestReqs.category = "") {
            dodatki.Push("kategoria: " reqs.category)
        }
        if (reqs.expiry != "" && bestReqs.expiry = "") {
            dodatki.Push("ważny do " reqs.expiry)
        }

        finalDesc := bestDesc
        if (dodatki.Length > 0) {
            dodStr := ""
            for i, d in dodatki {
                dodStr .= (i > 1 ? ", " : "") d
            }
            finalDesc .= " (" dodStr ")"
        }

        srcCnt := sources.Length
        if isAi {
            conf := Clamp(Max(bestAiConf, bestTierScore) + Max(0, srcCnt - 1) * 7, 50, 99)
        } else {
            conf := bestTierScore
                + Max(0, srcCnt - 1) * 12
                + (reqs.discountLabel != "" ? 8 : 0)
                + ((reqs.minSpend > 0 || reqs.category != "") ? 5 : 0)
                + ((reqs.expiryYmd > 0 && !reqs.isExpired) ? 8 : 0)
            if (srcCnt = 1 && bestTierScore < 60 && reqs.discountLabel = "" && reqs.expiry = "") {
                conf -= 10
            }
            conf := Clamp(conf, 25, 98)
        }
        if reqs.requiresApp {
            conf := Max(20, conf - 12)
        }
        if reqs.singleUse {
            conf := Max(20, conf - 8)
        }
        if reqs.requiresNewsletter {
            conf := Max(20, conf - 6)
        }

        mergedList.Push({
            code: kod,
            description: finalDesc,
            altDescriptions: altDescs,
            discountLabel: (reqs.discountLabel != "") ? reqs.discountLabel : "Rabat",
            requirements: reqs,
            sources: sources,
            sourceCount: srcCnt,
            duplicatesMerged: Max(0, entries.Length - 1),
            confidence: conf,
            aiDetected: isAi,
            aiReason: bestAiReason,
            status: "unverified",
            verifyMessage: "",
            verifySavings: "",
            verifyStepsDone: []
        })
    }

    SortujTabliceMalejaco(mergedList, (a, b) => (a.confidence != b.confidence ? a.confidence > b.confidence : a.sourceCount > b.sourceCount))

    return {
        coupons: mergedList,
        stats: { rawFound: rawValid, uniqueFound: mergedList.Length, duplicatesMerged: dupRemoved }
    }
}

FormatujSuroweKody(rawItems, brandSlug := "") {
    out := []
    for e in rawItems {
        kod := NormalizujKod(e.code)
        if !CzyPoprawnyKodKuponu(kod, brandSlug, e.HasProp("fromVerifiedJson") && e.fromVerifiedJson) {
            continue
        }
        srcUrl := Trim(e.sourceUrl)
        srcName := (Trim(e.sourceName) != "") ? Trim(e.sourceName) : WyciagnijHostZUrl(srcUrl)
        desc := OczyscOpisKodu(e.description)
        if (desc = "") {
            desc := "Kod rabatowy " kod " znaleziony dla tego sklepu"
        }
        reqs := AnalizujWarunkiKodu(desc, kod)
        isAi := (e.HasProp("aiDetected") && e.aiDetected)
        aiReason := (e.HasProp("aiReason")) ? e.aiReason : ""
        if isAi {
            if (e.HasProp("aiDiscountLabel") && e.aiDiscountLabel != "" && reqs.discountLabel = "") {
                reqs.discountLabel := e.aiDiscountLabel
            }
            if (e.HasProp("aiMinSpend") && e.aiMinSpend > 0) {
                reqs.minSpend := e.aiMinSpend
                reqs.minSpendCurrency := e.aiMinSpendCur
            }
            if (e.HasProp("aiMinItems") && e.aiMinItems > reqs.minItems) {
                reqs.minItems := e.aiMinItems
            }
            if (e.HasProp("aiCategory") && e.aiCategory != "") {
                reqs.category := e.aiCategory
            }
            if (e.HasProp("aiKeyword") && e.aiKeyword != "") {
                reqs.searchKeyword := e.aiKeyword
            }
            if (e.HasProp("aiReqApp") && e.aiReqApp) {
                reqs.requiresApp := true
            }
            if (e.HasProp("aiReqNews") && e.aiReqNews) {
                reqs.requiresNewsletter := true
            }
            if (e.HasProp("aiFirstOrd") && e.aiFirstOrd) {
                reqs.firstOrder := true
            }
            if (e.HasProp("aiNonSale") && e.aiNonSale) {
                reqs.nonSaleOnly := true
            }
            if (e.HasProp("aiExpiry") && e.aiExpiry != "") {
                dtAi := ParsujDateWaznosci("ważny do " e.aiExpiry)
                if (dtAi.expired || RegExMatch(StrLower(e.aiExpiry), "wygas|expired|nieaktywn|zakończon")) {
                    reqs.isExpired := true
                } else if (reqs.expiry = "") {
                    reqs.expiry := (dtAi.label != "") ? dtAi.label : e.aiExpiry
                    reqs.expiryYmd := dtAi.ymd
                }
            }
            kroki := []
            if (aiReason != "") {
                kroki.Push("AI: " aiReason)
            }
            if (reqs.searchKeyword != "") {
                kroki.Push("Wyszukaj produkt: " reqs.searchKeyword)
            } else if (reqs.category != "") {
                kroki.Push("Wyszukaj z kategorii: " reqs.category)
            } else {
                kroki.Push("Wybierz dostępny produkt ze sklepu")
            }
            if (reqs.minItems > 1) {
                kroki.Push("Dodaj min. " reqs.minItems " szt. do koszyka")
            }
            if (reqs.minSpend > 0) {
                kroki.Push("Osiągnij wartość koszyka ≥ " Round(reqs.minSpend) " " reqs.minSpendCurrency)
            }
            if reqs.nonSaleOnly {
                kroki.Push("Wybieraj wyłącznie produkty nieprzecenione (full-price)")
            }
            if reqs.firstOrder {
                kroki.Push("Warunek: tylko na pierwsze zamówienie / dla nowych klientów")
            }
            if reqs.memberOnly {
                kroki.Push("Warunek: wymaga logowania / członkostwa w klubie sklepu")
            }
            if (reqs.paymentMethod != "") {
                kroki.Push("Warunek płatności: " reqs.paymentMethod)
            }
            if (reqs.maxDiscount != "") {
                kroki.Push("Maks. rabat według regulaminu: " reqs.maxDiscount)
            }
            if (reqs.excludeNote != "") {
                kroki.Push("Wykluczenia: " reqs.excludeNote)
            }
            if reqs.requiresNewsletter {
                kroki.Push("Wymaga zapisu na newsletter (użyj przycisku E-mail)")
            }
            if reqs.requiresApp {
                kroki.Push("Uwaga: kod oznaczony jako do aplikacji mobilnej")
            }
            if reqs.singleUse {
                kroki.Push("Uwaga: kod może być jednorazowy / przypisany do konta")
            }
            kroki.Push(Trim("Przejdź do koszyka i wpisz kod " kod))
            reqs.actionPlan := kroki
        }
        if reqs.isExpired {
            continue
        }
        sTier := e.HasProp("sourceTier") ? e.sourceTier : "portal"
        baseConf := isAi ? (e.HasProp("aiConfidence") ? e.aiConfidence : 84) : ((sTier = "official") ? 78 : 52)
        out.Push({
            code: kod,
            description: desc,
            altDescriptions: [],
            discountLabel: (reqs.discountLabel != "") ? reqs.discountLabel : "Rabat",
            requirements: reqs,
            sources: [{ name: srcName, url: srcUrl, host: WyciagnijHostZUrl(srcUrl) }],
            sourceCount: 1,
            duplicatesMerged: 0,
            confidence: Clamp(baseConf + (isAi ? 0 : ((reqs.discountLabel != "" ? 10 : 0) + (reqs.expiryYmd > 0 ? 6 : 0))), 25, 99),
            aiDetected: isAi,
            aiReason: aiReason,
            status: "unverified",
            verifyMessage: "",
            verifySavings: "",
            verifyStepsDone: []
        })
    }
    return {
        coupons: out,
        stats: { rawFound: out.Length, uniqueFound: out.Length, duplicatesMerged: 0 }
    }
}
SortujTabliceMalejaco(arr, cmpFn) {
    n := arr.Length
    if (n <= 1) {
        return
    }
    Loop (n - 1) {
        i := A_Index + 1
        klucz := arr[i]
        j := i - 1
        while (j >= 1 && cmpFn(klucz, arr[j])) {
            arr[j + 1] := arr[j]
            j -= 1
        }
        arr[j + 1] := klucz
    }
}

UsunTagiHtml(html) {
    t := RegExReplace(html, "s)<!--.*?-->", " ")
    t := RegExReplace(t, "is)<script[^>]*>.*?</script>", " ")
    t := RegExReplace(t, "is)<style[^>]*>.*?</style>", " ")
    t := RegExReplace(t, "is)<svg[^>]*>.*?</svg>", " ")
    t := RegExReplace(t, "is)<noscript[^>]*>.*?</noscript>", " ")
    t := RegExReplace(t, "<[^>]+>", " ")
    return OczyscTekst(t)
}

CzyStronaBlokadyBotow(htmlText) {
    head := StrLower(SubStr(htmlText, 1, 4500))
    return RegExMatch(head, "(?:<title>\s*(?:just a moment|attention required|access denied|403 forbidden|robot or human)|cf-browser-verification|challenges\.cloudflare\.com|window\._cf_chl_opt|ddos-guard)") > 0
}

CzyStronaPasujeDoSklepu(htmlText, sourceUrl, storeInfo, sourceTier := "portal") {
    if (sourceTier = "official" || sourceTier = "direct" || !IsObject(storeInfo)) {
        return true
    }
    slug := StrLower(storeInfo.brandSlug)
    dash := StrLower(storeInfo.brandDash)
    dom := StrLower(storeInfo.domain)
    if (slug = "" || StrLen(slug) < 2) {
        return true
    }
    uLow := StrLower(sourceUrl)
    hostLow := WyciagnijHostZUrl(sourceUrl)
    escSlug := RegExReplace(slug, "([\\.*?+[\]{}|()^$])", "\$1")
    escDash := (dash != "") ? RegExReplace(dash, "([\\.*?+[\]{}|()^$])", "\$1") : ""
    if (dom != "" && (hostLow = dom || (StrLen(hostLow) > StrLen(dom) && SubStr(hostLow, -(StrLen(dom) + 1)) = "." dom))) {
        return true
    }
    ; Odrzuć siostrzane sklepy o sklejonej nazwie (np. empikfoto.pl dla empik.com)
    if (hostLow != "" && RegExMatch(hostLow, "(?<![a-z0-9])" escSlug "[a-z]{2,}\.")) {
        if !RegExMatch(hostLow, "(?<![a-z0-9])" escSlug "(?:pl|com|eu|de|uk|net|org)\.") {
            return false
        }
    }
    if (dom != "" && InStr(uLow, dom)) {
        return true
    }
    if (RegExMatch(uLow, "(?<![a-z0-9])" escSlug "(?![a-z0-9])") || (escDash != "" && RegExMatch(uLow, "(?<![a-z0-9])" escDash "(?![a-z0-9])"))) {
        return true
    }
    if RegExMatch(htmlText, "is)<title[^>]*>(.*?)</title>", &mt) {
        tl := StrLower(OczyscTekst(mt[1]))
        if ((dom != "" && InStr(tl, dom)) || RegExMatch(tl, "(?<![a-z0-9])" escSlug "(?![a-z0-9])")) {
            return true
        }
    }
    if RegExMatch(htmlText, "is)<h1[^>]*>(.*?)</h1>", &mh) {
        hl := StrLower(UsunTagiHtml(mh[1]))
        if (RegExMatch(hl, "(?<![a-z0-9])" escSlug "(?![a-z0-9])")) {
            return true
        }
    }
    return false
}

OdetnijSekcjeWygasleIInne(htmlText) {
    patCut := "is)<(?:h[1-6]|div|section|p)[^>]*>[^<]{0,45}(?:wygasłe\s+kupony|wygasły\s+[^<]{0,35}rabat|archiwalne\s+kupony|przedawnione\s+kupony|wcześniej\s+polecane|nieaktywne\s+kody|które\s+już\s+wygasły|expired\s+(?:coupons|codes|offers|promo)|previously\s+featured|recently\s+expired|możesz\s+też\s+polubić|podobne\s+sklepy|inne\s+sklepy|powiązany\s+sklep|more\s+stores\s+to\s+save|similar\s+stores|related\s+stores)"
    cutPos := 0
    if RegExMatch(htmlText, patCut, &mc, 1200) {
        cutPos := mc.Pos
    }
    return (cutPos > 1200) ? SubStr(htmlText, 1, cutPos - 1) : htmlText
}

WyciagnijKodyZHtml(htmlText, sourceUrl, sourceName, brandSlug := "", storeInfo := 0, sourceTier := "portal") {
    if (StrLen(htmlText) < 160 || CzyStronaBlokadyBotow(htmlText)) {
        return []
    }
    if !CzyStronaPasujeDoSklepu(htmlText, sourceUrl, storeInfo, sourceTier) {
        return []
    }

    todayIso := A_YYYY "-" A_MM "-" A_DD
    aktywnyHtml := OdetnijSekcjeWygasleIInne(htmlText)
    found := []
    seenLocal := Map()

    UnescapeRsc(raw) {
        s := StrReplace(raw, '\\"', '"')
        s := StrReplace(s, '\\', '\')
        s := StrReplace(s, '\"', '"')
        return DekodujJsonString(s)
    }

    DodajKandydata(rawKod, opis, extractTier := "text", ignoreCtxExpiry := false, fromVerifiedJson := false) {
        kod := NormalizujKod(rawKod)
        if !CzyPoprawnyKodKuponu(kod, brandSlug, fromVerifiedJson) {
            return
        }
        if seenLocal.Has(kod) {
            return
        }
        dtKod := CzyKodWygaslPoNazwie(kod)
        if dtKod.expired {
            return
        }
        cleanOpis := OczyscTekst(opis)
        if (!ignoreCtxExpiry && CzyKontekstWygasly(cleanOpis)) {
            return
        }
        if (dtKod.label != "" && !InStr(StrLower(cleanOpis), "ważn") && !InStr(StrLower(cleanOpis), "valid")) {
            cleanOpis := Trim(cleanOpis " (ważny do " dtKod.label ")")
        }
        seenLocal[kod] := true
        found.Push({
            code: kod,
            description: SubStr(cleanOpis, 1, 300),
            sourceUrl: sourceUrl,
            sourceName: sourceName,
            sourceTier: sourceTier,
            extractTier: extractTier,
            fromVerifiedJson: fromVerifiedJson
        })
    }

    ; WARSTWA 0: Ustrukturyzowane trafienia z Harvestera CDP (KOD_JSON / KOD_ATRYBUT / KOD_BOX)
    if InStr(htmlText, "KOD_") {
        pos := 1
        while RegExMatch(htmlText, "m)^KOD_(JSON|ATRYBUT|BOX):\s*([A-Za-z0-9_*-]{3,28})\s*\|\s*(.*)$", &mH, pos) {
            pos := mH.Pos + mH.Len
            hTier := (mH[1] = "JSON") ? "json" : ((mH[1] = "ATRYBUT") ? "attr" : "box")
            DodajKandydata(mH[2], mH[3], hTier)
            if (found.Length >= 50) {
                return found
            }
        }
    }

    ; WARSTWA 1A: Strukturalne JSON (SSR / __NEXT_DATA__ / Pepper / JSON-LD)
    if RegExMatch(htmlText, 'i)"(?:couponCode|voucherCode|promoCode|discountCode|coupon_code|promo_code|voucher_code)"') {
        pos := 1
        while RegExMatch(htmlText, '"(?:couponCode|voucherCode|promoCode|discountCode|coupon_code|promo_code|voucher_code)"\s*:\s*"([A-Za-z0-9_*-]{3,28})"', &mJson, pos) {
            pos := mJson.Pos + mJson.Len
            s0 := Max(1, mJson.Pos - 380)
            snip := SubStr(htmlText, s0, 780)
            if RegExMatch(snip, 'i)"(?:isExpired|expired)"\s*:\s*true|"(?:isActive|active)"\s*:\s*false|"status"\s*:\s*"(?:expired|inactive|disabled)"') {
                continue
            }
            if RegExMatch(snip, 'i)"(?:expiresAt|validUntil|endDate)"\s*:\s*"(\d{4}-\d{2}-\d{2})', &mExJ) {
                if (StrCompare(mExJ[1], todayIso) < 0) {
                    continue
                }
            }
            opis := ""
            if RegExMatch(snip, '"(?:title|name|description|headline|label|shortDescription)"\s*:\s*"((?:\\.|[^"\\]){8,240})"', &mdJ) {
                opis := DekodujJsonString(mdJ[1])
            }
            DodajKandydata(mJson[1], opis, "json")
            if (found.Length >= 55) {
                return found
            }
        }
    }

    ; WARSTWA 1B: Next.js RSC escapowane obiekty JSON (np. rabatarnia.pl — pełne aktywne kody z datą ważności!)
    if InStr(htmlText, '\"code\":\"') {
        pos := 1
        rscPat := '\\"title\\":\\"((?:\\\\.|[^"\\]){4,200})\\",\\"description\\":\\"((?:\\\\.|[^"\\]){0,340})\\",\\"discount\\":\\"((?:\\\\.|[^"\\]){0,45})\\",\\"code\\":\\"((?:\\\\.|[^"\\]){2,38})\\",\\"type\\":\\"([^"\\]+)\\",\\"status\\":\\"([^"\\]+)\\"[\s\S]{0,260}?\\"expiresAt\\":(null|\\"[^"\\]+\\")'
        while RegExMatch(htmlText, rscPat, &mRsc, pos) {
            pos := mRsc.Pos + mRsc.Len
            rType := StrLower(mRsc[5])
            rStatus := StrLower(mRsc[6])
            if (rType != "code" || rStatus != "active") {
                continue
            }
            rExpRaw := mRsc[7]
            expLabel := ""
            if (rExpRaw != "null" && RegExMatch(rExpRaw, "(\d{4})-(\d{2})-(\d{2})", &mEd)) {
                isoD := mEd[1] "-" mEd[2] "-" mEd[3]
                if (StrCompare(isoD, todayIso) < 0) {
                    continue
                }
                expLabel := mEd[3] "." mEd[2] "." mEd[1]
            }
            rCode := UnescapeRsc(mRsc[4])
            rTitle := UnescapeRsc(mRsc[1])
            rDesc := UnescapeRsc(mRsc[2])
            rDisc := UnescapeRsc(mRsc[3])
            fullOpis := (StrLen(rDesc) > StrLen(rTitle) && StrLen(rDesc) <= 220) ? rDesc : rTitle
            if (rDisc != "" && !InStr(fullOpis, rDisc)) {
                fullOpis := rDisc " — " fullOpis
            }
            if (expLabel != "" && !InStr(StrLower(fullOpis), "ważn")) {
                fullOpis .= " (ważny do " expLabel ")"
            }
            DodajKandydata(rCode, fullOpis, "json", true, true)
            if (found.Length >= 65) {
                return found
            }
        }
        ; Zapasowy wzorzec RSC (inne kolejności pól)
        pos := 1
        while RegExMatch(htmlText, '\\"code\\":\\"([A-Za-z0-9_-]{3,28})\\"', &mRsc2, pos) {
            pos := mRsc2.Pos + mRsc2.Len
            s0 := Max(1, mRsc2.Pos - 360)
            snip := SubStr(htmlText, s0, 760)
            if (!InStr(snip, '\"storeSlug\"') && !InStr(snip, '\"discount\"')) {
                continue
            }
            if RegExMatch(snip, 'i)\\"status\\":\\"(?:expired|inactive|disabled)\\"|\\"type\\":\\"(?:deal|promo|offer|sale)\\"') {
                continue
            }
            if RegExMatch(snip, '\\"expiresAt\\":\\"(\d{4}-\d{2}-\d{2})', &mEd2) {
                if (StrCompare(mEd2[1], todayIso) < 0) {
                    continue
                }
            }
            rCode := UnescapeRsc(mRsc2[1])
            opis := ""
            if RegExMatch(snip, '\\"title\\":\\"((?:\\\\.|[^"\\]){6,200})\\"', &mt2) {
                opis := UnescapeRsc(mt2[1])
            }
            if RegExMatch(snip, '\\"discount\\":\\"((?:\\\\.|[^"\\]){1,35})\\"', &md2) {
                d2 := UnescapeRsc(md2[1])
                if (d2 != "" && !InStr(opis, d2)) {
                    opis := d2 (opis != "" ? (" — " opis) : "")
                }
            }
            DodajKandydata(rCode, opis, "json", false)
            if (found.Length >= 70) {
                return found
            }
        }
    }

    ; WARSTWA 1C: JSON-LD opisy weryfikacyjne (np. dontpayfull.com: "Snapshot of Nike promo code FINISH")
    pos := 1
    while RegExMatch(htmlText, '"caption"\s*:\s*"([^"]{10,240})"', &mCap, pos) {
        pos := mCap.Pos + mCap.Len
        cap := DekodujJsonString(mCap[1])
        if RegExMatch(cap, "(?i)(?:promo|coupon|discount|voucher)\s+code\s+([A-Za-z0-9_-]{3,24})(?![A-Za-z0-9])", &mCc) {
            cand := mCc[1]
            if (cand == StrUpper(cand) && RegExMatch(cand, "[A-Z]") && (RegExMatch(cand, "\d") || StrLen(cand) >= 5)) {
                DodajKandydata(cand, cap, "json")
            }
        }
        if (found.Length >= 70) {
            return found
        }
    }

    ; WARSTWA 2: Atrybuty HTML (w tym data-copy-code1 z wskoczpokase.pl — skanujemy cały HTML!)
    pos := 1
    while RegExMatch(htmlText, 'i)(?:data-code|data-coupon(?:-code)?|data-voucher(?:-code)?|data-clipboard-(?:text|code)|data-promo-code|data-copy-code\d*|data-offer-code)\s*=\s*["\x27]([A-Za-z0-9_*-]{3,28})["\x27]', &mAttr, pos) {
        pos := mAttr.Pos + mAttr.Len
        rawVal := mAttr[1]
        if RegExMatch(rawVal, "i)^(?:https?|www\.|true|false|null|pl-pl|en-us|kodtestowy)") {
            continue
        }
        s0 := Max(1, mAttr.Pos - 760)
        snip := SubStr(htmlText, s0, 980)
        opis := ""
        if RegExMatch(snip, 'i)(?:data-title|data-description|title)\s*=\s*["\x27]([^"\x27]{12,220})["\x27]', &mdA) {
            candOpis := mdA[1]
            if !RegExMatch(candOpis, "i)^(?:kliknij|kopiuj|copy)") {
                opis := candOpis
            }
        }
        if (opis = "") {
            snipClean := RegExReplace(snip, "is)<script\b.*$", "")
            snipClean := RegExReplace(snipClean, "^[^<]{0,260}>", "")
            opis := UsunTagiHtml(snipClean)
            if (StrLen(opis) > 240) {
                opis := SubStr(opis, StrLen(opis) - 239)
                spCut := InStr(opis, " ")
                if (spCut > 1 && spCut < 28) {
                    opis := SubStr(opis, spCut + 1)
                }
            }
        }
        DodajKandydata(rawVal, opis, "attr")
        if (found.Length >= 75) {
            return found
        }
    }

    ; WARSTWA 3: Boksy kodów HTML (coupon-code z dowolnym stylem + <code> / <kbd> na całym HTML)
    pos := 1
    while RegExMatch(htmlText, 'is)(?:class\s*=\s*["\x27][^"\x27]*(?:coupon[-_]?code|promo[-_]?code|voucher[-_]?code|discount[-_]?code|kod[-_]?rabat|code[-_]?value|code[-_]?box)[^"\x27]*["\x27][^>]*>|<code\b[^>]*>|<kbd\b[^>]*>)\s*(?:<(?:span|b|strong)[^>]*>\s*)?([A-Za-z0-9_*-]{3,26})\s*(?:</(?:span|b|strong)>\s*)?<', &mBox, pos) {
        pos := mBox.Pos + mBox.Len
        rawVal := mBox[1]
        if (RegExMatch(rawVal, "^[A-Z][a-z]+$") || RegExMatch(rawVal, "^[a-z]+$") || RegExMatch(rawVal, "^[a-z]+[A-Z][a-zA-Z]*$")) {
            continue
        }
        s0 := Max(1, mBox.Pos - 760)
        snipB := SubStr(htmlText, s0, 980)
        snipB := RegExReplace(snipB, "is)<script\b.*$", "")
        snipB := RegExReplace(snipB, "^[^<]{0,260}>", "")
        opis := UsunTagiHtml(snipB)
        if RegExMatch(opis, "i)(?:rabat|zniżk|kod|kupon|promo|voucher|discount|off|save|%|taniej|gratis|1\s*zł|koszyk|ważn)") {
            if (StrLen(opis) > 240) {
                opis := SubStr(opis, StrLen(opis) - 239)
                spCut := InStr(opis, " ")
                if (spCut > 1 && spCut < 28) {
                    opis := SubStr(opis, spCut + 1)
                }
            }
            DodajKandydata(rawVal, opis, "box")
        }
        if (found.Length >= 80) {
            return found
        }
    }

    ; WARSTWA 4: Ścisły ekstraktor tekstowy (bez przycinania przy 240 KB)
    czystyTekst := UsunTagiHtml(SubStr(aktywnyHtml, 1, 900000))
    wzorce := [
        { tier: "verified_log", pat: '(?i:(?:applied\s+the\s+code|tested\s+the\s+code|confirmed\s+the\s+code|recorded\s+the\s+code|captured\s+the\s+code|użył\s+kodu|dzięki\s+kodowi))\s+["\x27\x60„”«»\[\(]?\s*([A-Za-z0-9][A-Za-z0-9_-]{2,25}(?:\*{1,}|…|\.\.\.)?)(?![A-Za-z0-9_ąćęłńóśźżĄĆĘŁŃÓŚŹŻ])' },
        { tier: "text", pat: '(?i:(?:kod\s+rabatowy|kod\s+promocyjny|kod\s+zniżkowy|uży(?:j|ć|waj|wając)\s+kodu|wpisz\s+kod|wklej\s+kod|podaj\s+kod|z\s+kodem|promo\s*code|coupon\s*code|discount\s*code|voucher\s*code|use\s+code|enter\s+code|with\s+code)(?:\s*[:\-–=]\s*|\s+)|kod\s*[:\-–=]\s*)["\x27\x60„”«»\[\(]?\s*([A-Za-z0-9][A-Za-z0-9_-]{2,25}(?:\*{1,}|…|\.\.\.)?)(?![A-Za-z0-9_ąćęłńóśźżĄĆĘŁŃÓŚŹŻ])' },
        { tier: "box", pat: '(?<![A-Za-z0-9_ąćęłńóśźżĄĆĘŁŃÓŚŹŻ])([A-Z0-9][A-Z0-9_-]{3,22})\s+(?i:kopiuj|copy\s+code)(?![A-Za-z0-9_ąćęłńóśźżĄĆĘŁŃÓŚŹŻ])' }
    ]

    for wObj in wzorce {
        pos := 1
        while RegExMatch(czystyTekst, wObj.pat, &mTxt, pos) {
            pos := mTxt.Pos + mTxt.Len
            cand := mTxt[1]
            if (RegExMatch(cand, "^[A-Z][a-z]+$") || RegExMatch(cand, "^[a-z]+$") || RegExMatch(cand, "^[a-z]+[A-Z][a-zA-Z]*$")) {
                continue
            }
            candPos := mTxt.Pos[1]
            if (candPos > 1 && RegExMatch(SubStr(czystyTekst, Max(1, candPos - 4), Min(4, candPos - 1)), "\*|…|•")) {
                continue
            }
            s0 := Max(1, mTxt.Pos - 130)
            ctx := SubStr(czystyTekst, s0, 300)
            DodajKandydata(cand, ctx, wObj.tier)
            if (found.Length >= 85) {
                return found
            }
        }
    }
    return found
}

BudujUrlSklepu(dom, sciezka := "") {
    if (dom = "") {
        return ""
    }
    isApex := (StrSplit(dom, ".").Length = 2)
    return "https://" (isApex ? "www." : "") dom sciezka
}

ZnajdzSlugRabatarnia(storeInfo) {
    global rabatarniaSlugMap
    static hints := Map(
        "x-kom", "x-kom-pl", "xkom", "x-kom-pl",
        "mediaexpert", "media-expert",
        "mediamarkt", "media-markt",
        "euro", "rtv-euro-agd", "rtveuroagd", "rtv-euro-agd",
        "eobuwie", "eobuwie-pl", "e-obuwie", "eobuwie-pl",
        "answear", "answear-com",
        "komputronik", "komputronik-pl",
        "zalando", "zalando", "zalando-lounge", "zalando-lounge", "zalandolounge", "zalando-lounge",
        "empik", "empik", "notino", "notino", "hebe", "hebe", "modivo", "modivo",
        "sephora", "sephora", "allegro", "allegro", "sinsay", "sinsay", "decathlon", "decathlon",
        "castorama", "castorama", "aliexpress", "aliexpress", "glovo", "glovo",
        "nike", "nike", "adidas", "adidas", "ccc", "ccc", "reserved", "reserved", "ikea", "ikea"
    )
    bSlug := StrLower(storeInfo.brandSlug)
    bDash := StrLower(storeInfo.brandDash)
    dDash := StrLower(storeInfo.domainDash)
    out := []
    seen := Map()
    AddSlug(s) {
        if (s != "" && !seen.Has(s)) {
            seen[s] := true
            out.Push(s)
        }
    }
    if (rabatarniaSlugMap.Count > 0) {
        for key in [dDash, bDash, bSlug, bDash "-pl", bDash "-com", bSlug "-pl", bSlug "-com"] {
            if (key != "" && rabatarniaSlugMap.Has(key)) {
                AddSlug(rabatarniaSlugMap[key])
            }
        }
    }
    if hints.Has(bDash) {
        AddSlug(hints[bDash])
    }
    if hints.Has(bSlug) {
        AddSlug(hints[bSlug])
    }
    if (dDash != "") {
        AddSlug(dDash)
    }
    if (bDash != "") {
        AddSlug(bDash)
    }
    return out
}

ZbudujListePortaliBezposrednich(storeInfo) {
    dom := storeInfo.domain
    gDom := storeInfo.globalDomain
    dash := storeInfo.brandDash
    slug := storeInfo.brandSlug
    domDash := storeInfo.domainDash
    urls := []

    ; 1. Oficjalne podstrony rabatowe sklepu (bez błędnego "www." na subdomenach typu eu.puma.com)
    if (dom != "") {
        if storeInfo.isPolish {
            if (slug = "empik") {
                urls.Push({ name: dom " (Kupony)", url: BudujUrlSklepu(dom, "/kupony"), tier: "official" })
            }
            urls.Push({ name: dom " (Oficjalne)", url: BudujUrlSklepu(dom, "/lp,kody-rabatowe"), tier: "official" })
            urls.Push({ name: dom " (Oficjalne)", url: BudujUrlSklepu(dom, "/kody-rabatowe"), tier: "official" })
        }
        urls.Push({ name: dom " (Promocje)", url: BudujUrlSklepu(dom, "/promocje"), tier: "official" })
    }

    ; 2. Rabatarnia.pl (najwyższa skuteczność — pełne aktywne kody JSON + daty ważności!)
    rSlugs := ZnajdzSlugRabatarnia(storeInfo)
    Loop Min(2, rSlugs.Length) {
        urls.Push({ name: "Rabatarnia.pl", url: "https://rabatarnia.pl/sklep/" rSlugs[A_Index], tier: "direct" })
    }

    ; 3. WskoczPoKase.pl (pełne niezasłonięte kody w data-copy-code1 / coupon-code)
    if (dash != "") {
        wSlug := (slug = "mediaexpert" ? "media-expert" : ((slug = "rtveuroagd" || slug = "euro") ? "rtv-euro-agd" : dash))
        urls.Push({ name: "WskoczPoKase", url: "https://wskoczpokase.pl/kody-rabatowe/" wSlug "/", tier: "direct" })
    }

    ; 4. Źródła międzynarodowe i społecznościowe (w tym przez CDP Harvester przy Cloudflare)
    if (gDom != "") {
        urls.Push({ name: "DontPayFull", url: "https://www.dontpayfull.com/at/" gDom, tier: "direct" })
        urls.Push({ name: "Wethrift",    url: "https://www.wethrift.com/codes/" gDom, tier: "direct" })
    }

    ; 5. Dodatkowe portale PL/EN (opisy, warunki, wsparcie CDP)
    if (dash != "") {
        rbtSlug := (slug = "mediaexpert" ? "media-expert" : ((slug = "mediamarkt") ? "media-markt" : dash))
        urls.Push({ name: "Rabatio",        url: "https://rabatio.com/sklepy/" rbtSlug, tier: "direct" })
        urls.Push({ name: "AleRabat",       url: "https://alerabat.com/kod-promocyjny/" (domDash != "" ? domDash : dash), tier: "direct" })
        urls.Push({ name: "Picodi PL",      url: "https://www.picodi.com/pl/" rbtSlug, tier: "direct" })
        urls.Push({ name: "Kody.pl",        url: "https://kody.pl/" dash, tier: "direct" })
        urls.Push({ name: "HotDeals PL",    url: "https://pl.hotdeals.com/sklepy/" dash "-kod-rabatowy", tier: "direct" })
    }
    if (dom != "") {
        if storeInfo.isPolish {
            urls.Push({ name: "Pepper Kupony", url: "https://www.pepper.pl/kupony/" dom, tier: "direct" })
        } else {
            urls.Push({ name: "HotDeals EN",   url: "https://www.hotdeals.com/coupons/" gDom, tier: "direct" })
        }
    }
    return urls
}

DekodujUrlDDG(href) {
    h := DekodujEncjeHTML(Trim(href))
    if RegExMatch(h, "[?&]uddg=([^&]+)", &m) {
        return UrlDecodeUTF8(m[1])
    }
    if (SubStr(h, 1, 2) = "//") {
        return "https:" h
    }
    return h
}

DekodujUrlBing(href) {
    h := DekodujEncjeHTML(Trim(href))
    if (InStr(StrLower(h), "bing.com/ck/a") && RegExMatch(h, "[?&]u=a1([A-Za-z0-9_-]+)", &m)) {
        dec := DekodujBase64UrlUTF8(m[1])
        if (SubStr(dec, 1, 4) = "http") {
            return dec
        }
    }
    return h
}

WyslijAsyncHttp(url, metoda := "GET", postBody := "", referer := "") {
    if !CzyBezpiecznyPublicznyUrl(url) {
        return 0
    }
    try {
        req := ComObject("WinHttp.WinHttpRequest.5.1")
        req.SetTimeouts(3500, 4500, 4500, 12000)
        try {
            req.Option[9] := 0x00002800 ; TLS 1.2 + TLS 1.3
        } catch {
            try {
                req.Option[9] := 0x00000800 ; Fallback TLS 1.2
            }
        }
        try {
            req.Option[6] := true ; EnableRedirects
        }
        req.Open(metoda, url, true)
        req.SetRequestHeader("User-Agent", "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36")
        req.SetRequestHeader("Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8")
        req.SetRequestHeader("Accept-Language", "pl-PL,pl;q=0.9,en-US;q=0.8,en;q=0.7")
        req.SetRequestHeader("Accept-Encoding", "identity")
        req.SetRequestHeader("Sec-Fetch-Dest", "document")
        req.SetRequestHeader("Sec-Fetch-Mode", "navigate")
        req.SetRequestHeader("Sec-Fetch-Site", "none")
        req.SetRequestHeader("Upgrade-Insecure-Requests", "1")
        if (referer != "") {
            req.SetRequestHeader("Referer", referer)
        }
        if (metoda = "POST") {
            req.SetRequestHeader("Content-Type", "application/x-www-form-urlencoded")
            req.Send(postBody)
        } else {
            req.Send()
        }
        return req
    }
    return 0
}

DodajOstatniSklep(domena) {
    global ostatnieSklepy
    clean := StrLower(Trim(domena))
    if (clean = "") {
        return
    }
    nowa := [clean]
    for s in ostatnieSklepy {
        if (StrLower(s) != clean && nowa.Length < 8) {
            nowa.Push(s)
        }
    }
    ostatnieSklepy := nowa
    ZaplanujZapisUstawien()
}


; ============================================================
; NATYWNY PARSER JSON (RFC-8259) I KOMUNIKACJA Z SILNIKIEM AI
; ============================================================
JsonParse(rawText) {
    if (rawText = "") {
        return 0
    }
    s := Trim(rawText, " `t`r`n" Chr(0xFEFF))
    s := RegExReplace(s, "is)<think>.*?</think>", "")
    s := Trim(s, " `t`r`n")
    if RegExMatch(s, 'is)\x60{3}json\s*(.*?)\s*\x60{3}', &mfJson) {
        s := Trim(mfJson[1])
    } else if RegExMatch(s, 'is)\x60{3}\s*([\{\[].*?)\s*\x60{3}', &mfAny) {
        s := Trim(mfAny[1])
    }
    couponsObj := RegExMatch(s, '"coupons"\s*:', &mCp) ? InStr(SubStr(s, 1, mCp.Pos), "{", false, -1) : 0
    firstObj := InStr(s, "{")
    firstArr := InStr(s, "[")
    startIdx := 0
    if (couponsObj > 0) {
        startIdx := couponsObj
    } else if (firstObj > 0 && (firstArr = 0 || firstObj < firstArr || RegExMatch(SubStr(s, firstArr, 6), "^\[\d+\]"))) {
        startIdx := firstObj
    } else if (firstArr > 0) {
        startIdx := firstArr
    }
    if (startIdx = 0) {
        return 0
    }
    s := SubStr(s, startIdx)
    pos := 1
    len := StrLen(s)
    try {
        return JsonParseVal(s, &pos, len)
    } catch {
        return 0
    }
}

JsonSkipWs(s, &pos, len) {
    while (pos <= len) {
        ch := SubStr(s, pos, 1)
        if (ch = " " || ch = "`t" || ch = "`r" || ch = "`n") {
            pos += 1
        } else {
            break
        }
    }
}

JsonParseVal(s, &pos, len) {
    JsonSkipWs(s, &pos, len)
    if (pos > len) {
        return ""
    }
    ch := SubStr(s, pos, 1)
    if (ch = "{") {
        return JsonParseObj(s, &pos, len)
    }
    if (ch = "[") {
        return JsonParseArr(s, &pos, len)
    }
    if (ch = '"') {
        return JsonParseStr(s, &pos, len)
    }
    if (ch == "t" && SubStr(s, pos, 4) == "true") {
        pos += 4
        return true
    }
    if (ch == "f" && SubStr(s, pos, 5) == "false") {
        pos += 5
        return false
    }
    if (ch == "n" && SubStr(s, pos, 4) == "null") {
        pos += 4
        return ""
    }
    if RegExMatch(s, "A)-?(?:0|[1-9]\d*)(?:\.\d+)?(?:[eE][+-]?\d+)?", &mn, pos) {
        pos += mn.Len
        return Number(mn[0])
    }
    throw Error("Invalid JSON token at " pos)
}

JsonParseStr(s, &pos, len) {
    pos += 1
    out := ""
    segStart := pos
    while (pos <= len) {
        ch := SubStr(s, pos, 1)
        if (ch = '"') {
            if (pos > segStart) {
                out .= SubStr(s, segStart, pos - segStart)
            }
            pos += 1
            return out
        }
        if (ch = "\") {
            if (pos > segStart) {
                out .= SubStr(s, segStart, pos - segStart)
            }
            pos += 1
            if (pos > len) {
                break
            }
            esc := SubStr(s, pos, 1)
            switch esc, true {
                case '"':  out .= '"'
                case "\":  out .= "\"
                case "/":  out .= "/"
                case "b":  out .= "`b"
                case "f":  out .= "`f"
                case "n":  out .= "`n"
                case "r":  out .= "`r"
                case "t":  out .= "`t"
                case "u":
                    hex := SubStr(s, pos + 1, 4)
                    if RegExMatch(hex, "^[0-9A-Fa-f]{4}$") {
                        cp := Integer("0x" hex)
                        pos += 4
                        if (cp >= 0xD800 && cp <= 0xDBFF && SubStr(s, pos + 1, 2) = "\u") {
                            hex2 := SubStr(s, pos + 3, 4)
                            if RegExMatch(hex2, "^[0-9A-Fa-f]{4}$") {
                                cp2 := Integer("0x" hex2)
                                if (cp2 >= 0xDC00 && cp2 <= 0xDFFF) {
                                    cp := 0x10000 + ((cp - 0xD800) << 10) + (cp2 - 0xDC00)
                                    pos += 6
                                }
                            }
                        }
                        try {
                            out .= Chr(cp)
                        }
                    }
                default:
                    out .= esc
            }
            pos += 1
            segStart := pos
        } else {
            pos += 1
        }
    }
    return out
}

JsonParseObj(s, &pos, len) {
    pos += 1
    m := Map()
    JsonSkipWs(s, &pos, len)
    if (pos <= len && SubStr(s, pos, 1) = "}") {
        pos += 1
        return m
    }
    while (pos <= len) {
        JsonSkipWs(s, &pos, len)
        if (SubStr(s, pos, 1) != '"') {
            break
        }
        k := JsonParseStr(s, &pos, len)
        JsonSkipWs(s, &pos, len)
        if (SubStr(s, pos, 1) != ":") {
            break
        }
        pos += 1
        m[k] := JsonParseVal(s, &pos, len)
        JsonSkipWs(s, &pos, len)
        ch := SubStr(s, pos, 1)
        if (ch = ",") {
            pos += 1
            continue
        }
        if (ch = "}") {
            pos += 1
            break
        }
        break
    }
    return m
}

JsonParseArr(s, &pos, len) {
    pos += 1
    arr := []
    JsonSkipWs(s, &pos, len)
    if (pos <= len && SubStr(s, pos, 1) = "]") {
        pos += 1
        return arr
    }
    while (pos <= len) {
        arr.Push(JsonParseVal(s, &pos, len))
        JsonSkipWs(s, &pos, len)
        ch := SubStr(s, pos, 1)
        if (ch = ",") {
            pos += 1
            continue
        }
        if (ch = "]") {
            pos += 1
            break
        }
        break
    }
    return arr
}

JsonEscapeAscii(s) {
    str := String(s)
    out := ""
    Loop Parse, str {
        c := A_LoopField
        code := Ord(c)
        if (c = "\") {
            out .= "\\"
        } else if (c = '"') {
            out .= '\"'
        } else if (c = "`r") {
            out .= "\r"
        } else if (c = "`n") {
            out .= "\n"
        } else if (c = "`t") {
            out .= "\t"
        } else if (code < 32) {
            out .= Format("\u{:04X}", code)
        } else if (code <= 126) {
            out .= c
        } else if (code <= 0xFFFF) {
            out .= Format("\u{:04X}", code)
        } else {
            u := code - 0x10000
            hi := 0xD800 | (u >> 10)
            lo := 0xDC00 | (u & 0x3FF)
            out .= Format("\u{:04X}\u{:04X}", hi, lo)
        }
    }
    return out
}

WyslijZapytanieAiSurowe(prov, apiKey, model, baseUrl, sysPrompt, userPrompt, useLiveSearch := false, asyncMode := true, recvTimeoutMs := 50000, maxTokens := 0, allowThinkFlag := true) {
    p := StrLower(Trim(prov))
    url := ""
    body := ""
    hdrs := Map()

    if (p = "gemini") {
        ep := (Trim(baseUrl) != "") ? RTrim(Trim(baseUrl), "/") : "https://generativelanguage.googleapis.com/v1beta"
        url := ep "/models/" UrlEncodeUTF8(model) ":generateContent?key=" UrlEncodeUTF8(apiKey)
        body := '{"systemInstruction":{"parts":[{"text":"' JsonEscapeAscii(sysPrompt) '"}]},"contents":[{"role":"user","parts":[{"text":"' JsonEscapeAscii(userPrompt) '"}]}],"generationConfig":{"temperature":0.05'
        if (maxTokens > 0) {
            body .= ',"maxOutputTokens":' Integer(maxTokens)
        }
        if useLiveSearch {
            body .= '},"tools":[{"google_search":{}}]}'
        } else {
            body .= ',"responseMimeType":"application/json"}}'
        }
    } else if (p = "ollama") {
        ep := (Trim(baseUrl) != "") ? RTrim(Trim(baseUrl), "/") : "http://127.0.0.1:11434"
        ep := RegExReplace(ep, "i)/api/(?:chat|tags)$", "")
        url := ep "/api/chat"
        body := '{"model":"' JsonEscapeAscii(model) '","stream":false,' (allowThinkFlag ? '"think":false,' : '') '"format":"json","options":{"temperature":0.05,"num_ctx":8192' (maxTokens > 0 ? (',"num_predict":' Integer(maxTokens)) : '') '},"messages":[{"role":"system","content":"' JsonEscapeAscii(sysPrompt) '"},{"role":"user","content":"' JsonEscapeAscii(userPrompt) '"}]}'
    } else {
        url := (Trim(baseUrl) != "") ? Trim(baseUrl) : PobierzDomyslnyUrlAI(p)
        hdrs["Authorization"] := "Bearer " apiKey
        if (p = "openrouter") {
            hdrs["HTTP-Referer"] := "https://promocodesfinder.local"
            hdrs["X-Title"] := "Promo Codes Finder"
        }
        body := '{"model":"' JsonEscapeAscii(model) '","temperature":0.05'
        if (maxTokens > 0) {
            body .= ',"max_tokens":' Integer(maxTokens)
        }
        if (p = "openai" || p = "groq") {
            body .= ',"response_format":{"type":"json_object"}'
        }
        body .= ',"messages":[{"role":"system","content":"' JsonEscapeAscii(sysPrompt) '"},{"role":"user","content":"' JsonEscapeAscii(userPrompt) '"}]}'
    }

    if !CzyBezpiecznyAiUrl(url, p) {
        return 0
    }
    try {
        req := ComObject("WinHttp.WinHttpRequest.5.1")
        req.SetTimeouts(3500, 6000, 8000, recvTimeoutMs)
        if (SubStr(StrLower(url), 1, 8) = "https://") {
            try {
                req.Option[9] := 0x00002800
            } catch {
                try {
                    req.Option[9] := 0x00000800
                }
            }
        }
        req.Open("POST", url, asyncMode)
        req.SetRequestHeader("Content-Type", "application/json; charset=utf-8")
        req.SetRequestHeader("Accept", "application/json")
        req.SetRequestHeader("Cache-Control", "no-store")
        for hk, hv in hdrs {
            req.SetRequestHeader(hk, hv)
        }
        req.Send(body)
        return req
    }
    return 0
}

JsonValStr(m, klucz, domyslna := "") {
    if (IsObject(m) && (m is Map) && m.Has(klucz) && !IsObject(m[klucz])) {
        return String(m[klucz])
    }
    return domyslna
}

JsonValBool(m, klucz) {
    if (!IsObject(m) || !(m is Map) || !m.Has(klucz) || IsObject(m[klucz])) {
        return false
    }
    v := m[klucz]
    if (v is Number) {
        return (v != 0)
    }
    lv := StrLower(Trim(String(v)))
    if (lv = "" || lv = "false" || lv = "0" || lv = "no" || lv = "nie" || lv = "null") {
        return false
    }
    return true
}

WyciagnijTekstZOdpowiedziAI(prov, respBody, outGroundSources := 0) {
    p := StrLower(Trim(prov))
    j := JsonParse(respBody)
    if (!IsObject(j) || !(j is Map)) {
        return ""
    }
    if (p = "gemini") {
        if (j.Has("candidates") && (j["candidates"] is Array) && j["candidates"].Length >= 1) {
            cand := j["candidates"][1]
            if (IsObject(cand) && (cand is Map)) {
                if (cand.Has("groundingMetadata") && (cand["groundingMetadata"] is Map)) {
                    gm := cand["groundingMetadata"]
                    if (gm.Has("groundingChunks") && (gm["groundingChunks"] is Array)) {
                        for ch in gm["groundingChunks"] {
                            if (IsObject(ch) && (ch is Map) && ch.Has("web") && (ch["web"] is Map)) {
                                wObj := ch["web"]
                                u := JsonValStr(wObj, "uri")
                                t := JsonValStr(wObj, "title", WyciagnijHostZUrl(u))
                                if ((u != "" || t != "") && IsObject(outGroundSources) && (outGroundSources is Array)) {
                                    outGroundSources.Push({ name: t, url: u })
                                }
                            }
                        }
                    }
                }
                if (cand.Has("content") && (cand["content"] is Map) && cand["content"].Has("parts") && (cand["content"]["parts"] is Array)) {
                    txt := ""
                    for pt in cand["content"]["parts"] {
                        if (IsObject(pt) && (pt is Map) && pt.Has("text")) {
                            if JsonValBool(pt, "thought") {
                                continue
                            }
                            txt .= String(pt["text"])
                        }
                    }
                    return txt
                }
            }
        }
        return ""
    }
    if (p = "ollama") {
        if (j.Has("message") && (j["message"] is Map)) {
            msgObj := j["message"]
            cStr := msgObj.Has("content") ? Trim(String(msgObj["content"])) : ""
            if (cStr != "") {
                return cStr
            }
            if (msgObj.Has("thinking")) {
                thStr := String(msgObj["thinking"])
                if (InStr(thStr, "{") && (InStr(thStr, "coupons") || InStr(thStr, "tip"))) {
                    return thStr
                }
            }
        }
        return ""
    }
    if (j.Has("choices") && (j["choices"] is Array) && j["choices"].Length >= 1) {
        c1 := j["choices"][1]
        if (IsObject(c1) && (c1 is Map) && c1.Has("message") && (c1["message"] is Map) && c1["message"].Has("content")) {
            mc := c1["message"]["content"]
            if (mc is Array) {
                txt := ""
                for part in mc {
                    if (IsObject(part) && (part is Map) && part.Has("text") && !IsObject(part["text"])) {
                        txt .= String(part["text"])
                    }
                }
                return txt
            }
            return IsObject(mc) ? "" : String(mc)
        }
    }
    return ""
}

PrzygotujKontekstDlaAI(htmlText, sourceUrl, sourceName, brandSlug := "", storeInfo := 0, sourceTier := "portal") {
    if (StrLen(htmlText) < 160 || CzyStronaBlokadyBotow(htmlText)) {
        return ""
    }
    if !CzyStronaPasujeDoSklepu(htmlText, sourceUrl, storeInfo, sourceTier) {
        return ""
    }
    aktywnyHtml := OdetnijSekcjeWygasleIInne(htmlText)
    structLines := ""
    seenS := Map()

    wykryte := WyciagnijKodyZHtml(htmlText, sourceUrl, sourceName, brandSlug, storeInfo, sourceTier)
    for w in wykryte {
        if !seenS.Has(w.code) {
            seenS[w.code] := true
            structLines .= "[WYKRYTY_KOD] " w.code " | " SubStr(w.description, 1, 200) "`n"
            if (seenS.Count >= 35) {
                break
            }
        }
    }

    bezSzumu := RegExReplace(aktywnyHtml, "is)<(?:nav|header|footer|aside)[^>]*>.*?</(?:nav|header|footer|aside)>", " ")
    czysty := UsunTagiHtml(SubStr(bezSzumu, 1, 450000))
    limitTxt := (sourceTier = "official") ? 8500 : 5200
    bodySlice := SubStr(czysty, 1, limitTxt)
    if (StrLen(bodySlice) < 120 && structLines = "") {
        return ""
    }
    return "=== ZRODLO: " sourceName " | URL: " sourceUrl " | TYP: " sourceTier " ===`n" structLines bodySlice "`n"
}

ZbudujSystemPromptAI(storeInfo, isLiveSearch := false) {
    dzis := A_YYYY "-" A_MM "-" A_DD
    dom := storeInfo.domain
    marka := storeInfo.brand
    regulaZrodla := isLiveSearch
        ? "Uzyj wyszukiwania Google Search, aby znalezc TYLKO obecnie aktywne, publiczne, prawdziwe i kompletne kody rabatowe dla sklepu " dom " (" marka "). Podaj prawdziwa nazwe zrodla/strony."
        : "Analizujesz wylacznie dostarczony tekst stron internetowych. Wyciagnij TYLKO kody rabatowe, ktore wystepuja DOSLOWNIE w dostarczonym tekscie i dotycza sklepu " dom " (" marka "). NIGDY nie wymyslaj ani nie zgaduj kodow spoza tekstu!"

    return "Jestes bezblednym ekspertem od ekstrakcji kodow rabatowych e-commerce. Dzisiejsza data to " dzis ". "
        . regulaZrodla " "
        . "TWARDE ZASADY (ZERO SMIECI I ZERO HALUCYNACJI): "
        . "1. ODRZUC kody zamaskowane/niepelne (z *, ..., wielokropkiem) oraz oferty bez kodu (same promocje / kliknij aby aktywowac). "
        . "2. ODRZUC slowa interfejsu i zwykle wyrazy (np. KOD, KUPON, RABAT, PROMOCJA, POKAZ, KOPIUJ, NEWSLETTER, GRUDZIEN, kodTestowy, sama nazwa marki). "
        . "3. ODRZUC kody wygasle przed data " dzis " (uwzgledniaj polskie i angielskie daty slowne oraz napisy wygasl/expired). "
        . "4. ODRZUC kody dla INNYCH sklepow oraz identyfikatory techniczne (GTM-..., SKU, EAN, kody pocztowe). "
        . '5. Jesli nie ma zadnych prawdziwych, aktywnych kodow — zwroc pusta tablice {"coupons":[]}. '
        . '6. Dla kazdego prawdziwego kodu podaj dokladne warunki i najlepsze 1-2 slowowe haslo produktowe (search_keyword) do wyszukania w sklepie podczas testu koszyka. '
        . 'ZWROC WYLACZNIE CZYSTY OBIEKT JSON W FORMACIE: '
        . '{"coupons":[{"code":"DOKLADNYKOD","discount_label":"-20%","description":"Krotki konkretny opis po polsku","min_spend":0,"min_spend_currency":"PLN","min_items":1,"category":"","search_keyword":"","requires_app":false,"requires_newsletter":false,"first_order":false,"non_sale_only":false,"expiry":"DD.MM.RRRR lub puste","source_name":"nazwa zrodla","source_url":"url lub puste","confidence":90,"reason":"krotkie uzasadnienie po polsku"}]}'
}

WyslijZapytanieAiLiveSearch(storeInfo) {
    global aiProvider, aiApiKey, aiModel, aiBaseUrl
    sysP := ZbudujSystemPromptAI(storeInfo, true)
    usrP := "Znajdz wszystkie aktualne, aktywne i zweryfikowane na dzien " A_YYYY "-" A_MM "-" A_DD " kody rabatowe (promo codes / voucher codes) dzialajace w sklepie " storeInfo.domain " (marka: " storeInfo.brand "). Sprawdz oficjalna strone promocji sklepu oraz wiarygodne polskie i miedzynarodowe zrodla (Pepper, Rabatio, Picodi, Rabatarnia, Wethrift, HotDeals, Reddit). Zwroc TYLKO JSON z prawdziwymi, pelnymi, niewygaslymi kodami."
    return WyslijZapytanieAiSurowe(aiProvider, aiApiKey, aiModel, aiBaseUrl, sysP, usrP, true, true, 50000, 2048)
}

WyslijZapytanieAiEkstrakcja(storeInfo, batchTekst, allowThinkFlag := true) {
    global aiProvider, aiApiKey, aiModel, aiBaseUrl
    sysP := ZbudujSystemPromptAI(storeInfo, false)
    usrP := "Docelowy sklep: " storeInfo.domain " (" storeInfo.brand "). Dzisiejsza data: " A_YYYY "-" A_MM "-" A_DD ".`nPrzeanalizuj ponizsze zrodla i zwroc WYLACZNIE JSON z prawdziwymi, pelnymi, aktualnymi kodami rabatowymi obecnymi doslownie w tekscie:`n`n" batchTekst
    return WyslijZapytanieAiSurowe(aiProvider, aiApiKey, aiModel, aiBaseUrl, sysP, usrP, false, true, 50000, 2048, allowThinkFlag)
}

PrzetworzOdpowiedzAI(respBody, typZadania, batchCorpus, storeInfo) {
    global aiProvider, suroweKody, statAiWykryte, statAiOdrzucone
    groundSrcs := []
    rawAiTxt := WyciagnijTekstZOdpowiedziAI(aiProvider, respBody, groundSrcs)
    if (rawAiTxt = "") {
        return 0
    }
    parsed := JsonParse(rawAiTxt)
    if !IsObject(parsed) {
        return 0
    }
    arr := 0
    if (parsed is Map && parsed.Has("coupons") && (parsed["coupons"] is Array)) {
        arr := parsed["coupons"]
    } else if (parsed is Array) {
        arr := parsed
    }
    if !IsObject(arr) {
        return 0
    }

    corpusUpper := (typZadania = "extract") ? StrUpper(batchCorpus) : ""
    dodano := 0
    defaultGUrl := (groundSrcs.Length > 0) ? groundSrcs[1].url : storeInfo.storeUrl
    defaultGName := (typZadania = "live_search")
        ? ("AI " NazwaDostawcyAI() " Search" (groundSrcs.Length > 0 ? (" (" groundSrcs[1].name ")") : ""))
        : ("AI " NazwaDostawcyAI())

    for item in arr {
        if (!IsObject(item) || !(item is Map) || !item.Has("code")) {
            continue
        }
        kod := NormalizujKod(JsonValStr(item, "code"))
        if !CzyPoprawnyKodKuponu(kod, storeInfo.brandSlug) {
            statAiOdrzucone += 1
            continue
        }
        if (typZadania = "extract" && corpusUpper != "" && !RegExMatch(corpusUpper, "(?<![A-Z0-9])\Q" kod "\E(?![A-Z0-9])")) {
            statAiOdrzucone += 1
            LogujZdarzenie("WARN", "Strażnik AI odrzucił halucynację (brak kodu w źródle): " kod)
            continue
        }

        opis := OczyscTekst(JsonValStr(item, "description"))
        expStr := Trim(JsonValStr(item, "expiry"))
        if (CzyKontekstWygasly(opis) || (expStr != "" && (ParsujDateWaznosci("ważny do " expStr).expired || RegExMatch(StrLower(expStr), "wygas|expired|nieaktywn|zakończon")))) {
            statAiOdrzucone += 1
            continue
        }

        sNameRaw := Trim(JsonValStr(item, "source_name"))
        sName := (sNameRaw != "") ? sNameRaw : defaultGName
        sUrlRaw := Trim(JsonValStr(item, "source_url"))
        sUrl := CzyBezpiecznyPublicznyUrl(sUrlRaw) ? sUrlRaw : defaultGUrl
        dLbl := Trim(JsonValStr(item, "discount_label"))
        reason := OczyscTekst(JsonValStr(item, "reason"))

        minSpend := 0.0
        if (item.Has("min_spend") && !IsObject(item["min_spend"])) {
            msRaw := item["min_spend"]
            if (msRaw is Number) {
                minSpend := msRaw + 0.0
            } else if RegExMatch(String(msRaw), "(\d+(?:[.,]\d{1,2})?)", &mMs) {
                try {
                    minSpend := Number(StrReplace(mMs[1], ",", "."))
                }
            }
        }
        minItems := 1
        if (item.Has("min_items") && !IsObject(item["min_items"])) {
            if (item["min_items"] is Number) {
                minItems := Clamp(Integer(item["min_items"]), 1, 6)
            } else if RegExMatch(String(item["min_items"]), "(\d+)", &mMi) {
                try {
                    minItems := Clamp(Integer(mMi[1]), 1, 6)
                }
            }
        }
        aiConf := 84
        if (item.Has("confidence") && !IsObject(item["confidence"])) {
            if (item["confidence"] is Number) {
                aiConf := Clamp(Integer(item["confidence"]), 40, 99)
            } else if RegExMatch(String(item["confidence"]), "(\d+)", &mCf) {
                try {
                    aiConf := Clamp(Integer(mCf[1]), 40, 99)
                }
            }
        }

        suroweKody.Push({
            code: kod,
            description: (opis != "") ? opis : ("Kod rabatowy " kod " wykryty przez AI dla " storeInfo.domain),
            sourceUrl: sUrl,
            sourceName: sName,
            sourceTier: (typZadania = "live_search" ? "ai_live" : (InStr(StrLower(sName), "oficjal") ? "official" : "ai_extract")),
            extractTier: "ai",
            aiDetected: true,
            aiConfidence: aiConf,
            aiReason: reason,
            aiDiscountLabel: dLbl,
            aiMinSpend: minSpend,
            aiMinSpendCur: (Trim(JsonValStr(item, "min_spend_currency")) != "") ? StrUpper(Trim(JsonValStr(item, "min_spend_currency"))) : "PLN",
            aiMinItems: minItems,
            aiCategory: StrLower(Trim(JsonValStr(item, "category"))),
            aiKeyword: Trim(JsonValStr(item, "search_keyword")),
            aiReqApp: JsonValBool(item, "requires_app"),
            aiReqNews: JsonValBool(item, "requires_newsletter"),
            aiFirstOrd: JsonValBool(item, "first_order"),
            aiNonSale: JsonValBool(item, "non_sale_only"),
            aiExpiry: expStr
        })
        statAiWykryte += 1
        dodano += 1
    }
    return dodano
}

UruchomHarvestCDP(storeInfo) {
    global skanCdpKat, skanCdpPid, skanCdpStartTick, skanZablokowaneUrl
    przeglExe := ZnajdzPrzegladarkeChromium()
    if (przeglExe = "") {
        return false
    }
    cele := []
    seenC := Map()
    AddCel(name, url, tier) {
        uk := NormalizujKluczUrl(url)
        if (uk = "" || seenC.Has(uk) || cele.Length >= 5) {
            return
        }
        seenC[uk] := true
        cele.Push({ name: name, url: url, tier: tier })
    }

    ; 1. Najpierw realnie zablokowane przez Cloudflare/HTTP 403 wartościowe strony z bieżącego skanu
    for bu in skanZablokowaneUrl {
        if RegExMatch(StrLower(bu.url), "pepper\.pl|wethrift\.com|dontpayfull\.com|hotdeals\.com|dobrekupony\.pl|groupon\.pl") {
            AddCel(bu.name " (CDP)", bu.url, "cdp")
        }
    }
    for bu in skanZablokowaneUrl {
        if (bu.tier = "official") {
            AddCel(bu.name " (CDP)", bu.url, "official")
        }
    }

    ; 2. Kluczowe źródła zapasowe
    dom := storeInfo.domain
    gDom := storeInfo.globalDomain
    dash := storeInfo.brandDash
    if (dom != "") {
        if storeInfo.isPolish {
            AddCel("Pepper Kupony (CDP)", "https://www.pepper.pl/kupony/" dom, "cdp")
            AddCel(dom " (Oficjalne CDP)", BudujUrlSklepu(dom, "/kody-rabatowe"), "official")
        }
        AddCel(dom " (Promocje CDP)", BudujUrlSklepu(dom, "/promocje"), "official")
    }
    if (gDom != "") {
        AddCel("Wethrift (CDP)", "https://www.wethrift.com/codes/" gDom, "cdp")
        AddCel("DontPayFull (CDP)", "https://www.dontpayfull.com/at/" gDom, "cdp")
    }
    if (dash != "") {
        AddCel("Rabatio (CDP)", "https://rabatio.com/sklepy/" dash, "cdp")
    }
    if (cele.Length = 0) {
        return false
    }

    skanCdpKat := A_Temp "\PCF_Harvest_" A_TickCount
    try {
        DirCreate(skanCdpKat)
    } catch {
        return false
    }

    jTxt := '{"browser":"' JsonEscape(przeglExe) '","urls":['
    for i, u in cele {
        jTxt .= (i > 1 ? "," : "") '{"name":"' JsonEscape(u.name) '","url":"' JsonEscape(u.url) '","tier":"' JsonEscape(u.tier) '"}'
    }
    jTxt .= "]}"

    try {
        f := FileOpen(skanCdpKat "\harvest_jobs.json", "w", "UTF-8-RAW")
        f.Write(jTxt)
        f.Close()
        fPs := FileOpen(skanCdpKat "\harvest.ps1", "w", "UTF-8")
        fPs.Write(ZbudujSkryptHarvestCDP(skanCdpKat))
        fPs.Close()
        skanCdpPid := 0
        skanCdpStartTick := A_TickCount
        Run('powershell.exe -NoProfile -WindowStyle Hidden -File "' skanCdpKat '\harvest.ps1"', , "Hide", &skanCdpPid)
        return true
    } catch {
        skanCdpKat := ""
        skanCdpPid := 0
        return false
    }
}

ZbudujSkryptHarvestCDP(workDir) {
    ps := ""
    ps .= "$ErrorActionPreference = 'SilentlyContinue'`n"
    ps .= "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12`n"
    ps .= "$WorkDir = '__WORKDIR__'`n"
    ps .= "$Jobs = Get-Content -LiteralPath (Join-Path $WorkDir 'harvest_jobs.json') -Raw -Encoding UTF8 | ConvertFrom-Json`n"
    ps .= "$StopFlag = Join-Path $WorkDir 'stop.flag'`n"
    ps .= "$ProfileDir = Join-Path $WorkDir 'profile'`n"
    ps .= "New-Item -ItemType Directory -Force -Path $ProfileDir | Out-Null`n"
    ps .= "`n"
    ps .= "function Write-Atomic([string]$Path, [string]$Text) {`n"
    ps .= "    $t = $Path + '.tmp'`n"
    ps .= "    [System.IO.File]::WriteAllText($t, $Text, [System.Text.UTF8Encoding]::new($false))`n"
    ps .= "    Move-Item -LiteralPath $t -Destination $Path -Force`n"
    ps .= "}`n"
    ps .= "`n"
    ps .= "$Listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, 0)`n"
    ps .= "$Listener.Start()`n"
    ps .= "$Port = $Listener.LocalEndpoint.Port`n"
    ps .= "$Listener.Stop()`n"
    ps .= "`n"
    ps .= "$q = [char]34`n"
    ps .= "$argParts = @(`n"
    ps .= "    '--remote-debugging-port=' + $Port,`n"
    ps .= "    '--user-data-dir=' + $q + $ProfileDir + $q,`n"
    ps .= "    '--window-size=1280,800',`n"
    ps .= "    '--lang=pl-PL',`n"
    ps .= "    '--no-first-run',`n"
    ps .= "    '--no-default-browser-check',`n"
    ps .= "    '--disable-popup-blocking',`n"
    ps .= "    '--disable-blink-features=AutomationControlled',`n"
    ps .= "    '--headless=new',`n"
    ps .= "    'about:blank'`n"
    ps .= ")`n"
    ps .= "$BrowserProc = Start-Process -FilePath $Jobs.browser -ArgumentList ($argParts -join ' ') -PassThru`n"
    ps .= "`n"
    ps .= "$WsUrl = ''`n"
    ps .= "for ($w = 0; $w -lt 48; $w++) {`n"
    ps .= "    if (Test-Path -LiteralPath $StopFlag) { break }`n"
    ps .= "    Start-Sleep -Milliseconds 220`n"
    ps .= "    try {`n"
    ps .= "        $tabs = Invoke-RestMethod -Uri ('http://127.0.0.1:' + $Port + '/json/list') -TimeoutSec 2`n"
    ps .= "        $pg = $tabs | Where-Object { $_.type -eq 'page' -and $_.webSocketDebuggerUrl } | Select-Object -First 1`n"
    ps .= "        if ($pg) { $WsUrl = $pg.webSocketDebuggerUrl; break }`n"
    ps .= "    } catch {}`n"
    ps .= "}`n"
    ps .= "`n"
    ps .= "$results = New-Object System.Collections.Generic.List[object]`n"
    ps .= "if (-not $WsUrl) {`n"
    ps .= "    Write-Atomic (Join-Path $WorkDir 'harvest_out.json') (@{pages=@()} | ConvertTo-Json -Compress)`n"
    ps .= "    Write-Atomic (Join-Path $WorkDir 'harvest_done.flag') 'ok'`n"
    ps .= "    try { if ($BrowserProc -and -not $BrowserProc.HasExited) { & taskkill.exe /F /T /PID $BrowserProc.Id 2>$null | Out-Null } } catch {}`n"
    ps .= "    exit 0`n"
    ps .= "}`n"
    ps .= "`n"
    ps .= "$Ws = [System.Net.WebSockets.ClientWebSocket]::new()`n"
    ps .= "try {`n"
    ps .= "    $Ws.ConnectAsync([Uri]$WsUrl, [System.Threading.CancellationToken]::None).GetAwaiter().GetResult()`n"
    ps .= "} catch {`n"
    ps .= "    Write-Atomic (Join-Path $WorkDir 'harvest_out.json') (@{pages=@()} | ConvertTo-Json -Compress)`n"
    ps .= "    Write-Atomic (Join-Path $WorkDir 'harvest_done.flag') 'ok'`n"
    ps .= "    try { if ($BrowserProc -and -not $BrowserProc.HasExited) { & taskkill.exe /F /T /PID $BrowserProc.Id 2>$null | Out-Null } } catch {}`n"
    ps .= "    exit 0`n"
    ps .= "}`n"
    ps .= "`n"
    ps .= "$script:CmdId = 0`n"
    ps .= "function Send-CDP([string]$Method, [hashtable]$Params = @{}, [int]$TimeoutMs = 10000) {`n"
    ps .= "    if ($Ws.State -ne [System.Net.WebSockets.WebSocketState]::Open) { return $null }`n"
    ps .= "    $script:CmdId++`n"
    ps .= "    $id = $script:CmdId`n"
    ps .= "    $payload = (@{id=$id; method=$Method; params=$Params} | ConvertTo-Json -Depth 8 -Compress)`n"
    ps .= "    $bytes = [System.Text.Encoding]::UTF8.GetBytes($payload)`n"
    ps .= "    $cts = [System.Threading.CancellationTokenSource]::new($TimeoutMs)`n"
    ps .= "    $sw = [System.Diagnostics.Stopwatch]::StartNew()`n"
    ps .= "    try {`n"
    ps .= "        $Ws.SendAsync([ArraySegment[byte]]::new($bytes), [System.Net.WebSockets.WebSocketMessageType]::Text, $true, $cts.Token).GetAwaiter().GetResult()`n"
    ps .= "        $buf = New-Object byte[] 65536`n"
    ps .= "        while ($sw.ElapsedMilliseconds -lt $TimeoutMs) {`n"
    ps .= "            $ms = New-Object System.IO.MemoryStream`n"
    ps .= "            do {`n"
    ps .= "                $r = $Ws.ReceiveAsync([ArraySegment[byte]]::new($buf), $cts.Token).GetAwaiter().GetResult()`n"
    ps .= "                if ($r.MessageType -eq [System.Net.WebSockets.WebSocketMessageType]::Close) { $ms.Dispose(); return $null }`n"
    ps .= "                if ($r.Count -gt 0) { $ms.Write($buf, 0, $r.Count) }`n"
    ps .= "            } while (-not $r.EndOfMessage)`n"
    ps .= "            $txt = [System.Text.Encoding]::UTF8.GetString($ms.ToArray())`n"
    ps .= "            $ms.Dispose()`n"
    ps .= "            try {`n"
    ps .= "                $obj = $txt | ConvertFrom-Json`n"
    ps .= "                if ($obj.id -eq $id) { return $obj.result }`n"
    ps .= "            } catch {}`n"
    ps .= "        }`n"
    ps .= "    } catch {} finally { $cts.Dispose() }`n"
    ps .= "    return $null`n"
    ps .= "}`n"
    ps .= "`n"
    ps .= "function Eval-JS([string]$Expr) {`n"
    ps .= "    $r = Send-CDP 'Runtime.evaluate' @{ expression = $Expr; returnByValue = $true; awaitPromise = $true }`n"
    ps .= "    if ($r -and $r.result) { return $r.result.value }`n"
    ps .= "    return $null`n"
    ps .= "}`n"
    ps .= "`n"
    ps .= "Send-CDP 'Page.addScriptToEvaluateOnNewDocument' @{ source = 'Object.defineProperty(navigator,`"webdriver`",{get:()=>undefined});window.chrome=window.chrome||{runtime:{}};Object.defineProperty(navigator,`"languages`",{get:()=>[`"pl-PL`",`"pl`",`"en-US`",`"en`"]});' } | Out-Null`n"
    ps .= "$uaStr = ''`n"
    ps .= "try {`n"
    ps .= "    $bVer = Send-CDP 'Browser.getVersion' @{} 4000`n"
    ps .= "    if ($bVer -and $bVer.userAgent) { $uaStr = ([string]$bVer.userAgent) -replace 'HeadlessChrome/', 'Chrome/' }`n"
    ps .= "} catch {}`n"
    ps .= "if ($uaStr) {`n"
    ps .= "    Send-CDP 'Network.setUserAgentOverride' @{ userAgent = $uaStr; acceptLanguage = 'pl-PL,pl;q=0.9,en-US;q=0.8' } | Out-Null`n"
    ps .= "} else {`n"
    ps .= "    Send-CDP 'Network.setUserAgentOverride' @{ userAgent = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/136.0.0.0 Safari/537.36'; acceptLanguage = 'pl-PL,pl;q=0.9,en-US;q=0.8' } | Out-Null`n"
    ps .= "}`n"
    ps .= "`n"
    ps .= "$JsExtractPage = @'`n"
    ps .= "(function(){`n"
    ps .= "  var title = (document.title || `"`").trim();`n"
    ps .= "  var bodyTxt = (document.body ? document.body.innerText : `"`") || `"`";`n"
    ps .= "  var low = (title + `" `" + bodyTxt.slice(0, 1500)).toLowerCase();`n"
    ps .= "  if (/(just a moment|attention required|verify you are human|checking your browser|weryfikujemy czy nie jesteś botem|access denied|403 forbidden)/.test(low)) {`n"
    ps .= "    return `"`";`n"
    ps .= "  }`n"
    ps .= "  var attrs = [];`n"
    ps .= "  var nodes = document.querySelectorAll(`"[data-code],[data-coupon],[data-coupon-code],[data-voucher],[data-voucher-code],[data-clipboard-text],[data-clipboard-code],[data-promo-code],[data-promo],[data-copy-code1],[data-copy-code2],[data-copy-code],[data-offer-code]`");`n"
    ps .= "  for (var n of nodes) {`n"
    ps .= "    var v = (n.getAttribute(`"data-code`") || n.getAttribute(`"data-coupon`") || n.getAttribute(`"data-coupon-code`") || n.getAttribute(`"data-voucher`") || n.getAttribute(`"data-voucher-code`") || n.getAttribute(`"data-clipboard-text`") || n.getAttribute(`"data-clipboard-code`") || n.getAttribute(`"data-promo-code`") || n.getAttribute(`"data-promo`") || n.getAttribute(`"data-copy-code1`") || n.getAttribute(`"data-copy-code2`") || n.getAttribute(`"data-copy-code`") || n.getAttribute(`"data-offer-code`") || `"`").trim();`n"
    ps .= "    if (v && v.length >= 3 && v.length <= 28 && !/^https?:/i.test(v)) {`n"
    ps .= "      var ctx = (n.getAttribute(`"data-title`") || n.getAttribute(`"title`") || (n.parentElement ? n.parentElement.innerText : `"`") || `"`").replace(/\s+/g, `" `").trim().slice(0, 200);`n"
    ps .= "      attrs.push(`"KOD_ATRYBUT: `" + v + `" | `" + ctx);`n"
    ps .= "    }`n"
    ps .= "    if (attrs.length >= 40) break;`n"
    ps .= "  }`n"
    ps .= "  var boxHits = [];`n"
    ps .= "  var bNodes = document.querySelectorAll(`"code, kbd, .coupon-code, .promo-code, .voucher-code`");`n"
    ps .= "  for (var bn of bNodes) {`n"
    ps .= "    var bt = (bn.textContent || `"`").trim();`n"
    ps .= "    if (bt && bt.length >= 3 && bt.length <= 26 && /^[A-Za-z0-9][A-Za-z0-9_-]*$/.test(bt)) {`n"
    ps .= "      var pCtx = (bn.parentElement && bn.parentElement.parentElement ? bn.parentElement.parentElement.innerText : (bn.parentElement ? bn.parentElement.innerText : `"`")).replace(/\s+/g, `" `").trim().slice(0, 180);`n"
    ps .= "      boxHits.push(`"KOD_BOX: `" + bt + `" | `" + pCtx);`n"
    ps .= "    }`n"
    ps .= "    if (boxHits.length >= 35) break;`n"
    ps .= "  }`n"
    ps .= "  var jsonHits = [];`n"
    ps .= "  var scripts = document.querySelectorAll(`"script#__NEXT_DATA__,script[type='application/ld+json'],script`");`n"
    ps .= "  var jRe = /`"(?:couponCode|voucherCode|promoCode|discountCode|coupon_code|promo_code|voucher_code)`"\s*:\s*`"([A-Za-z0-9_*-]{3,28})`"/g;`n"
    ps .= "  var rscRe = /\\`"code\\`"\s*:\s*\\`"([A-Za-z0-9_-]{3,28})\\`"/g;`n"
    ps .= "  var capRe = /`"caption`"\s*:\s*`"([^`"]{10,240})`"/g;`n"
    ps .= "  for (var sc of scripts) {`n"
    ps .= "    var st = sc.textContent || `"`";`n"
    ps .= "    if (!st || st.length > 450000) continue;`n"
    ps .= "    jRe.lastIndex = 0;`n"
    ps .= "    var jm;`n"
    ps .= "    while ((jm = jRe.exec(st)) !== null) {`n"
    ps .= "      var sn = st.slice(Math.max(0, jm.index - 220), Math.min(st.length, jm.index + 260));`n"
    ps .= "      if (/`"(?:isExpired|expired)`"\s*:\s*true|`"(?:isActive|active)`"\s*:\s*false/i.test(sn)) continue;`n"
    ps .= "      jsonHits.push(`"KOD_JSON: `" + jm[1] + `" | `" + sn.replace(/\s+/g, `" `").slice(0, 140));`n"
    ps .= "      if (jsonHits.length >= 35) break;`n"
    ps .= "    }`n"
    ps .= "    if (st.indexOf('\\`"code\\`"') !== -1 && jsonHits.length < 35) {`n"
    ps .= "      rscRe.lastIndex = 0;`n"
    ps .= "      var rm;`n"
    ps .= "      while ((rm = rscRe.exec(st)) !== null) {`n"
    ps .= "        var rsn = st.slice(Math.max(0, rm.index - 240), Math.min(st.length, rm.index + 260));`n"
    ps .= "        if (/\\`"status\\`":\\`"(?:expired|inactive)|\\`"type\\`":\\`"(?:deal|promo|offer)/i.test(rsn)) continue;`n"
    ps .= "        jsonHits.push(`"KOD_JSON: `" + rm[1] + `" | `" + rsn.replace(/\s+/g, `" `").slice(0, 140));`n"
    ps .= "        if (jsonHits.length >= 35) break;`n"
    ps .= "      }`n"
    ps .= "    }`n"
    ps .= "    if (st.indexOf('`"caption`"') !== -1 && jsonHits.length < 35) {`n"
    ps .= "      capRe.lastIndex = 0;`n"
    ps .= "      var cm;`n"
    ps .= "      while ((cm = capRe.exec(st)) !== null) {`n"
    ps .= "        var cp = cm[1];`n"
    ps .= "        var cc = cp.match(/(?:promo|coupon|discount|voucher)\s+code\s+([A-Z0-9][A-Z0-9_-]{3,24})\b/);`n"
    ps .= "        if (cc) jsonHits.push(`"KOD_JSON: `" + cc[1] + `" | `" + cp.slice(0, 140));`n"
    ps .= "        if (jsonHits.length >= 35) break;`n"
    ps .= "      }`n"
    ps .= "    }`n"
    ps .= "    if (jsonHits.length >= 35) break;`n"
    ps .= "  }`n"
    ps .= "  var cutRe = /(wygasłe kupony|wygasły [^\n]{0,30}rabat|archiwalne kupony|przedawnione kupony|nieaktywne kody|które już wygasły|możesz też polubić|expired coupons|expired codes|expired offers|previously featured|recently expired|more stores to save|similar stores|related stores|podobne sklepy|inne sklepy)/i;`n"
    ps .= "  var m = cutRe.exec(bodyTxt);`n"
    ps .= "  if (m && m.index > 350) { bodyTxt = bodyTxt.slice(0, m.index); }`n"
    ps .= "  bodyTxt = bodyTxt.replace(/[ \t]+/g, `" `").replace(/\n{3,}/g, `"\n\n`").trim().slice(0, 8200);`n"
    ps .= "  var out = `"TYTUL: `" + title + `"\n`";`n"
    ps .= "  if (jsonHits.length > 0) out += jsonHits.join(`"\n`") + `"\n`";`n"
    ps .= "  if (attrs.length > 0) out += attrs.join(`"\n`") + `"\n`";`n"
    ps .= "  if (boxHits.length > 0) out += boxHits.join(`"\n`") + `"\n`";`n"
    ps .= "  out += bodyTxt;`n"
    ps .= "  return out;`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "`n"
    ps .= "try {`n"
    ps .= "    foreach ($u in @($Jobs.urls)) {`n"
    ps .= "        if (Test-Path -LiteralPath $StopFlag) { break }`n"
    ps .= "        Send-CDP 'Page.navigate' @{ url = $u.url } 8000 | Out-Null`n"
    ps .= "        $sw = [System.Diagnostics.Stopwatch]::StartNew()`n"
    ps .= "        Start-Sleep -Milliseconds 650`n"
    ps .= "        while ($sw.ElapsedMilliseconds -lt 8500) {`n"
    ps .= "            if (Test-Path -LiteralPath $StopFlag) { break }`n"
    ps .= "            $rs = [string](Eval-JS 'document.readyState')`n"
    ps .= "            $bl = [int](Eval-JS 'document.body?document.body.innerText.trim().length:0')`n"
    ps .= "            $tt = [string](Eval-JS 'document.title||`"`"')`n"
    ps .= "            $isChl = ($tt -match '(?i)(just a moment|attention required|checking your browser|weryfikujemy czy nie jesteś)')`n"
    ps .= "            if ($rs -eq 'complete' -and $bl -gt 220 -and -not $isChl) { Start-Sleep -Milliseconds 450; break }`n"
    ps .= "            Start-Sleep -Milliseconds 350`n"
    ps .= "        }`n"
    ps .= "        $finalUrl = [string](Eval-JS 'location.href||`"`"')`n"
    ps .= "        if (-not $finalUrl) { $finalUrl = [string]$u.url }`n"
    ps .= "        $txt = [string](Eval-JS $JsExtractPage)`n"
    ps .= "        if ($txt -and $txt.Length -ge 160) {`n"
    ps .= "            $results.Add(@{ name = [string]$u.name; url = $finalUrl; tier = [string]$u.tier; text = $txt })`n"
    ps .= "        }`n"
    ps .= "    }`n"
    ps .= "} finally {`n"
    ps .= "    try { $Ws.Dispose() } catch {}`n"
    ps .= "    try {`n"
    ps .= "        if ($BrowserProc -and -not $BrowserProc.HasExited) { & taskkill.exe /F /T /PID $BrowserProc.Id 2>$null | Out-Null }`n"
    ps .= "    } catch {}`n"
    ps .= "    Write-Atomic (Join-Path $WorkDir 'harvest_out.json') (@{ pages = @($results.ToArray()) } | ConvertTo-Json -Depth 5 -Compress)`n"
    ps .= "    Write-Atomic (Join-Path $WorkDir 'harvest_done.flag') 'ok'`n"
    ps .= "}`n"
    ps .= ""
    return StrReplace(ps, "__WORKDIR__", StrReplace(workDir, "'", "''"))
}

RozpocznijWyszukiwanie(customQuery := "") {
    global poleSklep, skanWToku, weryfWToku, skanAnulowany, skanFaza
    global aktualnySklep, listaKodow, suroweKody, wybranyKod, rozwinAltKody
    global statStrony, statDuplikaty, statSurowe, statUnikalne, statAiWykryte, statAiOdrzucone, kodyScroll, animKodyScroll
    global skanKolejka, skanOdkryteUrl, skanAktywne, skanOdkrywacze, skanKorpus, skanAiZadania
    global skanCdpKat, skanCdpPid, skanCdpStartTick, skanCdpUzyte, skanTrybAI, skanSitemapReq, skanZablokowaneUrl, rabatarniaSitemapLoaded
    global skanPrzeszukano, skanLacznie, skanBranSlug
    global optWszystkieStrony, optAiTryb, optAiWeb, aiProvider, aiModel, aiOllamaDostepne, aiOllamaModele, ostatniInterwalAnim

    global ostatniSkanStartTick
    if (skanWToku || weryfWToku) {
        OdtworzDzwiekUI("warn")
        PokazHUD("Trwa już inna operacja", 0xFFFBBF24)
        return
    }
    if (ostatniSkanStartTick > 0 && (A_TickCount - ostatniSkanStartTick < 1500)) {
        PokazHUD("Odczekaj chwilę przed kolejnym wyszukiwaniem", 0xFFFBBF24)
        return
    }
    ostatniSkanStartTick := A_TickCount

    q := Trim((customQuery != "") ? customQuery : poleSklep.Value)
    if (q = "") {
        OdtworzDzwiekUI("warn")
        PokazHUD("Wpisz adres strony lub nazwę sklepu", 0xFFFBBF24)
        try {
            ControlFocus(poleSklep.Hwnd)
        }
        return
    }
    if (customQuery != "") {
        try {
            poleSklep.Value := q
        }
    }

    skanTrybAI := false
    if optAiTryb {
        if CzyAiGotowe() {
            skanTrybAI := true
        } else if (aiOllamaDostepne && aiOllamaModele.Length > 0) {
            aiProvider := "ollama"
            aiModel := aiOllamaModele[1]
            skanTrybAI := true
            LogujZdarzenie("OK", "AI: automatycznie wybrano lokalne Ollama (" aiModel ")")
        } else {
            LogujZdarzenie("SCAN", "Brak klucza API — uruchamiam pełny silnik hybrydowy (portale + RSS + sitemap + CDP; klucz AI jest opcjonalny)")
        }
    }

    aktualnySklep := NormalizujZapytanieSklepu(q)
    DodajOstatniSklep(aktualnySklep.domain != "" ? aktualnySklep.domain : q)

    skanWToku := true
    skanAnulowany := false
    listaKodow := []
    suroweKody := []
    wybranyKod := ""
    rozwinAltKody := Map()
    kodyScroll := 0.0
    animKodyScroll := 0.0
    statStrony := 0
    statDuplikaty := 0
    statSurowe := 0
    statUnikalne := 0
    statAiWykryte := 0
    statAiOdrzucone := 0
    skanPrzeszukano := 0
    skanBranSlug := aktualnySklep.brandSlug

    skanKolejka := []
    skanOdkryteUrl := Map()
    skanAktywne := []
    skanOdkrywacze := []
    skanKorpus := []
    skanAiZadania := []
    skanCdpKat := ""
    skanCdpPid := 0
    skanCdpStartTick := 0
    skanCdpUzyte := false
    skanZablokowaneUrl := []

    for item in ZbudujListePortaliBezposrednich(aktualnySklep) {
        uKey := NormalizujKluczUrl(item.url)
        if (uKey != "" && !skanOdkryteUrl.Has(uKey)) {
            skanKolejka.Push(item)
            skanOdkryteUrl[uKey] := true
        }
    }
    skanLacznie := skanKolejka.Length

    OdtworzDzwiekUI("check")
    if skanTrybAI {
        LogujZdarzenie("SCAN", "✦ Hybryda AI (" NazwaDostawcyAI() " / " aiModel ") rozpoczęła wyszukiwanie dla: " aktualnySklep.domain)
        UstawStatusBazy("✦ Szukam i analizuję aktywne kody dla: " aktualnySklep.domain "...", PobierzPaleteMotywu().accent1)
        if (StrLower(aiProvider) = "gemini" && optAiWeb) {
            reqLive := WyslijZapytanieAiLiveSearch(aktualnySklep)
            if reqLive {
                skanAiZadania.Push({ req: reqLive, typ: "live_search", batchIdx: 0, startTick: A_TickCount, corpusText: "" })
                LogujZdarzenie("SCAN", "✦ AI Gemini uruchomiło wyszukiwanie Google Search na żywo...")
            }
        }
    } else {
        LogujZdarzenie("SCAN", "Skanowanie hybrydowe (portale + RSS + sitemap): " aktualnySklep.domain)
        UstawStatusBazy("Szukam aktywnych kodów rabatowych dla: " aktualnySklep.domain "...", PobierzPaleteMotywu().accent2)
    }

    if optWszystkieStrony {
        skanFaza := "discover"
        rok := A_Year
        if !rabatarniaSitemapLoaded {
            sReq := WyslijAsyncHttp("https://rabatarnia.pl/sitemap.xml", "GET")
            if sReq {
                skanSitemapReq := { req: sReq, startTick: A_TickCount }
            }
        }
        qList := [
            { typ: "bingrss", q: aktualnySklep.brand " kod rabatowy " rok },
            { typ: "bingrss", q: aktualnySklep.domain " kody rabatowe" },
            { typ: "bingrss", q: "site:rabatarnia.pl/sklep " aktualnySklep.brand },
            { typ: "bingrss", q: "site:wskoczpokase.pl " aktualnySklep.brand },
            { typ: "bingrss", q: aktualnySklep.globalDomain " promo code " rok },
            { typ: "ddglite", q: '"' aktualnySklep.brand '" kod rabatowy ' rok }
        ]
        for qi in qList {
            if (qi.typ = "ddglite") {
                req := WyslijAsyncHttp("https://lite.duckduckgo.com/lite/", "POST", "q=" UrlEncodeUTF8(qi.q) "&kl=pl-pl", "https://lite.duckduckgo.com/")
            } else {
                req := WyslijAsyncHttp("https://www.bing.com/search?q=" UrlEncodeUTF8(qi.q) "&format=rss&setlang=pl&cc=PL", "GET")
            }
            if req {
                skanOdkrywacze.Push({ req: req, typ: qi.typ, startTick: A_TickCount })
            }
        }
    } else {
        skanFaza := "crawl"
    }

    if (ostatniInterwalAnim != 7) {
        ostatniInterwalAnim := 7
        SetTimer(AnimTick, 7)
    }
    SetTimer(TikSkanowania, 50)
}

SprawdzAktywneZadaniaAI() {
    global skanAiZadania, aktualnySklep, aiProvider, aiApiKey, aiModel, aiBaseUrl, aiLiveModele
    zmiana := false
    i := skanAiZadania.Length
    while (i >= 1) {
        z := skanAiZadania[i]
        gotowe := false
        try {
            gotowe := z.req.WaitForResponse(0)
        } catch {
            skanAiZadania.RemoveAt(i)
            i -= 1
            continue
        }
        maxWait := (z.typ = "list_models") ? 11000 : 52000
        if (!gotowe && (A_TickCount - z.startTick > maxWait)) {
            try {
                z.req.Abort()
            }
            LogujZdarzenie("WARN", "Przekroczono czas odpowiedzi AI (" z.typ ")")
            skanAiZadania.RemoveAt(i)
            i -= 1
            continue
        }
        if gotowe {
            skanAiZadania.RemoveAt(i)
            try {
                st := z.req.Status
                body := WyciagnijTekstUTF8ZResponse(z.req, (z.typ = "list_models") ? 500000 : 320000)
                if (z.typ = "list_models") {
                    modele := (st = 200) ? ParsujListeModeliAI(aiProvider, body) : []
                    if (modele.Length = 0 && StrLower(aiProvider) = "gemini") {
                        modele := ["gemini-3.5-flash-lite", "gemini-3.6-flash", "gemini-flash-latest"]
                    }
                    nowyModel := ""
                    for mm in modele {
                        if (StrLower(mm) != StrLower(z.failedModel)) {
                            nowyModel := mm
                            break
                        }
                    }
                    if (nowyModel != "") {
                        aiModel := nowyModel
                        ZapiszUstawienia()
                        LogujZdarzenie("OK", "✦ AI auto-przełączono model na: " aiModel " — ponawiam analizę")
                        reqRetry := (z.retryTyp = "live_search")
                            ? WyslijZapytanieAiLiveSearch(aktualnySklep)
                            : WyslijZapytanieAiEkstrakcja(aktualnySklep, z.corpusText)
                        if reqRetry {
                            skanAiZadania.Push({ req: reqRetry, typ: z.retryTyp, batchIdx: z.batchIdx, startTick: A_TickCount, corpusText: z.corpusText, retried: true })
                        }
                    } else {
                        LogujZdarzenie("ERR", "Błąd API AI (HTTP 404): brak dostępnego modelu dla klucza — kliknij ✦ Skonfiguruj AI")
                    }
                } else if (st = 200) {
                    nDod := PrzetworzOdpowiedzAI(body, z.typ, z.corpusText, aktualnySklep)
                    etyk := (z.typ = "live_search") ? "AI Google Search" : ("AI Analiza partii #" z.batchIdx)
                    if (nDod > 0) {
                        LogujZdarzenie("OK", "✦ " etyk ": wykryto " nDod " pewny(ch) kupon(ów)")
                        zmiana := true
                    } else {
                        LogujZdarzenie("SCAN", "✦ " etyk ": brak nowych aktywnych kodów w tej partii")
                    }
                } else {
                    errMsg := WyciagnijBladApiAI(body, 220)
                    bylRetry := (z.HasProp("retried") && z.retried)
                    bylCtxRetry := (z.HasProp("ctxRetried") && z.ctxRetried)
                    bylThinkRetry := (z.HasProp("noThinkRetried") && z.noThinkRetried)
                    errLow := StrLower(errMsg)
                    jestBladKontekstu := (st = 400 && RegExMatch(errLow, "context length|longer than|too long|token limit|num_ctx|maximum context|exceeds.*context|prompt.*too"))
                    jestBladThink := (st = 400 && RegExMatch(errLow, "\bthink\b"))
                    jestBladModelu := (st = 404 || (st = 400 && !jestBladKontekstu && !jestBladThink && RegExMatch(errLow, "model.*(?:not found|does not exist|deprecated|retired|unavailable|no longer|unknown|invalid)|unknown model|invalid model|deprecated|no longer available")))
                    if (jestBladThink && !bylThinkRetry && z.typ = "extract") {
                        LogujZdarzenie("INFO", "Model " aiModel " nie wspiera opcji think=false — ponawiam bez tej flagi...")
                        reqNT := WyslijZapytanieAiEkstrakcja(aktualnySklep, z.corpusText, false)
                        if reqNT {
                            skanAiZadania.Push({ req: reqNT, typ: z.typ, batchIdx: z.batchIdx, startTick: A_TickCount, corpusText: z.corpusText, noThinkRetried: true, ctxRetried: bylCtxRetry })
                        }
                    } else if (jestBladKontekstu && !bylCtxRetry && z.typ = "extract" && StrLen(z.corpusText) > 1800) {
                        newLim := Max(1500, Floor(StrLen(z.corpusText) * 0.45))
                        shrunk := SubStr(z.corpusText, 1, newLim)
                        lastNl := InStr(shrunk, "`n", , -1)
                        if (lastNl > 800) {
                            shrunk := SubStr(shrunk, 1, lastNl - 1)
                        }
                        LogujZdarzenie("WARN", "Prompt partii #" z.batchIdx " przekroczył limit kontekstu " aiModel " — skracam do " StrLen(shrunk) " zn. i ponawiam...")
                        reqSh := WyslijZapytanieAiEkstrakcja(aktualnySklep, shrunk, !bylThinkRetry)
                        if reqSh {
                            skanAiZadania.Push({ req: reqSh, typ: z.typ, batchIdx: z.batchIdx, startTick: A_TickCount, corpusText: shrunk, ctxRetried: true, noThinkRetried: bylThinkRetry })
                        }
                    } else if (jestBladModelu && !bylRetry) {
                        LogujZdarzenie("WARN", "Model AI " aiModel " zwrócił HTTP " st " — automatycznie przełączam na aktywny model...")
                        pLow := StrLower(aiProvider)
                        wybranyJuz := WyciagnijZalecanyModelZBledu(errMsg, aiModel)
                        if (wybranyJuz = "" && aiLiveModele.Has(pLow)) {
                            for mm in aiLiveModele[pLow] {
                                if (StrLower(mm) != StrLower(aiModel)) {
                                    wybranyJuz := mm
                                    break
                                }
                            }
                        }
                        if (wybranyJuz != "") {
                            aiModel := wybranyJuz
                            ZapiszUstawienia()
                            LogujZdarzenie("OK", "✦ AI auto-przełączono model na: " aiModel " — ponawiam analizę")
                            reqRetry := (z.typ = "live_search")
                                ? WyslijZapytanieAiLiveSearch(aktualnySklep)
                                : WyslijZapytanieAiEkstrakcja(aktualnySklep, z.corpusText)
                            if reqRetry {
                                skanAiZadania.Push({ req: reqRetry, typ: z.typ, batchIdx: z.batchIdx, startTick: A_TickCount, corpusText: z.corpusText, retried: true })
                            }
                        } else {
                            reqList := WyslijAsyncListeModeliAI(aiProvider, aiApiKey, aiBaseUrl)
                            if reqList {
                                skanAiZadania.Push({ req: reqList, typ: "list_models", retryTyp: z.typ, failedModel: aiModel, batchIdx: z.batchIdx, startTick: A_TickCount, corpusText: z.corpusText })
                            }
                        }
                    } else if (st = 400 && z.typ = "live_search") {
                        LogujZdarzenie("WARN", "Model " aiModel " nie wspiera Google Search Grounding — kontynuuję analizę pobranych stron")
                    } else {
                        LogujZdarzenie("ERR", "Błąd API AI (HTTP " st ")" (errMsg != "" ? (": " errMsg) : " — sprawdź klucz lub limit zapytań"))
                    }
                }
            } catch as err {
                LogujZdarzenie("ERR", "Błąd odczytu odpowiedzi AI: " err.Message)
            }
        }
        i -= 1
    }
    if zmiana {
        PrzeliczListeKodow()
    }
    return zmiana
}
UruchomAnalizeKorpusuAI() {
    global skanKorpus, skanAiZadania, aktualnySklep, skanFaza, aiProvider
    skanFaza := "ai_analyze"

    if (skanKorpus.Length = 0) {
        if (skanAiZadania.Length > 0) {
            UstawStatusBazy("✦ AI finalizuje wyszukiwanie w sieci dla " aktualnySklep.domain "...", PobierzPaleteMotywu().accent1)
        }
        return
    }

    static tierPrio := Map("official", 4, "cdp", 3, "direct", 2, "search", 1, "portal", 1)
    DocScore(d) {
        base := tierPrio.Has(d.tier) ? tierPrio[d.tier] : 1
        bonus := 0
        if (InStr(d.text, "[JSON_KOD]") || InStr(d.text, "KOD_JSON:")) {
            bonus += 5
        }
        if (InStr(d.text, "[ATTR_KOD]") || InStr(d.text, "KOD_ATRYBUT:")) {
            bonus += 3
        }
        return base * 10 + bonus
    }
    SortujTabliceMalejaco(skanKorpus, (a, b) => (DocScore(a) > DocScore(b)))

    isOllama := (StrLower(Trim(aiProvider)) = "ollama")
    maxBatchChars := isOllama ? 6500 : 24000
    maxPerDocChars := isOllama ? 2200 : 6000
    maxBatches := isOllama ? 3 : 2
    batches := []
    curTxt := ""
    sentDocs := 0
    totalSentChars := 0
    for doc in skanKorpus {
        dTxt := doc.text
        if (StrLen(dTxt) > maxPerDocChars) {
            kept := ""
            for ln in StrSplit(dTxt, "`n") {
                if (InStr(ln, "[JSON_KOD]") || InStr(ln, "[ATTR_KOD]") || InStr(ln, "KOD_") || InStr(ln, "%") || RegExMatch(ln, "i)(?:zł|pln|eur|kod|kupon|rabat|promo|http)")) {
                    if (StrLen(kept) + StrLen(ln) + 1 <= maxPerDocChars) {
                        kept .= ln "`n"
                    }
                }
            }
            dTxt := (StrLen(kept) >= 240) ? RTrim(kept, "`n") : SubStr(dTxt, 1, maxPerDocChars)
        }
        if (StrLen(curTxt) + StrLen(dTxt) + 1 > maxBatchChars && curTxt != "") {
            batches.Push(curTxt)
            totalSentChars += StrLen(curTxt)
            curTxt := ""
            if (batches.Length >= maxBatches) {
                break
            }
        }
        curTxt .= dTxt "`n"
        sentDocs += 1
    }
    if (curTxt != "" && batches.Length < maxBatches) {
        batches.Push(curTxt)
        totalSentChars += StrLen(curTxt)
    }

    for bIdx, bTxt in batches {
        reqAi := WyslijZapytanieAiEkstrakcja(aktualnySklep, bTxt)
        if reqAi {
            skanAiZadania.Push({ req: reqAi, typ: "extract", batchIdx: bIdx, startTick: A_TickCount, corpusText: bTxt })
        }
    }
    LogujZdarzenie("SCAN", "✦ Wysłano " sentDocs "/" skanKorpus.Length " oczyszczonych stron w " batches.Length " partii(ach) (" totalSentChars " zn.) do analizy AI (" NazwaDostawcyAI() ")...")
    UstawStatusBazy("✦ AI analizuje " skanKorpus.Length " pobranych stron pod kątem prawdziwych kuponów...", PobierzPaleteMotywu().accent1)
}

TikSkanowania() {
    global skanWToku, skanAnulowany, skanFaza, skanOdkrywacze, skanKolejka, skanOdkryteUrl
    global skanAktywne, skanKorpus, skanAiZadania, skanCdpKat, skanCdpPid, skanCdpStartTick, skanCdpUzyte
    global skanMaxRownoleglych, skanPrzeszukano, skanLacznie, skanBranSlug
    global aktualnySklep, suroweKody, statStrony, optAiCdpFetch, skanTrybAI, skanSitemapReq, skanZablokowaneUrl, rabatarniaSlugMap, rabatarniaSitemapLoaded

    if (!skanWToku) {
        SetTimer(TikSkanowania, 0)
        return
    }

    if skanAnulowany {
        AnulujWszystkieHttpSkanu()
        ZakonczSkanowanie(true)
        return
    }

    if (skanAiZadania.Length > 0) {
        SprawdzAktywneZadaniaAI()
    }

    if (skanFaza = "discover") {
        static skipHosts := Map(
            "duckduckgo.com",1,"lite.duckduckgo.com",1,"bing.com",1,"google.com",1,"youtube.com",1,
            "facebook.com",1,"instagram.com",1,"tiktok.com",1,"pinterest.com",1,"wikipedia.org",1,"pl.wikipedia.org",1,
            "play.google.com",1,"apps.apple.com",1,"trustpilot.com",1,"linkedin.com",1,"x.com",1,"twitter.com",1,"dw.com",1,"about.x.com",1,"help.x.com",1
        )
        if IsObject(skanSitemapReq) {
            smDone := false
            try {
                smDone := skanSitemapReq.req.WaitForResponse(0)
            } catch {
                skanSitemapReq := 0
            }
            if (!smDone && IsObject(skanSitemapReq) && (A_TickCount - skanSitemapReq.startTick > 7500)) {
                try {
                    skanSitemapReq.req.Abort()
                }
                skanSitemapReq := 0
            }
            if smDone {
                try {
                    if (skanSitemapReq.req.Status = 200) {
                        smXml := WyciagnijTekstUTF8ZResponse(skanSitemapReq.req, 260000)
                        posSm := 1
                        while RegExMatch(smXml, "<loc>https://rabatarnia\.pl/sklep/([^<\s/]+)</loc>", &mSm, posSm) {
                            posSm := mSm.Pos + mSm.Len
                            sl := StrLower(Trim(mSm[1]))
                            rabatarniaSlugMap[sl] := sl
                            slFlat := RegExReplace(sl, "[^a-z0-9]+", "")
                            if (slFlat != "" && !rabatarniaSlugMap.Has(slFlat)) {
                                rabatarniaSlugMap[slFlat] := sl
                            }
                        }
                        rabatarniaSitemapLoaded := (rabatarniaSlugMap.Count > 20)
                        for extraSlug in ZnajdzSlugRabatarnia(aktualnySklep) {
                            uRab := "https://rabatarnia.pl/sklep/" extraSlug
                            ukRab := NormalizujKluczUrl(uRab)
                            if (ukRab != "" && !skanOdkryteUrl.Has(ukRab) && rabatarniaSlugMap.Has(extraSlug)) {
                                skanOdkryteUrl[ukRab] := true
                                skanKolejka.InsertAt(1, { name: "Rabatarnia.pl", url: uRab, tier: "direct" })
                            }
                        }
                    }
                }
                skanSitemapReq := 0
            }
        }
        i := skanOdkrywacze.Length
        while (i >= 1) {
            o := skanOdkrywacze[i]
            gotowe := false
            try {
                gotowe := o.req.WaitForResponse(0)
            } catch {
                skanOdkrywacze.RemoveAt(i)
                i -= 1
                continue
            }
            if (!gotowe && (A_TickCount - o.startTick > 8000)) {
                try {
                    o.req.Abort()
                }
                skanOdkrywacze.RemoveAt(i)
                i -= 1
                continue
            }
            if gotowe {
                try {
                    stCode := o.req.Status
                    if (stCode = 200) {
                        html := WyciagnijTekstUTF8ZResponse(o.req, 260000)
                        pat := (o.typ = "bingrss")
                            ? 'is)<item>.*?<title>(.*?)</title>.*?<link>(https?://[^<\s]+)</link>'
                            : ((o.typ = "ddglite")
                                ? 'is)<a\b(?=[^>]*class\s*=\s*["\x27][^"\x27]*result-link[^"\x27]*["\x27])[^>]*href\s*=\s*["\x27]([^"\x27]+)["\x27]'
                                : 'is)<li[^>]*class\s*=\s*["\x27][^"\x27]*b_algo[^"\x27]*["\x27][^>]*>.*?<h2[^>]*>.*?<a[^>]*href\s*=\s*["\x27](https?://[^"\x27]+)["\x27]')
                        pos := 1
                        dodano := 0
                        while RegExMatch(html, pat, &mu, pos) {
                            pos := mu.Pos + mu.Len
                            if (o.typ = "bingrss") {
                                itemTitle := DekodujEncjeHTML(mu[1])
                                u := DekodujEncjeHTML(Trim(mu[2]))
                                tFlat := RegExReplace(StrLower(itemTitle " " u), "[^a-z0-9]+", "")
                                if (aktualnySklep.brandSlug != "" && !InStr(tFlat, aktualnySklep.brandSlug)) {
                                    continue
                                }
                            } else {
                                rawHref := mu[1]
                                if (InStr(StrLower(rawHref), "bing.com/aclick")) {
                                    continue
                                }
                                u := (o.typ = "ddglite") ? DekodujUrlDDG(rawHref) : DekodujUrlBing(rawHref)
                            }
                            if (SubStr(u, 1, 4) != "http") {
                                continue
                            }
                            h := WyciagnijHostZUrl(u)
                            if (h = "" || skipHosts.Has(h)) {
                                continue
                            }
                            sTier := "search"
                            if (h = aktualnySklep.domain || h = aktualnySklep.globalDomain) {
                                if !RegExMatch(u, "i)(?:kod|kupon|rabat|promocj|voucher|coupon|promo|discount|okazj)") {
                                    continue
                                }
                                sTier := "official"
                            }
                            uKey := NormalizujKluczUrl(u)
                            if (uKey != "" && !skanOdkryteUrl.Has(uKey) && skanKolejka.Length < 44) {
                                skanOdkryteUrl[uKey] := true
                                skanKolejka.Push({ name: (sTier = "official" ? (h " (Oficjalne)") : h), url: u, tier: sTier })
                                dodano += 1
                            }
                            if (dodano >= 8) {
                                break
                            }
                        }
                    } else if (stCode = 429 || stCode = 403) {
                        LogujZdarzenie("WARN", "Wyszukiwarka (" o.typ ") ograniczyła żądanie (HTTP " stCode ") — używam pozostałych źródeł")
                    }
                }
                skanOdkrywacze.RemoveAt(i)
            }
            i -= 1
        }

        if (skanOdkrywacze.Length = 0 && !IsObject(skanSitemapReq)) {
            skanLacznie := skanKolejka.Length
            LogujZdarzenie("SCAN", "Przygotowano " skanLacznie " źródeł do zebrania kontekstu")
            skanFaza := "crawl"
        }
        return
    }

    if (skanFaza = "crawl") {
        while (skanAktywne.Length < skanMaxRownoleglych && skanKolejka.Length > 0) {
            cel := skanKolejka.RemoveAt(1)
            req := WyslijAsyncHttp(cel.url, "GET")
            if req {
                skanAktywne.Push({ req: req, name: cel.name, url: cel.url, tier: (cel.HasProp("tier") ? cel.tier : "portal"), startTick: A_TickCount })
            } else {
                skanPrzeszukano += 1
            }
        }

        zmianaWynikow := false
        ostatniaNazwa := ""
        i := skanAktywne.Length
        while (i >= 1) {
            a := skanAktywne[i]
            gotowe := false
            try {
                gotowe := a.req.WaitForResponse(0)
            } catch {
                skanAktywne.RemoveAt(i)
                skanPrzeszukano += 1
                aktualnySklep.httpFail += 1
                i -= 1
                continue
            }
            if (!gotowe && (A_TickCount - a.startTick > 13000)) {
                try {
                    a.req.Abort()
                }
                skanAktywne.RemoveAt(i)
                skanPrzeszukano += 1
                aktualnySklep.httpFail += 1
                i -= 1
                continue
            }
            if gotowe {
                skanAktywne.RemoveAt(i)
                skanPrzeszukano += 1
                ostatniaNazwa := a.name
                try {
                    stCode := a.req.Status
                    if (stCode = 200) {
                        aktualnySklep.httpOk += 1
                        finalUrl := a.url
                        try {
                            fu := Trim(String(a.req.Option[1]))
                            if (SubStr(StrLower(fu), 1, 4) = "http") {
                                finalUrl := fu
                            }
                        }
                        if !CzyBezpiecznyPublicznyUrl(finalUrl) {
                            aktualnySklep.httpBlocked += 1
                            i -= 1
                            continue
                        }
                        html := WyciagnijTekstUTF8ZResponse(a.req, 1600000)
                        if CzyStronaBlokadyBotow(html) {
                            aktualnySklep.httpBlocked += 1
                            skanZablokowaneUrl.Push({ name: a.name, url: finalUrl, tier: a.tier })
                        } else {
                            wyciagniete := WyciagnijKodyZHtml(html, finalUrl, a.name, skanBranSlug, aktualnySklep, a.tier)
                            if (wyciagniete.Length > 0) {
                                for item in wyciagniete {
                                    suroweKody.Push(item)
                                }
                                LogujZdarzenie("OK", a.name ": znaleziono " wyciagniete.Length " aktywny(ch) kod(ów)")
                                zmianaWynikow := true
                            }
                            if skanTrybAI {
                                ctx := PrzygotujKontekstDlaAI(html, finalUrl, a.name, skanBranSlug, aktualnySklep, a.tier)
                                if (ctx != "") {
                                    skanKorpus.Push({ name: a.name, url: finalUrl, tier: a.tier, text: ctx })
                                }
                            }
                        }
                    } else if (stCode = 403 || stCode = 429 || stCode = 503) {
                        aktualnySklep.httpBlocked += 1
                        skanZablokowaneUrl.Push({ name: a.name, url: a.url, tier: a.tier })
                    } else {
                        aktualnySklep.httpFail += 1
                    }
                } catch {
                    aktualnySklep.httpFail += 1
                }
            }
            i -= 1
        }

        statStrony := skanPrzeszukano
        if (ostatniaNazwa != "") {
            UstawStatusBazy((skanTrybAI ? "✦ Skanowanie + AI (" : "Skanowanie stron (") skanPrzeszukano "/" skanLacznie "): " ostatniaNazwa "...", PobierzPaleteMotywu().accent2)
        }
        if zmianaWynikow {
            PrzeliczListeKodow()
        }

        if (skanKolejka.Length = 0 && skanAktywne.Length = 0) {
            if (optAiCdpFetch && !skanCdpUzyte && (suroweKody.Length < 3 || (skanTrybAI && skanKorpus.Length < 3))) {
                skanCdpUzyte := true
                if UruchomHarvestCDP(aktualnySklep) {
                    skanFaza := "cdp_harvest"
                    LogujZdarzenie("SCAN", "Przeglądarka CDP pobiera strony chronione przez Cloudflare / JS...")
                    UstawStatusBazy("Przeglądarka CDP sprawdza strony chronione (Cloudflare/JS)...", PobierzPaleteMotywu().accent1)
                    return
                }
            }
            if skanTrybAI {
                UruchomAnalizeKorpusuAI()
                if (skanAiZadania.Length = 0) {
                    ZakonczSkanowanie(false)
                }
            } else {
                ZakonczSkanowanie(false)
            }
        }
        return
    }

    if (skanFaza = "cdp_harvest") {
        doneFile := (skanCdpKat != "") ? (skanCdpKat "\harvest_done.flag") : ""
        koniecCdp := (doneFile != "" && FileExist(doneFile))
            || (skanCdpPid && !ProcessExist(skanCdpPid))
            || (A_TickCount - skanCdpStartTick > 36000)

        if koniecCdp {
            outFile := (skanCdpKat != "") ? (skanCdpKat "\harvest_out.json") : ""
            if (outFile != "" && FileExist(outFile)) {
                try {
                    hTxt := FileRead(outFile, "UTF-8")
                    hObj := JsonParse(hTxt)
                    if (IsObject(hObj) && (hObj is Map) && hObj.Has("pages") && (hObj["pages"] is Array)) {
                        dodCdp := 0
                        for pg in hObj["pages"] {
                            if (IsObject(pg) && (pg is Map) && pg.Has("text") && StrLen(String(pg["text"])) >= 150) {
                                pName := pg.Has("name") ? String(pg["name"]) : "CDP"
                                pUrl := pg.Has("url") ? String(pg["url"]) : ""
                                pTier := pg.Has("tier") ? String(pg["tier"]) : "cdp"
                                pText := String(pg["text"])
                                if (pTier != "official" && !CzyStronaPasujeDoSklepu("<title>" SubStr(pText, 1, 300) "</title>", pUrl, aktualnySklep, pTier)) {
                                    continue
                                }
                                cdpExtracted := WyciagnijKodyZHtml(pText, pUrl, pName, skanBranSlug, aktualnySklep, pTier)
                                if (cdpExtracted.Length > 0) {
                                    for item in cdpExtracted {
                                        suroweKody.Push(item)
                                    }
                                    LogujZdarzenie("OK", pName ": znaleziono " cdpExtracted.Length " kod(ów)")
                                }
                                if skanTrybAI {
                                    blk := "=== ZRODLO: " pName " | URL: " pUrl " | TYP: " pTier " ===`n" pText "`n"
                                    skanKorpus.Push({ name: pName, url: pUrl, tier: pTier, text: blk })
                                }
                                dodCdp += 1
                                statStrony += 1
                            }
                        }
                        if (dodCdp > 0) {
                            LogujZdarzenie("OK", "✦ Przeglądarka CDP dostarczyła " dodCdp " wyrenderowanych stron dla AI")
                        }
                    }
                }
            }
            katTmp := skanCdpKat
            skanCdpKat := "", skanCdpPid := 0
            if (katTmp != "" && DirExist(katTmp)) {
                SetTimer(() => UsunFolderWeryfikacji(katTmp), -800)
            }
            PrzeliczListeKodow()
            if skanTrybAI {
                UruchomAnalizeKorpusuAI()
                if (skanAiZadania.Length = 0) {
                    ZakonczSkanowanie(false)
                }
            } else {
                ZakonczSkanowanie(false)
            }
        }
        return
    }

    if (skanFaza = "ai_analyze") {
        if (skanAiZadania.Length = 0) {
            ZakonczSkanowanie(false)
        }
    }
}

AnulujWszystkieHttpSkanu() {
    global skanOdkrywacze, skanAktywne, skanKolejka, skanAiZadania, skanCdpKat, skanCdpPid, skanSitemapReq
    if IsObject(skanSitemapReq) {
        try {
            skanSitemapReq.req.Abort()
        }
        skanSitemapReq := 0
    }
    for o in skanOdkrywacze {
        try {
            o.req.Abort()
        }
    }
    for a in skanAktywne {
        try {
            a.req.Abort()
        }
    }
    for z in skanAiZadania {
        try {
            z.req.Abort()
        }
    }
    if (skanCdpKat != "" && DirExist(skanCdpKat)) {
        try {
            FileAppend("stop", skanCdpKat "\stop.flag", "UTF-8")
        }
    }
    if (skanCdpPid && ProcessExist(skanCdpPid)) {
        try {
            ProcessClose(skanCdpPid)
        }
    }
    skanOdkrywacze := []
    skanAktywne := []
    skanKolejka := []
    skanAiZadania := []
    skanCdpPid := 0
}
PrzeliczListeKodow() {
    global suroweKody, listaKodow, skanBranSlug, optLaczDuplikaty, statDuplikaty, statSurowe, statUnikalne
    stareStatusy := Map()
    for c in listaKodow {
        if (c.status != "unverified")
            stareStatusy[c.code] := { status: c.status, msg: c.verifyMessage, sav: c.verifySavings, steps: c.verifyStepsDone }
    }
    wyn := optLaczDuplikaty
        ? PolaczDuplikatyKodow(suroweKody, skanBranSlug)
        : FormatujSuroweKody(suroweKody, skanBranSlug)
    listaKodow := wyn.coupons
    for c in listaKodow {
        if stareStatusy.Has(c.code) {
            st := stareStatusy[c.code]
            c.status := st.status
            c.verifyMessage := st.msg
            c.verifySavings := st.sav
            c.verifyStepsDone := st.steps
        }
    }
    statSurowe := wyn.stats.rawFound
    statUnikalne := wyn.stats.uniqueFound
    statDuplikaty := wyn.stats.duplicatesMerged
    OdswiezMenuTray()
}

ZakonczSkanowanie(przerwano := false) {
    global skanWToku, skanFaza, listaKodow, statStrony, statDuplikaty, statSurowe, statUnikalne, wybranyKod, skanTrybAI, statAiOdrzucone
    SetTimer(TikSkanowania, 0)
    skanWToku := false
    skanFaza := "idle"
    PrzeliczListeKodow()

    if (wybranyKod = "" && listaKodow.Length > 0)
        wybranyKod := listaKodow[1].code

    pal := PobierzPaleteMotywu()
    if przerwano {
        LogujZdarzenie("WARN", "Zatrzymano skanowanie (przeszukano " statStrony " stron, kodów: " listaKodow.Length ")")
        UstawStatusBazy("Zatrzymano skanowanie • Znaleziono: " listaKodow.Length, 0xFFFBBF24)
        return
    }
    if (statDuplikaty > 0)
        LogujZdarzenie("MERGE", "Połączono " statDuplikaty " duplikatów z wielu stron — wybrano najlepsze opisy i połączono warunki.")
    if skanTrybAI {
        LogujZdarzenie("OK", "✦ Hybryda AI zakończyła analizę (" statStrony " stron): " statUnikalne " pewnych kodów" (statAiOdrzucone > 0 ? (", odrzucono " statAiOdrzucone " śmieci/wygasłych") : "") ".")
    } else {
        LogujZdarzenie("OK", "Zakończono skanowanie " statStrony " stron: " statUnikalne " unikalnych kodów (surowych: " statSurowe ").")
    }

    if (listaKodow.Length > 0) {
        OdtworzDzwiekUI("on")
        UstawStatusBazy("Znaleziono " listaKodow.Length " unikalnych kodów (połączono " statDuplikaty " duplikatów z " statStrony " stron)", pal.autoAccent)
        PokazHUD("Znaleziono " listaKodow.Length " kodów rabatowych", pal.autoAccent)
    } else {
        OdtworzDzwiekUI("warn")
        UstawStatusBazy("Nie znaleziono publicznych kodów dla tej strony — spróbuj inną nazwę lub domenę", 0xFFFBBF24)
        PokazHUD("Nie znaleziono kodów dla tej strony", 0xFFFBBF24)
    }
}

ZatrzymajZadania() {
    global skanWToku, skanAnulowany, weryfWToku, weryfAnulowana, weryfKat
    if skanWToku {
        skanAnulowany := true
        LogujZdarzenie("WARN", "Zatrzymywanie skanowania...")
        PokazHUD("Zatrzymano skanowanie", 0xFFFBBF24)
    }
    if weryfWToku {
        weryfAnulowana := true
        if (weryfKat != "" && DirExist(weryfKat)) {
            try FileAppend("stop", weryfKat "\stop.flag", "UTF-8")
        }
        LogujZdarzenie("WARN", "Zatrzymywanie weryfikacji kodów...")
        PokazHUD("Zatrzymywanie weryfikacji...", 0xFFFBBF24)
    }
}

; ============================================================
; WERYFIKATOR KODÓW W PRAWDZIWEJ PRZEGLĄDARCE (EDGE / CHROME CDP)
; ============================================================
ZnajdzPrzegladarkeChromium() {
    localApp := EnvGet("LOCALAPPDATA")
    pf := EnvGet("PROGRAMFILES")
    pf86 := EnvGet("PROGRAMFILES(X86)")
    kandydaci := [
        pf86 "\Microsoft\Edge\Application\msedge.exe",
        pf "\Microsoft\Edge\Application\msedge.exe",
        pf "\Google\Chrome\Application\chrome.exe",
        pf86 "\Google\Chrome\Application\chrome.exe",
        localApp "\Google\Chrome\Application\chrome.exe",
        pf "\BraveSoftware\Brave-Browser\Application\brave.exe",
        localApp "\BraveSoftware\Brave-Browser\Application\brave.exe"
    ]
    for p in kandydaci {
        if (p != "" && FileExist(p))
            return p
    }
    for proc in ["msedge.exe", "chrome.exe", "brave.exe"] {
        for root in ["HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\", "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\"] {
            try {
                rp := Trim(RegRead(root . proc, ""), '" ')
                if (rp != "" && FileExist(rp))
                    return rp
            }
        }
    }
    return ""
}

JsonEscape(s) {
    return JsonEscapeAscii(s)
}

RozpocznijWeryfikacje(kodyDoSprawdzenia) {
    global skanWToku, weryfWToku, weryfAnulowana, aktualnySklep, listaKodow, optWidocznaPrzegl, optAiTryb, optAiCdp, aiProvider, aiApiKey, aiModel, aiBaseUrl
    global weryfKat, weryfPid, weryfStatusTekst, weryfKrokTekst, weryfOdczytaneWyniki
    global weryfOstatniPodgladRozm, weryfOstatniPodgladCzas, weryfOstatniStateTekst
    global weryfBiezacyKod, weryfBiezacyIdx, weryfLacznie, wybranyKod, ostatniInterwalAnim

    if (skanWToku || weryfWToku) {
        OdtworzDzwiekUI("warn")
        PokazHUD("Trwa już inna operacja", 0xFFFBBF24)
        return
    }
    if (!IsObject(aktualnySklep) || kodyDoSprawdzenia.Length = 0)
        return

    przeglExe := ZnajdzPrzegladarkeChromium()
    if (przeglExe = "") {
        OdtworzDzwiekUI("warn")
        LogujZdarzenie("ERR", "Nie znaleziono przeglądarki Edge / Chrome / Brave do weryfikacji kodów!")
        PokazHUD("Brak przeglądarki Edge / Chrome", 0xFFF43F5E)
        return
    }

    cele := []
    seen := Map()
    for kod in kodyDoSprawdzenia {
        kU := StrUpper(kod)
        if seen.Has(kU)
            continue
        for c in listaKodow {
            if (c.code = kU) {
                seen[kU] := true
                cele.Push(c)
                break
            }
        }
    }
    if (cele.Length = 0)
        return

    weryfKat := A_Temp "\PCF_Verify_" A_TickCount
    try DirCreate(weryfKat)

    aiWeryfAktywne := (optAiTryb && optAiCdp && CzyAiGotowe())
    aiUrlEff := (Trim(aiBaseUrl) != "") ? Trim(aiBaseUrl) : PobierzDomyslnyUrlAI(aiProvider)
    jsonJobs := '{"store_url":"' JsonEscape(aktualnySklep.storeUrl) '","browser":"' JsonEscape(przeglExe) '","visible":' (optWidocznaPrzegl ? "true" : "false") ',"ai":{"enabled":' (aiWeryfAktywne ? "true" : "false") ',"provider":"' JsonEscape(aiProvider) '","api_key":"' JsonEscape(aiApiKey) '","model":"' JsonEscape(aiModel) '","base_url":"' JsonEscape(aiUrlEff) '"},"coupons":['
    for i, c in cele {
        req := c.requirements
        jsonJobs .= (i > 1 ? "," : "")
        uSup := (c.HasProp("userSupplied") && c.userSupplied)
        jsonJobs .= '{"idx":' i ',"code":"' JsonEscape(c.code) '","category":"' JsonEscape(req.category) '","keyword":"' JsonEscape(req.searchKeyword) '","min_items":' req.minItems ',"min_spend":' Format("{:.2f}", req.minSpend) ',"min_spend_cur":"' JsonEscape(req.minSpendCurrency) '","requires_app":' (req.requiresApp ? "true" : "false") ',"requires_newsletter":' (req.requiresNewsletter ? "true" : "false") ',"single_use":' (req.singleUse ? "true" : "false") ',"first_order":' (req.firstOrder ? "true" : "false") ',"non_sale_only":' (req.nonSaleOnly ? "true" : "false") ',"member_only":' (req.memberOnly ? "true" : "false") ',"payment_method":"' JsonEscape(req.paymentMethod) '","free_shipping":' (req.freeShipping ? "true" : "false") ',"exclude_note":"' JsonEscape(req.excludeNote) '","user_supplied":' (uSup ? "true" : "false") '}'
    }
    jsonJobs .= "]}"

    try {
        f := FileOpen(weryfKat "\jobs.json", "w", "UTF-8-RAW")
        f.Write(jsonJobs)
        f.Close()
    } catch as err {
        LogujZdarzenie("ERR", "Błąd tworzenia zadania weryfikacji: " err.Message)
        return
    }

    psKod := ZbudujSkryptWeryfikacjiPS(weryfKat)
    try {
        fPs := FileOpen(weryfKat "\worker.ps1", "w", "UTF-8")
        fPs.Write(psKod)
        fPs.Close()
    } catch as err {
        try FileDelete(weryfKat "\jobs.json")
        LogujZdarzenie("ERR", "Błąd zapisu silnika weryfikacji: " err.Message)
        return
    }

    weryfWToku := true
    weryfAnulowana := false
    weryfOdczytaneWyniki := Map()
    weryfOstatniPodgladRozm := 0
    weryfOstatniPodgladCzas := ""
    weryfOstatniStateTekst := ""
    weryfBiezacyKod := cele[1].code
    wybranyKod := cele[1].code
    weryfBiezacyIdx := 1
    weryfLacznie := cele.Length
    weryfStatusTekst := "1/" cele.Length
    weryfKrokTekst := "Uruchamianie przeglądarki..."
    cele[1].status := "verifying"

    OdtworzDzwiekUI("check")
    LogujZdarzenie("VERIFY", "Uruchamiam przeglądarkę (" (optWidocznaPrzegl ? "widoczną" : "w tle") ") dla " cele.Length " kodu(ów) w " aktualnySklep.domain)
    UstawStatusBazy("Weryfikowanie " cele.Length " kodu(ów) w koszyku " aktualnySklep.domain "...", PobierzPaleteMotywu().accent1)

    weryfPid := 0
    try {
        Run('powershell.exe -NoProfile -WindowStyle Hidden -File "' weryfKat '\worker.ps1"', , "Hide", &weryfPid)
    } catch as err {
        weryfWToku := false
        cele[1].status := "unverified"
        try FileDelete(weryfKat "\jobs.json")
        LogujZdarzenie("ERR", "Nie udało się uruchomić weryfikatora: " err.Message)
        return
    }

    if (ostatniInterwalAnim != 7) {
        ostatniInterwalAnim := 7
        SetTimer(AnimTick, 7)
    }
    SetTimer(TikWeryfikacji, 150)
}

ZbudujSkryptWeryfikacjiPS(workDir) {
    ps := ""
    ps .= "$ErrorActionPreference = 'SilentlyContinue'`n"
    ps .= "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12`n"
    ps .= "$WorkDir = '__WORKDIR__'`n"
    ps .= "$JobsPath = Join-Path $WorkDir 'jobs.json'`n"
    ps .= "try { $Jobs = Get-Content -LiteralPath $JobsPath -Raw -Encoding UTF8 | ConvertFrom-Json } finally { try { Remove-Item -LiteralPath $JobsPath -Force -ErrorAction SilentlyContinue } catch {} }`n"
    ps .= "$StopFlag = Join-Path $WorkDir 'stop.flag'`n"
    ps .= "$ProfileDir = Join-Path $WorkDir 'profile'`n"
    ps .= "New-Item -ItemType Directory -Force -Path $ProfileDir | Out-Null`n"
    ps .= "`n"
    ps .= "function Write-Atomic([string]$Path, [string]$Text) {`n"
    ps .= "    $t = $Path + '.tmp'`n"
    ps .= "    [System.IO.File]::WriteAllText($t, $Text, [System.Text.UTF8Encoding]::new($false))`n"
    ps .= "    Move-Item -LiteralPath $t -Destination $Path -Force`n"
    ps .= "}`n"
    ps .= "`n"
    ps .= "function Set-Step([string]$Code, [int]$Idx, [int]$Total, [string]$Msg) {`n"
    ps .= "    Write-Atomic (Join-Path $WorkDir 'state.json') (@{code=$Code;idx=$Idx;total=$Total;step=$Msg} | ConvertTo-Json -Compress)`n"
    ps .= "}`n"
    ps .= "`n"
    ps .= "function Save-Res([int]$Idx, [string]$Code, [string]$Status, [string]$Msg, [string]$Sav, [string[]]$Steps) {`n"
    ps .= "    Write-Atomic (Join-Path $WorkDir ('res_' + $Idx + '.json')) (@{code=$Code;status=$Status;message=$Msg;savings=$Sav;steps=@($Steps)} | ConvertTo-Json -Compress)`n"
    ps .= "}`n"
    ps .= "`n"
    ps .= "function Invoke-AiJson([string]$SysPrompt, [string]$UserPrompt) {`n"
    ps .= "    if (-not $Jobs.ai -or -not $Jobs.ai.enabled) { return $null }`n"
    ps .= "    $prov = ([string]$Jobs.ai.provider).ToLower()`n"
    ps .= "    $key = [string]$Jobs.ai.api_key`n"
    ps .= "    $model = [string]$Jobs.ai.model`n"
    ps .= "    $baseUrl = [string]$Jobs.ai.base_url`n"
    ps .= "    if ($baseUrl -and $baseUrl -notmatch '^https://' -and -not ($prov -eq 'ollama' -and $baseUrl -match '^http://(127\.0\.0\.1|localhost|\[::1\])(:\d+)?(/|$)')) { return $null }`n"
    ps .= "    if ($prov -ne 'ollama' -and -not $key) { return $null }`n"
    ps .= "    try {`n"
    ps .= "        $rawText = ''`n"
    ps .= "        if ($prov -eq 'gemini') {`n"
    ps .= "            $ep = if ($baseUrl) { $baseUrl.TrimEnd('/') } else { 'https://generativelanguage.googleapis.com/v1beta' }`n"
    ps .= "            $url = $ep + '/models/' + [Uri]::EscapeDataString($model) + ':generateContent?key=' + [Uri]::EscapeDataString($key)`n"
    ps .= "            $bodyObj = @{`n"
    ps .= "                systemInstruction = @{ parts = @(@{ text = $SysPrompt }) }`n"
    ps .= "                contents = @(@{ role = 'user'; parts = @(@{ text = $UserPrompt }) })`n"
    ps .= "                generationConfig = @{ temperature = 0.05; maxOutputTokens = 1024; responseMimeType = 'application/json' }`n"
    ps .= "            }`n"
    ps .= "            $jsonBytes = [System.Text.Encoding]::UTF8.GetBytes(($bodyObj | ConvertTo-Json -Depth 10 -Compress))`n"
    ps .= "            $resp = $null`n"
    ps .= "            try {`n"
    ps .= "                $resp = Invoke-RestMethod -Uri $url -Method Post -Headers @{ 'Cache-Control' = 'no-store' } -ContentType 'application/json; charset=utf-8' -Body $jsonBytes -TimeoutSec 25`n"
    ps .= "            } catch {`n"
    ps .= "                $sc = 0`n"
    ps .= "                try { $sc = [int]$_.Exception.Response.StatusCode } catch {}`n"
    ps .= "                if ($sc -eq 404) {`n"
    ps .= "                    try {`n"
    ps .= "                        $mList = Invoke-RestMethod -Uri ($ep + '/models?pageSize=100&key=' + [Uri]::EscapeDataString($key)) -TimeoutSec 10`n"
    ps .= "                        $cands = @()`n"
    ps .= "                        foreach ($mo in @($mList.models)) {`n"
    ps .= "                            $id = ([string]$mo.name) -replace '^models/', ''`n"
    ps .= "                            $mth = @($mo.supportedGenerationMethods)`n"
    ps .= "                            if ($id -and ($id -ne $model) -and ($mth -contains 'generateContent') -and ($id -match '^gemini') -and ($id -notmatch '(?i)(^gemini-(1\.|2\.0|2\.5)|preview|exp|beta|thinking|embedding|imagen|veo|tts|image|audio|aqa|robotics|computer-use|learnlm|deep-research|nano-banana|lyria|vision)')) {`n"
    ps .= "                                $cands += $id`n"
    ps .= "                            }`n"
    ps .= "                        }`n"
    ps .= "                        $scored = foreach ($cid in $cands) {`n"
    ps .= "                            $cSc = 0`n"
    ps .= "                            if ($cid -match 'gemini-(\d+)(?:\.(\d+))?') { $cSc += ([int]$Matches[1]) * 100 + $(if ($Matches[2]) { [int]$Matches[2] * 10 } else { 0 }) }`n"
    ps .= "                            if ($cid -eq 'gemini-3.5-flash-lite') { $cSc += 65 } elseif ($cid -eq 'gemini-3.6-flash') { $cSc += 55 }`n"
    ps .= "                            if ($cid -match '(?i)flash-lite') { $cSc += 40 } elseif ($cid -match '(?i)flash') { $cSc += 30 }`n"
    ps .= "                            [PSCustomObject]@{ id = $cid; sc = $cSc }`n"
    ps .= "                        }`n"
    ps .= "                        $pickObj = $scored | Sort-Object sc -Descending | Select-Object -First 1`n"
    ps .= "                        $pick = if ($pickObj) { [string]$pickObj.id } else { '' }`n"
    ps .= "                        if ($pick) {`n"
    ps .= "                            $Jobs.ai.model = $pick`n"
    ps .= "                            $url2 = $ep + '/models/' + [Uri]::EscapeDataString($pick) + ':generateContent?key=' + [Uri]::EscapeDataString($key)`n"
    ps .= "                            $resp = Invoke-RestMethod -Uri $url2 -Method Post -Headers @{ 'Cache-Control' = 'no-store' } -ContentType 'application/json; charset=utf-8' -Body $jsonBytes -TimeoutSec 25`n"
    ps .= "                        }`n"
    ps .= "                    } catch {}`n"
    ps .= "                }`n"
    ps .= "            }`n"
    ps .= "            if ($resp -and $resp.candidates -and $resp.candidates.Count -gt 0 -and $resp.candidates[0].content -and $resp.candidates[0].content.parts) {`n"
    ps .= "                foreach ($pt in $resp.candidates[0].content.parts) {`n"
    ps .= "                    if ($pt.text -and -not $pt.thought) { $rawText += [string]$pt.text }`n"
    ps .= "                }`n"
    ps .= "            }`n"
    ps .= "        } elseif ($prov -eq 'ollama') {`n"
    ps .= "            $ep = if ($baseUrl) { $baseUrl.TrimEnd('/') } else { 'http://127.0.0.1:11434' }`n"
    ps .= "            $ep = $ep -replace '(?i)/api/(?:chat|tags)$', ''`n"
    ps .= "            $url = $ep + '/api/chat'`n"
    ps .= "            $bodyObj = @{`n"
    ps .= "                model = $model`n"
    ps .= "                stream = $false`n"
    ps .= "                think = $false`n"
    ps .= "                format = 'json'`n"
    ps .= "                options = @{ temperature = 0.05; num_predict = 1024; num_ctx = 8192 }`n"
    ps .= "                messages = @(`n"
    ps .= "                    @{ role = 'system'; content = $SysPrompt },`n"
    ps .= "                    @{ role = 'user'; content = $UserPrompt }`n"
    ps .= "                )`n"
    ps .= "            }`n"
    ps .= "            $jsonBytes = [System.Text.Encoding]::UTF8.GetBytes(($bodyObj | ConvertTo-Json -Depth 8 -Compress))`n"
    ps .= "            try {`n"
    ps .= "                $resp = Invoke-RestMethod -Uri $url -Method Post -Headers @{ 'Cache-Control' = 'no-store' } -ContentType 'application/json; charset=utf-8' -Body $jsonBytes -TimeoutSec 45`n"
    ps .= "            } catch {`n"
    ps .= "                $bodyObj.Remove('think')`n"
    ps .= "                $jsonBytes = [System.Text.Encoding]::UTF8.GetBytes(($bodyObj | ConvertTo-Json -Depth 8 -Compress))`n"
    ps .= "                $resp = Invoke-RestMethod -Uri $url -Method Post -Headers @{ 'Cache-Control' = 'no-store' } -ContentType 'application/json; charset=utf-8' -Body $jsonBytes -TimeoutSec 45`n"
    ps .= "            }`n"
    ps .= "            if ($resp -and $resp.message) { $rawText = [string]$resp.message.content; if (-not $rawText -and $resp.message.thinking -and ([string]$resp.message.thinking) -match '\{.*coupons') { $rawText = [string]$resp.message.thinking } }`n"
    ps .= "        } else {`n"
    ps .= "            $url = $baseUrl`n"
    ps .= "            if (-not $url) {`n"
    ps .= "                if ($prov -eq 'groq') { $url = 'https://api.groq.com/openai/v1/chat/completions' }`n"
    ps .= "                elseif ($prov -eq 'openrouter') { $url = 'https://openrouter.ai/api/v1/chat/completions' }`n"
    ps .= "                else { $url = 'https://api.openai.com/v1/chat/completions' }`n"
    ps .= "            }`n"
    ps .= "            $hdrs = @{ 'Authorization' = ('Bearer ' + $key); 'Cache-Control' = 'no-store' }`n"
    ps .= "            if ($prov -eq 'openrouter') { $hdrs['HTTP-Referer'] = 'https://promocodesfinder.local'; $hdrs['X-Title'] = 'Promo Codes Finder' }`n"
    ps .= "            $bodyObj = @{`n"
    ps .= "                model = $model`n"
    ps .= "                temperature = 0.05`n"
    ps .= "                max_tokens = 1024`n"
    ps .= "                messages = @(`n"
    ps .= "                    @{ role = 'system'; content = $SysPrompt },`n"
    ps .= "                    @{ role = 'user'; content = $UserPrompt }`n"
    ps .= "                )`n"
    ps .= "            }`n"
    ps .= "            if ($prov -eq 'openai' -or $prov -eq 'groq') { $bodyObj['response_format'] = @{ type = 'json_object' } }`n"
    ps .= "            $jsonBytes = [System.Text.Encoding]::UTF8.GetBytes(($bodyObj | ConvertTo-Json -Depth 8 -Compress))`n"
    ps .= "            $resp = Invoke-RestMethod -Uri $url -Method Post -Headers $hdrs -ContentType 'application/json; charset=utf-8' -Body $jsonBytes -TimeoutSec 25`n"
    ps .= "            if ($resp -and $resp.choices -and $resp.choices.Count -gt 0) { $rawText = [string]$resp.choices[0].message.content }`n"
    ps .= "        }`n"
    ps .= "        if (-not $rawText) { return $null }`n"
    ps .= "        $clean = ($rawText -replace '(?is)<think>.*?</think>', '').Trim()`n"
    ps .= "        if ($clean -match '(?s)``````(?:json)?\s*(.*?)\s*``````') { $clean = $Matches[1].Trim() }`n"
    ps .= "        $sIdx = $clean.IndexOf('{')`n"
    ps .= "        $eIdx = $clean.LastIndexOf('}')`n"
    ps .= "        if ($sIdx -ge 0 -and $eIdx -gt $sIdx) { $clean = $clean.Substring($sIdx, $eIdx - $sIdx + 1) }`n"
    ps .= "        return ($clean | ConvertFrom-Json)`n"
    ps .= "    } catch {}`n"
    ps .= "    return $null`n"
    ps .= "}`n"
    ps .= "`n"
    ps .= "$Listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, 0)`n"
    ps .= "$Listener.Start()`n"
    ps .= "$Port = $Listener.LocalEndpoint.Port`n"
    ps .= "$Listener.Stop()`n"
    ps .= "`n"
    ps .= "$q = [char]34`n"
    ps .= "$argParts = @(`n"
    ps .= "    '--remote-debugging-port=' + $Port,`n"
    ps .= "    '--user-data-dir=' + $q + $ProfileDir + $q,`n"
    ps .= "    '--window-size=1280,720',`n"
    ps .= "    '--lang=pl-PL',`n"
    ps .= "    '--no-first-run',`n"
    ps .= "    '--no-default-browser-check',`n"
    ps .= "    '--disable-popup-blocking',`n"
    ps .= "    '--disable-blink-features=AutomationControlled'`n"
    ps .= ")`n"
    ps .= "if (-not $Jobs.visible) { $argParts += '--headless=new' }`n"
    ps .= "$argParts += 'about:blank'`n"
    ps .= "$argStr = $argParts -join ' '`n"
    ps .= "`n"
    ps .= "$BrowserProc = Start-Process -FilePath $Jobs.browser -ArgumentList $argStr -PassThru`n"
    ps .= "`n"
    ps .= "$WsUrl = ''`n"
    ps .= "for ($w = 0; $w -lt 60; $w++) {`n"
    ps .= "    if (Test-Path -LiteralPath $StopFlag) { break }`n"
    ps .= "    Start-Sleep -Milliseconds 250`n"
    ps .= "    try {`n"
    ps .= "        $tabs = Invoke-RestMethod -Uri ('http://127.0.0.1:' + $Port + '/json/list') -TimeoutSec 2`n"
    ps .= "        $pg = $tabs | Where-Object { $_.type -eq 'page' -and $_.webSocketDebuggerUrl } | Select-Object -First 1`n"
    ps .= "        if ($pg) { $WsUrl = $pg.webSocketDebuggerUrl; break }`n"
    ps .= "    } catch {}`n"
    ps .= "}`n"
    ps .= "`n"
    ps .= "if (-not $WsUrl) {`n"
    ps .= "    Write-Atomic (Join-Path $WorkDir 'done.flag') 'err:Nie udalo sie polaczyc z przegladarka (CDP)'`n"
    ps .= "    try { if ($BrowserProc -and -not $BrowserProc.HasExited) { & taskkill.exe /F /T /PID $BrowserProc.Id 2>$null | Out-Null } } catch {}`n"
    ps .= "    exit 1`n"
    ps .= "}`n"
    ps .= "`n"
    ps .= "$Ws = [System.Net.WebSockets.ClientWebSocket]::new()`n"
    ps .= "try {`n"
    ps .= "    $Ws.ConnectAsync([Uri]$WsUrl, [System.Threading.CancellationToken]::None).GetAwaiter().GetResult()`n"
    ps .= "} catch {`n"
    ps .= "    Write-Atomic (Join-Path $WorkDir 'done.flag') ('err:Blad polaczenia WebSocket CDP: ' + $_.Exception.Message)`n"
    ps .= "    try { if ($BrowserProc -and -not $BrowserProc.HasExited) { & taskkill.exe /F /T /PID $BrowserProc.Id 2>$null | Out-Null } } catch {}`n"
    ps .= "    exit 1`n"
    ps .= "}`n"
    ps .= "$script:CmdId = 0`n"
    ps .= "`n"
    ps .= "function Send-CDP([string]$Method, [hashtable]$Params = @{}, [int]$TimeoutMs = 15000) {`n"
    ps .= "    if ($Ws.State -ne [System.Net.WebSockets.WebSocketState]::Open) { return $null }`n"
    ps .= "    $script:CmdId++`n"
    ps .= "    $id = $script:CmdId`n"
    ps .= "    $payload = (@{id=$id; method=$Method; params=$Params} | ConvertTo-Json -Depth 10 -Compress)`n"
    ps .= "    $bytes = [System.Text.Encoding]::UTF8.GetBytes($payload)`n"
    ps .= "    $cts = [System.Threading.CancellationTokenSource]::new($TimeoutMs)`n"
    ps .= "    $sw = [System.Diagnostics.Stopwatch]::StartNew()`n"
    ps .= "    try {`n"
    ps .= "        $Ws.SendAsync([ArraySegment[byte]]::new($bytes), [System.Net.WebSockets.WebSocketMessageType]::Text, $true, $cts.Token).GetAwaiter().GetResult()`n"
    ps .= "        $buf = New-Object byte[] 65536`n"
    ps .= "        while ($sw.ElapsedMilliseconds -lt $TimeoutMs) {`n"
    ps .= "            $ms = New-Object System.IO.MemoryStream`n"
    ps .= "            do {`n"
    ps .= "                $r = $Ws.ReceiveAsync([ArraySegment[byte]]::new($buf), $cts.Token).GetAwaiter().GetResult()`n"
    ps .= "                if ($r.MessageType -eq [System.Net.WebSockets.WebSocketMessageType]::Close) { $ms.Dispose(); return $null }`n"
    ps .= "                if ($r.Count -gt 0) { $ms.Write($buf, 0, $r.Count) }`n"
    ps .= "            } while (-not $r.EndOfMessage)`n"
    ps .= "            $txt = [System.Text.Encoding]::UTF8.GetString($ms.ToArray())`n"
    ps .= "            $ms.Dispose()`n"
    ps .= "            try {`n"
    ps .= "                $obj = $txt | ConvertFrom-Json`n"
    ps .= "                if ($obj.id -eq $id) { return $obj.result }`n"
    ps .= "            } catch {}`n"
    ps .= "        }`n"
    ps .= "    } catch {} finally { $cts.Dispose() }`n"
    ps .= "    return $null`n"
    ps .= "}`n"
    ps .= "`n"
    ps .= "function Eval-JS([string]$Expr) {`n"
    ps .= "    $r = Send-CDP 'Runtime.evaluate' @{ expression = $Expr; returnByValue = $true; awaitPromise = $true }`n"
    ps .= "    if ($r -and $r.result) { return $r.result.value }`n"
    ps .= "    return $null`n"
    ps .= "}`n"
    ps .= "`n"
    ps .= "function Wait-PageReady([int]$MaxMs = 7500) {`n"
    ps .= "    $sw = [System.Diagnostics.Stopwatch]::StartNew()`n"
    ps .= "    Start-Sleep -Milliseconds 650`n"
    ps .= "    while ($sw.ElapsedMilliseconds -lt $MaxMs) {`n"
    ps .= "        if (Test-Path -LiteralPath $StopFlag) { break }`n"
    ps .= "        $rs = [string](Eval-JS 'document.readyState')`n"
    ps .= "        $bl = [int](Eval-JS 'document.body?document.body.innerText.trim().length:0')`n"
    ps .= "        if ($rs -eq 'complete' -and $bl -gt 80) {`n"
    ps .= "            Start-Sleep -Milliseconds 450`n"
    ps .= "            return`n"
    ps .= "        }`n"
    ps .= "        Start-Sleep -Milliseconds 300`n"
    ps .= "    }`n"
    ps .= "}`n"
    ps .= "`n"
    ps .= "function Snap-Screen() {`n"
    ps .= "    try {`n"
    ps .= "        $r = Send-CDP 'Page.captureScreenshot' @{ format='jpeg'; quality=58 } 8000`n"
    ps .= "        if ($r -and $r.data) {`n"
    ps .= "            $tmp = Join-Path $WorkDir 'preview.jpg.tmp'`n"
    ps .= "            $dst = Join-Path $WorkDir 'preview.jpg'`n"
    ps .= "            [System.IO.File]::WriteAllBytes($tmp, [Convert]::FromBase64String($r.data))`n"
    ps .= "            Move-Item -LiteralPath $tmp -Destination $dst -Force`n"
    ps .= "        }`n"
    ps .= "    } catch {}`n"
    ps .= "}`n"
    ps .= "`n"
    ps .= "function Convert-PriceNum([string]$Raw) {`n"
    ps .= "    $s = $Raw -replace '[\s\u00a0\u202f\u2009]', ''`n"
    ps .= "    if ($s.Contains(',') -and $s.Contains('.')) {`n"
    ps .= "        if ($s.LastIndexOf(',') -gt $s.LastIndexOf('.')) { $s = $s.Replace('.', '').Replace(',', '.') } else { $s = $s.Replace(',', '') }`n"
    ps .= "    } elseif ($s.Contains(',')) {`n"
    ps .= "        $parts = $s.Split(',')`n"
    ps .= "        if ($parts[$parts.Length - 1].Length -le 2) { $s = ($parts[0..($parts.Length - 2)] -join '') + '.' + $parts[$parts.Length - 1] } else { $s = ($parts -join '') }`n"
    ps .= "    }`n"
    ps .= "    return [double]::Parse($s, [System.Globalization.CultureInfo]::InvariantCulture)`n"
    ps .= "}`n"
    ps .= "`n"
    ps .= "function Norm-Cur([string]$RawCur) {`n"
    ps .= "    $u = $RawCur.Trim().ToUpper().Replace('ZŁ','PLN')`n"
    ps .= "    if ($u -eq '€') { return 'EUR' }`n"
    ps .= "    if ($u -eq '$') { return 'USD' }`n"
    ps .= "    if ($u -eq '£') { return 'GBP' }`n"
    ps .= "    return $u`n"
    ps .= "}`n"
    ps .= "`n"
    ps .= "function Parse-Total([string]$Txt) {`n"
    ps .= "    if (-not $Txt) { return $null }`n"
    ps .= "    $cleanLines = @()`n"
    ps .= "    foreach ($ln in ($Txt -split '\r?\n')) {`n"
    ps .= "        if ($ln -match '(?i)(raty|rata\s|miesięczn|rrso|/\s*mies|cashback|punkt)' -and $ln -notmatch '(?i)(do\s+zapłaty|łącznie|razem|suma|total|podsumowanie)') { continue }`n"
    ps .= "        $cleanLines += $ln`n"
    ps .= "    }`n"
    ps .= "    $cleanTxt = $cleanLines -join [Environment]::NewLine`n"
    ps .= "    $numPat = '(\d{1,3}(?:[\s\u00a0\u202f.,]\d{3})*(?:[.,]\d{2})?|\d{1,6}(?:[.,]\d{2})?)'`n"
    ps .= "    $curPat = '(zł|pln|eur|€|\$|usd|gbp|£)'`n"
    ps .= "    $bridge = '(?:\s*(?:\([^)]{1,35}\)|brutto|w\s+tym\s+vat|z\s+vat|z\s+dostaw[ąa]|incl\.?\s*vat))*\s*[:\-]?\s*'`n"
    ps .= "    $tiers = @(`n"
    ps .= "        '(?:do\s+zapłaty|kwota\s+do\s+zapłaty|razem\s+do\s+zapłaty|łącznie\s+do\s+zapłaty|wartość\s+całkowita|cena\s+całkowita|kwota\s+całkowita|ceny?\s+zawieraj[ąa]\s+podatek\s+vat|order\s+total|grand\s+total|estimated\s+total|total\s+to\s+pay)',`n"
    ps .= "        '(?:łącznie|razem|suma\s+zamówienia|wartość\s+koszyka|wartość\s+zamówienia|podsumowanie|suma|total|subtotal)',`n"
    ps .= "        '(?:wartość\s+produktów|cena\s+produktów|produkty\s+razem)'`n"
    ps .= "    )`n"
    ps .= "    foreach ($lbl in $tiers) {`n"
    ps .= "        $hits = @()`n"
    ps .= "        foreach ($m in [regex]::Matches($cleanTxt, '(?i)\b' + $lbl + $bridge + $numPat + '\s*' + $curPat + '(?![A-Za-z])')) {`n"
    ps .= "            try {`n"
    ps .= "                $v = Convert-PriceNum $m.Groups[1].Value`n"
    ps .= "                $c = $m.Groups[2].Value.ToUpper().Replace('ZŁ','zł')`n"
    ps .= "                if ($v -ge 0.5 -and $v -le 100000) { $hits += [PSCustomObject]@{ idx=$m.Index; val=$v; cur=$c; curIso=(Norm-Cur $c) } }`n"
    ps .= "            } catch {}`n"
    ps .= "        }`n"
    ps .= "        foreach ($m in [regex]::Matches($cleanTxt, '(?i)\b' + $lbl + $bridge + $curPat + '\s*' + $numPat)) {`n"
    ps .= "            try {`n"
    ps .= "                $v = Convert-PriceNum $m.Groups[2].Value`n"
    ps .= "                $c = $m.Groups[1].Value.ToUpper().Replace('ZŁ','zł')`n"
    ps .= "                if ($v -ge 0.5 -and $v -le 100000) { $hits += [PSCustomObject]@{ idx=$m.Index; val=$v; cur=$c; curIso=(Norm-Cur $c) } }`n"
    ps .= "            } catch {}`n"
    ps .= "        }`n"
    ps .= "        if ($hits.Count -gt 0) {`n"
    ps .= "            $best = $hits | Sort-Object idx | Select-Object -Last 1`n"
    ps .= "            return @{ val=$best.val; cur=$best.cur; curIso=$best.curIso }`n"
    ps .= "        }`n"
    ps .= "    }`n"
    ps .= "    return $null`n"
    ps .= "}`n"
    ps .= "`n"
    ps .= "Send-CDP 'Page.addScriptToEvaluateOnNewDocument' @{ source = 'Object.defineProperty(navigator,`"webdriver`",{get:()=>undefined});window.chrome=window.chrome||{runtime:{}};Object.defineProperty(navigator,`"languages`",{get:()=>[`"pl-PL`",`"pl`",`"en-US`",`"en`"]});' } | Out-Null`n"
    ps .= "if (-not $Jobs.visible) {`n"
    ps .= "    $uaStr = ''`n"
    ps .= "    try {`n"
    ps .= "        $bVer = Send-CDP 'Browser.getVersion' @{} 4000`n"
    ps .= "        if ($bVer -and $bVer.userAgent) { $uaStr = ([string]$bVer.userAgent) -replace 'HeadlessChrome/', 'Chrome/' }`n"
    ps .= "    } catch {}`n"
    ps .= "    if ($uaStr) {`n"
    ps .= "        Send-CDP 'Network.setUserAgentOverride' @{ userAgent = $uaStr; acceptLanguage = 'pl-PL,pl;q=0.9,en-US;q=0.8' } | Out-Null`n"
    ps .= "    } else {`n"
    ps .= "        Send-CDP 'Network.setUserAgentOverride' @{ userAgent = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/136.0.0.0 Safari/537.36'; acceptLanguage = 'pl-PL,pl;q=0.9,en-US;q=0.8' } | Out-Null`n"
    ps .= "    }`n"
    ps .= "}`n"
    ps .= "`n"
    ps .= "$JsHelpers = @'`n"
    ps .= "function pcfAllRoots(){`n"
    ps .= "  var roots=[document], seen=new Set([document]);`n"
    ps .= "  function walk(r){`n"
    ps .= "    var els=[]; try{ els=r.querySelectorAll(`"*`"); }catch(e){}`n"
    ps .= "    for(var el of els){`n"
    ps .= "      if(el.shadowRoot && !seen.has(el.shadowRoot)){ seen.add(el.shadowRoot); roots.push(el.shadowRoot); walk(el.shadowRoot); }`n"
    ps .= "      if(el.tagName===`"IFRAME`"){`n"
    ps .= "        try{`n"
    ps .= "          var idoc=el.contentDocument;`n"
    ps .= "          if(idoc && !seen.has(idoc)){ seen.add(idoc); roots.push(idoc); walk(idoc); }`n"
    ps .= "        }catch(e){}`n"
    ps .= "      }`n"
    ps .= "    }`n"
    ps .= "  }`n"
    ps .= "  walk(document);`n"
    ps .= "  return roots;`n"
    ps .= "}`n"
    ps .= "function pcfQAll(sel){`n"
    ps .= "  var out=[];`n"
    ps .= "  for(var r of pcfAllRoots()){`n"
    ps .= "    try{ for(var el of r.querySelectorAll(sel)) out.push(el); }catch(e){}`n"
    ps .= "  }`n"
    ps .= "  return out;`n"
    ps .= "}`n"
    ps .= "'@`n"
    ps .= "`n"
    ps .= "$JsCookies = '(function(){' + $JsHelpers + @'`n"
    ps .= "  var words=[`"akceptuję wszystkie`",`"akceptuję wszystko`",`"akceptuj wszystkie`",`"akceptuj wszystko`",`"zaakceptuj wszystkie`",`"zaakceptuj wszystko`",`"zaakceptuj zgody`",`"akceptuj zgody`",`"akceptuję zgody`",`"zaakceptuj i zamknij`",`"akceptuj i zamknij`",`"akceptuję pliki`",`"akceptuj i przejdź`",`"akceptuję i przechodzę`",`"wyrażam zgodę`",`"zgadzam si`",`"accept all`",`"allow all`",`"i agree`",`"w porządku`",`"ok, rozumiem`",`"przejdź do serwisu`"];`n"
    ps .= "  var exact=[`"zgoda`",`"akceptuję`",`"akceptuj`",`"zaakceptuj`",`"allow`",`"accept`",`"ok`"];`n"
    ps .= "  var direct=pcfQAll(`"#onetrust-accept-btn-handler,#CybotCookiebotDialogBodyLevelButtonLevelOptinAllowAll,[data-testid*=uc-accept-all i],[data-testid*=cookie-accept i],[data-testid*=accept-all i],[data-testid*=consent-accept i],[id*=accept-cookies i],[data-qa*=cookie-accept i],[data-testid*=rodo-accept i]`");`n"
    ps .= "  for(var o of direct){ var r=o.getBoundingClientRect(); if(r.width>15&&r.height>12){ try{o.click(); return true;}catch(e){} } }`n"
    ps .= "  var dlgBtns=pcfQAll(`"[role=dialog] button,[aria-modal=true] button,[class*=cookie i] button,[id*=cookie i] button,[class*=consent i] button,[id*=consent i] button,[class*=rodo i] button,[id*=rodo i] button,[class*=gdpr i] button,[class*=privacy i] button`");`n"
    ps .= "  for(var db of dlgBtns){`n"
    ps .= "    var dr=db.getBoundingClientRect(); if(dr.width<20||dr.height<15) continue;`n"
    ps .= "    var dt=(db.innerText||db.getAttribute(`"aria-label`")||`"`").toLowerCase().replace(/\s+/g,`" `").trim();`n"
    ps .= "    if(!dt||dt.length>60) continue;`n"
    ps .= "    if(exact.includes(dt)||words.some(w=>dt.includes(w))){ try{db.click(); return true;}catch(e){} }`n"
    ps .= "  }`n"
    ps .= "  for(var b of pcfQAll(`"button,a,[role=button]`")){`n"
    ps .= "    var r=b.getBoundingClientRect(); if(r.width<20||r.height<15) continue;`n"
    ps .= "    var t=(b.innerText||b.getAttribute(`"aria-label`")||`"`").toLowerCase().replace(/\s+/g,`" `").trim();`n"
    ps .= "    if(!t||t.length>60) continue;`n"
    ps .= "    if(words.some(w=>t.includes(w))||(t===`"zgoda`"&&r.width>60&&r.height>28)){ try{b.click(); return true;}catch(e){} }`n"
    ps .= "  }`n"
    ps .= "  return false;`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "`n"
    ps .= "$JsCaptcha = @'`n"
    ps .= "(function(){`n"
    ps .= "  var t=(document.title+`" `"+(document.body?document.body.innerText.slice(0,2200):`"`")).toLowerCase();`n"
    ps .= "  return /(just a moment|attention required|verify you are human|checking your browser|weryfikujemy czy nie jeste|nie jeste.*robotem|potwierdź,? że jesteś człowiekiem|potwierdzenie,? że nie jesteś robotem|sprawdzamy przeglądarkę|cierpliwości\.\.\.|hcaptcha|recaptcha|access denied|edgesuite\.net|datadome|perimeterx|cloudflare)/.test(t);`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "$JsBlockKind = @'`n"
    ps .= "(function(){`n"
    ps .= "  var t=(document.title+`" `"+(document.body?document.body.innerText.slice(0,2200):`"`")).toLowerCase();`n"
    ps .= "  if(/(access denied|edgesuite\.net|you don't have permission to access)/.test(t)) return `"waf`";`n"
    ps .= "  if(/(cierpliwości\.\.\.|niekompatybilne rozszerzenie|datadome|perimeterx)/.test(t)) return `"botguard`";`n"
    ps .= "  return `"captcha`";`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "`n"
    ps .= "$JsFindProd = @'`n"
    ps .= "(function(){`n"
    ps .= "  var bad=/(login|register|konto|cart|koszyk|regulamin|polityk|kontakt|pomoc|faq|blog|newsletter|privacy|terms|cookie|kody-rabatowe|promocje$|wyprzedaz$|wyprzedaż$|\/wyprzedaz\/|\/kategoria\/|\/category\/|\/collections\/|\/sale$|\/outlet$|abonament|empik-go|karta-podarunkowa|gift-card|voucher|e-karta)/i;`n"
    ps .= "  var strongProd=/(,p\d{5,}|\/p\/\d+|\.bhtml|\/dp\/[A-Z0-9]{10}|\/oferta\/|[-\/]p-\d+|\/produkt[\/-]|\/product[\/-]|\/item\/|\/t\/|-[a-z0-9]{4,}-\d{5,}\.html)/i;`n"
    ps .= "  var good=/(\/p\/|\/produkt|\/product|\/item|\/oferta|\/t\/|\.html|\d{4,})/i;`n"
    ps .= "  var as=Array.from(document.querySelectorAll(`"a[href]`"));`n"
    ps .= "  for(var a of as){`n"
    ps .= "    var h=a.href||a.getAttribute(`"href`")||`"`";`n"
    ps .= "    if(!h||h.startsWith(`"#`")||h.startsWith(`"javascript:`")||bad.test(h)) continue;`n"
    ps .= "    if(strongProd.test(h)) return h;`n"
    ps .= "  }`n"
    ps .= "  for(var a of as){`n"
    ps .= "    var r=a.getBoundingClientRect(); if(r.width<60||r.height<40) continue;`n"
    ps .= "    var h=a.href||a.getAttribute(`"href`")||`"`"; if(!h||h.startsWith(`"#`")||h.startsWith(`"javascript:`")||bad.test(h)) continue;`n"
    ps .= "    if(a.querySelector(`"img`")&&(good.test(h)||r.height>=130)) return h;`n"
    ps .= "  }`n"
    ps .= "  for(var a of as){`n"
    ps .= "    var h=a.href||a.getAttribute(`"href`")||`"`";`n"
    ps .= "    if(h&&good.test(h)&&!bad.test(h)) return h;`n"
    ps .= "  }`n"
    ps .= "  return `"`";`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "`n"
    ps .= "$JsFindProdKwTpl = @'`n"
    ps .= "(function(){`n"
    ps .= "  var kw=`"__KW__`".toLowerCase();`n"
    ps .= "  var toks=kw.split(/[^a-z0-9ąćęłńóśźż]+/).filter(x=>x.length>=3);`n"
    ps .= "  if(!toks.length) return `"`";`n"
    ps .= "  var bad=/(login|register|konto|cart|koszyk|search|szukaj|regulamin|polityk|kontakt|pomoc|faq|blog|newsletter|privacy|terms|cookie|kody-rabatowe|promocje$|wyprzedaz$|wyprzedaż$|\/wyprzedaz\/|\/kategoria\/|\/category\/|\/collections\/|\/sale$|\/outlet$|abonament|empik-go|karta-podarunkowa|gift-card|voucher|e-karta)/i;`n"
    ps .= "  var strongProd=/(,p\d{5,}|\/p\/\d+|\.bhtml|\/dp\/[A-Z0-9]{10}|\/oferta\/|[\-\/]p-\d+|\/produkt[\/\-]|\/product[\/\-]|\/item\/|\/t\/|-[a-z0-9]{4,}-\d{5,}\.html)/i;`n"
    ps .= "  var bestUrl=`"`", bestSc=0;`n"
    ps .= "  for(var a of Array.from(document.querySelectorAll(`"a[href]`"))){`n"
    ps .= "    var h=a.href||a.getAttribute(`"href`")||`"`";`n"
    ps .= "    if(!h||h.startsWith(`"#`")||h.startsWith(`"javascript:`")||bad.test(h)) continue;`n"
    ps .= "    var card=a.closest(`"article,li,[class*=product i],[class*=offer i],[class*=item i],[data-testid*=product i]`");`n"
    ps .= "    var txt=(h+`" `"+(a.innerText||`"`")+`" `"+(card?(card.innerText||`"`").slice(0,180):`"`")).toLowerCase();`n"
    ps .= "    var hits=0; for(var tk of toks){ if(txt.includes(tk)) hits++; }`n"
    ps .= "    if(!hits) continue;`n"
    ps .= "    var sc=hits*10+(strongProd.test(h)?8:0)+(a.querySelector(`"img`")?3:0);`n"
    ps .= "    if(sc>bestSc){ bestSc=sc; bestUrl=h; }`n"
    ps .= "  }`n"
    ps .= "  return bestSc>=13?bestUrl:`"`";`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "$JsFindProdFullPrice = @'`n"
    ps .= "(function(){`n"
    ps .= "  var bad=/(login|register|konto|cart|koszyk|regulamin|polityk|kontakt|pomoc|faq|blog|newsletter|privacy|terms|cookie|kody-rabatowe|promocje$|wyprzedaz|wyprzedaż|outlet|sale)/i;`n"
    ps .= "  var good=/(\/p\/|\/produkt|\/product|\/item|\/oferta|\/t\/|\.html|\d{4,})/i;`n"
    ps .= "  var saleBadge=/(-\d{1,2}\s*%|wyprzedaż|wyprzedaz|promocja|outlet|ostatnie\s+sztuki|przecena|sale)/i;`n"
    ps .= "  var as=Array.from(document.querySelectorAll(`"a[href]`"));`n"
    ps .= "  for(var a of as){`n"
    ps .= "    var r=a.getBoundingClientRect(); if(r.width<60||r.height<40) continue;`n"
    ps .= "    var h=a.getAttribute(`"href`")||`"`"; if(!h||h.startsWith(`"#`")||h.startsWith(`"javascript:`")||bad.test(h)) continue;`n"
    ps .= "    if(!a.querySelector(`"img`")||(!good.test(h)&&r.height<130)) continue;`n"
    ps .= "    var card=a.closest(`"article,li,[class*=product i],[class*=card i],[data-testid*=product i]`")||a.parentElement||a;`n"
    ps .= "    if(card.querySelector(`"del,s,strike,[class*=old-price i],[class*=price-old i],[class*=cross i]`")) continue;`n"
    ps .= "    if(saleBadge.test((card.innerText||`"`").slice(0,220))) continue;`n"
    ps .= "    return a.href;`n"
    ps .= "  }`n"
    ps .= "  return `"`";`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "`n"
    ps .= "$JsAddCart = '(function(){' + $JsHelpers + @'`n"
    ps .= "  for(var s of pcfQAll(`"select[name*=size i],select[name*=rozmiar i],select[id*=size i],select[name*=variant i]`")){`n"
    ps .= "    if(s.options&&s.options.length>1){`n"
    ps .= "      for(var oi=1;oi<s.options.length;oi++){`n"
    ps .= "        if(!s.options[oi].disabled){ s.selectedIndex=oi; s.dispatchEvent(new Event(`"change`",{bubbles:true})); break; }`n"
    ps .= "      }`n"
    ps .= "      break;`n"
    ps .= "    }`n"
    ps .= "  }`n"
    ps .= "  var szCands=pcfQAll(`"[class*=size i] button:not([disabled]),[class*=rozmiar i] button:not([disabled]),[data-testid*=size i] button:not([disabled]),label[for*=size i],input[name*=size i]:not([disabled])`");`n"
    ps .= "  for(var sz of szCands){`n"
    ps .= "    var st=((sz.innerText||sz.getAttribute(`"aria-label`")||`"`").toLowerCase());`n"
    ps .= "    if(/(guide|tabela|chart|jak dobra|poradnik|info)/.test(st)) continue;`n"
    ps .= "    var sr=sz.getBoundingClientRect();`n"
    ps .= "    if(sr.width>14&&sr.height>14&&sz.getAttribute(`"aria-disabled`")!==`"true`"){ try{sz.click(); break;}catch(e){} }`n"
    ps .= "  }`n"
    ps .= "  var skipCartNav=/(przejdź|zobacz|idź|twój|pokaż|otwórz|go to|view|open|show|usuń|wyczyść)/i;`n"
    ps .= "  var words=[`"dodaj do koszyka`",`"dodaj do kosza`",`"włóż do koszyka`",`"wrzuć do koszyka`",`"dodaj do torby`",`"add to cart`",`"add to bag`",`"add to basket`",`"add to trolley`"];`n"
    ps .= "  for(var b of pcfQAll(`"button,input[type=submit],[role=button],[data-ta=add-to-cart-btn],[data-ta*=add-to-cart i],[data-testid*=add-to-cart i],[data-testid*=add-cart i],[data-testid*=add-to-bag i],[data-qa*=add-to-cart i]`")){`n"
    ps .= "    if(b.disabled||b.getAttribute(`"aria-disabled`")===`"true`") continue;`n"
    ps .= "    var r=b.getBoundingClientRect(); if(r.width<30||r.height<18) continue;`n"
    ps .= "    var t=((b.innerText||b.value||b.getAttribute(`"aria-label`")||`"`").toLowerCase().replace(/\s+/g,`" `").trim());`n"
    ps .= "    if(!t||skipCartNav.test(t)) continue;`n"
    ps .= "    if(words.some(w=>t.includes(w))||t===`"do koszyka`"){ b.scrollIntoView({block:`"center`",behavior:`"instant`"}); b.click(); return true; }`n"
    ps .= "  }`n"
    ps .= "  return false;`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "`n"
    ps .= "$JsGoCart = '(function(){' + $JsHelpers + @'`n"
    ps .= "  var addedRe=/(dodano do koszyka|produkt został dodany|jest w koszyku|added to cart|added to bag|added to your basket)/i;`n"
    ps .= "  var modalNo=/(wróć|wroc|wstecz|kontynuuj zakupy|kupuj dalej|zamknij|continue shopping|zapłać|zaplac|zamów|zamow|kupuj teraz|usuń|usun|wstaw|nie,? dzięki)/i;`n"
    ps .= "  var modalYes=/^(przejdź do koszyka|zobacz koszyk|pokaż koszyk|otwórz koszyk|idź do koszyka|do koszyka|dalej|przejdź dalej|view cart|go to cart|view bag|go to bag|see cart)$/i;`n"
    ps .= "  var modalOpen=null;`n"
    ps .= "  for(var m of pcfQAll(`"[role=dialog],[aria-modal=true],[class*=modal i],[class*=popup i],[class*=drawer i]`")){`n"
    ps .= "    var mr=m.getBoundingClientRect(); if(mr.width<160||mr.height<80) continue;`n"
    ps .= "    var ms=getComputedStyle(m); if(ms.display===`"none`"||ms.visibility===`"hidden`"||parseFloat(ms.opacity)<0.2) continue;`n"
    ps .= "    var mt=(m.innerText||`"`").slice(0,500);`n"
    ps .= "    if(!addedRe.test(mt)) continue;`n"
    ps .= "    modalOpen=m;`n"
    ps .= "    for(var mb of m.querySelectorAll(`"a[href],button,[role=button]`")){`n"
    ps .= "      if(mb.disabled) continue;`n"
    ps .= "      var mbr=mb.getBoundingClientRect(); if(mbr.width<16||mbr.height<16) continue;`n"
    ps .= "      var mbt=((mb.innerText||mb.getAttribute(`"aria-label`")||`"`").replace(/\s+/g,`" `").trim());`n"
    ps .= "      var mbh=(mb.getAttribute(`"href`")||`"`").toLowerCase();`n"
    ps .= "      if(!mbt||modalNo.test(mbt)) continue;`n"
    ps .= "      if(modalYes.test(mbt)||/(\/koszyk|\/cart|\/basket|\/bag)(?:[?#\/]|$)/.test(mbh)){`n"
    ps .= "        mb.click(); return `"MODAL_CTA`";`n"
    ps .= "      }`n"
    ps .= "    }`n"
    ps .= "  }`n"
    ps .= "  var exactWords=[`"przejdź do koszyka`",`"zobacz koszyk`",`"pokaż koszyk`",`"otwórz koszyk`",`"idź do koszyka`",`"koszyk`",`"view cart`",`"view bag`",`"show cart`",`"show bag`",`"go to cart`",`"go to bag`"];`n"
    ps .= "  var addAttrRe=/(add-to-cart|add_to_cart|addtocart|add-to-bag|add_to_bag|add-cart)/i;`n"
    ps .= "  for(var e of pcfQAll(`"a[href],button,[role=button]`")){`n"
    ps .= "    var r=e.getBoundingClientRect(); if(r.width<16||r.height<16) continue;`n"
    ps .= "    var h=(e.getAttribute(`"href`")||`"`").toLowerCase();`n"
    ps .= "    var hp=h.split(`"?`")[0].split(`"#`")[0].replace(/\/+$/,`"`");`n"
    ps .= "    var t=((e.innerText||`"`")+`" `"+(e.getAttribute(`"aria-label`")||`"`")).toLowerCase().trim();`n"
    ps .= "    var tn=t.replace(/\s+/g,`" `").trim();`n"
    ps .= "    var meta=((e.getAttribute(`"data-ta`")||`"`")+`" `"+(e.getAttribute(`"data-testid`")||`"`")+`" `"+(e.getAttribute(`"data-test`")||`"`")+`" `"+(e.className&&typeof e.className===`"string`"?e.className:`"`")).toLowerCase();`n"
    ps .= "    if(tn===`"do koszyka`"||t.includes(`"dodaj do koszyka`")||t.includes(`"wrzuć do koszyka`")||t.includes(`"włóż do koszyka`")||t.includes(`"add to cart`")||t.includes(`"add to bag`")||addAttrRe.test(meta)) continue;`n"
    ps .= "    var isCartLink=(meta.includes(`"shopping-cart`")||meta.includes(`"header-cart`")||meta.includes(`"mini-cart`")||tn.includes(`"przejdź do koszyka`")||tn.includes(`"przejdź do twojego koszyka`")||tn.includes(`"zobacz koszyk`")||tn.includes(`"pokaż koszyk`")||tn.includes(`"otwórz koszyk`")||tn.includes(`"idź do koszyka`")||tn.includes(`"view cart`")||tn.includes(`"view bag`")||tn.includes(`"show cart`")||tn.includes(`"show bag`")||exactWords.includes(tn)||hp.endsWith(`"/koszyk`")||hp.endsWith(`"/cart`")||hp.endsWith(`"/basket`")||hp.endsWith(`"/bag`"));`n"
    ps .= "    if(!isCartLink) continue;`n"
    ps .= "    if(modalOpen&&!modalOpen.contains(e)){`n"
    ps .= "      var cx=r.left+r.width*0.5, cy=r.top+r.height*0.5;`n"
    ps .= "      var topEl=document.elementFromPoint(cx,cy);`n"
    ps .= "      if(topEl&&!e.contains(topEl)&&!topEl.contains(e)) continue;`n"
    ps .= "    }`n"
    ps .= "    e.click(); return `"CLICKED`";`n"
    ps .= "  }`n"
    ps .= "  return `"`";`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "$JsIsOnCart = @'`n"
    ps .= "(function(){`n"
    ps .= "  var u=(location.pathname+`" `"+location.hash).toLowerCase();`n"
    ps .= "  if(/(koszyk|cart|basket|bag|checkout|zamowieni|order-summary)/.test(u)) return true;`n"
    ps .= "  var t=(document.body?document.body.innerText.slice(0,5000):`"`").toLowerCase();`n"
    ps .= "  return /(twój koszyk jest pusty|koszyk jest pusty|wartość koszyka|suma zamówienia|do zapłaty|przejdź do dostawy|przejdź do kasy|masz kod rabatowy|kod promocyjny|kody i kupony|kupon rabatowy|your cart is empty|shopping bag|order summary|promo code)/.test(t);`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "`n"
    ps .= "$JsIsCartEmpty = @'`n"
    ps .= "(function(){`n"
    ps .= "  var t=(document.body?document.body.innerText:`"`").toLowerCase();`n"
    ps .= "  return /(twój koszyk jest pusty|koszyk jest pusty|brak produktów w koszyku|your cart is empty|your bag is empty|shopping bag is empty)/.test(t);`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "`n"
    ps .= "$JsIncQty = '(function(){' + $JsHelpers + @'`n"
    ps .= "  for(var b of pcfQAll(`"button`")){`n"
    ps .= "    if(b.disabled) continue;`n"
    ps .= "    var r=b.getBoundingClientRect(); if(r.width<10||r.height<10) continue;`n"
    ps .= "    var t=(b.innerText||`"`").trim();`n"
    ps .= "    var al=(b.getAttribute(`"aria-label`")||`"`").toLowerCase();`n"
    ps .= "    if(t===`"+`"||al.includes(`"zwiększ`")||al.includes(`"increase`")||al.includes(`"plus`")){ b.click(); return true; }`n"
    ps .= "  }`n"
    ps .= "  for(var sel of pcfQAll(`"select`")){`n"
    ps .= "    if(sel.disabled||!sel.options||sel.options.length<2) continue;`n"
    ps .= "    var r=sel.getBoundingClientRect(); if(r.width<24||r.height<18) continue;`n"
    ps .= "    var meta=((sel.name||`"`")+`" `"+(sel.id||`"`")+`" `"+(sel.getAttribute(`"aria-label`")||`"`")).toLowerCase();`n"
    ps .= "    var allNum=true;`n"
    ps .= "    for(var i=0;i<Math.min(sel.options.length,5);i++){`n"
    ps .= "      if(!/^\d{1,2}(\s*szt\.?|\s*pcs\.?)?$/i.test((sel.options[i].text||sel.options[i].value||`"`").trim())){ allNum=false; break; }`n"
    ps .= "    }`n"
    ps .= "    if(allNum||meta.includes(`"qty`")||meta.includes(`"quant`")||meta.includes(`"ilosc`")||meta.includes(`"ilość`")||meta.includes(`"count`")){`n"
    ps .= "      if(sel.selectedIndex+1<sel.options.length){`n"
    ps .= "        sel.selectedIndex=sel.selectedIndex+1;`n"
    ps .= "        sel.dispatchEvent(new Event(`"input`",{bubbles:true}));`n"
    ps .= "        sel.dispatchEvent(new Event(`"change`",{bubbles:true}));`n"
    ps .= "        return true;`n"
    ps .= "      }`n"
    ps .= "    }`n"
    ps .= "  }`n"
    ps .= "  return false;`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "`n"
    ps .= "$JsRemoveCpn = '(function(){' + $JsHelpers + @'`n"
    ps .= "  var words=[`"usuń kod`",`"usuń rabat`",`"usuń kupon`",`"remove code`",`"remove coupon`",`"remove promo`",`"remove discount`"];`n"
    ps .= "  for(var b of pcfQAll(`"button,a,[role=button]`")){`n"
    ps .= "    var t=(b.innerText||b.getAttribute(`"aria-label`")||`"`").toLowerCase().trim();`n"
    ps .= "    if(words.some(w=>t.includes(w))){ b.click(); return true; }`n"
    ps .= "  }`n"
    ps .= "  for(var b of pcfQAll(`"[class*=coupon i] button,[class*=promo i] button,[class*=discount i] button,[class*=voucher i] button,[class*=rabat i] button,[class*=kod i] button,[class*=chip i] button,[data-testid*=coupon i] button,[data-testid*=promo i] button`")){`n"
    ps .= "    var t=(b.innerText||b.getAttribute(`"aria-label`")||b.getAttribute(`"title`")||`"`").toLowerCase().trim();`n"
    ps .= "    if(t===`"×`"||t===`"x`"||t.includes(`"usuń`")||t.includes(`"usun`")||t.includes(`"remove`")||t.includes(`"delete`")||t.includes(`"clear`")||t.includes(`"wyczyść`")){ b.click(); return true; }`n"
    ps .= "  }`n"
    ps .= "  for(var el of pcfQAll(`"div,li,tr,section,p,span`")){`n"
    ps .= "    var tx=(el.innerText||`"`").toLowerCase().replace(/\s+/g,`" `").trim();`n"
    ps .= "    if(tx.length>140||!/(uwzględnion\w+\s+(kupon|kod|rabat)|zastosowan\w+\s+(kod|kupon)|aktywny\s+kod|applied\s+(coupon|code))/.test(tx)) continue;`n"
    ps .= "    var row=el;`n"
    ps .= "    for(var l=0;l<2&&row;l++){`n"
    ps .= "      for(var rb of row.querySelectorAll(`"button,a,[role=button]`")){`n"
    ps .= "        var rt=(rb.innerText||rb.getAttribute(`"aria-label`")||`"`").toLowerCase().trim();`n"
    ps .= "        if(rt===`"usuń`"||rt===`"usun`"||rt===`"remove`"||rt===`"×`"||rt===`"x`"){ rb.click(); return true; }`n"
    ps .= "      }`n"
    ps .= "      row=row.parentElement;`n"
    ps .= "    }`n"
    ps .= "  }`n"
    ps .= "  return false;`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "`n"
    ps .= "$JsSearchFocus = '(function(){' + $JsHelpers + @'`n"
    ps .= "  var s=pcfQAll(`"input[type=search],input[name*=search i],input[name*=query i],input[name=q],input[placeholder*=szuk i],input[placeholder*=znajdź i],input[placeholder*=search i],input[aria-label*=szuk i],input[aria-label*=search i],input[data-testid*=search i]`").find(el=>{`n"
    ps .= "    if(el.disabled||el.readOnly) return false;`n"
    ps .= "    var r=el.getBoundingClientRect();`n"
    ps .= "    return r.width>40&&r.height>14;`n"
    ps .= "  });`n"
    ps .= "  if(!s) return false;`n"
    ps .= "  s.scrollIntoView({block:`"center`",behavior:`"instant`"});`n"
    ps .= "  s.click();`n"
    ps .= "  s.focus();`n"
    ps .= "  try{ s.select(); }catch(e){}`n"
    ps .= "  return true;`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "`n"
    ps .= "$JsSearchSubmit = '(function(){' + $JsHelpers + @'`n"
    ps .= "  var s=document.activeElement;`n"
    ps .= "  if(!s||s.tagName!==`"INPUT`"){`n"
    ps .= "    s=pcfQAll(`"input[type=search],input[name*=search i],input[name*=query i],input[name=q],input[placeholder*=szuk i],input[placeholder*=search i]`").find(el=>{var r=el.getBoundingClientRect(); return r.width>40&&r.height>14;});`n"
    ps .= "  }`n"
    ps .= "  if(!s) return false;`n"
    ps .= "  var cur=s.parentElement;`n"
    ps .= "  for(var lvl=0; lvl<3 && cur; lvl++){`n"
    ps .= "    for(var b of cur.querySelectorAll(`"button[type=submit],button[aria-label*=szuk i],button[aria-label*=search i],button[data-testid*=search i]`")){`n"
    ps .= "      if(b.disabled) continue;`n"
    ps .= "      var br=b.getBoundingClientRect();`n"
    ps .= "      if(br.width>14&&br.height>14){ b.click(); return true; }`n"
    ps .= "    }`n"
    ps .= "    cur=cur.parentElement;`n"
    ps .= "  }`n"
    ps .= "  return false;`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "`n"
    ps .= "$JsFindInpCore = @'`n"
    ps .= "  var excl=/(postal|zip|poczt|sms|otp|2fa|pin|verify|weryf|blik|cvv|cvc|card|karta|email|mail|pass|hasl|phone|tel|search|szukaj|szukasz|login|user|nip|regon)/i;`n"
    ps .= "  var sels=`"input[name=reductions],input[name=discount_name],input[name=coupon_code],input#coupon_code,input[name*=promocode i],input[name*=rebate i],input[name*=discount_code i],.wc-block-components-totals-coupon__input input,input[name*=coupon i],input[name*=promo i],input[name*=voucher i],input[name*=discount i],input[name*=rabat i],input[name*=kod i],input[id*=coupon i],input[id*=promo i],input[id*=voucher i],input[id*=discount i],input[id*=rabat i],input[id*=kod i],input[placeholder*=kod i],input[placeholder*=kupon i],input[placeholder*=rabat i],input[placeholder*=promo i],input[placeholder*=coupon i],input[placeholder*=voucher i],input[placeholder*=discount i],input[aria-label*=kod i],input[aria-label*=kupon i],input[aria-label*=promo i],input[aria-label*=coupon i],input[aria-label*=discount i],input[data-testid*=coupon i],input[data-testid*=promo i],input[data-testid*=voucher i],input[data-testid*=code i],input[data-test*=coupon i],input[data-test*=promo i],input[data-test*=voucher i],input[data-test*=discount i],input[data-test*=code i],input[data-cy*=coupon i],input[data-cy*=promo i],input[placeholder*=bon i],input[placeholder*=zniżk i],input[placeholder*='masz kod' i],input[placeholder*='wpisz kod' i],input[name=code],input[id=code]`";`n"
    ps .= "  function pcfFindCouponInput(){`n"
    ps .= "    for(var el of pcfQAll(sels)){`n"
    ps .= "      if(el.disabled||el.readOnly) continue;`n"
    ps .= "      var tp=(el.type||`"text`").toLowerCase();`n"
    ps .= "      if(tp===`"hidden`"||tp===`"checkbox`"||tp===`"radio`"||tp===`"submit`"||tp===`"button`"||tp===`"email`"||tp===`"password`"||tp===`"tel`") continue;`n"
    ps .= "      var meta=((el.name||`"`")+`" `"+(el.id||`"`")+`" `"+(el.placeholder||`"`")+`" `"+(el.getAttribute(`"aria-label`")||`"`"));`n"
    ps .= "      if(excl.test(meta)) continue;`n"
    ps .= "      var r=el.getBoundingClientRect();`n"
    ps .= "      if(r.width>35&&r.height>14) return el;`n"
    ps .= "    }`n"
    ps .= "    return null;`n"
    ps .= "  }`n"
    ps .= "  function pcfClickApplyFor(inp){`n"
    ps .= "    var bad=/(zamów|zamow|zapłać|zaplac|kupuj|kup\s+teraz|płatno|platno|kasa|do\s+kasy|przejdź\s+dalej|kontynuuj|checkout|place\s+order|pay\s+now|buy\s+now|do\s+koszyka|to\s+cart|to\s+bag|usuń|usun|wyczyść|remove|delete|cancel|anuluj)/i;`n"
    ps .= "    var good=/(?:^|[\s.,:;!?()\[\]-])(zastosuj|aktywuj|użyj|uzyj|dodaj|zatwierdź|zatwierdz|sprawdź|sprawdz|ok|apply|redeem|przelicz)(?:$|[\s.,:;!?()\[\]-])/i;`n"
    ps .= "    function tryClickBtns(list){`n"
    ps .= "      for(var b of list){`n"
    ps .= "        if(b.disabled||b.getAttribute(`"aria-disabled`")===`"true`") continue;`n"
    ps .= "        var r=b.getBoundingClientRect(); if(r.width<16||r.height<14) continue;`n"
    ps .= "        var l=((b.innerText||b.value||b.getAttribute(`"aria-label`")||`"`").trim());`n"
    ps .= "        if(!l||l.length>35||bad.test(l)) continue;`n"
    ps .= "        if(good.test(l)){ b.click(); return true; }`n"
    ps .= "      }`n"
    ps .= "      return false;`n"
    ps .= "    }`n"
    ps .= "    var cur=inp.parentElement;`n"
    ps .= "    for(var lvl=0; lvl<4 && cur; lvl++){`n"
    ps .= "      if(tryClickBtns(cur.querySelectorAll(`"button,input[type=submit],[role=button]`"))) return true;`n"
    ps .= "      cur=cur.parentElement;`n"
    ps .= "    }`n"
    ps .= "    if(inp.form && tryClickBtns(inp.form.querySelectorAll(`"button,input[type=submit],[role=button]`"))) return true;`n"
    ps .= "    var goodSubmit=/^(?:→|>|»|\+|✓|ok)?$/i;`n"
    ps .= "    var fScope=inp.form||inp.parentElement;`n"
    ps .= "    if(fScope){`n"
    ps .= "      for(var sb of fScope.querySelectorAll(`"button[type=submit],input[type=submit]`")){`n"
    ps .= "        if(sb.disabled||sb.getAttribute(`"aria-disabled`")===`"true`") continue;`n"
    ps .= "        var sr=sb.getBoundingClientRect(); if(sr.width<16||sr.height<14) continue;`n"
    ps .= "        var sl=(sb.innerText||sb.value||sb.getAttribute(`"aria-label`")||`"`").trim();`n"
    ps .= "        if(bad.test(sl)) continue;`n"
    ps .= "        if(goodSubmit.test(sl)||good.test(sl)){ sb.click(); return true; }`n"
    ps .= "      }`n"
    ps .= "    }`n"
    ps .= "    var ir=inp.getBoundingClientRect();`n"
    ps .= "    var near=pcfQAll(`"button,input[type=submit]`").filter(b=>{`n"
    ps .= "      var br=b.getBoundingClientRect();`n"
    ps .= "      return Math.abs(br.top-ir.top)<110 && Math.abs(br.left-ir.right)<260;`n"
    ps .= "    });`n"
    ps .= "    return tryClickBtns(near);`n"
    ps .= "  }`n"
    ps .= "'@`n"
    ps .= "`n"
    ps .= "$JsExpandCoupon = '(function(){' + $JsHelpers + $JsFindInpCore + @'`n"
    ps .= "  if(pcfFindCouponInput()) return `"HAS_INPUT`";`n"
    ps .= "  var tw=[`"kody i kupony`",`"kod i kupon`",`"mam kod`",`"masz kod`",`"posiadam kod`",`"kod rabatowy`",`"kod promocyjny`",`"kod zniżkowy`",`"kody rabatowe`",`"dodaj kod`",`"dodaj kupon`",`"wpisz kod`",`"wprowadź kod`",`"użyj kodu`",`"użyj kuponu`",`"aktywuj kod`",`"kupon rabatowy`",`"bon rabatowy`",`"kody rabatowe i karty`",`"promo code`",`"discount code`",`"coupon code`",`"add promo`",`"add coupon`",`"have a promo`",`"have a code`",`"enter promo`",`"enter code`",`"voucher code`"];`n"
    ps .= "  var payNo=/(zamów|zamow|zapłać|zaplac|kupuj|płatno|platno|dostaw|delivery|checkout|place order|pay now|kasa|premium)/i;`n"
    ps .= "  var addBtnRe=/^(dodaj|wpisz|użyj|rozwiń|aktywuj|add|apply|enter|\+)$/i;`n"
    ps .= "  var allBtns=pcfQAll(`"button,summary,[role=button],a,span[role=button],div[tabindex],input[type=checkbox],label`");`n"
    ps .= "  for(var t of allBtns){`n"
    ps .= "    if(t.disabled) continue;`n"
    ps .= "    var r=t.getBoundingClientRect(); if(r.width<14||r.height<12) continue;`n"
    ps .= "    var tx=(t.innerText||t.getAttribute(`"aria-label`")||`"`").toLowerCase().replace(/\s+/g,`" `").trim();`n"
    ps .= "    if(!tx||tx.length>80||payNo.test(tx)) continue;`n"
    ps .= "    if(tw.some(w=>tx.includes(w))){`n"
    ps .= "      if(t.tagName===`"BUTTON`"||t.tagName===`"SUMMARY`"||t.getAttribute(`"role`")===`"button`"||t.tagName===`"A`"||t.type===`"checkbox`"){`n"
    ps .= "        try{ t.scrollIntoView({block:`"center`",behavior:`"instant`"}); t.click(); return `"EXPANDED`"; }catch(e){}`n"
    ps .= "      }`n"
    ps .= "      var p=t.parentElement;`n"
    ps .= "      for(var lvl=0; lvl<3 && p; lvl++){`n"
    ps .= "        for(var ab of p.querySelectorAll(`"button,a,[role=button]`")){`n"
    ps .= "          if(ab===t||ab.disabled) continue;`n"
    ps .= "          var abr=ab.getBoundingClientRect(); if(abr.width<14||abr.height<12) continue;`n"
    ps .= "          var abt=(ab.innerText||ab.getAttribute(`"aria-label`")||`"`").trim();`n"
    ps .= "          if(abt&&!payNo.test(abt)&&addBtnRe.test(abt)){`n"
    ps .= "            try{ ab.scrollIntoView({block:`"center`",behavior:`"instant`"}); ab.click(); return `"EXPANDED`"; }catch(e){}`n"
    ps .= "          }`n"
    ps .= "        }`n"
    ps .= "        p=p.parentElement;`n"
    ps .= "      }`n"
    ps .= "      try{ t.scrollIntoView({block:`"center`",behavior:`"instant`"}); t.click(); return `"EXPANDED`"; }catch(e){}`n"
    ps .= "    }`n"
    ps .= "  }`n"
    ps .= "  for(var h of pcfQAll(`"div,span,p,h2,h3,h4`")){`n"
    ps .= "    var ht=(h.innerText||`"`").toLowerCase().replace(/\s+/g,`" `").trim();`n"
    ps .= "    if(!ht||ht.length>42||payNo.test(ht)) continue;`n"
    ps .= "    if(h.children.length>2) continue;`n"
    ps .= "    if(/^(kody i kupony|kod rabatowy|kod promocyjny|kupon rabatowy|masz kod.*|mam kod.*|mam kupon.*|mam bon.*|posiadam kod.*|wykorzystaj kod.*|dodaj kod.*|użyj kodu.*|karta podarunkowa lub kod.*|kody rabatowe.*)$/i.test(ht)){`n"
    ps .= "      var row=h.parentElement;`n"
    ps .= "      for(var rl=0; rl<3 && row; rl++){`n"
    ps .= "        for(var rb of row.querySelectorAll(`"button,a,[role=button]`")){`n"
    ps .= "          if(rb.disabled) continue;`n"
    ps .= "          var rbr=rb.getBoundingClientRect(); if(rbr.width<14||rbr.height<12) continue;`n"
    ps .= "          var rbt=(rb.innerText||rb.getAttribute(`"aria-label`")||`"`").trim();`n"
    ps .= "          if(rbt&&!payNo.test(rbt)&&addBtnRe.test(rbt)){`n"
    ps .= "            try{ rb.scrollIntoView({block:`"center`",behavior:`"instant`"}); rb.click(); return `"EXPANDED`"; }catch(e){}`n"
    ps .= "          }`n"
    ps .= "        }`n"
    ps .= "        row=row.parentElement;`n"
    ps .= "      }`n"
    ps .= "      try{ h.scrollIntoView({block:`"center`",behavior:`"instant`"}); h.click(); return `"EXPANDED`"; }catch(e){}`n"
    ps .= "    }`n"
    ps .= "  }`n"
    ps .= "  return `"NO_TOGGLE`";`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "`n"
    ps .= "$JsPrepCouponInput = '(function(){' + $JsHelpers + $JsFindInpCore + @'`n"
    ps .= "  var inp=pcfFindCouponInput();`n"
    ps .= "  if(!inp) return `"NO_INPUT`";`n"
    ps .= "  inp.scrollIntoView({block:`"center`",behavior:`"instant`"});`n"
    ps .= "  inp.click();`n"
    ps .= "  inp.focus();`n"
    ps .= "  try{ if(inp._valueTracker) inp._valueTracker.setValue(`"`"); }catch(e){}`n"
    ps .= "  try{ inp.select(); }catch(e){}`n"
    ps .= "  return `"READY:`" + (inp.value||`"`").length;`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "`n"
    ps .= "$JsVerifyCouponVal = '(function(){' + $JsHelpers + $JsFindInpCore + @'`n"
    ps .= "  var inp=pcfFindCouponInput();`n"
    ps .= "  if(!inp) return `"NO_INPUT`";`n"
    ps .= "  return inp.value||`"`";`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "`n"
    ps .= "$JsApplyTpl = '(function(){' + $JsHelpers + $JsFindInpCore + @'`n"
    ps .= "  var inp=pcfFindCouponInput();`n"
    ps .= "  if(!inp) return `"NO_INPUT`";`n"
    ps .= "  inp.scrollIntoView({block:`"center`",behavior:`"instant`"});`n"
    ps .= "  inp.focus();`n"
    ps .= "  var prev=inp.value;`n"
    ps .= "  var set=Object.getOwnPropertyDescriptor(HTMLInputElement.prototype,`"value`").set;`n"
    ps .= "  set.call(inp,`"__CODE__`");`n"
    ps .= "  try{ if(inp._valueTracker) inp._valueTracker.setValue(prev); }catch(e){}`n"
    ps .= "  inp.dispatchEvent(new Event(`"input`",{bubbles:true}));`n"
    ps .= "  inp.dispatchEvent(new Event(`"change`",{bubbles:true}));`n"
    ps .= "  inp.dispatchEvent(new KeyboardEvent(`"keyup`",{key:`"a`",bubbles:true}));`n"
    ps .= "  if(inp.value!==`"__CODE__`"){ try{inp.select();}catch(e){} return `"NEED_NATIVE_TYPE`"; }`n"
    ps .= "  if(!pcfClickApplyFor(inp)){`n"
    ps .= "    inp.dispatchEvent(new KeyboardEvent(`"keydown`",{key:`"Enter`",code:`"Enter`",keyCode:13,bubbles:true}));`n"
    ps .= "    inp.dispatchEvent(new KeyboardEvent(`"keyup`",{key:`"Enter`",code:`"Enter`",keyCode:13,bubbles:true}));`n"
    ps .= "  }`n"
    ps .= "  return `"APPLIED`";`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "`n"
    ps .= "$JsClickApplyOnly = '(function(){' + $JsHelpers + $JsFindInpCore + @'`n"
    ps .= "  var inp=pcfFindCouponInput();`n"
    ps .= "  if(!inp) return false;`n"
    ps .= "  return pcfClickApplyFor(inp);`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "`n"
    ps .= "$JsDumpInteractive = '(function(){' + $JsHelpers + @'`n"
    ps .= "  var payBad=/(zamów|zamow|zapłać|zaplac|kupuj|kup\s+teraz|płatno|platno|do\s+kasy|place\s+order|pay\s+now|buy\s+now|blik|przelewy24|payu|paypal|google\s+pay|apple\s+pay)/i;`n"
    ps .= "  var items=[], idx=0;`n"
    ps .= "  for(var el of pcfQAll(`"input,button,summary,label,[role=button],div[tabindex],span[role=button]`")){`n"
    ps .= "    if(el.disabled) continue;`n"
    ps .= "    var tp=(el.type||`"`").toLowerCase();`n"
    ps .= "    if(tp===`"hidden`"||tp===`"password`"||tp===`"email`") continue;`n"
    ps .= "    var r=el.getBoundingClientRect();`n"
    ps .= "    if(r.width<14||r.height<12) continue;`n"
    ps .= "    var tx=(el.innerText||el.value||`"`").replace(/\s+/g,`" `").trim().slice(0,65);`n"
    ps .= "    var meta=(tx+`" `"+(el.name||`"`")+`" `"+(el.id||`"`")+`" `"+(el.placeholder||`"`")+`" `"+(el.getAttribute(`"aria-label`")||`"`"));`n"
    ps .= "    if(payBad.test(meta)) continue;`n"
    ps .= "    if(!tx && el.tagName!==`"INPUT`") continue;`n"
    ps .= "    el.setAttribute(`"data-pcf-idx`", String(idx));`n"
    ps .= "    items.push({i:idx, tag:el.tagName.toLowerCase(), t:tp, txt:tx, ph:(el.placeholder||`"`").slice(0,50), nm:(el.name||`"`").slice(0,35), id:(el.id||`"`").slice(0,35), al:(el.getAttribute(`"aria-label`")||`"`").slice(0,50)});`n"
    ps .= "    idx++;`n"
    ps .= "    if(items.length>=70) break;`n"
    ps .= "  }`n"
    ps .= "  return JSON.stringify(items);`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "`n"
    ps .= "$JsAiClickIdxTpl = '(function(){' + $JsHelpers + @'`n"
    ps .= "  var payBad=/(zamów|zamow|zapłać|zaplac|kupuj|kup\s+teraz|płatno|platno|do\s+kasy|place\s+order|pay\s+now|buy\s+now|blik|przelewy24|payu|paypal|google\s+pay|apple\s+pay)/i;`n"
    ps .= "  for(var el of pcfQAll(`"[data-pcf-idx=\`"__IDX__\`"]`")){`n"
    ps .= "    var l=(el.innerText||el.value||el.getAttribute(`"aria-label`")||`"`");`n"
    ps .= "    if(payBad.test(l)) return false;`n"
    ps .= "    el.scrollIntoView({block:`"center`",behavior:`"instant`"});`n"
    ps .= "    el.click();`n"
    ps .= "    return true;`n"
    ps .= "  }`n"
    ps .= "  return false;`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "`n"
    ps .= "$JsAiFillIdxTpl = '(function(){' + $JsHelpers + @'`n"
    ps .= "  for(var inp of pcfQAll(`"[data-pcf-idx=\`"__IDX__\`"]`")){`n"
    ps .= "    if(inp.tagName!==`"INPUT`") return `"NO_INPUT`";`n"
    ps .= "    inp.scrollIntoView({block:`"center`",behavior:`"instant`"});`n"
    ps .= "    inp.focus();`n"
    ps .= "    var set=Object.getOwnPropertyDescriptor(HTMLInputElement.prototype,`"value`").set;`n"
    ps .= "    set.call(inp,`"`");`n"
    ps .= "    inp.dispatchEvent(new Event(`"input`",{bubbles:true}));`n"
    ps .= "    set.call(inp,`"__CODE__`");`n"
    ps .= "    inp.dispatchEvent(new Event(`"input`",{bubbles:true}));`n"
    ps .= "    inp.dispatchEvent(new Event(`"change`",{bubbles:true}));`n"
    ps .= "    if(inp.value!==`"__CODE__`"){ try{inp.select();}catch(e){} return `"NEED_NATIVE_TYPE`"; }`n"
    ps .= "    return `"FILLED`";`n"
    ps .= "  }`n"
    ps .= "  return `"NO_INPUT`";`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "`n"
    ps .= "$JsAlerts = '(function(){' + $JsHelpers + @'`n"
    ps .= "  var out=[];`n"
    ps .= "  for(var el of pcfQAll(`"[role=alert],[aria-live],[class*=alert i],[class*=warning i],[class*=feedback i],[class*=invalid i],[class*=error i],[class*=notice i],[class*=message i],[class*=msg i],[class*=discount i],[class*=coupon i],[class*=voucher i],[class*=rabat i],[class*=toast i],[data-testid*=toast i],[data-testid*=alert i]`")){`n"
    ps .= "    var r=el.getBoundingClientRect(); if(r.width<10||r.height<8) continue;`n"
    ps .= "    var tx=(el.innerText||`"`").replace(/\s+/g,`" `").trim();`n"
    ps .= "    if(tx.length>=4&&tx.length<=220&&out.indexOf(tx)===-1) out.push(tx);`n"
    ps .= "    if(out.length>=12) break;`n"
    ps .= "  }`n"
    ps .= "  return out.join(`" | `");`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "`n"
    ps .= "$CouponList = @($Jobs.coupons)`n"
    ps .= "$TotalCount = $CouponList.Count`n"
    ps .= "$ProdKey = ''`n"
    ps .= "$CartReady = $false`n"
    ps .= "$CartBaseUrl = ''`n"
    ps .= "$EmptyStrikes = 0`n"
    ps .= "$BlankBlocked = $false`n"
    ps .= "try {`n"
    ps .= "    foreach ($c in $CouponList) {`n"
    ps .= "        if (Test-Path -LiteralPath $StopFlag) { break }`n"
    ps .= "        $steps = New-Object System.Collections.Generic.List[string]`n"
    ps .= "        Set-Step $c.code $c.idx $TotalCount ('[' + $c.idx + '/' + $TotalCount + '] Analiza warunków dla ' + $c.code + '...')`n"
    ps .= "        if ($c.requires_app) { $steps.Add('Reguła: kod oznaczony jako do aplikacji mobilnej') }`n"
    ps .= "        if ($c.requires_newsletter -and -not $c.user_supplied) { $steps.Add('Reguła: kod może wymagać zapisu na newsletter') }`n"
    ps .= "        if ($c.first_order) { $steps.Add('Reguła: kod tylko na pierwsze zamówienie / dla nowych klientów') }`n"
    ps .= "        if ($c.member_only) { $steps.Add('Reguła: kod wymaga logowania lub członkostwa w klubie') }`n"
    ps .= "        if ($c.non_sale_only) { $steps.Add('Reguła: kod tylko na produkty nieprzecenione') }`n"
    ps .= "        if ($c.payment_method) { $steps.Add('Reguła płatności: ' + $c.payment_method) }`n"
    ps .= "        if ($c.exclude_note) { $steps.Add('Wykluczenia: ' + $c.exclude_note) }`n"
    ps .= "        $usedNonSaleFallback = $false`n"
    ps .= "        $qtyShort = $false`n"
    ps .= "        $qtyReached = 1`n"
    ps .= "        $spendShort = $false`n"
    ps .= "        $spendActual = 0.0`n"
    ps .= "        $spendActualCur = ''`n"
    ps .= "        $reqSpendCur = ([string]$c.min_spend_cur).Trim().ToUpper()`n"
    ps .= "        $myProdKey = ([string]$c.category).Trim().ToLower() + '|' + ([string]$c.keyword).Trim().ToLower() + '|' + ([string]$c.non_sale_only)`n"
    ps .= "`n"
    ps .= "        if ($BlankBlocked) {`n"
    ps .= "            Save-Res $c.idx $c.code 'manual_needed' 'Sklep zwrócił pustą stronę lub blokadę botów — spróbuj w trybie widocznej przeglądarki.' '' $steps.ToArray()`n"
    ps .= "            continue`n"
    ps .= "        }`n"
    ps .= "        if ($EmptyStrikes -ge 2 -and -not $CartReady) {`n"
    ps .= "            Save-Res $c.idx $c.code 'manual_needed' 'Nie udało się automatycznie dodać produktu do koszyka — spróbuj w trybie widocznej przeglądarki.' '' $steps.ToArray()`n"
    ps .= "            continue`n"
    ps .= "        }`n"
    ps .= "        if (-not $CartReady -or ($ProdKey -ne $myProdKey -and $myProdKey -ne '||False')) {`n"
    ps .= "            Set-Step $c.code $c.idx $TotalCount ('[' + $c.idx + '/' + $TotalCount + '] Otwieranie sklepu ' + $Jobs.store_url + '...')`n"
    ps .= "            Send-CDP 'Page.navigate' @{ url = $Jobs.store_url } | Out-Null`n"
    ps .= "            Wait-PageReady 7500`n"
    ps .= "            if (Eval-JS $JsCookies) { Start-Sleep -Milliseconds 600 }`n"
    ps .= "            if (Eval-JS $JsCookies) { Start-Sleep -Milliseconds 400 }`n"
    ps .= "            Snap-Screen`n"
    ps .= "            $steps.Add('Otwarto ' + $Jobs.store_url)`n"
    ps .= "            $homeLen = [int](Eval-JS 'document.body?document.body.innerText.trim().length:0')`n"
    ps .= "            if ($homeLen -lt 20 -and -not (Eval-JS $JsCaptcha)) {`n"
    ps .= "                Start-Sleep -Milliseconds 1800`n"
    ps .= "                $homeLen = [int](Eval-JS 'document.body?document.body.innerText.trim().length:0')`n"
    ps .= "                if ($homeLen -lt 20) {`n"
    ps .= "                    $BlankBlocked = $true`n"
    ps .= "                    Save-Res $c.idx $c.code 'manual_needed' 'Sklep zwrócił pustą stronę (możliwa blokada botów) — spróbuj w trybie widocznej przeglądarki.' '' $steps.ToArray()`n"
    ps .= "                    continue`n"
    ps .= "                }`n"
    ps .= "            }`n"
    ps .= "`n"
    ps .= "            if (Eval-JS $JsCaptcha) {`n"
    ps .= "                if ($Jobs.visible) {`n"
    ps .= "                    Set-Step $c.code $c.idx $TotalCount 'Wykryto CAPTCHA — rozwiąż w oknie przeglądarki (25s)...'`n"
    ps .= "                    for ($cw = 0; $cw -lt 17; $cw++) {`n"
    ps .= "                        if (Test-Path -LiteralPath $StopFlag) { break }`n"
    ps .= "                        Start-Sleep -Milliseconds 1500`n"
    ps .= "                        if (-not (Eval-JS $JsCaptcha)) { break }`n"
    ps .= "                    }`n"
    ps .= "                }`n"
    ps .= "                if (Eval-JS $JsCaptcha) {`n"
    ps .= "                    Snap-Screen`n"
    ps .= "                    $bk = [string](Eval-JS $JsBlockKind); $bMsg = if ($bk -eq 'waf') { 'Dostęp zablokowany przez ochronę anty-botową sklepu (Access Denied / WAF) — zweryfikuj ręcznie.' } elseif ($bk -eq 'botguard') { 'Sklep wymaga weryfikacji przeglądarki / ochrony anty-botowej — zweryfikuj ręcznie.' } else { 'Strona zablokowana przez CAPTCHA / Cloudflare — zweryfikuj ręcznie.' }; Save-Res $c.idx $c.code 'manual_needed' $bMsg '' $steps.ToArray()`n"
    ps .= "                    continue`n"
    ps .= "                }`n"
    ps .= "            }`n"
    ps .= "`n"
    ps .= "            $kw = if ($c.keyword) { $c.keyword } else { $c.category }`n"
    ps .= "            if ($kw) {`n"
    ps .= "                Set-Step $c.code $c.idx $TotalCount ('[' + $c.idx + '/' + $TotalCount + '] Wyszukiwanie w sklepie: ' + $kw)`n"
    ps .= "                $preSearchUrl = [string](Eval-JS 'location.href')`n"
    ps .= "                $preSearchHead = [string](Eval-JS '(document.querySelector(`"h1,h2,main`")?.innerText||`"`").slice(0,120)')`n"
    ps .= "                $focusedSearch = [bool](Eval-JS $JsSearchFocus)`n"
    ps .= "                if ($focusedSearch) {`n"
    ps .= "                    Send-CDP 'Input.dispatchKeyEvent' @{ type = 'keyDown'; key = 'Backspace'; code = 'Backspace'; windowsVirtualKeyCode = 8 } | Out-Null`n"
    ps .= "                    Send-CDP 'Input.dispatchKeyEvent' @{ type = 'keyUp'; key = 'Backspace'; code = 'Backspace'; windowsVirtualKeyCode = 8 } | Out-Null`n"
    ps .= "                    Send-CDP 'Input.insertText' @{ text = $kw } | Out-Null`n"
    ps .= "                    Start-Sleep -Milliseconds 250`n"
    ps .= "                    $subOk = [bool](Eval-JS $JsSearchSubmit)`n"
    ps .= "                    if (-not $subOk) {`n"
    ps .= "                        Send-CDP 'Input.dispatchKeyEvent' @{ type = 'keyDown'; key = 'Enter'; code = 'Enter'; windowsVirtualKeyCode = 13; text = [string][char]13 } | Out-Null`n"
    ps .= "                        Send-CDP 'Input.dispatchKeyEvent' @{ type = 'keyUp'; key = 'Enter'; code = 'Enter'; windowsVirtualKeyCode = 13 } | Out-Null`n"
    ps .= "                    }`n"
    ps .= "                    $steps.Add('Wyszukano w sklepie: ' + $kw)`n"
    ps .= "                    $searchMoved = $false`n"
    ps .= "                    for ($sw = 0; $sw -lt 12; $sw++) {`n"
    ps .= "                        Start-Sleep -Milliseconds 380`n"
    ps .= "                        $nowUrl = [string](Eval-JS 'location.href')`n"
    ps .= "                        $nowHead = [string](Eval-JS '(document.querySelector(`"h1,h2,main`")?.innerText||`"`").slice(0,120)')`n"
    ps .= "                        if ($nowUrl -ne $preSearchUrl -or ($nowHead -and $nowHead -ne $preSearchHead)) { $searchMoved = $true; break }`n"
    ps .= "                    }`n"
    ps .= "                    Wait-PageReady 5500`n"
    ps .= "                    if (Eval-JS $JsCookies) { Start-Sleep -Milliseconds 400 }`n"
    ps .= "                    Snap-Screen`n"
    ps .= "                }`n"
    ps .= "            }`n"
    ps .= "`n"
    ps .= "            Set-Step $c.code $c.idx $TotalCount ('[' + $c.idx + '/' + $TotalCount + '] Dodawanie produktu do koszyka...')`n"
    ps .= "            $added = $false`n"
    ps .= "            if (-not $kw) {`n"
    ps .= "                $added = Eval-JS $JsAddCart`n"
    ps .= "                if (-not $added) { Start-Sleep -Milliseconds 350; $added = Eval-JS $JsAddCart }`n"
    ps .= "            }`n"
    ps .= "            if (-not $added) {`n"
    ps .= "                $prodUrl = ''`n"
    ps .= "                if ($c.non_sale_only) {`n"
    ps .= "                    $prodUrl = [string](Eval-JS $JsFindProdFullPrice)`n"
    ps .= "                    if ($prodUrl) { $steps.Add('Wybrano produkt nieprzeceniony (full-price)') } else { $usedNonSaleFallback = $true; $steps.Add('Brak jednoznacznie nieprzecenionego produktu — fallback ogólny') }`n"
    ps .= "                }`n"
    ps .= "                if (-not $prodUrl -and $kw) {`n"
    ps .= "                    $kwEsc = $kw.Replace('\\','\\\\').Replace('`"','\\`"').Replace(`"``r`",'').Replace(`"``n`",'')`n"
    ps .= "                    $prodUrl = [string](Eval-JS ($JsFindProdKwTpl.Replace('__KW__', $kwEsc)))`n"
    ps .= "                }`n"
    ps .= "                if (-not $prodUrl) { $prodUrl = Eval-JS $JsFindProd }`n"
    ps .= "                if ($prodUrl) {`n"
    ps .= "                    Send-CDP 'Page.navigate' @{ url = $prodUrl } | Out-Null`n"
    ps .= "                    Wait-PageReady 6500`n"
    ps .= "                    if (Eval-JS $JsCookies) { Start-Sleep -Milliseconds 500 }`n"
    ps .= "                    $steps.Add('Otwarto stronę kandydata / produktu')`n"
    ps .= "                    $added = Eval-JS $JsAddCart`n"
    ps .= "                    if (-not $added) { Start-Sleep -Milliseconds 600; $added = Eval-JS $JsAddCart }`n"
    ps .= "                    if (-not $added) {`n"
    ps .= "                        $hop2Url = ''`n"
    ps .= "                        if ($c.non_sale_only) { $hop2Url = [string](Eval-JS $JsFindProdFullPrice) }`n"
    ps .= "                        if (-not $hop2Url) { $hop2Url = [string](Eval-JS $JsFindProd) }`n"
    ps .= "                        if ($hop2Url -and $hop2Url -ne $prodUrl) {`n"
    ps .= "                            Send-CDP 'Page.navigate' @{ url = $hop2Url } | Out-Null`n"
    ps .= "                            Wait-PageReady 7000`n"
    ps .= "                            if (Eval-JS $JsCookies) { Start-Sleep -Milliseconds 500 }`n"
    ps .= "                            $steps.Add('Przejście do karty produktu (krok 2)')`n"
    ps .= "                            $added = Eval-JS $JsAddCart`n"
    ps .= "                            if (-not $added) { Start-Sleep -Milliseconds 650; $added = Eval-JS $JsAddCart }`n"
    ps .= "                        }`n"
    ps .= "                    }`n"
    ps .= "                    Snap-Screen`n"
    ps .= "                }`n"
    ps .= "            }`n"
    ps .= "            if ($added) { $steps.Add('Dodano produkt do koszyka'); Start-Sleep -Milliseconds 1600 }`n"
    ps .= "`n"
    ps .= "            Set-Step $c.code $c.idx $TotalCount ('[' + $c.idx + '/' + $TotalCount + '] Przejście do koszyka...')`n"
    ps .= "            $goRes = [string](Eval-JS $JsGoCart)`n"
    ps .= "            if ($goRes) {`n"
    ps .= "                Wait-PageReady 6000`n"
    ps .= "                Start-Sleep -Milliseconds 1200`n"
    ps .= "                if (-not [bool](Eval-JS $JsIsOnCart)) {`n"
    ps .= "                    $goRes2 = [string](Eval-JS $JsGoCart)`n"
    ps .= "                    if ($goRes2) { Wait-PageReady 5000; Start-Sleep -Milliseconds 1100 }`n"
    ps .= "                }`n"
    ps .= "            }`n"
    ps .= "            if ($goRes -and [bool](Eval-JS $JsIsOnCart)) {`n"
    ps .= "                $steps.Add('Przejście do koszyka')`n"
    ps .= "            } else {`n"
    ps .= "                $base = $Jobs.store_url.TrimEnd('/')`n"
    ps .= "                $cartPaths = if ($base -match '(?i)\.pl($|/)') { @('/koszyk', '/cart', '/checkout/cart', '/checkout', '/zamowienie') } else { @('/cart', '/bag', '/checkout/cart', '/checkout', '/basket') }`n"
    ps .= "                $openedCart = $false`n"
    ps .= "                foreach ($cp in $cartPaths) {`n"
    ps .= "                    Send-CDP 'Page.navigate' @{ url = ($base + $cp) } | Out-Null`n"
    ps .= "                    Wait-PageReady 5500`n"
    ps .= "                    $curUrl = [string](Eval-JS 'location.href')`n"
    ps .= "                    $curTxtChk = [string](Eval-JS 'document.body?document.body.innerText.slice(0,1500):`"`"')`n"
    ps .= "                    if ($curTxtChk.Trim().Length -gt 120 -and ($curUrl -notmatch '(?i)(404|not-found|error)') -and ($curTxtChk -notmatch '(?i)(ta strona już nie istnieje|nie znaleziono strony|nie mogliśmy znaleźć takiej strony|nie mamy takiej strony|page not found|błąd 404)')) {`n"
    ps .= "                        $steps.Add('Otwarto koszyk (' + $cp + ')')`n"
    ps .= "                        $openedCart = $true`n"
    ps .= "                        break`n"
    ps .= "                    }`n"
    ps .= "                }`n"
    ps .= "                if (-not $openedCart) { $steps.Add('Próba otwarcia koszyka') }`n"
    ps .= "            }`n"
    ps .= "            if (Eval-JS $JsCookies) { Start-Sleep -Milliseconds 600 }`n"
    ps .= "            for ($sp = 0; $sp -lt 10; $sp++) {`n"
    ps .= "                $spReady = [bool](Eval-JS 'Boolean(document.body && document.body.innerText.trim().length > 260 && document.querySelectorAll(`"button,a,input`").length > 8 && !/^(?:ładowanie|loading)/i.test(document.body.innerText.trim()))')`n"
    ps .= "                if ($spReady) { break }`n"
    ps .= "                Start-Sleep -Milliseconds 500`n"
    ps .= "            }`n"
    ps .= "            if (Eval-JS $JsCookies) { Start-Sleep -Milliseconds 400 }`n"
    ps .= "            Snap-Screen`n"
    ps .= "            if (Eval-JS $JsCaptcha) {`n"
    ps .= "                $bk = [string](Eval-JS $JsBlockKind); $bMsg = if ($bk -eq 'waf') { 'Koszyk zablokowany przez ochronę anty-botową sklepu (Access Denied / WAF) — zweryfikuj ręcznie.' } elseif ($bk -eq 'botguard') { 'Koszyk wymaga weryfikacji przeglądarki / ochrony anty-botowej — zweryfikuj ręcznie.' } else { 'Koszyk zablokowany przez CAPTCHA / Cloudflare — zweryfikuj ręcznie.' }; Save-Res $c.idx $c.code 'manual_needed' $bMsg '' $steps.ToArray()`n"
    ps .= "                continue`n"
    ps .= "            }`n"
    ps .= "            if (Eval-JS $JsIsCartEmpty) {`n"
    ps .= "                $EmptyStrikes++`n"
    ps .= "                Save-Res $c.idx $c.code 'manual_needed' 'Koszyk sklepu pozostał pusty (nie udało się automatycznie dodać produktu — np. wymagany wybór wariantu).' '' $steps.ToArray()`n"
    ps .= "                continue`n"
    ps .= "            }`n"
    ps .= "            $ProdKey = $myProdKey`n"
    ps .= "            $CartReady = $true`n"
    ps .= "            $CartBaseUrl = [string](Eval-JS 'location.href')`n"
    ps .= "        } else {`n"
    ps .= "            if (Eval-JS $JsCookies) { Start-Sleep -Milliseconds 400 }`n"
    ps .= "        }`n"
    ps .= "`n"
    ps .= "        if ($c.min_items -gt 1) {`n"
    ps .= "            for ($qIdx = 1; $qIdx -lt $c.min_items; $qIdx++) {`n"
    ps .= "                $btQ = Parse-Total ([string](Eval-JS 'document.body?document.body.innerText:`"`"'))`n"
    ps .= "                if ([bool](Eval-JS $JsIncQty)) {`n"
    ps .= "                    Start-Sleep -Milliseconds 950`n"
    ps .= "                    $atQ = Parse-Total ([string](Eval-JS 'document.body?document.body.innerText:`"`"'))`n"
    ps .= "                    if ((-not $btQ) -or (-not $atQ) -or ($atQ.val -gt $btQ.val + 0.01)) { $qtyReached++ }`n"
    ps .= "                } else { break }`n"
    ps .= "            }`n"
    ps .= "            if ($qtyReached -ge $c.min_items) { $steps.Add('Zwiększono ilość do min. ' + $c.min_items + ' szt.') } else { $qtyShort = $true; $steps.Add('Uwaga: nie osiągnięto min. ' + $c.min_items + ' szt. (w koszyku ok. ' + $qtyReached + ' szt.)') }`n"
    ps .= "        }`n"
    ps .= "        if ($c.min_spend -gt 0) {`n"
    ps .= "            $bt = [string](Eval-JS 'document.body?document.body.innerText:`"`"')`n"
    ps .= "            $pt = Parse-Total $bt`n"
    ps .= "            if ($pt) {`n"
    ps .= "                $spendActual = $pt.val; $spendActualCur = $pt.curIso`n"
    ps .= "                if ($reqSpendCur -and $pt.curIso -and $pt.curIso -ne $reqSpendCur) {`n"
    ps .= "                    $steps.Add('Uwaga: próg min. ' + $c.min_spend + ' ' + $reqSpendCur + ' ma inną walutę niż koszyk (' + $pt.curIso + ')')`n"
    ps .= "                } elseif ($pt.val -lt $c.min_spend) {`n"
    ps .= "                    $noGain = 0; $lastV = $pt.val`n"
    ps .= "                    for ($k = 0; $k -lt 10; $k++) {`n"
    ps .= "                        if (-not [bool](Eval-JS $JsIncQty)) { break }`n"
    ps .= "                        Start-Sleep -Milliseconds 1000`n"
    ps .= "                        $nt = Parse-Total ([string](Eval-JS 'document.body?document.body.innerText:`"`"'))`n"
    ps .= "                        if ($nt) {`n"
    ps .= "                            $spendActual = $nt.val; $spendActualCur = $nt.curIso`n"
    ps .= "                            if ($nt.val -ge $c.min_spend) { $steps.Add('Osiągnięto min. kwotę z regulaminu (' + [string]::Format('{0:F2}', $nt.val) + ' ' + $nt.curIso + ')'); break }`n"
    ps .= "                            if ($nt.val -le $lastV + 0.01) { $noGain++; if ($noGain -ge 2) { break } } else { $noGain = 0; $lastV = $nt.val }`n"
    ps .= "                        }`n"
    ps .= "                    }`n"
    ps .= "                    if ($spendActual -lt $c.min_spend) {`n"
    ps .= "                        $spendShort = $true`n"
    ps .= "                        $steps.Add('Uwaga: koszyk ' + [string]::Format('{0:F2}', $spendActual) + ' ' + $spendActualCur + ' < wymagane min. ' + [string]::Format('{0:F2}', $c.min_spend) + ' ' + $reqSpendCur)`n"
    ps .= "                    }`n"
    ps .= "                }`n"
    ps .= "            }`n"
    ps .= "        }`n"
    ps .= "`n"
    ps .= "        Set-Step $c.code $c.idx $TotalCount ('[' + $c.idx + '/' + $TotalCount + '] Testowanie kodu ' + $c.code + ' w koszyku...')`n"
    ps .= "        $expState = [string](Eval-JS $JsExpandCoupon)`n"
    ps .= "        if ($expState -eq 'NO_TOGGLE') {`n"
    ps .= "            for ($nw = 0; $nw -lt 6; $nw++) {`n"
    ps .= "                Start-Sleep -Milliseconds 500`n"
    ps .= "                $expState = [string](Eval-JS $JsExpandCoupon)`n"
    ps .= "                if ($expState -ne 'NO_TOGGLE') { break }`n"
    ps .= "            }`n"
    ps .= "        }`n"
    ps .= "        if ($expState -eq 'EXPANDED') {`n"
    ps .= "            for ($ew = 0; $ew -lt 6; $ew++) {`n"
    ps .= "                Start-Sleep -Milliseconds 250`n"
    ps .= "                if ([string](Eval-JS $JsPrepCouponInput) -ne 'NO_INPUT') { break }`n"
    ps .= "                if ($ew -eq 2) { Eval-JS $JsExpandCoupon | Out-Null }`n"
    ps .= "            }`n"
    ps .= "        }`n"
    ps .= "`n"
    ps .= "        $beforeTxt = [string](Eval-JS 'document.body?document.body.innerText:`"`"')`n"
    ps .= "        $beforeTot = Parse-Total $beforeTxt`n"
    ps .= "        $beforeAlerts = [string](Eval-JS $JsAlerts)`n"
    ps .= "`n"
    ps .= "        $codeJs = $c.code.Replace('\','\\').Replace('`"','\`"').Replace(`"``r`",'').Replace(`"``n`",'').Replace([string][char]0x2028,'').Replace([string][char]0x2029,'')`n"
    ps .= "        $prepState = [string](Eval-JS $JsPrepCouponInput)`n"
    ps .= "        $appState = 'NO_INPUT'`n"
    ps .= "        if ($prepState -like 'READY:*') {`n"
    ps .= "            Send-CDP 'Input.dispatchKeyEvent' @{ type = 'keyDown'; key = 'a'; code = 'KeyA'; modifiers = 2; windowsVirtualKeyCode = 65 } | Out-Null`n"
    ps .= "            Send-CDP 'Input.dispatchKeyEvent' @{ type = 'keyUp'; key = 'a'; code = 'KeyA'; modifiers = 2; windowsVirtualKeyCode = 65 } | Out-Null`n"
    ps .= "            Send-CDP 'Input.dispatchKeyEvent' @{ type = 'keyDown'; key = 'Backspace'; code = 'Backspace'; windowsVirtualKeyCode = 8 } | Out-Null`n"
    ps .= "            Send-CDP 'Input.dispatchKeyEvent' @{ type = 'keyUp'; key = 'Backspace'; code = 'Backspace'; windowsVirtualKeyCode = 8 } | Out-Null`n"
    ps .= "            Send-CDP 'Input.insertText' @{ text = $c.code } | Out-Null`n"
    ps .= "            Start-Sleep -Milliseconds 150`n"
    ps .= "            Eval-JS '(function(){var a=document.activeElement;if(a&&a.tagName===`"INPUT`"){a.dispatchEvent(new Event(`"input`",{bubbles:true}));a.dispatchEvent(new Event(`"change`",{bubbles:true}));a.dispatchEvent(new KeyboardEvent(`"keyup`",{key:`"a`",bubbles:true}));}})()' | Out-Null`n"
    ps .= "            Start-Sleep -Milliseconds 200`n"
    ps .= "            $typedVal = [string](Eval-JS $JsVerifyCouponVal)`n"
    ps .= "            if ($typedVal -ne $c.code) {`n"
    ps .= "                $appState = [string](Eval-JS ($JsApplyTpl.Replace('__CODE__', $codeJs)))`n"
    ps .= "            } else {`n"
    ps .= "                $clickedNative = Eval-JS $JsClickApplyOnly`n"
    ps .= "                if (-not $clickedNative) {`n"
    ps .= "                    Send-CDP 'Input.dispatchKeyEvent' @{ type = 'keyDown'; key = 'Enter'; code = 'Enter'; windowsVirtualKeyCode = 13; text = [string][char]13 } | Out-Null`n"
    ps .= "                    Send-CDP 'Input.dispatchKeyEvent' @{ type = 'keyUp'; key = 'Enter'; code = 'Enter'; windowsVirtualKeyCode = 13 } | Out-Null`n"
    ps .= "                }`n"
    ps .= "                $appState = 'APPLIED'`n"
    ps .= "            }`n"
    ps .= "        }`n"
    ps .= "`n"
    ps .= "        # AI DOM FALLBACK: gdy standardowe selektory nie znalazły pola kodu w koszyku`n"
    ps .= "        if ($appState -ne 'APPLIED' -and $Jobs.ai -and $Jobs.ai.enabled -and -not (Test-Path -LiteralPath $StopFlag)) {`n"
    ps .= "            Set-Step $c.code $c.idx $TotalCount ('[' + $c.idx + '/' + $TotalCount + '] AI analizuje strukturę koszyka...')`n"
    ps .= "            $domDump = [string](Eval-JS $JsDumpInteractive)`n"
    ps .= "            if ($domDump -and $domDump.Length -gt 10) {`n"
    ps .= "                $aiSys = 'Jesteś asystentem DOM dla koszyka sklepu. Z podanej listy elementów wybierz indeksy (pole i) wyłącznie dla pola kodu rabatowego. NIGDY nie wybieraj przycisków płatności, zamówienia, logowania, wyszukiwarki ani kodu pocztowego. Zwróć wyłącznie JSON: {`"toggle_idx`":-1,`"input_idx`":-1,`"apply_idx`":-1}.'`n"
    ps .= "                $aiUi = Invoke-AiJson $aiSys ('Elementy DOM koszyka: ' + $domDump)`n"
    ps .= "                if ($aiUi) {`n"
    ps .= "                    $tIdx = if ($null -ne $aiUi.toggle_idx) { [int]$aiUi.toggle_idx } else { -1 }`n"
    ps .= "                    $iIdx = if ($null -ne $aiUi.input_idx) { [int]$aiUi.input_idx } else { -1 }`n"
    ps .= "                    $aIdx = if ($null -ne $aiUi.apply_idx) { [int]$aiUi.apply_idx } else { -1 }`n"
    ps .= "                    if ($tIdx -ge 0 -and $iIdx -lt 0) {`n"
    ps .= "                        if (Eval-JS ($JsAiClickIdxTpl.Replace('__IDX__', [string]$tIdx))) {`n"
    ps .= "                            Start-Sleep -Milliseconds 650`n"
    ps .= "                            $steps.Add('AI rozwinęło sekcję kodu rabatowego')`n"
    ps .= "                            $appState = [string](Eval-JS ($JsApplyTpl.Replace('__CODE__', $codeJs)))`n"
    ps .= "                        }`n"
    ps .= "                    }`n"
    ps .= "                    if ($appState -ne 'APPLIED' -and $iIdx -ge 0) {`n"
    ps .= "                        $fillRes = [string](Eval-JS ($JsAiFillIdxTpl.Replace('__IDX__', [string]$iIdx).Replace('__CODE__', $codeJs)))`n"
    ps .= "                        if ($fillRes -eq 'NEED_NATIVE_TYPE') {`n"
    ps .= "                            Send-CDP 'Input.insertText' @{ text = $c.code } | Out-Null`n"
    ps .= "                            Start-Sleep -Milliseconds 250`n"
    ps .= "                            $fillRes = 'FILLED'`n"
    ps .= "                        }`n"
    ps .= "                        if ($fillRes -eq 'FILLED') {`n"
    ps .= "                            $didAiApply = $false`n"
    ps .= "                            if ($aIdx -ge 0) { $didAiApply = [bool](Eval-JS ($JsAiClickIdxTpl.Replace('__IDX__', [string]$aIdx))) }`n"
    ps .= "                            if (-not $didAiApply) {`n"
    ps .= "                                Send-CDP 'Input.dispatchKeyEvent' @{ type = 'keyDown'; key = 'Enter'; code = 'Enter'; windowsVirtualKeyCode = 13; text = [string][char]13 } | Out-Null`n"
    ps .= "                                Send-CDP 'Input.dispatchKeyEvent' @{ type = 'keyUp'; key = 'Enter'; code = 'Enter'; windowsVirtualKeyCode = 13 } | Out-Null`n"
    ps .= "                            }`n"
    ps .= "                            $steps.Add('AI zlokalizowało pole kodu i zastosowało ' + $c.code)`n"
    ps .= "                            $appState = 'APPLIED'`n"
    ps .= "                        }`n"
    ps .= "                    }`n"
    ps .= "                }`n"
    ps .= "            }`n"
    ps .= "        }`n"
    ps .= "`n"
    ps .= "        if ($appState -ne 'APPLIED') {`n"
    ps .= "            Snap-Screen`n"
    ps .= "            Save-Res $c.idx $c.code 'manual_needed' 'Nie znaleziono pola na kod rabatowy w koszyku (sklep może wymagać logowania lub przejścia do kasy).' '' $steps.ToArray()`n"
    ps .= "            continue`n"
    ps .= "        }`n"
    ps .= "        $steps.Add('Wpisano kod ' + $c.code + ' w koszyku')`n"
    ps .= "`n"
    ps .= "        $afterTxt = ''`n"
    ps .= "        $afterTot = $null`n"
    ps .= "        $capturedAlerts = ''`n"
    ps .= "        for ($poll = 0; $poll -lt 16; $poll++) {`n"
    ps .= "            Start-Sleep -Milliseconds 500`n"
    ps .= "            $curAlerts = [string](Eval-JS $JsAlerts)`n"
    ps .= "            if ($curAlerts -and $curAlerts -ne $beforeAlerts) { $capturedAlerts = $curAlerts }`n"
    ps .= "            $curTxt = [string](Eval-JS 'document.body?document.body.innerText:`"`"')`n"
    ps .= "            $curTot = Parse-Total $curTxt`n"
    ps .= "            $afterTxt = $curTxt`n"
    ps .= "            $afterTot = $curTot`n"
    ps .= "            if ($beforeTot -and $curTot -and ($beforeTot.curIso -eq $curTot.curIso) -and $curTot.val -lt ($beforeTot.val - 0.01)) { break }`n"
    ps .= "            if ($poll -ge 3 -and $capturedAlerts -and ($capturedAlerts -notmatch '(?i)(ładowan|przeliczan|sprawdzan|loading|applying|please\s+wait)')) { break }`n"
    ps .= "        }`n"
    ps .= "        Snap-Screen`n"
    ps .= "`n"
    ps .= "        $bSet = @{}`n"
    ps .= "        foreach ($ln in ($beforeTxt -split '\r?\n')) { $s = $ln.Trim(); if ($s) { $bSet[$s] = $true } }`n"
    ps .= "        $newLines = @()`n"
    ps .= "        foreach ($ln in ($afterTxt -split '\r?\n')) { $s = $ln.Trim(); if ($s -and -not $bSet.ContainsKey($s)) { $newLines += $s } }`n"
    ps .= "        $diff = (($newLines | Select-Object -First 18) -join ' | ')`n"
    ps .= "        if ($capturedAlerts) { $diff = ($capturedAlerts + ' | ' + $diff).Trim(' |') }`n"
    ps .= "`n"
    ps .= "        $st = 'invalid'`n"
    ps .= "        $msg = 'Kod nie obniżył kwoty koszyka ani nie wyświetlił potwierdzenia rabatu.'`n"
    ps .= "        $sav = ''`n"
    ps .= "        if ($beforeTot -and $afterTot -and ($beforeTot.curIso -eq $afterTot.curIso) -and $afterTot.val -lt ($beforeTot.val - 0.01)) {`n"
    ps .= "            $sv = $beforeTot.val - $afterTot.val`n"
    ps .= "            $pc = [Math]::Round(($sv / $beforeTot.val) * 100)`n"
    ps .= "            $cur = if ($afterTot.cur) { $afterTot.cur } else { $beforeTot.cur }`n"
    ps .= "            $st = 'valid'`n"
    ps .= "            $sav = ('-' + [string]::Format('{0:F2}', $sv) + ' ' + $cur + ' (-' + $pc + '%)')`n"
    ps .= "            $msg = ('DZIAŁA! Cena spadła z ' + [string]::Format('{0:F2}', $beforeTot.val) + ' ' + $cur + ' do ' + [string]::Format('{0:F2}', $afterTot.val) + ' ' + $cur + '.')`n"
    ps .= "        } else {`n"
    ps .= "            $aiJudged = $false`n"
    ps .= "            if ($Jobs.ai -and $Jobs.ai.enabled -and $diff.Length -ge 4 -and -not (Test-Path -LiteralPath $StopFlag)) {`n"
    ps .= "                Set-Step $c.code $c.idx $TotalCount ('[' + $c.idx + '/' + $TotalCount + '] AI ocenia odpowiedź koszyka...')`n"
    ps .= "                $bTotStr = if ($beforeTot) { ([string]$beforeTot.val + ' ' + $beforeTot.cur) } else { 'brak' }`n"
    ps .= "                $aTotStr = if ($afterTot) { ([string]$afterTot.val + ' ' + $afterTot.cur) } else { 'brak' }`n"
    ps .= "                $aiSysV = 'Oceniaj wynik wpisania kodu rabatowego w koszyku sklepu. Zwróć wyłącznie JSON: {`"status`":`"valid`"|`"invalid`"|`"condition_not_met`"|`"manual_needed`",`"savings`":`"krótki rabat lub pusty string`",`"message`":`"1 konkretne zdanie po polsku`"}. Ustaw valid TYLKO gdy sklep jednoznacznie potwierdził naliczenie rabatu, darmowej dostawy lub gratisu. Gdy brakuje kwoty minimalnej, logowania, aplikacji lub kategorii -> condition_not_met. Gdy kod odrzucony lub brak zmiany -> invalid.'`n"
    ps .= "                $aiUserV = ('Kod: ' + $c.code + `"``nSuma przed: `" + $bTotStr + `"``nSuma po: `" + $aTotStr + `"``nNowe komunikaty sklepu: `" + $diff.Substring(0, [Math]::Min(1400, $diff.Length)))`n"
    ps .= "                $vObj = Invoke-AiJson $aiSysV $aiUserV`n"
    ps .= "                if ($vObj -and $vObj.status -and @('valid','invalid','condition_not_met','manual_needed') -contains ([string]$vObj.status)) {`n"
    ps .= "                    $st = [string]$vObj.status`n"
    ps .= "                    if ($vObj.message) { $msg = [string]$vObj.message }`n"
    ps .= "                    if ($vObj.savings) { $sav = [string]$vObj.savings }`n"
    ps .= "                    $steps.Add('AI oceniło komunikat koszyka (' + $st + ')')`n"
    ps .= "                    $aiJudged = $true`n"
    ps .= "                }`n"
    ps .= "            }`n"
    ps .= "            if (-not $aiJudged) {`n"
    ps .= "                if ($diff -match '(?i)(nie\s+rozpoznano\s+(?:tego\s+)?kodu|nie\s+aktywowano\s+kodu|sprawdź\s+poprawność\s+kodu|kod\s+(?:jest\s+)?(?:nieprawidłow|niepoprawn|nieaktywny|nieważny|wygasł)|brak\s+takiego\s+kodu|nie\s+ma\s+takiego\s+kodu|błędny\s+kod|kod\s+nie\s+istnieje|kod\s+nie\s+działa|został\s+już\s+wykorzystany|limit\s+użyć\s+(?:został\s+)?wyczerpany|(?:invalid|expired|not\s+valid|not\s+found|already\s+used)\s*(?:promo|coupon|voucher|discount)?\s*code|kod\s+nie\s+został\s+(?:zastosowany|aktywowany|znaleziony))') {`n"
    ps .= "                    $st = 'invalid'`n"
    ps .= "                    $msg = ('Sklep odrzucił kod: ' + $diff.Substring(0, [Math]::Min(160, $diff.Length)))`n"
    ps .= "                } elseif ($diff -match '(?i)(uwzględnion\w+\s+(?:kupon|kod|rabat)[^|]{0,60}|kupon\s+uwzględniony[^|]{0,60}|kod\s+(?:rabatowy\s+|promocyjny\s+)?(?:został\s+)?(?:zastosowany|aktywowany|dodany|przyjęty)|rabat\s+(?:został\s+)?(?:naliczony|dodany)|rabat\s*:\s*-\s*\d+[.,]?\d*\s*(?:zł|pln|eur|€|\$|usd|gbp|£)?|zniżka\s*:\s*-\s*\d+[.,]?\d*\s*(?:zł|pln|eur|€|\$|usd|gbp|£)?|kod\s+aktywny|twój\s+rabat|obniżono\s+cenę|zaoszczędzisz(?:\s+na\s+zamówieniu)?\s+\d+[.,]?\d*\s*(?:zł|pln|eur|€|\$|usd|gbp|£)?|oszczędzasz\s+\d+[.,]?\d*\s*(?:zł|pln|eur|€|\$|usd|gbp|£)?|oszczędność\s*:\s*\d+|(?:coupon|promo|voucher|discount)\s*(?:code\s+)?(?:applied|accepted|added|activated)|you\s+saved)' -and $diff -notmatch '(?i)(nie\s+rozpoznano|nie\s+aktywowano|nie\s+został|nieprawidłow|wygasł|invalid|expired|not\s+valid)') {`n"
    ps .= "                    $hitTxt = $Matches[0].Trim()`n"
    ps .= "                    $st = 'valid'`n"
    ps .= "                    $sav = 'Kod zastosowany'`n"
    ps .= "                    if ($diff -match '(?i)(-\s*\d{1,4}(?:[.,]\d{2})?\s*(?:zł|pln|eur|€|\$|usd|gbp|£))') {`n"
    ps .= "                        $sav = ($Matches[1] -replace '\s+',' ')`n"
    ps .= "                    } elseif ($diff -match '(?i)(?:zaoszczędzisz(?:\s+na\s+zamówieniu)?|oszczędzasz)\s+(\d{1,4}(?:[.,]\d{2})?\s*(?:zł|pln|eur|€|\$|usd|gbp|£))') {`n"
    ps .= "                        $sav = ('-' + ($Matches[1] -replace '\s+',' '))`n"
    ps .= "                    }`n"
    ps .= "                    $msg = ('DZIAŁA! Sklep potwierdził kod: ' + $hitTxt + $(if ($sav -ne 'Kod zastosowany') { ' (' + $sav + ')' } else { '' }))`n"
    ps .= "                } elseif ($diff -match '(?i)(minimaln\w+\s+(?:wartoś|kwot|zamówien)|minimum\s+(?:spend|order|amount)|brak\s+produktów\s+objętych|nie\s+obejmuje|wykluczon|nie\s+spełnia\s+warunk|nie\s+łączy\s+się|nie\s+dotyczy|tylko\s+dla|zaloguj\s+się|wymagane\s+logowan|log\s+in|sign\s+in|musi\s+wynosić|dodaj\s+jeszcze|wyłącznie\s+w\s+aplikacji|w\s+aplikacji|first\s+order|pierwsze\s+zamówienie)') {`n"
    ps .= "                    $st = 'condition_not_met'`n"
    ps .= "                    $msg = ('Warunek sklepu: ' + $diff.Substring(0, [Math]::Min(160, $diff.Length)))`n"
    ps .= "                } elseif ($diff -match '(?i)(nie\s+aktywowano|sprawdź\s+poprawność|nieprawidłow|niepoprawn|wygasł|nieaktywny|nie\s+istnieje|nie\s+działa|nieważny|już\s+wykorzystany|limit\s+użyć|brak\s+takiego\s+kodu|nie\s+ma\s+takiego\s+kodu|nie\s+rozpoznano|invalid|expired|not\s+valid|not\s+found|already\s+used|błędny\s+kod|nie\s+znaleziono|kod\s+nie\s+został)') {`n"
    ps .= "                    $st = 'invalid'`n"
    ps .= "                    $msg = ('Sklep odrzucił kod: ' + $diff.Substring(0, [Math]::Min(160, $diff.Length)))`n"
    ps .= "                }`n"
    ps .= "            }`n"
    ps .= "        }`n"
    ps .= "        if ($st -ne 'valid' -and $st -ne 'manual_needed') {`n"
    ps .= "            if ($c.requires_app) {`n"
    ps .= "                $st = 'condition_not_met'`n"
    ps .= "                $msg = 'Kod do aplikacji mobilnej — odrzucony w przeglądarce desktopowej (przetestuj w aplikacji sklepu).'`n"
    ps .= "            } elseif ($c.requires_newsletter -and -not $c.user_supplied) {`n"
    ps .= "                $st = 'condition_not_met'`n"
    ps .= "                $msg = 'Kod z newslettera — wymaga zapisu na newsletter (użyj przycisku E-mail, odbierz kod i przetestuj go w koszyku).'`n"
    ps .= "            } elseif ($spendShort) {`n"
    ps .= "                $st = 'condition_not_met'`n"
    ps .= "                $msg = ('Nie osiągnięto min. kwoty z regulaminu (' + [string]::Format('{0:F2}', $c.min_spend) + ' ' + $reqSpendCur + ' — koszyk miał ' + [string]::Format('{0:F2}', $spendActual) + ' ' + $spendActualCur + ').')`n"
    ps .= "            } elseif ($qtyShort) {`n"
    ps .= "                $st = 'condition_not_met'`n"
    ps .= "                $msg = ('Nie osiągnięto min. liczby sztuk z regulaminu (wymagane ' + $c.min_items + ' szt., w koszyku ok. ' + $qtyReached + ' szt.).')`n"
    ps .= "            } elseif ($c.non_sale_only -and $usedNonSaleFallback) {`n"
    ps .= "                $st = 'condition_not_met'`n"
    ps .= "                $msg = 'Kod dotyczy wyłącznie produktów nieprzecenionych — automat nie znalazł jednoznacznie produktu full-price.'`n"
    ps .= "            } elseif ($c.first_order -or $c.member_only) {`n"
    ps .= "                $st = 'condition_not_met'`n"
    ps .= "                $whyRule = if ($c.first_order -and $c.member_only) { 'pierwszego zamówienia oraz logowania/klubu' } elseif ($c.first_order) { 'pierwszego zamówienia / nowego konta' } else { 'zalogowanego konta / członkostwa w klubie' }`n"
    ps .= "                $msg = ('Zgodnie z regulaminem kod wymaga ' + $whyRule + ' — test gościa go nie spełnia.')`n"
    ps .= "            } elseif ($c.single_use) {`n"
    ps .= "                $st = 'condition_not_met'`n"
    ps .= "                $msg = 'Kod oznaczony jako jednorazowy/indywidualny — mógł zostać już użyty lub jest przypisany do konkretnego konta.'`n"
    ps .= "            }`n"
    ps .= "            if ($c.payment_method -and $msg -notmatch [regex]::Escape($c.payment_method)) { $msg += ' (Reguła płatności: ' + $c.payment_method + ')' }`n"
    ps .= "            if ($c.requires_newsletter -and $c.user_supplied -and $st -eq 'invalid') { $msg = 'Wklejony kod z newslettera został odrzucony przez sklep: ' + $msg }`n"
    ps .= "        }`n"
    ps .= "        Save-Res $c.idx $c.code $st $msg $sav $steps.ToArray()`n"
    ps .= "        if ($st -eq 'valid' -and $c.idx -lt $TotalCount) {`n"
    ps .= "            $remOk = [bool](Eval-JS $JsRemoveCpn)`n"
    ps .= "            if ($remOk) { Start-Sleep -Milliseconds 900 } else { $CartReady = $false }`n"
    ps .= "        }`n"
    ps .= "    }`n"
    ps .= "} finally {`n"
    ps .= "    try { $Ws.Dispose() } catch {}`n"
    ps .= "    try {`n"
    ps .= "        if ($BrowserProc -and -not $BrowserProc.HasExited) { & taskkill.exe /F /T /PID $BrowserProc.Id 2>$null | Out-Null }`n"
    ps .= "    } catch {}`n"
    ps .= "    Write-Atomic (Join-Path $WorkDir 'done.flag') 'ok'`n"
    ps .= "}`n"
    ps .= ""
    return StrReplace(ps, "__WORKDIR__", StrReplace(workDir, "'", "''"))
}
DekodujJsonString(raw) {
    s := StrReplace(raw, '\"', '"')
    s := StrReplace(s, "\\", "\")
    s := StrReplace(s, "\n", " ")
    s := StrReplace(s, "\r", "")
    s := StrReplace(s, "\t", " ")
    wyn := "", pos := 1
    while RegExMatch(s, "\\u([0-9A-Fa-f]{4})", &mu, pos) {
        wyn .= SubStr(s, pos, mu.Pos - pos)
        try {
            wyn .= Chr(Integer("0x" mu[1]))
        } catch {
            wyn .= mu[0]
        }
        pos := mu.Pos + mu.Len
    }
    return wyn . SubStr(s, pos)
}

WyciagnijPoleJson(jsonTxt, klucz) {
    if RegExMatch(jsonTxt, '"' klucz '"\s*:\s*"((?:\\.|[^"\\])*)"', &m)
        return DekodujJsonString(m[1])
    return ""
}

WyciagnijIntJson(jsonTxt, klucz) {
    if RegExMatch(jsonTxt, '"' klucz '"\s*:\s*(\d+)', &m)
        return Integer(m[1])
    return 0
}

WyciagnijTabliceJson(jsonTxt, klucz) {
    arr := []
    if RegExMatch(jsonTxt, '"' klucz '"\s*:\s*\[([^\]]*)\]', &m) {
        pos := 1
        while RegExMatch(m[1], '"((?:\\.|[^"\\])*)"', &ms, pos) {
            pos := ms.Pos + ms.Len
            s := DekodujJsonString(ms[1])
            arr.Push(s)
        }
    }
    return arr
}

ZwolnijPodgladWeryfikacji() {
    global pVerifyBmp
    if pVerifyBmp {
        try DllCall("gdiplus\GdipDisposeImage", "ptr", pVerifyBmp)
        pVerifyBmp := 0
    }
}

ZaladujPodgladWeryfikacjiDoRAM(jpgPath) {
    global pVerifyBmp, verifyThumbAnim
    if !FileExist(jpgPath)
        return
    f := 0
    try {
        f := FileOpen(jpgPath, "r -w")
        if !f
            return
        sz := f.Length
        if (sz <= 64 || sz > 10485760) {
            return
        }
        buf := Buffer(sz, 0)
        f.RawRead(buf, sz)
        f.Close()
        f := 0

        hMem := DllCall("GlobalAlloc", "uint", 0x0002, "uptr", sz, "ptr")
        if !hMem
            return
        pMem := DllCall("GlobalLock", "ptr", hMem, "ptr")
        if !pMem {
            DllCall("GlobalFree", "ptr", hMem)
            return
        }
        DllCall("RtlMoveMemory", "ptr", pMem, "ptr", buf.Ptr, "uptr", sz)
        DllCall("GlobalUnlock", "ptr", hMem)

        pStream := 0
        if (DllCall("ole32\CreateStreamOnHGlobal", "ptr", hMem, "int", 1, "ptr*", &pStream) = 0 && pStream) {
            pBmp := 0
            if (DllCall("gdiplus\GdipCreateBitmapFromStream", "ptr", pStream, "ptr*", &pBmp) = 0 && pBmp) {
                ZwolnijPodgladWeryfikacji()
                pVerifyBmp := pBmp
                verifyThumbAnim := 0.0
            }
            ObjRelease(pStream)
        } else {
            DllCall("GlobalFree", "ptr", hMem)
        }
    } finally {
        if IsObject(f) {
            try f.Close()
        }
    }
}

TikWeryfikacji() {
    global weryfWToku, weryfKat, weryfPid, weryfStatusTekst, weryfKrokTekst, weryfOdczytaneWyniki
    global weryfOstatniPodgladRozm, weryfOstatniPodgladCzas, weryfOstatniStateTekst
    global weryfBiezacyKod, weryfBiezacyIdx, weryfLacznie, listaKodow, wybranyKod, aktywneSort

    if (!weryfWToku || weryfKat = "") {
        SetTimer(TikWeryfikacji, 0)
        return
    }

    statePlik := weryfKat "\state.json"
    if FileExist(statePlik) {
        try {
            stTxt := FileRead(statePlik, "UTF-8")
            if (stTxt != "" && stTxt != weryfOstatniStateTekst) {
                weryfOstatniStateTekst := stTxt
                kod := WyciagnijPoleJson(stTxt, "code")
                krok := WyciagnijPoleJson(stTxt, "step")
                idx := WyciagnijIntJson(stTxt, "idx")
                tot := WyciagnijIntJson(stTxt, "total")
                if (kod != "") {
                    weryfBiezacyKod := kod
                    wybranyKod := kod
                    for c in listaKodow {
                        if (c.code = kod && c.status = "unverified")
                            c.status := "verifying"
                    }
                }
                if (idx > 0 && tot > 0) {
                    weryfBiezacyIdx := idx
                    weryfLacznie := tot
                    weryfStatusTekst := idx "/" tot
                }
                if (krok != "") {
                    weryfKrokTekst := krok
                    UstawStatusBazy(krok, PobierzPaleteMotywu().accent2)
                }
            }
        }
    }

    jpgPlik := weryfKat "\preview.jpg"
    if FileExist(jpgPlik) {
        try {
            tMod := FileGetTime(jpgPlik, "M")
            rSz := FileGetSize(jpgPlik)
            if (rSz > 64 && (tMod != weryfOstatniPodgladCzas || rSz != weryfOstatniPodgladRozm)) {
                weryfOstatniPodgladCzas := tMod
                weryfOstatniPodgladRozm := rSz
                ZaladujPodgladWeryfikacjiDoRAM(jpgPlik)
            }
        }
    }

    Loop Files, weryfKat "\res_*.json" {
        if weryfOdczytaneWyniki.Has(A_LoopFileName)
            continue
        try {
            rTxt := FileRead(A_LoopFileFullPath, "UTF-8")
            if (rTxt = "")
                continue
            weryfOdczytaneWyniki[A_LoopFileName] := true
            rKod := WyciagnijPoleJson(rTxt, "code")
            rSt := WyciagnijPoleJson(rTxt, "status")
            rMsg := WyciagnijPoleJson(rTxt, "message")
            rSav := WyciagnijPoleJson(rTxt, "savings")
            rSteps := WyciagnijTabliceJson(rTxt, "steps")
            for c in listaKodow {
                if (c.code = rKod) {
                    c.status := (rSt != "") ? rSt : "invalid"
                    c.verifyMessage := rMsg
                    c.verifySavings := rSav
                    c.verifyStepsDone := rSteps
                }
            }
            if (rSt = "valid") {
                aktywneSort := "status"
                OdtworzDzwiekUI("update")
                LogujZdarzenie("OK", "Kod " . rKod . ": " . rMsg . (rSav != "" ? " (" . rSav . ")" : ""))
                PokazHUD("DZIAŁA: " . rKod . (rSav != "" ? " (" . rSav . ")" : ""), 0xFF34D399)
            } else if (rSt = "condition_not_met" || rSt = "manual_needed") {
                LogujZdarzenie("WARN", "Kod " rKod ": " rMsg)
            } else {
                LogujZdarzenie("VERIFY", "Kod " rKod ": " rMsg)
            }
        }
    }

    donePlik := weryfKat "\done.flag"
    zakonczono := FileExist(donePlik) || (weryfPid && !ProcessExist(weryfPid))
    if zakonczono {
        SetTimer(TikWeryfikacji, 0)
        errDone := ""
        if FileExist(donePlik) {
            try {
                dTxt := Trim(FileRead(donePlik, "UTF-8"))
                if (SubStr(dTxt, 1, 4) = "err:")
                    errDone := SubStr(dTxt, 5)
            }
        }
        for c in listaKodow {
            if (c.status = "verifying")
                c.status := "unverified"
        }
        weryfWToku := false
        weryfPid := 0
        weryfStatusTekst := "Zakończono"
        if (errDone != "") {
            LogujZdarzenie("ERR", "Weryfikator: " errDone)
            UstawStatusBazy("Błąd weryfikacji: " errDone, 0xFFF43F5E)
        } else {
            dzialajace := 0
            for c in listaKodow {
                if (c.status = "valid")
                    dzialajace += 1
            }
            kol := (dzialajace > 0) ? 0xFF34D399 : PobierzPaleteMotywu().accent2
            UstawStatusBazy("Weryfikacja zakończona • Działających kodów: " dzialajace " / " listaKodow.Length, kol)
            PokazHUD("Weryfikacja zakończona (działa: " dzialajace ")", kol)
            LogujZdarzenie("OK", "Zakończono weryfikację — działających kodów: " dzialajace)
        }
        katDoUsuniecia := weryfKat
        weryfKat := ""
        if (katDoUsuniecia != "" && DirExist(katDoUsuniecia))
            SetTimer(() => UsunFolderWeryfikacji(katDoUsuniecia), -1200)
    }
}

UsunFolderWeryfikacji(dirPath) {
    if (dirPath != "" && DirExist(dirPath)) {
        try DirDelete(dirPath, true)
    }
}

; ============================================================
; OPCJE, REJESTR WINDOWS I STEROWANIE OKNEM
; ============================================================
PrzelaczOpcje(ktora) {
    global optAiTryb, optAiWeb, optWszystkieStrony, optLaczDuplikaty, optWidocznaPrzegl, optAutoUpdate, optAutostart, optHud, optDzwiekiUI
    stan := false
    opis := ""
    switch ktora {
        case "ai":
            optAiTryb := !optAiTryb
            stan := optAiTryb
            opis := "Wykrywanie kuponów przez AI"
            if (optAiTryb && !CzyAiGotowe()) {
                OtworzKonfiguratorAI()
            }
        case "aiweb":
            optAiWeb := !optAiWeb
            stan := optAiWeb
            opis := "AI Szukaj w sieci + Przeglądarka CDP"
        case "wszystkie":
            optWszystkieStrony := !optWszystkieStrony
            stan := optWszystkieStrony
            opis := "Wszystkie strony (portale + wyszukiwarki)"
        case "duplikaty":
            optLaczDuplikaty := !optLaczDuplikaty
            stan := optLaczDuplikaty
            opis := "Łączenie duplikatów"
            PrzeliczListeKodow()
        case "przegl":
            optWidocznaPrzegl := !optWidocznaPrzegl
            stan := optWidocznaPrzegl
            opis := "Widoczna przeglądarka"
        case "autoupdate":
            optAutoUpdate := !optAutoUpdate
            stan := optAutoUpdate
            opis := "Automatyczne sprawdzanie aktualizacji"
        case "autostart":
            optAutostart := !optAutostart
            stan := optAutostart
            SynchronizujAutostart()
            opis := "Autostart z Windows (/tray)"
        case "hud":
            optHud := !optHud
            stan := optHud
            opis := "Powiadomienia HUD"
            if !optHud
                UkryjHUDNatychmiast()
            else
                PokazHUD("Powiadomienia HUD: ON", 0xFF34D399)
        case "dzwieki":
            optDzwiekiUI := !optDzwiekiUI
            stan := optDzwiekiUI
            opis := "Efekty dźwiękowe UI"
    }
    if (ktora != "dzwieki" || optDzwiekiUI)
        OdtworzDzwiekUI(stan ? "on" : "off")
    OdswiezMenuTray()
    ZaplanujZapisUstawien()
    if (opis != "")
        LogujZdarzenie("OK", opis ": " (stan ? "ON" : "OFF"))
}

OdswiezMenuTray() {
    global APP_TITLE, optHud, optDzwiekiUI, optAutoUpdate, optUpdateZrodlo, optAutostart, menuHud, menuDzwieki, menuAutoUpd, menuUpdSrc, menuAutostart, listaKodow
    optHud ? A_TrayMenu.Check(menuHud) : A_TrayMenu.Uncheck(menuHud)
    optDzwiekiUI ? A_TrayMenu.Check(menuDzwieki) : A_TrayMenu.Uncheck(menuDzwieki)
    optAutoUpdate ? A_TrayMenu.Check(menuAutoUpd) : A_TrayMenu.Uncheck(menuAutoUpd)
    (optUpdateZrodlo = "github") ? A_TrayMenu.Check(menuUpdSrc) : A_TrayMenu.Uncheck(menuUpdSrc)
    optAutostart ? A_TrayMenu.Check(menuAutostart) : A_TrayMenu.Uncheck(menuAutostart)
    updTag := (optUpdateZrodlo = "github") ? "GH" : "ZIP"
    edTag := ""
    tip := APP_TITLE edTag " • " updTag " • Kody: " listaKodow.Length
    A_IconTip := SubStr(tip, 1, 125)
}

WczytajUstawienia() {
    global regUstawienia, optAiTryb, optAiWeb, optAiCdp, optAiCdpFetch, aiProvider, aiApiKey, aiModel, aiBaseUrl
    global optWszystkieStrony, optLaczDuplikaty, optWidocznaPrzegl, optAutoUpdate, optUpdateZrodlo, optAutostart
    global optHud, optDzwiekiUI, optMotyw, customAccent1, customAccent2, customStyl, customPrzezr
    global ostatnieSklepy, oknoZmaksymalizowane, winBazX, winBazY, winMaPozycje

    try optAiTryb := (Integer(RegRead(regUstawienia, "AiTryb")) = 1)
    try optAiWeb := (Integer(RegRead(regUstawienia, "AiWebSearch")) = 1)
    try optAiCdp := (Integer(RegRead(regUstawienia, "AiCdpAssist")) = 1)
    try optAiCdpFetch := (Integer(RegRead(regUstawienia, "AiCdpFetch")) = 1)
    try aiProvider := StrLower(Trim(RegRead(regUstawienia, "AiProvider")))
    try {
        encKey := Trim(RegRead(regUstawienia, "AiApiKeyDpapi"))
        if (encKey != "") {
            aiApiKey := Trim(OdszyfrujDPAPI(encKey))
        }
    }
    if (aiApiKey = "") {
        try {
            legKey := Trim(RegRead(regUstawienia, "AiApiKey"))
            if (legKey != "") {
                aiApiKey := legKey
                encMig := SzyfrujDPAPI(legKey)
                if (encMig != "") {
                    RegWrite(encMig, "REG_SZ", regUstawienia, "AiApiKeyDpapi")
                    try RegDelete(regUstawienia, "AiApiKey")
                }
            }
        }
    }
    try aiModel := Trim(RegRead(regUstawienia, "AiModel"))
    try aiBaseUrl := Trim(RegRead(regUstawienia, "AiBaseUrl"))
    if (aiProvider != "gemini" && aiProvider != "openai" && aiProvider != "groq" && aiProvider != "openrouter" && aiProvider != "ollama" && aiProvider != "custom") {
        aiProvider := "gemini"
    }
    if (aiModel = "" || (aiProvider = "gemini" && aiApiKey = "" && RegExMatch(aiModel, "i)^gemini-(?:1\.|2\.0|2\.5)"))) {
        aiModel := PobierzDomyslnyModelAI(aiProvider)
    }
    try optWszystkieStrony := (Integer(RegRead(regUstawienia, "WszystkieStrony")) = 1)
    try optLaczDuplikaty := (Integer(RegRead(regUstawienia, "LaczDuplikaty")) = 1)
    try optWidocznaPrzegl := (Integer(RegRead(regUstawienia, "WidocznaPrzegl")) = 1)
    try optAutoUpdate := (Integer(RegRead(regUstawienia, "AutoUpdate")) = 1)
    try {
        uSrc := StrLower(Trim(RegRead(regUstawienia, "UpdateZrodlo")))
        if (uSrc = "zip" || uSrc = "github") {
            optUpdateZrodlo := uSrc
        }
    }
    try RegDelete(regUstawienia, "GithubRepo")
    try optAutostart := (Integer(RegRead(regUstawienia, "Autostart")) = 1)
    global newsletterEmail, newsletterWebmail, newsletterWebmailUrl, optNewsletterAssist
    try optHud := (Integer(RegRead(regUstawienia, "PokazHUD")) = 1)
    try optDzwiekiUI := (Integer(RegRead(regUstawienia, "DzwiekiUI")) = 1)
    try {
        encMail := Trim(RegRead(regUstawienia, "NewsletterEmailDpapi"))
        if (encMail != "") {
            newsletterEmail := Trim(OdszyfrujDPAPI(encMail))
        }
    }
    try RegDelete(regUstawienia, "NewsletterEmail")
    try {
        wm := StrLower(Trim(RegRead(regUstawienia, "NewsletterWebmail")))
        if (wm = "gmail" || wm = "outlook" || wm = "wp" || wm = "onet" || wm = "interia" || wm = "proton" || wm = "custom") {
            newsletterWebmail := wm
        }
    }
    try {
        wmu := Trim(RegRead(regUstawienia, "NewsletterWebmailUrl"))
        if (wmu != "" && CzyBezpiecznyPublicznyUrl(wmu)) {
            newsletterWebmailUrl := wmu
        }
    }
    try optNewsletterAssist := (Integer(RegRead(regUstawienia, "NewsletterAssist")) = 1)
    try optMotyw := RegRead(regUstawienia, "Motyw")
    try customAccent1 := 0xFF000000 | (Integer(RegRead(regUstawienia, "CustomAccent1")) & 0xFFFFFF)
    try customAccent2 := 0xFF000000 | (Integer(RegRead(regUstawienia, "CustomAccent2")) & 0xFFFFFF)
    try customStyl := Clamp(Integer(RegRead(regUstawienia, "CustomStyl")), 1, 3)
    try customPrzezr := Clamp(Integer(RegRead(regUstawienia, "CustomPrzezr")), 0, 55)
    try oknoZmaksymalizowane := (Integer(RegRead(regUstawienia, "WinMax")) = 1)
    try {
        wxReg := Integer(RegRead(regUstawienia, "WinX"))
        wyReg := Integer(RegRead(regUstawienia, "WinY"))
        if (wxReg > -10000 && wyReg > -10000) {
            winBazX := wxReg, winBazY := wyReg, winMaPozycje := true
        }
    }
    try {
        sklepyStr := Trim(RegRead(regUstawienia, "OstatnieSklepy"))
        if (sklepyStr != "") {
            wczyt := []
            for s in StrSplit(sklepyStr, "|") {
                st := Trim(s)
                if (st != "" && wczyt.Length < 8)
                    wczyt.Push(st)
            }
            if (wczyt.Length > 0)
                ostatnieSklepy := wczyt
        }
    }
    if (optMotyw != "emerald" && optMotyw != "crimson" && optMotyw != "arctic" && optMotyw != "custom")
        optMotyw := "aurora"
}

ZaplanujZapisUstawien() {
    SetTimer(ZapiszUstawienia, -300)
}

ZapiszUstawienia() {
    global regUstawienia, optAiTryb, optAiWeb, optAiCdp, optAiCdpFetch, aiProvider, aiApiKey, aiModel, aiBaseUrl
    global optWszystkieStrony, optLaczDuplikaty, optWidocznaPrzegl, optAutoUpdate, optUpdateZrodlo, optAutostart
    global optHud, optDzwiekiUI, optMotyw, customAccent1, customAccent2, customStyl, customPrzezr
    global ostatnieSklepy, oknoZmaksymalizowane, winBazX, winBazY, winMaPozycje
    SetTimer(ZapiszUstawienia, 0)
    try {
        RegWrite(optAiTryb ? 1 : 0, "REG_DWORD", regUstawienia, "AiTryb")
        RegWrite(optAiWeb ? 1 : 0, "REG_DWORD", regUstawienia, "AiWebSearch")
        RegWrite(optAiCdp ? 1 : 0, "REG_DWORD", regUstawienia, "AiCdpAssist")
        RegWrite(optAiCdpFetch ? 1 : 0, "REG_DWORD", regUstawienia, "AiCdpFetch")
        RegWrite(aiProvider, "REG_SZ", regUstawienia, "AiProvider")
        if (aiApiKey != "") {
            encSave := SzyfrujDPAPI(aiApiKey)
            if (encSave != "") {
                RegWrite(encSave, "REG_SZ", regUstawienia, "AiApiKeyDpapi")
                try RegDelete(regUstawienia, "AiApiKey")
            }
        } else {
            try RegDelete(regUstawienia, "AiApiKeyDpapi")
            try RegDelete(regUstawienia, "AiApiKey")
        }
        RegWrite(aiModel, "REG_SZ", regUstawienia, "AiModel")
        RegWrite(aiBaseUrl, "REG_SZ", regUstawienia, "AiBaseUrl")
        RegWrite(optWszystkieStrony ? 1 : 0, "REG_DWORD", regUstawienia, "WszystkieStrony")
        RegWrite(optLaczDuplikaty ? 1 : 0, "REG_DWORD", regUstawienia, "LaczDuplikaty")
        RegWrite(optWidocznaPrzegl ? 1 : 0, "REG_DWORD", regUstawienia, "WidocznaPrzegl")
        RegWrite(optAutoUpdate ? 1 : 0, "REG_DWORD", regUstawienia, "AutoUpdate")
        RegWrite(optUpdateZrodlo, "REG_SZ", regUstawienia, "UpdateZrodlo")
        RegWrite(optAutostart ? 1 : 0, "REG_DWORD", regUstawienia, "Autostart")
        global newsletterEmail, newsletterWebmail, newsletterWebmailUrl, optNewsletterAssist
        RegWrite(optHud ? 1 : 0, "REG_DWORD", regUstawienia, "PokazHUD")
        RegWrite(optDzwiekiUI ? 1 : 0, "REG_DWORD", regUstawienia, "DzwiekiUI")
        if (newsletterEmail != "") {
            encM := SzyfrujDPAPI(newsletterEmail)
            if (encM != "") {
                RegWrite(encM, "REG_SZ", regUstawienia, "NewsletterEmailDpapi")
                try RegDelete(regUstawienia, "NewsletterEmail")
            }
        } else {
            try RegDelete(regUstawienia, "NewsletterEmailDpapi")
            try RegDelete(regUstawienia, "NewsletterEmail")
        }
        RegWrite(newsletterWebmail, "REG_SZ", regUstawienia, "NewsletterWebmail")
        RegWrite(newsletterWebmailUrl, "REG_SZ", regUstawienia, "NewsletterWebmailUrl")
        RegWrite(optNewsletterAssist ? 1 : 0, "REG_DWORD", regUstawienia, "NewsletterAssist")
        RegWrite(optMotyw, "REG_SZ", regUstawienia, "Motyw")
        RegWrite(customAccent1 & 0xFFFFFF, "REG_DWORD", regUstawienia, "CustomAccent1")
        RegWrite(customAccent2 & 0xFFFFFF, "REG_DWORD", regUstawienia, "CustomAccent2")
        RegWrite(customStyl, "REG_DWORD", regUstawienia, "CustomStyl")
        RegWrite(customPrzezr, "REG_DWORD", regUstawienia, "CustomPrzezr")
        RegWrite(oknoZmaksymalizowane ? 1 : 0, "REG_DWORD", regUstawienia, "WinMax")
        if winMaPozycje {
            RegWrite(String(winBazX), "REG_SZ", regUstawienia, "WinX")
            RegWrite(String(winBazY), "REG_SZ", regUstawienia, "WinY")
        }
        sStr := ""
        for i, s in ostatnieSklepy
            sStr .= (i > 1 ? "|" : "") s
        RegWrite(sStr, "REG_SZ", regUstawienia, "OstatnieSklepy")
    }
}

ObliczWycentrowanyRozmiarOkna(&outX, &outY, &outW, &outH) {
    global okno, stdW, stdH, scale
    hMon := DllCall("MonitorFromWindow", "ptr", okno.Hwnd, "uint", 2, "ptr")
    wL := 0, wT := 0, wR := A_ScreenWidth, wB := A_ScreenHeight
    if hMon {
        mi := Buffer(40, 0)
        NumPut("uint", 40, mi, 0)
        if DllCall("GetMonitorInfoW", "ptr", hMon, "ptr", mi) {
            wL := NumGet(mi, 20, "int"), wT := NumGet(mi, 24, "int")
            wR := NumGet(mi, 28, "int"), wB := NumGet(mi, 32, "int")
        }
    }
    monW := Max(900, wR - wL)
    monH := Max(680, wB - wT)
    outW := Clamp(stdW, Round(920 * scale), Round(monW * 0.94))
    outH := Clamp(stdH, Round(680 * scale), Round(monH * 0.92))
    outX := wL + Round((monW - outW) * 0.5)
    outY := wT + Round((monH - outH) * 0.5)
}

UstawNormalnyPlacementOkna() {
    global okno, winBazX, winBazY, winMaPozycje
    ObliczWycentrowanyRozmiarOkna(&cx, &cy, &cw, &ch)
    if !winMaPozycje {
        winBazX := cx, winBazY := cy, winMaPozycje := true
    }
    wp := Buffer(44, 0)
    NumPut("uint", 44, wp, 0)
    if DllCall("GetWindowPlacement", "ptr", okno.Hwnd, "ptr", wp) {
        NumPut("int", winBazX, wp, 28)
        NumPut("int", winBazY, wp, 32)
        NumPut("int", winBazX + cw, wp, 36)
        NumPut("int", winBazY + ch, wp, 40)
        DllCall("SetWindowPlacement", "ptr", okno.Hwnd, "ptr", wp)
    }
}

PrzelaczMaksymalizacjeOkna() {
    global okno, oknoOtwarte, oknoZminimalizowane, oknoZmaksymalizowane, winBazX, winBazY, winMaPozycje, scale
    if (!oknoOtwarte || oknoZminimalizowane)
        return
    if (oknoZmaksymalizowane || DllCall("IsZoomed", "ptr", okno.Hwnd)) {
        UstawNormalnyPlacementOkna()
        try WinRestore(okno.Hwnd)
    } else {
        try {
            WinGetPos(&wx, &wy, &ww, &wh, okno.Hwnd)
            if (ww >= Round(860 * scale) && wh >= Round(640 * scale)) {
                winBazX := wx, winBazY := wy, winMaPozycje := true
            }
        }
        try WinMaximize(okno.Hwnd)
    }
}

MinimalizujNaPasek() {
    global okno, oknoOtwarte, oknoZminimalizowane, oknoZmaksymalizowane, winAnimTryb, winAnimT
    global winBazX, winBazY, winMaPozycje, lastWinY, animLastTime, ostatniInterwalAnim, modalTryb
    if (modalTryb != "")
        ZamknijModalOverlay(true, true)
    if (!oknoOtwarte || oknoZminimalizowane || winAnimTryb = "minimize" || winAnimTryb = "kill")
        return
    if !oknoZmaksymalizowane {
        try {
            WinGetPos(&wx, &wy, , , okno.Hwnd)
            winBazX := wx, winBazY := wy, winMaPozycje := true
        }
    }
    RenderUI()
    lastWinY := -99999
    winAnimTryb := "minimize"
    winAnimT := 0.0
    animLastTime := PobierzCzasSek()
    UstawSzybkiTimer(true)
    ostatniInterwalAnim := 7
    SetTimer(AnimTick, 7)
}

SchowajDoTla(natychmiast := false) {
    global okno, oknoOtwarte, oknoZminimalizowane, oknoZmaksymalizowane, winAnimTryb, winAnimT
    global winBazX, winBazY, winMaPozycje, lastWinY, animLastTime, hoveredId, ostatniInterwalAnim, modalTryb
    if (modalTryb != "")
        ZamknijModalOverlay(true, true)
    if (!oknoOtwarte || winAnimTryb = "kill")
        return
    if (natychmiast || oknoZminimalizowane) {
        SetTimer(AnimTick, 0)
        if (winMaPozycje && !oknoZminimalizowane && !oknoZmaksymalizowane)
            PrzesunOknoSzybko(okno.Hwnd, winBazX, winBazY)
        try okno.Hide()
        UstawAlfaOknaSzybko(okno.Hwnd, PobierzDoceloweAlfaOkna())
        oknoOtwarte := false, oknoZminimalizowane := false, winAnimTryb := "idle", winAnimT := 0.0, hoveredId := ""
        UstawSzybkiTimer(false)
        return
    }
    if (winAnimTryb != "close") {
        if !DllCall("IsZoomed", "ptr", okno.Hwnd) {
            try {
                WinGetPos(&wx, &wy, , , okno.Hwnd)
                winBazX := wx, winBazY := wy, winMaPozycje := true
            }
        }
        RenderUI()
        lastWinY := -99999
        winAnimTryb := "close"
        winAnimT := 0.0
        animLastTime := PobierzCzasSek()
        UstawSzybkiTimer(true)
        ostatniInterwalAnim := 7
        SetTimer(AnimTick, 7)
    }
}

ZabijProcesNatychmiast(natychmiast := true) {
    global okno, oknoOtwarte, oknoZminimalizowane, winAnimTryb, winAnimT
    global winBazX, winBazY, winMaPozycje, lastWinY, animLastTime, ostatniInterwalAnim, zapisanoPrzyWyjsciu
    ZatrzymajZadania()
    SetTimer(HudTick, 0)

    if (!natychmiast && oknoOtwarte && !oknoZminimalizowane && winAnimTryb != "kill") {
        if !DllCall("IsZoomed", "ptr", okno.Hwnd) {
            try {
                WinGetPos(&wx, &wy, , , okno.Hwnd)
                winBazX := wx, winBazY := wy, winMaPozycje := true
            }
        }
        lastWinY := -99999
        winAnimTryb := "kill"
        winAnimT := 0.0
        animLastTime := PobierzCzasSek()
        UstawSzybkiTimer(true)
        ostatniInterwalAnim := 7
        SetTimer(AnimTick, 7)
        return
    }

    oknoOtwarte := false
    oknoZminimalizowane := false
    SetTimer(AnimTick, 0)
    try okno.Hide()
    A_IconHidden := true
    zapisanoPrzyWyjsciu := true
    ZapiszUstawienia()
    ExitApp()
}

PrzeladujAplikacje() {
    ZapiszUstawienia()
    try {
        if A_IsCompiled
            Run('"' A_ScriptFullPath '" /reload')
        else
            Run('"' A_AhkPath '" ' BudujArgumentySkryptu(A_ScriptFullPath, "/reload"))
    }
    ExitApp()
}

CzyZminimalizowane(hwnd) {
    try return (WinGetMinMax(hwnd) = -1)
    return false
}

SprawdzWidocznoscPozycjiOkna() {
    global winBazX, winBazY, stdW, stdH, winMaPozycje
    if !winMaPozycje
        return
    try {
        midX := winBazX + (stdW // 2)
        midY := winBazY + (stdH // 2)
        widoczne := false
        Loop MonitorGetCount() {
            MonitorGetWorkArea(A_Index, &wL, &wT, &wR, &wB)
            if (midX >= wL && midX <= wR && midY >= wT && midY <= wB) {
                widoczne := true
                break
            }
        }
        if !widoczne
            winMaPozycje := false
    }
}

PokazOknoPlynnie(aktywuj := true) {
    global okno, poleSklep, oknoOtwarte, oknoZminimalizowane, oknoZmaksymalizowane, winAnimTryb, winAnimT
    global winBazX, winBazY, stdW, stdH, winMaPozycje, lastWinY, animLastTime, scale, ostatniInterwalAnim, uiReveal

    UstawSzybkiTimer(true)
    animLastTime := PobierzCzasSek()
    lastWinY := -99999
    showPrefix := aktywuj ? "Restore" : "NA"

    if !oknoOtwarte {
        SprawdzWidocznoscPozycjiOkna()
        oknoOtwarte := true
        oknoZminimalizowane := false
        UstawAlfaOknaSzybko(okno.Hwnd, 0)
        if oknoZmaksymalizowane {
            UstawNormalnyPlacementOkna()
            okno.Show(aktywuj ? "Maximize" : "Maximize NA")
        } else if winMaPozycje {
            okno.Show(showPrefix " x" winBazX " y" (winBazY + Round(26 * scale)) " w" stdW " h" stdH)
        } else {
            okno.Show(showPrefix " w" stdW " h" stdH)
            try {
                WinGetPos(&wx, &wy, , , okno.Hwnd)
                winBazX := wx, winBazY := wy, winMaPozycje := true
                PrzesunOknoSzybko(okno.Hwnd, winBazX, winBazY + Round(26 * scale))
            }
        }
        ZastosujIkoneOkna(okno.Hwnd)
        if aktywuj {
            try ControlFocus(poleSklep.Hwnd)
        }
        RenderUI()
        winAnimTryb := "open"
        winAnimT := 0.0
        uiReveal := 0.0
        ostatniInterwalAnim := 7
        SetTimer(AnimTick, 7)
    } else if (oknoZminimalizowane || CzyZminimalizowane(okno.Hwnd)) {
        oknoZminimalizowane := false
        UstawAlfaOknaSzybko(okno.Hwnd, 0)
        if oknoZmaksymalizowane {
            UstawNormalnyPlacementOkna()
            okno.Show(aktywuj ? "Maximize" : "Maximize NA")
        } else {
            if aktywuj {
                try WinRestore(okno.Hwnd)
            } else {
                try okno.Show("NA")
            }
            if !winMaPozycje {
                try {
                    WinGetPos(&wx, &wy, , , okno.Hwnd)
                    winBazX := wx, winBazY := wy, winMaPozycje := true
                }
            }
            PrzesunOknoSzybko(okno.Hwnd, winBazX, winBazY + Round(40 * scale))
        }
        RenderUI()
        winAnimTryb := "restore"
        winAnimT := 0.0
        uiReveal := 0.0
        ostatniInterwalAnim := 7
        SetTimer(AnimTick, 7)
    } else {
        if (winAnimTryb = "close" || winAnimTryb = "minimize") {
            winAnimTryb := "open"
            winAnimT := Max(0.0, 1.0 - winAnimT)
        }
        ostatniInterwalAnim := 7
        SetTimer(AnimTick, 7)
    }
    if aktywuj {
        try WinActivate(okno.Hwnd)
    }
}

AnimTick() {
    global okno, oknoOtwarte, oknoZminimalizowane, oknoZmaksymalizowane, oknoPrzeciagane, winAnimTryb, winAnimT
    global winBazX, winBazY, winMaPozycje, animLastTime, scale, clickPulse, themeMix, uiReveal
    global statusAnim, scanVis, scanPhase, logEntryAnim, verifyThumbAnim, logScroll, animLogScroll
    global kodyScroll, animKodyScroll, skanWToku, weryfWToku
    global modalTryb, modalZamykanie, modalAnim, modalHoverId, modalHoverAnim, modalHitboxes, poleSklep
    global bazaStatusKolor, animStatusKolor, modC1, modC2, modAnimC1, modAnimC2, modPrzezr, modAnimPrzezr
    global updAnimTryb, updAnimT, updAnimPhase, updVis, autoUpdateWToku
    global mouseLX, mouseLY, smoothMouseX, smoothMouseY, cursorGlowAlpha, uiW, uiH
    global wavePhase, auroraPhase, animTgl, velTgl, animHover, hoveredId, ostatniInterwalAnim
    global optAiTryb, optAiWeb, optWszystkieStrony, optLaczDuplikaty, optWidocznaPrzegl, optHud, optDzwiekiUI, optAutoUpdate, aiEditsWidoczne, aiTestTask

    if (!oknoOtwarte || oknoZminimalizowane || oknoPrzeciagane) {
        SetTimer(AnimTick, 0)
        UstawSzybkiTimer(false)
        return
    }

    teraz := PobierzCzasSek()
    dt := Clamp(teraz - animLastTime, 0.002, 0.033)
    animLastTime := teraz

    if (winAnimTryb = "open" || winAnimTryb = "restore") {
        czasTrwania := (winAnimTryb = "restore") ? 0.20 : 0.18
        dystans := (winAnimTryb = "restore") ? 40.0 : 26.0
        winAnimT := Min(1.0, winAnimT + dt / czasTrwania)
        eased := 1.0 - (1.0 - winAnimT) ** 4
        if (winMaPozycje && !oknoZmaksymalizowane)
            PrzesunOknoSzybko(okno.Hwnd, winBazX, winBazY + Round(dystans * scale * (1.0 - eased)))
        docAlfa := PobierzDoceloweAlfaOkna()
        if (winAnimT >= 0.995) {
            winAnimT := 1.0, winAnimTryb := "idle"
            if (winMaPozycje && !oknoZmaksymalizowane)
                PrzesunOknoSzybko(okno.Hwnd, winBazX, winBazY)
            UstawAlfaOknaSzybko(okno.Hwnd, docAlfa)
        } else {
            UstawAlfaOknaSzybko(okno.Hwnd, Round(Min(1.0, eased * 1.12) * docAlfa))
            return
        }
    } else if (winAnimTryb = "minimize") {
        docAlfa := PobierzDoceloweAlfaOkna()
        winAnimT := Min(1.0, winAnimT + dt / 0.17)
        eased := winAnimT * winAnimT * (3.0 - 2.0 * winAnimT)
        if (winMaPozycje && !oknoZmaksymalizowane)
            PrzesunOknoSzybko(okno.Hwnd, winBazX, winBazY + Round(56 * scale * eased))
        UstawAlfaOknaSzybko(okno.Hwnd, Max(0, Round((1.0 - eased) * docAlfa)))
        if (winAnimT >= 0.995) {
            winAnimT := 1.0, winAnimTryb := "idle", oknoZminimalizowane := true
            SetTimer(AnimTick, 0)
            UstawSzybkiTimer(false)
            try WinMinimize(okno.Hwnd)
            UstawAlfaOknaSzybko(okno.Hwnd, docAlfa)
        }
        return
    } else if (winAnimTryb = "close") {
        docAlfa := PobierzDoceloweAlfaOkna()
        winAnimT := Min(1.0, winAnimT + dt / 0.16)
        eased := winAnimT * winAnimT * (3.0 - 2.0 * winAnimT)
        if (winMaPozycje && !oknoZmaksymalizowane)
            PrzesunOknoSzybko(okno.Hwnd, winBazX, winBazY + Round(28 * scale * eased))
        UstawAlfaOknaSzybko(okno.Hwnd, Max(0, Round((1.0 - eased) * docAlfa)))
        if (winAnimT >= 0.995) {
            winAnimT := 0.0, winAnimTryb := "idle"
            try okno.Hide()
            if (winMaPozycje && !oknoZmaksymalizowane)
                PrzesunOknoSzybko(okno.Hwnd, winBazX, winBazY)
            UstawAlfaOknaSzybko(okno.Hwnd, docAlfa)
            oknoOtwarte := false, oknoZminimalizowane := false, hoveredId := ""
            SetTimer(AnimTick, 0)
            UstawSzybkiTimer(false)
        }
        return
    } else if (winAnimTryb = "kill") {
        docAlfa := PobierzDoceloweAlfaOkna()
        winAnimT := Min(1.0, winAnimT + dt / 0.14)
        eased := winAnimT * winAnimT * (3.0 - 2.0 * winAnimT)
        if (winMaPozycje && !oknoZmaksymalizowane)
            PrzesunOknoSzybko(okno.Hwnd, winBazX, winBazY + Round(32 * scale * eased))
        UstawAlfaOknaSzybko(okno.Hwnd, Max(0, Round((1.0 - eased) * docAlfa)))
        if (winAnimT >= 0.995) {
            winAnimTryb := "idle"
            ZabijProcesNatychmiast(true)
        }
        return
    }

    if (uiReveal < 1.0)
        uiReveal := Min(1.0, uiReveal + dt * 3.8)
    if (themeMix < 1.0)
        themeMix := Min(1.0, themeMix + dt * 3.8)
    if (clickPulse > 0.0)
        clickPulse := Max(0.0, clickPulse - dt * 3.4)
    if (statusAnim < 1.0)
        statusAnim := Min(1.0, statusAnim + dt * 6.0)
    if (logEntryAnim < 1.0)
        logEntryAnim := Min(1.0, logEntryAnim + dt * 5.6)
    if (verifyThumbAnim < 1.0)
        verifyThumbAnim := Min(1.0, verifyThumbAnim + dt * 4.6)

    celScan := (skanWToku || weryfWToku) ? 1.0 : 0.0
    if (scanVis != celScan) {
        sDiff := celScan - scanVis
        scanVis := (Abs(sDiff) < 0.003) ? celScan : (scanVis + sDiff * (1.0 - Exp(-12.0 * dt)))
    }
    if (scanVis > 0.003) {
        scanPhase += dt * 0.78
        if (scanPhase >= 1.0)
            scanPhase -= Floor(scanPhase)
    }

    statusKolRuch := false
    if (animStatusKolor != bazaStatusKolor) {
        nowySK := MieszajKolor(animStatusKolor, bazaStatusKolor, 1.0 - Exp(-12.0 * dt))
        if (nowySK = animStatusKolor)
            animStatusKolor := bazaStatusKolor
        else {
            animStatusKolor := nowySK
            statusKolRuch := true
        }
    }

    modalRuch := false
    if (modalTryb != "") {
        if modalZamykanie {
            modalAnim := Max(0.0, modalAnim - dt * 6.2)
            modalRuch := true
            if (modalAnim <= 0.005) {
                modalTryb := "", modalZamykanie := false, modalAnim := 0.0
                modalHoverId := "", modalHoverAnim := Map(), modalHitboxes := []
                try DllCall("ShowWindow", "ptr", poleSklep.Hwnd, "int", 5)
                try DllCall("RedrawWindow", "ptr", poleSklep.Hwnd, "ptr", 0, "ptr", 0, "uint", 0x0185)
            }
        } else {
            if (modalAnim < 1.0) {
                modalAnim := Min(1.0, modalAnim + dt * 5.4), modalRuch := true
            }
            if (modalTryb = "ai" && modalAnim >= 0.90 && !aiEditsWidoczne) {
                UstawWidocznoscPolAI(true)
            }
            if (modalTryb = "newsletter" && modalAnim >= 0.90 && !nlEditsWidoczne) {
                UstawWidocznoscPolNL(true)
            }
            if (modalTryb = "feedback" && modalAnim >= 0.90 && !fbEditsWidoczne) {
                UstawWidocznoscPolFB(true)
            }
            if (modalTryb = "feedback" && IsObject(fbAiTask)) {
                modalRuch := true
            }
            if (modalTryb = "ai" && IsObject(aiTestTask)) {
                modalRuch := true
            }
            colLerp := 1.0 - Exp(-14.0 * dt)
            if (modAnimC1 != modC1) {
                n1 := MieszajKolor(modAnimC1, modC1, colLerp)
                modAnimC1 := (n1 = modAnimC1) ? modC1 : n1, modalRuch := true
            }
            if (modAnimC2 != modC2) {
                n2 := MieszajKolor(modAnimC2, modC2, colLerp)
                modAnimC2 := (n2 = modAnimC2) ? modC2 : n2, modalRuch := true
            }
            pDiff := modPrzezr - modAnimPrzezr
            if (Abs(pDiff) >= 0.05) {
                modAnimPrzezr += pDiff * (1.0 - Exp(-24.0 * dt)), modalRuch := true
            } else if (modAnimPrzezr != modPrzezr) {
                modAnimPrzezr := modPrzezr + 0.0
            }
            if (modalHoverId != "" && !modalHoverAnim.Has(modalHoverId))
                modalHoverAnim[modalHoverId] := 0.0
            mHovLerp := 1.0 - Exp(-20.0 * dt)
            for mk, mCur in modalHoverAnim {
                mTgt := (modalHoverId = mk) ? 1.0 : 0.0
                if (mCur != mTgt) {
                    md := mTgt - mCur
                    modalHoverAnim[mk] := (Abs(md) < 0.004) ? mTgt : (mCur + md * mHovLerp)
                    modalRuch := true
                }
            }
        }
    }

    updRuch := false
    updTgtVis := (updAnimTryb = "check" || updAnimTryb = "found" || autoUpdateWToku) ? 1.0 : 0.0
    if (updVis != updTgtVis) {
        du := updTgtVis - updVis
        updVis := (Abs(du) < 0.005) ? updTgtVis : (updVis + du * (1.0 - Exp(-14.0 * dt)))
        updRuch := true
    }
    if (updAnimTryb != "" || autoUpdateWToku) {
        updRuch := true
        updAnimPhase := Mod(updAnimPhase + dt * 5.0, 6.28318530718)
        if (updAnimTryb = "check")
            updAnimT := Min(1.0, updAnimT + dt / 0.72)
        else if (updAnimTryb = "found")
            updAnimT := Min(1.0, updAnimT + dt / 0.88)
        else if (updAnimTryb = "done") {
            updAnimT := Min(1.0, updAnimT + dt / 1.15)
            if (updAnimT >= 1.0)
                updAnimTryb := "", updAnimT := 0.0
        }
    }

    aktywnaAnim := (modalRuch || statusKolRuch || updRuch || uiReveal < 1.0 || themeMix < 1.0 || clickPulse > 0.0 || statusAnim < 1.0 || scanVis > 0.003 || logEntryAnim < 1.0 || verifyThumbAnim < 1.0 || skanWToku || weryfWToku)

    static kluczeTgl := ["ai", "aiweb", "wszystkie", "duplikaty", "przegl", "hud", "dzwieki", "autoupdate"]
    for k in kluczeTgl {
        switch k {
            case "ai":         target := optAiTryb ? 1.0 : 0.0
            case "aiweb":      target := optAiWeb ? 1.0 : 0.0
            case "wszystkie":  target := optWszystkieStrony ? 1.0 : 0.0
            case "duplikaty":  target := optLaczDuplikaty ? 1.0 : 0.0
            case "przegl":     target := optWidocznaPrzegl ? 1.0 : 0.0
            case "hud":        target := optHud ? 1.0 : 0.0
            case "dzwieki":    target := optDzwiekiUI ? 1.0 : 0.0
            default:           target := optAutoUpdate ? 1.0 : 0.0
        }
        pos := animTgl[k], vel := velTgl[k]
        if (pos != target || vel != 0.0) {
            KrokSprezyny(&pos, &vel, target, 340.0, 23.0, dt)
            animTgl[k] := pos, velTgl[k] := vel
            aktywnaAnim := true
        }
    }

    hovLerp := 1.0 - Exp(-18.0 * dt)
    for k, cur in animHover {
        target := (hoveredId = k) ? 1.0 : 0.0
        if (cur != target) {
            diff := target - cur
            animHover[k] := (Abs(diff) < 0.003) ? target : (cur + diff * hovLerp)
            aktywnaAnim := true
        }
    }

    sDiff := logScroll - animLogScroll
    if (Abs(sDiff) >= 0.008) {
        animLogScroll += sDiff * (1.0 - Exp(-22.0 * dt)), aktywnaAnim := true
    } else if (animLogScroll != logScroll) {
        animLogScroll := logScroll + 0.0
    }

    kDiff := kodyScroll - animKodyScroll
    if (Abs(kDiff) >= 0.4) {
        animKodyScroll += kDiff * (1.0 - Exp(-20.0 * dt)), aktywnaAnim := true
    } else if (animKodyScroll != kodyScroll) {
        animKodyScroll := kodyScroll + 0.0
    }

    myszWewnatrz := (mouseLX > 0 && mouseLY > 0 && mouseLX < uiW && mouseLY < uiH)
    if myszWewnatrz {
        if (smoothMouseX < -500.0) {
            smoothMouseX := mouseLX, smoothMouseY := mouseLY
        } else {
            mLerp := 1.0 - Exp(-22.0 * dt)
            if (Abs(mouseLX - smoothMouseX) > 0.3 || Abs(mouseLY - smoothMouseY) > 0.3) {
                smoothMouseX += (mouseLX - smoothMouseX) * mLerp
                smoothMouseY += (mouseLY - smoothMouseY) * mLerp
                aktywnaAnim := true
            }
        }
        if (cursorGlowAlpha < 1.0) {
            cursorGlowAlpha := Min(1.0, cursorGlowAlpha + dt * 7.0), aktywnaAnim := true
        }
    } else if (cursorGlowAlpha > 0.0) {
        cursorGlowAlpha := Max(0.0, cursorGlowAlpha - dt * 5.5), aktywnaAnim := true
        if (cursorGlowAlpha <= 0.005)
            cursorGlowAlpha := 0.0, smoothMouseX := -999.0, smoothMouseY := -999.0
    }

    wavePhase += dt * 1.95
    if (wavePhase > 628.3)
        wavePhase := 0.0
    auroraPhase += dt * 0.56
    if (auroraPhase > 628.3)
        auroraPhase := 0.0

    RenderUI()

    frameMs := (PobierzCzasSek() - teraz) * 1000.0
    if aktywnaAnim
        docInterwal := (frameMs < 6.5) ? 7 : ((frameMs < 11.0) ? 11 : 16)
    else if (!WinActive(okno.Hwnd) && !myszWewnatrz)
        docInterwal := 33
    else
        docInterwal := (frameMs < 12.0) ? 16 : 20
    if (docInterwal != ostatniInterwalAnim) {
        ostatniInterwalAnim := docInterwal
        SetTimer(AnimTick, docInterwal)
    }
}

; ============================================================
; OBSŁUGA IPC, MYSZY, KLAWIATURY I MALOWANIA
; ============================================================
OnWM_WakeUp(wParam, lParam, msg, hwnd) {
    SetTimer(PokazOknoPlynnie, -10)
    return 1
}

OnWM_ReplaceSelf(wParam, lParam, msg, hwnd) {
    SetTimer(() => ExitApp(), -15)
    return 1
}

OnWM_EnterSizeMove(wParam, lParam, msg, hwnd) {
    global okno, oknoPrzeciagane
    if (hwnd != okno.Hwnd)
        return
    UstawAlfaOknaSzybko(okno.Hwnd, PobierzDoceloweAlfaOkna())
    oknoPrzeciagane := true
    SetTimer(AnimTick, 0)
}

OnWM_GetMinMaxInfo(wParam, lParam, msg, hwnd) {
    global okno, scale
    if (hwnd != okno.Hwnd)
        return
    NumPut("int", Round(920 * scale), lParam, 24)
    NumPut("int", Round(680 * scale), lParam, 28)
    hMon := DllCall("MonitorFromWindow", "ptr", hwnd, "uint", 2, "ptr")
    if hMon {
        mi := Buffer(40, 0)
        NumPut("uint", 40, mi, 0)
        if DllCall("GetMonitorInfoW", "ptr", hMon, "ptr", mi) {
            mL := NumGet(mi, 4, "int"),  mT := NumGet(mi, 8, "int")
            wL := NumGet(mi, 20, "int"), wT := NumGet(mi, 24, "int")
            wR := NumGet(mi, 28, "int"), wB := NumGet(mi, 32, "int")
            NumPut("int", wR - wL, lParam, 8)
            NumPut("int", wB - wT, lParam, 12)
            NumPut("int", wL - mL, lParam, 16)
            NumPut("int", wT - mT, lParam, 20)
        }
    }
    return 0
}

OnWM_KeyDown(wParam, lParam, msg, hwnd) {
    global okno, poleSklep, poleAiKey, poleAiModel, poleAiUrl, poleNlEmail, poleNlUrl, poleNlStore, poleNlConfirmCode, poleNlCode, poleFbStore, poleFbMsg, modalTryb, modalZamykanie
    if (hwnd = poleSklep.Hwnd && wParam = 13 && modalTryb = "") {
        SetTimer(() => RozpocznijWyszukiwanie(), -10)
        return 0
    }
    if (modalTryb = "" || modalZamykanie) {
        return
    }
    jestOknoLubPole := (hwnd = okno.Hwnd || hwnd = poleAiKey.Hwnd || hwnd = poleAiModel.Hwnd || hwnd = poleAiUrl.Hwnd || hwnd = poleNlEmail.Hwnd || hwnd = poleNlUrl.Hwnd || hwnd = poleNlStore.Hwnd || hwnd = poleNlConfirmCode.Hwnd || hwnd = poleNlCode.Hwnd || hwnd = poleFbStore.Hwnd || hwnd = poleFbMsg.Hwnd)
    if !jestOknoLubPole {
        return
    }
    if (wParam = 27) {
        OdtworzDzwiekUI("click")
        ZamknijModalOverlay(true)
        return 0
    }
    if (wParam = 13 && modalTryb = "motyw" && hwnd = okno.Hwnd) {
        ZapiszModalMotyw()
        return 0
    }
    if (wParam = 13 && modalTryb = "ai") {
        ZapiszModalAI()
        return 0
    }
    if (wParam = 13 && modalTryb = "newsletter") {
        if (hwnd = poleNlConfirmCode.Hwnd) {
            WyslijKodPotwierdzeniaNewsletter()
        } else if (Trim(poleNlCode.Value) != "") {
            DodajISprawdzKodZMailaGdi()
        } else {
            ZapiszModalNewsletter(true)
        }
        return 0
    }
}

ZastosujNowyRozmiarOkna(noweW, noweH, pelneOdswiezenie := true) {
    global poleSklep, oknoOtwarte, oknoZminimalizowane, modalTryb, physW, physH
    if (noweW < 200 || noweH < 200)
        return
    if (noweW != physW || noweH != physH || pelneOdswiezenie) {
        ZmienRozmiarBuforow(noweW, noweH, false, true)
        DopasujKontrolkiEdit()
        if (oknoOtwarte && !oknoZminimalizowane) {
            RenderUI(false)
            if (modalTryb = "") {
                try DllCall("RedrawWindow", "ptr", poleSklep.Hwnd, "ptr", 0, "ptr", 0, "uint", 0x0185)
            }
        }
    }
}

OnWM_ExitSizeMove(wParam, lParam, msg, hwnd) {
    global okno, oknoOtwarte, oknoZminimalizowane, oknoZmaksymalizowane, oknoPrzeciagane
    global winBazX, winBazY, winMaPozycje, lastWinY, animLastTime, ostatniInterwalAnim
    if (hwnd != okno.Hwnd)
        return
    oknoPrzeciagane := false
    if !oknoZmaksymalizowane {
        try {
            WinGetPos(&wx, &wy, , , okno.Hwnd)
            if (wx > -10000 && wy > -10000) {
                winBazX := wx, winBazY := wy, winMaPozycje := true, lastWinY := -99999
                ZaplanujZapisUstawien()
            }
        }
    }
    if (oknoOtwarte && !oknoZminimalizowane) {
        animLastTime := PobierzCzasSek()
        UstawSzybkiTimer(true)
        ostatniInterwalAnim := 7
        SetTimer(AnimTick, 7)
        RenderUI()
    }
}

OnWM_Move(wParam, lParam, msg, hwnd) {
    global okno, oknoOtwarte, oknoZminimalizowane, oknoZmaksymalizowane, oknoPrzeciagane, winAnimTryb
    global winBazX, winBazY, winMaPozycje, lastWinY
    if (hwnd != okno.Hwnd || oknoPrzeciagane || oknoZmaksymalizowane)
        return
    if (oknoOtwarte && !oknoZminimalizowane && winAnimTryb = "idle") {
        try {
            WinGetPos(&wx, &wy, , , okno.Hwnd)
            if (wx > -10000 && wy > -10000) {
                winBazX := wx, winBazY := wy, winMaPozycje := true, lastWinY := -99999
            }
        }
    }
}

OnWM_Size(wParam, lParam, msg, hwnd) {
    global okno, oknoOtwarte, oknoZminimalizowane, oknoZmaksymalizowane, winAnimTryb, winAnimT
    global winBazX, winBazY, winMaPozycje, lastWinY, animLastTime, scale, ostatniInterwalAnim
    if (hwnd != okno.Hwnd)
        return
    if (wParam = 1) {
        oknoZminimalizowane := true, winAnimTryb := "idle"
        SetTimer(AnimTick, 0)
        UstawSzybkiTimer(false)
        return
    }
    noweW := (lParam & 0xFFFF)
    noweH := ((lParam >> 16) & 0xFFFF)
    byloMax := oknoZmaksymalizowane
    oknoZmaksymalizowane := (wParam = 2)
    if (oknoZmaksymalizowane != byloMax) {
        try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", okno.Hwnd, "int", 33, "int*", oknoZmaksymalizowane ? 1 : 2, "int", 4)
        ZaplanujZapisUstawien()
    }
    if (noweW >= 200 && noweH >= 200)
        ZastosujNowyRozmiarOkna(noweW, noweH, true)

    if (oknoOtwarte && oknoZminimalizowane) {
        oknoZminimalizowane := false, lastWinY := -99999
        if (winMaPozycje && !oknoZmaksymalizowane) {
            UstawAlfaOknaSzybko(okno.Hwnd, 0)
            PrzesunOknoSzybko(okno.Hwnd, winBazX, winBazY + Round(40 * scale))
            winAnimTryb := "restore", winAnimT := 0.0
        }
        animLastTime := PobierzCzasSek()
        UstawSzybkiTimer(true)
        RenderUI()
        ostatniInterwalAnim := 7
        SetTimer(AnimTick, 7)
    }
}

OnWM_EraseBkgnd(wParam, lParam, msg, hwnd) {
    global okno
    if (hwnd = okno.Hwnd)
        return 1
}

OnWM_Paint(wParam, lParam, msg, hwnd) {
    global okno, memDC, physW, physH, fnBitBlt
    static ps := Buffer(72, 0)
    if (hwnd = okno.Hwnd && memDC) {
        hdc := DllCall("BeginPaint", "ptr", hwnd, "ptr", ps, "ptr")
        if hdc {
            DllCall(fnBitBlt, "ptr", hdc, "int", 0, "int", 0, "int", physW, "int", physH,
                "ptr", memDC, "int", 0, "int", 0, "uint", 0x00CC0020)
            DllCall("EndPaint", "ptr", hwnd, "ptr", ps)
        }
        return 0
    }
}

ZnajdzModalHitbox(mx, my) {
    global modalHitboxes
    for hb in modalHitboxes {
        if (mx >= hb.x && mx <= hb.x + hb.w && my >= hb.y && my <= hb.y + hb.h)
            return hb.id
    }
    return ""
}

ZnajdzHitbox(mx, my) {
    global hitboxes, kodyHitboxes
    for hb in kodyHitboxes {
        if (mx >= hb.x && mx <= hb.x + hb.w && my >= hb.y && my <= hb.y + hb.h)
            return hb.id
    }
    for hb in hitboxes {
        if (mx >= hb.x && mx <= hb.x + hb.w && my >= hb.y && my <= hb.y + hb.h)
            return hb.id
    }
    return ""
}

OnWM_MouseMove(wParam, lParam, msg, hwnd) {
    global okno, uiScale, uiOffX, uiOffY, hoveredId, myszSledzona, mouseLX, mouseLY
    global modalTryb, modalZamykanie, modalHoverId, przeciaganyModPrzezr
    if (hwnd != okno.Hwnd)
        return
    if !myszSledzona {
        static tmeSize := (A_PtrSize = 8) ? 24 : 16
        static tme := Buffer(tmeSize, 0)
        NumPut("uint", tmeSize, tme, 0)
        NumPut("uint", 0x00000002, tme, 4)
        NumPut("ptr", okno.Hwnd, tme, 8)
        DllCall("TrackMouseEvent", "ptr", tme)
        myszSledzona := true
    }
    mx := (lParam & 0xFFFF)
    my := ((lParam >> 16) & 0xFFFF)
    if (mx >= 32768)
        mx -= 65536
    if (my >= 32768)
        my -= 65536

    lx := (mx - uiOffX) / uiScale
    ly := (my - uiOffY) / uiScale
    mouseLX := lx, mouseLY := ly

    if (modalTryb != "" && !modalZamykanie) {
        hoveredId := ""
        if przeciaganyModPrzezr {
            if !(wParam & 1)
                ZakonczPrzeciaganieModPrzezr()
            else
                UstawModalPrzezrZSuwaka(lx)
            modalHoverId := "mPrzezrSlider"
            return
        }
        modalHoverId := ZnajdzModalHitbox(lx, ly)
        return
    }
    modalHoverId := ""
    hoveredId := ZnajdzHitbox(lx, ly)
}

OnWM_MouseLeave(wParam, lParam, msg, hwnd) {
    global okno, hoveredId, modalHoverId, myszSledzona, mouseLX, mouseLY
    if (hwnd = okno.Hwnd) {
        hoveredId := "", modalHoverId := "", myszSledzona := false, mouseLX := -999.0, mouseLY := -999.0
    }
}

OnWM_LButtonUp(wParam, lParam, msg, hwnd) {
    global okno, przeciaganyModPrzezr
    if (hwnd = okno.Hwnd && przeciaganyModPrzezr)
        ZakonczPrzeciaganieModPrzezr()
}

OnWM_CaptureChanged(wParam, lParam, msg, hwnd) {
    global okno, przeciaganyModPrzezr
    if (hwnd = okno.Hwnd && przeciaganyModPrzezr)
        ZakonczPrzeciaganieModPrzezr()
}

OnWM_RButtonDown(wParam, lParam, msg, hwnd) {
    global okno, uiScale, uiOffX, uiOffY, modalTryb
    if (hwnd != okno.Hwnd || modalTryb != "")
        return
    rawX := (lParam & 0xFFFF)
    rawY := ((lParam >> 16) & 0xFFFF)
    if (rawX >= 32768)
        rawX -= 65536
    if (rawY >= 32768)
        rawY -= 65536
    mx := (rawX - uiOffX) / uiScale
    my := (rawY - uiOffY) / uiScale
    id := ZnajdzHitbox(mx, my)
    if (id = "btnMotyw" || id = "btnMotywEdit") {
        OtworzKreatorMotywu()
        return 0
    }
}

OnWM_MouseWheel(wParam, lParam, msg, hwnd) {
    global okno, logLista, logScroll, kodyScroll, kodyMaxScroll, mouseLX, mouseLY, ui, modalTryb
    if (hwnd != okno.Hwnd || !IsObject(ui) || modalTryb != "")
        return
    delta := (wParam >> 16) & 0xFFFF
    if (delta >= 32768)
        delta -= 65536

    if (mouseLX >= ui.resX && mouseLX <= ui.resX + ui.resW && mouseLY >= ui.resY && mouseLY <= ui.resY + ui.resH) {
        krok := 62.0
        if (delta > 0)
            kodyScroll := Max(0.0, kodyScroll - krok)
        else if (delta < 0)
            kodyScroll := Min(kodyMaxScroll, kodyScroll + krok)
        return 0
    }
    if (mouseLX >= ui.conX && mouseLX <= ui.conX + ui.conW && mouseLY >= ui.conY && mouseLY <= ui.conY + ui.conH) {
        maxScroll := Max(0, logLista.Length - ui.conVisLines)
        if (delta > 0)
            logScroll := Min(maxScroll, logScroll + 1)
        else if (delta < 0)
            logScroll := Max(0, logScroll - 1)
        return 0
    }
    return 0
}

OnWM_SetCursor(wParam, lParam, msg, hwnd) {
    global okno, hoveredId, modalTryb, modalHoverId
    if (wParam != okno.Hwnd || (lParam & 0xFFFF) != 1)
        return
    if (modalTryb != "") {
        if (modalHoverId != "") {
            static hHandMod := DllCall("LoadCursor", "ptr", 0, "ptr", 32649, "ptr")
            DllCall("SetCursor", "ptr", hHandMod)
            return 1
        }
        return
    }
    if (hoveredId != "") {
        static hHand := DllCall("LoadCursor", "ptr", 0, "ptr", 32649, "ptr")
        DllCall("SetCursor", "ptr", hHand)
        return 1
    }
}

ObsluzKlikModala(mx, my) {
    global okno, modalTryb, modalZamykanie, modalCardRect, modalSwatches, modalDuety
    global optMotyw, customAccent1, customAccent2, customStyl, customPrzezr, modC1, modC2, modStyl, modPrzezr, przeciaganyModPrzezr
    global aiModProvider, aiModWeb, aiModCdp, aiModCdpFetch, aiKeyWidoczny, aiTestStatus, aiTestKolor, aiTestTask, aiOczekujaceZapytanie, optAiTryb, poleAiKey, poleAiModel, poleAiUrl
    global nlModWebmail, nlModAssist, nlModStatus, nlModStatusKolor, poleNlUrl, poleNlCode
    global clickX, clickY, clickPulse
    if modalZamykanie
        return 0

    mId := ZnajdzModalHitbox(mx, my)
    if (mId != "") {
        clickX := mx, clickY := my, clickPulse := 1.0
    } else {
        if (mx < modalCardRect.x || mx > modalCardRect.x + modalCardRect.w || my < modalCardRect.y || my > modalCardRect.y + modalCardRect.h) {
            OdtworzDzwiekUI("click")
            ZamknijModalOverlay(true)
        }
        return 0
    }

    if (modalTryb = "motyw") {
        if (mId = "mBtnClose" || mId = "mCancel") {
            OdtworzDzwiekUI("click")
            ZamknijModalOverlay(true)
        } else if (mId = "mSave") {
            ZapiszModalMotyw()
        } else if (mId = "mRand") {
            duet := LosujHarmonijnyDuet()
            modC1 := duet.c1, modC2 := duet.c2
            customAccent1 := modC1, customAccent2 := modC2, customStyl := modStyl, optMotyw := "custom"
            ZastosujMotyw(true)
            OdtworzDzwiekUI("theme")
        } else if (mId = "mSwap") {
            tmp := modC1, modC1 := modC2, modC2 := tmp
            customAccent1 := modC1, customAccent2 := modC2, customStyl := modStyl, optMotyw := "custom"
            ZastosujMotyw(true)
            OdtworzDzwiekUI("preset")
        } else if (mId = "mHexCopy") {
            A_Clipboard := "#" ArgbNaHex6(modC1) ", #" ArgbNaHex6(modC2)
            OdtworzDzwiekUI("click")
            PokazHUD("Skopiowano HEX motywu do schowka", modC1)
        } else if (mId = "mHexPaste") {
            txt := Trim(A_Clipboard)
            znal := []
            pos := 1
            while RegExMatch(txt, "i)(?<![0-9A-F])#?([0-9A-F]{6})\b", &mh, pos) {
                znal.Push(0xFF000000 | Integer("0x" mh[1]))
                pos := mh.Pos + mh.Len
                if (znal.Length >= 2)
                    break
            }
            if (znal.Length >= 1) {
                modC1 := znal[1]
                if (znal.Length >= 2)
                    modC2 := znal[2]
                customAccent1 := modC1, customAccent2 := modC2, customStyl := modStyl, optMotyw := "custom"
                ZastosujMotyw(true)
                OdtworzDzwiekUI("theme")
                PokazHUD("Wklejono kolory HEX ze schowka", modC1)
            } else {
                OdtworzDzwiekUI("warn")
                PokazHUD("Schowek nie zawiera kodu #RRGGBB", modC2)
            }
        } else if (mId = "mPrzezrSlider") {
            przeciaganyModPrzezr := true
            DllCall("SetCapture", "ptr", okno.Hwnd)
            UstawModalPrzezrZSuwaka(mx)
        } else if (mId = "mPrzezrDec" || mId = "mPrzezrInc") {
            stP := modPrzezr
            modPrzezr := Clamp(modPrzezr + (mId = "mPrzezrInc" ? 5 : -5), 0, 55)
            customPrzezr := modPrzezr, customAccent1 := modC1, customAccent2 := modC2, customStyl := modStyl, optMotyw := "custom"
            ZastosujMotyw(false)
            OdtworzDzwiekUI(modPrzezr != stP ? (mId = "mPrzezrInc" ? "stepUp" : "stepDown") : "click")
        } else if (mId = "mReset") {
            modC1 := 0xFFEC4899, modC2 := 0xFF22D3EE, modStyl := 2, modPrzezr := 0
            customAccent1 := modC1, customAccent2 := modC2, customStyl := 2, customPrzezr := 0, optMotyw := "custom"
            ZastosujMotyw(true)
            OdtworzDzwiekUI("preset")
        } else if (SubStr(mId, 1, 5) = "mStyl") {
            stVal := Clamp(Integer(SubStr(mId, 6)), 1, 3)
            if (stVal != modStyl) {
                modStyl := stVal, customStyl := modStyl, customAccent1 := modC1, customAccent2 := modC2, optMotyw := "custom"
                ZastosujMotyw(true)
                OdtworzDzwiekUI("click")
            }
        } else if (mId = "mPickC1") {
            nowy := WybierzKolorWindows(modC1, okno.Hwnd)
            if nowy {
                modC1 := nowy, customAccent1 := modC1, customStyl := modStyl, optMotyw := "custom"
                ZastosujMotyw(true)
                OdtworzDzwiekUI("preset")
            }
        } else if (mId = "mPickC2") {
            nowy := WybierzKolorWindows(modC2, okno.Hwnd)
            if nowy {
                modC2 := nowy, customAccent2 := modC2, customStyl := modStyl, optMotyw := "custom"
                ZastosujMotyw(true)
                OdtworzDzwiekUI("preset")
            }
        } else if (SubStr(mId, 1, 5) = "mDuet") {
            idx := Integer(SubStr(mId, 6))
            if (idx >= 1 && idx <= modalDuety.Length) {
                modC1 := modalDuety[idx].c1, modC2 := modalDuety[idx].c2
                customAccent1 := modC1, customAccent2 := modC2, customStyl := modStyl, optMotyw := "custom"
                ZastosujMotyw(true)
                OdtworzDzwiekUI("preset")
            }
        } else if (SubStr(mId, 1, 4) = "mC1_") {
            idx := Integer(SubStr(mId, 5))
            if (idx >= 1 && idx <= modalSwatches.Length) {
                modC1 := modalSwatches[idx], customAccent1 := modC1, customStyl := modStyl, optMotyw := "custom"
                ZastosujMotyw(true)
                OdtworzDzwiekUI("click")
            }
        } else if (SubStr(mId, 1, 4) = "mC2_") {
            idx := Integer(SubStr(mId, 5))
            if (idx >= 1 && idx <= modalSwatches.Length) {
                modC2 := modalSwatches[idx], customAccent2 := modC2, customStyl := modStyl, optMotyw := "custom"
                ZastosujMotyw(true)
                OdtworzDzwiekUI("click")
            }
        }
    } else if (modalTryb = "ai") {
        if (mId = "mBtnClose" || mId = "mCancel") {
            OdtworzDzwiekUI("click")
            ZamknijModalOverlay(true)
        } else if (mId = "mAiSave") {
            ZapiszModalAI()
        } else if (mId = "mAiTest") {
            if (IsObject(aiTestTask) && aiTestTask.phase != "bg_models") {
                AnulujTestAI(true)
            } else {
                SetTimer(() => TestujPolaczenieAI(), -1)
            }
        } else if (mId = "mAiDetectModels") {
            if (IsObject(aiTestTask) && aiTestTask.mode = "detect") {
                AnulujTestAI(true)
            } else {
                SetTimer(() => WykryjModeleWModalAI(), -1)
            }
        } else if (mId = "mAiGetKey") {
            OdtworzDzwiekUI("click")
            try {
                lnkAi := PobierzLinkKluczaAI(aiModProvider)
                if CzyBezpiecznyPublicznyUrl(lnkAi) {
                    Run(lnkAi)
                }
            }
        } else if (mId = "mAiPasteKey") {
            clip := Trim(A_Clipboard)
            if (clip != "") {
                try {
                    poleAiKey.Value := clip
                }
                OdtworzDzwiekUI("preset")
                aiTestStatus := "Wklejono klucz ze schowka — kliknij Testuj AI lub Zapisz"
                aiTestKolor := 0xFF38BDF8
            } else {
                OdtworzDzwiekUI("warn")
            }
        } else if (mId = "mAiVis") {
            aiKeyWidoczny := !aiKeyWidoczny
            try {
                DllCall("SendMessageW", "ptr", poleAiKey.Hwnd, "uint", 0x00CC, "ptr", aiKeyWidoczny ? 0 : 0x25CF, "ptr", 0)
                DllCall("RedrawWindow", "ptr", poleAiKey.Hwnd, "ptr", 0, "ptr", 0, "uint", 0x0185)
            }
            OdtworzDzwiekUI("click")
        } else if (mId = "mAiDefUrl") {
            try {
                poleAiUrl.Value := PobierzDomyslnyUrlAI(aiModProvider)
            }
            OdtworzDzwiekUI("click")
        } else if (mId = "mAiTglWeb") {
            aiModWeb := !aiModWeb
            OdtworzDzwiekUI(aiModWeb ? "on" : "off")
        } else if (mId = "mAiTglCdp") {
            aiModCdp := !aiModCdp
            OdtworzDzwiekUI(aiModCdp ? "on" : "off")
        } else if (mId = "mAiTglFetch") {
            aiModCdpFetch := !aiModCdpFetch
            OdtworzDzwiekUI(aiModCdpFetch ? "on" : "off")
        } else if (mId = "mAiLocalRun") {
            optAiTryb := false
            ZapiszUstawienia()
            qTmp := aiOczekujaceZapytanie
            aiOczekujaceZapytanie := ""
            OdtworzDzwiekUI("off")
            ZamknijModalOverlay(false, true)
            if (qTmp != "") {
                SetTimer(() => RozpocznijWyszukiwanie(qTmp), -80)
            }
        } else if (SubStr(mId, 1, 8) = "mAiProv_") {
            ZmienDostawceWModalAI(SubStr(mId, 9))
        } else if (SubStr(mId, 1, 6) = "mAiMod") {
            idxM := Integer(SubStr(mId, 7))
            pr := PobierzPresetyModeliAI(aiModProvider)
            if (idxM >= 1 && idxM <= pr.Length) {
                try {
                    poleAiModel.Value := pr[idxM]
                }
                OdtworzDzwiekUI("click")
            }
        }
    } else if (modalTryb = "newsletter") {
        if (mId = "mBtnClose" || mId = "mCancel") {
            OdtworzDzwiekUI("click")
            ZamknijModalOverlay(true)
        } else if (mId = "mNlSave") {
            ZapiszModalNewsletter(true)
        } else if (mId = "mNlOpenMail") {
            u := PobierzUrlWebmail(nlModWebmail, Trim(poleNlUrl.Value))
            if (u != "" && CzyBezpiecznyPublicznyUrl(u)) {
                try Run(u)
                OdtworzDzwiekUI("click")
                nlModStatus := "Otwarto pocztę w przeglądarce: " u
                nlModStatusKolor := 0xFF38BDF8
                LogujZdarzenie("INFO", nlModStatus)
            } else {
                OdtworzDzwiekUI("warn")
                nlModStatus := "Podaj poprawny publiczny adres HTTPS dla własnej poczty."
                nlModStatusKolor := 0xFFFBBF24
            }
        } else if (mId = "mNlAssist") {
            nlModAssist := !nlModAssist
            OdtworzDzwiekUI(nlModAssist ? "on" : "off")
        } else if (mId = "mNlFill") {
            UruchomAsystentaNewsletterGdi()
        } else if (mId = "mNlPaste") {
            clip := NormalizujKod(Trim(A_Clipboard))
            if (clip != "") {
                try poleNlCode.Value := clip
                OdtworzDzwiekUI("preset")
                nlModStatus := "Wklejono kod ze schowka: " clip " — kliknij „Dodaj i sprawdź”"
                nlModStatusKolor := 0xFF34D399
            } else {
                OdtworzDzwiekUI("warn")
                nlModStatus := "Schowek jest pusty lub nie zawiera kodu."
                nlModStatusKolor := 0xFFFBBF24
            }
        } else if (mId = "mNlOtp") {
            WyslijKodPotwierdzeniaNewsletter()
        } else if (mId = "mNlRefresh") {
            PotwierdzIOdswiezNewsletter()
        } else if (mId = "mNlVerify") {
            DodajISprawdzKodZMailaGdi()
        } else if (SubStr(mId, 1, 7) = "mNlProv") {
            nlModWebmail := SubStr(mId, 9)
            OdtworzDzwiekUI("click")
            if (nlModWebmail != "custom") {
                try poleNlUrl.Value := PobierzUrlWebmail(nlModWebmail)
            }
        }
    } else if (modalTryb = "feedback") {
        global fbTab, fbAttachLog, fbAiTask, fbAiAnswer, fbStatus, fbStatusKolor, poleFbMsg
        if (mId = "mBtnClose" || mId = "mCancel") {
            OdtworzDzwiekUI("click")
            ZamknijModalOverlay(true)
        } else if (mId = "mFbTabAssistant") {
            ZmienZakladkeFeedback("assistant")
        } else if (mId = "mFbTabDiag") {
            ZmienZakladkeFeedback("diag")
        } else if (mId = "mFbTabReport") {
            ZmienZakladkeFeedback("report")
        } else if (mId = "mFbQ1") {
            try poleFbMsg.Value := "Dlaczego znaleziony kod rabatowy może nie działać w koszyku? Na jakie warunki zwrócić uwagę?"
            OdtworzDzwiekUI("click")
            WyslijPytanieFeedbackAI()
        } else if (mId = "mFbQ2") {
            try poleFbMsg.Value := "Jak sprawdzić próg minimalnej kwoty, liczbę sztuk i wykluczenia kategorii w regulaminie kodu?"
            OdtworzDzwiekUI("click")
            WyslijPytanieFeedbackAI()
        } else if (mId = "mFbQ3") {
            try poleFbMsg.Value := "Jak najprościej użyć kodu z newslettera lub aplikacji sklepu?"
            OdtworzDzwiekUI("click")
            WyslijPytanieFeedbackAI()
        } else if (mId = "mFbClearAi") {
            AnulujFeedbackAI(false)
            try poleFbMsg.Value := ""
            fbAiAnswer := ""
            fbStatus := "Gotowy — wpisz pytanie i kliknij „✦ Zapytaj AI”."
            fbStatusKolor := 0xFF38BDF8
            OdtworzDzwiekUI("click")
        } else if (mId = "mFbDiagRefresh") {
            OdswiezDiagnozeUzytkownika(true)
        } else if (mId = "mFbDiagCopy") {
            KopiujDiagnozeUzytkownika()
        } else if (mId = "mFbTglLog") {
            fbAttachLog := !fbAttachLog
            OdtworzDzwiekUI(fbAttachLog ? "on" : "off")
        } else if (mId = "mFbGithub") {
            OtworzZgloszenieGitHub()
        } else if (mId = "mFbSaveLocal") {
            ZapiszRaportLokalnie()
        } else if (mId = "mFbOpenDir") {
            OtworzFolderRaportow()
        } else if (mId = "mFbAskAi") {
            if IsObject(fbAiTask) {
                AnulujFeedbackAI(true)
            } else {
                WyslijPytanieFeedbackAI()
            }
        } else if (mId = "mFbGhProfile") {
            OtworzProfilGitHub()
        }
    }
    return 0
}

KopiujListeKodow() {
    global listaKodow
    if (listaKodow.Length = 0) {
        PokazHUD("Lista kodów jest pusta", 0xFFFBBF24)
        return
    }
    out := ""
    for c in listaKodow {
        stTxt := NazwaStatusuKodu(c.status)
        rab := (c.verifySavings != "") ? c.verifySavings : c.discountLabel
        out .= c.code " | [" stTxt "] | " rab " | " c.description "`r`n"
    }
    A_Clipboard := out
    OdtworzDzwiekUI("click")
    PokazHUD("Skopiowano " listaKodow.Length " kodów do schowka", 0xFF34D399)
}

PrzelaczSortowanie() {
    global aktywneSort
    switch aktywneSort {
        case "confidence": aktywneSort := "status"
        case "status":     aktywneSort := "sources"
        case "sources":    aktywneSort := "discount"
        default:           aktywneSort := "confidence"
    }
    OdtworzDzwiekUI("click")
}

OnWM_LButtonDown(wParam, lParam, msg, hwnd) {
    global okno, poleSklep, oknoOtwarte, oknoZminimalizowane, winAnimTryb, ostatniInterwalAnim, uiScale, uiOffX, uiOffY
    global clickX, clickY, clickPulse, modalTryb, ostatnieSklepy, listaKodow, wybranyKod, aktywnyFiltr, kodyScroll, rozwinAltKody, skanWToku, weryfWToku
    if (hwnd != okno.Hwnd)
        return

    rawX := (lParam & 0xFFFF)
    rawY := ((lParam >> 16) & 0xFFFF)
    if (rawX >= 32768)
        rawX -= 65536
    if (rawY >= 32768)
        rawY -= 65536

    mx := (rawX - uiOffX) / uiScale
    my := (rawY - uiOffY) / uiScale

    if (modalTryb != "")
        return ObsluzKlikModala(mx, my)

    id := ZnajdzHitbox(mx, my)
    if (id != "") {
        clickX := mx, clickY := my, clickPulse := 1.0
    }

    if (SubStr(id, 1, 5) = "copy:") {
        kod := SubStr(id, 6)
        A_Clipboard := kod
        wybranyKod := kod
        OdtworzDzwiekUI("click")
        LogujZdarzenie("OK", "Skopiowano kod do schowka: " kod)
        PokazHUD("Skopiowano kod: " kod, 0xFF34D399)
        return 0
    }
    if (SubStr(id, 1, 4) = "src:") {
        kod := SubStr(id, 5)
        wybranyKod := kod
        if kodySrcMap.Has(kod) {
            so := kodySrcMap[kod]
            if (so.url != "" && CzyBezpiecznyPublicznyUrl(so.url)) {
                try Run(so.url)
                OdtworzDzwiekUI("click")
                LogujZdarzenie("INFO", "Otwieram źródło kodu " kod ": " so.url)
                PokazHUD("Otwieram źródło: " so.name, 0xFF38BDF8)
            } else {
                OdtworzDzwiekUI("warn")
                PokazHUD("Brak bezpiecznego adresu źródła dla " kod, 0xFFFBBF24)
            }
        }
        return 0
    }
    if (SubStr(id, 1, 7) = "verify:") {
        kod := SubStr(id, 8)
        wybranyKod := kod
        RozpocznijWeryfikacje([kod])
        return 0
    }
    if (SubStr(id, 1, 4) = "alt:") {
        kod := SubStr(id, 5)
        wybranyKod := kod
        if rozwinAltKody.Has(kod)
            rozwinAltKody.Delete(kod)
        else
            rozwinAltKody[kod] := true
        OdtworzDzwiekUI("click")
        return 0
    }
    if (SubStr(id, 1, 5) = "card:") {
        wybranyKod := SubStr(id, 6)
        OdtworzDzwiekUI("click")
        return 0
    }
    if (SubStr(id, 1, 5) = "store") {
        idx := Integer(SubStr(id, 6))
        if (idx >= 1 && idx <= ostatnieSklepy.Length) {
            OdtworzDzwiekUI("preset")
            RozpocznijWyszukiwanie(ostatnieSklepy[idx])
        }
        return 0
    }

    switch id {
        case "btnVersion":    OtworzOknoChangelogPCF()
        case "btnMotyw":      PrzelaczMotyw()
        case "btnMotywEdit":  OtworzKreatorMotywu()
        case "btnNewsletter": OtworzModalNewsletter()
        case "btnAiConfig":   OtworzKonfiguratorAI()
        case "optAiTryb":     PrzelaczOpcje("ai")
        case "optAiWeb":      PrzelaczOpcje("aiweb")
        case "navDeep", "optWszystkie": PrzelaczOpcje("wszystkie")
        case "navAutoUpd":    PrzelaczOpcje("autoupdate")
        case "optDuplikaty":  PrzelaczOpcje("duplikaty")
        case "optPrzegl":     PrzelaczOpcje("przegl")
        case "optHud":        PrzelaczOpcje("hud")
        case "optDzwieki":    PrzelaczOpcje("dzwieki")
        case "btnMin":        MinimalizujNaPasek()
        case "btnMax":        PrzelaczMaksymalizacjeOkna()
        case "btnCloseBg":    SchowajDoTla(false)
        case "btnKill":       ZabijProcesNatychmiast(false)
        case "btnHelpReport": OtworzModalFeedback()
        case "btnGhProfile":  OtworzProfilGitHub()
        case "btnUpdateSrc":  PrzelaczZrodloAktualizacji()
        case "btnUpdateDir":  WybierzFolderAktualizacjiGUI()
        case "btnUpdate":     SprawdzAktualizacje(true)
        case "btnClear":
            try poleSklep.Value := ""
            try ControlFocus(poleSklep.Hwnd)
            OdtworzDzwiekUI("click")
        case "btnSearch":     RozpocznijWyszukiwanie()
        case "btnVerifyAll":
            if (skanWToku || weryfWToku) {
                ZatrzymajZadania()
            } else {
                kandW := []
                for c in listaKodow {
                    kandW.Push(c)
                }
                SortujTabliceMalejaco(kandW, (a, b) => (((!a.requirements.requiresApp && !a.requirements.singleUse && (!a.requirements.requiresNewsletter || (a.HasProp("userSupplied") && a.userSupplied))) ? 1 : 0) != ((!b.requirements.requiresApp && !b.requirements.singleUse && (!b.requirements.requiresNewsletter || (b.HasProp("userSupplied") && b.userSupplied))) ? 1 : 0) ? ((!a.requirements.requiresApp && !a.requirements.singleUse && (!a.requirements.requiresNewsletter || (a.HasProp("userSupplied") && a.userSupplied))) ? 1 : 0) > ((!b.requirements.requiresApp && !b.requirements.singleUse && (!b.requirements.requiresNewsletter || (b.HasProp("userSupplied") && b.userSupplied))) ? 1 : 0) : a.confidence > b.confidence))
                wsz := []
                for c in kandW {
                    wsz.Push(c.code)
                }
                if (wsz.Length > 0) {
                    RozpocznijWeryfikacje(wsz)
                } else {
                    OdtworzDzwiekUI("warn")
                    PokazHUD("Brak kodów do weryfikacji — najpierw wyszukaj sklep", 0xFFFBBF24)
                }
            }
        case "fltAll":        aktywnyFiltr := "all", kodyScroll := 0.0, OdtworzDzwiekUI("click")
        case "fltValid":      aktywnyFiltr := "valid", kodyScroll := 0.0, OdtworzDzwiekUI("click")
        case "fltUnv":        aktywnyFiltr := "unverified", kodyScroll := 0.0, OdtworzDzwiekUI("click")
        case "fltInv":        aktywnyFiltr := "invalid", kodyScroll := 0.0, OdtworzDzwiekUI("click")
        case "btnSort":       PrzelaczSortowanie()
        case "btnCopyList":   KopiujListeKodow()
        case "btnLogCopy":    KopiujKonsole()
        case "btnLogClear":   WyczyscKonsole()
        default:
            static lastCapClick := 0
            nowTick := A_TickCount
            if (msg = 0x0203 || (nowTick - lastCapClick <= DllCall("GetDoubleClickTime", "uint"))) {
                lastCapClick := 0
                PrzelaczMaksymalizacjeOkna()
                return 0
            }
            lastCapClick := nowTick
            PostMessage(0xA1, 2, 0, , okno.Hwnd)
            return
    }
    if (oknoOtwarte && !oknoZminimalizowane && winAnimTryb = "idle" && ostatniInterwalAnim != 7) {
        ostatniInterwalAnim := 7
        SetTimer(AnimTick, 7)
    }
    return 0
}
; ============================================================
; RENDEROWANIE GDI+ (MOTYW LIQUID GLASS BENTO + IKONA)
; ============================================================
ZnajdzPlikIkony() {
    global ICON_FILENAME
    kandydaci := [
        A_ScriptDir "\" ICON_FILENAME,
        EnvGet("LOCALAPPDATA") "\Promo Codes Finder\" ICON_FILENAME
    ]
    if CzyHostSkompilowany() {
        SplitPath(A_AhkPath, , &hDir)
        kandydaci.Push(hDir "\" ICON_FILENAME)
    }
    for p in kandydaci {
        if (p != "" && FileExist(p))
            return p
    }
    return ""
}

ZastosujIkoneOkna(hwnd) {
    global ikonaSciezka, hWinIconSmall, hWinIconBig
    if (!hwnd)
        return
    if (ikonaSciezka != "" && FileExist(ikonaSciezka)) {
        try {
            if !hWinIconSmall
                hWinIconSmall := DllCall("LoadImageW", "ptr", 0, "wstr", ikonaSciezka, "uint", 1, "int", 16, "int", 16, "uint", 0x10, "ptr")
            if !hWinIconBig
                hWinIconBig := DllCall("LoadImageW", "ptr", 0, "wstr", ikonaSciezka, "uint", 1, "int", 256, "int", 256, "uint", 0x10, "ptr")
            if !hWinIconBig
                hWinIconBig := DllCall("LoadImageW", "ptr", 0, "wstr", ikonaSciezka, "uint", 1, "int", 48, "int", 48, "uint", 0x10, "ptr")
            if hWinIconSmall
                SendMessage(0x0080, 0, hWinIconSmall, , hwnd)
            if hWinIconBig
                SendMessage(0x0080, 1, hWinIconBig, , hwnd)
        }
    }
}

ZaladujIkoneLogoGdip() {
    global pLogoBmp, ikonaSciezka, gdipLoaded
    if (!gdipLoaded || pLogoBmp)
        return
    hIcon := 0
    if (ikonaSciezka != "" && FileExist(ikonaSciezka)) {
        try hIcon := DllCall("LoadImageW", "ptr", 0, "wstr", ikonaSciezka, "uint", 1, "int", 64, "int", 64, "uint", 0x10, "ptr")
    } else {
        hostExe := PobierzSciezkeHostExe()
        if (hostExe != "" && FileExist(hostExe)) {
            hLarge := 0, hSmall := 0
            try DllCall("shell32\ExtractIconExW", "wstr", hostExe, "int", 0, "ptr*", &hLarge, "ptr*", &hSmall, "uint", 1)
            if hSmall {
                try DllCall("DestroyIcon", "ptr", hSmall)
            }
            hIcon := hLarge
        }
    }
    if hIcon {
        pBmp := 0
        if (DllCall("gdiplus\GdipCreateBitmapFromHICON", "ptr", hIcon, "ptr*", &pBmp) = 0 && pBmp)
            pLogoBmp := pBmp
        try DllCall("DestroyIcon", "ptr", hIcon)
    }
}

UtworzSpritePoswiaty(rozmiar, centerARGB) {
    pBmp := 0
    if (DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", rozmiar, "int", rozmiar, "int", 0, "int", 0x26200A, "ptr", 0, "ptr*", &pBmp) != 0 || !pBmp)
        return 0
    pImgG := 0
    if (DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", pBmp, "ptr*", &pImgG) = 0 && pImgG) {
        DllCall("gdiplus\GdipGraphicsClear", "ptr", pImgG, "uint", 0x00000000)
        DllCall("gdiplus\GdipSetSmoothingMode", "ptr", pImgG, "int", 4)
        RysujPoswiateRadialna(pImgG, 4, 4, rozmiar - 8, rozmiar - 8, centerARGB, 0x00000000)
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", pImgG)
    }
    return pBmp
}

InicjalizujGrafike() {
    global gdipToken, gdipLoaded, pSharedBrush, pSharedPen, pSharedPath
    global fnFillPath, fnDrawPath, fnResetPath, fnAddPathArc, fnClosePathFigure
    global fnSetSolidFillColor, fnSetPenColor, fnSetPenWidth, fnDrawString
    global fnFillEllipse, fnDrawEllipse, fnDrawImageRect, fnDrawLine, fnDrawBezier
    global fnGraphicsClear, fnCreateLineBrush, fnDeleteBrush, fnSetClipPath, fnResetClip
    global fnResetWorldTransform, fnScaleWorldTransform
    global fnBitBlt, fnAlphaBlend, fnFillRect, fnGetDC, fnReleaseDC
    global physW, physH, czcionki, formaty

    hGdip := DllCall("LoadLibrary", "str", "gdiplus", "ptr")
    hGdi32 := DllCall("GetModuleHandle", "str", "gdi32", "ptr")
    hMsimg := DllCall("LoadLibrary", "str", "msimg32", "ptr")
    hUser32 := DllCall("GetModuleHandle", "str", "user32", "ptr")

    fnFillPath            := DllCall("GetProcAddress", "ptr", hGdip, "astr", "GdipFillPath", "ptr")
    fnDrawPath            := DllCall("GetProcAddress", "ptr", hGdip, "astr", "GdipDrawPath", "ptr")
    fnResetPath           := DllCall("GetProcAddress", "ptr", hGdip, "astr", "GdipResetPath", "ptr")
    fnAddPathArc          := DllCall("GetProcAddress", "ptr", hGdip, "astr", "GdipAddPathArc", "ptr")
    fnClosePathFigure     := DllCall("GetProcAddress", "ptr", hGdip, "astr", "GdipClosePathFigure", "ptr")
    fnSetSolidFillColor   := DllCall("GetProcAddress", "ptr", hGdip, "astr", "GdipSetSolidFillColor", "ptr")
    fnSetPenColor         := DllCall("GetProcAddress", "ptr", hGdip, "astr", "GdipSetPenColor", "ptr")
    fnSetPenWidth         := DllCall("GetProcAddress", "ptr", hGdip, "astr", "GdipSetPenWidth", "ptr")
    fnDrawString          := DllCall("GetProcAddress", "ptr", hGdip, "astr", "GdipDrawString", "ptr")
    fnFillEllipse         := DllCall("GetProcAddress", "ptr", hGdip, "astr", "GdipFillEllipse", "ptr")
    fnDrawEllipse         := DllCall("GetProcAddress", "ptr", hGdip, "astr", "GdipDrawEllipse", "ptr")
    fnDrawImageRect       := DllCall("GetProcAddress", "ptr", hGdip, "astr", "GdipDrawImageRect", "ptr")
    fnDrawLine            := DllCall("GetProcAddress", "ptr", hGdip, "astr", "GdipDrawLine", "ptr")
    fnDrawBezier          := DllCall("GetProcAddress", "ptr", hGdip, "astr", "GdipDrawBezier", "ptr")
    fnGraphicsClear       := DllCall("GetProcAddress", "ptr", hGdip, "astr", "GdipGraphicsClear", "ptr")
    fnCreateLineBrush     := DllCall("GetProcAddress", "ptr", hGdip, "astr", "GdipCreateLineBrush", "ptr")
    fnDeleteBrush         := DllCall("GetProcAddress", "ptr", hGdip, "astr", "GdipDeleteBrush", "ptr")
    fnSetClipPath         := DllCall("GetProcAddress", "ptr", hGdip, "astr", "GdipSetClipPath", "ptr")
    fnResetClip           := DllCall("GetProcAddress", "ptr", hGdip, "astr", "GdipResetClip", "ptr")
    fnResetWorldTransform := DllCall("GetProcAddress", "ptr", hGdip, "astr", "GdipResetWorldTransform", "ptr")
    fnScaleWorldTransform := DllCall("GetProcAddress", "ptr", hGdip, "astr", "GdipScaleWorldTransform", "ptr")
    fnBitBlt              := DllCall("GetProcAddress", "ptr", hGdi32, "astr", "BitBlt", "ptr")
    fnAlphaBlend          := hMsimg ? DllCall("GetProcAddress", "ptr", hMsimg, "astr", "AlphaBlend", "ptr") : 0
    fnFillRect            := DllCall("GetProcAddress", "ptr", hGdip, "astr", "GdipFillRectangle", "ptr")
    fnGetDC               := DllCall("GetProcAddress", "ptr", hUser32, "astr", "GetDC", "ptr")
    fnReleaseDC           := DllCall("GetProcAddress", "ptr", hUser32, "astr", "ReleaseDC", "ptr")

    si := Buffer(24, 0)
    NumPut("uint", 1, si, 0)
    DllCall("gdiplus\GdiplusStartup", "ptr*", &gdipToken, "ptr", si, "ptr", 0)
    gdipLoaded := (gdipToken != 0)

    ZmienRozmiarBuforow(physW, physH, true)

    pFam := 0
    if (DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", "Segoe UI", "ptr", 0, "ptr*", &pFam) != 0 || !pFam)
        DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", "Arial", "ptr", 0, "ptr*", &pFam)

    pSemiFam := 0
    if (DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", "Segoe UI Semibold", "ptr", 0, "ptr*", &pSemiFam) != 0 || !pSemiFam)
        pSemiFam := pFam

    pMonoFam := 0
    if (DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", "Cascadia Mono", "ptr", 0, "ptr*", &pMonoFam) != 0 || !pMonoFam) {
        if (DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", "Consolas", "ptr", 0, "ptr*", &pMonoFam) != 0 || !pMonoFam)
            pMonoFam := pFam
    }

    czcionki["family"]   := pFam
    czcionki["semiFam"]  := (pSemiFam != pFam) ? pSemiFam : 0
    czcionki["monoFam"]  := (pMonoFam != pFam) ? pMonoFam : 0
    czcionki["brand"]    := UtworzCzcionke(pFam, 15.6, 1)
    czcionki["cardH"]    := UtworzCzcionke(pFam, 14.0, 1)
    czcionki["cardP"]    := UtworzCzcionke(pFam, 10.0, 0)
    czcionki["pill"]     := UtworzCzcionke(pSemiFam, 9.8, 0)
    czcionki["pillNorm"] := UtworzCzcionke(pFam, 9.8, 0)
    czcionki["meta"]     := UtworzCzcionke(pSemiFam, 10.5, 0)
    czcionki["tiny"]     := UtworzCzcionke(pSemiFam, 9.0, 0)
    czcionki["statVal"]  := UtworzCzcionke(pFam, 14.5, 1)
    czcionki["mono"]     := UtworzCzcionke(pMonoFam, 9.0, 0)
    czcionki["monoBold"] := UtworzCzcionke(pMonoFam, 9.2, 1)
    czcionki["codePill"] := UtworzCzcionke(pMonoFam, 10.6, 1)

    formaty["left"]   := UtworzFormat(0, 0, false)
    formaty["leftM"]  := UtworzFormat(0, 1, true)
    formaty["center"] := UtworzFormat(1, 1, true)
    formaty["rightM"] := UtworzFormat(2, 1, true)

    DllCall("gdiplus\GdipCreateSolidFill", "uint", 0xFFFFFFFF, "ptr*", &pSharedBrush)
    DllCall("gdiplus\GdipCreatePen1", "uint", 0xFFFFFFFF, "float", 1.0, "int", 2, "ptr*", &pSharedPen)
    DllCall("gdiplus\GdipCreatePath", "int", 0, "ptr*", &pSharedPath)

    ZaladujIkoneLogoGdip()
    ObliczUkladUI(physW, physH)
}

ObliczUkladUI(cw, ch) {
    global ui, uiScale, uiOffX, uiOffY, uiW, uiH, scale, hitboxes
    global pCardRightPath, pPreviewClipPath, pListClipPath, pConsoleClipPath, gdipLoaded

    minLW := 1060.0
    minLH := 780.0
    if (cw < minLW * scale || ch < minLH * scale)
        uiScale := Min(cw / minLW, ch / minLH)
    else
        uiScale := scale * Clamp(Min(cw / (1520.0 * scale), ch / (920.0 * scale)), 1.0, 1.12)

    uiOffX := 0.0, uiOffY := 0.0
    uiW := cw / uiScale
    uiH := ch / uiScale

    pad := Clamp(Round(uiW * 0.017), 16, 26)
    gap := 12
    innerW := uiW - pad * 2

    brandX := pad
    verX := brandX + 188
    verW := (APP_EDITION = "Admin") ? 104 : 48
    motywX := verX + verW + 8
    motywW := 86
    motywEditX := motywX + motywW + 5
    motywEditW := 26

    btnW := 66, killW := 60, bGap := 5
    killX := uiW - pad - killW
    closeX := killX - bGap - btnW
    maxX := closeX - bGap - btnW
    minX := maxX - bGap - btnW

    navAvail := Max(300, (minX - 10) - (motywEditX + motywEditW + 10))
    navW := Min(navAvail, 392)
    navX := Round((motywEditX + motywEditW + minX - navW) * 0.5)
    navGap := 5
    navInW := navW - 12
    navItemW := Floor((navInW - navGap * 3) / 4)
    navX1 := navX + 6
    navX2 := navX1 + navItemW + navGap
    navX3 := navX2 + navItemW + navGap
    navX4 := navX3 + navItemW + navGap
    navW4 := (navX + navW - 6) - navX4

    stX := pad, stY := 56, stW := innerW, stH := 30
    updW := 180
    updX := stX + stW - 6 - updW
    updDirX := updX - 6 - 28
    updSrcW := 62
    updSrcX := updDirX - 6 - updSrcW
    ghProfW := 92
    ghProfX := updSrcX - 6 - ghProfW
    helpW := 112
    helpX := ghProfX - 6 - helpW
    jestAdminUi := false
    adminW := 0
    adminX := helpX
    stTxtX := stX + 30
    stTxtW := Max(140, helpX - stTxtX - 10)

    footY := uiH - 20
    conH := Clamp(Round(uiH * 0.145), 104, 134)
    conY := footY - 6 - conH
    conVisLines := Max(3, Floor((conH - 38) / 17))
    topMainY := 96
    mainH := conY - gap - topMainY

    leftW := Round((innerW - gap) * 0.67)
    rightW := innerW - gap - leftW
    leftX := pad
    rightX := pad + leftW + gap

    srX := leftX, srY := topMainY, srW := leftW, srH := 162
    srInX := srX + 16, srInW := srW - 32

    verAllW := 148
    srBtnW := 116
    srBtnGap := 7
    srBoxW := Max(180, srInW - srBtnW - verAllW - srBtnGap * 2)
    srBoxX := srInX
    srBoxY := srY + 46
    srClrX := srBoxX + srBoxW - 28
    srBtnX := srBoxX + srBoxW + srBtnGap
    verAllX := srBtnX + srBtnW + srBtnGap

    stChipY := srY + 91
    stChipGap := 6
    stChipW := Floor((srInW - stChipGap * 7) / 8)

    optRowY := srY + 124
    optGap := 6
    optW := Floor((srInW - optGap * 4) / 5)

    resX := leftX
    resY := srY + srH + gap
    resW := leftW
    resH := Max(220, mainH - srH - gap)
    resInX := resX + 14, resInW := resW - 28
    fltY := resY + 12
    listY := resY + 46
    listH := Max(120, resH - 56)

    rInX := rightX + 14, rInW := rightW - 28
    pvY := topMainY + 42
    pvW := rInW
    pvH := Min(Round(pvW * 9.0 / 16.0), Max(110, Round(mainH * 0.34)))
    pvX := rInX

    planY := pvY + pvH + 10
    planH := Clamp(Round(mainH * 0.23), 102, 134)

    statY := planY + planH + 10
    statGap := 8
    statW := Floor((rInW - statGap) / 2)
    statH := 46

    waveY := topMainY + mainH - 76

    conX := pad, conW := innerW
    logClrW := 76, logCpW := 72
    logClrX := conX + conW - 12 - logClrW
    logCpX := logClrX - 6 - logCpW

    ui := {
        w: uiW, h: uiH, pad: pad, gap: gap, innerW: innerW,
        brandX: brandX, verX: verX, verW: verW, motywX: motywX, motywW: motywW, motywEditX: motywEditX, motywEditW: motywEditW,
        navX: navX, navW: navW, navX1: navX1, navX2: navX2, navX3: navX3, navX4: navX4, navItemW: navItemW, navW4: navW4,
        minX: minX, maxX: maxX, closeX: closeX, killX: killX, btnW: btnW, killW: killW,
        stX: stX, stY: stY, stW: stW, stH: stH, stTxtX: stTxtX, stTxtW: stTxtW, jestAdmin: jestAdminUi, adminX: adminX, adminW: adminW, helpX: helpX, helpW: helpW, ghProfX: ghProfX, ghProfW: ghProfW, updSrcX: updSrcX, updSrcW: updSrcW, updDirX: updDirX, updX: updX, updW: updW,
        topMainY: topMainY, mainH: mainH, leftX: leftX, leftW: leftW, rightX: rightX, rightW: rightW,
        srX: srX, srY: srY, srW: srW, srH: srH, srInX: srInX, srInW: srInW,
        srBoxX: srBoxX, srBoxY: srBoxY, srBoxW: srBoxW, srClrX: srClrX,
        editX: srBoxX + 16, editY: srBoxY + 8, editW: Max(100, srBoxW - 46), editH: 20,
        srBtnX: srBtnX, srBtnW: srBtnW, verAllX: verAllX, verAllW: verAllW,
        stChipY: stChipY, stChipW: stChipW, stChipGap: stChipGap,
        optRowY: optRowY, optW: optW, optGap: optGap,
        resX: resX, resY: resY, resW: resW, resH: resH, resInX: resInX, resInW: resInW, fltY: fltY, listY: listY, listH: listH,
        rInX: rInX, rInW: rInW, pvX: pvX, pvY: pvY, pvW: pvW, pvH: pvH,
        planY: planY, planH: planH, statY: statY, statW: statW, statH: statH, statGap: statGap, waveY: waveY,
        conX: conX, conY: conY, conW: conW, conH: conH, conVisLines: conVisLines,
        logCpX: logCpX, logCpW: logCpW, logClrX: logClrX, logClrW: logClrW, footY: footY
    }

    hbs := [
        { id: "btnVersion",   x: verX,          y: 21,       w: verW,       h: 22 },
        { id: "btnMotyw",     x: motywX,        y: 19,       w: motywW,     h: 26 },
        { id: "btnMotywEdit", x: motywEditX,    y: 19,       w: motywEditW, h: 26 },
        { id: "navDeep",      x: navX3,         y: 19,       w: navItemW,   h: 26 },
        { id: "navAutoUpd",   x: navX4,         y: 19,       w: navW4,      h: 26 },
        { id: "btnMin",       x: minX,          y: 16,       w: btnW,       h: 32 },
        { id: "btnMax",       x: maxX,          y: 16,       w: btnW,       h: 32 },
        { id: "btnCloseBg",   x: closeX,        y: 16,       w: btnW,       h: 32 },
        { id: "btnKill",      x: killX,         y: 16,       w: killW,      h: 32 },
        { id: "btnHelpReport", x: helpX,        y: 59,       w: helpW,      h: 24 },
        { id: "btnGhProfile",  x: ghProfX,      y: 59,       w: ghProfW,    h: 24 },
        { id: "btnUpdateSrc",  x: updSrcX,      y: 59,       w: updSrcW,    h: 24 },
        { id: "btnUpdateDir", x: updDirX,       y: 59,       w: 28,         h: 24 },
        { id: "btnUpdate",    x: updX,          y: 59,       w: updW,       h: 24 },
        { id: "btnNewsletter", x: srX + srW - 438, y: srY + 12, w: 94,      h: 22 },
        { id: "btnAiConfig",  x: srX + srW - 338, y: srY + 12, w: 136,      h: 22 },
        { id: "btnClear",     x: srClrX,        y: srBoxY+3, w: 26,         h: 30 },
        { id: "btnSearch",    x: srBtnX,        y: srBoxY,   w: srBtnW,     h: 36 },
        { id: "btnVerifyAll", x: verAllX,       y: srBoxY,   w: verAllW,    h: 36 },
        { id: "fltAll",       x: resInX,        y: fltY,     w: 98,         h: 25 },
        { id: "fltValid",     x: resInX + 104,  y: fltY,     w: 98,         h: 25 },
        { id: "fltUnv",       x: resInX + 208,  y: fltY,     w: 126,        h: 25 },
        { id: "fltInv",       x: resInX + 340,  y: fltY,     w: 112,        h: 25 },
        { id: "btnCopyList",  x: resInX + resInW - 86,  y: fltY, w: 86,     h: 25 },
        { id: "btnSort",      x: resInX + resInW - 216, y: fltY, w: 124,    h: 25 },
        { id: "btnLogCopy",   x: logCpX,        y: conY + 8, w: logCpW,     h: 22 },
        { id: "btnLogClear",  x: logClrX,       y: conY + 8, w: logClrW,    h: 22 }
    ]

    Loop 8 {
        sx := srInX + (A_Index - 1) * (stChipW + stChipGap)
        hbs.Push({ id: "store" A_Index, x: sx, y: stChipY, w: stChipW, h: 24 })
    }
    optIds := ["optAiTryb", "optAiWeb", "optDuplikaty", "optPrzegl", "optHud"]
    for i, oid in optIds {
        ox := srInX + (i - 1) * (optW + optGap)
        hbs.Push({ id: oid, x: ox, y: optRowY, w: optW, h: 26 })
    }

    hitboxes := hbs

    if gdipLoaded {
        if pCardRightPath {
            try DllCall("gdiplus\GdipDeletePath", "ptr", pCardRightPath)
        }
        if pPreviewClipPath {
            try DllCall("gdiplus\GdipDeletePath", "ptr", pPreviewClipPath)
        }
        if pListClipPath {
            try DllCall("gdiplus\GdipDeletePath", "ptr", pListClipPath)
        }
        if pConsoleClipPath {
            try DllCall("gdiplus\GdipDeletePath", "ptr", pConsoleClipPath)
        }

        pCardRightPath   := UtworzSciezkeZaokraglona(rightX, topMainY, rightW, mainH, 20)
        pPreviewClipPath := UtworzSciezkeZaokraglona(pvX, pvY, pvW, pvH, 14)
        pListClipPath    := UtworzSciezkeZaokraglona(resInX, listY, resInW, listH, 10)
        pConsoleClipPath := UtworzSciezkeZaokraglona(conX + 6, conY + 34, conW - 12, Max(36, conH - 38), 8)
    }
}

ZmienRozmiarBuforow(noweW, noweH, wymusAlok := false, przebudujTlo := true) {
    global memDC, memBM, memOldBM, pG, bgDC, bgBM, bgOldBM, pBgG, bgPrevDC, bgPrevBM, bgPrevOldBM, fnBitBlt
    global physW, physH, bufCapW, bufCapH, gdipLoaded
    if (!gdipLoaded || noweW < 100 || noweH < 100)
        return
    Critical("On")
    try {
        physW := noweW, physH := noweH
        ObliczUkladUI(physW, physH)
        potrzebaAlok := wymusAlok || !memDC || !bgDC || !pG || !pBgG || (noweW > bufCapW) || (noweH > bufCapH)
        if potrzebaAlok {
            if pG {
                try DllCall("gdiplus\GdipDeleteGraphics", "ptr", pG)
            }
            if pBgG {
                try DllCall("gdiplus\GdipDeleteGraphics", "ptr", pBgG)
            }
            pG := 0, pBgG := 0
            if memDC {
                if memOldBM {
                    try DllCall("SelectObject", "ptr", memDC, "ptr", memOldBM)
                }
                if memBM {
                    try DllCall("DeleteObject", "ptr", memBM)
                }
                try DllCall("DeleteDC", "ptr", memDC)
                memDC := 0, memBM := 0, memOldBM := 0
            }
            if bgDC {
                if bgOldBM {
                    try DllCall("SelectObject", "ptr", bgDC, "ptr", bgOldBM)
                }
                if bgBM {
                    try DllCall("DeleteObject", "ptr", bgBM)
                }
                try DllCall("DeleteDC", "ptr", bgDC)
                bgDC := 0, bgBM := 0, bgOldBM := 0
            }
            if bgPrevDC {
                if bgPrevOldBM {
                    try DllCall("SelectObject", "ptr", bgPrevDC, "ptr", bgPrevOldBM)
                }
                if bgPrevBM {
                    try DllCall("DeleteObject", "ptr", bgPrevBM)
                }
                try DllCall("DeleteDC", "ptr", bgPrevDC)
                bgPrevDC := 0, bgPrevBM := 0, bgPrevOldBM := 0
            }

            bufCapW := Max(noweW + 320, 1440)
            bufCapH := Max(noweH + 240, 1080)
            screenDC := DllCall("GetDC", "ptr", 0, "ptr")
            bi := Buffer(40, 0)
            NumPut("uint", 40, bi, 0), NumPut("int", bufCapW, bi, 4), NumPut("int", -bufCapH, bi, 8)
            NumPut("ushort", 1, bi, 12), NumPut("ushort", 32, bi, 14)

            memDC := DllCall("CreateCompatibleDC", "ptr", screenDC, "ptr")
            pBits1 := 0
            memBM := DllCall("CreateDIBSection", "ptr", memDC, "ptr", bi, "uint", 0, "ptr*", &pBits1, "ptr", 0, "uint", 0, "ptr")
            memOldBM := DllCall("SelectObject", "ptr", memDC, "ptr", memBM, "ptr")
            DllCall("gdiplus\GdipCreateFromHDC", "ptr", memDC, "ptr*", &pG)
            DllCall("gdiplus\GdipSetSmoothingMode", "ptr", pG, "int", 4)
            DllCall("gdiplus\GdipSetInterpolationMode", "ptr", pG, "int", 3)
            DllCall("gdiplus\GdipSetCompositingQuality", "ptr", pG, "int", 1)
            DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", pG, "int", 3)
            DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", pG, "int", 4)

            bgDC := DllCall("CreateCompatibleDC", "ptr", screenDC, "ptr")
            pBits2 := 0
            bgBM := DllCall("CreateDIBSection", "ptr", bgDC, "ptr", bi, "uint", 0, "ptr*", &pBits2, "ptr", 0, "uint", 0, "ptr")
            bgOldBM := DllCall("SelectObject", "ptr", bgDC, "ptr", bgBM, "ptr")
            DllCall("gdiplus\GdipCreateFromHDC", "ptr", bgDC, "ptr*", &pBgG)
            DllCall("gdiplus\GdipSetSmoothingMode", "ptr", pBgG, "int", 4)
            DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", pBgG, "int", 4)

            bgPrevDC := DllCall("CreateCompatibleDC", "ptr", screenDC, "ptr")
            pBits3 := 0
            bgPrevBM := DllCall("CreateDIBSection", "ptr", bgPrevDC, "ptr", bi, "uint", 0, "ptr*", &pBits3, "ptr", 0, "uint", 0, "ptr")
            bgPrevOldBM := DllCall("SelectObject", "ptr", bgPrevDC, "ptr", bgPrevBM, "ptr")
            DllCall("ReleaseDC", "ptr", 0, "ptr", screenDC)
            przebudujTlo := true
        }
        if przebudujTlo {
            ZbudujStatyczneTlo()
            if (bgDC && bgPrevDC && fnBitBlt) {
                DllCall(fnBitBlt, "ptr", bgPrevDC, "int", 0, "int", 0, "int", physW, "int", physH,
                    "ptr", bgDC, "int", 0, "int", 0, "uint", 0x00CC0020)
            }
        }
    } finally {
        Critical("Off")
    }
}

DopasujKontrolkiEdit() {
    global poleSklep, poleAiKey, poleAiModel, poleAiUrl, poleNlEmail, poleNlUrl, poleNlStore, poleNlConfirmCode, poleNlCode, poleFbStore, poleFbMsg, fbTab, ui, uiW, uiH, uiScale, scale, ostatniEditFontPt
    if !IsObject(ui) {
        return
    }
    nowyPt := Clamp(Round(10.0 * (uiScale / scale) * 2.0) / 2.0, 8.5, 11.5)
    if (Abs(nowyPt - ostatniEditFontPt) >= 0.5) {
        ostatniEditFontPt := nowyPt
        try {
            poleSklep.SetFont("s" nowyPt " Norm", "Segoe UI")
            poleAiKey.SetFont("s" nowyPt " Norm", "Segoe UI")
            poleAiModel.SetFont("s" nowyPt " Norm", "Segoe UI")
            poleAiUrl.SetFont("s" nowyPt " Norm", "Segoe UI")
            poleNlEmail.SetFont("s" nowyPt " Norm", "Segoe UI")
            poleNlUrl.SetFont("s" nowyPt " Norm", "Segoe UI")
            poleNlStore.SetFont("s" nowyPt " Norm", "Segoe UI")
            poleNlConfirmCode.SetFont("s" nowyPt " Norm", "Segoe UI")
            poleNlCode.SetFont("s" nowyPt " Norm", "Segoe UI")
            poleFbStore.SetFont("s" nowyPt " Norm", "Segoe UI")
            poleFbMsg.SetFont("s" nowyPt " Norm", "Segoe UI")
        }
    }
    lx := Round(ui.editX * uiScale), ly := Round(ui.editY * uiScale)
    lw := Max(80, Round(ui.editW * uiScale)), lh := Max(18, Round(ui.editH * uiScale))
    DllCall("SetWindowPos", "ptr", poleSklep.Hwnd, "ptr", 0, "int", lx, "int", ly, "int", lw, "int", lh, "uint", 0x0114)

    mx := (uiW - 620.0) * 0.5
    my := (uiH - 566.0) * 0.5
    DllCall("SetWindowPos", "ptr", poleAiKey.Hwnd,   "ptr", 0, "int", Round((mx + 34.0) * uiScale), "int", Round((my + 161.0) * uiScale), "int", Max(80, Round(412.0 * uiScale)), "int", Max(18, Round(20.0 * uiScale)), "uint", 0x0114)
    DllCall("SetWindowPos", "ptr", poleAiModel.Hwnd, "ptr", 0, "int", Round((mx + 34.0) * uiScale), "int", Round((my + 231.0) * uiScale), "int", Max(80, Round(552.0 * uiScale)), "int", Max(18, Round(20.0 * uiScale)), "uint", 0x0114)
    DllCall("SetWindowPos", "ptr", poleAiUrl.Hwnd,   "ptr", 0, "int", Round((mx + 34.0) * uiScale), "int", Round((my + 327.0) * uiScale), "int", Max(80, Round(472.0 * uiScale)), "int", Max(18, Round(20.0 * uiScale)), "uint", 0x0114)

    nmx := (uiW - 660.0) * 0.5
    nmy := (uiH - 612.0) * 0.5
    DllCall("SetWindowPos", "ptr", poleNlEmail.Hwnd,       "ptr", 0, "int", Round((nmx + 36.0) * uiScale), "int", Round((nmy + 106.0) * uiScale), "int", Max(80, Round(588.0 * uiScale)), "int", Max(18, Round(20.0 * uiScale)), "uint", 0x0114)
    DllCall("SetWindowPos", "ptr", poleNlUrl.Hwnd,         "ptr", 0, "int", Round((nmx + 36.0) * uiScale), "int", Round((nmy + 211.0) * uiScale), "int", Max(80, Round(448.0 * uiScale)), "int", Max(18, Round(20.0 * uiScale)), "uint", 0x0114)
    DllCall("SetWindowPos", "ptr", poleNlStore.Hwnd,       "ptr", 0, "int", Round((nmx + 36.0) * uiScale), "int", Round((nmy + 320.0) * uiScale), "int", Max(80, Round(426.0 * uiScale)), "int", Max(18, Round(20.0 * uiScale)), "uint", 0x0114)
    DllCall("SetWindowPos", "ptr", poleNlConfirmCode.Hwnd, "ptr", 0, "int", Round((nmx + 36.0) * uiScale), "int", Round((nmy + 388.0) * uiScale), "int", Max(80, Round(250.0 * uiScale)), "int", Max(18, Round(20.0 * uiScale)), "uint", 0x0114)
    DllCall("SetWindowPos", "ptr", poleNlCode.Hwnd,        "ptr", 0, "int", Round((nmx + 36.0) * uiScale), "int", Round((nmy + 456.0) * uiScale), "int", Max(80, Round(318.0 * uiScale)), "int", Max(18, Round(20.0 * uiScale)), "uint", 0x0114)

    fmx := (uiW - 660.0) * 0.5
    fmy := (uiH - 606.0) * 0.5
    DllCall("SetWindowPos", "ptr", poleFbStore.Hwnd,       "ptr", 0, "int", Round((fmx + 36.0) * uiScale), "int", Round((fmy + 148.0) * uiScale), "int", Max(80, Round(388.0 * uiScale)), "int", Max(18, Round(20.0 * uiScale)), "uint", 0x0114)
    fbMsgTop := (fbTab = "assistant") ? 148.0 : 216.0
    fbMsgH := (fbTab = "assistant") ? 88.0 : 104.0
    DllCall("SetWindowPos", "ptr", poleFbMsg.Hwnd,         "ptr", 0, "int", Round((fmx + 36.0) * uiScale), "int", Round((fmy + fbMsgTop) * uiScale), "int", Max(120, Round(588.0 * uiScale)), "int", Max(48, Round(fbMsgH * uiScale)), "uint", 0x0114)
}

ZbudujStatyczneTlo() {
    global pBgG, physW, physH
    if !pBgG
        return
    pal := PobierzPaleteMotywu()
    WypelnijGradientProstokat(pBgG, 0, 0, physW, physH, pal.bg1, pal.bg2, true)
    RysujPoswiateRadialna(pBgG, -physW * 0.16, -physH * 0.16, physW * 0.66, physH * 0.64, (0x7A << 24) | (pal.orb1 & 0xFFFFFF), 0x00000000)
    RysujPoswiateRadialna(pBgG,  physW * 0.42, -physH * 0.10, physW * 0.62, physH * 0.58, (0x66 << 24) | (pal.orb2 & 0xFFFFFF), 0x00000000)
    RysujPoswiateRadialna(pBgG, -physW * 0.06,  physH * 0.34, physW * 0.58, physH * 0.58, (0x5C << 24) | (pal.orb3 & 0xFFFFFF), 0x00000000)
    RysujPoswiateRadialna(pBgG,  physW * 0.48,  physH * 0.42, physW * 0.56, physH * 0.54, (0x54 << 24) | (pal.orb4 & 0xFFFFFF), 0x00000000)
    RysujPoswiateRadialna(pBgG,  physW * 0.22,  physH * 0.12, physW * 0.44, physH * 0.40, (0x1E << 24) | (pal.accent3 & 0xFFFFFF), 0x00000000)
}

NazwaStatusuKodu(st) {
    switch st {
        case "valid":             return "DZIAŁA"
        case "invalid":           return "NIE DZIAŁA"
        case "verifying":         return "WERYFIKACJA..."
        case "condition_not_met": return "WARUNEK SKLEPU"
        case "manual_needed":     return "WYMAGA AKCJI"
        default:                  return "NIEZWERYFIKOWANY"
    }
}

KolorStatusuKodu(st) {
    switch st {
        case "valid":             return 0xFF34D399
        case "invalid":           return 0xFFF43F5E
        case "verifying":         return 0xFF38BDF8
        case "condition_not_met": return 0xFFFBBF24
        case "manual_needed":     return 0xFFC084FC
        default:                  return 0xFF94A3B8
    }
}

PobierzPrzefiltrowaneKody() {
    global listaKodow, aktywnyFiltr, aktywneSort
    out := []
    for c in listaKodow {
        if (aktywnyFiltr = "valid" && c.status != "valid")
            continue
        if (aktywnyFiltr = "unverified" && c.status != "unverified" && c.status != "verifying")
            continue
        if (aktywnyFiltr = "invalid" && c.status != "invalid" && c.status != "condition_not_met" && c.status != "manual_needed")
            continue
        out.Push(c)
    }
    static rankMap := Map("valid",5,"verifying",4,"condition_not_met",3,"unverified",2,"manual_needed",1,"invalid",0)
    if (aktywneSort = "status")
        SortujTabliceMalejaco(out, (a, b) => ((rankMap.Has(a.status) ? rankMap[a.status] : 0) != (rankMap.Has(b.status) ? rankMap[b.status] : 0) ? (rankMap.Has(a.status) ? rankMap[a.status] : 0) > (rankMap.Has(b.status) ? rankMap[b.status] : 0) : a.confidence > b.confidence))
    else if (aktywneSort = "sources")
        SortujTabliceMalejaco(out, (a, b) => (a.sourceCount != b.sourceCount ? a.sourceCount > b.sourceCount : a.confidence > b.confidence))
    else if (aktywneSort = "discount")
        SortujTabliceMalejaco(out, (a, b) => (a.requirements.discountPercent != b.requirements.discountPercent ? a.requirements.discountPercent > b.requirements.discountPercent : (a.requirements.discountAmount != b.requirements.discountAmount ? a.requirements.discountAmount > b.requirements.discountAmount : a.confidence > b.confidence)))
    else
        SortujTabliceMalejaco(out, (a, b) => (a.confidence != b.confidence ? a.confidence > b.confidence : a.sourceCount > b.sourceCount))
    return out
}

RysujPasekSkanowania(g, x, y, w, h, r, faza, vis, kolGlow, kolAkcent) {
    global pSharedPath, fnSetClipPath, fnResetClip
    if (vis <= 0.004)
        return
    WypelnijSciezkeZaokraglona(pSharedPath, x, y, w, h, r)
    DllCall(fnSetClipPath, "ptr", g, "ptr", pSharedPath, "int", 0)
    barY := y + h - 3.0
    RysujZaokraglonyRect(g, x + 12, barY, w - 24, 2.4, 1.2, (Round(42 * vis) << 24) | (kolGlow & 0xFFFFFF), 0, 0)
    u := faza - Floor(faza)
    eased := (u < 0.5) ? (2.0 * u * u) : (1.0 - ((-2.0 * u + 2.0) ** 2) * 0.5)
    segW := 96.0 + 52.0 * Sin(u * 3.14159265)
    segX := (x - segW * 0.85) + (w + segW * 1.70) * eased
    polW := segW * 0.5
    haloCol := MieszajKolor(kolAkcent, kolGlow, 0.55) & 0xFFFFFF
    haloMid := (Round(95 * vis) << 24) | haloCol
    WypelnijGradientProstokat(g, segX - 10.0, barY - 2.6, polW + 10.5, 5.2, haloCol, haloMid, false)
    WypelnijGradientProstokat(g, segX + polW, barY - 2.6, polW + 10.5, 5.2, haloMid, haloCol, false)
    coreCol := MieszajKolor(kolGlow, 0xFFFFFFFF, 0.65) & 0xFFFFFF
    coreMid := (Round(235 * vis) << 24) | coreCol
    WypelnijGradientProstokat(g, segX, barY - 0.2, polW + 0.5, 2.6, coreCol, coreMid, false)
    WypelnijGradientProstokat(g, segX + polW, barY - 0.2, polW + 0.5, 2.6, coreMid, coreCol, false)
    DllCall(fnResetClip, "ptr", g)
}

RenderUI(trybSzybki := false) {
    global APP_TITLE, APP_VERSION, okno, oknoOtwarte, oknoZminimalizowane, oknoZmaksymalizowane, memDC, bgDC, bgPrevDC, pG, physW, physH, uiScale, uiW, uiH, ui
    global wavePhase, auroraPhase, animTgl, velTgl, animHover, czcionki, formaty
    global pCardRightPath, pPreviewClipPath, pListClipPath, pConsoleClipPath, pLogoBmp, pVerifyBmp, verifyThumbAnim, pSharedPen
    global fnBitBlt, fnAlphaBlend, fnGetDC, fnReleaseDC, fnDrawImageRect, fnSetClipPath, fnResetClip, fnSetPenColor, fnSetPenWidth, fnDrawLine, fnDrawEllipse
    global fnResetWorldTransform, fnScaleWorldTransform
    global optAiTryb, optAiWeb, optWszystkieStrony, optLaczDuplikaty, optWidocznaPrzegl, optAutoUpdate, optUpdateZrodlo, optAutostart, optHud, optDzwiekiUI, ostatnieSklepy
    global listaKodow, wybranyKod, aktywnyFiltr, aktywneSort, rozwinAltKody, statStrony, statDuplikaty
    global kodyScroll, animKodyScroll, kodyMaxScroll, kodyHitboxes, skanWToku, weryfWToku, weryfStatusTekst, weryfKrokTekst
    global bazaStatusTekst, animStatusKolor, statusAnim, scanVis, scanPhase, logEntryAnim, logLista, logScroll, animLogScroll
    global clickX, clickY, clickPulse, modalTryb, modalAnim, cursorSprite, bokehMotes
    global smoothMouseX, smoothMouseY, cursorGlowAlpha, themeMix, renderWToku, autoUpdateWToku, updAnimTryb, updAnimT, updAnimPhase, updVis, updOczekujacaWersja

    if (renderWToku || !memDC || !bgDC || !pG || !IsObject(ui))
        return
    Critical("On")
    renderWToku := true
    try {
        pal := PobierzAktywnaPalete()
        DllCall(fnResetWorldTransform, "ptr", pG)

        if (!trybSzybki && themeMix < 0.995 && bgPrevDC && fnAlphaBlend) {
            eTheme := 1.0 - (1.0 - themeMix) ** 3
            aTheme := Clamp(Round(eTheme * 255), 0, 255)
            DllCall(fnBitBlt, "ptr", memDC, "int", 0, "int", 0, "int", physW, "int", physH,
                "ptr", bgPrevDC, "int", 0, "int", 0, "uint", 0x00CC0020)
            DllCall(fnAlphaBlend, "ptr", memDC, "int", 0, "int", 0, "int", physW, "int", physH,
                "ptr", bgDC, "int", 0, "int", 0, "int", physW, "int", physH, "uint", (aTheme << 16))
        } else {
            DllCall(fnBitBlt, "ptr", memDC, "int", 0, "int", 0, "int", physW, "int", physH,
                "ptr", bgDC, "int", 0, "int", 0, "uint", 0x00CC0020)
        }

        mixA := 0.5 + 0.5 * Sin(auroraPhase)
        pulse := 0.5 + 0.5 * Sin(wavePhase * 1.4)

        if (uiScale != 1.0)
            DllCall(fnScaleWorldTransform, "ptr", pG, "float", uiScale, "float", uiScale, "int", 0)

        if !trybSzybki {
            for pt in bokehMotes {
                py := Mod(pt.by - auroraPhase * pt.sp, 1.0)
                if (py < 0.0)
                    py += 1.0
                px := pt.bx + 0.018 * Sin(auroraPhase * 0.52 + pt.ph)
                twinkle := 0.5 + 0.5 * Sin(auroraPhase * 1.1 + pt.ph * 2.1)
                edgeFade := Min(1.0, Min(py * 6.0, (1.0 - py) * 6.0))
                mA := Round((18 + 46 * twinkle) * edgeFade)
                if (mA > 5)
                    WypelnijKolo(pG, px * uiW - pt.r * 0.5, py * uiH - pt.r * 0.5, pt.r, (mA << 24) | 0xFFFFFF)
            }
        }
        if (cursorSprite && cursorGlowAlpha > 0.02 && smoothMouseX > -400.0 && smoothMouseY > -400.0) {
            gRoz := 190.0 + 36.0 * cursorGlowAlpha
            DllCall(fnDrawImageRect, "ptr", pG, "ptr", cursorSprite,
                "float", smoothMouseX - gRoz * 0.5, "float", smoothMouseY - gRoz * 0.5, "float", gRoz, "float", gRoz)
        }

        cntAll := listaKodow.Length, cntValid := 0, cntUnv := 0, cntInv := 0
        bestRab := "—", bestSc := -1.0
        for c in listaKodow {
            if (c.status = "valid")
                cntValid += 1
            else if (c.status = "unverified" || c.status = "verifying")
                cntUnv += 1
            else
                cntInv += 1
            sc := c.requirements.discountPercent * 10.0 + c.requirements.discountAmount * 0.2 + (c.status = "valid" ? 1000.0 : 0.0)
            lbl := (c.verifySavings != "") ? c.verifySavings : c.discountLabel
            if (sc > bestSc && lbl != "" && lbl != "Rabat") {
                bestSc := sc, bestRab := lbl
            }
        }

        ; 1. GÓRNY PASEK
        logoOffX := 0
        if pLogoBmp {
            DllCall(fnDrawImageRect, "ptr", pG, "ptr", pLogoBmp, "float", ui.brandX, "float", 20.0, "float", 24.0, "float", 24.0)
            logoOffX := 29
        }
        akcentBrand := MieszajKolor(pal.accent1, pal.accent2, mixA)
        RysujTekst(pG, "Promo Codes", ui.brandX + logoOffX, 18, 108, 28, czcionki["brand"], akcentBrand, formaty["leftM"])
        RysujTekst(pG, "Finder", ui.brandX + logoOffX + 104, 18, 60, 28, czcionki["brand"], 0xFFFFFFFF, formaty["leftM"])

        hVer := animHover["btnVersion"], lVer := -1.0 * hVer
        verDisp := APP_VERSION (APP_EDITION = "Admin" ? " - ADMIN" : "")
        RysujZaokraglonyGradientRect(pG, ui.verX, 21 + lVer, ui.verW, 22, 11,
            (Round(165 + 45 * hVer) << 24) | (pal.accent1 & 0xFFFFFF), (Round(165 + 45 * hVer) << 24) | (pal.accent2 & 0xFFFFFF),
            MieszajKolor(0x65FFFFFF, 0xE8FFFFFF, hVer), 0.95)
        RysujTekst(pG, verDisp, ui.verX, 21 + lVer, ui.verW, 22, czcionki["tiny"], 0xFFFFFFFF, formaty["center"])

        hMotyw := animHover["btnMotyw"], lMotyw := -1.3 * hMotyw
        RysujZaokraglonyRect(pG, ui.motywX, 19 + lMotyw, ui.motywW, 26, 13,
            MieszajKolor(0x700B1028, (0x9C << 24) | (pal.accent1 & 0xFFFFFF), hMotyw),
            MieszajKolor((0x55 << 24) | (pal.accent3 & 0xFFFFFF), 0xE8FFFFFF, hMotyw), 1.0)
        WypelnijKolo(pG, ui.motywX + 10, 28 + lMotyw, 8, pal.accent1)
        RysujTekst(pG, pal.nazwa, ui.motywX + 21, 19 + lMotyw, ui.motywW - 26, 26, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])

        hME := animHover["btnMotywEdit"], lME := -1.3 * hME
        RysujZaokraglonyGradientRect(pG, ui.motywEditX, 19 + lME, ui.motywEditW, 26, 13,
            MieszajKolor(0x780B1028, (0xC6 << 24) | (pal.accent1 & 0xFFFFFF), hME),
            MieszajKolor(0x78131A38, (0xC6 << 24) | (pal.accent2 & 0xFFFFFF), hME),
            MieszajKolor((0x62 << 24) | (pal.accent2 & 0xFFFFFF), 0xF0FFFFFF, hME), 1.0)
        WypelnijKolo(pG, ui.motywEditX + 5.5, 28 + lME, 7.5, pal.accent1)
        WypelnijKolo(pG, ui.motywEditX + 13.0, 28 + lME, 7.5, pal.accent2)

        RysujZaokraglonyRect(pG, ui.navX, 16, ui.navW, 32, 16, pal.glassBg, (0x46 << 24) | (pal.cardBorder & 0xFFFFFF), 1.0)
        RysujMiniPigulkeNav(pG, ui.navX1, 19, ui.navItemW, 26, "Kody: " cntAll, (cntAll > 0 ? 1.0 : 0.2), 0.0, pal.yAccent, pal.trackBg)
        RysujMiniPigulkeNav(pG, ui.navX2, 19, ui.navItemW, 26, "Działają: " cntValid, (cntValid > 0 ? 1.0 : 0.2), 0.0, pal.autoAccent, pal.trackBg)
        RysujMiniPigulkeNav(pG, ui.navX3, 19, ui.navItemW, 26, "Głęboki: " (optWszystkieStrony ? "ON" : "OFF"), animTgl["wszystkie"], animHover["navDeep"], pal.rAccent, pal.trackBg)
        RysujMiniPigulkeNav(pG, ui.navX4, 19, ui.navW4,    26, "Update: " (optAutoUpdate ? "ON" : "OFF"), animTgl["autoupdate"], animHover["navAutoUpd"], pal.lAccent, pal.trackBg)

        hMin := animHover["btnMin"], lMin := -1.5 * hMin
        RysujZaokraglonyRect(pG, ui.minX, 16 + lMin, ui.btnW, 32, 16,
            MieszajKolor(0x740C1230, (0x96 << 24) | (pal.accent1 & 0xFFFFFF), hMin), MieszajKolor(0x45FFFFFF, 0xD2FFFFFF, hMin), 1.0)
        RysujTekst(pG, "— Min", ui.minX, 16 + lMin, ui.btnW, 32, czcionki["tiny"], 0xFFF1F5F9, formaty["center"])

        hMax := animHover["btnMax"], lMax := -1.5 * hMax
        RysujZaokraglonyRect(pG, ui.maxX, 16 + lMax, ui.btnW, 32, 16,
            MieszajKolor(0x740E1538, (0x9C << 24) | (pal.accent2 & 0xFFFFFF), hMax), MieszajKolor(0x45C4B5FD, 0xDCFFFFFF, hMax), 1.0)
        RysujTekst(pG, oknoZmaksymalizowane ? "❐ Okno" : "□ Max", ui.maxX, 16 + lMax, ui.btnW, 32, czcionki["tiny"], 0xFFF1F5F9, formaty["center"])

        hCl := animHover["btnCloseBg"], lCl := -1.5 * hCl
        RysujZaokraglonyGradientRect(pG, ui.closeX, 16 + lCl, ui.btnW, 32, 16,
            MieszajKolor(0xF5F8FAFC, 0xFFE0E7FF, hCl), MieszajKolor(0xEBE2E8F0, 0xFFC4B5FD, hCl), 0, 0)
        RysujTekst(pG, "✕ Tło", ui.closeX, 16 + lCl, ui.btnW, 32, czcionki["tiny"], 0xFF0F0A26, formaty["center"])

        hKill := animHover["btnKill"], lKill := -1.5 * hKill
        RysujZaokraglonyGradientRect(pG, ui.killX, 16 + lKill, ui.killW, 32, 16,
            MieszajKolor(0xECE11D48, 0xFFFF2E63, hKill), MieszajKolor(0xEC9F1239, 0xFFE11D48, hKill), MieszajKolor(0x60FDA4AF, 0xEEFFFFFF, hKill), 1.0)
        RysujTekst(pG, "KILL", ui.killX, 16 + lKill, ui.killW, 32, czcionki["tiny"], 0xFFFFFFFF, formaty["center"])

        ; 2. PASEK STATUSU + AUTO-UPDATE
        stEased := 1.0 - (1.0 - statusAnim) ** 3
        RysujZaokraglonyRect(pG, ui.stX, ui.stY, ui.stW, ui.stH, 15, pal.glassBg,
            MieszajKolor((0x46 << 24) | (pal.accent1 & 0xFFFFFF), (0x74 << 24) | (pal.accent2 & 0xFFFFFF), mixA), 1.0)
        DllCall(fnSetPenColor, "ptr", pSharedPen, "uint", 0x26FFFFFF)
        DllCall(fnSetPenWidth, "ptr", pSharedPen, "float", 1.0)
        DllCall(fnDrawLine, "ptr", pG, "ptr", pSharedPen, "float", ui.stX + 18.0, "float", ui.stY + 1.0, "float", ui.stX + ui.stW - 18.0, "float", ui.stY + 1.0)
        WypelnijKolo(pG, ui.stX + 14 - 2.2 * pulse, ui.stY + 11 - 2.2 * pulse, 8 + 4.4 * pulse, (Round(48 + 60 * pulse) << 24) | (animStatusKolor & 0xFFFFFF))
        WypelnijKolo(pG, ui.stX + 14, ui.stY + 11, 8, animStatusKolor)
        RysujTekst(pG, bazaStatusTekst, ui.stTxtX, ui.stY + (1.0 - stEased) * 4.0, ui.stTxtW, ui.stH, czcionki["pillNorm"], (Round(75 + 180 * stEased) << 24) | 0xF1F5F9, formaty["leftM"])


        hHp := animHover["btnHelpReport"], lHp := -1.2 * hHp
        RysujZaokraglonyRect(pG, ui.helpX, 59 + lHp, ui.helpW, 24, 12,
            MieszajKolor(0x74101736, (0xAA << 24) | (pal.accent1 & 0xFFFFFF), hHp), MieszajKolor((0x52 << 24) | (pal.accent1 & 0xFFFFFF), 0xE8FFFFFF, hHp), 1.0)
        WypelnijKolo(pG, ui.helpX + 8, 68 + lHp, 6, pal.accent3)
        RysujTekst(pG, "Asystent / Zgłoś", ui.helpX + 15, 59 + lHp, ui.helpW - 19, 24, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])

        hGp := animHover["btnGhProfile"], lGp := -1.2 * hGp
        RysujZaokraglonyRect(pG, ui.ghProfX, 59 + lGp, ui.ghProfW, 24, 12,
            MieszajKolor(0x74101736, (0xAA << 24) | (pal.accent2 & 0xFFFFFF), hGp), MieszajKolor((0x52 << 24) | (pal.accent2 & 0xFFFFFF), 0xE8FFFFFF, hGp), 1.0)
        RysujTekst(pG, "↗ Sn6000w", ui.ghProfX + 4, 59 + lGp, ui.ghProfW - 8, 24, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])

        czyGH := (optUpdateZrodlo = "github")
        hUS := animHover["btnUpdateSrc"], lUS := -1.2 * hUS
        usDotCol := czyGH ? pal.autoAccent : pal.accent2
        RysujZaokraglonyRect(pG, ui.updSrcX, 59 + lUS, ui.updSrcW, 24, 12,
            MieszajKolor(0x74101736, (0xAA << 24) | (usDotCol & 0xFFFFFF), hUS), MieszajKolor((0x56 << 24) | (usDotCol & 0xFFFFFF), 0xE8FFFFFF, hUS), 1.0)
        WypelnijKolo(pG, ui.updSrcX + 8, 68 + lUS, 6, usDotCol)
        RysujTekst(pG, czyGH ? "GitHub" : "ZIP", ui.updSrcX + 15, 59 + lUS, ui.updSrcW - 19, 24, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])

        hUD := animHover["btnUpdateDir"], lUD := -1.2 * hUD
        RysujZaokraglonyRect(pG, ui.updDirX, 59 + lUD, 28, 24, 12,
            MieszajKolor(0x74101736, (0xAC << 24) | (pal.accent2 & 0xFFFFFF), hUD), MieszajKolor((0x52 << 24) | (pal.accent2 & 0xFFFFFF), 0xE8FFFFFF, hUD), 1.0)
        ikKol := MieszajKolor(0xFFD0DCF0, 0xFFFFFFFF, hUD)
        RysujZaokraglonyRect(pG, ui.updDirX + 8, 66 + lUD, 6, 3, 1.2, ikKol, 0, 0)
        RysujZaokraglonyRect(pG, ui.updDirX + 8, 68 + lUD, 12, 8.5, 2.0, 0, ikKol, 1.35)

        if (updVis > 0.02) {
            barA := Clamp(Round(235 * updVis), 0, 235)
            if (updAnimTryb = "check") {
                sPos := 0.5 - 0.5 * Cos(updAnimPhase * 1.15)
                sW := Min(190.0, ui.stW * 0.30)
                RysujZaokraglonyGradientRect(pG, ui.stX + 12 + (ui.stW - 24 - sW) * sPos, ui.stY + ui.stH - 2.5, sW, 2.2, 1.1,
                    (Round(barA * 0.22) << 24) | (pal.accent1 & 0xFFFFFF), (barA << 24) | (pal.accent2 & 0xFFFFFF), 0, 0)
            } else if (updAnimTryb = "found" || autoUpdateWToku) {
                pFill := autoUpdateWToku ? 1.0 : (1.0 - (1.0 - Clamp(updAnimT, 0.0, 1.0)) ** 2)
                RysujZaokraglonyGradientRect(pG, ui.stX + 12, ui.stY + ui.stH - 2.5, Max(10.0, (ui.stW - 24) * pFill), 2.2, 1.1,
                    (barA << 24) | (pal.accent1 & 0xFFFFFF), (barA << 24) | (pal.autoAccent & 0xFFFFFF), 0, 0)
            }
        }

        hUpd := animHover["btnUpdate"], lUpd := -1.2 * hUpd
        updAkt := (updAnimTryb = "check" || updAnimTryb = "found" || autoUpdateWToku)
        updMoc := Max(hUpd, updVis * 0.88)
        RysujZaokraglonyGradientRect(pG, ui.updX, 59 + lUpd, ui.updW, 24, 12,
            MieszajKolor(pal.glassBg, (0xCC << 24) | (pal.accent1 & 0xFFFFFF), updMoc),
            MieszajKolor(pal.cardBg,  (0xCC << 24) | ((updAnimTryb = "found" || updAnimTryb = "done") ? (pal.autoAccent & 0xFFFFFF) : (pal.accent2 & 0xFFFFFF)), updMoc),
            MieszajKolor((0x68 << 24) | (pal.accent2 & 0xFFFFFF), 0xF0FFFFFF, Max(hUpd, updVis * 0.75)), 1.05)
        if updAkt {
            cx := ui.updX + 13.5, cy := 71.0 + lUpd
            DllCall(fnSetPenColor, "ptr", pSharedPen, "uint", 0x55FFFFFF)
            DllCall(fnSetPenWidth, "ptr", pSharedPen, "float", 1.35)
            DllCall(fnDrawEllipse, "ptr", pG, "ptr", pSharedPen, "float", cx - 5.0, "float", cy - 5.0, "float", 10.0, "float", 10.0)
            WypelnijKolo(pG, cx + Cos(updAnimPhase * 2.2) * 4.8 - 2.3, cy + Sin(updAnimPhase * 2.2) * 4.8 - 2.3, 4.6, 0xFFFFFFFF)
        } else {
            WypelnijKolo(pG, ui.updX + 10.5, 68.5 + lUpd, 5.5, pal.autoAccent)
        }
        updEtyk := "Sprawdź aktualizacje"
        if (updAnimTryb = "check")
            updEtyk := "Sprawdzanie..."
        else if (updAnimTryb = "found")
            updEtyk := "Aktualizuję " updOczekujacaWersja "..."
        else if autoUpdateWToku
            updEtyk := "Instaluję aktualizację..."
        else if (updAnimTryb = "done")
            updEtyk := "Aktualna (" APP_VERSION (APP_EDITION = "Admin" ? " - ADMIN" : "") ")"
        RysujTekst(pG, updEtyk, ui.updX + 20, 59 + lUpd, ui.updW - 26, 24, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])

        ; 3. LEWA GÓRNA KARTA: WYSZUKIWARKA KODÓW RABATOWYCH
        RysujZaokraglonyRect(pG, ui.srX, ui.srY, ui.srW, ui.srH, 20, pal.cardBg, pal.cardBorder, 1.2)
        DllCall(fnSetPenColor, "ptr", pSharedPen, "uint", 0x24FFFFFF)
        DllCall(fnSetPenWidth, "ptr", pSharedPen, "float", 1.0)
        DllCall(fnDrawLine, "ptr", pG, "ptr", pSharedPen, "float", ui.srX + 22.0, "float", ui.srY + 1.0, "float", ui.srX + ui.srW - 22.0, "float", ui.srY + 1.0)
        RysujTekst(pG, "Wyszukiwarka kodów • AI", ui.srInX, ui.srY + 11, 214, 24, czcionki["cardH"], 0xFFFFFFFF, formaty["leftM"])

        hNl := animHover["btnNewsletter"], lNl := -1.1 * hNl
        nlBtnX := ui.srX + ui.srW - 438
        nlDotCol := (newsletterEmail != "") ? 0xFF34D399 : 0xFF94A3B8
        RysujZaokraglonyRect(pG, nlBtnX, ui.srY + 12 + lNl, 94, 22, 11,
            MieszajKolor(pal.glassBg, (0xAA << 24) | (pal.accent2 & 0xFFFFFF), hNl * 0.45),
            MieszajKolor(pal.cardBorder, 0xD0FFFFFF, hNl), 1.0)
        WypelnijKolo(pG, nlBtnX + 8, ui.srY + 20 + lNl, 6, nlDotCol)
        RysujTekst(pG, "E-mail / NL", nlBtnX + 16, ui.srY + 12 + lNl, 74, 22, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])

        aiReady := CzyAiGotowe()
        hAiCfg := animHover["btnAiConfig"], lAiCfg := -1.1 * hAiCfg
        aiBtnX := ui.srX + ui.srW - 338
        aiDotCol := (optAiTryb && aiReady) ? 0xFF34D399 : (optAiTryb ? 0xFFFBBF24 : 0xFF94A3B8)
        aiBtnTxt := (optAiTryb && aiReady) ? ("✦ AI: " NazwaDostawcyAI()) : (optAiTryb ? "✦ Skonfiguruj AI" : "AI: Wyłączone")
        RysujZaokraglonyGradientRect(pG, aiBtnX, ui.srY + 12 + lAiCfg, 136, 22, 11,
            MieszajKolor((0x72 << 24) | (pal.accent1 & 0xFFFFFF), (0xC8 << 24) | (pal.accent1 & 0xFFFFFF), hAiCfg),
            MieszajKolor((0x72 << 24) | (pal.accent2 & 0xFFFFFF), (0xC8 << 24) | (pal.accent2 & 0xFFFFFF), hAiCfg),
            MieszajKolor((0x96 << 24) | (aiDotCol & 0xFFFFFF), 0xF0FFFFFF, hAiCfg), 1.0)
        WypelnijKolo(pG, aiBtnX + 8, ui.srY + 20 + lAiCfg, 6, aiDotCol)
        RysujTekst(pG, aiBtnTxt, aiBtnX + 16, ui.srY + 12 + lAiCfg, 114, 22, czcionki["tiny"], 0xFFFFFFFF, formaty["center"])

        RysujZaokraglonyRect(pG, ui.srX + ui.srW - 196, ui.srY + 12, 86, 22, 11, pal.glassBg, pal.cardBorder, 0.9)
        RysujTekst(pG, "Strony: " statStrony, ui.srX + ui.srW - 196, ui.srY + 12, 86, 22, czcionki["tiny"], pal.accent3, formaty["center"])
        RysujZaokraglonyRect(pG, ui.srX + ui.srW - 104, ui.srY + 12, 88, 22, 11, pal.glassBg, pal.cardBorder, 0.9)
        RysujTekst(pG, "Duplikaty: " statDuplikaty, ui.srX + ui.srW - 104, ui.srY + 12, 88, 22, czcionki["tiny"], pal.accent3, formaty["center"])

        RysujZaokraglonyRect(pG, ui.srBoxX, ui.srBoxY, ui.srBoxW, 36, 18, pal.inputBg, (0x78 << 24) | (pal.accent1 & 0xFFFFFF), 1.2)
        RysujTekst(pG, "×", ui.srClrX, ui.srBoxY + 3, 24, 30, czcionki["cardH"], MieszajKolor(0xFF64748B, 0xFFF8FAFC, animHover["btnClear"]), formaty["center"])

        zajety := (skanWToku || weryfWToku)
        hSr := animHover["btnSearch"], lSr := -1.4 * hSr
        RysujZaokraglonyGradientRect(pG, ui.srBtnX, ui.srBoxY + lSr, ui.srBtnW, 36, 18,
            zajety ? 0x66334155 : MieszajKolor((0xE8 << 24) | (pal.accent1 & 0xFFFFFF), 0xFFFFFFFF, hSr * 0.2),
            zajety ? 0x661E293B : MieszajKolor((0xE8 << 24) | (pal.accent2 & 0xFFFFFF), 0xFFFFFFFF, hSr * 0.2),
            0x78FFFFFF, 1.0)
        RysujTekst(pG, skanWToku ? "Szukam..." : "Szukaj kodów", ui.srBtnX, ui.srBoxY + lSr, ui.srBtnW, 36, czcionki["pill"], 0xFFFFFFFF, formaty["center"])

        hVa := animHover["btnVerifyAll"], lVa := -1.4 * hVa
        if zajety {
            RysujZaokraglonyGradientRect(pG, ui.verAllX, ui.srBoxY + lVa, ui.verAllW, 36, 18,
                MieszajKolor(0xEEF43F5E, 0xFFFF2E63, hVa), MieszajKolor(0xEEBE123C, 0xFFE11D48, hVa), 0x80FFFFFF, 1.0)
            RysujTekst(pG, "■ Zatrzymaj", ui.verAllX, ui.srBoxY + lVa, ui.verAllW, 36, czcionki["pill"], 0xFFFFFFFF, formaty["center"])
        } else {
            mozeWeryf := (listaKodow.Length > 0)
            RysujZaokraglonyGradientRect(pG, ui.verAllX, ui.srBoxY + lVa, ui.verAllW, 36, 18,
                mozeWeryf ? MieszajKolor((0xE0 << 24) | (pal.autoAccent & 0xFFFFFF), 0xFFFFFFFF, hVa * 0.18) : 0x521E293B,
                mozeWeryf ? MieszajKolor((0xE0 << 24) | (pal.accent2 & 0xFFFFFF), 0xFFFFFFFF, hVa * 0.18) : 0x520F172A,
                mozeWeryf ? 0x78FFFFFF : 0x35FFFFFF, 1.0)
            RysujTekst(pG, "Zweryfikuj wszystkie", ui.verAllX, ui.srBoxY + lVa, ui.verAllW, 36, czcionki["pill"], mozeWeryf ? 0xFFFFFFFF : 0x80CBD5E1, formaty["center"])
        }

        Loop Min(8, ostatnieSklepy.Length) {
            sx := ui.srInX + (A_Index - 1) * (ui.stChipW + ui.stChipGap)
            hs := animHover["store" A_Index], ls := -1.3 * hs
            RysujZaokraglonyRect(pG, sx, ui.stChipY + ls, ui.stChipW, 24, 11,
                MieszajKolor(0x6C0C122D, (0xAA << 24) | (pal.accent1 & 0xFFFFFF), hs),
                MieszajKolor((0x44 << 24) | (pal.accent1 & 0xFFFFFF), 0xE5FFFFFF, hs), 0.95)
            WypelnijKolo(pG, sx + 7, ui.stChipY + 9.5 + ls, 5, pal.accent2)
            RysujTekst(pG, ostatnieSklepy[A_Index], sx + 14, ui.stChipY + ls, ui.stChipW - 18, 24, czcionki["tiny"],
                MieszajKolor(0xFFCBD5E1, 0xFFFFFFFF, hs), formaty["center"])
        }

        optMeta := [
            { id: "optAiTryb",    k: "ai",        txt: "Wykrywanie AI" },
            { id: "optAiWeb",     k: "aiweb",     txt: "AI Web + CDP" },
            { id: "optDuplikaty", k: "duplikaty", txt: "Łącz duplikaty" },
            { id: "optPrzegl",    k: "przegl",    txt: "Widoczna przegl." },
            { id: "optHud",       k: "hud",       txt: "Banery HUD" }
        ]
        for i, om in optMeta {
            ox := ui.srInX + (i - 1) * (ui.optW + ui.optGap)
            RysujWierszOpcjiKompakt(pG, ox, ui.optRowY, ui.optW, 26, om.txt, animTgl[om.k], animHover[om.id], pal, velTgl[om.k])
        }

        if (scanVis > 0.005)
            RysujPasekSkanowania(pG, ui.srX, ui.srY, ui.srW, ui.srH, 20, scanPhase, scanVis, pal.accent2, pal.accent1)

        ; 4. LEWA DOLNA KARTA: LISTA KODÓW RABATOWYCH
        RysujZaokraglonyRect(pG, ui.resX, ui.resY, ui.resW, ui.resH, 20, pal.cardBg, pal.cardBorder, 1.2)

        fltDefs := [
            { id: "fltAll",   key: "all",        x: ui.resInX,       w: 98,  lbl: "Wszystkie " cntAll },
            { id: "fltValid", key: "valid",      x: ui.resInX + 104, w: 98,  lbl: "Działające " cntValid },
            { id: "fltUnv",   key: "unverified", x: ui.resInX + 208, w: 126, lbl: "Niezweryf. " cntUnv },
            { id: "fltInv",   key: "invalid",    x: ui.resInX + 340, w: 112, lbl: "Niedział. " cntInv }
        ]
        for fd in fltDefs {
            aktF := (aktywnyFiltr = fd.key)
            hf := animHover[fd.id]
            if aktF {
                RysujZaokraglonyGradientRect(pG, fd.x, ui.fltY, fd.w, 25, 12,
                    (0xCC << 24) | (pal.accent1 & 0xFFFFFF), (0xCC << 24) | (pal.accent2 & 0xFFFFFF), 0xCCFFFFFF, 1.0)
            } else {
                RysujZaokraglonyRect(pG, fd.x, ui.fltY, fd.w, 25, 12,
                    MieszajKolor(pal.glassBg, (0x78 << 24) | (pal.accent1 & 0xFFFFFF), hf), MieszajKolor(pal.cardBorder, 0xD8FFFFFF, hf), 0.95)
            }
            RysujTekst(pG, fd.lbl, fd.x, ui.fltY, fd.w, 25, czcionki["tiny"], aktF ? 0xFFFFFFFF : 0xFFCBD5E1, formaty["center"])
        }

        static sortLabels := Map("confidence", "Sort: Pewność", "status", "Sort: Działające", "sources", "Sort: Źródła", "discount", "Sort: Rabat %")
        hSrt := animHover["btnSort"]
        RysujZaokraglonyRect(pG, ui.resInX + ui.resInW - 216, ui.fltY, 124, 25, 12,
            MieszajKolor(pal.glassBg, (0x88 << 24) | (pal.accent2 & 0xFFFFFF), hSrt), MieszajKolor(pal.cardBorder, 0xE5FFFFFF, hSrt), 0.95)
        RysujTekst(pG, sortLabels[aktywneSort], ui.resInX + ui.resInW - 216, ui.fltY, 124, 25, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])

        hCL := animHover["btnCopyList"]
        RysujZaokraglonyRect(pG, ui.resInX + ui.resInW - 86, ui.fltY, 86, 25, 12,
            MieszajKolor(pal.glassBg, (0x88 << 24) | (pal.accent1 & 0xFFFFFF), hCL), MieszajKolor(pal.cardBorder, 0xE5FFFFFF, hCL), 0.95)
        RysujTekst(pG, "Kopiuj listę", ui.resInX + ui.resInW - 86, ui.fltY, 86, 25, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])

        widoczneKody := PobierzPrzefiltrowaneKody()
        noweKodyHbs := []

        if (widoczneKody.Length = 0) {
            kodyMaxScroll := 0.0, kodyScroll := 0.0
            midY := ui.listY + ui.listH * 0.34
            WypelnijKolo(pG, ui.resInX + ui.resInW * 0.5 - 22, midY - 26, 44, (0x45 << 24) | (pal.accent1 & 0xFFFFFF))
            RysujTekst(pG, "✦", ui.resInX + ui.resInW * 0.5 - 22, midY - 26, 44, 44, czcionki["brand"], pal.accent3, formaty["center"])
            pusteH := (listaKodow.Length > 0) ? "Brak kodów w wybranym filtrze" : "Wpisz stronę sklepu, aby rozpocząć"
            pusteP := (listaKodow.Length > 0)
                ? "Zmień filtr powyżej, aby zobaczyć pozostałe znalezione kody."
                : "Silnik AI (Gemini Google Search / OpenAI / Groq / Ollama) przeszuka sieć i oficjalne strony sklepu, wytnie śmieci oraz wygasłe oferty, a weryfikator CDP z asystentem AI sprawdzi każdy kod w prawdziwym koszyku."
            RysujTekst(pG, pusteH, ui.resInX + 40, midY + 26, ui.resInW - 80, 24, czcionki["cardH"], 0xFFF8FAFC, formaty["center"])
            RysujTekst(pG, pusteP, ui.resInX + 70, midY + 54, ui.resInW - 140, 56, czcionki["cardP"], 0xFF94A3B8, formaty["left"])
        } else {
            lacznaWys := 0.0
            wysokosci := []
            for c in widoczneKody {
                ch := 92.0
                if (c.verifyMessage != "")
                    ch += 24.0
                if (rozwinAltKody.Has(c.code) && c.altDescriptions.Length > 0)
                    ch += 18.0 + Min(3, c.altDescriptions.Length) * 16.0
                wysokosci.Push(ch)
                lacznaWys += ch + 8.0
            }
            kodyMaxScroll := Max(0.0, lacznaWys - ui.listH)
            if (kodyScroll > kodyMaxScroll)
                kodyScroll := kodyMaxScroll

            if pListClipPath
                DllCall(fnSetClipPath, "ptr", pG, "ptr", pListClipPath, "int", 0)

            curY := ui.listY - animKodyScroll
            cW := ui.resInW - (kodyMaxScroll > 1.0 ? 10.0 : 0.0)
            for idx, c in widoczneKody {
                ch := wysokosci[idx]
                if (curY + ch >= ui.listY - 4 && curY <= ui.listY + ui.listH + 4)
                    RysujKarteKodu(pG, ui.resInX, curY, cW, ch, c, pal, noweKodyHbs)
                curY += ch + 8.0
            }

            if pListClipPath
                DllCall(fnResetClip, "ptr", pG)

            if (kodyMaxScroll > 1.0) {
                sbX := ui.resInX + ui.resInW - 5.0
                sbH := Max(28.0, ui.listH * (ui.listH / lacznaWys))
                sbY := ui.listY + (ui.listH - sbH) * Clamp(animKodyScroll / kodyMaxScroll, 0.0, 1.0)
                RysujZaokraglonyRect(pG, sbX, ui.listY, 4.0, ui.listH, 2.0, 0x26FFFFFF, 0, 0)
                RysujZaokraglonyRect(pG, sbX, sbY, 4.0, sbH, 2.0, (0xAA << 24) | (pal.accent1 & 0xFFFFFF), 0, 0)
            }
        }
        kodyHitboxes := noweKodyHbs

        ; 5. PRAWA KOLUMNA: WERYFIKATOR 16:9 + PLAN + STATYSTYKI + FALA
        RysujZaokraglonyRect(pG, ui.rightX, ui.topMainY, ui.rightW, ui.mainH, 20, (0xB8 << 24) | (pal.cardBg & 0xFFFFFF),
            MieszajKolor(pal.cardBorder, (0x80 << 24) | (pal.accent1 & 0xFFFFFF), mixA), 1.25)
        RysujTekst(pG, "Weryfikator na żywo", ui.rInX, ui.topMainY + 12, ui.rInW - 92, 24, czcionki["cardH"], 0xFFFFFFFF, formaty["leftM"])

        RysujZaokraglonyRect(pG, ui.rInX + ui.rInW - 86, ui.topMainY + 13, 86, 22, 11, pal.glassBg, pal.cardBorder, 0.9)
        RysujTekst(pG, weryfStatusTekst, ui.rInX + ui.rInW - 86, ui.topMainY + 13, 86, 22, czcionki["tiny"], weryfWToku ? pal.accent2 : pal.accent3, formaty["center"])

        if (pVerifyBmp && pPreviewClipPath) {
            DllCall(fnSetClipPath, "ptr", pG, "ptr", pPreviewClipPath, "int", 0)
            DllCall(fnDrawImageRect, "ptr", pG, "ptr", pVerifyBmp, "float", ui.pvX, "float", ui.pvY, "float", ui.pvW, "float", ui.pvH)
            if (verifyThumbAnim < 0.995) {
                tVeil := Round((1.0 - verifyThumbAnim) * 180)
                RysujZaokraglonyRect(pG, ui.pvX, ui.pvY, ui.pvW, ui.pvH, 14, (tVeil << 24) | 0x060716, 0, 0)
            }
            DllCall(fnResetClip, "ptr", pG)
            RysujZaokraglonyRect(pG, ui.pvX, ui.pvY, ui.pvW, ui.pvH, 14, 0, (0x78 << 24) | (pal.accent3 & 0xFFFFFF), 1.2)
            if (weryfKrokTekst != "") {
                RysujZaokraglonyRect(pG, ui.pvX + 8, ui.pvY + ui.pvH - 28, ui.pvW - 16, 21, 8, 0xD8050612, 0x42FFFFFF, 0.8)
                RysujTekst(pG, weryfKrokTekst, ui.pvX + 14, ui.pvY + ui.pvH - 28, ui.pvW - 28, 21, czcionki["tiny"], 0xFFFFFFFF, formaty["leftM"])
            }
        } else {
            RysujZaokraglonyRect(pG, ui.pvX, ui.pvY, ui.pvW, ui.pvH, 14, pal.glassBg, pal.cardBorder, 1.0)
            RysujTekst(pG, weryfWToku ? (weryfKrokTekst != "" ? weryfKrokTekst : "Uruchamianie przeglądarki...") : "Podgląd przeglądarki (16:9)",
                ui.pvX + 12, ui.pvY + ui.pvH * 0.36, ui.pvW - 24, 22, czcionki["meta"], 0xFF94A3B8, formaty["center"])
            if !weryfWToku
                RysujTekst(pG, "Pojawi się automatycznie podczas weryfikacji kodu", ui.pvX + 12, ui.pvY + ui.pvH * 0.54, ui.pvW - 24, 20, czcionki["tiny"], 0xFF64748B, formaty["center"])
        }

        RysujZaokraglonyRect(pG, ui.rInX, ui.planY, ui.rInW, ui.planH, 13, pal.glassBg, (0x44 << 24) | (pal.cardBorder & 0xFFFFFF), 1.0)
        RysujTekst(pG, "Plan weryfikacji AI (wg analizy kodu)", ui.rInX + 11, ui.planY + 7, ui.rInW - 22, 18, czcionki["tiny"], pal.accent3, formaty["leftM"])
        wybObj := 0
        for c in listaKodow {
            if (c.code = wybranyKod) {
                wybObj := c
                break
            }
        }
        if (!IsObject(wybObj) && listaKodow.Length > 0)
            wybObj := listaKodow[1]

        if IsObject(wybObj) {
            kroki := (wybObj.verifyStepsDone.Length > 0) ? wybObj.verifyStepsDone : wybObj.requirements.actionPlan
            ky := ui.planY + 27
            maxK := Floor((ui.planH - 32) / 17)
            Loop Min(maxK, kroki.Length) {
                RysujTekst(pG, "▸ " kroki[A_Index], ui.rInX + 11, ky, ui.rInW - 22, 17, czcionki["tiny"], 0xFFE2E8F0, formaty["leftM"])
                ky += 17
            }
        } else {
            RysujTekst(pG, "Wybierz kod i kliknij Zweryfikuj, aby automatycznie spełnić warunki kodu w sklepie.",
                ui.rInX + 11, ui.planY + 29, ui.rInW - 22, ui.planH - 34, czcionki["cardP"], 0xFF94A3B8, formaty["left"])
        }

        RysujKafelekStat(pG, ui.rInX,                       ui.statY,                 ui.statW, ui.statH, "Przeszukane strony",  String(statStrony),    0xFFFFFFFF, pal)
        RysujKafelekStat(pG, ui.rInX + ui.statW + ui.statGap, ui.statY,               ui.statW, ui.statH, "Połączone duplikaty", String(statDuplikaty), 0xFFFFFFFF, pal)
        RysujKafelekStat(pG, ui.rInX,                       ui.statY + ui.statH + 8,  ui.statW, ui.statH, "Zweryfikowane OK",    String(cntValid),      pal.autoAccent, pal)
        RysujKafelekStat(pG, ui.rInX + ui.statW + ui.statGap, ui.statY + ui.statH + 8, ui.statW, ui.statH, "Najlepszy rabat",    bestRab,               pal.accent2, pal)

        if pCardRightPath {
            DllCall(fnSetClipPath, "ptr", pG, "ptr", pCardRightPath, "int", 0)
            RysujFaleMotywu(pG, ui.rightX - 4, ui.waveY, ui.rightW + 8, wavePhase, auroraPhase, pal)
            DllCall(fnResetClip, "ptr", pG)
        }

        ; 6. KONSOLA ZDARZEŃ
        RysujZaokraglonyRect(pG, ui.conX, ui.conY, ui.conW, ui.conH, 16, (0xC6 << 24) | (pal.bg1 & 0xFFFFFF),
            MieszajKolor((0x52 << 24) | (pal.accent1 & 0xFFFFFF), (0x72 << 24) | (pal.accent2 & 0xFFFFFF), mixA), 1.15)
        WypelnijKolo(pG, ui.conX + 14, ui.conY + 14, 7, pal.accent2)
        RysujTekst(pG, "Konsola zdarzeń (" logLista.Length ")" (logScroll > 0 ? "  ↑" : ""),
            ui.conX + 28, ui.conY + 7, 260, 22, czcionki["meta"], 0xFFE2E8F0, formaty["leftM"])

        hLCp := animHover["btnLogCopy"], lLCp := -1.2 * hLCp
        RysujZaokraglonyRect(pG, ui.logCpX, ui.conY + 8 + lLCp, ui.logCpW, 22, 10,
            MieszajKolor(0x60121936, (0xA4 << 24) | (pal.accent2 & 0xFFFFFF), hLCp), MieszajKolor(0x4594A3B8, 0xE5FFFFFF, hLCp), 1.0)
        RysujTekst(pG, "Kopiuj", ui.logCpX, ui.conY + 8 + lLCp, ui.logCpW, 22, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])

        hLCl := animHover["btnLogClear"], lLCl := -1.2 * hLCl
        RysujZaokraglonyRect(pG, ui.logClrX, ui.conY + 8 + lLCl, ui.logClrW, 22, 10,
            MieszajKolor(0x55241428, 0x9CF43F5E, hLCl), MieszajKolor(0x45FDA4AF, 0xE5FFFFFF, hLCl), 1.0)
        RysujTekst(pG, "Wyczyść", ui.logClrX, ui.conY + 8 + lLCl, ui.logClrW, 22, czcionki["tiny"], 0xFFFDA4AF, formaty["center"])

        DllCall(fnSetPenColor, "ptr", pSharedPen, "uint", (0x2A << 24) | (pal.accent3 & 0xFFFFFF))
        DllCall(fnSetPenWidth, "ptr", pSharedPen, "float", 1.0)
        DllCall(fnDrawLine, "ptr", pG, "ptr", pSharedPen, "float", ui.conX + 12, "float", ui.conY + 33, "float", ui.conX + ui.conW - 12, "float", ui.conY + 33)

        totalLogs := logLista.Length
        if (totalLogs = 0) {
            RysujTekst(pG, "Oczekiwanie na zdarzenia...", ui.conX + 14, ui.conY + 48, ui.conW - 28, 22, czcionki["mono"], 0xFF64748B, formaty["leftM"])
        } else {
            if pConsoleClipPath
                DllCall(fnSetClipPath, "ptr", pG, "ptr", pConsoleClipPath, "int", 0)
            baseScroll := Floor(animLogScroll)
            fracScroll := animLogScroll - baseScroll
            endIdx := Clamp(totalLogs - baseScroll, 1, totalLogs)
            startIdx := Max(1, endIdx - ui.conVisLines)
            visCount := Min(ui.conVisLines, endIdx)
            rowY := (ui.conY + 37) + (fracScroll * 17.0) - ((endIdx - startIdx + 1 - visCount) * 17.0)
            logEased := 1.0 - (1.0 - logEntryAnim) ** 3
            Loop (endIdx - startIdx + 1) {
                curIdx := startIdx + A_Index - 1
                entry := logLista[curIdx]
                czyNowy := (curIdx = totalLogs && logScroll = 0 && logEntryAnim < 0.995)
                dy := czyNowy ? (1.0 - logEased) * 5.0 : 0.0
                aRow := czyNowy ? Round(85 + 170 * logEased) : 255
                txtCol := entry.typ = "ERR" ? 0xFECDD3 : (entry.typ = "WARN" ? 0xFEF3C7 : 0xE2E8F0)

                RysujTekst(pG, entry.czas, ui.conX + 14, rowY + dy, 58, 16, czcionki["mono"], (aRow << 24) | 0x64748B, formaty["leftM"])
                RysujZaokraglonyRect(pG, ui.conX + 74, rowY + 1 + dy, 54, 14, 5, (Round(0x36 * aRow / 255) << 24) | (entry.kolor & 0xFFFFFF), (Round(0x75 * aRow / 255) << 24) | (entry.kolor & 0xFFFFFF), 0.8)
                RysujTekst(pG, entry.typ, ui.conX + 74, rowY + dy, 54, 16, czcionki["monoBold"], (aRow << 24) | (entry.kolor & 0xFFFFFF), formaty["center"])
                RysujTekst(pG, entry.tekst, ui.conX + 136, rowY + dy, Max(180, ui.conW - 150), 16, czcionki["mono"], (aRow << 24) | txtCol, formaty["leftM"])
                rowY += 17
            }
            if pConsoleClipPath
                DllCall(fnResetClip, "ptr", pG)
        }

        ; 7. STOPKA
        RysujTekst(pG, APP_TITLE " • GitHub: " GITHUB_REPO " • Kliknij wersję, aby zobaczyć listę zmian • CDP + AI",
            16, ui.footY, uiW - 32, 16, czcionki["tiny"], 0x99CBD5E1, formaty["center"])

        ; 8. KREATOR WŁASNEGO MOTYWU
        if (modalTryb != "" && modalAnim > 0.005)
            RysujModalOverlay(pG, pal, pulse, mixA)

        ; 9. CLICK RIPPLE
        if (clickPulse > 0.01) {
            cpE := 1.0 - (1.0 - clickPulse) ** 2
            rRad1 := 7.0 + (1.0 - cpE) * 34.0
            DllCall(fnSetPenColor, "ptr", pSharedPen, "uint", (Round(clickPulse * 115) << 24) | (pal.accent3 & 0xFFFFFF))
            DllCall(fnSetPenWidth, "ptr", pSharedPen, "float", 1.6 * clickPulse + 0.5)
            DllCall(fnDrawEllipse, "ptr", pG, "ptr", pSharedPen, "float", clickX - rRad1, "float", clickY - rRad1, "float", rRad1 * 2, "float", rRad1 * 2)
        }

        if (!trybSzybki && oknoOtwarte && !oknoZminimalizowane) {
            hdc := DllCall(fnGetDC, "ptr", okno.Hwnd, "ptr")
            if hdc {
                DllCall(fnBitBlt, "ptr", hdc, "int", 0, "int", 0, "int", physW, "int", physH,
                    "ptr", memDC, "int", 0, "int", 0, "uint", 0x00CC0020)
                DllCall(fnReleaseDC, "ptr", okno.Hwnd, "ptr", hdc)
            }
        }
    } finally {
        renderWToku := false
        Critical("Off")
    }
}

RysujKarteKodu(g, x, y, w, h, c, pal, hbs) {
    global czcionki, formaty, wybranyKod, hoveredId, rozwinAltKody, weryfWToku, kodySrcMap
    isSel := (wybranyKod = c.code)
    stKol := KolorStatusuKodu(c.status)
    bgKol := (c.status = "valid") ? MieszajKolor(pal.glassBg, 0x4010B981, 0.35) : pal.glassBg
    bdrKol := (c.status = "valid") ? 0xB034D399 : (isSel ? ((0xCC << 24) | (pal.accent2 & 0xFFFFFF)) : ((0x48 << 24) | (pal.cardBorder & 0xFFFFFF)))

    RysujZaokraglonyRect(g, x, y, w, h, 14, bgKol, bdrKol, isSel ? 1.35 : 1.0)

    codeW := Clamp(StrLen(c.code) * 9.0 + 40, 92, 212)
    isHovCopy := (hoveredId = "copy:" c.code)
    RysujZaokraglonyRect(g, x + 12, y + 10, codeW, 25, 9,
        isHovCopy ? ((0xA8 << 24) | (pal.accent1 & 0xFFFFFF)) : pal.inputBg,
        isHovCopy ? 0xFFFFFFFF : ((0xCC << 24) | (pal.accent2 & 0xFFFFFF)), isHovCopy ? 1.4 : 1.15)
    RysujTekst(g, c.code " ⧉", x + 12, y + 10, codeW, 25, czcionki["codePill"], 0xFFFFFFFF, formaty["center"])
    hbs.Push({ id: "copy:" c.code, x: x + 12, y: y + 10, w: codeW, h: 25 })

    rabTxt := (c.verifySavings != "") ? c.verifySavings : c.discountLabel
    rabW := Clamp(StrLen(rabTxt) * 7.2 + 20, 56, 150)
    rabX := x + 12 + codeW + 8
    RysujZaokraglonyGradientRect(g, rabX, y + 11, rabW, 23, 11,
        (0xC8 << 24) | (pal.accent1 & 0xFFFFFF), (0xC8 << 24) | (pal.accent2 & 0xFFFFFF), 0, 0)
    RysujTekst(g, rabTxt, rabX, y + 11, rabW, 23, czcionki["tiny"], 0xFFFFFFFF, formaty["center"])

    stTxt := NazwaStatusuKodu(c.status)
    stW := Clamp(StrLen(stTxt) * 6.8 + 18, 76, 136)
    stX := rabX + rabW + 8
    RysujZaokraglonyRect(g, stX, y + 11, stW, 23, 11, (0x36 << 24) | (stKol & 0xFFFFFF), (0x90 << 24) | (stKol & 0xFFFFFF), 0.9)
    RysujTekst(g, stTxt, stX, y + 11, stW, 23, czcionki["tiny"], stKol, formaty["center"])
    if (c.HasProp("aiDetected") && c.aiDetected && (stX + stW + 52 < x + w - 122)) {
        RysujZaokraglonyGradientRect(g, stX + stW + 6, y + 12, 42, 21, 10, 0xB88B5CF6, 0xB806B6D4, 0x70FFFFFF, 0.8)
        RysujTekst(g, "✦ AI", stX + stW + 6, y + 12, 42, 21, czcionki["tiny"], 0xFFFFFFFF, formaty["center"])
    }

    vBtnW := 104, vBtnX := x + w - vBtnW - 12
    isHovVer := (hoveredId = "verify:" c.code)
    RysujZaokraglonyGradientRect(g, vBtnX, y + 10, vBtnW, 25, 12,
        weryfWToku ? 0x55334155 : MieszajKolor((0x96 << 24) | (pal.accent1 & 0xFFFFFF), (0xE8 << 24) | (pal.accent1 & 0xFFFFFF), isHovVer ? 1.0 : 0.0),
        weryfWToku ? 0x551E293B : MieszajKolor((0x96 << 24) | (pal.accent2 & 0xFFFFFF), (0xE8 << 24) | (pal.accent2 & 0xFFFFFF), isHovVer ? 1.0 : 0.0),
        isHovVer ? 0xF0FFFFFF : ((0x88 << 24) | (pal.accent2 & 0xFFFFFF)), 1.0)
    RysujTekst(g, c.status = "verifying" ? "Sprawdzam..." : "Zweryfikuj kod", vBtnX, y + 10, vBtnW, 25, czcionki["tiny"], 0xFFFFFFFF, formaty["center"])
    if !weryfWToku
        hbs.Push({ id: "verify:" c.code, x: vBtnX, y: y + 10, w: vBtnW, h: 25 })

    RysujTekst(g, c.description, x + 12, y + 40, w - 24, 22, czcionki["pillNorm"], 0xFFF1F5F9, formaty["leftM"])

    metaLine := ""
    req := c.requirements
    if (req.minSpend > 0)
        metaLine .= "Min. " Round(req.minSpend) " " req.minSpendCurrency "  •  "
    if (req.minItems > 1)
        metaLine .= "Min. " req.minItems " produkty  •  "
    if (req.category != "")
        metaLine .= "Kategoria: " req.category "  •  "
    else if (req.searchKeyword != "")
        metaLine .= "Produkt: " req.searchKeyword "  •  "
    if (req.expiry != "")
        metaLine .= "Do: " req.expiry "  •  "

    srcNazwy := ""
    for si, sObj in c.sources {
        if (si <= 3)
            srcNazwy .= (si > 1 ? ", " : "") sObj.name
    }
    if (c.duplicatesMerged > 0)
        metaLine .= "Połączono " (c.duplicatesMerged + 1) "× (" srcNazwy ") • Pewność " c.confidence "%"
    else
        metaLine .= "Źródło: " (srcNazwy != "" ? srcNazwy : "Internet") " • Pewność " c.confidence "%"

    hasAlt := (c.altDescriptions.Length > 0)
    altBtnW := hasAlt ? 66.0 : 0.0
    srcUrlMain := (c.sources.Length > 0) ? c.sources[1].url : ""
    srcNameMain := (c.sources.Length > 0) ? c.sources[1].name : "Internet"
    kodySrcMap[c.code] := { url: srcUrlMain, name: srcNameMain }
    srcPillW := Clamp(StrLen(srcNameMain) * 6.5 + 34, 96, 178)
    metaW := Max(90.0, (w - 24) - srcPillW - (hasAlt ? altBtnW + 12 : 6))
    RysujZaokraglonyRect(g, x + 12, y + 65, metaW, 20, 8, (0x28 << 24) | (pal.accent1 & 0xFFFFFF), (0x44 << 24) | (pal.accent1 & 0xFFFFFF), 0.8)
    RysujTekst(g, metaLine, x + 18, y + 65, metaW - 10, 20, czcionki["tiny"], pal.accent3, formaty["leftM"])

    srcPX := x + 12 + metaW + 6
    isHovSrc := (hoveredId = "src:" c.code)
    RysujZaokraglonyRect(g, srcPX, y + 65, srcPillW, 20, 8,
        isHovSrc ? ((0x88 << 24) | (pal.accent2 & 0xFFFFFF)) : ((0x32 << 24) | (pal.accent2 & 0xFFFFFF)),
        isHovSrc ? 0xFFFFFFFF : ((0x96 << 24) | (pal.accent2 & 0xFFFFFF)), isHovSrc ? 1.15 : 0.85)
    RysujTekst(g, "↗ " srcNameMain, srcPX + 4, y + 65, srcPillW - 8, 20, czcionki["tiny"], isHovSrc ? 0xFFFFFFFF : 0xFFE0F2FE, formaty["center"])
    if (srcUrlMain != "") {
        hbs.Push({ id: "src:" c.code, x: srcPX, y: y + 65, w: srcPillW, h: 20 })
    }
    if hasAlt {
        altPX := srcPX + srcPillW + 6
        isHovAlt := (hoveredId = "alt:" c.code)
        RysujZaokraglonyRect(g, altPX, y + 65, altBtnW, 20, 8,
            isHovAlt ? ((0x70 << 24) | (pal.accent1 & 0xFFFFFF)) : pal.glassBg,
            isHovAlt ? 0xE8FFFFFF : ((0x52 << 24) | (pal.cardBorder & 0xFFFFFF)), 0.85)
        RysujTekst(g, rozwinAltKody.Has(c.code) ? "Opisy ▴" : "Opisy ▾", altPX, y + 65, altBtnW, 20, czcionki["tiny"], 0xFFCBD5E1, formaty["center"])
        hbs.Push({ id: "alt:" c.code, x: altPX, y: y + 65, w: altBtnW, h: 20 })
    }

    curSubY := y + 89
    if (c.verifyMessage != "") {
        RysujZaokraglonyRect(g, x + 12, curSubY, w - 24, 20, 7, 0x80060A1A, (0x88 << 24) | (stKol & 0xFFFFFF), 0.9)
        RysujTekst(g, c.verifyMessage, x + 18, curSubY, w - 36, 20, czcionki["tiny"], stKol, formaty["leftM"])
        curSubY += 24
    }
    if (rozwinAltKody.Has(c.code) && c.altDescriptions.Length > 0) {
        altH := 16.0 + Min(3, c.altDescriptions.Length) * 16.0
        RysujZaokraglonyRect(g, x + 12, curSubY, w - 24, altH, 8, 0x7A040712, 0x26FFFFFF, 0.8)
        RysujTekst(g, "Pozostałe opisy z połączonych duplikatów:", x + 18, curSubY + 1, w - 36, 15, czcionki["tiny"], pal.accent3, formaty["leftM"])
        Loop Min(3, c.altDescriptions.Length)
            RysujTekst(g, "• " c.altDescriptions[A_Index], x + 18, curSubY + 1 + A_Index * 15, w - 36, 15, czcionki["tiny"], 0xFF94A3B8, formaty["leftM"])
    }

    hbs.Push({ id: "card:" c.code, x: x, y: y, w: w, h: h })
}

RysujKafelekStat(g, x, y, w, h, etykieta, wartosc, kolWart, pal) {
    global czcionki, formaty
    RysujZaokraglonyRect(g, x, y, w, h, 12, pal.glassBg, (0x44 << 24) | (pal.cardBorder & 0xFFFFFF), 0.95)
    RysujTekst(g, etykieta, x + 10, y + 6, w - 20, 14, czcionki["tiny"], 0xFF94A3B8, formaty["leftM"])
    RysujTekst(g, wartosc,  x + 10, y + 20, w - 20, 22, czcionki["statVal"], kolWart, formaty["leftM"])
}

RysujModalOverlay(g, pal, pulse, mixA) {
    global modalTryb, modalAnim, modalHoverAnim, modalHitboxes, modalCardRect, modalSwatches, modalDuety
    global uiW, uiH, czcionki, formaty
    global modC1, modC2, modAnimC1, modAnimC2, modStyl, modPrzezr, modAnimPrzezr, przeciaganyModPrzezr, modPrzezrTrack
    global aiModProvider, aiModWeb, aiModCdp, aiModCdpFetch, aiKeyWidoczny, aiTestStatus, aiTestKolor
    global pSharedPen, fnSetPenColor, fnSetPenWidth, fnDrawLine

    eased := 1.0 - (1.0 - Clamp(modalAnim, 0.0, 1.0)) ** 3
    slideY := (1.0 - eased) * 14.0
    hovOf := (id) => modalHoverAnim.Has(id) ? modalHoverAnim[id] : 0.0

    RysujZaokraglonyRect(g, -4, -4, uiW + 8, uiH + 8, 0, (Round(178 * eased) << 24) | 0x040611, 0, 0)
    hbs := []

    if (modalTryb = "motyw") {
        c1 := modAnimC1, c2 := modAnimC2
        pvPal := ZbudujPaleteWlasna(c1, c2, modStyl, modPrzezr)
        mw := 596.0, mh := 582.0
        mx := (uiW - mw) * 0.5, my := (uiH - mh) * 0.5 + slideY
        modalCardRect := { x: mx, y: my, w: mw, h: mh }

        bdrCol := MieszajKolor(c1, c2, mixA)
        RysujZaokraglonyRect(g, mx - 8, my - 4, mw + 16, mh + 18, 26, (Round(108 * eased) << 24) | 0x000000, 0, 0)
        RysujZaokraglonyGradientRect(g, mx, my, mw, mh, 22,
            (Round(244 * eased) << 24) | (pvPal.bg1 & 0xFFFFFF),
            (Round(244 * eased) << 24) | (pvPal.bg2 & 0xFFFFFF),
            (Round(195 * eased) << 24) | (bdrCol & 0xFFFFFF), 1.45)

        WypelnijKolo(g, mx + 24, my + 24, 11, c1)
        WypelnijKolo(g, mx + 33, my + 24, 11, c2)
        RysujTekst(g, "Kreator własnego motywu", mx + 52, my + 16, 420, 26, czcionki["cardH"], 0xFFFFFFFF, formaty["leftM"])
        RysujTekst(g, "Dopasuj 2 akcenty, styl głębi lub wylosuj duet — cała aplikacja zmienia się na żywo", mx + 52, my + 40, 480, 16, czcionki["tiny"], 0xFF94A3B8, formaty["leftM"])

        hCl := hovOf("mBtnClose")
        RysujZaokraglonyRect(g, mx + mw - 46, my + 18, 28, 28, 14, MieszajKolor(pvPal.glassBg, 0xCCF43F5E, hCl), MieszajKolor(0x48FFFFFF, 0xE5FFFFFF, hCl), 1.0)
        RysujTekst(g, "✕", mx + mw - 46, my + 18, 28, 28, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])
        hbs.Push({ id: "mBtnClose", x: mx + mw - 46, y: my + 18, w: 28, h: 28 })

        pvX := mx + 24, pvY := my + 66, pvW := mw - 48, pvH := 86
        RysujZaokraglonyGradientRect(g, pvX, pvY, pvW, pvH, 16, pvPal.bg1, pvPal.bg2, (0x66 << 24) | (bdrCol & 0xFFFFFF), 1.1)
        RysujZaokraglonyGradientRect(g, pvX + 12,  pvY + 10, 126, 40, 11, pvPal.y1a, pvPal.y2b, (0x98 << 24) | (pvPal.yAccent & 0xFFFFFF), 1.0)
        WypelnijKolo(g, pvX + 20, pvY + 26, 6, pvPal.yAccent)
        RysujTekst(g, "Karta 1", pvX + 30, pvY + 10, 96, 40, czcionki["pill"], 0xFFFFFFFF, formaty["leftM"])
        RysujZaokraglonyGradientRect(g, pvX + 144, pvY + 10, 126, 40, 11, pvPal.r1a, pvPal.r2b, (0x98 << 24) | (pvPal.rAccent & 0xFFFFFF), 1.0)
        WypelnijKolo(g, pvX + 152, pvY + 26, 6, pvPal.rAccent)
        RysujTekst(g, "Karta 2", pvX + 162, pvY + 10, 96, 40, czcionki["pill"], 0xFFFFFFFF, formaty["leftM"])
        RysujZaokraglonyGradientRect(g, pvX + 12, pvY + 55, 258, 22, 10, pvPal.l1a, pvPal.l2b, (0x98 << 24) | (pvPal.lAccent & 0xFFFFFF), 1.0)
        WypelnijKolo(g, pvX + 20, pvY + 63, 5.5, pvPal.lAccent)
        RysujTekst(g, "Spójna triada motywu", pvX + 30, pvY + 55, 232, 22, czcionki["tiny"], 0xFFF8FAFC, formaty["leftM"])

        RysujZaokraglonyGradientRect(g, pvX + 282, pvY + 11, 152, 24, 12, c1, c2, 0x80FFFFFF, 1.0)
        RysujTekst(g, "#" ArgbNaHex6(modC1) " → #" ArgbNaHex6(modC2), pvX + 282, pvY + 11, 152, 24, czcionki["monoBold"], 0xFFFFFFFF, formaty["center"])

        hCp := hovOf("mHexCopy")
        RysujZaokraglonyRect(g, pvX + 438, pvY + 11 - hCp, 48, 24, 12, MieszajKolor(pvPal.glassBg, (0xB0 << 24) | (c1 & 0xFFFFFF), hCp), MieszajKolor(0x48FFFFFF, 0xE5FFFFFF, hCp), 0.95)
        RysujTekst(g, "Kopiuj", pvX + 438, pvY + 11 - hCp, 48, 24, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])
        hbs.Push({ id: "mHexCopy", x: pvX + 438, y: pvY + 11, w: 48, h: 24 })

        hPs := hovOf("mHexPaste")
        RysujZaokraglonyRect(g, pvX + 490, pvY + 11 - hPs, 48, 24, 12, MieszajKolor(pvPal.glassBg, (0xB0 << 24) | (c2 & 0xFFFFFF), hPs), MieszajKolor(0x48FFFFFF, 0xE5FFFFFF, hPs), 0.95)
        RysujTekst(g, "Wklej", pvX + 490, pvY + 11 - hPs, 48, 24, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])
        hbs.Push({ id: "mHexPaste", x: pvX + 490, y: pvY + 11, w: 48, h: 24 })

        RysujTekst(g, "Intensywność:", pvX + 282, pvY + 42, 254, 14, czcionki["tiny"], 0xFF94A3B8, formaty["leftM"])
        static stylNazwy := ["Subtelny", "Zrównoważony", "Żywy"]
        for idxS, sNaz in stylNazwy {
            stx := pvX + 282 + (idxS - 1) * 86, sty := pvY + 57, sId := "mStyl" idxS, hSt := hovOf(sId), aktSt := (modStyl = idxS)
            RysujZaokraglonyRect(g, stx, sty - hSt, 82, 21, 10,
                aktSt ? ((0xB8 << 24) | (c1 & 0xFFFFFF)) : MieszajKolor(pvPal.glassBg, (0x78 << 24) | (c2 & 0xFFFFFF), hSt),
                aktSt ? 0xE5FFFFFF : MieszajKolor(0x3CFFFFFF, 0xCCFFFFFF, hSt), 0.95)
            RysujTekst(g, sNaz, stx, sty - hSt, 82, 21, czcionki["tiny"], aktSt ? 0xFFFFFFFF : 0xFFCBD5E1, formaty["center"])
            hbs.Push({ id: sId, x: stx, y: sty, w: 82, h: 21 })
        }

        duY := my + 164
        RysujTekst(g, "Gotowe duety kolorystyczne (1 klik)", mx + 24, duY, 340, 18, czcionki["tiny"], 0xFFCBD5E1, formaty["leftM"])
        for i, d in modalDuety {
            row := (i <= 5) ? 0 : 1, colIdx := Mod(i - 1, 5)
            dx := mx + 24 + colIdx * 111, dy := duY + 22 + row * 31, dId := "mDuet" i, hD := hovOf(dId)
            aktD := ((modC1 & 0xFFFFFF) = (d.c1 & 0xFFFFFF) && (modC2 & 0xFFFFFF) = (d.c2 & 0xFFFFFF))
            RysujZaokraglonyGradientRect(g, dx, dy - 1.4 * hD, 105, 25, 12,
                MieszajKolor(aktD ? ((0xD4 << 24) | (d.c1 & 0xFFFFFF)) : pvPal.glassBg, (0xEE << 24) | (d.c1 & 0xFFFFFF), hD),
                MieszajKolor(aktD ? ((0xD4 << 24) | (d.c2 & 0xFFFFFF)) : pvPal.cardBg,  (0xEE << 24) | (d.c2 & 0xFFFFFF), hD),
                aktD ? 0xF5FFFFFF : MieszajKolor((0x52 << 24) | (d.c1 & 0xFFFFFF), 0xE8FFFFFF, hD), 1.0)
            WypelnijKolo(g, dx + 9, dy + 9 - 1.4 * hD, 7, d.c1)
            WypelnijKolo(g, dx + 14, dy + 9 - 1.4 * hD, 7, d.c2)
            RysujTekst(g, d.nazwa, dx + 23, dy - 1.4 * hD, 78, 25, czcionki["tiny"], 0xFFFFFFFF, formaty["center"])
            hbs.Push({ id: dId, x: dx, y: dy, w: 105, h: 25 })
        }

        swStartX := mx + 24 + Round((548 - (12 * 28 + 11 * 17)) * 0.5)
        s1Y := my + 260
        RysujTekst(g, "Akcent 1 (główny)", mx + 24, s1Y, 146, 22, czcionki["pill"], 0xFFF8FAFC, formaty["leftM"])
        RysujZaokraglonyRect(g, mx + 162, s1Y + 2, 72, 18, 9, (0x45 << 24) | (c1 & 0xFFFFFF), (0x99 << 24) | (c1 & 0xFFFFFF), 0.9)
        RysujTekst(g, "#" ArgbNaHex6(modC1), mx + 162, s1Y + 2, 72, 18, czcionki["monoBold"], 0xFFFFFFFF, formaty["center"])
        hP1 := hovOf("mPickC1")
        RysujZaokraglonyGradientRect(g, mx + mw - 144, s1Y - 1.2 * hP1, 120, 24, 12,
            MieszajKolor(pvPal.glassBg, (0xCC << 24) | (c1 & 0xFFFFFF), hP1), MieszajKolor(pvPal.cardBg, (0xCC << 24) | (c2 & 0xFFFFFF), hP1), MieszajKolor(pvPal.cardBorder, 0xF0FFFFFF, hP1), 1.0)
        RysujTekst(g, "Paleta własna...", mx + mw - 144, s1Y - 1.2 * hP1, 120, 24, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])
        hbs.Push({ id: "mPickC1", x: mx + mw - 144, y: s1Y, w: 120, h: 24 })
        for i, col in modalSwatches {
            sx := swStartX + (i - 1) * 45, sy := s1Y + 32, swId := "mC1_" i, hS := hovOf(swId), aktS := ((modC1 & 0xFFFFFF) = (col & 0xFFFFFF)), grow := hS * 2.2
            if (aktS || hS > 0.03)
                WypelnijKolo(g, sx - 4 - grow, sy - 4 - grow, 36 + grow * 2, (Round(aktS ? 128 : 95 * hS) << 24) | (col & 0xFFFFFF))
            WypelnijKolo(g, sx - grow * 0.5, sy - grow * 0.5, 28 + grow, col)
            if aktS
                RysujZaokraglonyRect(g, sx - 2, sy - 2, 32, 32, 16, 0, 0xFFFFFFFF, 2.0)
            hbs.Push({ id: swId, x: sx - 4, y: sy - 4, w: 36, h: 36 })
        }

        s2Y := my + 344
        RysujTekst(g, "Akcent 2 (drugi)", mx + 24, s2Y, 146, 22, czcionki["pill"], 0xFFF8FAFC, formaty["leftM"])
        RysujZaokraglonyRect(g, mx + 162, s2Y + 2, 72, 18, 9, (0x45 << 24) | (c2 & 0xFFFFFF), (0x99 << 24) | (c2 & 0xFFFFFF), 0.9)
        RysujTekst(g, "#" ArgbNaHex6(modC2), mx + 162, s2Y + 2, 72, 18, czcionki["monoBold"], 0xFFFFFFFF, formaty["center"])
        hP2 := hovOf("mPickC2")
        RysujZaokraglonyGradientRect(g, mx + mw - 144, s2Y - 1.2 * hP2, 120, 24, 12,
            MieszajKolor(pvPal.glassBg, (0xCC << 24) | (c2 & 0xFFFFFF), hP2), MieszajKolor(pvPal.cardBg, (0xCC << 24) | (c1 & 0xFFFFFF), hP2), MieszajKolor(pvPal.cardBorder, 0xF0FFFFFF, hP2), 1.0)
        RysujTekst(g, "Paleta własna...", mx + mw - 144, s2Y - 1.2 * hP2, 120, 24, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])
        hbs.Push({ id: "mPickC2", x: mx + mw - 144, y: s2Y, w: 120, h: 24 })
        for i, col in modalSwatches {
            sx := swStartX + (i - 1) * 45, sy := s2Y + 32, swId := "mC2_" i, hS := hovOf(swId), aktS := ((modC2 & 0xFFFFFF) = (col & 0xFFFFFF)), grow := hS * 2.2
            if (aktS || hS > 0.03)
                WypelnijKolo(g, sx - 4 - grow, sy - 4 - grow, 36 + grow * 2, (Round(aktS ? 128 : 95 * hS) << 24) | (col & 0xFFFFFF))
            WypelnijKolo(g, sx - grow * 0.5, sy - grow * 0.5, 28 + grow, col)
            if aktS
                RysujZaokraglonyRect(g, sx - 2, sy - 2, 32, 32, 16, 0, 0xFFFFFFFF, 2.0)
            hbs.Push({ id: swId, x: sx - 4, y: sy - 4, w: 36, h: 36 })
        }

        pRowY := my + 428
        RysujTekst(g, "Przezroczystość okna i szkła", mx + 24, pRowY, 210, 22, czcionki["pill"], 0xFFF8FAFC, formaty["leftM"])
        pBadgeTxt := (modPrzezr = 0) ? "0% (pełne)" : (modPrzezr "%")
        pBadgeW := (modPrzezr = 0) ? 78 : 48
        RysujZaokraglonyRect(g, mx + 236, pRowY + 2, pBadgeW, 18, 9, (0x45 << 24) | (c2 & 0xFFFFFF), (0x99 << 24) | (c2 & 0xFFFFFF), 0.9)
        RysujTekst(g, pBadgeTxt, mx + 236, pRowY + 2, pBadgeW, 18, czcionki["monoBold"], 0xFFFFFFFF, formaty["center"])

        hPDec := hovOf("mPrzezrDec")
        RysujZaokraglonyRect(g, mx + mw - 78, pRowY, 24, 22, 11, MieszajKolor(pvPal.glassBg, (0xB0 << 24) | (c1 & 0xFFFFFF), hPDec), MieszajKolor(pvPal.cardBorder, 0xF0FFFFFF, hPDec), 0.95)
        RysujTekst(g, "-", mx + mw - 78, pRowY, 24, 22, czcionki["pill"], 0xFFF8FAFC, formaty["center"])
        hbs.Push({ id: "mPrzezrDec", x: mx + mw - 78, y: pRowY, w: 24, h: 22 })

        hPInc := hovOf("mPrzezrInc")
        RysujZaokraglonyRect(g, mx + mw - 48, pRowY, 24, 22, 11, MieszajKolor(pvPal.glassBg, (0xB0 << 24) | (c2 & 0xFFFFFF), hPInc), MieszajKolor(pvPal.cardBorder, 0xF0FFFFFF, hPInc), 0.95)
        RysujTekst(g, "+", mx + mw - 48, pRowY, 24, 22, czcionki["pill"], 0xFFF8FAFC, formaty["center"])
        hbs.Push({ id: "mPrzezrInc", x: mx + mw - 48, y: pRowY, w: 24, h: 22 })

        trackX := mx + 28.0, trackY := pRowY + 34.0, trackW := mw - 56.0
        modPrzezrTrack := { x: trackX, w: trackW }
        pFrac := Clamp(modAnimPrzezr / 55.0, 0.0, 1.0)
        hPSl := Max(hovOf("mPrzezrSlider"), przeciaganyModPrzezr ? 1.0 : 0.0)
        RysujZaokraglonyRect(g, trackX, trackY, trackW, 6.0, 3.0, pvPal.trackBg, 0x2EFFFFFF, 0.8)
        if (pFrac > 0.008)
            RysujZaokraglonyGradientRect(g, trackX, trackY, Max(8.0, trackW * pFrac), 6.0, 3.0, c1, c2, 0, 0)
        knX := trackX + trackW * pFrac, gEx := hPSl * 2.5 + (przeciaganyModPrzezr ? 2.0 : 0.0)
        WypelnijKolo(g, knX - 9.0 - gEx, trackY - 6.0 - gEx, 18.0 + gEx * 2.0, (Min(170, Round(62 + 65 * hPSl)) << 24) | (c2 & 0xFFFFFF))
        WypelnijKolo(g, knX - 6.5, trackY - 3.5, 13.0, 0xFFFFFFFF)
        WypelnijKolo(g, knX - 2.3, trackY + 0.7, 4.6, c1)
        hbs.Push({ id: "mPrzezrSlider", x: trackX - 10, y: trackY - 11, w: trackW + 20, h: 28 })

        DllCall(fnSetPenColor, "ptr", pSharedPen, "uint", (0x2E << 24) | (pvPal.accent3 & 0xFFFFFF))
        DllCall(fnSetPenWidth, "ptr", pSharedPen, "float", 1.0)
        DllCall(fnDrawLine, "ptr", g, "ptr", pSharedPen, "float", mx + 24, "float", my + 504, "float", mx + mw - 24, "float", my + 504)

        ftY := my + 524
        hRn := hovOf("mRand")
        RysujZaokraglonyGradientRect(g, mx + 24, ftY - 1.4 * hRn, 96, 34, 17, MieszajKolor(pvPal.glassBg, (0xC0 << 24) | (c1 & 0xFFFFFF), hRn), MieszajKolor(pvPal.cardBg, (0xC0 << 24) | (c2 & 0xFFFFFF), hRn), MieszajKolor(pvPal.cardBorder, 0xF0FFFFFF, hRn), 1.0)
        RysujTekst(g, "✦ Losuj", mx + 24, ftY - 1.4 * hRn, 96, 34, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])
        hbs.Push({ id: "mRand", x: mx + 24, y: ftY, w: 96, h: 34 })

        hSw := hovOf("mSwap")
        RysujZaokraglonyRect(g, mx + 126, ftY - 1.4 * hSw, 82, 34, 17, MieszajKolor(pvPal.glassBg, (0xAA << 24) | (c2 & 0xFFFFFF), hSw), MieszajKolor(pvPal.cardBorder, 0xEBFFFFFF, hSw), 1.0)
        RysujTekst(g, "⇄ Zamień", mx + 126, ftY - 1.4 * hSw, 82, 34, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])
        hbs.Push({ id: "mSwap", x: mx + 126, y: ftY, w: 82, h: 34 })

        hRs := hovOf("mReset")
        RysujZaokraglonyRect(g, mx + 214, ftY - 1.4 * hRs, 74, 34, 17, MieszajKolor(pvPal.glassBg, 0x88334155, hRs), MieszajKolor(pvPal.cardBorder, 0xD8FFFFFF, hRs), 1.0)
        RysujTekst(g, "↺ Reset", mx + 214, ftY - 1.4 * hRs, 74, 34, czcionki["tiny"], 0xFFE2E8F0, formaty["center"])
        hbs.Push({ id: "mReset", x: mx + 214, y: ftY, w: 74, h: 34 })

        hAn := hovOf("mCancel")
        RysujZaokraglonyRect(g, mx + mw - 294, ftY - 1.4 * hAn, 96, 34, 17, MieszajKolor(pvPal.glassBg, 0x99283254, hAn), MieszajKolor(0x44FFFFFF, 0xCCFFFFFF, hAn), 1.0)
        RysujTekst(g, "Anuluj", mx + mw - 294, ftY - 1.4 * hAn, 96, 34, czcionki["pillNorm"], 0xFFE2E8F0, formaty["center"])
        hbs.Push({ id: "mCancel", x: mx + mw - 294, y: ftY, w: 96, h: 34 })

        hSv := hovOf("mSave")
        RysujZaokraglonyGradientRect(g, mx + mw - 190, ftY - 1.6 * hSv, 166, 34, 17, MieszajKolor(c1, 0xFFFFFFFF, hSv * 0.16), MieszajKolor(c2, 0xFFFFFFFF, hSv * 0.16), 0xB8FFFFFF, 1.1)
        RysujTekst(g, "Zapisz motyw Własny", mx + mw - 190, ftY - 1.6 * hSv, 166, 34, czcionki["pill"], 0xFFFFFFFF, formaty["center"])
        hbs.Push({ id: "mSave", x: mx + mw - 190, y: ftY, w: 166, h: 34 })
    } else if (modalTryb = "ai") {
        mw := 620.0, mh := 566.0
        mx := (uiW - mw) * 0.5, my := (uiH - mh) * 0.5 + slideY
        modalCardRect := { x: mx, y: my, w: mw, h: mh }

        bdrCol := MieszajKolor(pal.accent1, pal.accent2, mixA)
        RysujZaokraglonyRect(g, mx - 14, my - 10, mw + 28, mh + 28, 30, (Round(34 * eased) << 24) | (bdrCol & 0xFFFFFF), 0, 0)
        RysujZaokraglonyRect(g, mx - 8, my - 4, mw + 16, mh + 18, 26, (Round(132 * eased) << 24) | 0x000000, 0, 0)
        RysujZaokraglonyGradientRect(g, mx, my, mw, mh, 22,
            (Round(246 * eased) << 24) | (pal.bg1 & 0xFFFFFF),
            (Round(246 * eased) << 24) | (pal.bg2 & 0xFFFFFF),
            (Round(205 * eased) << 24) | (bdrCol & 0xFFFFFF), 1.45)

        WypelnijKolo(g, mx + 24, my + 22, 13, pal.accent1)
        WypelnijKolo(g, mx + 33, my + 22, 13, pal.accent2)
        RysujTekst(g, "Konfiguracja Silnika AI", mx + 54, my + 15, 380, 26, czcionki["cardH"], 0xFFFFFFFF, formaty["leftM"])
        RysujTekst(g, "AI samodzielnie wyszukuje kody, filtruje śmieci/daty i pomaga w weryfikacji koszyka CDP", mx + 54, my + 39, 510, 16, czcionki["tiny"], 0xFF94A3B8, formaty["leftM"])

        hCl := hovOf("mBtnClose")
        RysujZaokraglonyRect(g, mx + mw - 46, my + 18, 28, 28, 14, MieszajKolor(pal.glassBg, 0xCCF43F5E, hCl), MieszajKolor(0x48FFFFFF, 0xE5FFFFFF, hCl), 1.0)
        RysujTekst(g, "✕", mx + mw - 46, my + 18, 28, 28, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])
        hbs.Push({ id: "mBtnClose", x: mx + mw - 46, y: my + 18, w: 28, h: 28 })

        RysujTekst(g, "Wybierz dostawcę AI (1 klik):", mx + 24, my + 66, 260, 18, czcionki["tiny"], 0xFFCBD5E1, formaty["leftM"])
        hGK := hovOf("mAiGetKey")
        RysujZaokraglonyRect(g, mx + mw - 172, my + 63 - hGK, 148, 22, 11,
            MieszajKolor(pal.glassBg, (0xB0 << 24) | (pal.accent2 & 0xFFFFFF), hGK), MieszajKolor(pal.cardBorder, 0xE8FFFFFF, hGK), 0.95)
        RysujTekst(g, "↗ Darmowy klucz API", mx + mw - 172, my + 63 - hGK, 148, 22, czcionki["tiny"], pal.accent3, formaty["center"])
        hbs.Push({ id: "mAiGetKey", x: mx + mw - 172, y: my + 63, w: 148, h: 22 })

        provs := [
            { k: "gemini", lbl: "Gemini ★" }, { k: "openai", lbl: "OpenAI" }, { k: "groq", lbl: "Groq" },
            { k: "openrouter", lbl: "OpenRouter" }, { k: "ollama", lbl: "Ollama" }, { k: "custom", lbl: "Własny" }
        ]
        for idxP, po in provs {
            px := mx + 24 + (idxP - 1) * 96, py := my + 90, pId := "mAiProv_" po.k
            hp := hovOf(pId), aktP := (aiModProvider = po.k)
            if aktP {
                RysujZaokraglonyGradientRect(g, px, py - 1.2 * hp, 91, 28, 12,
                    (0xDC << 24) | (pal.accent1 & 0xFFFFFF), (0xDC << 24) | (pal.accent2 & 0xFFFFFF), 0xE8FFFFFF, 1.05)
            } else {
                RysujZaokraglonyRect(g, px, py - 1.2 * hp, 91, 28, 12,
                    MieszajKolor(pal.glassBg, (0x88 << 24) | (pal.accent1 & 0xFFFFFF), hp), MieszajKolor(pal.cardBorder, 0xD8FFFFFF, hp), 0.95)
            }
            RysujTekst(g, po.lbl, px, py - 1.2 * hp, 91, 28, czcionki["tiny"], aktP ? 0xFFFFFFFF : 0xFFCBD5E1, formaty["center"])
            hbs.Push({ id: pId, x: px, y: py, w: 91, h: 28 })
        }

        RysujTekst(g, aiModProvider = "ollama" ? "Klucz API (nie wymagany dla lokalnego Ollama):" : "Klucz API (zapisywany lokalnie w rejestrze Windows):",
            mx + 24, my + 132, 460, 18, czcionki["tiny"], 0xFFCBD5E1, formaty["leftM"])
        RysujZaokraglonyRect(g, mx + 24, my + 154, 432, 34, 12, pal.inputBg, (0x88 << 24) | (pal.accent1 & 0xFFFFFF), 1.15)
        hVis := hovOf("mAiVis")
        RysujZaokraglonyRect(g, mx + 462, my + 154 - hVis, 64, 34, 12,
            MieszajKolor(pal.glassBg, (0x9C << 24) | (pal.accent2 & 0xFFFFFF), hVis), MieszajKolor(pal.cardBorder, 0xE5FFFFFF, hVis), 0.95)
        RysujTekst(g, aiKeyWidoczny ? "Ukryj" : "Pokaż", mx + 462, my + 154 - hVis, 64, 34, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])
        hbs.Push({ id: "mAiVis", x: mx + 462, y: my + 154, w: 64, h: 34 })

        hPst := hovOf("mAiPasteKey")
        RysujZaokraglonyRect(g, mx + 532, my + 154 - hPst, 64, 34, 12,
            MieszajKolor(pal.glassBg, (0xA8 << 24) | (pal.accent1 & 0xFFFFFF), hPst), MieszajKolor(pal.cardBorder, 0xE5FFFFFF, hPst), 0.95)
        RysujTekst(g, "Wklej", mx + 532, my + 154 - hPst, 64, 34, czcionki["tiny"], 0xFFFFFFFF, formaty["center"])
        hbs.Push({ id: "mAiPasteKey", x: mx + 532, y: my + 154, w: 64, h: 34 })

        RysujTekst(g, "Model AI (wpisz dowolny, kliknij preset lub wykryj z klucza):", mx + 24, my + 202, 428, 18, czcionki["tiny"], 0xFFCBD5E1, formaty["leftM"])
        hDM := hovOf("mAiDetectModels")
        RysujZaokraglonyRect(g, mx + mw - 156, my + 199 - hDM, 132, 22, 11,
            MieszajKolor(pal.glassBg, (0xB0 << 24) | (pal.accent2 & 0xFFFFFF), hDM), MieszajKolor(pal.cardBorder, 0xE8FFFFFF, hDM), 0.95)
        detTrwa := (IsObject(aiTestTask) && aiTestTask.mode = "detect")
        RysujTekst(g, detTrwa ? "■ Anuluj" : "↻ Wykryj modele", mx + mw - 156, my + 199 - hDM, 132, 22, czcionki["tiny"], detTrwa ? 0xFFFBBF24 : pal.accent3, formaty["center"])
        hbs.Push({ id: "mAiDetectModels", x: mx + mw - 156, y: my + 199, w: 132, h: 22 })

        RysujZaokraglonyRect(g, mx + 24, my + 224, 572, 34, 12, pal.inputBg, (0x72 << 24) | (pal.accent2 & 0xFFFFFF), 1.1)
        mPresets := PobierzPresetyModeliAI(aiModProvider)
        curModTxt := ""
        try {
            curModTxt := StrLower(Trim(poleAiModel.Value))
        }
        for idxM, mName in mPresets {
            mpx := mx + 24 + (idxM - 1) * 193, mpy := my + 264, mId := "mAiMod" idxM, hm := hovOf(mId)
            aktM := (curModTxt = StrLower(mName))
            RysujZaokraglonyRect(g, mpx, mpy - hm, 186, 22, 10,
                aktM ? MieszajKolor((0x68 << 24) | (pal.accent1 & 0xFFFFFF), (0xB0 << 24) | (pal.accent2 & 0xFFFFFF), hm) : MieszajKolor(pal.glassBg, (0x90 << 24) | (pal.accent2 & 0xFFFFFF), hm),
                aktM ? 0xE5FFFFFF : MieszajKolor(pal.cardBorder, 0xE5FFFFFF, hm), aktM ? 1.05 : 0.9)
            RysujTekst(g, mName, mpx + 6, mpy - hm, 174, 22, czcionki["tiny"], aktM ? 0xFFFFFFFF : 0xFFE2E8F0, formaty["center"])
            hbs.Push({ id: mId, x: mpx, y: mpy, w: 186, h: 22 })
        }

        RysujTekst(g, "Adres Endpointu API:", mx + 24, my + 298, 420, 18, czcionki["tiny"], 0xFFCBD5E1, formaty["leftM"])
        RysujZaokraglonyRect(g, mx + 24, my + 320, 492, 34, 12, pal.inputBg, (0x58 << 24) | (pal.cardBorder & 0xFFFFFF), 1.0)
        hDU := hovOf("mAiDefUrl")
        RysujZaokraglonyRect(g, mx + 522, my + 320 - hDU, 74, 34, 12,
            MieszajKolor(pal.glassBg, (0x98 << 24) | (pal.accent2 & 0xFFFFFF), hDU), MieszajKolor(pal.cardBorder, 0xE5FFFFFF, hDU), 0.95)
        RysujTekst(g, "Domyślny", mx + 522, my + 320 - hDU, 74, 34, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])
        hbs.Push({ id: "mAiDefUrl", x: mx + 522, y: my + 320, w: 74, h: 34 })

        aiCards := [
            { id: "mAiTglWeb",   on: aiModWeb,      t: "AI Google Search",  s: "Szukanie na żywo (Gemini)" },
            { id: "mAiTglCdp",   on: aiModCdp,      t: "AI Asystent CDP",   s: "Pola koszyka + Werdykt" },
            { id: "mAiTglFetch", on: aiModCdpFetch, t: "Harvester CDP",     s: "Omija Cloudflare / JS" }
        ]
        for idxC, ac in aiCards {
            cx := mx + 24 + (idxC - 1) * 193, cy := my + 370, hc := hovOf(ac.id)
            RysujZaokraglonyRect(g, cx, cy - hc, 186, 56, 13,
                ac.on ? MieszajKolor((0x44 << 24) | (pal.accent1 & 0xFFFFFF), (0x76 << 24) | (pal.accent1 & 0xFFFFFF), hc) : MieszajKolor(pal.glassBg, 0x70242A44, hc),
                ac.on ? ((0xB8 << 24) | (pal.accent2 & 0xFFFFFF)) : MieszajKolor(pal.cardBorder, 0xCCFFFFFF, hc), 1.0)
            WypelnijKolo(g, cx + 11, cy + 13 - hc, 8, ac.on ? 0xFF34D399 : 0xFF64748B)
            RysujTekst(g, ac.t, cx + 25, cy + 7 - hc, 152, 20, czcionki["pill"], ac.on ? 0xFFFFFFFF : 0xFFCBD5E1, formaty["leftM"])
            RysujTekst(g, ac.s, cx + 12, cy + 29 - hc, 162, 18, czcionki["tiny"], 0xFF94A3B8, formaty["leftM"])
            hbs.Push({ id: ac.id, x: cx, y: cy, w: 186, h: 56 })
        }

        RysujZaokraglonyRect(g, mx + 24, my + 440, 434, 32, 12, pal.glassBg, (0x80 << 24) | (aiTestKolor & 0xFFFFFF), 1.0)
        RysujTekst(g, aiTestStatus != "" ? aiTestStatus : "Kliknij Testuj AI, aby sprawdzić połączenie", mx + 34, my + 440, 414, 32, czcionki["tiny"], aiTestKolor, formaty["leftM"])
        hTst := hovOf("mAiTest")
        testTrwa := (IsObject(aiTestTask) && aiTestTask.mode = "test" && aiTestTask.phase != "bg_models")
        if testTrwa {
            RysujZaokraglonyGradientRect(g, mx + 464, my + 440 - hTst, 132, 32, 12,
                MieszajKolor(0xCCF43F5E, 0xFFFF2E63, hTst), MieszajKolor(0xCCBE123C, 0xFFE11D48, hTst), 0xB8FFFFFF, 1.0)
            RysujTekst(g, "■ Anuluj test", mx + 464, my + 440 - hTst, 132, 32, czcionki["pill"], 0xFFFFFFFF, formaty["center"])
        } else {
            RysujZaokraglonyGradientRect(g, mx + 464, my + 440 - hTst, 132, 32, 12,
                MieszajKolor(pal.glassBg, (0xC8 << 24) | (pal.accent2 & 0xFFFFFF), hTst), MieszajKolor(pal.cardBg, (0xC8 << 24) | (pal.accent1 & 0xFFFFFF), hTst), MieszajKolor(pal.cardBorder, 0xF0FFFFFF, hTst), 1.0)
            RysujTekst(g, "⚡ Testuj AI", mx + 464, my + 440 - hTst, 132, 32, czcionki["pill"], 0xFFFFFFFF, formaty["center"])
        }
        hbs.Push({ id: "mAiTest", x: mx + 464, y: my + 440, w: 132, h: 32 })

        DllCall(fnSetPenColor, "ptr", pSharedPen, "uint", (0x2E << 24) | (pal.accent3 & 0xFFFFFF))
        DllCall(fnSetPenWidth, "ptr", pSharedPen, "float", 1.0)
        DllCall(fnDrawLine, "ptr", g, "ptr", pSharedPen, "float", mx + 24, "float", my + 488, "float", mx + mw - 24, "float", my + 488)

        ftY := my + 506
        hLoc := hovOf("mAiLocalRun")
        RysujZaokraglonyRect(g, mx + 24, ftY - 1.3 * hLoc, 174, 34, 17, MieszajKolor(pal.glassBg, 0x88334155, hLoc), MieszajKolor(pal.cardBorder, 0xD8FFFFFF, hLoc), 1.0)
        RysujTekst(g, "Tryb lokalny (bez AI)", mx + 24, ftY - 1.3 * hLoc, 174, 34, czcionki["tiny"], 0xFFE2E8F0, formaty["center"])
        hbs.Push({ id: "mAiLocalRun", x: mx + 24, y: ftY, w: 174, h: 34 })

        hAn := hovOf("mCancel")
        RysujZaokraglonyRect(g, mx + mw - 302, ftY - 1.4 * hAn, 96, 34, 17, MieszajKolor(pal.glassBg, 0x99283254, hAn), MieszajKolor(0x44FFFFFF, 0xCCFFFFFF, hAn), 1.0)
        RysujTekst(g, "Anuluj", mx + mw - 302, ftY - 1.4 * hAn, 96, 34, czcionki["pillNorm"], 0xFFE2E8F0, formaty["center"])
        hbs.Push({ id: "mCancel", x: mx + mw - 302, y: ftY, w: 96, h: 34 })

        hSv := hovOf("mAiSave")
        RysujZaokraglonyGradientRect(g, mx + mw - 198, ftY - 1.6 * hSv, 174, 34, 17, MieszajKolor(pal.accent1, 0xFFFFFFFF, hSv * 0.16), MieszajKolor(pal.accent2, 0xFFFFFFFF, hSv * 0.16), 0xB8FFFFFF, 1.1)
        RysujTekst(g, "Zapisz konfigurację AI", mx + mw - 198, ftY - 1.6 * hSv, 174, 34, czcionki["pill"], 0xFFFFFFFF, formaty["center"])
        hbs.Push({ id: "mAiSave", x: mx + mw - 198, y: ftY, w: 174, h: 34 })
    } else if (modalTryb = "newsletter") {
        global newsletterEmail, nlModWebmail, nlModAssist, nlModStatus, nlModStatusKolor, nlSesjaAktywna
        mw := 660.0, mh := 612.0
        mx := (uiW - mw) * 0.5, my := (uiH - mh) * 0.5 + slideY
        modalCardRect := { x: mx, y: my, w: mw, h: mh }

        bdrCol := MieszajKolor(pal.accent1, pal.accent2, mixA)
        RysujZaokraglonyRect(g, mx - 14, my - 10, mw + 28, mh + 28, 30, (Round(36 * eased) << 24) | (bdrCol & 0xFFFFFF), 0, 0)
        RysujZaokraglonyRect(g, mx - 8, my - 4, mw + 16, mh + 18, 26, (Round(140 * eased) << 24) | 0x000000, 0, 0)
        RysujZaokraglonyGradientRect(g, mx, my, mw, mh, 22,
            (Round(250 * eased) << 24) | (pal.bg1 & 0xFFFFFF),
            (Round(250 * eased) << 24) | (pal.bg2 & 0xFFFFFF),
            (Round(212 * eased) << 24) | (bdrCol & 0xFFFFFF), 1.45)

        ; Nagłówek
        WypelnijKolo(g, mx + 20, my + 16, 40, (0x28 << 24) | (pal.accent2 & 0xFFFFFF))
        RysujZaokraglonyGradientRect(g, mx + 24, my + 20, 32, 32, 16, pal.accent1, pal.accent2, 0x90FFFFFF, 1.0)
        RysujZaokraglonyRect(g, mx + 32.0, my + 30.2, 16.0, 11.6, 2.2, 0, 0xFFFFFFFF, 1.55)
        DllCall(fnSetPenColor, "ptr", pSharedPen, "uint", 0xFFFFFFFF)
        DllCall(fnSetPenWidth, "ptr", pSharedPen, "float", 1.45)
        DllCall(fnDrawLine, "ptr", g, "ptr", pSharedPen, "float", mx + 32.9, "float", my + 31.3, "float", mx + 40.0, "float", my + 36.8)
        DllCall(fnDrawLine, "ptr", g, "ptr", pSharedPen, "float", mx + 47.1, "float", my + 31.3, "float", mx + 40.0, "float", my + 36.8)
        RysujTekst(g, "Newsletter i E-mail", mx + 66, my + 16, 290, 22, czcionki["cardH"], 0xFFFFFFFF, formaty["leftM"])
        RysujTekst(g, "Bez hasła i bez IMAP — szyfrowany e-mail (DPAPI) + kod potwierdzenia", mx + 66, my + 39, 390, 16, czcionki["tiny"], 0xFF94A3B8, formaty["leftM"])

        clX := mx + mw - 48
        hCl := hovOf("mBtnClose")
        RysujZaokraglonyRect(g, clX, my + 20, 28, 28, 14, MieszajKolor(pal.glassBg, 0xCCF43F5E, hCl), MieszajKolor(0x4CFFFFFF, 0xF0FFFFFF, hCl), 1.0)
        RysujTekst(g, "✕", clX, my + 20, 28, 28, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])
        hbs.Push({ id: "mBtnClose", x: clX, y: my + 20, w: 28, h: 28 })

        hasMail := (newsletterEmail != "")
        stCol := nlSesjaAktywna ? 0xFF38BDF8 : (hasMail ? 0xFF34D399 : 0xFF94A3B8)
        stTxt := nlSesjaAktywna ? "Sesja aktywna" : (hasMail ? "DPAPI: Zapisano" : "Brak e-maila")
        stW := 124.0, stX := clX - 10 - stW
        RysujZaokraglonyRect(g, stX, my + 22, stW, 24, 12, (0x34 << 24) | (stCol & 0xFFFFFF), (0x88 << 24) | (stCol & 0xFFFFFF), 0.95)
        WypelnijKolo(g, stX + 10, my + 31, 6, stCol)
        RysujTekst(g, stTxt, stX + 18, my + 22, stW - 22, 24, czcionki["tiny"], 0xFFFFFFFF, formaty["center"])

        DllCall(fnSetPenColor, "ptr", pSharedPen, "uint", (0x2A << 24) | (pal.accent3 & 0xFFFFFF))
        DllCall(fnSetPenWidth, "ptr", pSharedPen, "float", 1.0)
        DllCall(fnDrawLine, "ptr", g, "ptr", pSharedPen, "float", mx + 24, "float", my + 66, "float", mx + mw - 24, "float", my + 66)

        ; E-mail (DPAPI)
        RysujTekst(g, "Twój adres e-mail do newsletterów (nigdy nie wysyłany do AI ani portali):", mx + 24, my + 78, 612, 18, czcionki["tiny"], 0xFFCBD5E1, formaty["leftM"])
        RysujZaokraglonyRect(g, mx + 24, my + 99, 612, 34, 12, pal.inputBg, (0x88 << 24) | (pal.accent1 & 0xFFFFFF), 1.15)

        ; Dostawca poczty (glass pills)
        RysujTekst(g, "Szybki dostęp do poczty (1 klik w Twojej przeglądarce):", mx + 24, my + 144, 612, 18, czcionki["tiny"], 0xFFCBD5E1, formaty["leftM"])
        wmPills := [
            { k: "gmail",   lbl: "Gmail" }, { k: "outlook", lbl: "Outlook" }, { k: "wp",      lbl: "WP" },
            { k: "onet",    lbl: "Onet" },  { k: "interia", lbl: "Interia" }, { k: "proton",  lbl: "Proton" },
            { k: "custom",  lbl: "Własny" }
        ]
        wpW := 83.0, wpGap := 5.0
        for idxW, wp in wmPills {
            px := mx + 24 + (idxW - 1) * (wpW + wpGap), py := my + 166, pId := "mNlProv_" wp.k
            hp := hovOf(pId), aktW := (nlModWebmail = wp.k)
            if aktW {
                RysujZaokraglonyGradientRect(g, px, py - 1.2 * hp, wpW, 28, 11,
                    (0xDC << 24) | (pal.accent1 & 0xFFFFFF), (0xDC << 24) | (pal.accent2 & 0xFFFFFF), 0xE8FFFFFF, 1.05)
            } else {
                RysujZaokraglonyRect(g, px, py - 1.2 * hp, wpW, 28, 11,
                    MieszajKolor(pal.glassBg, (0x88 << 24) | (pal.accent2 & 0xFFFFFF), hp), MieszajKolor(pal.cardBorder, 0xD8FFFFFF, hp), 0.95)
            }
            RysujTekst(g, wp.lbl, px, py - 1.2 * hp, wpW, 28, czcionki["tiny"], aktW ? 0xFFFFFFFF : 0xFFCBD5E1, formaty["center"])
            hbs.Push({ id: pId, x: px, y: py, w: wpW, h: 28 })
        }

        RysujZaokraglonyRect(g, mx + 24, my + 204, 472, 34, 12, pal.inputBg, (0x58 << 24) | (pal.cardBorder & 0xFFFFFF), 1.0)
        hOM := hovOf("mNlOpenMail")
        RysujZaokraglonyGradientRect(g, mx + 504, my + 204 - hOM, 132, 34, 12,
            MieszajKolor(pal.glassBg, (0xC0 << 24) | (pal.accent2 & 0xFFFFFF), hOM), MieszajKolor(pal.cardBg, (0xC0 << 24) | (pal.accent1 & 0xFFFFFF), hOM), MieszajKolor(pal.cardBorder, 0xF0FFFFFF, hOM), 1.0)
        RysujTekst(g, "↗ Otwórz pocztę", mx + 504, my + 204 - hOM, 132, 34, czcionki["tiny"], 0xFFFFFFFF, formaty["center"])
        hbs.Push({ id: "mNlOpenMail", x: mx + 504, y: my + 204, w: 132, h: 34 })

        ; Toggle zgody
        hAs := hovOf("mNlAssist")
        RysujZaokraglonyRect(g, mx + 24, my + 248 - hAs * 0.8, 612, 32, 11,
            nlModAssist ? MieszajKolor((0x3E << 24) | (pal.accent1 & 0xFFFFFF), (0x6A << 24) | (pal.accent1 & 0xFFFFFF), hAs) : MieszajKolor(pal.glassBg, 0x70242A44, hAs),
            nlModAssist ? ((0xB8 << 24) | (pal.accent2 & 0xFFFFFF)) : MieszajKolor(pal.cardBorder, 0xCCFFFFFF, hAs), 1.0)
        WypelnijKolo(g, mx + 36, my + 259 - hAs * 0.8, 10, nlModAssist ? 0xFF34D399 : 0xFF64748B)
        RysujTekst(g, "Wspomagaj wypełnianie formularza newslettera (zawsze pyta przed wpisaniem, zgody klikasz sam)", mx + 54, my + 248 - hAs * 0.8, 570, 32, czcionki["tiny"], nlModAssist ? 0xFFFFFFFF : 0xFFCBD5E1, formaty["leftM"])
        hbs.Push({ id: "mNlAssist", x: mx + 24, y: my + 248, w: 612, h: 32 })

        ; Krok 1: Zapis na newsletter sklepu
        RysujTekst(g, "1. Sklep docelowy (otwiera widoczną przeglądarkę i szuka pola newslettera):", mx + 24, my + 292, 612, 18, czcionki["tiny"], 0xFF38BDF8, formaty["leftM"])
        RysujZaokraglonyRect(g, mx + 24, my + 313, 450, 34, 12, pal.inputBg, (0x66 << 24) | (pal.accent2 & 0xFFFFFF), 1.05)
        hFl := hovOf("mNlFill")
        RysujZaokraglonyGradientRect(g, mx + 482, my + 313 - hFl, 154, 34, 12,
            MieszajKolor((0x96 << 24) | (pal.accent1 & 0xFFFFFF), (0xE8 << 24) | (pal.accent1 & 0xFFFFFF), hFl),
            MieszajKolor((0x96 << 24) | (pal.accent2 & 0xFFFFFF), (0xE8 << 24) | (pal.accent2 & 0xFFFFFF), hFl),
            MieszajKolor((0x90 << 24) | (pal.accent2 & 0xFFFFFF), 0xF0FFFFFF, hFl), 1.0)
        RysujTekst(g, "Wypełnij newsletter", mx + 482, my + 313 - hFl, 154, 34, czcionki["tiny"], 0xFFFFFFFF, formaty["center"])
        hbs.Push({ id: "mNlFill", x: mx + 482, y: my + 313, w: 154, h: 34 })

        ; Krok 2 (NOWY!): Kod potwierdzający z maila + „Zaakceptowałem rejestrację — odśwież”
        RysujTekst(g, "2. Kod weryfikacji rejestracji (jeśli przyszedł mailem) i potwierdzenie zaakceptowania:", mx + 24, my + 360, 612, 18, czcionki["tiny"], 0xFFFBBF24, formaty["leftM"])
        RysujZaokraglonyRect(g, mx + 24, my + 381, 274, 34, 12, pal.inputBg, (0x88 << 24) | (0xFBBF24), 1.05)
        hOtp := hovOf("mNlOtp")
        RysujZaokraglonyRect(g, mx + 306, my + 381 - hOtp, 108, 34, 12,
            nlSesjaAktywna ? MieszajKolor((0x68 << 24) | (0xF59E0B), (0xB8 << 24) | (0xFBBF24), hOtp) : 0x521E293B,
            nlSesjaAktywna ? MieszajKolor(0xA8FBBF24, 0xF0FFFFFF, hOtp) : 0x35FFFFFF, 0.95)
        RysujTekst(g, "Wpisz kod", mx + 306, my + 381 - hOtp, 108, 34, czcionki["tiny"], nlSesjaAktywna ? 0xFFFFFFFF : 0x80CBD5E1, formaty["center"])
        hbs.Push({ id: "mNlOtp", x: mx + 306, y: my + 381, w: 108, h: 34 })

        hRef := hovOf("mNlRefresh")
        RysujZaokraglonyGradientRect(g, mx + 422, my + 381 - hRef, 214, 34, 12,
            nlSesjaAktywna ? MieszajKolor(0xD80EA5E9, 0xFF38BDF8, hRef * 0.35) : 0x521E293B,
            nlSesjaAktywna ? MieszajKolor(0xD810B981, 0xFF34D399, hRef * 0.35) : 0x520F172A,
            nlSesjaAktywna ? 0xB8FFFFFF : 0x35FFFFFF, 1.05)
        RysujTekst(g, "✓ Zaakceptowałem — odśwież", mx + 422, my + 381 - hRef, 214, 34, czcionki["tiny"], nlSesjaAktywna ? 0xFFFFFFFF : 0x80CBD5E1, formaty["center"])
        hbs.Push({ id: "mNlRefresh", x: mx + 422, y: my + 381, w: 214, h: 34 })

        ; Krok 3: Wklej kod rabatowy z maila / strony i od razu sprawdź w koszyku
        RysujTekst(g, "3. Kod rabatowy z maila (lub wykryty po odświeżeniu) — od razu sprawdź w koszyku:", mx + 24, my + 428, 612, 18, czcionki["tiny"], 0xFF34D399, formaty["leftM"])
        RysujZaokraglonyRect(g, mx + 24, my + 449, 342, 34, 12, pal.inputBg, (0x88 << 24) | (0x34D399), 1.1)
        hPs := hovOf("mNlPaste")
        RysujZaokraglonyRect(g, mx + 374, my + 449 - hPs, 98, 34, 12,
            MieszajKolor(pal.glassBg, (0xA8 << 24) | (pal.accent1 & 0xFFFFFF), hPs), MieszajKolor(pal.cardBorder, 0xE5FFFFFF, hPs), 0.95)
        RysujTekst(g, "Ze schowka", mx + 374, my + 449 - hPs, 98, 34, czcionki["tiny"], 0xFFFFFFFF, formaty["center"])
        hbs.Push({ id: "mNlPaste", x: mx + 374, y: my + 449, w: 98, h: 34 })

        hVf := hovOf("mNlVerify")
        RysujZaokraglonyGradientRect(g, mx + 480, my + 449 - hVf, 156, 34, 12,
            MieszajKolor(0xE010B981, 0xFF34D399, hVf * 0.35), MieszajKolor(0xE006B6D4, 0xFF22D3EE, hVf * 0.35), 0xB8FFFFFF, 1.05)
        RysujTekst(g, "Dodaj i sprawdź", mx + 480, my + 449 - hVf, 156, 34, czcionki["pill"], 0xFFFFFFFF, formaty["center"])
        hbs.Push({ id: "mNlVerify", x: mx + 480, y: my + 449, w: 156, h: 34 })

        ; Status bar
        RysujZaokraglonyRect(g, mx + 24, my + 498, 612, 34, 11, pal.glassBg, (0x70 << 24) | (nlModStatusKolor & 0xFFFFFF), 0.9)
        RysujTekst(g, nlModStatus != "" ? nlModStatus : "Wskazówka: zapisz e-mail, kliknij „Wypełnij newsletter”, potem „✓ Zaakceptowałem — odśwież”.", mx + 34, my + 498, 592, 34, czcionki["tiny"], nlModStatusKolor, formaty["leftM"])

        DllCall(fnSetPenColor, "ptr", pSharedPen, "uint", (0x2A << 24) | (pal.accent3 & 0xFFFFFF))
        DllCall(fnSetPenWidth, "ptr", pSharedPen, "float", 1.0)
        DllCall(fnDrawLine, "ptr", g, "ptr", pSharedPen, "float", mx + 24, "float", my + 544, "float", mx + mw - 24, "float", my + 544)

        ftY := my + 558
        hAn := hovOf("mCancel")
        RysujZaokraglonyRect(g, mx + 24, ftY - 1.3 * hAn, 108, 34, 17, MieszajKolor(pal.glassBg, 0x99283254, hAn), MieszajKolor(0x44FFFFFF, 0xCCFFFFFF, hAn), 1.0)
        RysujTekst(g, "Zamknij", mx + 24, ftY - 1.3 * hAn, 108, 34, czcionki["pillNorm"], 0xFFE2E8F0, formaty["center"])
        hbs.Push({ id: "mCancel", x: mx + 24, y: ftY, w: 108, h: 34 })

        hSv := hovOf("mNlSave")
        RysujZaokraglonyGradientRect(g, mx + mw - 196, ftY - 1.6 * hSv, 172, 34, 17, MieszajKolor(pal.accent1, 0xFFFFFFFF, hSv * 0.16), MieszajKolor(pal.accent2, 0xFFFFFFFF, hSv * 0.16), 0xB8FFFFFF, 1.1)
        RysujTekst(g, "Zapisz ustawienia", mx + mw - 196, ftY - 1.6 * hSv, 172, 34, czcionki["pill"], 0xFFFFFFFF, formaty["center"])
        hbs.Push({ id: "mNlSave", x: mx + mw - 196, y: ftY, w: 172, h: 34 })
    } else if (modalTryb = "feedback") {
        global fbTab, fbAttachLog, fbStatus, fbStatusKolor, fbAiAnswer, fbAiTask, fbDiagRows, GITHUB_REPO
        mw := 660.0, mh := 606.0
        mx := (uiW - mw) * 0.5, my := (uiH - mh) * 0.5 + slideY
        modalCardRect := { x: mx, y: my, w: mw, h: mh }

        bdrCol := MieszajKolor(pal.accent1, pal.accent2, mixA)
        RysujZaokraglonyRect(g, mx - 14, my - 10, mw + 28, mh + 28, 30, (Round(36 * eased) << 24) | (bdrCol & 0xFFFFFF), 0, 0)
        RysujZaokraglonyRect(g, mx - 8, my - 4, mw + 16, mh + 18, 26, (Round(140 * eased) << 24) | 0x000000, 0, 0)
        RysujZaokraglonyGradientRect(g, mx, my, mw, mh, 22,
            (Round(250 * eased) << 24) | (pal.bg1 & 0xFFFFFF),
            (Round(250 * eased) << 24) | (pal.bg2 & 0xFFFFFF),
            (Round(212 * eased) << 24) | (bdrCol & 0xFFFFFF), 1.45)

        ; Header z wektorową ikoną pomocy
        WypelnijKolo(g, mx + 20, my + 16, 40, (0x28 << 24) | (pal.accent2 & 0xFFFFFF))
        RysujZaokraglonyGradientRect(g, mx + 24, my + 20, 32, 32, 16, pal.accent1, pal.accent2, 0x90FFFFFF, 1.0)
        DllCall(fnSetPenColor, "ptr", pSharedPen, "uint", 0xFFFFFFFF)
        DllCall(fnSetPenWidth, "ptr", pSharedPen, "float", 1.7)
        DllCall(fnDrawEllipse, "ptr", g, "ptr", pSharedPen, "float", mx + 31.0, "float", my + 27.0, "float", 18.0, "float", 18.0)
        RysujTekst(g, "?", mx + 24, my + 20, 32, 32, czcionki["cardH"], 0xFFFFFFFF, formaty["center"])
        RysujTekst(g, "Asystent i Pomoc", mx + 66, my + 16, 300, 22, czcionki["cardH"], 0xFFFFFFFF, formaty["leftM"])
        RysujTekst(g, "Szybka pomoc przy kuponach, diagnostyka oraz przejrzyste zgłaszanie uwag", mx + 66, my + 39, 520, 16, czcionki["tiny"], 0xFF94A3B8, formaty["leftM"])

        clX := mx + mw - 48
        hCl := hovOf("mBtnClose")
        RysujZaokraglonyRect(g, clX, my + 20, 28, 28, 14, MieszajKolor(pal.glassBg, 0xCCF43F5E, hCl), MieszajKolor(0x4CFFFFFF, 0xF0FFFFFF, hCl), 1.0)
        RysujTekst(g, "✕", clX, my + 20, 28, 28, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])
        hbs.Push({ id: "mBtnClose", x: clX, y: my + 20, w: 28, h: 28 })

        ; 3-zakładkowy pasek: Asystent | Diagnoza | Zgłoś błąd
        tabBarX := mx + 24, tabBarY := my + 68, tabBarW := 612.0, tabBarH := 38.0
        RysujZaokraglonyRect(g, tabBarX, tabBarY, tabBarW, tabBarH, 14, pal.inputBg, (0x4A << 24) | (pal.cardBorder & 0xFFFFFF), 1.0)
        tabs := [
            { id: "mFbTabAssistant", key: "assistant", lbl: "✦ Asystent" },
            { id: "mFbTabDiag",      key: "diag",      lbl: "Diagnoza" },
            { id: "mFbTabReport",    key: "report",    lbl: "Zgłoś błąd / pomysł" }
        ]
        tw := (tabBarW - 16.0) / 3.0
        for idxT, tb in tabs {
            tx := tabBarX + 4.0 + (idxT - 1) * (tw + 4.0)
            ty := tabBarY + 4.0
            aktT := (fbTab = tb.key)
            ht := hovOf(tb.id)
            if aktT {
                RysujZaokraglonyGradientRect(g, tx, ty, tw, 30, 11, (0xDC << 24) | (pal.accent1 & 0xFFFFFF), (0xDC << 24) | (pal.accent2 & 0xFFFFFF), 0xE0FFFFFF, 1.0)
            } else {
                RysujZaokraglonyRect(g, tx, ty, tw, 30, 11, MieszajKolor(0x00000000, (0x55 << 24) | (pal.accent2 & 0xFFFFFF), ht), 0, 0)
            }
            RysujTekst(g, tb.lbl, tx, ty, tw, 30, czcionki["tiny"], aktT ? 0xFFFFFFFF : 0xFFCBD5E1, formaty["center"])
            hbs.Push({ id: tb.id, x: tx, y: ty, w: tw, h: 30 })
        }

        if (fbTab = "assistant") {
            RysujTekst(g, "Opisz pytanie — pomoże wbudowany Asystent albo Twoje AI (Gemini / Groq / OpenAI / Ollama):", mx + 24, my + 118, 612, 16, czcionki["tiny"], 0xFFCBD5E1, formaty["leftM"])
            RysujZaokraglonyRect(g, mx + 24, my + 138, 612, 108, 12, pal.inputBg, (0x72 << 24) | (pal.accent1 & 0xFFFFFF), 1.1)

            ; Szybkie pytania (pigułki)
            qItems := [
                { id: "mFbQ1", lbl: "Dlaczego kod nie działa?", w: 186 },
                { id: "mFbQ2", lbl: "Sprawdź wymogi / progi",   w: 186 },
                { id: "mFbQ3", lbl: "Kod z newslettera / app",  w: 186 }
            ]
            qx := mx + 24
            for qi in qItems {
                hq := hovOf(qi.id)
                RysujZaokraglonyRect(g, qx, my + 256 - hq, qi.w, 26, 11,
                    MieszajKolor(pal.glassBg, (0x88 << 24) | (pal.accent2 & 0xFFFFFF), hq), MieszajKolor(pal.cardBorder, 0xD8FFFFFF, hq), 0.95)
                RysujTekst(g, qi.lbl, qx + 6, my + 256 - hq, qi.w - 12, 26, czcionki["tiny"], 0xFFE2E8F0, formaty["center"])
                hbs.Push({ id: qi.id, x: qx, y: my + 256, w: qi.w, h: 26 })
                qx += qi.w + 9
            }

            hAi := hovOf("mFbAskAi")
            aiTrwa := IsObject(fbAiTask)
            RysujZaokraglonyGradientRect(g, mx + 24, my + 292 - 1.2 * hAi, 396, 36, 12,
                MieszajKolor(pal.accent1, 0xFFFFFFFF, hAi * 0.14), MieszajKolor(pal.accent2, 0xFFFFFFFF, hAi * 0.14), 0xB8FFFFFF, 1.05)
            RysujTekst(g, aiTrwa ? "■ Anuluj zapytanie" : "✦ Zapytaj Asystenta", mx + 24, my + 292 - 1.2 * hAi, 396, 36, czcionki["pill"], aiTrwa ? 0xFFFBBF24 : 0xFFFFFFFF, formaty["center"])
            hbs.Push({ id: "mFbAskAi", x: mx + 24, y: my + 292, w: 396, h: 36 })

            hClr := hovOf("mFbClearAi")
            RysujZaokraglonyRect(g, mx + 430, my + 292 - 1.2 * hClr, 206, 36, 12,
                MieszajKolor(pal.glassBg, 0x99283254, hClr), MieszajKolor(pal.cardBorder, 0xD8FFFFFF, hClr), 0.95)
            RysujTekst(g, "Wyczyść pytanie", mx + 430, my + 292 - 1.2 * hClr, 206, 36, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])
            hbs.Push({ id: "mFbClearAi", x: mx + 430, y: my + 292, w: 206, h: 36 })

            RysujZaokraglonyRect(g, mx + 24, my + 342, 612, 192, 14, pal.glassBg, (0x72 << 24) | (fbStatusKolor & 0xFFFFFF), 1.0)
            RysujTekst(g, fbStatus != "" ? fbStatus : "Wpisz pytanie powyżej — odpowiedź pojawi się tutaj (bez zapisywania i bez wysyłki do GitHub).", mx + 38, my + 352, 584, 22, czcionki["tiny"], fbStatusKolor, formaty["leftM"])
            DllCall(fnSetPenColor, "ptr", pSharedPen, "uint", (0x24 << 24) | (pal.accent3 & 0xFFFFFF))
            DllCall(fnSetPenWidth, "ptr", pSharedPen, "float", 1.0)
            DllCall(fnDrawLine, "ptr", g, "ptr", pSharedPen, "float", mx + 38, "float", my + 378, "float", mx + mw - 38, "float", my + 378)
            RysujTekst(g, fbAiAnswer != "" ? fbAiAnswer : "Kliknij jedno z pytań powyżej lub wpisz własne — podpowiem, dlaczego kod może nie działać, jak sprawdzić minimalną kwotę lub wykluczenia i jak odebrać kod z newslettera. Bez klucza API działa wbudowany poradnik, a z własnym AI otrzymasz pełne odpowiedzi.", mx + 38, my + 388, 584, 134, czcionki["pillNorm"], 0xFFE2E8F0, formaty["left"])
        } else if (fbTab = "diag") {
            RysujTekst(g, "Lokalna samodiagnoza aplikacji (bez IP, bez kluczy API, bez wysyłki do sieci):", mx + 24, my + 118, 612, 16, czcionki["tiny"], 0xFFCBD5E1, formaty["leftM"])
            ry := my + 142
            for row in fbDiagRows {
                RysujZaokraglonyRect(g, mx + 24, ry, 612, 46, 12, pal.glassBg, (0x5A << 24) | (row.col & 0xFFFFFF), 0.95)
                WypelnijKolo(g, mx + 38, ry + 18, 10, row.col)
                RysujTekst(g, row.label, mx + 58, ry + 6, 190, 34, czcionki["tiny"], 0xFFF8FAFC, formaty["leftM"])
                RysujTekst(g, row.val, mx + 252, ry + 6, 370, 34, czcionki["tiny"], row.col, formaty["rightM"])
                ry += 54
            }
            hDr := hovOf("mFbDiagRefresh")
            RysujZaokraglonyGradientRect(g, mx + 24, my + 486 - 1.2 * hDr, 196, 38, 12,
                MieszajKolor(pal.accent1, 0xFFFFFFFF, hDr * 0.14), MieszajKolor(pal.accent2, 0xFFFFFFFF, hDr * 0.14), 0xB8FFFFFF, 1.0)
            RysujTekst(g, "↻ Odśwież diagnozę", mx + 24, my + 486 - 1.2 * hDr, 196, 38, czcionki["tiny"], 0xFFFFFFFF, formaty["center"])
            hbs.Push({ id: "mFbDiagRefresh", x: mx + 24, y: my + 486, w: 196, h: 38 })

            hDc := hovOf("mFbDiagCopy")
            RysujZaokraglonyRect(g, mx + 230, my + 486 - 1.2 * hDc, 198, 38, 12,
                MieszajKolor(pal.glassBg, (0x9C << 24) | (pal.autoAccent & 0xFFFFFF), hDc * 0.65), MieszajKolor(pal.cardBorder, 0xE5FFFFFF, hDc), 1.0)
            RysujTekst(g, "⧉ Kopiuj diagnozę", mx + 230, my + 486 - 1.2 * hDc, 198, 38, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])
            hbs.Push({ id: "mFbDiagCopy", x: mx + 230, y: my + 486, w: 198, h: 38 })

            hOD := hovOf("mFbOpenDir")
            RysujZaokraglonyRect(g, mx + 438, my + 486 - 1.2 * hOD, 198, 38, 12,
                MieszajKolor(pal.glassBg, (0x9C << 24) | (pal.accent2 & 0xFFFFFF), hOD), MieszajKolor(pal.cardBorder, 0xE5FFFFFF, hOD), 1.0)
            RysujTekst(g, "Otwórz folder raportów", mx + 438, my + 486 - 1.2 * hOD, 198, 38, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])
            hbs.Push({ id: "mFbOpenDir", x: mx + 438, y: my + 486, w: 198, h: 38 })
        } else {
            RysujTekst(g, "Sklep (opcjonalnie):", mx + 24, my + 118, 360, 16, czcionki["tiny"], 0xFFCBD5E1, formaty["leftM"])
            RysujZaokraglonyRect(g, mx + 24, my + 138, 412, 34, 12, pal.inputBg, (0x64 << 24) | (pal.cardBorder & 0xFFFFFF), 1.05)
            hOD := hovOf("mFbOpenDir")
            RysujZaokraglonyRect(g, mx + 444, my + 138 - hOD, 192, 34, 12,
                MieszajKolor(pal.glassBg, (0x9C << 24) | (pal.accent2 & 0xFFFFFF), hOD), MieszajKolor(pal.cardBorder, 0xE5FFFFFF, hOD), 1.0)
            RysujTekst(g, "Otwórz folder raportów", mx + 444, my + 138 - hOD, 192, 34, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])
            hbs.Push({ id: "mFbOpenDir", x: mx + 444, y: my + 138, w: 192, h: 34 })

            RysujTekst(g, "Napisz, co się stało lub jaki masz pomysł (nie wpisuj haseł ani kluczy API):", mx + 24, my + 186, 560, 16, czcionki["tiny"], 0xFFCBD5E1, formaty["leftM"])
            RysujZaokraglonyRect(g, mx + 24, my + 206, 612, 124, 12, pal.inputBg, (0x72 << 24) | (pal.accent1 & 0xFFFFFF), 1.1)

            hTL := hovOf("mFbTglLog")
            tCol := fbAttachLog ? pal.autoAccent : 0xFF64748B
            RysujZaokraglonyRect(g, mx + 24, my + 342 - 0.8 * hTL, 612, 42, 12,
                MieszajKolor(pal.glassBg, (0x3A << 24) | (tCol & 0xFFFFFF), fbAttachLog ? 0.55 : hTL * 0.25),
                MieszajKolor((0x56 << 24) | (tCol & 0xFFFFFF), 0xE0FFFFFF, hTL), 1.0)
            swX := mx + 36, swY := my + 355 - 0.8 * hTL
            RysujZaokraglonyRect(g, swX, swY, 32, 16, 8, fbAttachLog ? (0xCC << 24) | (pal.autoAccent & 0xFFFFFF) : 0x80334155, 0x60FFFFFF, 0.8)
            WypelnijKolo(g, swX + (fbAttachLog ? 18 : 2), swY + 2, 12, 0xFFFFFFFF)
            RysujTekst(g, "Dołącz oczyszczony z sekretów log konsoli (" (fbAttachLog ? "WŁ." : "WYŁ. — domyślnie") ")", mx + 78, my + 346 - 0.8 * hTL, 540, 18, czcionki["tiny"], 0xFFF8FAFC, formaty["leftM"])
            RysujTekst(g, "Maskuje klucze API, e-maile i nazwę konta Windows. Brak IP i brak automatycznej wysyłki.", mx + 78, my + 364 - 0.8 * hTL, 540, 16, czcionki["tiny"], 0xFF94A3B8, formaty["leftM"])
            hbs.Push({ id: "mFbTglLog", x: mx + 24, y: my + 342, w: 612, h: 42 })

            hGh := hovOf("mFbGithub")
            RysujZaokraglonyGradientRect(g, mx + 24, my + 398 - 1.2 * hGh, 336, 38, 12,
                MieszajKolor(pal.accent1, 0xFFFFFFFF, hGh * 0.14), MieszajKolor(pal.accent2, 0xFFFFFFFF, hGh * 0.14), 0xB8FFFFFF, 1.05)
            RysujTekst(g, "↗ Wyślij na GitHub Issues (zobaczysz treść)", mx + 24, my + 398 - 1.2 * hGh, 336, 38, czcionki["tiny"], 0xFFFFFFFF, formaty["center"])
            hbs.Push({ id: "mFbGithub", x: mx + 24, y: my + 398, w: 336, h: 38 })

            hLc := hovOf("mFbSaveLocal")
            RysujZaokraglonyRect(g, mx + 370, my + 398 - 1.2 * hLc, 266, 38, 12,
                MieszajKolor(pal.glassBg, (0xAA << 24) | (pal.autoAccent & 0xFFFFFF), hLc * 0.65), MieszajKolor(pal.cardBorder, 0xE8FFFFFF, hLc), 1.0)
            RysujTekst(g, "Zapisz raport lokalnie (JSON)", mx + 370, my + 398 - 1.2 * hLc, 266, 38, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])
            hbs.Push({ id: "mFbSaveLocal", x: mx + 370, y: my + 398, w: 266, h: 38 })

            RysujZaokraglonyRect(g, mx + 24, my + 450, 612, 82, 12, pal.glassBg, (0x6E << 24) | (fbStatusKolor & 0xFFFFFF), 0.95)
            RysujTekst(g, fbStatus != "" ? fbStatus : "Dziękujemy za każdą uwagę! Formularz otwiera się na GitHub Issues — przed wysłaniem dokładnie widzisz treść zgłoszenia i sam decydujesz, czy je opublikować.", mx + 36, my + 458, 588, 66, czcionki["tiny"], fbStatusKolor, formaty["left"])
        }

        DllCall(fnSetPenColor, "ptr", pSharedPen, "uint", (0x2A << 24) | (pal.accent3 & 0xFFFFFF))
        DllCall(fnSetPenWidth, "ptr", pSharedPen, "float", 1.0)
        DllCall(fnDrawLine, "ptr", g, "ptr", pSharedPen, "float", mx + 24, "float", my + 548, "float", mx + mw - 24, "float", my + 548)

        ftY := my + 560
        hAn := hovOf("mCancel")
        RysujZaokraglonyRect(g, mx + 24, ftY - 1.3 * hAn, 108, 34, 17, MieszajKolor(pal.glassBg, 0x99283254, hAn), MieszajKolor(0x44FFFFFF, 0xCCFFFFFF, hAn), 1.0)
        RysujTekst(g, "Zamknij", mx + 24, ftY - 1.3 * hAn, 108, 34, czcionki["pillNorm"], 0xFFE2E8F0, formaty["center"])
        hbs.Push({ id: "mCancel", x: mx + 24, y: ftY, w: 108, h: 34 })


        hPr := hovOf("mFbGhProfile")
        RysujZaokraglonyRect(g, mx + mw - 248, ftY - 1.3 * hPr, 224, 34, 17, MieszajKolor(pal.glassBg, (0x9C << 24) | (pal.accent2 & 0xFFFFFF), hPr), MieszajKolor((0x68 << 24) | (pal.accent2 & 0xFFFFFF), 0xE8FFFFFF, hPr), 1.0)
        RysujTekst(g, "↗ Profil GitHub (Sn6000w)", mx + mw - 248, ftY - 1.3 * hPr, 224, 34, czcionki["tiny"], 0xFFF8FAFC, formaty["center"])
        hbs.Push({ id: "mFbGhProfile", x: mx + mw - 248, y: ftY, w: 224, h: 34 })
    }
    modalHitboxes := hbs
}

RysujMiniPigulkeNav(g, x, y, w, h, tekst, tVal, hov, kolorAkcent := 0xFF8B5CF6, kolorOff := 0x2E1E1B4B) {
    global czcionki, formaty
    t := Clamp(tVal, 0.0, 1.0), ly := y - 1.1 * hov
    bazaFill := MieszajKolor((0x46 << 24) | (kolorOff & 0xFFFFFF), (0x5A << 24) | (kolorAkcent & 0xFFFFFF), t)
    bdr := MieszajKolor((Round(t * 72) << 24) | (kolorAkcent & 0xFFFFFF), 0xB8FFFFFF, hov)
    RysujZaokraglonyRect(g, x, ly, w, h, h / 2, MieszajKolor(bazaFill, (0x98 << 24) | (kolorAkcent & 0xFFFFFF), hov), bdr, (t > 0.05 || hov > 0.05) ? 0.95 : 0)
    if (t > 0.08)
        WypelnijKolo(g, x + 6.5, ly + (h - 12) / 2, 12, (Round(78 * t) << 24) | (kolorAkcent & 0xFFFFFF))
    WypelnijKolo(g, x + 9, ly + (h - 7) / 2, 7, MieszajKolor(0xFF64748B, kolorAkcent, t))
    RysujTekst(g, tekst, x + 17, ly, w - 20, h, czcionki["tiny"], MieszajKolor(0xFF94A3B8, 0xFFFFFFFF, Max(t, hov * 0.8)), formaty["center"])
}

RysujWierszOpcjiKompakt(g, x, y, w, h, etykieta, postep, hov, pal, vel := 0.0) {
    global czcionki, formaty
    ly := y - 1.0 * hov
    fill := MieszajKolor((0x5C << 24) | (pal.glassBg & 0xFFFFFF), (0x72 << 24) | (pal.accent1 & 0xFFFFFF), hov)
    border := MieszajKolor((0x38 << 24) | (pal.cardBorder & 0xFFFFFF), (0xB8 << 24) | (pal.accent3 & 0xFFFFFF), Max(hov, postep * 0.45))
    RysujZaokraglonyRect(g, x, ly, w, h, 10, fill, border, 1.0)
    RysujSuwak(g, x + 6, ly + 5, 30, 16, postep, pal.toggleOn, pal.trackBg, vel)
    RysujTekst(g, etykieta, x + 41, ly, w - 45, h, czcionki["tiny"], MieszajKolor(0xFF94A3B8, 0xFFF8FAFC, Max(postep, hov * 0.65)), formaty["leftM"])
}

RysujSuwak(g, x, y, w, h, postep, kolorOn, kolorOff, vel := 0.0) {
    clamped := Clamp(postep, 0.0, 1.0)
    if (clamped > 0.05)
        RysujZaokraglonyRect(g, x - 2.0, y - 2.0, w + 4.0, h + 4.0, (h + 4.0) / 2, (Round(40 * clamped) << 24) | (kolorOn & 0xFFFFFF), 0, 0)
    RysujZaokraglonyRect(g, x, y, w, h, h / 2, MieszajKolor(kolorOff, kolorOn, clamped), MieszajKolor(0x4EFFFFFF, 0xB8FFFFFF, clamped), 1.0)
    srednica := h - 4
    stretch := Min(5.0, Abs(vel) * 1.1)
    knobW := srednica + stretch
    knobX := Clamp(x + 2 + (w - knobW - 4) * postep, x + 1.5, x + w - knobW - 1.5)
    if (stretch <= 0.15)
        WypelnijKolo(g, knobX, y + 2, srednica, 0xFFFFFFFF)
    else
        RysujZaokraglonyRect(g, knobX, y + 2, knobW, srednica, srednica / 2, 0xFFFFFFFF, 0, 0)
}

RysujFaleMotywu(g, x, baseY, w, faza, aurFaza, pal) {
    global pSharedPen, fnSetPenColor, fnSetPenWidth, fnDrawBezier
    mix := 0.5 + 0.5 * Sin(aurFaza)
    colA := MieszajKolor(pal.wave1, pal.wave2, mix)
    colB := MieszajKolor(pal.wave2, pal.wave1, mix)
    Loop 7 {
        i := A_Index - 1
        off := i * 4.8
        amp1 := 14 * Sin(faza + i * 0.40)
        amp2 := 16 * Cos(faza * 0.80 + i * 0.46)
        DllCall(fnSetPenColor, "ptr", pSharedPen, "uint", (i = 3) ? pal.waveCore : ((Mod(i, 2) = 0) ? colA : colB))
        DllCall(fnSetPenWidth, "ptr", pSharedPen, "float", (i = 3) ? 1.85 : 1.25)
        DllCall(fnDrawBezier, "ptr", g, "ptr", pSharedPen,
            "float", x,            "float", baseY + 12 + off,
            "float", x + w * 0.30, "float", baseY - 14 + amp1 + off * 0.52,
            "float", x + w * 0.70, "float", baseY + 18 + amp2 + off * 0.42,
            "float", x + w,        "float", baseY - 4 + off * 0.72)
    }
}

; ============================================================
; NARZĘDZIA GDI+
; ============================================================
UtworzCzcionke(pFam, rozmiar, styl) {
    pFont := 0
    if (DllCall("gdiplus\GdipCreateFont", "ptr", pFam, "float", rozmiar, "int", styl, "int", 2, "ptr*", &pFont) != 0 || !pFont)
        DllCall("gdiplus\GdipCreateFont", "ptr", pFam, "float", rozmiar, "int", 0, "int", 2, "ptr*", &pFont)
    return pFont
}

UtworzFormat(hAlign, vAlign, noWrap := true) {
    pFmt := 0
    DllCall("gdiplus\GdipCreateStringFormat", "int", noWrap ? 0x1000 : 0, "int", 0, "ptr*", &pFmt)
    DllCall("gdiplus\GdipSetStringFormatAlign", "ptr", pFmt, "int", hAlign)
    DllCall("gdiplus\GdipSetStringFormatLineAlign", "ptr", pFmt, "int", vAlign)
    DllCall("gdiplus\GdipSetStringFormatTrimming", "ptr", pFmt, "int", 3)
    return pFmt
}

WypelnijSciezkeZaokraglona(pPath, x, y, w, h, r) {
    global fnResetPath, fnAddPathArc, fnClosePathFigure
    r := Max(0.5, Min(r, w * 0.5, h * 0.5))
    d := r * 2
    DllCall(fnResetPath, "ptr", pPath)
    DllCall(fnAddPathArc, "ptr", pPath, "float", x,         "float", y,         "float", d, "float", d, "float", 180, "float", 90)
    DllCall(fnAddPathArc, "ptr", pPath, "float", x + w - d, "float", y,         "float", d, "float", d, "float", 270, "float", 90)
    DllCall(fnAddPathArc, "ptr", pPath, "float", x + w - d, "float", y + h - d, "float", d, "float", d, "float", 0,   "float", 90)
    DllCall(fnAddPathArc, "ptr", pPath, "float", x,         "float", y + h - d, "float", d, "float", d, "float", 90,  "float", 90)
    DllCall(fnClosePathFigure, "ptr", pPath)
}

UtworzSciezkeZaokraglona(x, y, w, h, r) {
    pPath := 0
    DllCall("gdiplus\GdipCreatePath", "int", 0, "ptr*", &pPath)
    WypelnijSciezkeZaokraglona(pPath, x, y, w, h, r)
    return pPath
}

RysujZaokraglonyRect(g, x, y, w, h, r, fillARGB, borderARGB, borderW) {
    global pSharedPath, pSharedBrush, pSharedPen, fnSetSolidFillColor, fnFillPath, fnFillRect, fnSetPenColor, fnSetPenWidth, fnDrawPath
    if (r <= 0.5 && borderARGB = 0 && fnFillRect) {
        if (fillARGB != 0) {
            DllCall(fnSetSolidFillColor, "ptr", pSharedBrush, "uint", fillARGB)
            DllCall(fnFillRect, "ptr", g, "ptr", pSharedBrush, "float", x, "float", y, "float", w, "float", h)
        }
        return
    }
    WypelnijSciezkeZaokraglona(pSharedPath, x, y, w, h, r)
    if (fillARGB != 0) {
        DllCall(fnSetSolidFillColor, "ptr", pSharedBrush, "uint", fillARGB)
        DllCall(fnFillPath, "ptr", g, "ptr", pSharedBrush, "ptr", pSharedPath)
    }
    if (borderARGB != 0 && borderW > 0) {
        DllCall(fnSetPenColor, "ptr", pSharedPen, "uint", borderARGB)
        DllCall(fnSetPenWidth, "ptr", pSharedPen, "float", borderW)
        DllCall(fnDrawPath, "ptr", g, "ptr", pSharedPen, "ptr", pSharedPath)
    }
}

RysujZaokraglonyGradientRect(g, x, y, w, h, r, c1, c2, borderARGB, borderW) {
    global pSharedPath, pSharedPen, gPt1Buf, gPt2Buf, fnCreateLineBrush, fnFillPath, fnDeleteBrush, fnSetPenColor, fnSetPenWidth, fnDrawPath
    WypelnijSciezkeZaokraglona(pSharedPath, x, y, w, h, r)
    NumPut("float", x, "float", y, gPt1Buf)
    NumPut("float", x + w, "float", y + h, gPt2Buf)
    pBrush := 0
    DllCall(fnCreateLineBrush, "ptr", gPt1Buf, "ptr", gPt2Buf, "uint", c1, "uint", c2, "int", 3, "ptr*", &pBrush)
    DllCall(fnFillPath, "ptr", g, "ptr", pBrush, "ptr", pSharedPath)
    DllCall(fnDeleteBrush, "ptr", pBrush)
    if (borderARGB != 0 && borderW > 0) {
        DllCall(fnSetPenColor, "ptr", pSharedPen, "uint", borderARGB)
        DllCall(fnSetPenWidth, "ptr", pSharedPen, "float", borderW)
        DllCall(fnDrawPath, "ptr", g, "ptr", pSharedPen, "ptr", pSharedPath)
    }
}

WypelnijGradientProstokat(g, x, y, w, h, c1, c2, pionowo := true) {
    global gPt1Buf, gPt2Buf, fnCreateLineBrush, fnDeleteBrush
    NumPut("float", x, "float", y, gPt1Buf)
    NumPut("float", pionowo ? x : x + w, "float", pionowo ? y + h : y, gPt2Buf)
    pBrush := 0
    DllCall(fnCreateLineBrush, "ptr", gPt1Buf, "ptr", gPt2Buf, "uint", c1, "uint", c2, "int", 3, "ptr*", &pBrush)
    DllCall("gdiplus\GdipFillRectangle", "ptr", g, "ptr", pBrush, "float", x, "float", y, "float", w, "float", h)
    DllCall(fnDeleteBrush, "ptr", pBrush)
}

RysujPoswiateRadialna(g, x, y, w, h, centerARGB, edgeARGB) {
    pPath := 0
    DllCall("gdiplus\GdipCreatePath", "int", 0, "ptr*", &pPath)
    DllCall("gdiplus\GdipAddPathEllipse", "ptr", pPath, "float", x, "float", y, "float", w, "float", h)
    pBrush := 0
    DllCall("gdiplus\GdipCreatePathGradientFromPath", "ptr", pPath, "ptr*", &pBrush)
    DllCall("gdiplus\GdipSetPathGradientCenterColor", "ptr", pBrush, "uint", centerARGB)
    sur := Buffer(4, 0), NumPut("uint", edgeARGB, sur, 0), cnt := 1
    DllCall("gdiplus\GdipSetPathGradientSurroundColorsWithCount", "ptr", pBrush, "ptr", sur, "int*", &cnt)
    DllCall("gdiplus\GdipFillEllipse", "ptr", g, "ptr", pBrush, "float", x, "float", y, "float", w, "float", h)
    DllCall("gdiplus\GdipDeleteBrush", "ptr", pBrush)
    DllCall("gdiplus\GdipDeletePath", "ptr", pPath)
}

WypelnijKolo(g, x, y, d, argb) {
    global pSharedBrush, fnSetSolidFillColor, fnFillEllipse
    DllCall(fnSetSolidFillColor, "ptr", pSharedBrush, "uint", argb)
    DllCall(fnFillEllipse, "ptr", g, "ptr", pSharedBrush, "float", x, "float", y, "float", d, "float", d)
}

RysujTekst(g, tekst, x, y, w, h, pFont, argb, pFmt) {
    global pSharedBrush, gRcBuf, fnSetSolidFillColor, fnDrawString
    NumPut("float", x, "float", y, "float", w, "float", h, gRcBuf)
    DllCall(fnSetSolidFillColor, "ptr", pSharedBrush, "uint", argb)
    DllCall(fnDrawString, "ptr", g, "wstr", tekst, "int", -1, "ptr", pFont, "ptr", gRcBuf, "ptr", pFmt, "ptr", pSharedBrush)
}

MieszajKolor(c1, c2, t) {
    if (t <= 0.001 || c1 = c2)
        return c1
    if (t >= 0.999)
        return c2
    a := Round(((c1 >> 24) & 0xFF) + (((c2 >> 24) & 0xFF) - ((c1 >> 24) & 0xFF)) * t)
    r := Round(((c1 >> 16) & 0xFF) + (((c2 >> 16) & 0xFF) - ((c1 >> 16) & 0xFF)) * t)
    g := Round(((c1 >> 8)  & 0xFF) + (((c2 >> 8)  & 0xFF) - ((c1 >> 8)  & 0xFF)) * t)
    b := Round((c1 & 0xFF) + ((c2 & 0xFF) - (c1 & 0xFF)) * t)
    return (a << 24) | (r << 16) | (g << 8) | b
}

Clamp(v, lo, hi) {
    return (v < lo) ? lo : ((v > hi) ? hi : v)
}

; ============================================================
; LOKALNY AUTO-UPDATER + INSTANCJE + SPRZĄTANIE (CO 0.0.5)
; ============================================================
CzyHostSkompilowany() {
    return (!A_IsCompiled && A_AhkPath != "" && !InStr(StrLower(A_AhkPath), "autohotkey"))
}

BudujArgumentySkryptu(sciezkaAhk, ekstraArg := "") {
    prefix := CzyHostSkompilowany() ? "/script " : ""
    return prefix '"' sciezkaAhk '"' (ekstraArg != "" ? (" " ekstraArg) : "")
}

PobierzSciezkeHostExe() {
    if A_IsCompiled
        return A_ScriptFullPath
    if CzyHostSkompilowany()
        return A_AhkPath
    return ""
}

PorownajWersjeSemver(vA, vB) {
    a := StrSplit(Trim(vA), "."), b := StrSplit(Trim(vB), ".")
    Loop Max(a.Length, b.Length) {
        sa := (A_Index <= a.Length) ? RegExReplace(a[A_Index], "[^0-9].*", "") : ""
        sb := (A_Index <= b.Length) ? RegExReplace(b[A_Index], "[^0-9].*", "") : ""
        na := (sa != "") ? Integer(sa) : 0, nb := (sb != "") ? Integer(sb) : 0
        if (na > nb)
            return 1
        if (na < nb)
            return -1
    }
    return 0
}

WyciagnijWersjeZNazwy(nazwaPliku) {
    if RegExMatch(nazwaPliku, "i)v?(\d+\.\d+(?:\.\d+)?)", &m)
        return m[1]
    return ""
}

OdczytajWersjeZPlikuAhk(sciezka) {
    try {
        t := SubStr(FileRead(sciezka, "UTF-8"), 1, 2500)
        if !InStr(t, "#Requires AutoHotkey v2")
            return ""
        if RegExMatch(t, 'APP_VERSION\s*:=\s*"(\d+\.\d+(?:\.\d+)?)"', &m)
            return m[1]
    }
    return ""
}

PobierzTekstChangelogPCF() {
    txt := "HISTORIA ZMIAN — PROMO CODES FINDER (WSZYSTKIE WYDANIA GITHUB)`r`n"
    txt .= "=============================================================`r`n`r`n"
    txt .= "v3.0.0 (2027-01-01)`r`n"
    txt .= "  • Przyjazny Asystent (działa też lokalnie bez klucza API!) oraz retry bez think:false i fallback message.thinking.`r`n"
    txt .= "  • Klikalny numer wersji na górnym pasku otwiera pełną listę zmian wszystkich wydań GitHub.`r`n"
    txt .= "  • Naprawiony modal Newsletter (global nlMod*), obsługa paczek .exe-only, brak pętli aktualizacji tej samej wersji.`r`n"
    txt .= "  • Kasowanie jobs.json / nl_jobs.json przy błędzie Run(), czyszczenie PCF_Newsletter_*, stop-słowa w newsletter_fill.ps1.`r`n"
    txt .= "  • Obsługa [::1] dla lokalnego Ollama w worker.ps1, walidacja portu 1..65535, maskowanie C:/Users/, poprawiony .iss.`r`n"
    txt .= "  • Ulepszone, czytelne teksty w zakładkach Asystent / Diagnoza / Zgłoś błąd lub pomysł.`r`n`r`n"
    txt .= "v2.9.5 (2026-12-31) • Dynamiczny układ paska statusu i pojedyncze okna pomocnicze.`r`n"
    txt .= "v2.9.0 (2026-12-31) • Priorytet lokalnych pakietów tej samej wersji i czytelniejsze statusy.`r`n"
    txt .= "v2.8.5 (2026-12-31) • Ulepszone skanowanie lokalnych paczek i dopasowanie głównego pliku .ahk.`r`n"
    txt .= "v2.8.0 (2026-12-30) • 3-zakładkowy hub Asystent / Diagnoza / Zgłoś błąd (zero IP, zero telemetrii).`r`n"
    txt .= "v2.7.5 (2026-12-30) • Wielorozmiarowa ikona promo_codes_finder.ico (16–256 px) w paczce ZIP.`r`n"
    txt .= "v2.7.0 (2026-12-30) • Naprawa podwójnego dodawania w koszyku CDP, modal Pomoc i profil GitHub.`r`n"
    txt .= "v2.6.5 (2026-12-30) • Naprawa Ollama (think: false, num_ctx: 8192), HTTP 400 i domen siostrzanych.`r`n"
    txt .= "v2.6.0 (2026-12-30) • Wektorowa ikona koperty GDI+ w oknie Newsletter.`r`n"
    txt .= "v2.5.5 (2026-12-30) • Interaktywne potwierdzanie newslettera (kod OTP + odświeżanie strony).`r`n"
    txt .= "v2.5.0 (2026-12-30) • 2-etapowe dodawanie produktu do koszyka, szklany modal Newsletter i klikalne źródła.`r`n"
    txt .= "v2.4.5 (2026-12-30) • Weryfikacja wg pełnych reguł kodu (minSpend/nonSaleOnly/memberOnly) i moduł E-mail / NL.`r`n"
    txt .= "v2.4.0 (2026-12-30) • Audyt wycieków uchwytów, SSRF po redirect, czystsze skrypty CDP.`r`n"
    txt .= "v2.3.5 (2026-12-30) • Natywne CNG SHA-256 (bcrypt.dll), zero -EncodedCommand i zero Base64.`r`n"
    txt .= "v2.3.0 (2026-12-30) • Weryfikator koszyka CDP potwierdzony na notino.pl (-20%) i x-kom.pl (-30%).`r`n"
    txt .= "v2.2.5 (2026-12-29) • Polskie banery cookies, React 18/19, ranking app-only / singleUse.`r`n"
    txt .= "v2.2.0 (2026-12-29) • Działa bez klucza API (Bing RSS + DDG + sitemap + DPAPI + HTTPS).`r`n"
    txt .= "v2.1.5 (2026-12-27) • Asynchroniczny auto-updater GitHub Releases + fallback version.json.`r`n"
    txt .= "v2.1.0 (2026-12-27) • Poprawki dat ISO/EN, kodowania CP1250/ISO-8859-2 i Parse-Total.`r`n"
    txt .= "v2.0.5 (2026-12-26) • Wersja bazowa: 4-etapowy silnik wyszukiwania, koszyk CDP i interfejs GDI+."
    return txt
}

OtworzOknoChangelogPCF() {
    global APP_VERSION, APP_EDITION, GITHUB_RELEASES_URL
    verDisp := "v" APP_VERSION (APP_EDITION = "Admin" ? " - ADMIN" : "")
    g := Gui("+AlwaysOnTop +Resize", "Promo Codes Finder — Historia zmian (" verDisp ")")
    g.BackColor := "0B1026"
    g.SetFont("s9.5 Norm", "Consolas")
    ed := g.Add("Edit", "x14 y14 w720 h440 ReadOnly Multi VScroll Background060716 cE2E8F0", PobierzTekstChangelogPCF())
    g.SetFont("s9.5 Bold", "Segoe UI")
    btnGh := g.Add("Button", "x14 y464 w220 h32", "Otwórz wydania na GitHubie")
    btnGh.OnEvent("Click", (*) => (CzyBezpiecznyPublicznyUrl(GITHUB_RELEASES_URL) ? Run(GITHUB_RELEASES_URL) : 0))
    btnCl := g.Add("Button", "x614 y464 w120 h32 Default", "Zamknij")
    btnCl.OnEvent("Click", (*) => g.Destroy())
    g.OnEvent("Escape", (*) => g.Destroy())
    g.Show("w748 h508")
}
CzyPasujeDoPaczkiAplikacji(nazwa) {
    low := StrLower(nazwa)
    if InStr(low, "panel_admin") || InStr(low, "panel admin") {
        return false
    }
    norm := RegExReplace(low, "[\s_.-]+", "")
    return InStr(norm, "promocodesfinder") > 0
}

CzyPaczkaAdmin(nazwa) {
    return RegExMatch(nazwa, "i)(?:^|[\s._\-(])admin(?:[\s._\-)]|$|\.)") != 0
}

WalidujSkryptAhk(sciezkaAhk) {
    if (sciezkaAhk = "" || !FileExist(sciezkaAhk)) {
        return false
    }
    try {
        if A_IsCompiled {
            cmd := '"' A_ScriptFullPath '" /script /ErrorStdOut /validate "' sciezkaAhk '"'
        } else if CzyHostSkompilowany() {
            cmd := '"' A_AhkPath '" /script /ErrorStdOut /validate "' sciezkaAhk '"'
        } else {
            cmd := '"' A_AhkPath '" /ErrorStdOut /validate "' sciezkaAhk '"'
        }
        return (RunWait(cmd, , "Hide") = 0)
    } catch {
        return false
    }
}

UsunUszkodzonyCoreAhk(sciezka) {
    if (sciezka = "" || !FileExist(sciezka)) {
        return
    }
    try {
        FileSetAttrib("-H-S-R", sciezka)
    }
    try {
        FileDelete(sciezka)
    }
}

UruchomNowszySkryptJesliIstnieje() {
    global APP_VERSION
    if !A_IsCompiled {
        return false
    }
    najWersja := APP_VERSION, najPlik := ""
    foldery := [A_ScriptDir]
    lokalApp := EnvGet("LOCALAPPDATA") "\Promo Codes Finder"
    if (StrLower(lokalApp) != StrLower(A_ScriptDir) && DirExist(lokalApp)) {
        foldery.Push(lokalApp)
    }

    for kat in foldery {
        kandydaci := [kat "\.pcf_core.ahk"]
        Loop Files, kat "\*Promo Codes Finder*.ahk" {
            kandydaci.Push(A_LoopFileFullPath)
        }
        for plik in kandydaci {
            if !FileExist(plik) {
                continue
            }
            ver := OdczytajWersjeZPlikuAhk(plik)
            if (ver != "" && PorownajWersjeSemver(ver, najWersja) > 0) {
                if !WalidujSkryptAhk(plik) {
                    if (SubStr(StrLower(plik), -12) = "\.pcf_core.ahk") {
                        UsunUszkodzonyCoreAhk(plik)
                    }
                    continue
                }
                najWersja := ver, najPlik := plik
            }
        }
    }
    if (najPlik = "") {
        return false
    }
    argStr := ""
    for arg in A_Args {
        argStr .= ' "' StrReplace(arg, '"', '""') '"'
    }
    try {
        Run('"' A_ScriptFullPath '" /script "' najPlik '"' argStr)
        return true
    }
    return false
}

ObsluzIstniejaceInstancje() {
    global APP_NAME, APP_TITLE, startWTray
    staryStan := DetectHiddenWindows(true)
    mojPid := ProcessExist()
    znalezionoTaSama := 0
    starePidy := []
    try {
        for hwnd in WinGetList("ahk_class AutoHotkeyGUI") {
            pid := 0
            try pid := WinGetPID(hwnd)
            if (!pid || pid = mojPid)
                continue
            tytul := ""
            try tytul := WinGetTitle(hwnd)
            if (InStr(tytul, APP_NAME) != 1)
                continue
            if (tytul = APP_TITLE)
                znalezionoTaSama := hwnd
            else {
                try PostMessage(0x070A, 0, 0, , hwnd)
                starePidy.Push(pid)
            }
        }
    } finally {
        DetectHiddenWindows(staryStan)
    }
    if (starePidy.Length > 0) {
        Sleep 180
        for pid in starePidy {
            if ProcessExist(pid) {
                try ProcessClose(pid)
            }
        }
        Sleep 120
    }
    if znalezionoTaSama {
        if !startWTray {
            try PostMessage(0x0709, 0, 0, , znalezionoTaSama)
        }
        return true
    }
    return false
}

ZnajdzAhk2Exe() {
    pfDir := (A_ProgramFiles != "") ? A_ProgramFiles : EnvGet("ProgramFiles")
    pf86Dir := EnvGet("ProgramFiles(x86)")
    localApp := EnvGet("LOCALAPPDATA")
    kandydaci := [
        pfDir "\AutoHotkey\Compiler\Ahk2Exe.exe",
        pf86Dir "\AutoHotkey\Compiler\Ahk2Exe.exe",
        localApp "\Programs\AutoHotkey\Compiler\Ahk2Exe.exe"
    ]
    for root in ["HKLM\SOFTWARE\AutoHotkey", "HKCU\SOFTWARE\AutoHotkey"] {
        try {
            dir := Trim(RegRead(root, "InstallDir"), '" \')
            if (dir != "")
                kandydaci.Push(dir "\Compiler\Ahk2Exe.exe")
        }
    }
    for p in kandydaci {
        if (p != "" && FileExist(p))
            return p
    }
    return ""
}

ZnajdzAutoHotkeyV2() {
    pfDir := (A_ProgramFiles != "") ? A_ProgramFiles : EnvGet("ProgramFiles")
    pf86Dir := EnvGet("ProgramFiles(x86)")
    localApp := EnvGet("LOCALAPPDATA")
    kandydaci := [
        pfDir "\AutoHotkey\v2\AutoHotkey64.exe",
        localApp "\Programs\AutoHotkey\v2\AutoHotkey64.exe",
        pf86Dir "\AutoHotkey\v2\AutoHotkey64.exe",
        pfDir "\AutoHotkey\v2\AutoHotkey32.exe"
    ]
    for root in ["HKLM\SOFTWARE\AutoHotkey", "HKCU\SOFTWARE\AutoHotkey"] {
        try {
            dir := Trim(RegRead(root, "InstallDir"), '" \')
            if (dir != "")
                kandydaci.Push(dir "\v2\AutoHotkey64.exe", dir "\AutoHotkey64.exe")
        }
    }
    for p in kandydaci {
        if (p != "" && FileExist(p))
            return p
    }
    return ""
}

CzyFolderZapisywalny(kat) {
    try {
        testPlik := kat "\._pcf_probe_" A_TickCount
        hFile := DllCall("CreateFileW", "wstr", testPlik, "uint", 0x40000000, "uint", 7, "ptr", 0, "uint", 2, "uint", 0x04000100, "ptr", 0, "ptr")
        if (hFile && hFile != -1) {
            DllCall("CloseHandle", "ptr", hFile)
            return true
        }
    }
    return false
}


NaprawSkrotyAplikacji() {
    global APP_NAME, ikonaSciezka
    hostExe := PobierzSciezkeHostExe()
    celSciezka := (hostExe != "") ? hostExe : A_ScriptFullPath
    SplitPath(celSciezka, , &celKat)
    ikona := (ikonaSciezka != "" && FileExist(ikonaSciezka)) ? ikonaSciezka : ((hostExe != "") ? hostExe : "")
    try {
        FileCreateShortcut(celSciezka, A_Desktop "\" APP_NAME ".lnk", celKat, "", APP_NAME, ikona)
        smDir := A_Programs "\" APP_NAME
        DirCreate(smDir)
        FileCreateShortcut(celSciezka, smDir "\" APP_NAME ".lnk", celKat, "", APP_NAME, ikona)
        SynchronizujAutostart()
        LogujZdarzenie("OK", "Zaktualizowano skróty (Pulpit, Menu Start)")
        UstawStatusBazy("Skróty na Pulpicie i w Menu Start zostały odświeżone", 0xFF34D399)
        PokazHUD("Odświeżono skróty aplikacji", 0xFF34D399)
    } catch as err {
        LogujZdarzenie("ERR", "Błąd tworzenia skrótów: " err.Message)
    }
}

OdinstalujAplikacjeZGUI() {
    global okno, APP_NAME, regUstawienia, zapisanoPrzyWyjsciu
    odp := MsgBox("Czy na pewno chcesz całkowicie odinstalować " APP_NAME "?`n`nZostaną usunięte: skróty (Pulpit, Menu Start), ustawienia w rejestrze oraz folder aplikacji.", "Odinstaluj " APP_NAME, "YesNo Icon! 262144")
    if (odp != "Yes")
        return

    SetTimer(SprawdzFolderAktualizacji, 0)
    SetTimer(ZapiszUstawienia, 0)
    ZatrzymajZadania()

    try FileDelete(A_Desktop "\" APP_NAME ".lnk")
    try FileDelete(EnvGet("USERPROFILE") "\Desktop\" APP_NAME ".lnk")
    try FileDelete(A_Startup "\Promo_Codes_Finder.lnk")
    try RegDelete("HKCU\Software\Microsoft\Windows\CurrentVersion\Run", "Promo_Codes_Finder")
    try DirDelete(A_Programs "\" APP_NAME, true)
    try RegDeleteKey(regUstawienia)

    zapisanoPrzyWyjsciu := true
    appDir := EnvGet("LOCALAPPDATA") "\" APP_NAME
    if DirExist(appDir) {
        try Run(A_ComSpec ' /c "ping -n 3 127.0.0.1 >nul & rmdir /S /Q "' appDir '" >nul 2>&1"', EnvGet("TEMP"), "Hide")
    }

    try okno.Hide()
    A_IconHidden := true
    ExitApp()
}

WybierzFolderAktualizacjiGUI() {
    global regUstawienia, nazwaFolderuUpdate, folderAktualizacji, ostatniSprawdzonyPlik
    startKat := DirExist(folderAktualizacji) ? folderAktualizacji : (EnvGet("USERPROFILE") "\Downloads")
    wybrany := DirSelect("*" startKat, 3, "Wybierz folder z aktualizacjami Promo Codes Finder (lub folder nadrzędny)")
    if (wybrany = "")
        return
    wybrany := RTrim(wybrany, "\")
    if RegExMatch(wybrany, "^[A-Za-z]:$") {
        finalDir := wybrany "\" nazwaFolderuUpdate
    } else {
        SplitPath(wybrany, &ostatniSeg)
        finalDir := (StrLower(ostatniSeg) = StrLower(nazwaFolderuUpdate)) ? wybrany : (wybrany "\" nazwaFolderuUpdate)
    }
    try DirCreate(finalDir)
    try RegWrite(finalDir, "REG_SZ", regUstawienia, "FolderAktualizacji")
    folderAktualizacji := finalDir
    ostatniSprawdzonyPlik := ""
    LogujZdarzenie("OK", "Ustawiono folder aktualizacji: " finalDir)
    UstawStatusBazy("Folder aktualizacji: " finalDir, 0xFF34D399)
    PokazHUD("Zapisano folder aktualizacji", 0xFF34D399)
    SetTimer(() => SprawdzFolderAktualizacji(true), -400)
}

CzyPlikGotowyDoOdczytu(sciezka) {
    try {
        if (!FileExist(sciezka) || FileGetSize(sciezka) <= 0)
            return false
        f := FileOpen(sciezka, "r -w")
        if !f
            return false
        f.Close()
        return true
    }
    return false
}

PrzelaczZrodloAktualizacji() {
    global GITHUB_REPO, optUpdateZrodlo, ostatniCheckGitHubTick
    AnulujZapytanieGitHubAsync()
    optUpdateZrodlo := (optUpdateZrodlo = "github") ? "zip" : "github"
    ostatniCheckGitHubTick := 0
    OdtworzDzwiekUI(optUpdateZrodlo = "github" ? "on" : "off")
    OdswiezMenuTray()
    ZaplanujZapisUstawien()
    pal := PobierzPaleteMotywu()
    if (optUpdateZrodlo = "github") {
        LogujZdarzenie("OK", "Źródło aktualizacji: GitHub (" GITHUB_REPO " — stałe repo) + lokalne Pobrane")
        UstawStatusBazy("Aktualizacje: GitHub (" GITHUB_REPO ") + lokalne Pobrane", pal.accent2)
        PokazHUD("Aktualizacje: GitHub + Pobrane", pal.accent2)
    } else {
        LogujZdarzenie("OK", "Źródło aktualizacji: lokalny folder aktualizacji + Pobrane")
        UstawStatusBazy("Aktualizacje: lokalny folder ZIP + Pobrane", pal.accent1)
        PokazHUD("Aktualizacje: tylko lokalnie (ZIP)", pal.accent1)
    }
}

AnulujZapytanieGitHubAsync() {
    global ghAsyncReq, ghAsyncGen, ghAsyncFaza
    SetTimer(SprawdzGitHubAsync, 0)
    ghAsyncGen += 1
    if IsObject(ghAsyncReq) {
        try {
            ghAsyncReq.Abort()
        }
        ghAsyncReq := 0
    }
    ghAsyncFaza := ""
}

SkanujLokalnePaczkiAktualizacji(&outPlik, &outWersja) {
    global APP_VERSION, regUstawienia, nazwaFolderuUpdate, folderAktualizacji, ostatniSprawdzonyPlik
    outPlik := ""
    outWersja := APP_VERSION

    regFolder := ""
    try regFolder := Trim(RegRead(regUstawienia, "FolderAktualizacji"))
    if (regFolder != "" && regFolder != folderAktualizacji) {
        folderAktualizacji := regFolder
        ostatniSprawdzonyPlik := ""
    }

    zrodla := []
    if (folderAktualizacji != "" && DirExist(folderAktualizacji)) {
        zrodla.Push({ dir: folderAktualizacji, rec: true })
    } else {
        dom := EnvGet("USERPROFILE") "\Downloads\" nazwaFolderuUpdate
        if DirExist(dom) {
            folderAktualizacji := dom
            zrodla.Push({ dir: dom, rec: true })
        }
    }

    pobrane := EnvGet("USERPROFILE") "\Downloads"
    if (pobrane != "" && DirExist(pobrane) && StrLower(RTrim(pobrane, "\")) != StrLower(RTrim(folderAktualizacji, "\"))) {
        zrodla.Push({ dir: pobrane, rec: false })
    }

    jestAdminAkt := (APP_EDITION = "Admin")
    najPrio := 0
    najAdmin := false
    for z in zrodla {
        tryb := z.rec ? "R" : ""
        Loop Files, z.dir "\*.exe", tryb {
            if (!CzyPasujeDoPaczkiAplikacji(A_LoopFileName) || InStr(StrLower(A_LoopFileName), "setup")) {
                continue
            }
            ver := WyciagnijWersjeZNazwy(A_LoopFileName)
            if (ver != "") {
                isAdm := CzyPaczkaAdmin(A_LoopFileName)
                porApp := PorownajWersjeSemver(ver, APP_VERSION)
                if !(porApp > 0 || (porApp = 0 && isAdm && !jestAdminAkt)) {
                    continue
                }
                porBest := (outPlik = "") ? 1 : PorownajWersjeSemver(ver, outWersja)
                if (porBest > 0 || (porBest = 0 && isAdm && !najAdmin) || (porBest = 0 && isAdm = najAdmin && 3 > najPrio)) {
                    outWersja := ver, outPlik := A_LoopFileFullPath, najPrio := 3, najAdmin := isAdm
                }
            }
        }
        Loop Files, z.dir "\*.zip", tryb {
            if !CzyPasujeDoPaczkiAplikacji(A_LoopFileName) {
                continue
            }
            ver := WyciagnijWersjeZNazwy(A_LoopFileName)
            if (ver != "") {
                isAdm := CzyPaczkaAdmin(A_LoopFileName)
                porApp := PorownajWersjeSemver(ver, APP_VERSION)
                if !(porApp > 0) {
                    continue
                }
                porBest := (outPlik = "") ? 1 : PorownajWersjeSemver(ver, outWersja)
                if (porBest > 0 || (porBest = 0 && isAdm && !najAdmin) || (porBest = 0 && isAdm = najAdmin && 2 > najPrio)) {
                    outWersja := ver, outPlik := A_LoopFileFullPath, najPrio := 2, najAdmin := isAdm
                }
            }
        }
        Loop Files, z.dir "\*.ahk", tryb {
            if !CzyPasujeDoPaczkiAplikacji(A_LoopFileName) {
                continue
            }
            ver := WyciagnijWersjeZNazwy(A_LoopFileName)
            if (ver = "") {
                ver := OdczytajWersjeZPlikuAhk(A_LoopFileFullPath)
            }
            if (ver != "") {
                isAdm := CzyPaczkaAdmin(A_LoopFileName)
                porApp := PorownajWersjeSemver(ver, APP_VERSION)
                if !(porApp > 0) {
                    continue
                }
                porBest := (outPlik = "") ? 1 : PorownajWersjeSemver(ver, outWersja)
                if (porBest > 0 || (porBest = 0 && isAdm && !najAdmin) || (porBest = 0 && isAdm = najAdmin && 1 > najPrio)) {
                    outWersja := ver, outPlik := A_LoopFileFullPath, najPrio := 1, najAdmin := isAdm
                }
            }
        }
    }
    return (outPlik != "")
}

SprawdzAktualizacje(recznie := false) {
    global optAutoUpdate, optUpdateZrodlo, autoUpdateWToku, updAnimTryb, ghAsyncFaza, ostatniSprawdzonyPlik
    if (!recznie && !optAutoUpdate) {
        return
    }
    if (autoUpdateWToku || updAnimTryb = "check" || updAnimTryb = "found" || ghAsyncFaza != "") {
        if recznie {
            OdtworzDzwiekUI("click")
            UstawStatusBazy("Sprawdzanie / aktualizacja już trwa...", PobierzPaleteMotywu().accent2)
        }
        return
    }

    ; Zawsze najpierw sprawdź lokalny folder aktualizacji oraz katalog Pobrane (Downloads)!
    lokPlik := "", lokVer := ""
    if SkanujLokalnePaczkiAktualizacji(&lokPlik, &lokVer) {
        if ((recznie || lokPlik != ostatniSprawdzonyPlik) && CzyPlikGotowyDoOdczytu(lokPlik)) {
            SprawdzFolderAktualizacji(recznie)
            return
        }
    }

    if (optUpdateZrodlo = "zip") {
        SprawdzFolderAktualizacji(recznie)
    } else {
        SprawdzGitHubAktualizacje(recznie)
    }
}

SprawdzGitHubAktualizacje(recznie := false) {
    global APP_VERSION, GITHUB_REPO, autoUpdateWToku, updAnimTryb, updAnimT, updAnimPhase
    global ghAsyncFaza, ostatniCheckGitHubTick, ostatniManualGhTick, oknoOtwarte, oknoZminimalizowane, ostatniInterwalAnim

    if (autoUpdateWToku || updAnimTryb = "check" || updAnimTryb = "found" || ghAsyncFaza != "") {
        if recznie {
            OdtworzDzwiekUI("click")
            UstawStatusBazy("Sprawdzanie / aktualizacja z GitHub już trwa...", PobierzPaleteMotywu().accent2)
            PokazHUD("Sprawdzanie GitHub już trwa...", PobierzPaleteMotywu().accent2)
        }
        return
    }

    ; Automatyczne sprawdzanie w tle maks. co 15 min, ręczne maks. co 5 s
    if (!recznie && ostatniCheckGitHubTick > 0 && (A_TickCount - ostatniCheckGitHubTick < 900000)) {
        return
    }
    if (recznie && ostatniManualGhTick > 0 && (A_TickCount - ostatniManualGhTick < 5000)) {
        PokazHUD("Odczekaj chwilę przed kolejnym sprawdzeniem", PobierzPaleteMotywu().accent2)
        return
    }
    if recznie {
        ostatniManualGhTick := A_TickCount
    }

    repo := GITHUB_REPO

    ostatniCheckGitHubTick := A_TickCount
    if recznie {
        OdtworzDzwiekUI("check")
        updAnimTryb := "check", updAnimT := 0.0, updAnimPhase := 0.0
        UstawStatusBazy("Sprawdzanie GitHub (" repo ")...", PobierzPaleteMotywu().accent2)
        if (oknoOtwarte && !oknoZminimalizowane && ostatniInterwalAnim != 7) {
            ostatniInterwalAnim := 7
            SetTimer(AnimTick, 7)
        }
    }
    WyslijZapytanieGitHubAsync("release", "https://api.github.com/repos/" repo "/releases/latest", recznie)
}

WyslijZapytanieGitHubAsync(faza, url, recznie := false) {
    global APP_VERSION, ghAsyncReq, ghAsyncGen, ghAsyncStart, ghAsyncFaza, ghAsyncRecznie
    AnulujZapytanieGitHubAsync()
    if !CzyHostGitHubAktualizacji(url) {
        ZakonczBladGitHub(recznie, "Zablokowano niedozwolony host/protokół aktualizacji (wymagany oficjalny GitHub HTTPS)")
        return false
    }
    try {
        req := ComObject("WinHttp.WinHttpRequest.5.1")
        if (faza = "download") {
            req.SetTimeouts(5000, 8000, 15000, 45000)
        } else {
            req.SetTimeouts(3000, 4000, 5000, 8000)
        }
        try {
            req.Option[9] := 0x00002800
        } catch {
            try {
                req.Option[9] := 0x00000800
            }
        }
        try {
            req.Option[6] := true
        }
        req.Open("GET", url, true)
        req.SetRequestHeader("User-Agent", "Promo-Codes-Finder/" APP_VERSION)
        req.SetRequestHeader("Cache-Control", "no-store")
        if (faza = "release") {
            req.SetRequestHeader("Accept", "application/vnd.github+json")
        }
        req.Send()

        ghAsyncGen += 1
        ghAsyncReq := req
        ghAsyncStart := A_TickCount
        ghAsyncFaza := faza
        ghAsyncRecznie := recznie
        SetTimer(SprawdzGitHubAsync, 50)
        return true
    } catch as err {
        ghAsyncFaza := ""
        ZakonczBladGitHub(recznie, "Błąd połączenia z GitHub: " err.Message)
        return false
    }
}

ZakonczBladGitHub(recznie, komunikat) {
    global updAnimTryb, updAnimT
    updAnimTryb := "", updAnimT := 0.0
    if recznie {
        OdtworzDzwiekUI("warn")
        LogujZdarzenie("WARN", komunikat)
        UstawStatusBazy(komunikat, 0xFFFBBF24)
        PokazHUD("GitHub: brak nowszego wydania lub błąd sieci", 0xFFFBBF24)
    }
}

SprawdzGitHubAsync() {
    global APP_VERSION, GITHUB_REPO, ghAsyncReq, ghAsyncGen, ghAsyncStart, ghAsyncFaza, ghAsyncRecznie
    global ghAsyncVer, ghAsyncUrl, ghAsyncExt, ghAsyncSha256, updAnimTryb, updAnimT, updOczekujacyPlik, updOczekujacaWersja
    global oknoOtwarte, oknoZminimalizowane, ostatniInterwalAnim

    req := ghAsyncReq, faza := ghAsyncFaza, rec := ghAsyncRecznie, gen := ghAsyncGen
    if (!IsObject(req) || faza = "") {
        SetTimer(SprawdzGitHubAsync, 0)
        return
    }
    maxMs := (faza = "download") ? 50000 : 12000
    gotowe := false
    try {
        gotowe := req.WaitForResponse(0)
    } catch as err {
        AnulujZapytanieGitHubAsync()
        if (faza = "release") {
            repoFb := GITHUB_REPO
            if (repoFb != "") {
                WyslijZapytanieGitHubAsync("manifest", "https://raw.githubusercontent.com/" repoFb "/main/version.json", rec)
                return
            }
        }
        ZakonczBladGitHub(rec, "Błąd połączenia z GitHub: " err.Message)
        return
    }
    if !gotowe {
        if (A_TickCount - ghAsyncStart > maxMs) {
            AnulujZapytanieGitHubAsync()
            ZakonczBladGitHub(rec, "Przekroczono czas oczekiwania na odpowiedź GitHub")
        }
        return
    }

    SetTimer(SprawdzGitHubAsync, 0)
    ghAsyncReq := 0, ghAsyncFaza := ""
    if (gen != ghAsyncGen) {
        return
    }
    status := 0
    try {
        status := req.Status
    } catch {
        ZakonczBladGitHub(rec, "Błąd odczytu statusu odpowiedzi GitHub")
        return
    }

    pal := PobierzPaleteMotywu()
    repo := GITHUB_REPO

    if (faza = "release") {
        if (status = 200) {
            body := WyciagnijTekstUTF8ZResponse(req, 350000)
            rObj := JsonParse(body)
            if (IsObject(rObj) && (rObj is Map)) {
                tagRaw := JsonValStr(rObj, "tag_name")
                tagVer := WyciagnijWersjeZNazwy(tagRaw)
                if (tagVer != "") {
                    if (PorownajWersjeSemver(tagVer, APP_VERSION) <= 0) {
                        if rec {
                            updAnimTryb := "done", updAnimT := 0.0
                            OdtworzDzwiekUI("preset")
                            LogujZdarzenie("OK", "GitHub (" repo "): masz najnowszą wersję (v" APP_VERSION ")")
                            UstawStatusBazy("GitHub: masz już najnowszą wersję • v" APP_VERSION, pal.autoAccent)
                            PokazHUD("GitHub: najnowsza wersja (v" APP_VERSION ")", pal.autoAccent)
                        } else {
                            updAnimTryb := ""
                        }
                        return
                    }
                    bestUrl := "", bestExt := "", bestSha := "", bestPrio := 0
                    if (rObj.Has("assets") && (rObj["assets"] is Array)) {
                        for ast in rObj["assets"] {
                            if (!IsObject(ast) || !(ast is Map)) {
                                continue
                            }
                            aName := JsonValStr(ast, "name")
                            aUrl := JsonValStr(ast, "browser_download_url")
                            if (aName = "" || SubStr(StrLower(aUrl), 1, 8) != "https://") {
                                continue
                            }
                            aLow := StrLower(aName)
                            if (InStr(aLow, "setup") || !CzyPasujeDoPaczkiAplikacji(aName)) {
                                continue
                            }
                            if !CzyHostGitHubAktualizacji(aUrl) {
                                continue
                            }
                            aDig := StrLower(Trim(JsonValStr(ast, "digest")))
                            aSha := RegExMatch(aDig, "^sha256:([0-9a-f]{64})$", &mDig) ? mDig[1] : ""
                            if (SubStr(aLow, -4) = ".exe" && 3 > bestPrio) {
                                bestUrl := aUrl, bestExt := "exe", bestSha := aSha, bestPrio := 3
                            } else if (SubStr(aLow, -4) = ".zip" && 2 > bestPrio) {
                                bestUrl := aUrl, bestExt := "zip", bestSha := aSha, bestPrio := 2
                            } else if (SubStr(aLow, -4) = ".ahk" && 1 > bestPrio) {
                                bestUrl := aUrl, bestExt := "ahk", bestSha := aSha, bestPrio := 1
                            }
                        }
                    }
                    if (bestUrl != "") {
                        ghAsyncVer := tagVer, ghAsyncUrl := bestUrl, ghAsyncExt := bestExt, ghAsyncSha256 := bestSha
                        LogujZdarzenie("OK", "GitHub: znaleziono v" tagVer " — pobieram paczkę ." bestExt "...")
                        UstawStatusBazy("Pobieranie v" tagVer " z GitHub...", pal.accent2)
                        WyslijZapytanieGitHubAsync("download", bestUrl, rec)
                        return
                    }
                }
            }
        }
        WyslijZapytanieGitHubAsync("manifest", "https://raw.githubusercontent.com/" repo "/main/version.json", rec)
        return
    }

    if (faza = "manifest") {
        if (status != 200) {
            ZakonczBladGitHub(rec, "GitHub (" repo "): brak wydania (HTTP " status ") — sprawdź repo lub przełącz na ZIP")
            return
        }
        body := WyciagnijTekstUTF8ZResponse(req, 80000)
        mObj := JsonParse(body)
        if (!IsObject(mObj) || !(mObj is Map)) {
            ZakonczBladGitHub(rec, "GitHub (" repo "): nieprawidłowy plik version.json")
            return
        }
        mVer := WyciagnijWersjeZNazwy(JsonValStr(mObj, "version"))
        if (mVer = "") {
            ZakonczBladGitHub(rec, "GitHub (" repo "): brak numeru wersji w version.json")
            return
        }
        if (PorownajWersjeSemver(mVer, APP_VERSION) <= 0) {
            if rec {
                updAnimTryb := "done", updAnimT := 0.0
                OdtworzDzwiekUI("preset")
                LogujZdarzenie("OK", "GitHub (" repo "): masz najnowszą wersję (v" APP_VERSION ")")
                UstawStatusBazy("GitHub: masz już najnowszą wersję • v" APP_VERSION, pal.autoAccent)
                PokazHUD("GitHub: najnowsza wersja (v" APP_VERSION ")", pal.autoAccent)
            } else {
                updAnimTryb := ""
            }
            return
        }
        dlUrl := JsonValStr(mObj, "download_url")
        if (dlUrl = "") {
            dlUrl := JsonValStr(mObj, "ahk_url")
        }
        if !CzyHostGitHubAktualizacji(dlUrl) {
            ZakonczBladGitHub(rec, "GitHub (" repo "): niedozwolony host lub brak HTTPS w version.json")
            return
        }
        mSha := StrLower(Trim(JsonValStr(mObj, "sha256")))
        if !RegExMatch(mSha, "^[0-9a-f]{64}$") {
            mSha := ""
        }
        uLow := StrLower(dlUrl)
        dlExt := RegExMatch(uLow, "\.exe(?:\?|$)") ? "exe" : (RegExMatch(uLow, "\.ahk(?:\?|$)") ? "ahk" : "zip")
        ghAsyncVer := mVer, ghAsyncUrl := dlUrl, ghAsyncExt := dlExt, ghAsyncSha256 := mSha
        LogujZdarzenie("OK", "GitHub: znaleziono v" mVer " — pobieram paczkę ." dlExt "...")
        UstawStatusBazy("Pobieranie v" mVer " z GitHub...", pal.accent2)
        WyslijZapytanieGitHubAsync("download", dlUrl, rec)
        return
    }

    if (faza = "download") {
        if (status != 200) {
            ZakonczBladGitHub(rec, "Błąd pobierania paczki z GitHub (HTTP " status ")")
            return
        }
        finalDlUrl := ""
        try finalDlUrl := Trim(String(req.Option[1]))
        if (finalDlUrl != "" && !CzyHostGitHubAktualizacji(finalDlUrl)) {
            ZakonczBladGitHub(rec, "Zablokowano przekierowanie aktualizacji poza oficjalne hosty GitHub HTTPS")
            return
        }
        pobranyPlik := A_Temp "\PCF_GH_v" ghAsyncVer "_" A_TickCount "." ghAsyncExt
        stream := 0
        try {
            stream := ComObject("ADODB.Stream")
            stream.Type := 1
            stream.Open()
            stream.Write(req.ResponseBody)
            stream.SaveToFile(pobranyPlik, 2)
        } catch as err {
            ZakonczBladGitHub(rec, "Błąd zapisu paczki z GitHub: " err.Message)
            return
        } finally {
            if IsObject(stream) {
                try {
                    stream.Close()
                }
            }
        }
        dlSz := FileExist(pobranyPlik) ? FileGetSize(pobranyPlik) : 0
        if (dlSz < 1024 || dlSz > 41943040) {
            try {
                FileDelete(pobranyPlik)
            }
            ZakonczBladGitHub(rec, "Pobrany plik z GitHub ma nieprawidłowy rozmiar (limit 40 MB)")
            return
        }
        if (ghAsyncSha256 != "") {
            calcSha := ObliczSha256Pliku(pobranyPlik)
            if (calcSha = "" || calcSha != ghAsyncSha256) {
                try {
                    FileDelete(pobranyPlik)
                }
                ZakonczBladGitHub(rec, "Odrzucono aktualizację: niezgodna suma kontrolna SHA-256!")
                return
            }
            LogujZdarzenie("OK", "Zweryfikowano integralność SHA-256 paczki v" ghAsyncVer)
        }

        updOczekujacyPlik := pobranyPlik
        updOczekujacaWersja := ghAsyncVer
        OdtworzDzwiekUI("update")
        LogujZdarzenie("OK", "Pobrano v" ghAsyncVer " z GitHub — uruchamiam instalację...")
        UstawStatusBazy("Pobrano v" ghAsyncVer " z GitHub — instaluję...", pal.autoAccent)
        PokazHUD("Aktualizowanie do v" ghAsyncVer " (GitHub)...", pal.accent2)

        if (oknoOtwarte && !oknoZminimalizowane) {
            updAnimTryb := "found", updAnimT := 0.0
            if (ostatniInterwalAnim != 7) {
                ostatniInterwalAnim := 7
                SetTimer(AnimTick, 7)
            }
            SetTimer(UruchomOczekujacaAktualizacje, -880)
        } else {
            SetTimer(UruchomOczekujacaAktualizacje, -250)
        }
    }
}

SprawdzFolderAktualizacji(recznie := false) {
    global optAutoUpdate, autoUpdateWToku, updAnimTryb, updAnimT, updAnimPhase
    global oknoOtwarte, oknoZminimalizowane, ostatniInterwalAnim
    if (!recznie && !optAutoUpdate)
        return
    if (autoUpdateWToku || updAnimTryb = "check" || updAnimTryb = "found") {
        if recznie {
            OdtworzDzwiekUI("click")
            UstawStatusBazy("Sprawdzanie / aktualizacja już trwa...", PobierzPaleteMotywu().accent2)
        }
        return
    }
    if recznie {
        OdtworzDzwiekUI("check")
        updAnimTryb := "check", updAnimT := 0.0, updAnimPhase := 0.0
        UstawStatusBazy("Sprawdzanie dostępności aktualizacji...", PobierzPaleteMotywu().accent2)
        if (oknoOtwarte && !oknoZminimalizowane && ostatniInterwalAnim != 7) {
            ostatniInterwalAnim := 7
            SetTimer(AnimTick, 7)
        }
        SetTimer(ZakonczFazeSprawdzaniaUpdate, -650)
        return
    }
    WykonajSkanAktualizacji(false)
}

ZakonczFazeSprawdzaniaUpdate() {
    WykonajSkanAktualizacji(true)
}

WykonajSkanAktualizacji(recznie := false) {
    global APP_NAME, APP_VERSION, folderAktualizacji, ostatniSprawdzonyPlik, autoUpdateWToku
    global updAnimTryb, updAnimT, updOczekujacyPlik, updOczekujacaWersja
    global oknoOtwarte, oknoZminimalizowane, ostatniInterwalAnim
    if autoUpdateWToku
        return
    pal := PobierzPaleteMotywu()

    najnowszyPlik := "", najnowszaWersja := ""
    SkanujLokalnePaczkiAktualizacji(&najnowszyPlik, &najnowszaWersja)

    if (najnowszyPlik = "") {
        PosprzatajStarePaczkiUpdate(true)
        if recznie {
            updAnimTryb := "done", updAnimT := 0.0
            OdtworzDzwiekUI("preset")
            edLbl := ""
            LogujZdarzenie("OK", "Aktualizacje lokalne: masz już najnowszą wersję (" APP_NAME " " APP_VERSION edLbl ")")
            UstawStatusBazy("Masz już najnowszą wersję • " APP_VERSION edLbl, pal.autoAccent)
            PokazHUD("Masz najnowszą wersję (" APP_VERSION edLbl ")", pal.autoAccent)
        } else {
            updAnimTryb := ""
        }
        return
    }

    if (!recznie && najnowszyPlik = ostatniSprawdzonyPlik)
        return

    if !CzyPlikGotowyDoOdczytu(najnowszyPlik) {
        updAnimTryb := "", updAnimT := 0.0
        if recznie {
            OdtworzDzwiekUI("warn")
            UstawStatusBazy("Paczka " najnowszaWersja " jeszcze się pobiera...", pal.accent2)
        }
        return
    }

    updOczekujacyPlik := najnowszyPlik
    updOczekujacaWersja := najnowszaWersja
    candEd := CzyPaczkaAdmin(najnowszyPlik) ? " (Admin)" : ""
    OdtworzDzwiekUI("update")
    LogujZdarzenie("OK", "Znaleziono aktualizację " APP_NAME " " najnowszaWersja candEd " — uruchamiam instalację...")
    UstawStatusBazy("Znaleziono " najnowszaWersja candEd " — przygotowywanie aktualizacji...", pal.autoAccent)
    PokazHUD("Aktualizowanie do " najnowszaWersja candEd "...", pal.accent2)

    if (oknoOtwarte && !oknoZminimalizowane) {
        updAnimTryb := "found", updAnimT := 0.0
        if (ostatniInterwalAnim != 7) {
            ostatniInterwalAnim := 7
            SetTimer(AnimTick, 7)
        }
        SetTimer(UruchomOczekujacaAktualizacje, -880)
    } else {
        SetTimer(UruchomOczekujacaAktualizacje, -250)
    }
}

UruchomOczekujacaAktualizacje() {
    global updOczekujacyPlik, updOczekujacaWersja, ostatniSprawdzonyPlik, autoUpdateWToku, updAnimTryb, updAnimT
    plik := updOczekujacyPlik, wer := updOczekujacaWersja
    if (plik = "" || wer = "") {
        updAnimTryb := "", updAnimT := 0.0
        return
    }
    autoUpdateWToku := true
    try {
        wynik := ZastosujAktualizacjeZPliku(plik, wer)
        if (wynik = "skip")
            ostatniSprawdzonyPlik := plik
    } finally {
        autoUpdateWToku := false, updAnimTryb := "", updAnimT := 0.0, updOczekujacyPlik := "", updOczekujacaWersja := ""
    }
}

PosprzatajStarePaczkiUpdate(loguj := false) {
    global APP_VERSION, folderAktualizacji
    if (folderAktualizacji = "" || !DirExist(folderAktualizacji))
        return 0
    usuniete := 0, stare := []
    Loop Files, folderAktualizacji "\*.zip", "R" {
        if !CzyPasujeDoPaczkiAplikacji(A_LoopFileName)
            continue
        ver := WyciagnijWersjeZNazwy(A_LoopFileName)
        if (ver != "" && PorownajWersjeSemver(ver, APP_VERSION) < 0)
            stare.Push(A_LoopFileFullPath)
    }
    for sc in stare {
        try {
            FileDelete(sc)
            usuniete += 1
        }
    }
    if (usuniete > 0 && loguj)
        LogujZdarzenie("OK", "Wyczyszczono stare paczki ZIP z folderu aktualizacji (" usuniete ")")
    return usuniete
}

PosprzatajSmieciPoUpdate() {
    global APP_VERSION
    Loop Files, A_Temp "\Promo_Codes_Finder_Update_*", "D" {
        try DirDelete(A_LoopFileFullPath, true)
    }
    Loop Files, A_Temp "\PCF_Verify_*", "D" {
        try DirDelete(A_LoopFileFullPath, true)
    }
    Loop Files, A_Temp "\PCF_Harvest_*", "D" {
        try DirDelete(A_LoopFileFullPath, true)
    }
    Loop Files, A_Temp "\PCF_Newsletter_*", "D" {
        try DirDelete(A_LoopFileFullPath, true)
    }
    Loop Files, A_Temp "\PCF_GH_*" {
        try FileDelete(A_LoopFileFullPath)
    }

    Loop Files, A_ScriptDir "\Promo Codes Finder *.ahk" {
        if (StrLower(A_LoopFileFullPath) = StrLower(A_ScriptFullPath)) {
            continue
        }
        ver := OdczytajWersjeZPlikuAhk(A_LoopFileFullPath)
        if (ver != "" && PorownajWersjeSemver(ver, APP_VERSION) < 0) {
            try FileDelete(A_LoopFileFullPath)
        }
    }

    for coreCand in [A_Desktop "\.pcf_core.ahk", EnvGet("LOCALAPPDATA") "\Promo Codes Finder\.pcf_core.ahk"] {
        if (!FileExist(coreCand) || StrLower(coreCand) = StrLower(A_ScriptFullPath)) {
            continue
        }
        cVer := OdczytajWersjeZPlikuAhk(coreCand)
        if (cVer = "" || PorownajWersjeSemver(cVer, APP_VERSION) < 0 || !WalidujSkryptAhk(coreCand)) {
            UsunUszkodzonyCoreAhk(coreCand)
        }
    }
}

SynchronizujAutostart() {
    global optAutostart, APP_NAME
    skrotLnk := A_Startup "\Promo_Codes_Finder.lnk"
    kluczRun := "HKCU\Software\Microsoft\Windows\CurrentVersion\Run"
    hostExe := PobierzSciezkeHostExe()
    ikona := ZnajdzPlikIkony()
    if (ikona = "" && hostExe != "")
        ikona := hostExe

    if optAutostart {
        utworzonoLnk := false
        try {
            if (hostExe != "") {
                SplitPath(hostExe, , &hostDir)
                FileCreateShortcut(hostExe, skrotLnk, hostDir, "/tray", APP_NAME, ikona)
            } else {
                FileCreateShortcut(A_AhkPath, skrotLnk, A_ScriptDir, '"' A_ScriptFullPath '" /tray', APP_NAME, ikona)
            }
            if FileExist(skrotLnk)
                utworzonoLnk := true
        }
        if utworzonoLnk {
            try RegDelete(kluczRun, "Promo_Codes_Finder")
        } else {
            komenda := (hostExe != "")
                ? ('"' hostExe '" /tray')
                : ('"' A_AhkPath '" "' A_ScriptFullPath '" /tray')
            try RegWrite(komenda, "REG_SZ", kluczRun, "Promo_Codes_Finder")
        }
    } else {
        try RegDelete(kluczRun, "Promo_Codes_Finder")
        if FileExist(skrotLnk) {
            try FileDelete(skrotLnk)
        }
    }
}

WyciagnijIkoneZExe(exePath, outIcoPath) {
    if (!FileExist(exePath))
        return false

    hMod := DllCall("LoadLibraryExW", "wstr", exePath, "ptr", 0, "uint", 0x00000002, "ptr")
    if !hMod
        return false

    znaleziono := false
    resIsInt := false
    resVal := 0

    EnumGrpCb(hM, lpType, lpName, lParam) {
        znaleziono := true
        if (lpName < 0x10000) {
            resIsInt := true
            resVal := lpName
        } else {
            resIsInt := false
            resVal := StrGet(lpName, "UTF-16")
        }
        return 0
    }

    cb := CallbackCreate(EnumGrpCb, "F", 4)
    try {
        DllCall("EnumResourceNamesW", "ptr", hMod, "uptr", 14, "ptr", cb, "ptr", 0)
        if !znaleziono
            return false

        hRes := resIsInt
            ? DllCall("FindResourceW", "ptr", hMod, "uptr", resVal, "uptr", 14, "ptr")
            : DllCall("FindResourceW", "ptr", hMod, "wstr", resVal, "uptr", 14, "ptr")
        if !hRes
            return false

        grpSize := DllCall("SizeofResource", "ptr", hMod, "ptr", hRes, "uint")
        hData := DllCall("LoadResource", "ptr", hMod, "ptr", hRes, "ptr")
        pGrp := hData ? DllCall("LockResource", "ptr", hData, "ptr") : 0
        if (!pGrp || grpSize < 6)
            return false

        idType := NumGet(pGrp, 2, "ushort")
        idCount := NumGet(pGrp, 4, "ushort")
        if (idType != 1 || idCount < 1 || grpSize < 6 + idCount * 14)
            return false

        wpisy := []
        totalData := 0
        Loop idCount {
            idx := A_Index - 1
            entryOff := 6 + idx * 14
            nID := NumGet(pGrp, entryOff + 12, "ushort")
            hIconRes := DllCall("FindResourceW", "ptr", hMod, "uptr", nID, "uptr", 3, "ptr")
            if !hIconRes
                continue
            iconSize := DllCall("SizeofResource", "ptr", hMod, "ptr", hIconRes, "uint")
            hIconData := DllCall("LoadResource", "ptr", hMod, "ptr", hIconRes, "ptr")
            pIcon := hIconData ? DllCall("LockResource", "ptr", hIconData, "ptr") : 0
            if (!pIcon || iconSize <= 0)
                continue
            wpisy.Push({ headPtr: pGrp + entryOff, pData: pIcon, size: iconSize })
            totalData += iconSize
        }

        if (wpisy.Length = 0)
            return false

        headerSize := 6 + wpisy.Length * 16
        outBuf := Buffer(headerSize + totalData, 0)
        NumPut("ushort", 0, "ushort", 1, "ushort", wpisy.Length, outBuf, 0)

        dataOff := headerSize
        for i, w in wpisy {
            dirOff := 6 + (i - 1) * 16
            DllCall("RtlMoveMemory", "ptr", outBuf.Ptr + dirOff, "ptr", w.headPtr, "uptr", 8)
            NumPut("uint", w.size, "uint", dataOff, outBuf, dirOff + 8)
            DllCall("RtlMoveMemory", "ptr", outBuf.Ptr + dataOff, "ptr", w.pData, "uptr", w.size)
            dataOff += w.size
        }

        f := FileOpen(outIcoPath, "w")
        if !f
            return false
        try {
            f.RawWrite(outBuf)
        } finally {
            f.Close()
        }
        return FileExist(outIcoPath) != ""
    } catch {
        return false
    } finally {
        if cb
            CallbackFree(cb)
        DllCall("FreeLibrary", "ptr", hMod)
    }
}

ZnajdzIkoneDoKompilacji(tempDir, hostExe) {
    global ICON_FILENAME
    ; 1. Ikona z paczki aktualizacji (jeśli jest)
    Loop Files, tempDir "\*.ico", "R" {
        return A_LoopFileFullPath
    }
    ; 2. Ikona obok pliku aplikacji lub w %LOCALAPPDATA%
    if (hostExe != "") {
        SplitPath(hostExe, , &hostDir)
        for cand in [hostDir "\" ICON_FILENAME, EnvGet("LOCALAPPDATA") "\Promo Codes Finder\" ICON_FILENAME] {
            if FileExist(cand)
                return cand
        }
        ; 3. Bezstratne wyciągnięcie bieżącej ikony bezpośrednio z działającego .exe
        wyciagnieta := tempDir "\preserved_icon.ico"
        if WyciagnijIkoneZExe(hostExe, wyciagnieta)
            return wyciagnieta
    }
    return ""
}

ZastosujAktualizacjeZPliku(sciezkaPliku, nowaWersja) {
    global APP_NAME, ICON_FILENAME, oknoOtwarte, oknoZminimalizowane, zapisanoPrzyWyjsciu, folderAktualizacji

    SplitPath(sciezkaPliku, , , &rawExt)
    ext := StrLower(rawExt)
    tempDir := A_Temp "\Promo_Codes_Finder_Update_" A_TickCount
    nowyAhk := "", nowyExe := "", nowaIco := ""

    try {
        DirCreate(tempDir)
        if (ext = "ahk") {
            nowyAhk := tempDir "\" APP_NAME " " nowaWersja ".ahk"
            FileCopy(sciezkaPliku, nowyAhk, true)
        } else if (ext = "exe") {
            nowyExe := tempDir "\" APP_NAME " " nowaWersja ".exe"
            FileCopy(sciezkaPliku, nowyExe, true)
        } else if (ext = "zip") {
            if !BezpiecznieRozpakujZip(sciezkaPliku, tempDir) {
                try DirDelete(tempDir, true)
                LogujZdarzenie("WARN", "Nie udało się rozpakować paczki " nowaWersja " (może jeszcze się pobiera)")
                return "retry"
            }
            Loop Files, tempDir "\*.ahk", "R" {
                if (nowyAhk = "" && CzyPasujeDoPaczkiAplikacji(A_LoopFileName)) {
                    nowyAhk := A_LoopFileFullPath
                }
            }
            Loop Files, tempDir "\*.exe", "R" {
                if (CzyPasujeDoPaczkiAplikacji(A_LoopFileName) && !InStr(StrLower(A_LoopFileName), "setup")) {
                    nowyExe := A_LoopFileFullPath
                    break
                }
            }
            Loop Files, tempDir "\*.ico", "R" {
                nowaIco := A_LoopFileFullPath
                break
            }
        } else {
            try DirDelete(tempDir, true)
            return "skip"
        }

        if (nowyAhk != "" && FileExist(nowyAhk)) {
            naglowek := ""
            try {
                naglowek := SubStr(FileRead(nowyAhk, "UTF-8"), 1, 200)
            }
            if !InStr(naglowek, "#Requires AutoHotkey v2") {
                try DirDelete(tempDir, true)
                LogujZdarzenie("WARN", "Plik .ahk z paczki " nowaWersja " nie jest poprawnym skryptem AHK v2")
                return "skip"
            }
            if !WalidujSkryptAhk(nowyAhk) {
                try DirDelete(tempDir, true)
                LogujZdarzenie("ERR", "Paczka " nowaWersja " nie przeszła walidacji składni AHK v2 — anulowano, aby nie uszkodzić aplikacji")
                PokazHUD("Błąd składni w paczce " nowaWersja " — pominięto", 0xFFF43F5E)
                return "skip"
            }
        }

        if (nowyExe = "" && (nowyAhk = "" || !FileExist(nowyAhk))) {
            try DirDelete(tempDir, true)
            LogujZdarzenie("WARN", "Wykryto paczkę " nowaWersja ", ale brak pliku aplikacji w środku")
            return "skip"
        }

        LogujZdarzenie("OK", "Aktualizacja do " nowaWersja " — przygotowuję pliki...")
        UstawStatusBazy("Instalowanie aktualizacji " nowaWersja "...", 0xFF34D399)
        if (oknoOtwarte && !oknoZminimalizowane)
            RenderUI()
        PokazHUD("Aktualizacja do " nowaWersja "...", 0xFF34D399)

        hostExe := PobierzSciezkeHostExe()
        psQ := (s) => "'" StrReplace(s, "'", "''") "'"
        mojPid := ProcessExist()
        ps := "try { Wait-Process -Id " mojPid " -Timeout 15 -ErrorAction SilentlyContinue } catch {}; Start-Sleep -Milliseconds 250; "

        celStartowy := ""
        celKat := ""
        if (hostExe != "") {
            SplitPath(hostExe, , &hostDir)
            zapisywalnyHost := CzyFolderZapisywalny(hostDir)
            celKat := zapisywalnyHost ? hostDir : (EnvGet("LOCALAPPDATA") "\" APP_NAME)
            try DirCreate(celKat)
            if (nowaIco != "" && FileExist(nowaIco)) {
                ps .= "Copy-Item -LiteralPath " psQ(nowaIco) " -Destination " psQ(celKat "\" ICON_FILENAME) " -Force -ErrorAction SilentlyContinue; "
            }


            celExe := celKat "\" APP_NAME " " nowaWersja ".exe"
            if (nowyExe != "" && FileExist(nowyExe) && (zapisywalnyHost || nowyAhk = "" || !FileExist(nowyAhk))) {
                ps .= "for ($i=0; $i -lt 8; $i++) { try { Copy-Item -LiteralPath " psQ(nowyExe) " -Destination " psQ(celExe) " -Force; break } catch { Start-Sleep -Milliseconds 350 } }; "
                ps .= "foreach ($cp in @(" psQ(celKat "\.pcf_core.ahk") ", ([Environment]::GetFolderPath('Desktop') + '\.pcf_core.ahk'))) { if (Test-Path -LiteralPath $cp) { try { [System.IO.File]::SetAttributes($cp, 'Normal') } catch {}; Remove-Item -LiteralPath $cp -Force -ErrorAction SilentlyContinue } }; "
                ps .= "Get-ChildItem -LiteralPath " psQ(celKat) " -Filter 'Promo Codes Finder *.ahk' -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue; "
                if (StrLower(celExe) != StrLower(hostExe))
                    ps .= "Remove-Item -LiteralPath " psQ(hostExe) " -Force -ErrorAction SilentlyContinue; "
                celStartowy := celExe
                ps .= "Start-Process -FilePath " psQ(celExe) " -ArgumentList '/reload'; "
            } else {
                ahk2exe := ZnajdzAhk2Exe(), ahkBase := ZnajdzAutoHotkeyV2(), zbudowano := false
                if (ahk2exe != "" && zapisywalnyHost && nowyAhk != "" && FileExist(nowyAhk)) {
                    tempExe := tempDir "\pcf_new.exe"
                    ikonaPath := ZnajdzIkoneDoKompilacji(tempDir, hostExe)
                    cmdComp := '"' ahk2exe '" /in "' nowyAhk '" /out "' tempExe '"'
                    if (ahkBase != "")
                        cmdComp .= ' /base "' ahkBase '"'
                    if (ikonaPath != "" && FileExist(ikonaPath))
                        cmdComp .= ' /icon "' ikonaPath '"'
                    try RunWait(cmdComp, , "Hide")
                    if FileExist(tempExe) {
                        ps .= "for ($i=0; $i -lt 8; $i++) { try { Copy-Item -LiteralPath " psQ(tempExe) " -Destination " psQ(celExe) " -Force; break } catch { Start-Sleep -Milliseconds 350 } }; "
                        ps .= "foreach ($cp in @(" psQ(celKat "\.pcf_core.ahk") ", ([Environment]::GetFolderPath('Desktop') + '\.pcf_core.ahk'))) { if (Test-Path -LiteralPath $cp) { try { [System.IO.File]::SetAttributes($cp, 'Normal') } catch {}; Remove-Item -LiteralPath $cp -Force -ErrorAction SilentlyContinue } }; "
                        ps .= "Get-ChildItem -LiteralPath " psQ(celKat) " -Filter 'Promo Codes Finder *.ahk' -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue; "
                        if (StrLower(celExe) != StrLower(hostExe))
                            ps .= "Remove-Item -LiteralPath " psQ(hostExe) " -Force -ErrorAction SilentlyContinue; "
                        celStartowy := celExe
                        ps .= "Start-Process -FilePath " psQ(celExe) " -ArgumentList '/reload'; "
                        zbudowano := true
                    }
                }
                if !zbudowano {
                    if (nowyAhk = "" || !FileExist(nowyAhk))
                        throw Error("Brak pliku .ahk do uruchomienia w trybie /script")
                    docAhk := celKat "\.pcf_core.ahk"
                    ps .= "if (Test-Path -LiteralPath " psQ(docAhk) ") { try { [System.IO.File]::SetAttributes(" psQ(docAhk) ", 'Normal') } catch {} }; "
                    ps .= "Copy-Item -LiteralPath " psQ(nowyAhk) " -Destination " psQ(docAhk) " -Force; "
                    ps .= "try { [System.IO.File]::SetAttributes(" psQ(docAhk) ", 'Hidden') } catch {}; "
                    ps .= "Get-ChildItem -LiteralPath " psQ(celKat) " -Filter 'Promo Codes Finder *.ahk' -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue; "
                    celStartowy := hostExe
                    ps .= "$q = [char]34; Start-Process -FilePath " psQ(hostExe) " -ArgumentList ('/script ' + $q + " psQ(docAhk) " + $q + ' /reload'); "
                }
            }
        } else {
            celKat := CzyFolderZapisywalny(A_ScriptDir) ? A_ScriptDir : (EnvGet("LOCALAPPDATA") "\" APP_NAME)
            try DirCreate(celKat)
            if (nowaIco != "" && FileExist(nowaIco)) {
                ps .= "Copy-Item -LiteralPath " psQ(nowaIco) " -Destination " psQ(celKat "\" ICON_FILENAME) " -Force -ErrorAction SilentlyContinue; "
            }

            if (nowyAhk = "" || !FileExist(nowyAhk)) {
                if (nowyExe = "" || !FileExist(nowyExe))
                    throw Error("Brak pliku aplikacji w paczce aktualizacji")
                celExeU := celKat "\" APP_NAME " " nowaWersja ".exe"
                ps .= "Copy-Item -LiteralPath " psQ(nowyExe) " -Destination " psQ(celExeU) " -Force; "
                ps .= "Remove-Item -LiteralPath " psQ(A_ScriptFullPath) " -Force -ErrorAction SilentlyContinue; "
                celStartowy := celExeU
                ps .= "Start-Process -FilePath " psQ(celExeU) " -ArgumentList '/reload'; "
            } else {
                docAhk := celKat "\" APP_NAME " " nowaWersja ".ahk"
                ps .= "Copy-Item -LiteralPath " psQ(nowyAhk) " -Destination " psQ(docAhk) " -Force; "
                if (StrLower(docAhk) != StrLower(A_ScriptFullPath))
                    ps .= "if (Test-Path -LiteralPath " psQ(docAhk) ") { Remove-Item -LiteralPath " psQ(A_ScriptFullPath) " -Force -ErrorAction SilentlyContinue }; "
                celStartowy := docAhk
                ps .= "$q = [char]34; Start-Process -FilePath " psQ(A_AhkPath) " -ArgumentList ($q + " psQ(docAhk) " + $q + ' /reload'); "
            }
        }

        if (celStartowy != "") {
            icoCel := celKat "\" ICON_FILENAME
            isExeCel := (SubStr(StrLower(celStartowy), -3) = ".exe")
            ps .= "$q = [char]34; $ws = New-Object -ComObject WScript.Shell; $ico = " psQ(icoCel) "; $hasIco = Test-Path -LiteralPath $ico; "
            ps .= "foreach ($lp in @(([Environment]::GetFolderPath('Desktop') + '\Promo Codes Finder.lnk'), ([Environment]::GetFolderPath('Programs') + '\Promo Codes Finder\Promo Codes Finder.lnk'), ([Environment]::GetFolderPath('Startup') + '\Promo_Codes_Finder.lnk'))) { "
            ps .= "if (Test-Path -LiteralPath $lp) { try { $s = $ws.CreateShortcut($lp); $isSt = $lp.ToLower().EndsWith('promo_codes_finder.lnk'); "
            ps .= (isExeCel
                ? "$s.TargetPath = " psQ(celStartowy) "; $s.Arguments = $(if ($isSt) { '/tray' } else { '' }); "
                : "$s.TargetPath = " psQ(A_AhkPath) "; $s.Arguments = $q + " psQ(celStartowy) " + $q + $(if ($isSt) { ' /tray' } else { '' }); ")
            ps .= "$s.WorkingDirectory = " psQ(celKat) "; "
            ps .= (isExeCel
                ? "if ($hasIco) { $s.IconLocation = $ico } else { $s.IconLocation = " psQ(celStartowy ",0") " }; "
                : "if ($hasIco) { $s.IconLocation = $ico }; ")
            ps .= "$s.Save() } catch {} } }; "
        }

        if (folderAktualizacji != "" && DirExist(folderAktualizacji)) {
            Loop Files, folderAktualizacji "\*.zip", "R" {
                if !CzyPasujeDoPaczkiAplikacji(A_LoopFileName)
                    continue
                vZ := WyciagnijWersjeZNazwy(A_LoopFileName)
                if (vZ != "" && PorownajWersjeSemver(vZ, nowaWersja) < 0)
                    ps .= "Remove-Item -LiteralPath " psQ(A_LoopFileFullPath) " -Force -ErrorAction SilentlyContinue; "
            }
        }
        ps .= "Start-Sleep -Milliseconds 400; Remove-Item -LiteralPath " psQ(tempDir) " -Recurse -Force -ErrorAction SilentlyContinue"
        updPsPath := tempDir "\apply_update.ps1"
        fUpdPs := FileOpen(updPsPath, "w", "UTF-8")
        fUpdPs.Write(ps)
        fUpdPs.Close()

        ZatrzymajZadania()
        zapisanoPrzyWyjsciu := true
        ZapiszUstawienia()
        Run('powershell.exe -NoProfile -WindowStyle Hidden -File "' updPsPath '"', , "Hide")
        ExitApp()
    } catch as err {
        try DirDelete(tempDir, true)
        LogujZdarzenie("ERR", "Błąd aktualizacji " nowaWersja ": " err.Message)
        UstawStatusBazy("Błąd aktualizacji " nowaWersja " — sprawdź konsolę", 0xFFF43F5E)
        PokazHUD("Błąd aktualizacji " nowaWersja, 0xFFF43F5E)
        return "retry"
    }
}
PosprzatajGrafike(*) {
    global gdipToken, gdipLoaded, memDC, memBM, memOldBM, pG, bgDC, bgBM, bgOldBM, pBgG, bgPrevDC, bgPrevBM, bgPrevOldBM
    global pSharedBrush, pSharedPen, pSharedPath, czcionki, formaty
    global pCardRightPath, pPreviewClipPath, pListClipPath, pConsoleClipPath, pLogoBmp, cursorSprite, hudGui
    global szybkiTimerAktywny, zapisanoPrzyWyjsciu, hWinIconSmall, hWinIconBig, aiOllamaProbeReq

    SetTimer(InicjalizujDzwiekiUIKrok, 0)
    SetTimer(ZakonczFazeSprawdzaniaUpdate, 0)
    SetTimer(UruchomOczekujacaAktualizacje, 0)
    SetTimer(PosprzatajStarePaczkiUpdate, 0)
    SetTimer(SprawdzOllamaAsyncStart, 0)
    SetTimer(TikProbeOllama, 0)
    SetTimer(TikTestuAI, 0)
    SetTimer(PokazOknoPlynnie, 0)
    SetTimer(SprawdzAktualizacje, 0)
    SetTimer(SprawdzFolderAktualizacji, 0)
    SetTimer(SprawdzGitHubAsync, 0)
    SetTimer(TikSkanowania, 0)
    SetTimer(TikWeryfikacji, 0)
    SetTimer(TikFeedbackAI, 0)
    SetTimer(TikNewsletterFill, 0)
    SetTimer(ZapiszUstawienia, 0)
    SetTimer(AnimTick, 0)
    SetTimer(HudTick, 0)

    AnulujZapytanieGitHubAsync()
    AnulujTestAI(false)
    AnulujFeedbackAI(false)
    if IsObject(aiOllamaProbeReq) {
        try {
            aiOllamaProbeReq.req.Abort()
        }
        aiOllamaProbeReq := 0
    }
    ZatrzymajZadania()
    AnulujWszystkieHttpSkanu()
    ZamknijSilnikAudioUI()
    if !zapisanoPrzyWyjsciu
        ZapiszUstawienia()

    if szybkiTimerAktywny {
        try DllCall("winmm\timeEndPeriod", "uint", 1)
        szybkiTimerAktywny := false
    }
    ZwolnijBuforHUD()
    if hudGui {
        try hudGui.Destroy()
        hudGui := 0
    }
    ZwolnijPodgladWeryfikacji()
    ZwolnijSpriteyPoswiaty()

    if pLogoBmp {
        try DllCall("gdiplus\GdipDisposeImage", "ptr", pLogoBmp)
    }
    if pSharedBrush {
        try DllCall("gdiplus\GdipDeleteBrush", "ptr", pSharedBrush)
    }
    if pSharedPen {
        try DllCall("gdiplus\GdipDeletePen", "ptr", pSharedPen)
    }
    if pSharedPath {
        try DllCall("gdiplus\GdipDeletePath", "ptr", pSharedPath)
    }
    if pCardRightPath {
        try DllCall("gdiplus\GdipDeletePath", "ptr", pCardRightPath)
    }
    if pPreviewClipPath {
        try DllCall("gdiplus\GdipDeletePath", "ptr", pPreviewClipPath)
    }
    if pListClipPath {
        try DllCall("gdiplus\GdipDeletePath", "ptr", pListClipPath)
    }
    if pConsoleClipPath {
        try DllCall("gdiplus\GdipDeletePath", "ptr", pConsoleClipPath)
    }

    for k, ptr in czcionki {
        if !ptr
            continue
        if (k = "family" || k = "semiFam" || k = "monoFam") {
            try DllCall("gdiplus\GdipDeleteFontFamily", "ptr", ptr)
        } else {
            try DllCall("gdiplus\GdipDeleteFont", "ptr", ptr)
        }
    }
    for _, ptr in formaty {
        if ptr {
            try DllCall("gdiplus\GdipDeleteStringFormat", "ptr", ptr)
        }
    }
    if pG {
        try DllCall("gdiplus\GdipDeleteGraphics", "ptr", pG)
    }
    if pBgG {
        try DllCall("gdiplus\GdipDeleteGraphics", "ptr", pBgG)
    }
    if memDC {
        if memOldBM {
            try DllCall("SelectObject", "ptr", memDC, "ptr", memOldBM)
        }
        if memBM {
            try DllCall("DeleteObject", "ptr", memBM)
        }
        try DllCall("DeleteDC", "ptr", memDC)
    }
    if bgDC {
        if bgOldBM {
            try DllCall("SelectObject", "ptr", bgDC, "ptr", bgOldBM)
        }
        if bgBM {
            try DllCall("DeleteObject", "ptr", bgBM)
        }
        try DllCall("DeleteDC", "ptr", bgDC)
    }
    if bgPrevDC {
        if bgPrevOldBM {
            try DllCall("SelectObject", "ptr", bgPrevDC, "ptr", bgPrevOldBM)
        }
        if bgPrevBM {
            try DllCall("DeleteObject", "ptr", bgPrevBM)
        }
        try DllCall("DeleteDC", "ptr", bgPrevDC)
    }
    if hWinIconSmall {
        try DllCall("DestroyIcon", "ptr", hWinIconSmall)
    }
    if hWinIconBig {
        try DllCall("DestroyIcon", "ptr", hWinIconBig)
    }
    if (gdipLoaded && gdipToken) {
        try DllCall("gdiplus\GdiplusShutdown", "ptr", gdipToken)
        gdipToken := 0, gdipLoaded := false
    }
}

; ============================================================
; NEWSLETTER / E-MAIL (DPAPI, ZERO HASLA, ZERO IMAP SCRAPING)
; ============================================================
MaskujEmail(em) {
    t := Trim(em)
    pos := InStr(t, "@")
    if (pos <= 1) {
        return "[UKRYTY_EMAIL]"
    }
    return SubStr(t, 1, 1) "***" SubStr(t, pos)
}

PobierzUrlWebmail(prov, customUrl := "") {
    switch StrLower(Trim(prov)) {
        case "gmail":   return "https://mail.google.com/"
        case "outlook": return "https://outlook.live.com/"
        case "wp":      return "https://poczta.wp.pl/"
        case "onet":    return "https://poczta.onet.pl/"
        case "interia": return "https://poczta.interia.pl/"
        case "proton":  return "https://mail.proton.me/"
        case "custom":
            cu := Trim(customUrl)
            if (cu != "" && CzyBezpiecznyPublicznyUrl(cu)) {
                return cu
            }
            return ""
    }
    return "https://mail.google.com/"
}

ZbudujSkryptNewsletterPS(workDir) {
    ps := ""
    ps .= "$ErrorActionPreference = 'SilentlyContinue'`n"
    ps .= "$WorkDir = '__WORKDIR__'`n"
    ps .= "$JobsPath = Join-Path $WorkDir 'nl_jobs.json'`n"
    ps .= "$StatePath = Join-Path $WorkDir 'nl_state.txt'`n"
    ps .= "$ConfirmFlag = Join-Path $WorkDir 'nl_confirm.flag'`n"
    ps .= "$CancelFlag = Join-Path $WorkDir 'nl_cancel.flag'`n"
    ps .= "$OtpFlag = Join-Path $WorkDir 'nl_otp.flag'`n"
    ps .= "$OtpPath = Join-Path $WorkDir 'nl_otp.txt'`n"
    ps .= "$RefreshFlag = Join-Path $WorkDir 'nl_refresh.flag'`n"
    ps .= "function Set-NlState([string]$s) { try { [IO.File]::WriteAllText($StatePath, $s, [Text.UTF8Encoding]::new($false)) } catch {} }`n"
    ps .= "if (-not (Test-Path -LiteralPath $JobsPath)) { Set-NlState 'ERR:no_jobs'; exit 1 }`n"
    ps .= "try {`n"
    ps .= "    $Jobs = Get-Content -LiteralPath $JobsPath -Raw -Encoding UTF8 | ConvertFrom-Json`n"
    ps .= "} finally {`n"
    ps .= "    Remove-Item -LiteralPath $JobsPath -Force -ErrorAction SilentlyContinue`n"
    ps .= "}`n"
    ps .= "$Port = Get-Random -Minimum 41000 -Maximum 48900`n"
    ps .= "$ProfDir = Join-Path $WorkDir 'prof'`n"
    ps .= "New-Item -ItemType Directory -Path $ProfDir -Force | Out-Null`n"
    ps .= "$BrowserArgs = @(`n"
    ps .= "    ('--remote-debugging-port=' + $Port),`n"
    ps .= "    ('--user-data-dir=' + $ProfDir),`n"
    ps .= "    '--no-first-run', '--no-default-browser-check', '--disable-notifications',`n"
    ps .= "    '--window-size=1200,820', 'about:blank'`n"
    ps .= ")`n"
    ps .= "$BrowserProc = $null; $Ws = $null; $CmdId = 0`n"
    ps .= "function Send-NlCdp([string]$method, $params = @{}) {`n"
    ps .= "    $script:CmdId++`n"
    ps .= "    $id = $script:CmdId`n"
    ps .= "    $payload = @{ id = $id; method = $method; params = $params } | ConvertTo-Json -Depth 8 -Compress`n"
    ps .= "    $bytes = [Text.Encoding]::UTF8.GetBytes($payload)`n"
    ps .= "    $ct = New-Object Threading.CancellationTokenSource(12000)`n"
    ps .= "    $Ws.SendAsync((New-Object 'ArraySegment[byte]' -ArgumentList @(,$bytes)), [Net.WebSockets.WebSocketMessageType]::Text, $true, $ct.Token).GetAwaiter().GetResult() | Out-Null`n"
    ps .= "    $buf = New-Object byte[] 65536`n"
    ps .= "    $ms = New-Object IO.MemoryStream`n"
    ps .= "    $deadline = [DateTime]::UtcNow.AddSeconds(12)`n"
    ps .= "    while ([DateTime]::UtcNow -lt $deadline) {`n"
    ps .= "        $ms.SetLength(0)`n"
    ps .= "        do {`n"
    ps .= "            $ctR = New-Object Threading.CancellationTokenSource(8000)`n"
    ps .= "            $res = $Ws.ReceiveAsync((New-Object 'ArraySegment[byte]' -ArgumentList @(,$buf)), $ctR.Token).GetAwaiter().GetResult()`n"
    ps .= "            $ms.Write($buf, 0, $res.Count)`n"
    ps .= "        } while (-not $res.EndOfMessage)`n"
    ps .= "        $txt = [Text.Encoding]::UTF8.GetString($ms.ToArray())`n"
    ps .= "        try { $obj = $txt | ConvertFrom-Json; if ($null -ne $obj.id -and [int]$obj.id -eq $id) { return $obj } } catch {}`n"
    ps .= "    }`n"
    ps .= "    return $null`n"
    ps .= "}`n"
    ps .= "function Eval-NlJs([string]$expr) {`n"
    ps .= "    $r = Send-NlCdp 'Runtime.evaluate' @{ expression = $expr; returnByValue = $true; awaitPromise = $false }`n"
    ps .= "    if ($r -and $r.result -and $r.result.result) { return $r.result.result.value }`n"
    ps .= "    return $null`n"
    ps .= "}`n"
    ps .= "$JsNlCookies = @'`n"
    ps .= "(function(){`n"
    ps .= "  var words=[`"zaakceptuj wszystkie`",`"akceptuję wszystkie`",`"zaakceptuj zgody`",`"akceptuję`",`"accept all`",`"zgadzam się`",`"allow all`"];`n"
    ps .= "  var btns=Array.from(document.querySelectorAll(`"#onetrust-accept-btn-handler,#CybotCookiebotDialogBodyLevelButtonLevelOptinAllowAll,[role=dialog] button,button`"));`n"
    ps .= "  for(var b of btns){ var t=(b.innerText||`"`").toLowerCase().trim(); if(t&&t.length<45&&(words.some(w=>t.includes(w))||t===`"zgoda`")){ try{b.click();return true;}catch(e){} } }`n"
    ps .= "  return false;`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "$JsNlCaptcha = @'`n"
    ps .= "(function(){`n"
    ps .= "  var t=(document.title+`" `"+(document.body?document.body.innerText.slice(0,2000):`"`")).toLowerCase();`n"
    ps .= "  return /(just a moment|verify you are human|checking your browser|nie jeste.*robotem|hcaptcha|recaptcha|access denied|cloudflare)/.test(t);`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "$JsNlFind = @'`n"
    ps .= "(function(){`n"
    ps .= "  var bad=/(login|logow|sign[- ]?in|konto|account|checkout|płatn|payment|zamów)/i;`n"
    ps .= "  var good=/(newsletter|subskryb|subscribe|rabat|zniżk|zapisz|biuletyn|e-mail|email|mail)/i;`n"
    ps .= "  var inps=Array.from(document.querySelectorAll(`"input[type=email],input[name*=email i],input[name*=mail i],input[name*=newsletter i],input[placeholder*=email i],input[placeholder*=e-mail i],input[placeholder*=mail i]`"));`n"
    ps .= "  for(var i of inps){`n"
    ps .= "    if(i.disabled||i.readOnly||i.type===`"hidden`") continue;`n"
    ps .= "    var r=i.getBoundingClientRect(); if(r.width<60||r.height<16) continue;`n"
    ps .= "    var ctx=((i.name||`"`")+`" `"+(i.id||`"`")+`" `"+(i.placeholder||`"`")+`" `"+((i.closest(`"form,section,footer,div`")||{}).innerText||`"`").slice(0,260)).toLowerCase();`n"
    ps .= "    if(bad.test(ctx)&&!good.test(ctx)) continue;`n"
    ps .= "    if(good.test(ctx)||i.type===`"email`"){`n"
    ps .= "      i.scrollIntoView({block:`"center`",behavior:`"instant`"}); i.focus(); i.click(); return true;`n"
    ps .= "    }`n"
    ps .= "  }`n"
    ps .= "  return false;`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "$JsNlFindOtp = @'`n"
    ps .= "(function(){`n"
    ps .= "  var bad=/(search|szukaj|pocztow|postal|zip|card|kart|cvv|telefon|phone|hasło|password|kupon|coupon|promo|voucher)/i;`n"
    ps .= "  var good=/(one-time|otp|verify|weryf|confirm|potwierd|token|pin|kod\s+z\s+mail|kod\s+aktyw|activation|newsletter)/i;`n"
    ps .= "  var inps=Array.from(document.querySelectorAll(`"input[autocomplete=one-time-code],input[type=text],input[type=number],input[type=tel],input:not([type])`"));`n"
    ps .= "  for(var i of inps){`n"
    ps .= "    if(i.disabled||i.readOnly) continue;`n"
    ps .= "    var r=i.getBoundingClientRect(); if(r.width<36||r.height<16) continue;`n"
    ps .= "    var ctx=((i.autocomplete||`"`")+`" `"+(i.name||`"`")+`" `"+(i.id||`"`")+`" `"+(i.placeholder||`"`")+`" `"+((i.closest(`"form,dialog,section,div`")||{}).innerText||`"`").slice(0,260)).toLowerCase();`n"
    ps .= "    if(bad.test(ctx)&&!good.test(ctx)) continue;`n"
    ps .= "    if(i.autocomplete===`"one-time-code`"||good.test(ctx)){`n"
    ps .= "      i.scrollIntoView({block:`"center`",behavior:`"instant`"}); i.focus(); i.click(); return true;`n"
    ps .= "    }`n"
    ps .= "  }`n"
    ps .= "  return false;`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "$JsNlOpenTrigger = @'`n"
    ps .= "(function(){`n"
    ps .= "  var els=Array.from(document.querySelectorAll(`"a,button,[role=button]`"));`n"
    ps .= "  for(var e of els){`n"
    ps .= "    var t=(e.innerText||e.getAttribute(`"aria-label`")||`"`").toLowerCase().replace(/\s+/g,`" `").trim();`n"
    ps .= "    if(t&&t.length<48&&/(newsletter|zapisz\s+się\s+na\s+newsletter|odbierz\s+rabat\s+za\s+newsletter)/.test(t)){`n"
    ps .= "      e.scrollIntoView({block:`"center`",behavior:`"instant`"}); try{e.click();return true;}catch(ex){}`n"
    ps .= "    }`n"
    ps .= "  }`n"
    ps .= "  return false;`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "$JsNlScanWelcomeCode = @'`n"
    ps .= "(function(){`n"
    ps .= "  var txt=(document.body?document.body.innerText:`"`");`n"
    ps .= "  var stop={JEST:1,ZOSTANIE:1,EXPIRES:1,RABAT:1,TUTAJ:1,YOUR:1,CODE:1,WILL:1,HERE:1,POLE:1,ADRES:1,WPISZ:1};`n"
    ps .= "  var m=txt.match(/(?:twój\s+kod|kod\s+rabatowy|kod\s+promocyjny|kod\s+powitalny|welcome\s+code|your\s+code|voucher\s+code)\s*[:\-–]?\s*([A-Z0-9][A-Z0-9_-]{3,24})/i);`n"
    ps .= "  if(!m) return `"`"; var c=m[1].toUpperCase(); return stop[c]?`"`":c;`n"
    ps .= "})()`n"
    ps .= "'@`n"
    ps .= "try {`n"
    ps .= "    Set-NlState 'STARTING'`n"
    ps .= "    $BrowserProc = Start-Process -FilePath $Jobs.browser -ArgumentList $BrowserArgs -PassThru`n"
    ps .= "    $wsUrl = ''`n"
    ps .= "    for ($i = 0; $i -lt 30; $i++) {`n"
    ps .= "        Start-Sleep -Milliseconds 350`n"
    ps .= "        try {`n"
    ps .= "            $list = Invoke-RestMethod -Uri ('http://127.0.0.1:' + $Port + '/json/list') -TimeoutSec 2`n"
    ps .= "            $pg = @($list | Where-Object { $_.type -eq 'page' -and $_.webSocketDebuggerUrl }) | Select-Object -First 1`n"
    ps .= "            if ($pg) { $wsUrl = $pg.webSocketDebuggerUrl; break }`n"
    ps .= "        } catch {}`n"
    ps .= "    }`n"
    ps .= "    if (-not $wsUrl) { Set-NlState 'ERR:no_cdp'; exit 1 }`n"
    ps .= "    $Ws = New-Object Net.WebSockets.ClientWebSocket`n"
    ps .= "    $Ws.ConnectAsync([Uri]$wsUrl, (New-Object Threading.CancellationTokenSource(10000)).Token).GetAwaiter().GetResult() | Out-Null`n"
    ps .= "    Send-NlCdp 'Page.enable' | Out-Null`n"
    ps .= "    Send-NlCdp 'Page.navigate' @{ url = $Jobs.store_url } | Out-Null`n"
    ps .= "    Start-Sleep -Milliseconds 4200`n"
    ps .= "    Eval-NlJs $JsNlCookies | Out-Null`n"
    ps .= "    Start-Sleep -Milliseconds 800`n"
    ps .= "    if ([bool](Eval-NlJs $JsNlCaptcha)) { Set-NlState 'CAPTCHA' } else {`n"
    ps .= "        $found = [bool](Eval-NlJs $JsNlFind)`n"
    ps .= "        if (-not $found) {`n"
    ps .= "            Eval-NlJs 'window.scrollTo(0, document.body.scrollHeight);' | Out-Null`n"
    ps .= "            Start-Sleep -Milliseconds 900`n"
    ps .= "            $found = [bool](Eval-NlJs $JsNlFind)`n"
    ps .= "        }`n"
    ps .= "        if (-not $found) {`n"
    ps .= "            if ([bool](Eval-NlJs $JsNlOpenTrigger)) {`n"
    ps .= "                Start-Sleep -Milliseconds 1400`n"
    ps .= "                $found = [bool](Eval-NlJs $JsNlFind)`n"
    ps .= "            }`n"
    ps .= "        }`n"
    ps .= "        if ($found) {`n"
    ps .= "            Set-NlState 'FOUND'`n"
    ps .= "            for ($w = 0; $w -lt 180; $w++) {`n"
    ps .= "                if ((Test-Path -LiteralPath $CancelFlag) -or $BrowserProc.HasExited) { break }`n"
    ps .= "                if (Test-Path -LiteralPath $ConfirmFlag) {`n"
    ps .= "                    Remove-Item -LiteralPath $ConfirmFlag -Force -ErrorAction SilentlyContinue`n"
    ps .= "                    Eval-NlJs $JsNlFind | Out-Null`n"
    ps .= "                    Start-Sleep -Milliseconds 200`n"
    ps .= "                    Send-NlCdp 'Input.insertText' @{ text = $Jobs.email } | Out-Null`n"
    ps .= "                    Start-Sleep -Milliseconds 200`n"
    ps .= "                    Eval-NlJs '(function(){var a=document.activeElement;if(a&&a.tagName===`"INPUT`"){a.dispatchEvent(new Event(`"input`",{bubbles:true}));a.dispatchEvent(new Event(`"change`",{bubbles:true}));}})()' | Out-Null`n"
    ps .= "                    Set-NlState 'FILLED'`n"
    ps .= "                    break`n"
    ps .= "                }`n"
    ps .= "                Start-Sleep -Milliseconds 400`n"
    ps .= "            }`n"
    ps .= "        } else {`n"
    ps .= "            Set-NlState 'NOT_FOUND'`n"
    ps .= "        }`n"
    ps .= "    }`n"
    ps .= "    # Interaktywna pętla sesji: czeka na wpisanie kodu potwierdzającego (nl_otp) lub odświeżenie po akceptacji newslettera (nl_refresh)`n"
    ps .= "    for ($k = 0; $k -lt 1200; $k++) {`n"
    ps .= "        if ($BrowserProc.HasExited -or (Test-Path -LiteralPath $CancelFlag)) { break }`n"
    ps .= "        if (Test-Path -LiteralPath $OtpFlag) {`n"
    ps .= "            Remove-Item -LiteralPath $OtpFlag -Force -ErrorAction SilentlyContinue`n"
    ps .= "            $otpVal = ''`n"
    ps .= "            if (Test-Path -LiteralPath $OtpPath) {`n"
    ps .= "                try { $otpVal = (Get-Content -LiteralPath $OtpPath -Raw -Encoding UTF8).Trim() } catch {}`n"
    ps .= "                Remove-Item -LiteralPath $OtpPath -Force -ErrorAction SilentlyContinue`n"
    ps .= "            }`n"
    ps .= "            if ($otpVal) {`n"
    ps .= "                $otpOk = [bool](Eval-NlJs $JsNlFindOtp)`n"
    ps .= "                if ($otpOk) {`n"
    ps .= "                    Start-Sleep -Milliseconds 150`n"
    ps .= "                    Send-NlCdp 'Input.insertText' @{ text = $otpVal } | Out-Null`n"
    ps .= "                    Start-Sleep -Milliseconds 200`n"
    ps .= "                    Eval-NlJs '(function(){var a=document.activeElement;if(a&&a.tagName===`"INPUT`"){a.dispatchEvent(new Event(`"input`",{bubbles:true}));a.dispatchEvent(new Event(`"change`",{bubbles:true}));}})()' | Out-Null`n"
    ps .= "                    Set-NlState ('OTP_FILLED:' + [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds())`n"
    ps .= "                } else {`n"
    ps .= "                    Set-NlState ('OTP_NOT_FOUND:' + [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds())`n"
    ps .= "                }`n"
    ps .= "            }`n"
    ps .= "        }`n"
    ps .= "        if (Test-Path -LiteralPath $RefreshFlag) {`n"
    ps .= "            $rSeq = ''`n"
    ps .= "            try { $rSeq = (Get-Content -LiteralPath $RefreshFlag -Raw -Encoding UTF8).Trim() } catch {}`n"
    ps .= "            Remove-Item -LiteralPath $RefreshFlag -Force -ErrorAction SilentlyContinue`n"
    ps .= "            Send-NlCdp 'Page.reload' @{ ignoreCache = $true } | Out-Null`n"
    ps .= "            Start-Sleep -Milliseconds 3800`n"
    ps .= "            if ([bool](Eval-NlJs $JsNlCaptcha)) {`n"
    ps .= "                Set-NlState 'CAPTCHA'`n"
    ps .= "            } else {`n"
    ps .= "                $wCode = [string](Eval-NlJs $JsNlScanWelcomeCode)`n"
    ps .= "                Set-NlState ('REFRESHED:' + $rSeq + ':' + $wCode)`n"
    ps .= "            }`n"
    ps .= "        }`n"
    ps .= "        Start-Sleep -Milliseconds 500`n"
    ps .= "    }`n"
    ps .= "    Set-NlState 'CLOSED'`n"
    ps .= "} finally {`n"
    ps .= "    try { if ($Ws) { $Ws.Dispose() } } catch {}`n"
    ps .= "    Remove-Item -LiteralPath $JobsPath -Force -ErrorAction SilentlyContinue`n"
    ps .= "    Remove-Item -LiteralPath $ConfirmFlag -Force -ErrorAction SilentlyContinue`n"
    ps .= "    Remove-Item -LiteralPath $CancelFlag -Force -ErrorAction SilentlyContinue`n"
    ps .= "    Remove-Item -LiteralPath $OtpFlag -Force -ErrorAction SilentlyContinue`n"
    ps .= "    Remove-Item -LiteralPath $OtpPath -Force -ErrorAction SilentlyContinue`n"
    ps .= "    Remove-Item -LiteralPath $RefreshFlag -Force -ErrorAction SilentlyContinue`n"
    ps .= "    try { if ($BrowserProc -and $BrowserProc.HasExited) { Remove-Item -LiteralPath $WorkDir -Recurse -Force -ErrorAction SilentlyContinue } } catch {}`n"
    ps .= "}`n"
    return StrReplace(ps, "__WORKDIR__", StrReplace(workDir, "'", "''"))
}

UstawWidocznoscPolNL(pokaz) {
    global poleNlEmail, poleNlUrl, poleNlStore, poleNlConfirmCode, poleNlCode, nlEditsWidoczne
    if (pokaz = nlEditsWidoczne) {
        return
    }
    nlEditsWidoczne := pokaz
    cmd := pokaz ? 5 : 0
    try {
        DllCall("ShowWindow", "ptr", poleNlEmail.Hwnd, "int", cmd)
        DllCall("ShowWindow", "ptr", poleNlUrl.Hwnd, "int", cmd)
        DllCall("ShowWindow", "ptr", poleNlStore.Hwnd, "int", cmd)
        DllCall("ShowWindow", "ptr", poleNlConfirmCode.Hwnd, "int", cmd)
        DllCall("ShowWindow", "ptr", poleNlCode.Hwnd, "int", cmd)
        if pokaz {
            DopasujKontrolkiEdit()
            DllCall("RedrawWindow", "ptr", poleNlEmail.Hwnd, "ptr", 0, "ptr", 0, "uint", 0x0185)
            DllCall("RedrawWindow", "ptr", poleNlUrl.Hwnd, "ptr", 0, "ptr", 0, "uint", 0x0185)
            DllCall("RedrawWindow", "ptr", poleNlStore.Hwnd, "ptr", 0, "ptr", 0, "uint", 0x0185)
            DllCall("RedrawWindow", "ptr", poleNlConfirmCode.Hwnd, "ptr", 0, "ptr", 0, "uint", 0x0185)
            DllCall("RedrawWindow", "ptr", poleNlCode.Hwnd, "ptr", 0, "ptr", 0, "uint", 0x0185)
        }
    }
}

TikNewsletterFill() {
    global nlAktKat, nlAktDomena, newsletterEmail, nlModStatus, nlModStatusKolor, nlOstatniStan, nlSesjaAktywna, poleNlCode
    if (nlAktKat = "" || !DirExist(nlAktKat)) {
        nlSesjaAktywna := false
        SetTimer(TikNewsletterFill, 0)
        return
    }
    stPath := nlAktKat "\nl_state.txt"
    if !FileExist(stPath) {
        return
    }
    st := ""
    try st := Trim(FileRead(stPath, "UTF-8"))
    if (st = "" || st = "STARTING" || st = nlOstatniStan) {
        return
    }
    nlOstatniStan := st

    if (st = "CLOSED") {
        nlSesjaAktywna := false
        nlAktKat := ""
        SetTimer(TikNewsletterFill, 0)
        return
    }
    if (st = "CAPTCHA") {
        nlModStatus := "Wykryto CAPTCHA w " nlAktDomena " — dokończ ręcznie w oknie przeglądarki."
        nlModStatusKolor := 0xFFFBBF24
        LogujZdarzenie("WARN", "Newsletter: wykryto CAPTCHA w " nlAktDomena " — dokończ ręcznie w przeglądarce.")
        PokazHUD("Wykryto CAPTCHA — zapisz się ręcznie", 0xFFFBBF24)
        return
    }
    if (st = "NOT_FOUND") {
        nlModStatus := "Nie znaleziono pola e-mail — wpisz go ręcznie, potem kliknij „✓ Zaakceptowałem — odśwież”."
        nlModStatusKolor := 0xFFFBBF24
        LogujZdarzenie("WARN", "Newsletter: nie znaleziono pola e-mail na " nlAktDomena " (sesja nadal aktywna).")
        PokazHUD("Brak automatycznego pola — zapisz się ręcznie", 0xFFFBBF24)
        return
    }
    if (st = "FOUND") {
        masked := MaskujEmail(newsletterEmail)
        ans := MsgBox("Znaleziono pole newslettera na " nlAktDomena ".`n`nCzy wpisać Twój e-mail (" masked ")?`nZgody marketingowe i przycisk Zapisz się potwierdzisz samodzielnie w oknie przeglądarki.", "Potwierdzenie newslettera", "YesNo Icon? 262144")
        if (ans = "Yes") {
            try FileAppend("ok", nlAktKat "\nl_confirm.flag", "UTF-8")
            nlModStatus := "Wpisuję " masked " w " nlAktDomena "..."
            nlModStatusKolor := 0xFF38BDF8
            LogujZdarzenie("OK", "Newsletter: wpisuję " masked " w " nlAktDomena " (zgody zatwierdza użytkownik).")
        } else {
            try FileAppend("cancel", nlAktKat "\nl_cancel.flag", "UTF-8")
            nlSesjaAktywna := false
            nlAktKat := ""
            SetTimer(TikNewsletterFill, 0)
            nlModStatus := "Anulowano wpisanie e-maila."
            nlModStatusKolor := 0xFF94A3B8
            LogujZdarzenie("INFO", "Newsletter: anulowano wpisanie e-maila przez użytkownika.")
        }
        return
    }
    if (st = "FILLED") {
        masked := MaskujEmail(newsletterEmail)
        nlModStatus := "Wpisano " masked " — zatwierdź w oknie sklepu, a potem kliknij „✓ Zaakceptowałem — odśwież”."
        nlModStatusKolor := 0xFF34D399
        LogujZdarzenie("OK", "Newsletter: wpisano " masked " w " nlAktDomena ". Po akceptacji kliknij Odśwież lub wpisz kod potwierdzenia.")
        PokazHUD("Wpisano e-mail — zatwierdź w oknie sklepu", 0xFF34D399)
        return
    }
    if (SubStr(st, 1, 11) = "OTP_FILLED:") {
        nlModStatus := "Wpisano kod potwierdzający w oknie sklepu — kliknij potwierdzenie, potem „✓ Zaakceptowałem — odśwież”."
        nlModStatusKolor := 0xFF34D399
        LogujZdarzenie("OK", "Newsletter: wpisano kod potwierdzający w formularzu " nlAktDomena ".")
        PokazHUD("Wpisano kod potwierdzający", 0xFF34D399)
        return
    }
    if (SubStr(st, 1, 14) = "OTP_NOT_FOUND:") {
        nlModStatus := "Nie znaleziono pola na kod potwierdzający — kliknij w nie ręcznie i wklej kod."
        nlModStatusKolor := 0xFFFBBF24
        LogujZdarzenie("WARN", "Newsletter: nie znaleziono pola kodu potwierdzającego w " nlAktDomena ".")
        PokazHUD("Nie znaleziono pola na kod weryfikacji", 0xFFFBBF24)
        return
    }
    if (SubStr(st, 1, 10) = "REFRESHED:") {
        parts := StrSplit(st, ":")
        wCode := (parts.Length >= 3) ? Trim(parts[3]) : ""
        if (wCode != "") {
            try poleNlCode.Value := wCode
            nlModStatus := "Odświeżono " nlAktDomena " — wykryto kod na stronie: " wCode " (kliknij Dodaj i sprawdź!)"
            nlModStatusKolor := 0xFF34D399
            LogujZdarzenie("OK", "Newsletter: po odświeżeniu wykryto kod " wCode " na " nlAktDomena ".")
            PokazHUD("Wykryto kod: " wCode, 0xFF34D399)
        } else {
            nlModStatus := "Odświeżono " nlAktDomena ". Sprawdź pocztę (↗ Otwórz pocztę) i wklej kod rabatowy w pkt 3."
            nlModStatusKolor := 0xFF38BDF8
            LogujZdarzenie("INFO", "Newsletter: odświeżono stronę " nlAktDomena " (brak kodu wprost na stronie).")
            PokazHUD("Strona odświeżona — sprawdź pocztę", 0xFF38BDF8)
        }
        return
    }
    if (SubStr(st, 1, 4) = "ERR:") {
        nlSesjaAktywna := false
        nlAktKat := ""
        SetTimer(TikNewsletterFill, 0)
        nlModStatus := "Błąd asystenta newslettera: " st
        nlModStatusKolor := 0xFFF43F5E
        LogujZdarzenie("ERR", "Newsletter helper: " st)
    }
}

WyslijKodPotwierdzeniaNewsletter() {
    global nlAktKat, nlSesjaAktywna, poleNlConfirmCode, nlModStatus, nlModStatusKolor
    if (!nlSesjaAktywna || nlAktKat = "" || !DirExist(nlAktKat)) {
        nlModStatus := "Najpierw kliknij „Wypełnij newsletter”, aby otworzyć okno sklepu."
        nlModStatusKolor := 0xFFFBBF24
        OdtworzDzwiekUI("warn")
        return
    }
    otp := Trim(poleNlConfirmCode.Value)
    if (StrLen(otp) < 2 || StrLen(otp) > 32) {
        nlModStatus := "Wpisz kod potwierdzający otrzymany w mailu (np. 482910)."
        nlModStatusKolor := 0xFFF43F5E
        OdtworzDzwiekUI("warn")
        return
    }
    fO := 0
    try {
        fO := FileOpen(nlAktKat "\nl_otp.txt", "w", "UTF-8-RAW")
        fO.Write(otp)
        fO.Close(), fO := 0
        FileAppend("otp", nlAktKat "\nl_otp.flag", "UTF-8")
        try poleNlConfirmCode.Value := ""
        nlModStatus := "Wysyłam kod potwierdzający do okna sklepu..."
        nlModStatusKolor := 0xFF38BDF8
        OdtworzDzwiekUI("click")
    } catch as err {
        if IsObject(fO) {
            try fO.Close()
        }
        nlModStatus := "Błąd przekazania kodu: " err.Message
        nlModStatusKolor := 0xFFF43F5E
    }
}

PotwierdzIOdswiezNewsletter() {
    global nlAktKat, nlAktDomena, nlSesjaAktywna, nlRefreshSeq, nlModStatus, nlModStatusKolor
    if (!nlSesjaAktywna || nlAktKat = "" || !DirExist(nlAktKat)) {
        nlModStatus := "Najpierw uruchom sesję newslettera przyciskiem „Wypełnij newsletter”."
        nlModStatusKolor := 0xFFFBBF24
        OdtworzDzwiekUI("warn")
        return
    }
    ans := MsgBox("Czy zaakceptowałeś już rejestrację do newslettera w oknie sklepu " nlAktDomena " (zgody / link lub kod z maila)?`n`nKliknij TAK, aby odświeżyć stronę sklepu i sprawdzić, czy pojawił się kod powitalny.", "Potwierdzenie newslettera", "YesNo Icon? 262144")
    if (ans != "Yes") {
        nlModStatus := "OK — dokończ rejestrację w oknie sklepu, a potem kliknij „✓ Zaakceptowałem — odśwież”."
        nlModStatusKolor := 0xFF94A3B8
        return
    }
    nlRefreshSeq += 1
    try {
        FileAppend(String(nlRefreshSeq), nlAktKat "\nl_refresh.flag", "UTF-8")
        nlModStatus := "Odświeżam stronę " nlAktDomena " i szukam kodu powitalnego..."
        nlModStatusKolor := 0xFF38BDF8
        OdtworzDzwiekUI("check")
        PokazHUD("Odświeżam " nlAktDomena "...", 0xFF38BDF8)
    } catch as err {
        nlModStatus := "Błąd odświeżania: " err.Message
        nlModStatusKolor := 0xFFF43F5E
    }
}

OtworzModalNewsletter() {
    global oknoOtwarte, oknoZminimalizowane, poleSklep, poleNlEmail, poleNlUrl, poleNlStore, poleNlConfirmCode, poleNlCode
    global modalTryb, modalZamykanie, modalAnim, modalHoverId, modalHoverAnim, ostatniInterwalAnim
    global newsletterEmail, newsletterWebmail, newsletterWebmailUrl, optNewsletterAssist
    global nlModWebmail, nlModAssist, nlModStatus, nlModStatusKolor, aktualnySklep, nlSesjaAktywna

    if (!oknoOtwarte || oknoZminimalizowane) {
        PokazOknoPlynnie(true)
    }

    OdtworzDzwiekUI("preset")
    nlModWebmail := newsletterWebmail
    nlModAssist := optNewsletterAssist
    defDom := ""
    if IsObject(aktualnySklep) {
        defDom := aktualnySklep.domain
    } else {
        try defDom := Trim(poleSklep.Value)
    }

    try {
        poleNlEmail.Value := newsletterEmail
        poleNlUrl.Value := (newsletterWebmail = "custom") ? newsletterWebmailUrl : PobierzUrlWebmail(newsletterWebmail)
        poleNlStore.Value := defDom
        poleNlConfirmCode.Value := ""
        poleNlCode.Value := ""
    }

    if nlSesjaAktywna {
        nlModStatus := "Sesja newslettera jest aktywna — wpisz kod z maila (pkt 2) lub kliknij Odśwież."
        nlModStatusKolor := 0xFF38BDF8
    } else if (newsletterEmail != "") {
        nlModStatus := "Zapisano szyfrowany e-mail (DPAPI): " MaskujEmail(newsletterEmail)
        nlModStatusKolor := 0xFF34D399
    } else {
        nlModStatus := "Wpisz swój e-mail (bez hasła!) — szyfrowany lokalnie Windows DPAPI."
        nlModStatusKolor := 0xFF94A3B8
    }

    UstawWidocznoscPolAI(false)
    UstawWidocznoscPolNL(false)
    modalTryb := "newsletter"
    modalZamykanie := false
    modalAnim := 0.0
    modalHoverId := ""
    modalHoverAnim := Map()
    try DllCall("ShowWindow", "ptr", poleSklep.Hwnd, "int", 0)
    DopasujKontrolkiEdit()
    if (ostatniInterwalAnim != 7) {
        ostatniInterwalAnim := 7
        SetTimer(AnimTick, 7)
    }
    RenderUI()
}

ZapiszModalNewsletter(pokazHud := true) {
    global newsletterEmail, newsletterWebmail, newsletterWebmailUrl, optNewsletterAssist
    global nlModWebmail, nlModAssist, nlModStatus, nlModStatusKolor, poleNlEmail, poleNlUrl

    em := Trim(poleNlEmail.Value)
    if (em != "" && !RegExMatch(em, "^[^\s@]+@[^\s@]+\.[^\s@]{2,}$")) {
        nlModStatus := "Podaj poprawny adres e-mail (lub zostaw pole puste)."
        nlModStatusKolor := 0xFFF43F5E
        OdtworzDzwiekUI("warn")
        return false
    }
    cu := Trim(poleNlUrl.Value)
    if (nlModWebmail = "custom" && cu != "" && !CzyBezpiecznyPublicznyUrl(cu)) {
        nlModStatus := "Własny adres poczty musi być publicznym adresem HTTPS."
        nlModStatusKolor := 0xFFF43F5E
        OdtworzDzwiekUI("warn")
        return false
    }
    newsletterEmail := em
    newsletterWebmail := nlModWebmail
    newsletterWebmailUrl := (nlModWebmail = "custom") ? cu : ""
    optNewsletterAssist := nlModAssist
    ZapiszUstawienia()
    if (em != "") {
        nlModStatus := "Zapisano szyfrowany e-mail (DPAPI): " MaskujEmail(em)
        nlModStatusKolor := 0xFF34D399
        LogujZdarzenie("OK", "Zapisano e-mail newslettera (DPAPI): " MaskujEmail(em))
    } else {
        nlModStatus := "Wyczyszczono zapisany e-mail."
        nlModStatusKolor := 0xFF94A3B8
        LogujZdarzenie("INFO", "Wyczyszczono zapisany e-mail newslettera.")
    }
    if pokazHud {
        OdtworzDzwiekUI("on")
        PokazHUD("Zapisano ustawienia e-mail (DPAPI)", 0xFF34D399)
    }
    return true
}

UruchomAsystentaNewsletterGdi() {
    global newsletterEmail, optNewsletterAssist, nlModAssist, nlModStatus, nlModStatusKolor
    global poleNlStore, nlAktKat, nlAktPid, nlAktDomena, nlOstatniStan, nlSesjaAktywna
    if !ZapiszModalNewsletter(false) {
        return
    }
    if (newsletterEmail = "") {
        nlModStatus := "Najpierw wpisz swój adres e-mail powyżej."
        nlModStatusKolor := 0xFFFBBF24
        OdtworzDzwiekUI("warn")
        return
    }
    storeTxt := Trim(poleNlStore.Value)
    if !optNewsletterAssist {
        ans := MsgBox("Opcja „Wspomagaj wypełnianie formularza newslettera” jest wyłączona.`n`nWłączyć ją teraz dla " storeTxt "?", "Newsletter", "YesNo Icon? 262144")
        if (ans != "Yes") {
            return
        }
        optNewsletterAssist := true
        nlModAssist := true
        ZapiszUstawienia()
    }
    sInfo := NormalizujZapytanieSklepu(storeTxt)
    if (!IsObject(sInfo) || sInfo.storeUrl = "" || !CzyBezpiecznyPublicznyUrl(sInfo.storeUrl)) {
        nlModStatus := "Podaj poprawną domenę lub URL sklepu (np. empik.com)."
        nlModStatusKolor := 0xFFF43F5E
        OdtworzDzwiekUI("warn")
        return
    }
    przeglExe := ZnajdzPrzegladarkeChromium()
    if (przeglExe = "") {
        nlModStatus := "Nie znaleziono przeglądarki Edge / Chrome / Brave."
        nlModStatusKolor := 0xFFF43F5E
        OdtworzDzwiekUI("warn")
        return
    }
    if (nlAktKat != "" && DirExist(nlAktKat)) {
        try FileAppend("cancel", nlAktKat "\nl_cancel.flag", "UTF-8")
    }
    nlAktKat := A_Temp "\PCF_Newsletter_" A_TickCount
    nlAktDomena := sInfo.domain
    nlOstatniStan := ""
    nlSesjaAktywna := true
    try DirCreate(nlAktKat)
    jTxt := '{"store_url":"' JsonEscape(sInfo.storeUrl) '","browser":"' JsonEscape(przeglExe) '","email":"' JsonEscape(newsletterEmail) '"}'
    fJ := 0, fP := 0
    try {
        fJ := FileOpen(nlAktKat "\nl_jobs.json", "w", "UTF-8-RAW")
        fJ.Write(jTxt)
        fJ.Close(), fJ := 0
        fP := FileOpen(nlAktKat "\newsletter_fill.ps1", "w", "UTF-8")
        fP.Write(ZbudujSkryptNewsletterPS(nlAktKat))
        fP.Close(), fP := 0
        nlAktPid := 0
        Run('powershell.exe -NoProfile -WindowStyle Hidden -File "' nlAktKat '\newsletter_fill.ps1"', , "Hide", &nlAktPid)
        nlModStatus := "Szukam pola newslettera w " sInfo.domain "... Po akceptacji kliknij „✓ Zaakceptowałem — odśwież”."
        nlModStatusKolor := 0xFF38BDF8
        LogujZdarzenie("INFO", "Newsletter: otwieram " sInfo.domain " w przeglądarce w poszukiwaniu formularza...")
        PokazHUD("Szukam pola newslettera w " sInfo.domain "...", 0xFF38BDF8)
        SetTimer(TikNewsletterFill, 350)
    } catch as err {
        nlSesjaAktywna := false
        if IsObject(fJ) {
            try fJ.Close()
        }
        if IsObject(fP) {
            try fP.Close()
        }
        try FileDelete(nlAktKat "\nl_jobs.json")
        nlModStatus := "Błąd uruchamiania asystenta: " err.Message
        nlModStatusKolor := 0xFFF43F5E
        LogujZdarzenie("ERR", "Błąd uruchamiania asystenta newslettera: " err.Message)
    }
}

DodajISprawdzKodZMailaGdi() {
    global aktualnySklep, listaKodow, wybranyKod, poleNlStore, poleNlCode, nlModStatus, nlModStatusKolor
    kod := NormalizujKod(poleNlCode.Value)
    if (StrLen(kod) < 2 || StrLen(kod) > 32 || !RegExMatch(kod, "^[A-Z0-9][A-Z0-9_-]*$")) {
        nlModStatus := "Wklej poprawny kod rabatowy (2–32 znaki: litery, cyfry, - lub _)."
        nlModStatusKolor := 0xFFF43F5E
        OdtworzDzwiekUI("warn")
        return
    }
    sTxt := Trim(poleNlStore.Value)
    if (sTxt != "") {
        sInfo := NormalizujZapytanieSklepu(sTxt)
        if (IsObject(sInfo) && sInfo.storeUrl != "" && CzyBezpiecznyPublicznyUrl(sInfo.storeUrl)) {
            if (!IsObject(aktualnySklep) || StrLower(aktualnySklep.domain) != StrLower(sInfo.domain)) {
                aktualnySklep := sInfo
                listaKodow := []
            }
        }
    }
    if !IsObject(aktualnySklep) {
        nlModStatus := "Podaj domenę sklepu (np. empik.com), w którym przetestować kod."
        nlModStatusKolor := 0xFFF43F5E
        OdtworzDzwiekUI("warn")
        return
    }
    reqs := AnalizujWarunkiKodu("Kod z newslettera sklepu (wklejony ręcznie z maila)", kod)
    reqs.requiresNewsletter := true
    isNew := true
    for c in listaKodow {
        if (c.code = kod) {
            c.userSupplied := true
            c.status := "unverified"
            isNew := false
            break
        }
    }
    if isNew {
        listaKodow.InsertAt(1, {
            code: kod,
            description: "Kod z newslettera sklepu (dodany przez użytkownika z maila)",
            altDescriptions: [],
            discountLabel: "Newsletter",
            requirements: reqs,
            sources: [{ name: "Newsletter (mail)", url: aktualnySklep.storeUrl, host: aktualnySklep.domain }],
            sourceCount: 1,
            duplicatesMerged: 0,
            confidence: 95,
            aiDetected: false,
            aiReason: "",
            userSupplied: true,
            status: "unverified",
            verifyMessage: "",
            verifySavings: "",
            verifyStepsDone: []
        })
    }
    wybranyKod := kod
    LogujZdarzenie("OK", "Dodano kod z newslettera: " kod " (" aktualnySklep.domain ") — rozpoczynam test w koszyku.")
    ZamknijModalOverlay(false, true)
    RozpocznijWeryfikacje([kod])
}


; ============================================================
; POŁĄCZENIE Z GITHUB + POMOC / ZGŁOŚ BŁĄD (BEZ TELEMETRII I IP)
; ============================================================
OtworzProfilGitHub() {
    global GITHUB_PROFILE_URL
    if CzyBezpiecznyPublicznyUrl(GITHUB_PROFILE_URL) {
        try Run(GITHUB_PROFILE_URL)
        OdtworzDzwiekUI("click")
        LogujZdarzenie("OK", "Otwarto profil GitHub: " GITHUB_PROFILE_URL)
        PokazHUD("Otwarto profil GitHub (Sn6000w)", 0xFF38BDF8)
    }
}

OtworzWydaniaGitHub() {
    global GITHUB_RELEASES_URL
    if CzyBezpiecznyPublicznyUrl(GITHUB_RELEASES_URL) {
        try Run(GITHUB_RELEASES_URL)
        OdtworzDzwiekUI("click")
        LogujZdarzenie("OK", "Otwarto wydania GitHub: " GITHUB_RELEASES_URL)
        PokazHUD("Otwarto wydania na GitHub", 0xFF38BDF8)
    }
}

PobierzFolderRaportow() {
    dir := EnvGet("LOCALAPPDATA") "\Promo Codes Finder\Reports"
    if (dir = "\Promo Codes Finder\Reports") {
        dir := A_ScriptDir "\Reports"
    }
    return dir
}

OtworzFolderRaportow() {
    dir := PobierzFolderRaportow()
    try {
        DirCreate(dir)
        Run('"' dir '"')
        OdtworzDzwiekUI("click")
        LogujZdarzenie("OK", "Otwarto lokalny folder raportów")
    } catch as err {
        LogujZdarzenie("ERR", "Nie udało się otworzyć folderu raportów: " err.Message)
    }
}

KodujParamUrlUTF8(tekst) {
    s := String(tekst)
    if (s = "") {
        return ""
    }
    n := StrPut(s, "UTF-8") - 1
    if (n <= 0) {
        return ""
    }
    buf := Buffer(n + 1, 0)
    StrPut(s, buf, "UTF-8")
    out := ""
    Loop n {
        b := NumGet(buf, A_Index - 1, "uchar")
        if ((b >= 0x41 && b <= 0x5A) || (b >= 0x61 && b <= 0x7A) || (b >= 0x30 && b <= 0x39) || b = 0x2D || b = 0x5F || b = 0x2E || b = 0x7E) {
            out .= Chr(b)
        } else {
            out .= Format("%{:02X}", b)
        }
    }
    return out
}

ZbudujZanonimizowanyLog(maxChars := 900) {
    global logLista
    if (logLista.Length = 0) {
        return ""
    }
    out := ""
    startIdx := Max(1, logLista.Length - 22)
    Loop (logLista.Length - startIdx + 1) {
        item := logLista[startIdx + A_Index - 1]
        out .= "[" item.czas "] [" item.typ "] " SanityzujLogDoRaportu(item.tekst) "`n"
    }
    if (maxChars > 0 && StrLen(out) > maxChars) {
        out := "...`n" SubStr(out, StrLen(out) - maxChars + 5)
    }
    return Trim(out, "`r`n")
}

ZbudujUrlGitHubIssue(sklep, opis, dolaczLog := false) {
    global GITHUB_ISSUES_NEW_URL, APP_VERSION
    sClean := SanityzujLogDoRaportu(Trim(sklep))
    oClean := SanityzujLogDoRaportu(Trim(opis))
    title := "[v" APP_VERSION "]" (sClean != "" ? " [" SubStr(sClean, 1, 40) "]" : "") " Zgłoszenie użytkownika"
    body := "### Wersja`nPromo Codes Finder " APP_VERSION "`n`n"
    if (sClean != "") {
        body .= "### Sklep`n" sClean "`n`n"
    }
    body .= "### Opis problemu / propozycji`n" (oClean != "" ? oClean : "(opisz tutaj, co się stało)") "`n"
    if dolaczLog {
        logTxt := ZbudujZanonimizowanyLog(650)
        if (logTxt != "") {
            bt3 := Chr(96) Chr(96) Chr(96)
            body .= "`n### Zanonimizowany fragment konsoli (dołączony za zgodą użytkownika)`n" bt3 "text`n" logTxt "`n" bt3 "`n"
        }
    }
    fullUrl := GITHUB_ISSUES_NEW_URL "?title=" KodujParamUrlUTF8(title) "&body=" KodujParamUrlUTF8(body)
    if (StrLen(fullUrl) > 1900) {
        bodyShort := "### Wersja`nPromo Codes Finder " APP_VERSION "`n`n### Opis`n" SubStr(oClean, 1, 320) "`n`n(Dłuższy opis lub log wklej poniżej.)`n"
        fullUrl := GITHUB_ISSUES_NEW_URL "?title=" KodujParamUrlUTF8(title) "&body=" KodujParamUrlUTF8(bodyShort)
    }
    return fullUrl
}

OtworzZgloszenieGitHub() {
    global poleFbStore, poleFbMsg, fbAttachLog, fbStatus, fbStatusKolor
    sklep := Trim(poleFbStore.Value)
    opis := Trim(poleFbMsg.Value)
    if (opis = "") {
        fbStatus := "Wpisz krótki opis problemu lub propozycji przed otwarciem GitHub Issues."
        fbStatusKolor := 0xFFFBBF24
        OdtworzDzwiekUI("warn")
        return
    }
    url := ZbudujUrlGitHubIssue(sklep, opis, fbAttachLog)
    if CzyBezpiecznyPublicznyUrl(url) {
        try {
            Run(url)
            fbStatus := "Otwarto formularz GitHub Issues w przeglądarce — sprawdź treść i kliknij Submit."
            fbStatusKolor := 0xFF34D399
            OdtworzDzwiekUI("check")
            LogujZdarzenie("OK", "Przygotowano zgłoszenie na GitHub Issues (bez IP i bez ukrytej wysyłki)")
        } catch as err {
            fbStatus := "Błąd otwierania przeglądarki: " err.Message
            fbStatusKolor := 0xFFF43F5E
            OdtworzDzwiekUI("warn")
        }
    } else {
        fbStatus := "Nieprawidłowy adres zgłoszenia."
        fbStatusKolor := 0xFFF43F5E
    }
}

ZapiszRaportLokalnie() {
    global poleFbStore, poleFbMsg, fbAttachLog, fbStatus, fbStatusKolor, APP_VERSION
    sklep := SanityzujLogDoRaportu(Trim(poleFbStore.Value))
    opis := SanityzujLogDoRaportu(Trim(poleFbMsg.Value))
    if (opis = "") {
        fbStatus := "Wpisz opis problemu lub propozycji, zanim zapiszesz raport lokalnie."
        fbStatusKolor := 0xFFFBBF24
        OdtworzDzwiekUI("warn")
        return ""
    }
    dir := PobierzFolderRaportow()
    try DirCreate(dir)
    stamp := FormatTime(, "yyyyMMdd_HHmmss") "_" Format("{:03}", A_MSec)
    fp := dir "\report_" stamp ".json"
    logJson := fbAttachLog ? ZbudujZanonimizowanyLog(6000) : ""
    jTxt := '{"app":"Promo Codes Finder","version":"' JsonEscapeAscii(APP_VERSION) '","created_at":"' FormatTime(, "yyyy-MM-ddTHH:mm:ss") '","store":"' JsonEscapeAscii(sklep) '","message":"' JsonEscapeAscii(opis) '","log_included":' (fbAttachLog ? "true" : "false") ',"sanitized_log":"' JsonEscapeAscii(logJson) '"}'
    try {
        f := FileOpen(fp, "w", "UTF-8-RAW")
        if IsObject(f) {
            f.Write(jTxt)
            f.Close()
        }
        fbStatus := "Zapisano lokalnie: Reports\report_" stamp ".json (brak wysyłki do sieci)."
        fbStatusKolor := 0xFF34D399
        OdtworzDzwiekUI("update")
        LogujZdarzenie("OK", "Zapisano lokalny raport użytkownika: report_" stamp ".json")
        PokazHUD("Zapisano raport lokalnie (JSON)", 0xFF34D399)
        return fp
    } catch as err {
        fbStatus := "Błąd zapisu raportu: " err.Message
        fbStatusKolor := 0xFFF43F5E
        OdtworzDzwiekUI("warn")
        return ""
    }
}

UstawWidocznoscPolFB(pokaz) {
    global poleFbStore, poleFbMsg, fbEditsWidoczne, fbTab
    fbEditsWidoczne := pokaz
    showStore := (pokaz && fbTab = "report")
    showMsg := (pokaz && (fbTab = "assistant" || fbTab = "report"))
    try DllCall("ShowWindow", "ptr", poleFbStore.Hwnd, "int", showStore ? 5 : 0)
    try DllCall("ShowWindow", "ptr", poleFbMsg.Hwnd, "int", showMsg ? 5 : 0)
    if showStore {
        try DllCall("RedrawWindow", "ptr", poleFbStore.Hwnd, "ptr", 0, "ptr", 0, "uint", 0x0185)
    }
    if showMsg {
        try DllCall("RedrawWindow", "ptr", poleFbMsg.Hwnd, "ptr", 0, "ptr", 0, "uint", 0x0185)
    }
}

ZmienZakladkeFeedback(nowa) {
    global fbTab, fbStatus, fbStatusKolor
    if (nowa != "assistant" && nowa != "diag" && nowa != "report") {
        nowa := "assistant"
    }
    fbTab := nowa
    if (nowa = "diag") {
        OdswiezDiagnozeUzytkownika(false)
    } else if (nowa = "assistant") {
        fbStatus := "Zadaj pytanie — wbudowany Asystent lub Twoje AI pomoże od razu."
        fbStatusKolor := 0xFF38BDF8
    } else {
        fbStatus := "Twoje zgłoszenie trafi na GitHub Issues — przed wysłaniem zawsze sprawdzasz pełną treść."
        fbStatusKolor := 0xFF38BDF8
    }
    DopasujKontrolkiEdit()
    UstawWidocznoscPolFB(true)
    OdtworzDzwiekUI("click")
}

OdswiezDiagnozeUzytkownika(dzwiek := false) {
    global fbDiagRows, APP_VERSION, APP_EDITION, ikonaSciezka, optAiTryb, aiModel, newsletterEmail, listaKodow, logLista
    icoOk := (ikonaSciezka != "" && FileExist(ikonaSciezka))
    brPath := ZnajdzPrzegladarkeChromium()
    brName := "Brak (zainstaluj Edge / Chrome / Brave)"
    if (brPath != "") {
        brLow := StrLower(brPath)
        brName := InStr(brLow, "brave") ? "Brave (CDP gotowe)" : (InStr(brLow, "chrome") ? "Google Chrome (CDP gotowe)" : "Microsoft Edge (CDP gotowe)")
    }
    aiReady := CzyAiGotowe()
    aiTxt := aiReady ? (NazwaDostawcyAI() " / " aiModel (optAiTryb ? " (WŁ.)" : " (gotowe, WYŁ.)")) : "Brak klucza API / Ollama (tryb bez AI OK)"
    nlTxt := (newsletterEmail != "") ? ("Zapisano (DPAPI): " MaskujEmail(newsletterEmail)) : "Nie ustawiono (opcjonalne)"
    errCnt := 0, warnCnt := 0
    for it in logLista {
        if (it.typ = "ERR") {
            errCnt += 1
        } else if (it.typ = "WARN") {
            warnCnt += 1
        }
    }
    repDir := PobierzFolderRaportow()
    repCnt := 0
    if DirExist(repDir) {
        Loop Files, repDir "\report_*.json" {
            repCnt += 1
        }
    }
    fbDiagRows := [
        { label: "Wersja i ikona",         val: "v" APP_VERSION (APP_EDITION = "Admin" ? " - ADMIN" : "") " • " (icoOk ? "ikona OK" : "brak pliku .ico"), col: icoOk ? 0xFF34D399 : 0xFFFBBF24 },
        { label: "Silnik AI (opcjonalny)", val: aiTxt,                                                           col: aiReady ? 0xFF34D399 : 0xFF38BDF8 },
        { label: "Przeglądarka CDP",       val: brName,                                                          col: brPath != "" ? 0xFF34D399 : 0xFFF43F5E },
        { label: "E-mail do newslettera",  val: nlTxt,                                                           col: newsletterEmail != "" ? 0xFF34D399 : 0xFF94A3B8 },
        { label: "Sesja i konsola",        val: "Kodów: " listaKodow.Length " • Błędy: " errCnt " • Ostrz.: " warnCnt, col: errCnt > 0 ? 0xFFFBBF24 : 0xFF34D399 },
        { label: "Lokalne raporty (JSON)", val: repCnt " plik(ów) w %LocalAppData%\...\Reports",               col: 0xFF38BDF8 }
    ]
    if dzwiek {
        OdtworzDzwiekUI("check")
        PokazHUD("Odświeżono lokalną diagnozę", 0xFF34D399)
    }
}

KopiujDiagnozeUzytkownika() {
    global fbDiagRows, APP_VERSION, APP_EDITION
    if (fbDiagRows.Length = 0) {
        OdswiezDiagnozeUzytkownika(false)
    }
    out := "Promo Codes Finder v" APP_VERSION (APP_EDITION = "Admin" ? " - ADMIN" : "") " — Diagnoza lokalna (bez IP i bez sekretów)`r`n"
    for row in fbDiagRows {
        out .= "- " row.label ": " SanityzujLogDoRaportu(row.val) "`r`n"
    }
    A_Clipboard := out
    OdtworzDzwiekUI("click")
    PokazHUD("Skopiowano zanonimizowaną diagnozę", 0xFF34D399)
}

OtworzModalFeedback(startTab := "assistant") {
    global oknoOtwarte, oknoZminimalizowane, poleSklep, poleFbStore, poleFbMsg
    global modalTryb, modalZamykanie, modalAnim, modalHoverId, modalHoverAnim, ostatniInterwalAnim
    global fbTab, fbAttachLog, fbStatus, fbStatusKolor, fbAiAnswer, aktualnySklep

    if (!oknoOtwarte || oknoZminimalizowane) {
        PokazOknoPlynnie(true)
    }
    if (startTab != "assistant" && startTab != "diag" && startTab != "report") {
        startTab := "assistant"
    }
    OdtworzDzwiekUI("preset")
    fbTab := startTab
    fbAttachLog := false
    fbAiAnswer := ""
    fbStatus := (startTab = "report")
        ? "Twoje zgłoszenie trafi na GitHub Issues — przed wysłaniem zawsze sprawdzasz pełną treść."
        : "Zadaj pytanie — wbudowany Asystent lub Twoje AI pomoże od razu."
    fbStatusKolor := 0xFF38BDF8
    defDom := IsObject(aktualnySklep) ? aktualnySklep.domain : ""
    try {
        poleFbStore.Value := defDom
        poleFbMsg.Value := ""
    }
    OdswiezDiagnozeUzytkownika(false)
    UstawWidocznoscPolAI(false)
    UstawWidocznoscPolNL(false)
    UstawWidocznoscPolFB(false)
    modalTryb := "feedback"
    modalZamykanie := false
    modalAnim := 0.0
    modalHoverId := ""
    modalHoverAnim := Map()
    try DllCall("ShowWindow", "ptr", poleSklep.Hwnd, "int", 0)
    DopasujKontrolkiEdit()
    if (ostatniInterwalAnim != 7) {
        ostatniInterwalAnim := 7
        SetTimer(AnimTick, 7)
    }
    RenderUI()
}

AnulujFeedbackAI(powiadom := false) {
    global fbAiTask, fbAiGen, fbStatus, fbStatusKolor
    SetTimer(TikFeedbackAI, 0)
    fbAiGen += 1
    if IsObject(fbAiTask) {
        try fbAiTask.req.Abort()
        fbAiTask := 0
        if powiadom {
            fbStatus := "Anulowano zapytanie do lokalnego AI."
            fbStatusKolor := 0xFFFBBF24
        }
    }
}

OdpowiedzLokalnyAsystentPCF(pyt, sklep) {
    global listaKodow
    p := StrLower(pyt)
    sLbl := (sklep != "") ? sklep : "wybranego sklepu"
    if RegExMatch(p, "i)(newsletter|mail|powitaln|app|aplikacj|pierwsz)") {
        return "Kody z newslettera i aplikacji często działają tylko na pierwsze zamówienie lub wymagają zalogowania na nowe konto.`n1) Kliknij „E-mail / NL” nad wyszukiwarką, aby wygodnie zapisać się i wkleić kod z maila.`n2) Sprawdź w koszyku, czy produkt nie jest już przeceniony — kody powitalne rzadko łączą się z promocjami."
    }
    if RegExMatch(p, "i)(próg|prog|minimal|kwot|sztuk|wyklucz|regulamin|warunk|kategori)") {
        return "Na co zwrócić uwagę w warunkach kuponu dla " sLbl ":`n• Minimalna kwota koszyka (np. od 150 zł) liczona po odjęciu kosztów dostawy.`n• Produkty wyłączone (np. wyprzedaż, marki premium, elektronika lub karty podarunkowe).`n• Minimalna liczba sztuk albo wymóg konta / aplikacji mobilnej."
    }
    if RegExMatch(p, "i)(nie działa|nie dziala|problem|błąd|blad|odrzu|wygas|dlaczego)") {
        cnt := listaKodow.Length
        extra := (cnt > 0) ? ("`nW bieżącej sesji masz " cnt " kod(ów) — otwórz klikalne źródło przy wybranym kodzie, aby szybko sprawdzić dokładne warunki.") : ""
        return "Najczęstsze powody, dlaczego kod w koszyku " sLbl " nie przechodzi:`n• Przekroczona data ważności lub limit użyć puli kuponów.`n• Za niska wartość zamówienia, produkt już przeceniony albo wykluczona kategoria.`n• Kod działa wyłącznie w aplikacji mobilnej lub po zalogowaniu." extra
    }
    return "Chętnie pomogę! Wpisz konkretne pytanie (np. dlaczego kod nie działa, jak sprawdzić próg kwoty lub jak użyć kodu z newslettera).`nMożesz też w „Skonfiguruj AI” podłączyć bezpłatny klucz Gemini/Groq albo lokalną Ollamę — wtedy otrzymasz pełne odpowiedzi AI na dowolny temat."
}
WyslijPytanieFeedbackAI(allowThinkFlag := true) {
    global poleFbStore, poleFbMsg, fbAiTask, fbAiGen, fbStatus, fbStatusKolor, fbAiAnswer
    global aiProvider, aiApiKey, aiModel, aiBaseUrl, aktualnySklep, listaKodow

    if !CzyAiGotowe() {
        sklepOff := SanityzujLogDoRaportu(Trim(poleFbStore.Value))
        if (sklepOff = "" && IsObject(aktualnySklep)) {
            sklepOff := aktualnySklep.domain
        }
        fbAiAnswer := OdpowiedzLokalnyAsystentPCF(Trim(poleFbMsg.Value), sklepOff)
        fbStatus := "✦ Wbudowany Asystent (lokalny — połącz AI, aby pytać bez ograniczeń):"
        fbStatusKolor := 0xFF34D399
        OdtworzDzwiekUI("check")
        return
    }
    pyt := SanityzujLogDoRaportu(Trim(poleFbMsg.Value))
    if (pyt = "") {
        pyt := "Dlaczego kod rabatowy mógł nie zadziałać w koszyku i jak go poprawnie sprawdzić?"
    }
    sklep := SanityzujLogDoRaportu(Trim(poleFbStore.Value))
    if (sklep = "" && IsObject(aktualnySklep)) {
        sklep := aktualnySklep.domain
    }
    kontekst := "Sklep: " (sklep != "" ? sklep : "nie podano") "`n"
    if (listaKodow.Length > 0) {
        kontekst .= "Ostatnio znalezione kody (max 5):`n"
        Loop Min(5, listaKodow.Length) {
            cc := listaKodow[A_Index]
            kontekst .= "- " cc.code " [" cc.status "]: " SubStr(cc.description, 1, 140) "`n"
        }
    }
    sys := 'Jesteś przyjaznym, pomocnym asystentem aplikacji Promo Codes Finder. Odpowiadasz naturalnie i konkretnie po polsku (maks. 5 krótkich zdań), tłumacząc warunki kuponów lub jak rozwiązać problem w koszyku. Zwróć JSON: {"tip":"twoja pomocna odpowiedź"}.'
    usr := kontekst "`nPytanie użytkownika: " SubStr(pyt, 1, 800)
    try {
        req := WyslijZapytanieAiSurowe(aiProvider, aiApiKey, aiModel, aiBaseUrl, sys, usr, false, true, 40000, 600, allowThinkFlag)
        if !IsObject(req) {
            fbAiAnswer := OdpowiedzLokalnyAsystentPCF(pyt, sklep)
            fbStatus := "Brak połączenia z AI — wyświetlam lokalną podpowiedź:"
            fbStatusKolor := 0xFFFBBF24
            return
        }
        fbAiGen += 1
        fbAiTask := { req: req, gen: fbAiGen, startTick: A_TickCount, noThinkRetried: !allowThinkFlag }
        fbStatus := "✦ Pytam Twoje AI (" NazwaDostawcyAI() " / " aiModel ")..."
        fbStatusKolor := 0xFF38BDF8
        fbAiAnswer := ""
        SetTimer(TikFeedbackAI, 80)
        OdtworzDzwiekUI("click")
    } catch as err {
        fbStatus := "Błąd AI: " SubStr(SanityzujLogDoRaportu(err.Message), 1, 140)
        fbStatusKolor := 0xFFF43F5E
    }
}

TikFeedbackAI() {
    global fbAiTask, fbAiGen, fbStatus, fbStatusKolor, fbAiAnswer, aiProvider
    if !IsObject(fbAiTask) {
        SetTimer(TikFeedbackAI, 0)
        return
    }
    t := fbAiTask
    if (t.gen != fbAiGen) {
        SetTimer(TikFeedbackAI, 0)
        return
    }
    gotowe := false
    try {
        gotowe := t.req.WaitForResponse(0)
    } catch {
        gotowe := false
    }
    if (!gotowe) {
        if (A_TickCount - t.startTick > 45000) {
            AnulujFeedbackAI(false)
            fbStatus := "Przekroczono czas oczekiwania na odpowiedź AI."
            fbStatusKolor := 0xFFF43F5E
        }
        return
    }
    SetTimer(TikFeedbackAI, 0)
    fbAiTask := 0
    try {
        st := t.req.Status
        body := WyciagnijTekstUTF8ZResponse(t.req)
        if (st = 200) {
            raw := WyciagnijTekstZOdpowiedziAI(aiProvider, body)
            parsed := JsonParse(raw)
            tip := ""
            if (IsObject(parsed) && (parsed is Map) && parsed.Has("tip")) {
                tip := Trim(String(parsed["tip"]))
            } else {
                tip := Trim(RegExReplace(raw, "(?is)^\s*\x60\x60\x60(?:json)?\s*|\s*\x60\x60\x60\s*$", ""))
            }
            if (tip != "") {
                fbAiAnswer := SubStr(SanityzujLogDoRaportu(tip), 1, 520)
                fbStatus := "✦ Odpowiedź Twojego AI (" NazwaDostawcyAI() "):"
                fbStatusKolor := 0xFF34D399
                OdtworzDzwiekUI("check")
            } else {
                fbStatus := "AI zwróciło pustą odpowiedź — spróbuj ponownie."
                fbStatusKolor := 0xFFFBBF24
            }
        } else if (st = 400 && RegExMatch(StrLower(body), "\bthink\b") && !(t.HasProp("noThinkRetried") && t.noThinkRetried)) {
            WyslijPytanieFeedbackAI(false)
            return
        } else {
            fbStatus := "Błąd API AI (HTTP " st "): " WyciagnijBladApiAI(body, 140)
            fbStatusKolor := 0xFFF43F5E
        }
    } catch as err {
        fbStatus := "Błąd odczytu odpowiedzi AI: " SubStr(SanityzujLogDoRaportu(err.Message), 1, 140)
        fbStatusKolor := 0xFFF43F5E
    }
}


