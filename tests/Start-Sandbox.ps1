<#
.SYNOPSIS
    Opens Windows Sandbox with this project mapped in, so the tool can be tested
    for real without touching your own Windows. Requires Windows 11 Pro and the
    "Windows Sandbox" optional feature (Settings > System > Optional features).
#>
$root = Split-Path $PSScriptRoot -Parent
$wsb = Join-Path $env:TEMP 'Win11GamingDebloat-Test.wsb'
@"
<Configuration>
  <MappedFolders>
    <MappedFolder>
      <HostFolder>$root</HostFolder>
      <SandboxFolder>C:\Win11GamingDebloat</SandboxFolder>
      <ReadOnly>true</ReadOnly>
    </MappedFolder>
  </MappedFolders>
  <LogonCommand>
    <Command>explorer.exe C:\Win11GamingDebloat</Command>
  </LogonCommand>
</Configuration>
"@ | Set-Content -Path $wsb -Encoding UTF8

if (-not (Get-Command WindowsSandbox.exe -ErrorAction SilentlyContinue)) {
    Write-Host 'Windows Sandbox is not enabled. Enable it in "Turn Windows features on or off", restart, and run this again.' -ForegroundColor Yellow
    exit 1
}
Start-Process $wsb
Write-Host 'Sandbox is starting. Inside it, double-click Run.bat in the folder that opens.'
