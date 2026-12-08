# FluxLog Windows icon theme switch (B65).
#
# The Flutter Windows build embeds the application icon from
#   apps\desktop\windows\runner\resources\app_icon.ico
# so "pick the .ico for the current theme" means picking WHICH file that build
# input is. This script copies the requested variant into place. The light and
# dark variants both stay in the resources folder, so the switch is reversible
# (run it again with -Theme light).
#
# ASCII only, CRLF, no deletion.
#
# Usage:
#   pwsh -NoProfile -ExecutionPolicy Bypass -File tools\build\icons\apply_windows_icon.ps1 -Theme dark
param(
  [ValidateSet('light','dark')]
  [string]$Theme = 'light'
)

$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))
$resDir  = Join-Path $RepoRoot 'apps\desktop\windows\runner\resources'
$light   = Join-Path $resDir 'app_icon.ico'
$dark    = Join-Path $resDir 'app_icon_dark.ico'
$target  = Join-Path $resDir 'app_icon.ico'

foreach ($p in @($light, $dark)) {
  if (-not (Test-Path -LiteralPath $p)) { throw "icon missing: $p" }
}

$src = if ($Theme -eq 'dark') { $dark } else { $light }
if ($src -ne $target) {
  Copy-Item -LiteralPath $src -Destination $target -Force
}
$bytes = (Get-Item -LiteralPath $target).Length
"icon_theme = $Theme"
"icon_source = $src"
"icon_target = $target"
"icon_bytes = $bytes"
