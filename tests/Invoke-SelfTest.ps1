<#
.SYNOPSIS
    Self-test for Windows 11 Gaming Debloat. Changes nothing on the system.

    1. Parses the script and checks for syntax errors.
    2. Runs every tweak in preview (dry-run) mode.
    3. Applies every tweak into a throw-away registry key (HKCU\Software\W11GD-SelfTest),
       checks that the values were written, runs Undo and checks that everything is gone.

    No administrator rights are needed.
#>
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$script = Join-Path $root 'Win11GamingDebloat.ps1'
$ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$testKey = 'Software\W11GD-SelfTest'
$fail = 0
function Pass($m) { Write-Host "[PASS] $m" -ForegroundColor Green }
function Fail($m) { Write-Host "[FAIL] $m" -ForegroundColor Red; $script:fail++ }

# 1. Syntax
$tokens = $null; $errors = $null
[void][System.Management.Automation.Language.Parser]::ParseFile($script, [ref]$tokens, [ref]$errors)
if ($errors.Count) { $errors | ForEach-Object { Fail "Syntax: $($_.Message) (line $($_.Extent.StartLineNumber))" } } else { Pass 'Script parses without errors' }

# 1b. File must have a UTF-8 BOM so Windows PowerShell 5.1 reads Serbian letters correctly
$bytes = [IO.File]::ReadAllBytes($script)
if ($bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) { Pass 'UTF-8 BOM present' } else { Fail 'UTF-8 BOM missing' }

# 2. List + dry run of every tweak
$allIds = 'Telemetry,AdvertisingId,ActivityHistory,Tailored,Suggestions,ConsumerFeatures,BingSearch,Location,Copilot,Recall,ClickToDo,AppAI,GameMode,GameDVR,MouseAccel,PowerPlan,DeliveryOpt,StickyKeys,StartupDelay,Services,HAGS,BackgroundApps,Hibernation,Widgets,EndTask,FileExt,ClassicMenu,TaskbarLeft,TaskView,SearchIcon,Transparency,Animations,DarkMode,OneDrive'
$out = & $ps -NoProfile -ExecutionPolicy Bypass -File $script -ListTweaks -Language en 2>&1 | Out-String
if ($LASTEXITCODE -eq 0 -and $out -match 'Telemetry') { Pass 'ListTweaks works' } else { Fail "ListTweaks: $out" }
foreach ($id in $allIds.Split(',')) { if ($out -notmatch "\b$id\b") { Fail "Tweak id $id missing from catalog" } }

# 2b. Every language has every text, with the same {0} placeholders
$out = & $ps -NoProfile -ExecutionPolicy Bypass -File $script -CheckTranslations 2>&1 | Out-String
if ($LASTEXITCODE -eq 0) { Pass ($out.Trim()) } else { Fail "Translations:`n$out" }

# 2c. Every language runs a full preview without errors
foreach ($lang in 'sr', 'es', 'de', 'fr', 'it') {
    $o = & $ps -NoProfile -ExecutionPolicy Bypass -File $script -Silent -DryRun -NoRestorePoint -Preset Gaming -Language $lang 2>&1 | Out-String
    if ($LASTEXITCODE -eq 0 -and $o -notmatch '\[ERROR\]') { Pass "Dry run in '$lang'" } else { Fail "Dry run in '$lang': $o" }
}

$out = & $ps -NoProfile -ExecutionPolicy Bypass -File $script -Silent -DryRun -NoRestorePoint -Preset Gaming -Language en 2>&1 | Out-String
if ($LASTEXITCODE -eq 0 -and $out -match 'Preview finished' -and $out -notmatch '\[ERROR\]') { Pass 'Dry run of Gaming preset' } else { Fail "Dry run: $out" }

# 3. Apply into a redirected registry, then undo
Remove-Item "HKCU:\$testKey" -Recurse -Force -ErrorAction SilentlyContinue
$out = & $ps -NoProfile -ExecutionPolicy Bypass -File $script -Silent -NoRestorePoint -Tweaks $allIds -Language en -TestRegistryRoot $testKey 2>&1 | Out-String
if ($LASTEXITCODE -eq 0 -and $out -notmatch '\[ERROR\]') { Pass 'Apply (redirected) finished without errors' } else { Fail "Apply: $out" }

$checks = @(
    @('HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection', 'AllowTelemetry', 0),
    @('HKCU\System\GameConfigStore', 'GameDVR_Enabled', 0),
    @('HKCU\Control Panel\Mouse', 'MouseThreshold1', '0'),
    @('HKCU\Control Panel\Accessibility\StickyKeys', 'Flags', '506'),
    @('HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI', 'DisableAIDataAnalysis', 1),
    @('HKCU\SOFTWARE\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32', '(default)', ''),
    @('HKLM\SYSTEM\CurrentControlSet\Services\DiagTrack', 'Start', 4)
)
foreach ($c in $checks) {
    $p = "HKCU:\$testKey\$($c[0])"
    try {
        $v = (Get-Item $p).GetValue($(if ($c[1] -eq '(default)') { '' } else { $c[1] }), $null)
        if ("$v" -eq "$($c[2])" -and $null -ne $v) { Pass "Written: $($c[0])\$($c[1]) = $v" } else { Fail "Wrong value at $($c[0])\$($c[1]): '$v'" }
    } catch { Fail "Missing $($c[0])\$($c[1])" }
}

# Pre-existing value must be restored (not deleted) by undo
$out = & $ps -NoProfile -ExecutionPolicy Bypass -File $script -Silent -Undo -Language en -TestRegistryRoot $testKey 2>&1 | Out-String
if ($LASTEXITCODE -eq 0 -and $out -match 'Undo finished' -and $out -notmatch '\[ERROR\]') { Pass 'Undo finished without errors' } else { Fail "Undo: $out" }

$left = @(Get-ChildItem "HKCU:\$testKey" -Recurse -ErrorAction SilentlyContinue | Where-Object { $_.ValueCount -gt 0 })
if ($left.Count -eq 0) { Pass 'Undo removed every value it created' } else { Fail ('Values left after undo: ' + ($left.Name -join '; ')) }

# Round 2: a value that existed before must come back with its old content
New-Item "HKCU:\$testKey\HKCU\Control Panel\Mouse" -Force | Out-Null
Set-ItemProperty "HKCU:\$testKey\HKCU\Control Panel\Mouse" -Name MouseSpeed -Value '1'
& $ps -NoProfile -ExecutionPolicy Bypass -File $script -Silent -NoRestorePoint -Tweaks MouseAccel -TestRegistryRoot $testKey | Out-Null
$mid = (Get-ItemProperty "HKCU:\$testKey\HKCU\Control Panel\Mouse").MouseSpeed
& $ps -NoProfile -ExecutionPolicy Bypass -File $script -Silent -Undo -TestRegistryRoot $testKey | Out-Null
$after = (Get-ItemProperty "HKCU:\$testKey\HKCU\Control Panel\Mouse").MouseSpeed
if ($mid -eq '0' -and $after -eq '1') { Pass 'Existing value restored to its original content' } else { Fail "Restore of existing value: during=$mid after=$after" }

Remove-Item "HKCU:\$testKey" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item (Join-Path $env:LOCALAPPDATA 'Win11GamingDebloat\SelfTest') -Recurse -Force -ErrorAction SilentlyContinue

Write-Host ''
if ($fail) { Write-Host "$fail test(s) FAILED" -ForegroundColor Red; exit 1 } else { Write-Host 'All tests passed' -ForegroundColor Green; exit 0 }
