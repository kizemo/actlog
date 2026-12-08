# fluxlog NSIS installer builder.
#
# Produces a real NSIS installer (single .exe wizard) from an already built
# Flutter Windows x64 release tree:
#
#   makensis.exe /DVERSION=... /DOUTFILE=... /DPAYLOAD_DIR=...
#                /DESTIMATED_SIZE_KB=... /DICON_PATH=...  tools\build\installer.nsi
#
# This script never runs flutter/dart: the release payload must already exist.
# ASCII only, CRLF, absolute paths, no Set-Location, no file deletion.
#
# Usage:
#   pwsh -NoProfile -ExecutionPolicy Bypass -File tools\build\make_installer.ps1 -Version 1.0.0

param(
  [string]$Version    = '1.0.0',
  [string]$OutDir     = '',
  [string]$ReleaseDir = '',
  [string]$IconPath   = '',
  [ValidateSet('light','dark')]
  [string]$IconTheme  = 'light',
  [string]$Makensis   = 'C:\Program Files (x86)\NSIS\makensis.exe',
  [string]$SevenZip   = 'C:\ProgramData\chocolatey\bin\7z.exe',
  [switch]$SkipBuild
)

$ErrorActionPreference = 'Stop'
$root      = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$scriptNsi = Join-Path $PSScriptRoot 'installer.nsi'
if ([string]::IsNullOrWhiteSpace($OutDir))     { $OutDir     = Join-Path $root 'release' }
if ([string]::IsNullOrWhiteSpace($ReleaseDir)) { $ReleaseDir = Join-Path $root 'apps\desktop\build\windows\x64\runner\Release' }
if ([string]::IsNullOrWhiteSpace($IconPath)) {
  # Theme selection (B65): light -> app_icon.ico, dark -> app_icon_dark.ico.
  # The exe icon is baked into the binary from resources\app_icon.ico, so a
  # dark-theme build must run tools\build\icons\apply_windows_icon.ps1
  # -Theme dark BEFORE the flutter build.
  if ($IconTheme -eq 'dark') {
    $IconPath = Join-Path $root 'apps\desktop\windows\runner\resources\app_icon_dark.ico'
  } else {
    $IconPath = Join-Path $root 'apps\desktop\windows\runner\resources\app_icon.ico'
  }
}
$reportDir = Join-Path $root '.superpowers'
$buildLog  = Join-Path $reportDir 'makensis_out.txt'
$reportTxt = Join-Path $reportDir 'installer_build_report.txt'

function Write-Utf8File([string]$Path, $Lines) {
  # explicit UTF-8 file IO, CRLF line endings
  $text = (@($Lines) -join "`r`n") + "`r`n"
  [System.IO.File]::WriteAllText($Path, $text, (New-Object System.Text.UTF8Encoding($false)))
}

function Find-Ascii([byte[]]$Hay, [string]$Need, [int]$Limit) {
  # Latin1 keeps a 1:1 byte<->char map, so IndexOf stays byte-accurate and fast.
  $s = [System.Text.Encoding]::GetEncoding(28591).GetString($Hay)
  $i = $s.IndexOf($Need, [System.StringComparison]::Ordinal)
  if ($i -lt 0) { return -1 }
  if ($Limit -gt 0 -and $i -ge $Limit) { return -1 }
  return $i
}

# ---------------------------------------------------------------- 0. inputs
if ($SkipBuild) {
  'SkipBuild set: packaging the existing release tree only.'
} else {
  'NOTE: this script never invokes flutter/dart; it always packages the existing release tree.'
}
foreach ($p in @($scriptNsi, $Makensis)) {
  if (-not (Test-Path -LiteralPath $p)) { throw "required file missing: $p" }
}

# ------------------------------------------------------- 1. validate payload
$required = @('fluxlog.exe', 'flutter_windows.dll', 'data\app.so', 'data\icudtl.dat', 'data\flutter_assets\AssetManifest.bin')
foreach ($r in $required) {
  $rp = Join-Path $ReleaseDir $r
  if (-not (Test-Path -LiteralPath $rp)) { throw "incomplete payload: '$r' not found under $ReleaseDir" }
}
if (-not (Test-Path -LiteralPath $IconPath)) { throw "installer icon missing: $IconPath" }
$sourceFiles = @(Get-ChildItem -LiteralPath $ReleaseDir -Recurse -File)
if ($sourceFiles.Count -lt 10) { throw "payload looks truncated: only $($sourceFiles.Count) files under $ReleaseDir" }
$sourceBytes = [Int64]($sourceFiles | Measure-Object -Property Length -Sum).Sum

# ------------------------------------------------------- 2. output locations
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
if (-not (Test-Path -LiteralPath $OutDir))     { New-Item -ItemType Directory -Force -Path $OutDir | Out-Null }
if (-not (Test-Path -LiteralPath $reportDir))  { New-Item -ItemType Directory -Force -Path $reportDir | Out-Null }
# The package name carries the version only: `fluxlog-Setup-<version>.exe` is
# what a developer, a download page and an update manifest expect.  The build
# stamp stays in $stamp for the staging directory name, which is internal.
$outFile = Join-Path $OutDir ("fluxlog-Setup-{0}.exe" -f $Version)
# A version-only name can collide on a rebuild.  Overwriting a package that a
# version.json, a link or a GitHub Release already points at would destroy the
# exact bytes those records name, so refuse and let the operator archive the
# old file (release\_archive\) - this script never deletes or overwrites one.
if (Test-Path -LiteralPath $outFile) {
  throw "package already exists: $outFile - archive it under release\_archive\ before rebuilding (nothing is ever deleted or overwritten here)"
}

# ------------------------------------- 2b. privacy whitelist staging (Task 18)
# Why: the Flutter release tree is ALSO the app's data directory. Real-device
# acceptance runs leave personal state behind in
#   <ReleaseDir>\userdata\fluxlog.db (+ -wal / -shm) and fluxlog_startup.log
# and the old script handed that whole tree to makensis (File /r PAYLOAD_DIR),
# so every installer shipped the developer's own database. Nothing outside this
# file is allowed to change, and nothing may be deleted, so the remedy is a
# whitelist copy: distributable files are copied into a staging dir and
# PAYLOAD_DIR points there instead. NSIS stays unaware of the rule.
# Staging dirs are never cleaned up (no deletion in this script by design).
#
# Whitelist principle (applies to every rule below): whatever these rules match
# is RUNTIME PRIVATE STATE, never distributable content. The release tree
# doubles as the live data directory, so a hit here is either this developer's
# own records or a trace of this machine; packaging one is a privacy leak, not
# a packaging preference. Each rule states what it matches and why it is out.
$excludedDirNames = @(
  # 'userdata' = the app's runtime data directory: fluxlog.db, its -wal /
  #   -shm siblings and fluxlog_startup.log all live in here -> that is the
  #   developer's own ledger, so the whole subtree is dropped (this also covers
  #   any file added inside it later).
  'userdata'
)
$excludedPatterns = @(
  # '*.db' = SQLite database file -> on a build machine this file is the user's
  #   own database, never app content.
  '*.db',
  # '*.db-wal' = SQLite write-ahead log that sits beside a .db -> holds
  #   committed rows not yet folded into the .db, i.e. a slice of the same
  #   private data (useless elsewhere, leaky everywhere).
  '*.db-wal',
  # '*.db-shm' = SQLite shared-memory index for that -wal -> same private data
  #   plus raw page numbers; a pure runtime artifact with zero payload value.
  '*.db-shm',
  # '*.sqlite' = any SQLite database saved under this extension -> same content
  #   class as *.db; matched by name because a legitimate payload never ships a
  #   database of its own (app data is created at first run).
  '*.sqlite',
  # '*.sqlite3' = same as '*.sqlite', for the other common SQLite extension.
  '*.sqlite3',
  # '*.log' = runtime log files (fluxlog_startup.log is the current one) ->
  #   they carry local paths, timestamps and behavioural traces of this
  #   machine; debugging aids, not app content.
  '*.log'
)
$stagingDir   = Join-Path $OutDir ("payload_{0}" -f $stamp)
$excludedRel  = New-Object System.Collections.Generic.List[string]
$excludedBytes = [Int64]0
$stagedCount  = 0
foreach ($f in $sourceFiles) {
  $rel  = $f.FullName.Substring($ReleaseDir.Length).TrimStart('\')
  $blocked = $false
  $parentRel = Split-Path -Parent $rel
  if ($parentRel) {
    foreach ($d in $parentRel.Split('\')) {
      if ($excludedDirNames -contains $d.ToLowerInvariant()) { $blocked = $true; break }
    }
  }
  if (-not $blocked) {
    foreach ($pat in $excludedPatterns) {
      if ($f.Name -like $pat) { $blocked = $true; break }
    }
  }
  if ($blocked) {
    $excludedRel.Add($rel)
    $excludedBytes += $f.Length
    continue
  }
  $dest = Join-Path $stagingDir $rel
  $destDir = Split-Path -Parent $dest
  if (-not (Test-Path -LiteralPath $destDir)) { New-Item -ItemType Directory -Force -Path $destDir | Out-Null }
  Copy-Item -LiteralPath $f.FullName -Destination $dest -Force
  $stagedCount++
}
if ($stagedCount -lt 10) { throw "staging looks truncated: only $stagedCount files copied to $stagingDir" }
# Exclusion must never eat a runtime file: re-check the whitelist copy itself.
foreach ($r in $required) {
  if (-not (Test-Path -LiteralPath (Join-Path $stagingDir $r))) { throw "staging lost a required payload file: '$r' missing under $stagingDir" }
}
$payloadFiles = @(Get-ChildItem -LiteralPath $stagingDir -Recurse -File)
if ($payloadFiles.Count -ne $stagedCount) { throw "staging file count mismatch: copied $stagedCount, found $($payloadFiles.Count)" }
$payloadBytes = [Int64]($payloadFiles | Measure-Object -Property Length -Sum).Sum
$estimatedKb  = [Int64][Math]::Ceiling($payloadBytes / 1KB)
$excludedPaths = ($excludedRel -join '; ')
if (-not $excludedPaths) { $excludedPaths = '(none)' }

# ------------------------------------------------------------- 3. makensis
# makensis is a console program: call it directly and check $LASTEXITCODE.
# ErrorActionPreference is relaxed around the call so merged native stderr cannot raise.
$nsisArgs = @(
  '/V3'
  "/DVERSION=$Version"
  "/DOUTFILE=$outFile"
  "/DPAYLOAD_DIR=$stagingDir"
  "/DESTIMATED_SIZE_KB=$estimatedKb"
  "/DICON_PATH=$IconPath"
  $scriptNsi
)
"makensis : $Makensis"
"payload  : $stagingDir  ($($payloadFiles.Count) files, $payloadBytes bytes, ${estimatedKb} KB)"
"source   : $ReleaseDir  ($($sourceFiles.Count) files, $sourceBytes bytes)"
"excluded : $($excludedRel.Count) files, $excludedBytes bytes (staging whitelist)"
"outfile  : $outFile"

$prevEap  = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
try {
  $mkOut  = @(& $Makensis @nsisArgs *>&1)
  $mkExit = $LASTEXITCODE
} finally {
  $ErrorActionPreference = $prevEap
}
Write-Utf8File $buildLog ($mkOut | ForEach-Object { [string]$_ })
$mkText = ($mkOut | ForEach-Object { [string]$_ }) -join "`n"
'--- makensis output (tail) ---'
Write-Output (($mkOut | Select-Object -Last 15) -join "`r`n")
"makensis exit = $mkExit"
if ($mkExit -ne 0) { throw "makensis failed with exit code $mkExit (see $buildLog)" }
if ($mkText -match '(?m)^(Error in script|error:)') { throw "makensis printed an error line despite exit 0 (see $buildLog)" }
if (-not (Test-Path -LiteralPath $outFile)) { throw "makensis exit 0 but no output at $outFile" }
$outBytes = [Int64](Get-Item -LiteralPath $outFile).Length

# ---------------------------------------------- 4. discriminating signatures
$head   = [System.IO.File]::ReadAllBytes($outFile)
$dosHdr = Find-Ascii $head 'This program cannot be run in DOS mode' 0x100
$nsisSig = Find-Ascii $head 'Nullsoft' 0
$report = @(
  'fluxlog NSIS installer build report'
  'generated           = ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
  'version             = ' + $Version
  'makensis            = ' + $Makensis
  'makensis_exit       = ' + $mkExit
  'makensis_log        = ' + $buildLog
  'script              = ' + $scriptNsi
  'payload_dir         = ' + $ReleaseDir
  'payload_source_dir  = ' + $ReleaseDir
  'payload_staging_dir = ' + $stagingDir
  'payload_source_files= ' + $sourceFiles.Count
  'payload_source_bytes= ' + $sourceBytes
  'payload_files       = ' + $payloadFiles.Count
  'payload_bytes       = ' + $payloadBytes
  'excluded_count      = ' + $excludedRel.Count
  'excluded_bytes      = ' + $excludedBytes
  'excluded_paths      = ' + $excludedPaths
  'estimated_size_kb   = ' + $estimatedKb
  'icon_theme          = ' + $IconTheme
  'icon_path           = ' + $IconPath
  'out_file            = ' + $outFile
  'out_bytes           = ' + $outBytes
  'compression         = SOLID lzma (SetCompressor in installer.nsi)'
  'pe_mz_magic         = ' + [System.Text.Encoding]::ASCII.GetString($head[0..1])
  'dos_header_string   = ' + $(if ($dosHdr -ge 0) { 'found at offset 0x{0:X}' -f $dosHdr } else { 'NOT FOUND within 0x100' })
  'nullsoft_signature  = ' + $(if ($nsisSig -ge 0) { 'found at offset 0x{0:X}' -f $nsisSig } else { 'NOT FOUND' })
)

# optional read-only content probe (7z is never used for packing here)
if (Test-Path -LiteralPath $SevenZip) {
  $probe = @(& $SevenZip l $outFile *>&1)
  $probeText = ($probe | ForEach-Object { [string]$_ }) -join "`n"
  $kind = if ($probeText -match '(?im)^\s*Type\s*=\s*Nsis\b') { '7z identifies this as an NSIS installer (not a plain archive)' } elseif ($probeText -match '(?im)^\s*Type\s*=\s*(.+)$') { 'WARNING: 7z sees archive type [' + ($Matches[1]).Trim() + '] instead of Nsis' } else { 'WARNING: 7z could not open the output as an archive' }
  $report += 'sevenzip_probe      = ' + $kind
  $det = ($probe | ForEach-Object { [string]$_ } | Select-String -Pattern '^\s*(Type|SubType|Method|Solid|Headers Size|Embedded Stub Size)\s*=' | ForEach-Object { $_.ToString().Trim() }) -join '; '
  if ($det) { $report += 'sevenzip_details    = ' + $det }
} else {
  $report += 'sevenzip_probe      = 7z not found at ' + $SevenZip
}

Write-Utf8File $reportTxt $report
''
'=== result ==='
Write-Output ($report -join "`r`n")
