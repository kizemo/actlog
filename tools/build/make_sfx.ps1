# FluxLog SFX installer builder.
#
# Produces a single double-clickable installer exe:
#     7z.sfx module + SFX config + LZMA2 payload archive   (byte concatenation)
#
# The installer extracts to %LOCALAPPDATA%\Programs\fluxlog (no admin needed),
# then runs install_post.ps1 which creates the desktop shortcut and starts the app.
#
# ASCII only. Usage:
#   pwsh -NoProfile -ExecutionPolicy Bypass -File tools\build\make_sfx.ps1
param(
  [string]$ReleaseDir = '',
  [string]$IconPath  = '',
  [ValidateSet('light','dark')]
  [string]$IconTheme = 'light',
  [string]$InstallScript = '',
  [string]$StageRoot = '',
  [string]$OutExe   = ''
)

$ErrorActionPreference = 'Stop'

# The repo root is derived from the script location, never hard-coded: the
# project directory is renamed at the very end of the batch, and a hard-coded
# absolute path would break every device that runs this script afterwards.
$RepoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
if ([string]::IsNullOrEmpty($ReleaseDir)) {
  $ReleaseDir = Join-Path $RepoRoot 'apps\desktop\build\windows\x64\runner\Release'
}
if ([string]::IsNullOrEmpty($IconPath)) {
  # Theme selection (B65): light -> app_icon.ico, dark -> app_icon_dark.ico.
  if ($IconTheme -eq 'dark') {
    $IconPath = Join-Path $RepoRoot 'apps\desktop\windows\runner\resources\app_icon_dark.ico'
  } else {
    $IconPath = Join-Path $RepoRoot 'apps\desktop\windows\runner\resources\app_icon.ico'
  }
}
if ([string]::IsNullOrEmpty($InstallScript)) {
  $InstallScript = Join-Path $RepoRoot 'tools\installer\install_post.ps1'
}
if ([string]::IsNullOrEmpty($StageRoot)) {
  $StageRoot = Join-Path $RepoRoot '.superpowers'
}
$sevenZip = 'C:\Program Files\7-Zip\7z.exe'
$sfxModule = 'C:\Program Files\7-Zip\7z.sfx'

if (-not (Test-Path $ReleaseDir)) { throw "release dir missing: $ReleaseDir" }
if (-not (Test-Path $sevenZip)) { throw "7z.exe missing: $sevenZip" }
if (-not (Test-Path $sfxModule)) { throw "7z.sfx missing: $sfxModule" }
if (-not (Test-Path $InstallScript)) { throw "install_post.ps1 missing: $InstallScript" }

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
if ([string]::IsNullOrEmpty($OutExe)) {
  $releaseRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
  $OutExe = Join-Path (Join-Path $releaseRoot 'release') ("fluxlog-Setup-1.0.0_$stamp.exe")
}

$stage = Join-Path $StageRoot ("sfx_stage_$stamp")
$payload = Join-Path $StageRoot ("fluxlog_payload_$stamp.7z")
$config = Join-Path $StageRoot ("sfx_config_$stamp.txt")

New-Item -ItemType Directory -Force -Path $stage | Out-Null
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $OutExe) | Out-Null

# 1. stage the payload tree
Copy-Item -Path (Join-Path $ReleaseDir '*') -Destination $stage -Recurse -Force
Copy-Item -Path $InstallScript -Destination (Join-Path $stage 'install_post.ps1') -Force
if (Test-Path $IconPath) {
  Copy-Item -Path $IconPath -Destination (Join-Path $stage 'app_icon.ico') -Force
}

# 2. SFX config
$configText = @"
;!@Install@!UTF-8!
Title="FluxLog Setup 1.0.0"
BeginPrompt="Install FluxLog and create a desktop shortcut?"
ExtractPathText="Install folder:"
ExtractPath="%LOCALAPPDATA%\Programs\fluxlog"
ExtractDialogText="FluxLog will be copied to this folder, then started. Its icon appears in the system tray (Win11 hidden-icons panel)."
GUIMode="1"
RunProgram="hidcon:cmd /c powershell.exe -NoProfile -ExecutionPolicy Bypass -File install_post.ps1"
;!InstallEnd!
"@
Set-Content -Path $config -Value $configText -Encoding utf8

# 3. payload archive (LZMA2 + BCJ2), rooted at the stage dir
Push-Location $stage
try {
  & $sevenZip a -t7z -m0=LZMA2 -m1=BCJ2 -mx=7 $payload '.\*' | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "7z archive failed with exit $LASTEXITCODE" }
}
finally {
  Pop-Location
}

# 4. concatenate module + config + archive
$parts = @($sfxModule, $config, $payload)
$node = (Get-Command node -ErrorAction SilentlyContinue).Source
if (-not $node) { throw 'node.exe not found (needed for byte concatenation)' }
$nodeCode = 'const fs=require("fs");const out=fs.openSync(process.argv[1],"w");for(const f of process.argv.slice(2)){fs.writeSync(out,fs.readFileSync(f));}fs.closeSync(out);'
& $node -e $nodeCode $OutExe @parts
if ($LASTEXITCODE -ne 0) { throw "concatenation failed with exit $LASTEXITCODE" }

$size = (Get-Item $OutExe).Length
"icon_theme = $IconTheme"
"icon_path = $IconPath"
"sfx_out = $OutExe"
"sfx_bytes = $size"
"payload_7z = $payload"
"stage = $stage"
