[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$GateName = 'G8'

function Out-Line {
  param([string]$Text)
  Write-Output $Text
}

function Test-Ps1Format {
  param([string]$Path, [string]$Gate)
  $bytes = [IO.File]::ReadAllBytes($Path)
  $ascii = 0
  foreach ($b in $bytes) {
    if ($b -gt 127) { $ascii = $ascii + 1 }
  }
  $bom = 0
  if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
    $bom = 1
  }
  $loneLf = 0
  for ($i = 0; $i -lt $bytes.Length; $i++) {
    if ($bytes[$i] -eq 10) {
      if ($i -eq 0 -or $bytes[$i - 1] -ne 13) { $loneLf = $loneLf + 1 }
    }
  }
  [Console]::Out.WriteLine('PS1_FILE_BYTES=' + $bytes.Length)
  [Console]::Out.WriteLine('PS1_ASCII_VIOLATIONS=' + $ascii)
  [Console]::Out.WriteLine('PS1_CRLF_VIOLATIONS=' + $loneLf)
  [Console]::Out.WriteLine('PS1_BOM=' + $bom)
  if ($ascii -gt 0 -or $loneLf -gt 0 -or $bom -gt 0) { return $false }
  return $true
}

Out-Line ('[' + $GateName + '] snapshot recover: capability probe (no implementation is fabricated)')

$selfPath = $PSCommandPath
if ([string]::IsNullOrEmpty($selfPath)) { $selfPath = $MyInvocation.MyCommand.Path }
$selfOk = Test-Ps1Format -Path $selfPath -Gate $GateName
if (-not $selfOk) {
  Out-Line ($GateName + '_FATAL=PS1_FORMAT')
  Out-Line ($GateName + '_VIOLATIONS=1')
  Out-Line ($GateName + '_VERDICT=FAIL')
  exit 1
}

$scanRoots = @()
foreach ($relative in @(
    'packages\core_db\lib',
    'packages\core_data\lib',
    'packages\core_domain\lib',
    'packages\core_sync\lib',
    'packages\core_backup\lib',
    'tools\verify')) {
  $candidate = Join-Path $RepoRoot $relative
  if (Test-Path -LiteralPath $candidate) { $scanRoots += $candidate }
}

$patterns = @('VACUUM INTO', 'restoreSnapshot', 'createSnapshot', 'backupDatabase', 'DatabaseBackup')
$hits = @()
foreach ($rootPath in $scanRoots) {
  $files = Get-ChildItem -LiteralPath $rootPath -Recurse -File -ErrorAction SilentlyContinue |
    Where-Object { $_.Extension -in @('.dart', '.ps1', '.mjs', '.js') }
  foreach ($file in $files) {
    foreach ($pattern in $patterns) {
      $matches = Select-String -LiteralPath $file.FullName -Pattern $pattern -SimpleMatch -ErrorAction SilentlyContinue
      foreach ($m in $matches) {
        $hits += ($file.FullName + ':' + $m.LineNumber + ':' + $pattern)
      }
    }
  }
}

Out-Line ('G8_SCAN_ROOTS=' + ($scanRoots -join ';'))
Out-Line ('G8_SCAN_HITS=' + $hits.Count)

if ($hits.Count -gt 0) {
  foreach ($hit in ($hits | Select-Object -First 10)) {
    Out-Line ('G8_CAPABILITY_HIT=' + $hit)
  }
  Out-Line ('G8_CAPABILITY=present')
  Out-Line ('G8_FATAL=CAPABILITY_PRESENT_BUT_PROBE_NOT_IMPLEMENTED')
  Out-Line ('G8_VIOLATIONS=1')
  Out-Line ('G8_VERDICT=FAIL')
  exit 1
}

Out-Line ('G8_CAPABILITY=absent')
Out-Line ('G8_VIOLATIONS=0')
Out-Line ('G8_VERDICT=ABSENT')
exit 0