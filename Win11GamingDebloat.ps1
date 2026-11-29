<#
.SYNOPSIS
    Windows 11 Gaming Debloat - safe, reversible Windows 11 tweaks for gamers.

.DESCRIPTION
    Opens a window where you pick what to change. Every registry and service change
    is backed up first and can be undone with one click. A System Restore point is
    created before any change.

    Without parameters the GUI opens. Use -Silent for command-line mode.

.EXAMPLE
    .\Win11GamingDebloat.ps1
    Opens the GUI.

.EXAMPLE
    .\Win11GamingDebloat.ps1 -Preset Gaming -DryRun -Silent
    Shows what the Gaming preset would change, without changing anything.

.EXAMPLE
    .\Win11GamingDebloat.ps1 -Undo -Silent
    Reverts the most recent run.
#>
[CmdletBinding()]
param(
    [ValidateSet('Safe', 'Gaming')]
    [string]$Preset,
    [string[]]$Tweaks,
    [string[]]$Apps,
    [switch]$Silent,
    [switch]$DryRun,
    [switch]$Undo,
    [switch]$NoRestorePoint,
    [ValidateSet('en', 'sr')]
    [string]$Language,
    [switch]$ListTweaks,
    # Internal: redirect every registry write under HKCU\<this key> (used by the self-test).
    [string]$TestRegistryRoot
)

Set-StrictMode -Version 2
$ErrorActionPreference = 'Stop'

$Script:AppName = 'Windows 11 Gaming Debloat'
$Script:Version = '1.0.0'

# ---------------------------------------------------------------------------
#  Environment checks: Windows PowerShell 5.1, STA, admin
# ---------------------------------------------------------------------------
function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    (New-Object Security.Principal.WindowsPrincipal $id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

$Script:BoundArgs = $PSBoundParameters
function Get-RelaunchArgs {
    $list = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-File', "`"$PSCommandPath`"")
    foreach ($k in $Script:BoundArgs.Keys) {
        $v = $Script:BoundArgs[$k]
        if ($v -is [switch]) { if ($v.IsPresent) { $list += "-$k" } }
        elseif ($v -is [array]) { $list += "-$k"; $list += ('"' + ($v -join ',') + '"') }
        else { $list += "-$k"; $list += "`"$v`"" }
    }
    $list
}

$needsAdmin = -not ($DryRun -or $ListTweaks -or $TestRegistryRoot)
$isCore = $PSVersionTable.PSEdition -eq 'Core'
$notSta = [Threading.Thread]::CurrentThread.ApartmentState -ne 'STA'

if ($isCore -or ($notSta -and -not $Silent) -or ($needsAdmin -and -not (Test-Admin))) {
    $relaunch = Get-RelaunchArgs
    $exe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    if ($needsAdmin -and -not (Test-Admin)) {
        try { Start-Process -FilePath $exe -ArgumentList $relaunch -Verb RunAs | Out-Null }
        catch { Write-Host 'Administrator rights are required. / Potrebna su administratorska prava.' -ForegroundColor Red }
    } else {
        & $exe @relaunch
    }
    exit
}

$Script:IsAdmin = Test-Admin
if ($TestRegistryRoot) {
    $Script:DataDir = Join-Path $env:LOCALAPPDATA 'Win11GamingDebloat\SelfTest'
} elseif ($Script:IsAdmin) {
    $Script:DataDir = Join-Path $env:ProgramData 'Win11GamingDebloat'
} else {
    $Script:DataDir = Join-Path $env:LOCALAPPDATA 'Win11GamingDebloat'
}
$Script:BackupDir = Join-Path $Script:DataDir 'Backups'
$Script:LogDir = Join-Path $Script:DataDir 'Logs'
foreach ($d in @($Script:BackupDir, $Script:LogDir)) { if (-not (Test-Path $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null } }
$Script:LogFile = Join-Path $Script:LogDir ('log-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.txt')

# ---------------------------------------------------------------------------
#  Language
# ---------------------------------------------------------------------------
if (-not $Language) {
    $two = (Get-Culture).TwoLetterISOLanguageName
    if (@('sr', 'hr', 'bs', 'sh', 'me') -contains $two) { $Language = 'sr' } else { $Language = 'en' }
}
$Script:Lang = $Language

$Script:Strings = @{
    en = @{
        subtitle        = 'Safe, reversible tweaks for a faster, quieter Windows 11'
        presetSafe      = 'Safe'
        presetGaming    = 'Gaming'
        presetClear     = 'Clear'
        presets         = 'Presets:'
        tabPrivacy      = 'Privacy'
        tabAI           = 'AI features'
        tabGaming       = 'Gaming'
        tabInterface    = 'Interface'
        tabApps         = 'Apps'
        restorePoint    = 'Create a restore point first (recommended)'
        dryRun          = 'Preview only - change nothing'
        apply           = 'Apply'
        undo            = 'Undo last run'
        openFolder      = 'Logs & backups'
        admin           = 'Running as administrator'
        notAdmin        = 'Not administrator - preview mode only'
        confirmApply    = 'Apply {0} tweak(s) and remove {1} app(s)?'
        nothingSelected = 'Nothing is selected.'
        done            = 'Done. {0} change(s) made, backup saved.'
        doneNoChange    = 'Done. Nothing needed to change.'
        doneDry         = 'Preview finished. Nothing was changed.'
        restartExplorer = 'Some changes need Explorer to restart (the taskbar will blink). Restart it now?'
        rebootHint      = 'Some changes take effect after a restart or sign-out.'
        undoNone        = 'There is no run to undo.'
        undoConfirm     = 'Undo the run from {0}?'
        undoDone        = 'Undo finished.'
        appsNote        = 'Only apps that are installed on this PC are listed. Store, Xbox sign-in, Calculator, Photos, Notepad, Terminal and security apps are never removed.'
        noApps          = 'None of the known bloat apps are installed. Nice and clean!'
        alreadyApplied  = 'already applied'
        alreadySet      = '(already set)'
        notSet          = '(not set)'
        rpCreating      = 'Creating a restore point...'
        rpOk            = 'Restore point created.'
        rpFail          = 'Could not create a restore point: {0}'
        rpFailContinue  = 'A restore point could not be created. Continue anyway? (Changes can still be undone with "Undo last run".)'
        removing        = 'Removing app {0}'
        wouldRemove     = 'Would remove app {0}'
        notInstalled    = 'App {0} is not installed'
        appsReinstall   = 'Removed apps are not restored automatically. Reinstall them from the Microsoft Store if needed: {0}'
        riskLow         = 'safe'
        riskMed         = 'read the note'
        startRun        = 'Starting ({0})'
        modeDry         = 'preview'
        modeApply       = 'apply'
        modeTest        = 'self-test, redirected registry'
        noUndoCustom    = 'simulated in self-test mode'
        working         = 'Working... please wait.'
        error           = 'Error: {0}'
        langButton      = 'Srpski'
    }
    sr = @{
        subtitle        = 'Bezbedna podešavanja koja se mogu vratiti, za brži i tiši Windows 11'
        presetSafe      = 'Bezbedno'
        presetGaming    = 'Gaming'
        presetClear     = 'Poništi izbor'
        presets         = 'Profili:'
        tabPrivacy      = 'Privatnost'
        tabAI           = 'AI funkcije'
        tabGaming       = 'Gaming'
        tabInterface    = 'Izgled'
        tabApps         = 'Aplikacije'
        restorePoint    = 'Prvo napravi tačku vraćanja (preporučeno)'
        dryRun          = 'Samo pregled - ništa ne menjaj'
        apply           = 'Primeni'
        undo            = 'Vrati poslednje'
        openFolder      = 'Logovi i rezervne kopije'
        admin           = 'Pokrenuto kao administrator'
        notAdmin        = 'Nije administrator - samo pregled'
        confirmApply    = 'Primeniti {0} podešavanja i ukloniti {1} aplikacija?'
        nothingSelected = 'Ništa nije izabrano.'
        done            = 'Gotovo. Napravljeno izmena: {0}. Rezervna kopija je sačuvana.'
        doneNoChange    = 'Gotovo. Ništa nije trebalo menjati.'
        doneDry         = 'Pregled je završen. Ništa nije promenjeno.'
        restartExplorer = 'Neke izmene traže restart Explorera (taskbar će trepnuti). Restartovati ga sada?'
        rebootHint      = 'Neke izmene važe tek posle restarta ili odjave.'
        undoNone        = 'Nema ničega za vraćanje.'
        undoConfirm     = 'Vratiti izmene od {0}?'
        undoDone        = 'Vraćanje je završeno.'
        appsNote        = 'Prikazane su samo aplikacije koje postoje na ovom računaru. Store, Xbox prijava, Calculator, Photos, Notepad, Terminal i bezbednosne aplikacije se nikad ne uklanjaju.'
        noApps          = 'Nijedna poznata nepotrebna aplikacija nije instalirana. Čisto!'
        alreadyApplied  = 'već primenjeno'
        alreadySet      = '(već podešeno)'
        notSet          = '(nije postavljeno)'
        rpCreating      = 'Pravim tačku vraćanja...'
        rpOk            = 'Tačka vraćanja je napravljena.'
        rpFail          = 'Tačka vraćanja nije napravljena: {0}'
        rpFailContinue  = 'Tačka vraćanja nije mogla da se napravi. Nastaviti ipak? (Izmene se i dalje mogu vratiti dugmetom "Vrati poslednje".)'
        removing        = 'Uklanjam aplikaciju {0}'
        wouldRemove     = 'Bila bi uklonjena aplikacija {0}'
        notInstalled    = 'Aplikacija {0} nije instalirana'
        appsReinstall   = 'Uklonjene aplikacije se ne vraćaju automatski. Po potrebi ih instaliraj iz Microsoft Store-a: {0}'
        riskLow         = 'bezbedno'
        riskMed         = 'pročitaj napomenu'
        startRun        = 'Počinjem ({0})'
        modeDry         = 'pregled'
        modeApply       = 'primena'
        modeTest        = 'samotest, preusmeren registar'
        noUndoCustom    = 'simulirano u samotestu'
        working         = 'Radim... sačekaj.'
        error           = 'Greška: {0}'
        langButton      = 'English'
    }
}
function L([string]$key) { $Script:Strings[$Script:Lang][$key] }

# ---------------------------------------------------------------------------
#  Tweak catalog
#  Reg entries:  "HIVE|Key\Path|ValueName|Kind|Value"   ((default) = unnamed value)
#  Svc entries:  "ServiceName|Automatic|Manual|Disabled"
# ---------------------------------------------------------------------------
function New-Tweak {
    param($Id, $Cat, [string[]]$Presets = @(), $Risk = 'low', $En, $Sr, [string[]]$Reg = @(), [string[]]$Svc = @(), $Custom, $Restart)
    [pscustomobject]@{ Id = $Id; Cat = $Cat; Presets = $Presets; Risk = $Risk; En = $En; Sr = $Sr; Reg = $Reg; Svc = $Svc; Custom = $Custom; Restart = $Restart }
}

$CDM = 'HKCU|SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
$ADV = 'HKCU|SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$WAI = 'SOFTWARE\Policies\Microsoft\Windows\WindowsAI'

$Script:Catalog = @(
    # ----- Privacy -----
    New-Tweak -Id 'Telemetry' -Cat 'Privacy' -Presets Safe, Gaming `
        -En 'Reduce telemetry', 'Sets diagnostic data to the minimum and disables the Connected User Experiences service (DiagTrack). Windows Insider builds may need it back on.' `
        -Sr 'Smanji telemetriju', 'Svodi dijagnostičke podatke na minimum i gasi servis DiagTrack. Windows Insider verzije ga mogu tražiti nazad.' `
        -Reg 'HKLM|SOFTWARE\Policies\Microsoft\Windows\DataCollection|AllowTelemetry|DWord|0',
             'HKLM|SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection|AllowTelemetry|DWord|0',
             'HKCU|SOFTWARE\Microsoft\Siuf\Rules|NumberOfSIUFInPeriod|DWord|0' `
        -Svc 'DiagTrack|Disabled'

    New-Tweak -Id 'AdvertisingId' -Cat 'Privacy' -Presets Safe, Gaming `
        -En 'Disable advertising ID', 'Apps can no longer use your advertising ID for personalized ads.' `
        -Sr 'Isključi reklamni ID', 'Aplikacije više ne mogu da koriste tvoj reklamni ID za personalizovane reklame.' `
        -Reg 'HKCU|SOFTWARE\Microsoft\Windows\CurrentVersion\AdvertisingInfo|Enabled|DWord|0',
             'HKLM|SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo|DisabledByGroupPolicy|DWord|1'

    New-Tweak -Id 'ActivityHistory' -Cat 'Privacy' -Presets Safe, Gaming `
        -En 'Disable activity history', 'Windows stops collecting and uploading the list of apps and files you used.' `
        -Sr 'Isključi istoriju aktivnosti', 'Windows prestaje da beleži i šalje listu aplikacija i fajlova koje si koristio.' `
        -Reg 'HKLM|SOFTWARE\Policies\Microsoft\Windows\System|EnableActivityFeed|DWord|0',
             'HKLM|SOFTWARE\Policies\Microsoft\Windows\System|PublishUserActivities|DWord|0',
             'HKLM|SOFTWARE\Policies\Microsoft\Windows\System|UploadUserActivities|DWord|0'

    New-Tweak -Id 'Tailored' -Cat 'Privacy' -Presets Safe, Gaming `
        -En 'Disable tailored experiences', 'Microsoft stops using your diagnostic data for personalized tips and offers.' `
        -Sr 'Isključi "prilagođena iskustva"', 'Microsoft prestaje da koristi tvoje dijagnostičke podatke za savete i ponude.' `
        -Reg 'HKCU|SOFTWARE\Microsoft\Windows\CurrentVersion\Privacy|TailoredExperiencesWithDiagnosticDataEnabled|DWord|0'

    New-Tweak -Id 'Suggestions' -Cat 'Privacy' -Presets Safe, Gaming `
        -En 'Remove ads, tips and suggestions', 'No more suggested apps in Start, tips, "finish setting up your PC" screens, lock-screen ads and silently installed promo apps.' `
        -Sr 'Ukloni reklame, savete i predloge', 'Nema više predloženih aplikacija u Start meniju, saveta, ekrana "završi podešavanje", reklama na zaključanom ekranu i tiho instaliranih promo aplikacija.' `
        -Reg "$CDM|SilentInstalledAppsEnabled|DWord|0", "$CDM|SystemPaneSuggestionsEnabled|DWord|0",
             "$CDM|SoftLandingEnabled|DWord|0", "$CDM|RotatingLockScreenOverlayEnabled|DWord|0",
             "$CDM|SubscribedContent-310093Enabled|DWord|0", "$CDM|SubscribedContent-338388Enabled|DWord|0",
             "$CDM|SubscribedContent-338389Enabled|DWord|0", "$CDM|SubscribedContent-338393Enabled|DWord|0",
             "$CDM|SubscribedContent-353694Enabled|DWord|0", "$CDM|SubscribedContent-353696Enabled|DWord|0",
             "$ADV|Start_IrisRecommendations|DWord|0", "$ADV|Start_AccountNotifications|DWord|0",
             "$ADV|ShowSyncProviderNotifications|DWord|0",
             'HKCU|SOFTWARE\Microsoft\Windows\CurrentVersion\UserProfileEngagement|ScoobeSystemSettingEnabled|DWord|0'

    New-Tweak -Id 'ConsumerFeatures' -Cat 'Privacy' -Presets Safe, Gaming `
        -En 'Block automatic promo app installs', 'Stops Windows from installing sponsored apps and games on its own.' `
        -Sr 'Blokiraj automatsko instaliranje promo aplikacija', 'Windows više sam ne instalira sponzorisane aplikacije i igre.' `
        -Reg 'HKLM|SOFTWARE\Policies\Microsoft\Windows\CloudContent|DisableWindowsConsumerFeatures|DWord|1'

    New-Tweak -Id 'BingSearch' -Cat 'Privacy' -Presets Safe, Gaming `
        -En 'Disable Bing web results in Start search', 'Start search only looks at your PC. Faster and private. Also hides recent search suggestions in Explorer.' `
        -Sr 'Isključi Bing rezultate u Start pretrazi', 'Start pretraga gleda samo tvoj računar. Brže i privatnije. Takođe sakriva predloge pretrage u Exploreru.' `
        -Reg 'HKCU|SOFTWARE\Microsoft\Windows\CurrentVersion\Search|BingSearchEnabled|DWord|0',
             'HKCU|SOFTWARE\Policies\Microsoft\Windows\Explorer|DisableSearchBoxSuggestions|DWord|1' `
        -Restart 'Explorer'

    New-Tweak -Id 'Location' -Cat 'Privacy' -Risk 'med' `
        -En 'Turn off location access', 'Apps cannot use your location. Weather, Maps and Find my device will not know where you are.' `
        -Sr 'Isključi pristup lokaciji', 'Aplikacije ne mogu da koriste tvoju lokaciju. Vreme, Mape i "Pronađi moj uređaj" neće znati gde si.' `
        -Reg 'HKLM|SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location|Value|String|Deny'

    # ----- AI -----
    New-Tweak -Id 'Copilot' -Cat 'AI' -Presets Safe, Gaming `
        -En 'Disable Copilot', 'Turns off Windows Copilot and hides its taskbar button. Remove the Copilot app in the Apps tab too.' `
        -Sr 'Isključi Copilot', 'Gasi Windows Copilot i sakriva njegovo dugme na taskbaru. Copilot aplikaciju ukloni i u kartici Aplikacije.' `
        -Reg 'HKCU|SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot|TurnOffWindowsCopilot|DWord|1',
             'HKLM|SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot|TurnOffWindowsCopilot|DWord|1',
             "$ADV|ShowCopilotButton|DWord|0" `
        -Restart 'Explorer'

    New-Tweak -Id 'Recall' -Cat 'AI' -Presets Safe, Gaming `
        -En 'Disable Recall', 'Stops Windows from taking and analyzing snapshots of your screen (Copilot+ PCs).' `
        -Sr 'Isključi Recall', 'Windows prestaje da pravi i analizira snimke tvog ekrana (Copilot+ računari).' `
        -Reg "HKLM|$WAI|DisableAIDataAnalysis|DWord|1", "HKLM|$WAI|AllowRecallEnablement|DWord|0",
             "HKCU|$WAI|DisableAIDataAnalysis|DWord|1"

    New-Tweak -Id 'ClickToDo' -Cat 'AI' -Presets Safe, Gaming `
        -En 'Disable Click to Do', 'Turns off the AI overlay that analyzes what is on screen (Copilot+ PCs).' `
        -Sr 'Isključi Click to Do', 'Gasi AI sloj koji analizira sadržaj ekrana (Copilot+ računari).' `
        -Reg "HKLM|$WAI|DisableClickToDo|DWord|1", "HKCU|$WAI|DisableClickToDo|DWord|1"

    New-Tweak -Id 'AppAI' -Cat 'AI' -Risk 'med' `
        -En 'Disable AI in Notepad and Paint', 'Removes Copilot / image generation features from Notepad and Paint. Uses policies, so Settings may say "managed by your organization".' `
        -Sr 'Isključi AI u Notepad-u i Paint-u', 'Uklanja Copilot i generisanje slika iz Notepad-a i Paint-a. Koristi polise, pa Settings može da prikaže "upravlja vaša organizacija".' `
        -Reg 'HKLM|SOFTWARE\Policies\WindowsNotepad|DisableAIFeatures|DWord|1',
             'HKLM|SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint|DisableCocreator|DWord|1',
             'HKLM|SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint|DisableGenerativeFill|DWord|1',
             'HKLM|SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint|DisableImageCreator|DWord|1'

    # ----- Gaming -----
    New-Tweak -Id 'GameMode' -Cat 'Gaming' -Presets Safe, Gaming `
        -En 'Enable Game Mode', 'Windows prioritizes the game and pauses Windows Update installs and notifications while you play.' `
        -Sr 'Uključi Game Mode', 'Windows daje prednost igri i pauzira instalacije ažuriranja i obaveštenja dok igraš.' `
        -Reg 'HKCU|SOFTWARE\Microsoft\GameBar|AutoGameModeEnabled|DWord|1',
             'HKCU|SOFTWARE\Microsoft\GameBar|AllowAutoGameMode|DWord|1'

    New-Tweak -Id 'GameDVR' -Cat 'Gaming' -Presets Safe, Gaming `
        -En 'Disable background game recording', 'Turns off Game DVR ("record what happened") which costs FPS. Game Bar still works; Win+Alt+R recording is off until you undo.' `
        -Sr 'Isključi snimanje igre u pozadini', 'Gasi Game DVR ("snimi šta se desilo") koji troši FPS. Game Bar i dalje radi; snimanje Win+Alt+R je isključeno dok ne vratiš.' `
        -Reg 'HKCU|System\GameConfigStore|GameDVR_Enabled|DWord|0',
             'HKCU|SOFTWARE\Microsoft\Windows\CurrentVersion\GameDVR|AppCaptureEnabled|DWord|0'

    New-Tweak -Id 'MouseAccel' -Cat 'Gaming' -Presets Gaming `
        -En 'Disable mouse acceleration', 'Turns off "Enhance pointer precision" for consistent 1:1 aim. Takes effect after sign-out.' `
        -Sr 'Isključi ubrzanje miša', 'Gasi "Enhance pointer precision" za dosledno 1:1 nišanjenje. Važi posle odjave.' `
        -Reg 'HKCU|Control Panel\Mouse|MouseSpeed|String|0',
             'HKCU|Control Panel\Mouse|MouseThreshold1|String|0',
             'HKCU|Control Panel\Mouse|MouseThreshold2|String|0' `
        -Restart 'SignOut'

    New-Tweak -Id 'PowerPlan' -Cat 'Gaming' -Presets Gaming -Risk 'med' `
        -En 'Ultimate Performance power plan', 'Adds and activates the Ultimate Performance plan (CPU never parks). On laptops it drains the battery faster - use it plugged in.' `
        -Sr 'Ultimate Performance plan napajanja', 'Dodaje i uključuje Ultimate Performance plan (procesor ne štedi). Na laptopu brže prazni bateriju - koristi ga na struji.' `
        -Custom 'PowerPlan'

    New-Tweak -Id 'DeliveryOpt' -Cat 'Gaming' -Presets Safe, Gaming `
        -En 'Stop sharing updates with other PCs', 'Delivery Optimization will not upload Windows updates to other computers, saving your upload bandwidth (better ping).' `
        -Sr 'Zaustavi deljenje ažuriranja sa drugim računarima', 'Delivery Optimization više ne šalje ažuriranja drugim računarima, pa ti ostaje upload (bolji ping).' `
        -Reg 'HKLM|SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization|DODownloadMode|DWord|0'

    New-Tweak -Id 'StickyKeys' -Cat 'Gaming' -Presets Safe, Gaming `
        -En 'Disable Sticky Keys shortcut', 'Pressing Shift 5 times in a game no longer pops up the Sticky Keys window.' `
        -Sr 'Isključi prečicu za Sticky Keys', 'Kad 5 puta pritisneš Shift u igri, više ne iskače prozor za Sticky Keys.' `
        -Reg 'HKCU|Control Panel\Accessibility\StickyKeys|Flags|String|506',
             'HKCU|Control Panel\Accessibility\ToggleKeys|Flags|String|58',
             'HKCU|Control Panel\Accessibility\Keyboard Response|Flags|String|122'

    New-Tweak -Id 'StartupDelay' -Cat 'Gaming' -Presets Gaming `
        -En 'Remove startup app delay', 'Startup apps launch right after sign-in instead of waiting about 10 seconds.' `
        -Sr 'Ukloni kašnjenje startup aplikacija', 'Aplikacije sa starta se pokreću odmah posle prijave umesto posle ~10 sekundi.' `
        -Reg 'HKCU|SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Serialize|StartupDelayInMSec|DWord|0',
             'HKCU|SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Serialize|WaitForIdleState|DWord|0'

    New-Tweak -Id 'Services' -Cat 'Gaming' -Presets Gaming `
        -En 'Set unneeded services to manual', 'Downloaded Maps Manager starts only when needed and Retail Demo is disabled. Xbox services are left alone so Game Pass keeps working.' `
        -Sr 'Prebaci nepotrebne servise na ručno', 'Downloaded Maps Manager se pokreće samo po potrebi, a Retail Demo se gasi. Xbox servisi se ne diraju, pa Game Pass radi.' `
        -Svc 'MapsBroker|Manual', 'RetailDemo|Disabled'

    New-Tweak -Id 'HAGS' -Cat 'Gaming' -Risk 'med' `
        -En 'Hardware-accelerated GPU scheduling', 'Lets the graphics card manage its own memory (needed for DLSS Frame Generation). Requires a modern GPU and a restart. Undo it if you notice stutter.' `
        -Sr 'Hardware-accelerated GPU scheduling', 'Grafička sama upravlja memorijom (potrebno za DLSS Frame Generation). Treba moderna grafička i restart. Vrati ako primetiš seckanje.' `
        -Reg 'HKLM|SYSTEM\CurrentControlSet\Control\GraphicsDrivers|HwSchMode|DWord|2' `
        -Restart 'Reboot'

    New-Tweak -Id 'BackgroundApps' -Cat 'Gaming' -Risk 'med' `
        -En 'Block Store apps from running in background', 'Saves RAM and CPU. Store apps such as Phone Link or Teams will not show notifications while closed.' `
        -Sr 'Zabrani Store aplikacijama rad u pozadini', 'Štedi RAM i procesor. Store aplikacije kao Phone Link ili Teams neće slati obaveštenja kad su zatvorene.' `
        -Reg 'HKLM|SOFTWARE\Policies\Microsoft\Windows\AppPrivacy|LetAppsRunInBackground|DWord|2'

    New-Tweak -Id 'Hibernation' -Cat 'Gaming' -Risk 'med' `
        -En 'Disable hibernation', 'Frees several GB on the system drive (hiberfil.sys). Also turns off Fast Startup. Not recommended on laptops.' `
        -Sr 'Isključi hibernaciju', 'Oslobađa nekoliko GB na sistemskom disku (hiberfil.sys). Gasi i Fast Startup. Ne preporučuje se na laptopu.' `
        -Custom 'Hibernation'

    # ----- Interface -----
    New-Tweak -Id 'Widgets' -Cat 'Interface' -Presets Safe, Gaming `
        -En 'Disable Widgets', 'Removes the news / weather widgets board and its background process.' `
        -Sr 'Isključi Widgets', 'Uklanja tablu sa vestima i vremenom i njen proces u pozadini.' `
        -Reg 'HKLM|SOFTWARE\Policies\Microsoft\Dsh|AllowNewsAndInterests|DWord|0' `
        -Restart 'Explorer'

    New-Tweak -Id 'EndTask' -Cat 'Interface' -Presets Safe, Gaming `
        -En 'Add "End task" to taskbar right-click', 'Right-click a frozen game on the taskbar and close it instantly.' `
        -Sr 'Dodaj "End task" na desni klik taskbara', 'Desni klik na zaglavljenu igru na taskbaru i odmah je zatvoriš.' `
        -Reg 'HKCU|SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings|TaskbarEndTask|DWord|1' `
        -Restart 'Explorer'

    New-Tweak -Id 'FileExt' -Cat 'Interface' -Presets Safe, Gaming `
        -En 'Show file extensions', 'Shows .exe, .zip, .pdf etc. Helps you spot fake files like "game.pdf.exe".' `
        -Sr 'Prikaži ekstenzije fajlova', 'Prikazuje .exe, .zip, .pdf itd. Pomaže da prepoznaš lažne fajlove kao "igra.pdf.exe".' `
        -Reg "$ADV|HideFileExt|DWord|0" `
        -Restart 'Explorer'

    New-Tweak -Id 'ClassicMenu' -Cat 'Interface' `
        -En 'Classic right-click menu', 'Brings back the full Windows 10 style context menu without "Show more options".' `
        -Sr 'Klasičan meni na desni klik', 'Vraća pun meni na desni klik kao u Windows 10, bez "Show more options".' `
        -Reg 'HKCU|SOFTWARE\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32|(default)|String|' `
        -Restart 'Explorer'

    New-Tweak -Id 'TaskbarLeft' -Cat 'Interface' `
        -En 'Align taskbar to the left', 'Start button and icons on the left, like Windows 10.' `
        -Sr 'Poravnaj taskbar levo', 'Start dugme i ikonice levo, kao u Windows 10.' `
        -Reg "$ADV|TaskbarAl|DWord|0"

    New-Tweak -Id 'TaskView' -Cat 'Interface' `
        -En 'Hide Task View button', 'Removes the Task View button from the taskbar (Win+Tab still works).' `
        -Sr 'Sakrij Task View dugme', 'Uklanja Task View dugme sa taskbara (Win+Tab i dalje radi).' `
        -Reg "$ADV|ShowTaskViewButton|DWord|0"

    New-Tweak -Id 'SearchIcon' -Cat 'Interface' `
        -En 'Search box as icon only', 'Replaces the wide search box on the taskbar with a small icon.' `
        -Sr 'Pretraga samo kao ikonica', 'Široko polje za pretragu na taskbaru zamenjuje malom ikonicom.' `
        -Reg 'HKCU|SOFTWARE\Microsoft\Windows\CurrentVersion\Search|SearchboxTaskbarMode|DWord|1'

    New-Tweak -Id 'Transparency' -Cat 'Interface' `
        -En 'Disable transparency effects', 'Solid colors instead of blur. Slightly lighter on weak GPUs.' `
        -Sr 'Isključi providnost', 'Pune boje umesto zamućenja. Malo lakše za slabije grafičke.' `
        -Reg 'HKCU|SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize|EnableTransparency|DWord|0'

    New-Tweak -Id 'Animations' -Cat 'Interface' `
        -En 'Disable window animations', 'Windows open and minimize instantly. Takes effect after sign-out.' `
        -Sr 'Isključi animacije prozora', 'Prozori se otvaraju i spuštaju odmah. Važi posle odjave.' `
        -Reg 'HKCU|Control Panel\Desktop\WindowMetrics|MinAnimate|String|0', "$ADV|TaskbarAnimations|DWord|0" `
        -Restart 'SignOut'

    New-Tweak -Id 'DarkMode' -Cat 'Interface' `
        -En 'Dark mode', 'Switches Windows and apps to the dark theme.' `
        -Sr 'Tamna tema', 'Prebacuje Windows i aplikacije na tamnu temu.' `
        -Reg 'HKCU|SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize|AppsUseLightTheme|DWord|0',
             'HKCU|SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize|SystemUsesLightTheme|DWord|0'

    New-Tweak -Id 'OneDrive' -Cat 'Apps' -Risk 'med' `
        -En 'Uninstall OneDrive', 'Removes the OneDrive app. Your files stay in the cloud and in your user folder. Undo reinstalls it with winget.' `
        -Sr 'Deinstaliraj OneDrive', 'Uklanja OneDrive aplikaciju. Fajlovi ostaju u oblaku i u tvom korisničkom folderu. Vraćanje ga ponovo instalira preko winget-a.' `
        -Custom 'OneDrive'
)

# Bloat apps. Pattern is matched with -like against the package name.
function New-App($Id, $Name, [bool]$Default, $NoteEn, $NoteSr) {
    [pscustomobject]@{ Id = $Id; Name = $Name; Default = $Default; NoteEn = $NoteEn; NoteSr = $NoteSr }
}
$Script:AppCatalog = @(
    New-App 'Microsoft.BingNews' 'Microsoft News' $true
    New-App 'Microsoft.BingWeather' 'Weather' $true
    New-App 'Microsoft.BingFinance' 'Money' $true
    New-App 'Microsoft.BingSports' 'Sports' $true
    New-App 'Microsoft.GetStarted' 'Tips' $true
    New-App 'Microsoft.MicrosoftSolitaireCollection' 'Solitaire Collection' $true
    New-App 'Microsoft.MicrosoftOfficeHub' 'Microsoft 365 (Office hub)' $true
    New-App 'Microsoft.Todos' 'Microsoft To Do' $true
    New-App 'Microsoft.WindowsFeedbackHub' 'Feedback Hub' $true
    New-App 'Microsoft.WindowsMaps' 'Maps' $true
    New-App 'Microsoft.ZuneVideo' 'Movies & TV' $true
    New-App 'Clipchamp.Clipchamp' 'Clipchamp' $true
    New-App 'MicrosoftCorporationII.MicrosoftFamily' 'Family' $true
    New-App 'MSTeams' 'Microsoft Teams' $true
    New-App 'MicrosoftTeams' 'Microsoft Teams (classic)' $true
    New-App 'Microsoft.Windows.DevHome' 'Dev Home' $true
    New-App 'Microsoft.549981C3F5F10' 'Cortana' $true
    New-App 'Microsoft.MixedReality.Portal' 'Mixed Reality Portal' $true
    New-App 'Microsoft.SkypeApp' 'Skype' $true
    New-App 'Microsoft.Copilot' 'Copilot' $true
    New-App 'Microsoft.MicrosoftJournal' 'Journal' $true
    New-App 'Microsoft.PowerAutomateDesktop' 'Power Automate' $true
    New-App 'Microsoft.People' 'People' $true
    New-App '*CandyCrush*' 'Candy Crush' $true
    New-App '*BubbleWitch*' 'Bubble Witch' $true
    New-App '*TikTok*' 'TikTok' $true
    New-App '*Instagram*' 'Instagram' $true
    New-App '*Facebook*' 'Facebook' $true
    New-App 'Microsoft.OutlookForWindows' 'Outlook (new)' $false 'Remove only if you do not use it for e-mail.' 'Ukloni samo ako ga ne koristiš za mejl.'
    New-App 'MicrosoftCorporationII.QuickAssist' 'Quick Assist' $false 'Used when someone helps you remotely.' 'Koristi se kad ti neko pomaže na daljinu.'
    New-App 'Microsoft.MicrosoftStickyNotes' 'Sticky Notes' $false
    New-App 'Microsoft.WindowsSoundRecorder' 'Sound Recorder' $false
    New-App 'Microsoft.WindowsAlarms' 'Clock / Alarms' $false
    New-App 'Microsoft.YourPhone' 'Phone Link' $false 'Connects your Android/iPhone to the PC.' 'Povezuje telefon sa računarom.'
    New-App 'Microsoft.ZuneMusic' 'Media Player' $false
    New-App 'Microsoft.BingSearch' 'Bing app' $false
    New-App '*Netflix*' 'Netflix' $false
    New-App '*Disney*' 'Disney+' $false
    New-App '*AmazonVideo*' 'Prime Video' $false
    New-App '*SpotifyAB*' 'Spotify' $false
    New-App 'Microsoft.XboxGamingOverlay' 'Xbox Game Bar' $false 'Needed for the Game Bar overlay and some game features. Keep it unless you are sure.' 'Potreban za Game Bar i neke funkcije igara. Zadrži ga osim ako si siguran.'
    New-App 'Microsoft.GamingApp' 'Xbox app' $false 'Needed for PC Game Pass. Keep it if you use Game Pass.' 'Potreban za PC Game Pass. Zadrži ga ako koristiš Game Pass.'
)

# ---------------------------------------------------------------------------
#  Logging
# ---------------------------------------------------------------------------
$Script:LogCallback = $null
function Write-Log([string]$Message, [string]$Level = 'INFO') {
    $line = '{0} [{1}] {2}' -f (Get-Date -Format 'HH:mm:ss'), $Level, $Message
    try { Add-Content -Path $Script:LogFile -Value $line -Encoding UTF8 } catch { }
    if ($Script:LogCallback) { & $Script:LogCallback $line }
    else {
        $color = switch ($Level) { 'OK' { 'Green' } 'WARN' { 'Yellow' } 'ERROR' { 'Red' } 'DRY' { 'Cyan' } 'SKIP' { 'DarkGray' } default { 'Gray' } }
        Write-Host $line -ForegroundColor $color
    }
}

# ---------------------------------------------------------------------------
#  Registry engine (uses .NET directly so backups are exact)
# ---------------------------------------------------------------------------
function Resolve-RegTarget([string]$Hive, [string]$Key, [switch]$NoRedirect) {
    if ($TestRegistryRoot -and -not $NoRedirect) { return @{ Hive = 'HKCU'; Key = "$TestRegistryRoot\$Hive\$Key" } }
    @{ Hive = $Hive; Key = $Key }
}
function Open-BaseKey([string]$Hive) {
    $h = if ($Hive -eq 'HKLM') { [Microsoft.Win32.RegistryHive]::LocalMachine } else { [Microsoft.Win32.RegistryHive]::CurrentUser }
    [Microsoft.Win32.RegistryKey]::OpenBaseKey($h, [Microsoft.Win32.RegistryView]::Registry64)
}
function Get-RegName([string]$Name) { if ($Name -eq '(default)') { '' } else { $Name } }

function ConvertTo-RegData([string]$Kind, $Value) {
    switch ($Kind) {
        'DWord' { return [int]$Value }
        'QWord' { return [long]$Value }
        'Binary' { return [byte[]]@($Value) }
        'MultiString' { return [string[]]@($Value) }
        default { if ($null -eq $Value) { return '' } return [string]$Value }
    }
}

function Test-RegKey([string]$Hive, [string]$Key, [switch]$NoRedirect) {
    $t = Resolve-RegTarget $Hive $Key -NoRedirect:$NoRedirect
    $base = Open-BaseKey $t.Hive
    try {
        $k = $base.OpenSubKey($t.Key, $false)
        if ($k) { $k.Close(); return $true }
        return $false
    } catch { return $true } finally { $base.Close() }
}

function Get-RegState([string]$Hive, [string]$Key, [string]$Name) {
    $t = Resolve-RegTarget $Hive $Key
    $base = Open-BaseKey $t.Hive
    try {
        $k = $base.OpenSubKey($t.Key, $false)
        if (-not $k) { return [pscustomobject]@{ Exists = $false; Kind = $null; Value = $null } }
        try {
            $n = Get-RegName $Name
            if (@($k.GetValueNames()) -contains $n) {
                return [pscustomobject]@{
                    Exists = $true
                    Kind   = $k.GetValueKind($n).ToString()
                    Value  = $k.GetValue($n, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
                }
            }
            return [pscustomobject]@{ Exists = $false; Kind = $null; Value = $null }
        } finally { $k.Close() }
    } finally { $base.Close() }
}

function Set-RegState([string]$Hive, [string]$Key, [string]$Name, [string]$Kind, $Value) {
    $t = Resolve-RegTarget $Hive $Key
    $base = Open-BaseKey $t.Hive
    try {
        $k = $base.CreateSubKey($t.Key, $true)
        try { $k.SetValue((Get-RegName $Name), (ConvertTo-RegData $Kind $Value), [Microsoft.Win32.RegistryValueKind]$Kind) }
        finally { $k.Close() }
    } finally { $base.Close() }
}

function Remove-RegValueSafe([string]$Hive, [string]$Key, [string]$Name) {
    $t = Resolve-RegTarget $Hive $Key
    $base = Open-BaseKey $t.Hive
    try {
        $k = $base.OpenSubKey($t.Key, $true)
        if ($k) { try { $k.DeleteValue((Get-RegName $Name), $false) } finally { $k.Close() } }
    } finally { $base.Close() }
}

function Remove-RegKeyIfEmpty([string]$Hive, [string]$Key) {
    $t = Resolve-RegTarget $Hive $Key
    $base = Open-BaseKey $t.Hive
    try {
        $k = $base.OpenSubKey($t.Key, $false)
        if (-not $k) { return }
        $empty = ($k.ValueCount -eq 0 -and $k.SubKeyCount -eq 0)
        $k.Close()
        if ($empty) { $base.DeleteSubKey($t.Key, $false) }
    } finally { $base.Close() }
}

function Get-MissingKeys([string]$Hive, [string]$Key) {
    $missing = New-Object System.Collections.Generic.List[string]
    $path = ''
    foreach ($seg in $Key.Split('\')) {
        if ($path) { $path = "$path\$seg" } else { $path = $seg }
        if (-not (Test-RegKey $Hive $path)) { $missing.Add($path) }
    }
    , $missing.ToArray()
}

function ConvertFrom-RegSpec([string]$Spec) {
    $p = $Spec.Split('|')
    [pscustomobject]@{ Hive = $p[0]; Key = $p[1]; Name = $p[2]; Kind = $p[3]; Value = $p[4] }
}

function ConvertFrom-SvcSpec([string]$Spec) {
    $p = $Spec.Split('|')
    $start = switch ($p[1]) { 'Automatic' { 2 } 'Manual' { 3 } 'Disabled' { 4 } }
    [pscustomobject]@{ Service = $p[0]; Mode = $p[1]; Reg = (ConvertFrom-RegSpec "HKLM|SYSTEM\CurrentControlSet\Services\$($p[0])|Start|DWord|$start") }
}

function Test-ValueMatch($State, $Entry) {
    if (-not $State.Exists) { return $false }
    "$($State.Value)" -eq "$($Entry.Value)"
}

# ---------------------------------------------------------------------------
#  Backup
# ---------------------------------------------------------------------------
$Script:Backup = $null
$Script:BackupSeen = $null
function Start-Backup {
    $Script:Backup = New-Object System.Collections.Generic.List[object]
    $Script:BackupSeen = New-Object 'System.Collections.Generic.HashSet[string]'
}
function Add-RegBackup($Entry) {
    $id = "$($Entry.Hive)\$($Entry.Key)\$($Entry.Name)"
    if (-not $Script:BackupSeen.Add($id)) { return }
    $st = Get-RegState $Entry.Hive $Entry.Key $Entry.Name
    $Script:Backup.Add([pscustomobject]@{
        Type        = 'Reg'
        Hive        = $Entry.Hive
        Key         = $Entry.Key
        Name        = $Entry.Name
        Existed     = $st.Exists
        Kind        = $st.Kind
        Value       = $st.Value
        CreatedKeys = (Get-MissingKeys $Entry.Hive $Entry.Key)
    })
}
function Save-Backup {
    if ($Script:Backup.Count -eq 0) { return $null }
    $file = Join-Path $Script:BackupDir ('backup-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.json')
    $doc = [pscustomobject]@{
        App       = $Script:AppName
        Version   = $Script:Version
        Created   = (Get-Date).ToString('s')
        Computer  = $env:COMPUTERNAME
        User      = $env:USERNAME
        TestRoot  = $TestRegistryRoot
        Items     = $Script:Backup.ToArray()
    }
    $doc | ConvertTo-Json -Depth 6 | Set-Content -Path $file -Encoding UTF8
    $file
}
function Get-LatestBackup {
    Get-ChildItem -Path $Script:BackupDir -Filter 'backup-*.json' -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -notlike '*.undone.json' } |
        Sort-Object Name -Descending | Select-Object -First 1
}

# ---------------------------------------------------------------------------
#  Restore point
# ---------------------------------------------------------------------------
function New-SafetyRestorePoint {
    Write-Log (L 'rpCreating')
    $srKey = 'SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
    $freq = Get-RegState 'HKLM' $srKey 'SystemRestorePointCreationFrequency'
    try {
        try { Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction Stop } catch { }
        # Windows allows only one restore point per 24 h unless this is 0
        Set-RegState 'HKLM' $srKey 'SystemRestorePointCreationFrequency' 'DWord' 0
        Checkpoint-Computer -Description "$Script:AppName $(Get-Date -Format 'yyyy-MM-dd HH:mm')" -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
        Write-Log (L 'rpOk') 'OK'
        return $true
    } catch {
        Write-Log ((L 'rpFail') -f $_.Exception.Message) 'WARN'
        return $false
    } finally {
        try {
            if ($freq.Exists) { Set-RegState 'HKLM' $srKey 'SystemRestorePointCreationFrequency' $freq.Kind $freq.Value }
            else { Remove-RegValueSafe 'HKLM' $srKey 'SystemRestorePointCreationFrequency' }
        } catch { }
    }
}

# ---------------------------------------------------------------------------
#  Custom actions
# ---------------------------------------------------------------------------
function Get-ActiveSchemeGuid {
    $out = (& powercfg /getactivescheme) -join ' '
    if ($out -match '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})') { return $Matches[1] }
    $null
}

function Invoke-CustomApply([string]$Name, [bool]$Dry) {
    if ($TestRegistryRoot) { Write-Log "  ~ $Name : $(L 'noUndoCustom')" 'DRY'; return 0 }
    switch ($Name) {
        'PowerPlan' {
            $prev = Get-ActiveSchemeGuid
            $existing = (& powercfg /list) | Where-Object { $_ -match 'Ultimate Performance' -or $_ -match 'Ultimativn' }
            if ($existing -and ($existing -join ' ') -match '\*') { Write-Log "  = Ultimate Performance $(L 'alreadySet')" 'SKIP'; return 0 }
            if ($Dry) { Write-Log '  ~ powercfg: Ultimate Performance -> active' 'DRY'; return 0 }
            $new = $null; $created = $false
            if ($existing -and (($existing | Select-Object -First 1) -match '([0-9a-fA-F-]{36})')) { $new = $Matches[1] }
            else {
                $dup = (& powercfg -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61) -join ' '
                if ($dup -match '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})') { $new = $Matches[1]; $created = $true }
            }
            if (-not $new) {
                # Some Modern Standby laptops cannot create it; fall back to High performance
                $new = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
                Write-Log '  ! Ultimate Performance not available, using High performance' 'WARN'
            }
            & powercfg /setactive $new | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "powercfg /setactive $new failed" }
            $Script:Backup.Add([pscustomobject]@{ Type = 'Power'; Prev = $prev; New = $new; Created = $created })
            Write-Log "  + powercfg: $prev -> $new" 'OK'
            return 1
        }
        'Hibernation' {
            $st = Get-RegState 'HKLM' 'SYSTEM\CurrentControlSet\Control\Power' 'HibernateEnabled'
            if ($st.Exists -and "$($st.Value)" -eq '0') { Write-Log "  = hibernation $(L 'alreadySet')" 'SKIP'; return 0 }
            if ($Dry) { Write-Log '  ~ powercfg /hibernate off' 'DRY'; return 0 }
            & powercfg /hibernate off | Out-Null
            $Script:Backup.Add([pscustomobject]@{ Type = 'Hibernation'; Prev = 1 })
            Write-Log '  + powercfg /hibernate off' 'OK'
            return 1
        }
        'OneDrive' {
            $paths = @("$env:LOCALAPPDATA\Microsoft\OneDrive\OneDrive.exe", "${env:ProgramFiles}\Microsoft OneDrive\OneDrive.exe", "${env:ProgramFiles(x86)}\Microsoft OneDrive\OneDrive.exe")
            if (-not ($paths | Where-Object { Test-Path $_ })) { Write-Log "  = OneDrive $(L 'notSet')" 'SKIP'; return 0 }
            if ($Dry) { Write-Log '  ~ uninstall OneDrive' 'DRY'; return 0 }
            Get-Process OneDrive -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
            $done = $false
            if (Get-Command winget -ErrorAction SilentlyContinue) {
                & winget uninstall --id Microsoft.OneDrive -e --silent --accept-source-agreements | Out-Null
                $done = ($LASTEXITCODE -eq 0)
            }
            if (-not $done) {
                foreach ($setup in @("$env:SystemRoot\System32\OneDriveSetup.exe", "$env:SystemRoot\SysWOW64\OneDriveSetup.exe")) {
                    if (Test-Path $setup) { Start-Process $setup -ArgumentList '/uninstall' -Wait; $done = $true; break }
                }
            }
            if (-not $done) { throw 'OneDrive uninstaller not found' }
            $Script:Backup.Add([pscustomobject]@{ Type = 'OneDrive' })
            Write-Log '  + OneDrive uninstalled' 'OK'
            return 1
        }
    }
    0
}

# ---------------------------------------------------------------------------
#  Apps
# ---------------------------------------------------------------------------
$Script:InstalledApps = $null
function Get-InstalledAppNames {
    if ($null -ne $Script:InstalledApps) { return $Script:InstalledApps }
    try {
        if ($Script:IsAdmin) { $pk = Get-AppxPackage -AllUsers -ErrorAction Stop } else { $pk = Get-AppxPackage -ErrorAction Stop }
        $Script:InstalledApps = @($pk | ForEach-Object { $_.Name } | Sort-Object -Unique)
    } catch { $Script:InstalledApps = @() }
    $Script:InstalledApps
}
function Test-AppInstalled([string]$Pattern) { [bool](@(Get-InstalledAppNames) | Where-Object { $_ -like $Pattern }) }

function Remove-BloatApp($App, [bool]$Dry) {
    if (-not (Test-AppInstalled $App.Id)) { Write-Log ('  = ' + ((L 'notInstalled') -f $App.Name)) 'SKIP'; return 0 }
    if ($Dry -or $TestRegistryRoot) { Write-Log ('  ~ ' + ((L 'wouldRemove') -f $App.Name)) 'DRY'; return 0 }
    Write-Log ('  ' + ((L 'removing') -f $App.Name))
    $pk = @(Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue | Where-Object { $_.Name -like $App.Id })
    foreach ($p in $pk) {
        try { Remove-AppxPackage -Package $p.PackageFullName -AllUsers -ErrorAction Stop }
        catch {
            try { Remove-AppxPackage -Package $p.PackageFullName -ErrorAction Stop } catch { Write-Log ('    ' + $_.Exception.Message) 'WARN' }
        }
    }
    try {
        Get-AppxProvisionedPackage -Online -ErrorAction Stop | Where-Object { $_.DisplayName -like $App.Id } |
            ForEach-Object { Remove-AppxProvisionedPackage -Online -PackageName $_.PackageName -ErrorAction SilentlyContinue | Out-Null }
    } catch { }
    $Script:Backup.Add([pscustomobject]@{ Type = 'App'; Id = $App.Id; Name = $App.Name })
    Write-Log "  + $($App.Name)" 'OK'
    1
}

# ---------------------------------------------------------------------------
#  Tweak engine
# ---------------------------------------------------------------------------
function Get-TweakText($Tweak) { if ($Script:Lang -eq 'sr') { $Tweak.Sr } else { $Tweak.En } }

function Get-TweakEntries($Tweak) {
    $list = @()
    foreach ($r in $Tweak.Reg) { $list += ConvertFrom-RegSpec $r }
    foreach ($s in $Tweak.Svc) {
        $svc = ConvertFrom-SvcSpec $s
        if (Test-RegKey 'HKLM' "SYSTEM\CurrentControlSet\Services\$($svc.Service)" -NoRedirect) { $list += $svc.Reg }
    }
    $list
}

function Test-TweakApplied($Tweak) {
    if ($Tweak.Custom) { return $false }
    $entries = @(Get-TweakEntries $Tweak)
    if ($entries.Count -eq 0) { return $false }
    foreach ($e in $entries) {
        try { if (-not (Test-ValueMatch (Get-RegState $e.Hive $e.Key $e.Name) $e)) { return $false } } catch { return $false }
    }
    $true
}

function Invoke-Tweak($Tweak, [bool]$Dry) {
    $changed = 0
    Write-Log ('> ' + (Get-TweakText $Tweak)[0])
    foreach ($e in @(Get-TweakEntries $Tweak)) {
        $label = "$($e.Hive)\$($e.Key)\$($e.Name)"
        try {
            $st = Get-RegState $e.Hive $e.Key $e.Name
            if (Test-ValueMatch $st $e) { Write-Log "  = $label $(L 'alreadySet')" 'SKIP'; continue }
            $old = if ($st.Exists) { "$($st.Value)" } else { L 'notSet' }
            if ($Dry) { Write-Log "  ~ $label : $old -> $($e.Value)" 'DRY'; continue }
            Add-RegBackup $e
            Set-RegState $e.Hive $e.Key $e.Name $e.Kind $e.Value
            Write-Log "  + $label : $old -> $($e.Value)" 'OK'
            $changed++
        } catch {
            Write-Log ("  ! $label : " + $_.Exception.Message) 'ERROR'
        }
    }
    if (-not $Dry -and -not $TestRegistryRoot) {
        foreach ($s in $Tweak.Svc) {
            $svc = ConvertFrom-SvcSpec $s
            if ($svc.Mode -eq 'Disabled') { Stop-Service -Name $svc.Service -Force -ErrorAction SilentlyContinue }
        }
    }
    if ($Tweak.Custom) {
        try { $changed += Invoke-CustomApply $Tweak.Custom $Dry }
        catch { Write-Log ("  ! $($Tweak.Custom): " + $_.Exception.Message) 'ERROR' }
    }
    $changed
}

function Invoke-Debloat {
    param([object[]]$TweakList = @(), [object[]]$AppList = @(), [bool]$Dry, [bool]$RestorePoint, [scriptblock]$Confirm)
    $mode = if ($TestRegistryRoot) { L 'modeTest' } elseif ($Dry) { L 'modeDry' } else { L 'modeApply' }
    Write-Log ("$Script:AppName $Script:Version - " + ((L 'startRun') -f $mode))
    Start-Backup

    if (-not $Dry -and -not $TestRegistryRoot -and $RestorePoint) {
        if (-not (New-SafetyRestorePoint)) {
            $go = $false
            if ($Confirm) { $go = & $Confirm (L 'rpFailContinue') }
            if (-not $go) { Write-Log 'Stopped.' 'WARN'; return [pscustomobject]@{ Changed = 0; Backup = $null; Restart = @(); Stopped = $true } }
        }
    }

    $changed = 0
    $restart = @()
    foreach ($t in $TweakList) {
        $n = Invoke-Tweak $t $Dry
        $changed += $n
        if ($n -gt 0 -and $t.Restart) { $restart += $t.Restart }
    }
    if ($AppList.Count -gt 0) { Write-Log ('> ' + (L 'tabApps')) }
    foreach ($a in $AppList) {
        try { $changed += Remove-BloatApp $a $Dry } catch { Write-Log ("  ! $($a.Name): " + $_.Exception.Message) 'ERROR' }
    }

    $file = $null
    if (-not $Dry) { $file = Save-Backup }
    if ($Dry) { Write-Log (L 'doneDry') 'OK' }
    elseif ($changed -gt 0) { Write-Log ((L 'done') -f $changed) 'OK'; Write-Log "Backup: $file" }
    else { Write-Log (L 'doneNoChange') 'OK' }
    if ($restart -contains 'SignOut' -or $restart -contains 'Reboot') { Write-Log (L 'rebootHint') 'WARN' }
    [pscustomobject]@{ Changed = $changed; Backup = $file; Restart = @($restart | Sort-Object -Unique); Stopped = $false }
}

function Invoke-Undo([System.IO.FileInfo]$File) {
    Write-Log "Undo: $($File.Name)"
    $doc = Get-Content $File.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
    $items = @($doc.Items)
    [array]::Reverse($items)
    $apps = @()
    foreach ($it in $items) {
        try {
            switch ($it.Type) {
                'Reg' {
                    $label = "$($it.Hive)\$($it.Key)\$($it.Name)"
                    if ($it.Existed) {
                        $val = $it.Value
                        if ($it.Kind -eq 'Binary') { $val = [byte[]]@($it.Value) }
                        Set-RegState $it.Hive $it.Key $it.Name $it.Kind $val
                        Write-Log "  < $label = $val" 'OK'
                    } else {
                        Remove-RegValueSafe $it.Hive $it.Key $it.Name
                        Write-Log "  < $label (removed)" 'OK'
                    }
                    $created = @($it.CreatedKeys)
                    for ($i = $created.Count - 1; $i -ge 0; $i--) { if ($created[$i]) { Remove-RegKeyIfEmpty $it.Hive $created[$i] } }
                }
                'Power' {
                    if ($it.Prev) { & powercfg /setactive $it.Prev | Out-Null }
                    if ($it.Created -and $it.New) { & powercfg /delete $it.New | Out-Null }
                    Write-Log "  < powercfg -> $($it.Prev)" 'OK'
                }
                'Hibernation' { & powercfg /hibernate on | Out-Null; Write-Log '  < powercfg /hibernate on' 'OK' }
                'OneDrive' {
                    if (Get-Command winget -ErrorAction SilentlyContinue) {
                        & winget install --id Microsoft.OneDrive -e --silent --accept-package-agreements --accept-source-agreements | Out-Null
                        Write-Log '  < OneDrive reinstalled' 'OK'
                    } else { $apps += 'OneDrive' }
                }
                'App' { $apps += $it.Name }
            }
        } catch { Write-Log ('  ! ' + $_.Exception.Message) 'ERROR' }
    }
    Rename-Item -Path $File.FullName -NewName ($File.BaseName + '.undone.json')
    if ($apps.Count -gt 0) { Write-Log ((L 'appsReinstall') -f ($apps -join ', ')) 'WARN' }
    Write-Log (L 'undoDone') 'OK'
    Write-Log (L 'rebootHint') 'WARN'
}

function Restart-Explorer {
    Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 1500
    if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe }
}

function Get-PresetSelection([string]$Name) {
    $tw = @($Script:Catalog | Where-Object { $_.Presets -contains $Name })
    $ap = @($Script:AppCatalog | Where-Object { $_.Default -and (Test-AppInstalled $_.Id) })
    @{ Tweaks = $tw; Apps = $ap }
}

# ---------------------------------------------------------------------------
#  Command-line mode
# ---------------------------------------------------------------------------
if ($ListTweaks) {
    $Script:Catalog | ForEach-Object {
        [pscustomobject]@{ Id = $_.Id; Category = $_.Cat; Presets = ($_.Presets -join ','); Risk = $_.Risk; Name = (Get-TweakText $_)[0] }
    } | Format-Table -AutoSize | Out-String | Write-Host
    $Script:AppCatalog | ForEach-Object { [pscustomobject]@{ App = $_.Id; Name = $_.Name; Default = $_.Default } } |
        Format-Table -AutoSize | Out-String | Write-Host
    exit 0
}

if ($Silent) {
    if ($Undo) {
        $f = Get-LatestBackup
        if (-not $f) { Write-Log (L 'undoNone') 'WARN'; exit 0 }
        Invoke-Undo $f
        exit 0
    }
    $selTweaks = @(); $selApps = @()
    if ($Preset) { $p = Get-PresetSelection $Preset; $selTweaks = $p.Tweaks; $selApps = $p.Apps }
    if ($Tweaks) {
        $ids = @($Tweaks | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() })
        $unknown = @($ids | Where-Object { $id = $_; -not ($Script:Catalog | Where-Object { $_.Id -eq $id }) })
        if ($unknown.Count) { Write-Log ('Unknown tweak id: ' + ($unknown -join ', ')) 'ERROR'; exit 2 }
        $selTweaks = @($Script:Catalog | Where-Object { $ids -contains $_.Id })
    }
    if ($Apps) {
        $ids = @($Apps | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() })
        $selApps = @($Script:AppCatalog | Where-Object { $ids -contains $_.Id })
    }
    if (-not $selTweaks.Count -and -not $selApps.Count) { Write-Log (L 'nothingSelected') 'WARN'; exit 1 }
    $r = Invoke-Debloat -TweakList $selTweaks -AppList $selApps -Dry ([bool]$DryRun) -RestorePoint (-not $NoRestorePoint) -Confirm { param($m) $false }
    if ($r.Stopped) { exit 3 }
    exit 0
}

# ---------------------------------------------------------------------------
#  GUI
# ---------------------------------------------------------------------------
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms

[xml]$Xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Windows 11 Gaming Debloat" Width="980" Height="760" MinWidth="760" MinHeight="560"
        WindowStartupLocation="CenterScreen" Background="#14161B" Foreground="#E7E9EE" FontFamily="Segoe UI" FontSize="13">
  <Window.Resources>
    <Style TargetType="Button">
      <Setter Property="Background" Value="#262A33"/>
      <Setter Property="Foreground" Value="#E7E9EE"/>
      <Setter Property="BorderBrush" Value="#353A46"/>
      <Setter Property="Padding" Value="14,7"/>
      <Setter Property="Margin" Value="4,0"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="6" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.85"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="b" Property="Opacity" Value="0.4"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="CheckBox">
      <Setter Property="Foreground" Value="#E7E9EE"/>
      <Setter Property="Margin" Value="0,6"/>
      <Setter Property="VerticalContentAlignment" Value="Top"/>
    </Style>
    <Style TargetType="TabItem">
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="TabItem">
            <Border x:Name="tb" Padding="16,8" Margin="0,0,4,0" CornerRadius="6,6,0,0" Background="#1C1F26">
              <ContentPresenter ContentSource="Header" TextElement.Foreground="#AEB4C0"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsSelected" Value="True">
                <Setter TargetName="tb" Property="Background" Value="#262A33"/>
                <Setter TargetName="tb" Property="TextElement.Foreground" Value="#FFFFFF"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>
  <Grid Margin="18">
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="140"/>
    </Grid.RowDefinitions>

    <DockPanel Grid.Row="0">
      <Button x:Name="BtnLang" DockPanel.Dock="Right" VerticalAlignment="Top"/>
      <StackPanel>
        <TextBlock FontSize="24" FontWeight="Bold"><Run Text="Windows 11 "/><Run Text="Gaming" Foreground="#8B7CFF"/><Run Text=" Debloat"/></TextBlock>
        <TextBlock x:Name="TxtSubtitle" Foreground="#AEB4C0" Margin="0,2,0,0"/>
        <TextBlock x:Name="TxtAdmin" FontSize="11" Margin="0,4,0,0"/>
      </StackPanel>
    </DockPanel>

    <StackPanel Grid.Row="1" Orientation="Horizontal" Margin="0,14,0,10">
      <TextBlock x:Name="TxtPresets" VerticalAlignment="Center" Foreground="#AEB4C0" Margin="0,0,6,0"/>
      <Button x:Name="BtnSafe"/>
      <Button x:Name="BtnGaming" Background="#5B4BD6" BorderBrush="#6E5FE8"/>
      <Button x:Name="BtnClear"/>
    </StackPanel>

    <TabControl x:Name="Tabs" Grid.Row="2" Background="#1E2129" BorderBrush="#262A33" BorderThickness="0" Padding="0">
      <TabItem x:Name="TabPrivacy"><ScrollViewer VerticalScrollBarVisibility="Auto" Background="#1E2129"><StackPanel x:Name="PanelPrivacy" Margin="16,10"/></ScrollViewer></TabItem>
      <TabItem x:Name="TabAI"><ScrollViewer VerticalScrollBarVisibility="Auto" Background="#1E2129"><StackPanel x:Name="PanelAI" Margin="16,10"/></ScrollViewer></TabItem>
      <TabItem x:Name="TabGaming"><ScrollViewer VerticalScrollBarVisibility="Auto" Background="#1E2129"><StackPanel x:Name="PanelGaming" Margin="16,10"/></ScrollViewer></TabItem>
      <TabItem x:Name="TabInterface"><ScrollViewer VerticalScrollBarVisibility="Auto" Background="#1E2129"><StackPanel x:Name="PanelInterface" Margin="16,10"/></ScrollViewer></TabItem>
      <TabItem x:Name="TabApps"><ScrollViewer VerticalScrollBarVisibility="Auto" Background="#1E2129"><StackPanel x:Name="PanelApps" Margin="16,10"/></ScrollViewer></TabItem>
    </TabControl>

    <DockPanel Grid.Row="3" Margin="0,12,0,10">
      <StackPanel DockPanel.Dock="Right" Orientation="Horizontal">
        <Button x:Name="BtnFolder"/>
        <Button x:Name="BtnUndo"/>
        <Button x:Name="BtnApply" Background="#2EA043" BorderBrush="#3FB950" FontWeight="SemiBold" Padding="22,7"/>
      </StackPanel>
      <StackPanel VerticalAlignment="Center">
        <CheckBox x:Name="ChkRestore" IsChecked="True" Margin="0,2"/>
        <CheckBox x:Name="ChkDry" Margin="0,2"/>
      </StackPanel>
    </DockPanel>

    <TextBox x:Name="TxtLog" Grid.Row="4" IsReadOnly="True" Background="#0E1014" Foreground="#C9D1D9" BorderBrush="#262A33"
             FontFamily="Consolas" FontSize="12" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Auto" TextWrapping="NoWrap" Padding="8"/>
  </Grid>
</Window>
'@

$Window = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $Xaml))
$ui = @{}
foreach ($n in 'BtnLang', 'TxtSubtitle', 'TxtAdmin', 'TxtPresets', 'BtnSafe', 'BtnGaming', 'BtnClear', 'Tabs',
    'TabPrivacy', 'TabAI', 'TabGaming', 'TabInterface', 'TabApps', 'PanelPrivacy', 'PanelAI', 'PanelGaming', 'PanelInterface', 'PanelApps',
    'BtnFolder', 'BtnUndo', 'BtnApply', 'ChkRestore', 'ChkDry', 'TxtLog') { $ui[$n] = $Window.FindName($n) }

function Update-Ui { $Window.Dispatcher.Invoke([Action] {}, [Windows.Threading.DispatcherPriority]::Background) }
$Script:LogCallback = {
    param($line)
    $ui.TxtLog.AppendText($line + [Environment]::NewLine)
    $ui.TxtLog.ScrollToEnd()
    Update-Ui
}

$Script:TweakBoxes = @{}
$Script:AppBoxes = @{}
$bc = New-Object Windows.Media.BrushConverter

function New-ItemContent([string]$Title, [string]$Desc, [string]$Badge, [string]$BadgeColor, [string]$Extra) {
    $sp = New-Object Windows.Controls.StackPanel
    $sp.Margin = '6,0,0,0'
    $row = New-Object Windows.Controls.StackPanel
    $row.Orientation = 'Horizontal'
    $t = New-Object Windows.Controls.TextBlock
    $t.Text = $Title; $t.FontWeight = 'SemiBold'; $t.FontSize = 14
    [void]$row.Children.Add($t)
    if ($Badge) {
        $b = New-Object Windows.Controls.Border
        $b.CornerRadius = 8; $b.Padding = '7,1'; $b.Margin = '8,1,0,0'; $b.Background = $bc.ConvertFrom($BadgeColor)
        $bt = New-Object Windows.Controls.TextBlock
        $bt.Text = $Badge; $bt.FontSize = 11; $bt.Foreground = $bc.ConvertFrom('#FFFFFF')
        $b.Child = $bt
        [void]$row.Children.Add($b)
    }
    if ($Extra) {
        $x = New-Object Windows.Controls.TextBlock
        $x.Text = '  ' + [char]0x2713 + ' ' + $Extra; $x.FontSize = 11; $x.Foreground = $bc.ConvertFrom('#3FB950'); $x.Margin = '6,2,0,0'
        [void]$row.Children.Add($x)
    }
    [void]$sp.Children.Add($row)
    if ($Desc) {
        $d = New-Object Windows.Controls.TextBlock
        $d.Text = $Desc; $d.TextWrapping = 'Wrap'; $d.Foreground = $bc.ConvertFrom('#9AA1AE'); $d.Margin = '0,2,0,0'; $d.MaxWidth = 820
        [void]$sp.Children.Add($d)
    }
    $sp
}

function Build-Lists {
    $checkedT = @{}; foreach ($k in $Script:TweakBoxes.Keys) { $checkedT[$k] = $Script:TweakBoxes[$k].IsChecked }
    $checkedA = @{}; foreach ($k in $Script:AppBoxes.Keys) { $checkedA[$k] = $Script:AppBoxes[$k].IsChecked }
    foreach ($p in 'PanelPrivacy', 'PanelAI', 'PanelGaming', 'PanelInterface', 'PanelApps') { $ui[$p].Children.Clear() }
    $Script:TweakBoxes = @{}; $Script:AppBoxes = @{}

    foreach ($t in $Script:Catalog) {
        $txt = Get-TweakText $t
        $badge = if ($t.Risk -eq 'med') { L 'riskMed' } else { $null }
        $applied = $null
        if (Test-TweakApplied $t) { $applied = L 'alreadyApplied' }
        $cb = New-Object Windows.Controls.CheckBox
        $cb.Content = New-ItemContent $txt[0] $txt[1] $badge '#9A6700' $applied
        $cb.Tag = $t.Id
        if ($checkedT.ContainsKey($t.Id)) { $cb.IsChecked = $checkedT[$t.Id] }
        $Script:TweakBoxes[$t.Id] = $cb
        $panel = switch ($t.Cat) { 'Privacy' { 'PanelPrivacy' } 'AI' { 'PanelAI' } 'Gaming' { 'PanelGaming' } 'Interface' { 'PanelInterface' } 'Apps' { 'PanelApps' } }
        [void]$ui[$panel].Children.Add($cb)
    }

    $note = New-Object Windows.Controls.TextBlock
    $note.Text = L 'appsNote'; $note.TextWrapping = 'Wrap'; $note.Foreground = $bc.ConvertFrom('#AEB4C0'); $note.Margin = '0,10,0,6'
    [void]$ui.PanelApps.Children.Add($note)
    $any = $false
    foreach ($a in $Script:AppCatalog) {
        if (-not (Test-AppInstalled $a.Id)) { continue }
        $any = $true
        $noteText = if ($Script:Lang -eq 'sr') { $a.NoteSr } else { $a.NoteEn }
        $badge = if ($noteText) { L 'riskMed' } else { $null }
        $cb = New-Object Windows.Controls.CheckBox
        $cb.Content = New-ItemContent $a.Name $noteText $badge '#9A6700' $null
        $cb.Tag = $a.Id
        if ($checkedA.ContainsKey($a.Id)) { $cb.IsChecked = $checkedA[$a.Id] }
        $Script:AppBoxes[$a.Id] = $cb
        [void]$ui.PanelApps.Children.Add($cb)
    }
    if (-not $any) {
        $none = New-Object Windows.Controls.TextBlock
        $none.Text = L 'noApps'; $none.Foreground = $bc.ConvertFrom('#3FB950')
        [void]$ui.PanelApps.Children.Add($none)
    }
}

function Set-UiText {
    $ui.TxtSubtitle.Text = L 'subtitle'
    $ui.TxtPresets.Text = L 'presets'
    $ui.BtnSafe.Content = L 'presetSafe'
    $ui.BtnGaming.Content = L 'presetGaming'
    $ui.BtnClear.Content = L 'presetClear'
    $ui.TabPrivacy.Header = L 'tabPrivacy'
    $ui.TabAI.Header = L 'tabAI'
    $ui.TabGaming.Header = L 'tabGaming'
    $ui.TabInterface.Header = L 'tabInterface'
    $ui.TabApps.Header = L 'tabApps'
    $ui.ChkRestore.Content = L 'restorePoint'
    $ui.ChkDry.Content = L 'dryRun'
    $ui.BtnApply.Content = L 'apply'
    $ui.BtnUndo.Content = L 'undo'
    $ui.BtnFolder.Content = L 'openFolder'
    $ui.BtnLang.Content = L 'langButton'
    if ($Script:IsAdmin) { $ui.TxtAdmin.Text = [char]0x25CF + ' ' + (L 'admin'); $ui.TxtAdmin.Foreground = $bc.ConvertFrom('#3FB950') }
    else { $ui.TxtAdmin.Text = [char]0x25CF + ' ' + (L 'notAdmin'); $ui.TxtAdmin.Foreground = $bc.ConvertFrom('#D29922') }
    Build-Lists
}

function Select-Preset([string]$Name) {
    foreach ($t in $Script:Catalog) { $Script:TweakBoxes[$t.Id].IsChecked = ($Name -and $t.Presets -contains $Name) }
    foreach ($a in $Script:AppCatalog) { if ($Script:AppBoxes.ContainsKey($a.Id)) { $Script:AppBoxes[$a.Id].IsChecked = ([bool]$Name -and $a.Default) } }
}

function Set-Busy([bool]$Busy) {
    foreach ($b in 'BtnApply', 'BtnUndo', 'BtnSafe', 'BtnGaming', 'BtnClear', 'BtnLang') { $ui[$b].IsEnabled = -not $Busy }
    if ($Busy) { $Window.Cursor = [Windows.Input.Cursors]::Wait } else { $Window.Cursor = $null }
}

function Show-Question([string]$Text) {
    [Windows.MessageBox]::Show($Window, $Text, $Script:AppName, 'YesNo', 'Question') -eq 'Yes'
}

$ui.BtnLang.Add_Click({ if ($Script:Lang -eq 'sr') { $Script:Lang = 'en' } else { $Script:Lang = 'sr' }; Set-UiText })
$ui.BtnSafe.Add_Click({ Select-Preset 'Safe' })
$ui.BtnGaming.Add_Click({ Select-Preset 'Gaming' })
$ui.BtnClear.Add_Click({ Select-Preset $null })
$ui.BtnFolder.Add_Click({ Start-Process explorer.exe $Script:DataDir })

$ui.BtnApply.Add_Click({
    $selT = @($Script:Catalog | Where-Object { $Script:TweakBoxes[$_.Id].IsChecked })
    $selA = @($Script:AppCatalog | Where-Object { $Script:AppBoxes.ContainsKey($_.Id) -and $Script:AppBoxes[$_.Id].IsChecked })
    if (-not $selT.Count -and -not $selA.Count) { [void][Windows.MessageBox]::Show($Window, (L 'nothingSelected'), $Script:AppName); return }
    $dry = [bool]$ui.ChkDry.IsChecked -or -not $Script:IsAdmin
    if (-not $dry -and -not (Show-Question ((L 'confirmApply') -f $selT.Count, $selA.Count))) { return }
    Set-Busy $true
    try {
        $r = Invoke-Debloat -TweakList $selT -AppList $selA -Dry $dry -RestorePoint ([bool]$ui.ChkRestore.IsChecked) -Confirm { param($m) Show-Question $m }
        if (-not $dry -and -not $r.Stopped) {
            $Script:InstalledApps = $null
            Build-Lists
            if ($r.Restart -contains 'Explorer' -and (Show-Question (L 'restartExplorer'))) { Restart-Explorer }
            $msg = if ($r.Changed -gt 0) { (L 'done') -f $r.Changed } else { L 'doneNoChange' }
            if ($r.Restart -contains 'SignOut' -or $r.Restart -contains 'Reboot') { $msg += "`n`n" + (L 'rebootHint') }
            [void][Windows.MessageBox]::Show($Window, $msg, $Script:AppName)
        }
    } catch {
        Write-Log ((L 'error') -f $_.Exception.Message) 'ERROR'
    } finally { Set-Busy $false }
})

$ui.BtnUndo.Add_Click({
    if (-not $Script:IsAdmin) { [void][Windows.MessageBox]::Show($Window, (L 'notAdmin'), $Script:AppName); return }
    $f = Get-LatestBackup
    if (-not $f) { [void][Windows.MessageBox]::Show($Window, (L 'undoNone'), $Script:AppName); return }
    $when = $f.LastWriteTime.ToString('dd.MM.yyyy HH:mm')
    if (-not (Show-Question ((L 'undoConfirm') -f $when))) { return }
    Set-Busy $true
    try {
        Invoke-Undo $f
        Build-Lists
        if (Show-Question (L 'restartExplorer')) { Restart-Explorer }
    } catch { Write-Log ((L 'error') -f $_.Exception.Message) 'ERROR' }
    finally { Set-Busy $false }
})

if (-not $Script:IsAdmin) { $ui.ChkDry.IsChecked = $true; $ui.ChkDry.IsEnabled = $false; $ui.ChkRestore.IsEnabled = $false }

Set-UiText
if ($Preset) { Select-Preset $Preset } else { Select-Preset 'Safe' }
Write-Log "$Script:AppName $Script:Version | Windows $([Environment]::OSVersion.Version) | log: $Script:LogFile"

# Internal: render the window to a PNG instead of showing it (used for screenshots / tests)
if ($env:W11GD_RENDER) {
    if ($env:W11GD_TAB) { $ui.Tabs.SelectedIndex = [int]$env:W11GD_TAB }
    # Screenshots show the normal (administrator) state the user will see
    $ui.TxtAdmin.Text = [char]0x25CF + ' ' + (L 'admin'); $ui.TxtAdmin.Foreground = $bc.ConvertFrom('#3FB950')
    $ui.ChkDry.IsChecked = $false; $ui.ChkDry.IsEnabled = $true; $ui.ChkRestore.IsEnabled = $true
    $ui.TxtLog.Text = ''
    Write-Log "$Script:AppName $Script:Version | Windows 11 | Ready"
    $root = $Window.Content
    $root.Measure((New-Object Windows.Size 980, 760))
    $root.Arrange((New-Object Windows.Rect 0, 0, 980, 760))
    $root.UpdateLayout()
    Update-Ui
    $bmp = New-Object Windows.Media.Imaging.RenderTargetBitmap 980, 760, 96, 96, ([Windows.Media.PixelFormats]::Pbgra32)
    $bg = New-Object Windows.Media.DrawingVisual
    $dc = $bg.RenderOpen(); $dc.DrawRectangle($Window.Background, $null, (New-Object Windows.Rect 0, 0, 980, 760)); $dc.Close()
    $bmp.Render($bg); $bmp.Render($root)
    $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder
    $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bmp))
    $fs = [IO.File]::Create($env:W11GD_RENDER); $enc.Save($fs); $fs.Close()
    exit 0
}

[void]$Window.ShowDialog()
