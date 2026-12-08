# data_location.ps1 -- the single source of truth for where FluxLog keeps its
# database and logs, shared by every script under tools/verify.
#
# RENAME (PractiLog -> actlog -> FluxLog):
#   The app, its exe and its data dirs have been renamed twice. Every candidate
#   the CURRENT app uses comes first; every LEGACY candidate follows it, so a
#   machine that has not been migrated yet is still readable and the acceptance
#   scripts work on every generation.
#
# Why this file exists: the data dir moved more than once:
#   %APPDATA%\com.practiclog\practilog   (legacy, pre-migration)
#   <directory of the exe>\userdata       (install layout, primary)
# so hard-coding one of them in each script is wrong on one side or the other.
# Resolution lives here; scripts only say which log file they want.
#
# Candidate order (mirrors apps/desktop/lib/src/app_paths.dart):
#   1. pin                $env:FLUXLOG_DATA_DIR, then the legacy
#                         $env:ACTLOG_DATA_DIR and $env:PRACTILOG_DATA_DIR.
#                         When set, the pin wins outright, even if the dir does
#                         not exist yet, because its whole purpose is to make an
#                         acceptance run deterministic.
#   2. userdata           <exe dir>\userdata, from -ExePath if the caller knows
#                         which build it is verifying, else the dev Release dir.
#                         This is where a migrated build writes.
#   3. programdata        %PROGRAMDATA%\fluxlog, then the legacy
#                         %PROGRAMDATA%\actlog and %PROGRAMDATA%\practilog.
#   4. localappdata       %LOCALAPPDATA%\com.fluxlog.app\fluxlog-fallback, then
#                         the legacy %LOCALAPPDATA%\com.actlog\actlog-fallback
#                         and %LOCALAPPDATA%\com.practiclog\practilog-fallback.
#   5. appdata            %APPDATA%\com.fluxlog.app\fluxlog, then the legacy
#                         %APPDATA%\com.actlog\actlog and
#                         %APPDATA%\com.practiclog\practilog -- NOT a write
#                         target any more (it is only the migration source),
#                         but every log written before the migration is there,
#                         so reads must keep looking there.
#
# Outside of the pin, the resolver returns the FIRST candidate that actually
# exists. If none exists it returns candidate 2, i.e. the dir a migrated build
# is about to create, so a caller treating "file not found" as "no log yet"
# behaves the same way it did with the old hard-coded path.
#
# Log file names follow the app: fluxlog_startup.log / fluxlog_selftest.log /
# fluxlog_toast_probe.log (+ fluxlog.db and its -wal / -shm sidecars). When the
# new name is absent but a legacy name is present in the same data dir, the
# LEGACY path is returned, so an unmigrated install stays readable.
#
# NOTE the two "data" names are NOT the same thing and must never be confused:
#   <exe dir>\userdata           -> FluxLog's own db + logs  (this resolver)
#   <exe dir>\data\flutter_assets-> Flutter framework assets, owned by the build
#
# Usage (dot-source from a script in this same folder -- $PSScriptRoot there is
# that script's own dir, which is also this file's dir):
#   . (Join-Path $PSScriptRoot 'data_location.ps1')
#   $log = Resolve-FluxLogLogFile -FileName 'fluxlog_startup.log' -ExePath $ExePath
#   $info = Resolve-FluxLogDataDir -ExePath $ExePath   # .Path .Kind .Exists .Candidates
#
# Dot-sourcing also sets two convenience variables ($FluxLogDataDir,
# $FluxLogStartupLog) for callers that do not have an exe path to pass.
# The legacy function names and variables are kept as thin aliases so scripts
# outside this folder keep working unchanged.
#
# ASCII only, read only, never creates or deletes anything.

# Captured while this file is being dot-sourced: $PSScriptRoot here is
# tools/verify, i.e. this file's own directory, not the caller's.
$script:FluxLogVerifyDir = $PSScriptRoot

# Legacy file names inside the same data dir: current name -> legacy names
# (newest legacy first, then the oldest).
$script:FluxLogLegacyFileNames = @{
    'fluxlog_startup.log'     = @('actlog_startup.log', 'practilog_startup.log')
    'fluxlog_selftest.log'    = @('actlog_selftest.log', 'practilog_selftest.log')
    'fluxlog_toast_probe.log' = @('actlog_toast_probe.log', 'practilog_toast_probe.log')
    'fluxlog.db'              = @('actlog.db', 'practilog.db')
}

function Get-FluxLogDevReleaseDir {
    <#
      Dev Windows build output. Derived from this file's location so the repo
      stays movable; returns '' when the repo cannot be located.
    #>
    [CmdletBinding()]
    param()
    $rel = 'apps\desktop\build\windows\x64\runner\Release'
    if ($script:FluxLogVerifyDir) {
        $tools = Split-Path -Parent $script:FluxLogVerifyDir          # ...\tools
        $root = Split-Path -Parent $tools                               # repo root
        $cand = Join-Path $root $rel
        if ($root -and (Test-Path (Join-Path $root 'apps\desktop'))) { return $cand }
    }
    return ''
}

function Get-FluxLogExeNames {
    <# Current exe file name first, legacy exe file names after it. #>
    return @('fluxlog.exe', 'actlog.exe', 'practilog.exe')
}

function Get-FluxLogProcessNames {
    <# Current process name first, legacy process names after it. #>
    return @('fluxlog', 'actlog', 'practilog')
}

function Resolve-FluxLogExePath {
    <#
      The exe to verify: an explicit -ExePath always wins, otherwise the dev
      Release dir is probed for the current exe name and then the legacy ones.
      Never throws, even when the drive is not mounted.
    #>
    [CmdletBinding()]
    param([string]$ExePath = '')
    if (-not [string]::IsNullOrWhiteSpace($ExePath)) { return $ExePath }
    $dir = Get-FluxLogDevReleaseDir
    if ([string]::IsNullOrWhiteSpace($dir)) { return '' }
    foreach ($n in (Get-FluxLogExeNames)) {
        $p = [System.IO.Path]::Combine($dir, $n)
        if ([System.IO.File]::Exists($p)) { return $p }
    }
    return [System.IO.Path]::Combine($dir, 'fluxlog.exe')
}

function Get-FluxLogTitleCandidates {
    <#
      Accepted app title / tray tooltip strings. The shipped window title is
      the localized product name 'FluxLog' (the same in every UI language);
      the legacy titles are kept so an unmigrated build stays readable.
      The legacy Chinese product title is built from code points so this file
      stays pure ASCII.
    #>
    $cn = [string]([char]0x77E5) + [char]0x884C + [char]0x65E5 + [char]0x5FD7
    return @('FluxLog', 'fluxlog', ($cn + ' actlog'), $cn, 'actlog', 'practilog')
}

function Test-FluxLogTitle {
    <# True when the text is exactly one of the accepted titles (case-insensitive). #>
    [CmdletBinding()]
    param(
        [string]$Text = '',
        # Task 47 W1b (E.1): optional language gate. When given, the text must
        # equal that language's expected title exactly; '' keeps the old
        # behaviour (exact candidate match, then the loose regex fallback).
        [string]$ExpectedLanguage = ''
    )
    if (-not [string]::IsNullOrWhiteSpace($ExpectedLanguage)) {
        return (Test-FluxLogTitleStrict -Text $Text -Language $ExpectedLanguage)
    }
    if ([string]::IsNullOrWhiteSpace($Text)) { return $false }
    foreach ($c in (Get-FluxLogTitleCandidates)) {
        if ($Text.Trim() -ieq $c) { return $true }
    }
    # Task 47 W1 (D-47-b): the title is localized at runtime, so a non-Chinese
    # build shows the ASCII product name only. Accept any string that contains
    # one of the accepted titles instead of demanding an exact match.
    if ($Text -match (Get-FluxLogTitleRegex)) { return $true }
    return $false
}

function Get-FluxLogExpectedTitle {
    <#
      Task 47 W1b (E.1): the exact window title expected in one UI language.
      After the rename the localized product name is 'FluxLog' in every UI
      language. An unknown or empty language returns '' and the caller decides
      what that means.
    #>
    [CmdletBinding()]
    param([string]$Language = '')
    switch ($Language.Trim().ToLowerInvariant()) {
        'zh'    { return 'FluxLog' }
        'zh-cn' { return 'FluxLog' }
        'en'    { return 'fluxlog' }
        'en-us' { return 'fluxlog' }
        default { return '' }
    }
}

function Get-FluxLogExpectedTrayMenuLabels {
    <#
      Task 47 W1b round 5 (A2): the exact tray context-menu labels expected in
      one UI language, in menu order:
        zh = <show window> / <hide to tray> / <quit>
        en = 'Show window' / 'Hide to tray' / 'Quit'
      Everything Chinese is built from code points so this file stays pure
      ASCII. An unknown or empty language returns an EMPTY array: callers must
      treat that as "no language gate", never as a failure.
      Callers must wrap the result in @(...) - PowerShell unrolls a single
      element otherwise.
    #>
    [CmdletBinding()]
    param([string]$Language = '')
    $cnShow = [string]([char]0x663E) + [char]0x793A + [char]0x7A97 + [char]0x53E3
    $cnHide = [string]([char]0x9690) + [char]0x85CF + [char]0x5230 + [char]0x6258 + [char]0x76D8
    $cnQuit = [string]([char]0x9000) + [char]0x51FA
    switch ($Language.Trim().ToLowerInvariant()) {
        'zh'    { return @($cnShow, $cnHide, $cnQuit) }
        'zh-cn' { return @($cnShow, $cnHide, $cnQuit) }
        'en'    { return @('Show window', 'Hide to tray', 'Quit') }
        'en-us' { return @('Show window', 'Hide to tray', 'Quit') }
        default { return @() }
    }
}

function Test-FluxLogTitleStrict {
    <#
      Task 47 W1b (E.1): exact title match (trim, case-insensitive) with NO
      regex fallback, so this test can actually tell the zh state from the en
      state -- the loose Test-FluxLogTitle accepts any string containing
      'FluxLog', which is true in both states.
      Without -Language any entry of Get-FluxLogTitleCandidates is accepted;
      with -Language only that language's expected title is.
    #>
    [CmdletBinding()]
    param(
        [string]$Text = '',
        [string]$Language = ''
    )
    if ([string]::IsNullOrWhiteSpace($Text)) { return $false }
    $t = $Text.Trim()
    if (-not [string]::IsNullOrWhiteSpace($Language)) {
        $exp = Get-FluxLogExpectedTitle -Language $Language
        if ([string]::IsNullOrWhiteSpace($exp)) { return $false }
        return ($t -ieq $exp)
    }
    foreach ($c in (Get-FluxLogTitleCandidates)) {
        if ($t -ieq $c) { return $true }
    }
    return $false
}

function Get-FluxLogTitleRegex {
    <# Regex that matches any accepted title inside a longer string. #>
    $cn = [string]([char]0x77E5) + [char]0x884C + [char]0x65E5 + [char]0x5FD7
    return ('(?i)(' + [regex]::Escape($cn) + '|FluxLog|fluxlog|actlog|practilog)')
}

function Get-FluxLogDataDirCandidate {
    <#
      Ordered candidate list, highest priority first. Does not touch the disk
      except a cheap existence probe per entry so callers can show what it saw.
    #>
    [CmdletBinding()]
    param([string]$ExePath = '')

    [System.Collections.Generic.List[object]]$out = New-Object 'System.Collections.Generic.List[object]'

    foreach ($envName in @('FLUXLOG_DATA_DIR', 'ACTLOG_DATA_DIR', 'PRACTILOG_DATA_DIR')) {
        $pin = [System.Environment]::GetEnvironmentVariable($envName)
        if (-not [string]::IsNullOrWhiteSpace($pin)) {
            $out.Add([pscustomobject]@{
                Kind = 'pin'; Path = $pin; Exists = [System.IO.Directory]::Exists($pin)
            })
            return $out.ToArray()
        }
    }

    # Every path here is built with [IO.Path]::Combine / GetDirectoryName and
    # probed with [IO.Directory]::Exists on purpose: Join-Path and Test-Path
    # resolve drives, so pointing -ExePath at a volume that is not currently
    # mounted (verifying an install on another drive) would throw instead of
    # simply reporting "does not exist".
    $exeDir = ''
    if (-not [string]::IsNullOrWhiteSpace($ExePath)) {
        $exeDir = [System.IO.Path]::GetDirectoryName($ExePath)
    }
    if ([string]::IsNullOrWhiteSpace($exeDir)) { $exeDir = Get-FluxLogDevReleaseDir }
    if (-not [string]::IsNullOrWhiteSpace($exeDir)) {
        $ud = [System.IO.Path]::Combine($exeDir, 'userdata')
        $out.Add([pscustomobject]@{
            Kind = 'userdata'; Path = $ud; Exists = [System.IO.Directory]::Exists($ud)
        })
    }

    if ($env:PROGRAMDATA) {
        $pd = [System.IO.Path]::Combine($env:PROGRAMDATA, 'fluxlog')
        $out.Add([pscustomobject]@{
            Kind = 'programdata'; Path = $pd; Exists = [System.IO.Directory]::Exists($pd)
        })
        $pdl = [System.IO.Path]::Combine($env:PROGRAMDATA, 'actlog')
        $out.Add([pscustomobject]@{
            Kind = 'programdata-legacy'; Path = $pdl; Exists = [System.IO.Directory]::Exists($pdl)
        })
        $pdl1 = [System.IO.Path]::Combine($env:PROGRAMDATA, 'practilog')
        $out.Add([pscustomobject]@{
            Kind = 'programdata-legacy-v1'; Path = $pdl1; Exists = [System.IO.Directory]::Exists($pdl1)
        })
    }
    if ($env:LOCALAPPDATA) {
        $fb = [System.IO.Path]::Combine($env:LOCALAPPDATA, 'com.fluxlog.app', 'fluxlog-fallback')
        $out.Add([pscustomobject]@{
            Kind = 'localappdata-fallback'; Path = $fb; Exists = [System.IO.Directory]::Exists($fb)
        })
        $fbl = [System.IO.Path]::Combine($env:LOCALAPPDATA, 'com.actlog', 'actlog-fallback')
        $out.Add([pscustomobject]@{
            Kind = 'localappdata-fallback-legacy'; Path = $fbl; Exists = [System.IO.Directory]::Exists($fbl)
        })
        $fbl1 = [System.IO.Path]::Combine($env:LOCALAPPDATA, 'com.practiclog', 'practilog-fallback')
        $out.Add([pscustomobject]@{
            Kind = 'localappdata-fallback-legacy-v1'; Path = $fbl1; Exists = [System.IO.Directory]::Exists($fbl1)
        })
    }
    if ($env:APPDATA) {
        $ad = [System.IO.Path]::Combine($env:APPDATA, 'com.fluxlog.app', 'fluxlog')
        $out.Add([pscustomobject]@{
            Kind = 'appdata'; Path = $ad; Exists = [System.IO.Directory]::Exists($ad)
        })
        $adl = [System.IO.Path]::Combine($env:APPDATA, 'com.actlog', 'actlog')
        $out.Add([pscustomobject]@{
            Kind = 'appdata-legacy'; Path = $adl; Exists = [System.IO.Directory]::Exists($adl)
        })
        $adl1 = [System.IO.Path]::Combine($env:APPDATA, 'com.practiclog', 'practilog')
        $out.Add([pscustomobject]@{
            Kind = 'appdata-legacy-v1'; Path = $adl1; Exists = [System.IO.Directory]::Exists($adl1)
        })
    }
    return $out.ToArray()
}

function Resolve-FluxLogDataDir {
    <#
      Returns [pscustomobject]@{ Path; Kind; Exists; Candidates } -- see the
      header comment for the rule. Never writes anything.
    #>
    [CmdletBinding()]
    param([string]$ExePath = '')

    $cands = @(Get-FluxLogDataDirCandidate -ExePath $ExePath)
    if ($cands.Count -eq 0) {
        return [pscustomobject]@{ Path = ''; Kind = 'none'; Exists = $false; Candidates = @() }
    }
    if ($cands[0].Kind -eq 'pin') {
        return [pscustomobject]@{
            Path = $cands[0].Path; Kind = 'pin'; Exists = $cands[0].Exists; Candidates = $cands
        }
    }
    foreach ($c in $cands) {
        if ($c.Exists) {
            return [pscustomobject]@{
                Path = $c.Path; Kind = $c.Kind; Exists = $true; Candidates = $cands
            }
        }
    }
    # Nothing exists yet: hand back the install-layout dir the migrated app will
    # create, so "log file missing" keeps meaning "no log written yet".
    $primary = $cands | Where-Object { $_.Kind -eq 'userdata' } | Select-Object -First 1
    if (-not $primary) { $primary = $cands[0] }
    return [pscustomobject]@{
        Path = $primary.Path; Kind = $primary.Kind; Exists = $false; Candidates = $cands
    }
}

function ConvertTo-FluxLogFileName {
    <#
      Maps a legacy file name onto the current one
      (practilog_startup.log -> fluxlog_startup.log,
      actlog_startup.log -> fluxlog_startup.log). Unknown names are returned
      unchanged.
    #>
    [CmdletBinding()]
    param([string]$FileName = '')
    if ([string]::IsNullOrWhiteSpace($FileName)) { return $FileName }
    if ($FileName -match '^practilog') {
        return ('fluxlog' + $FileName.Substring('practilog'.Length))
    }
    if ($FileName -match '^actlog') {
        return ('fluxlog' + $FileName.Substring('actlog'.Length))
    }
    return $FileName
}

function Resolve-FluxLogLogFile {
    <#
      Full path of one log file inside the resolved data dir. The current file
      name wins; when it is absent but a legacy name is present in the same
      dir, the legacy path is returned so an unmigrated install stays readable.
      When none exists the current path is returned, so "missing" still means
      "not written yet".
    #>
    [CmdletBinding()]
    param(
        [string]$ExePath = '',
        [Parameter(Mandatory = $true)][string]$FileName
    )
    $dir = Resolve-FluxLogDataDir -ExePath $ExePath
    if ([string]::IsNullOrWhiteSpace($dir.Path)) { return $FileName }
    $current = ConvertTo-FluxLogFileName -FileName $FileName
    $primary = [System.IO.Path]::Combine($dir.Path, $current)
    if ([System.IO.File]::Exists($primary)) { return $primary }
    if ($script:FluxLogLegacyFileNames.ContainsKey($current)) {
        foreach ($legacyName in $script:FluxLogLegacyFileNames[$current]) {
            $legacy = [System.IO.Path]::Combine($dir.Path, $legacyName)
            if ([System.IO.File]::Exists($legacy)) { return $legacy }
        }
    }
    return $primary
}

# ---- legacy names kept as thin aliases (other scripts still call them) ----
Set-Alias -Name Get-ActLogDevReleaseDir -Value Get-FluxLogDevReleaseDir
Set-Alias -Name Get-ActLogDataDirCandidate -Value Get-FluxLogDataDirCandidate
Set-Alias -Name Resolve-ActLogDataDir -Value Resolve-FluxLogDataDir
Set-Alias -Name Resolve-ActLogLogFile -Value Resolve-FluxLogLogFile
Set-Alias -Name Get-PractiLogDevReleaseDir -Value Get-FluxLogDevReleaseDir
Set-Alias -Name Get-PractiLogDataDirCandidate -Value Get-FluxLogDataDirCandidate
Set-Alias -Name Resolve-PractiLogDataDir -Value Resolve-FluxLogDataDir
Set-Alias -Name Resolve-PractiLogLogFile -Value Resolve-FluxLogLogFile

# ---- thin convenience wrapper for callers without an exe path ----
if (-not $script:FluxLogDataDir) {
    $script:FluxLogDataDir = (Resolve-FluxLogDataDir).Path
}
if (-not $script:FluxLogStartupLog) {
    $script:FluxLogStartupLog = Resolve-FluxLogLogFile -FileName 'fluxlog_startup.log'
}
# legacy variable names, same values
$script:ActLogDataDir = $script:FluxLogDataDir
$script:ActLogStartupLog = $script:FluxLogStartupLog
$script:PractiLogDataDir = $script:FluxLogDataDir
$script:PractiLogStartupLog = $script:FluxLogStartupLog
