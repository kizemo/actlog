"""B65 icon wiring: apply the four landing-point changes + the packaging theme
switch, with hard assertions on every anchor.

Pure ASCII source (R9). Every replacement must match exactly once; if any
anchor is missing the script writes NOTHING and prints every failure, so a
half-applied wiring can never reach the disk.

Run:  python -B tools/build/b65_icon_wiring.py
"""

from __future__ import annotations

import os
import sys

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

# (relative path, old text, new text)
EDITS = [
    # ---------------------------------------------------------------- app shell
    (
        "apps/desktop/lib/src/desktop_shell.dart",
        """/// 托盘图标资源路径（必须在 pubspec.yaml 的 `assets` 中声明）。
const String kTrayIconAsset = 'assets/icon.png';
""",
        """/// 托盘图标资源 · 浅色主题（浅米底方块 + 深褐字标）。
///
/// 必须在 pubspec.yaml 的 `assets` 中声明。托盘图标**随主题切换**：浅色主题
/// 用深色标，深色主题用浅色标（与顶栏 brand_mark 同一口径）。两份资产同几何
/// （64×64 RGBA），只换底色与字标颜色。
const String kTrayIconAssetLight = 'assets/tray_icon_light.png';

/// 托盘图标资源 · 深色主题（深褐底方块 + 奶白字标）。
const String kTrayIconAssetDark = 'assets/tray_icon_dark.png';

/// 托盘图标资源的默认档（浅色主题）。
///
/// 保留这个名字是因为自检（`selftest.dart`）也要设一次托盘图标，而自检没有
/// 偏好上下文 —— 用默认档即可。
const String kTrayIconAsset = kTrayIconAssetLight;
""",
    ),
    (
        "apps/desktop/lib/src/desktop_shell.dart",
        """Future<void> setupDesktopShell({
  Directory? supportDir,
  AppLanguage language = AppLanguage.zh,
}) async {
""",
        """Future<void> setupDesktopShell({
  Directory? supportDir,
  AppLanguage language = AppLanguage.zh,
  bool darkTheme = false,
}) async {
""",
    ),
    (
        "apps/desktop/lib/src/desktop_shell.dart",
        """  final trayError = await setupTray(
    log: (line) => _logStartup(supportDir, line),
    language: language,
  );
""",
        """  final trayError = await setupTray(
    log: (line) => _logStartup(supportDir, line),
    language: language,
    darkTheme: darkTheme,
  );
""",
    ),
    (
        "apps/desktop/lib/src/desktop_shell.dart",
        """Future<Object?> setupTray({
  void Function(String line)? log,
  AppLanguage language = AppLanguage.zh,
}) async {
  void write(String line) => log?.call(line);
  final AppLocalizations t = AppLocalizations.forLanguage(language);
  try {
    await trayManager.setIcon(kTrayIconAsset);
""",
        """Future<Object?> setupTray({
  void Function(String line)? log,
  AppLanguage language = AppLanguage.zh,
  bool darkTheme = false,
}) async {
  void write(String line) => log?.call(line);
  final AppLocalizations t = AppLocalizations.forLanguage(language);
  final String trayAsset = darkTheme ? kTrayIconAssetDark : kTrayIconAssetLight;
  try {
    await trayManager.setIcon(trayAsset);
""",
    ),
    (
        "apps/desktop/lib/src/desktop_shell.dart",
        """    write('tray ready');
""",
        """    write('tray ready icon=$trayAsset');
""",
    ),
    # ------------------------------------------------------------------- entry
    (
        "apps/desktop/lib/main.dart",
        """Future<AppLanguage> resolveStartupLanguage(FluxLogDatabase db) async {
  try {
    final String? code =
        await FluxLogRepositories(db).settings.get(settingsKeyLocale);
    return AppLanguage.fromCode(code);
  } catch (_) {
    return AppLanguage.zh;
  }
}
""",
        """Future<AppLanguage> resolveStartupLanguage(FluxLogDatabase db) async {
  try {
    final String? code =
        await FluxLogRepositories(db).settings.get(settingsKeyLocale);
    return AppLanguage.fromCode(code);
  } catch (_) {
    return AppLanguage.zh;
  }
}

/// 解析「首次 Show 之前」要不要用深色托盘图标：读 `settings` 表里的
/// `theme_mode` 行。
///
/// 托盘图标随主题切换（浅色主题用深色标，深色主题用浅色标），而托盘是在
/// `runApp()` 之前建立的 —— 那一刻还没有 ThemeData，只能直接读偏好。
/// 口径与设置页完全同源（同一张表、同一行、同一个 `parseThemeMode`）。
/// `system` 档回落系统亮度；读库失败一律回落浅色（托盘图标只是外观，
/// 失败不该拖垮启动链路）。
Future<bool> resolveStartupDarkTheme(FluxLogDatabase db) async {
  try {
    final String? code =
        await FluxLogRepositories(db).settings.get(settingsKeyThemeMode);
    final ThemeMode mode = AppPreferences.parseThemeMode(code);
    if (mode == ThemeMode.dark) {
      return true;
    }
    if (mode == ThemeMode.light) {
      return false;
    }
    return WidgetsBinding.instance.platformDispatcher.platformBrightness ==
        Brightness.dark;
  } catch (_) {
    return false;
  }
}
""",
    ),
    (
        "apps/desktop/lib/main.dart",
        """  final AppLanguage language = await resolveStartupLanguage(db);
""",
        """  final AppLanguage language = await resolveStartupLanguage(db);

  // 托盘图标随主题切换：托盘在 runApp 之前建立，那一刻还没有 ThemeData，
  // 所以直接读偏好（与设置页同源：同一张表、同一行、同一个 parseThemeMode）。
  final bool darkTheme = await resolveStartupDarkTheme(db);
""",
    ),
    (
        "apps/desktop/lib/main.dart",
        """      await setupDesktopShell(supportDir: dataDir, language: language);
""",
        """      await setupDesktopShell(
        supportDir: dataDir,
        language: language,
        darkTheme: darkTheme,
      );
""",
    ),
    # --------------------------------------------------------------- top bar
    (
        "apps/desktop/lib/src/widgets/shell/app_top_bar.dart",
        """/// 浅色主题的品牌标记资产：黑字标（透明底，231×76 RGBA）。
const String _kBrandMarkLightAsset = 'assets/brand_mark.png';

/// 暗色主题的品牌标记资产：白字标（透明底，231×76 RGBA）。
///
/// 与 [_kBrandMarkLightAsset]**同几何、alpha 逐像素一致**，只有 RGB 换白 ——
/// 所以两份是同一字标的亮/暗两版，不是两个不同的标。
const String _kBrandMarkDarkAsset = 'assets/brand_mark_dark.png';
""",
        """/// 浅色主题的品牌标记资产：深褐字标（透明底，136×76 RGBA）。
const String _kBrandMarkLightAsset = 'assets/brand_mark.png';

/// 暗色主题的品牌标记资产：奶白字标（透明底，136×76 RGBA）。
///
/// 与 [_kBrandMarkLightAsset]**同几何、alpha 逐像素一致**，只有 RGB 换亮色 ——
/// 所以两份是同一字标的亮/暗两版，不是两个不同的标。
const String _kBrandMarkDarkAsset = 'assets/brand_mark_dark.png';
""",
    ),
    (
        "apps/desktop/lib/src/widgets/shell/app_top_bar.dart",
        """  /// 品牌标记位（顶栏左上角「aag」字标 PNG，随主题亮暗切换黑 / 白两份资产）。
""",
        """  /// 品牌标记位（顶栏左上角「FLog」字标 PNG，随主题亮暗切换深褐 / 奶白两份资产）。
""",
    ),
    (
        "apps/desktop/lib/src/widgets/shell/app_top_bar.dart",
        """/// 品牌标识：顶栏左上角「aag」字标（透明底 PNG，按主题亮暗选两份资产之一）。
///
/// 母版是用户提供的 `log_design_*.png`（浅色底 / 深色底各一），由
/// `tools/icons/make_aag_icon.py` 产出两份**真实资产**：
/// * [_kBrandMarkLightAsset] —— 黑字标，浅色主题用；
/// * [_kBrandMarkDarkAsset] —— 白字标，暗色主题用；与前者同几何（231×76 RGBA、
///   alpha 逐像素一致），仅 RGB 换白。
""",
        """/// 品牌标识：顶栏左上角「FLog」字标（透明底 PNG，按主题亮暗选两份资产之一）。
///
/// 母版是用户提供的 `fLog_浅.png` / `fLog_深色.png`（改名后为 `fLog_light.png` /
/// `fLog_dark.png`），由 `tools/build/icons/make_fluxlog_icons.py` 产出两份
/// **真实资产**：
/// * [_kBrandMarkLightAsset] —— 深褐字标，浅色主题用；
/// * [_kBrandMarkDarkAsset] —— 奶白字标，暗色主题用；与前者同几何（136×76 RGBA、
///   alpha 逐像素一致），仅 RGB 换亮色。
""",
    ),
    (
        "apps/desktop/lib/src/widgets/shell/app_top_bar.dart",
        """/// 16 高，宽度按原始比例自适应（231:76 ≈ 3.04 ⇒ ≈49px）；顶边距见 [kBrandMarkTopGap]。
""",
        """/// 16 高，宽度按原始比例自适应（136:76 ≈ 1.79 ⇒ ≈29px）；顶边距见 [kBrandMarkTopGap]。
""",
    ),
    (
        "apps/desktop/lib/src/widgets/shell/app_top_bar.dart",
        """    // 亮暗主题换的是**资产本身**（黑字标 / 白字标），不是给同一张图染色。
""",
        """    // 亮暗主题换的是**资产本身**（深褐字标 / 奶白字标），不是给同一张图染色。
""",
    ),
    # ----------------------------------------------------------------- pubspec
    (
        "apps/desktop/pubspec.yaml",
        """    # 托盘图标（tools/icons/make_aag_icon.py 生成，母版 log_design_darkbg.png，256×256 方块白字标）。
    - assets/icon.png
    # 顶栏左上角品牌标记（tools/icons/make_aag_icon.py 生成，母版 log_design_brightbg.png，231×76 透明底黑字标）。
    - assets/brand_mark.png
    - assets/brand_mark_dark.png  # 顶栏品牌标记 · 暗色主题白字标（tools/icons/make_aag_icon.py 生成，与上一行同几何，仅 RGB 换白）
""",
        """    # 应用图标（tools/build/icons/make_fluxlog_icons.py 生成，母版 fLog_light.png，256×256 方块奶白字标 + 深褐底）。
    - assets/icon.png
    # 顶栏左上角品牌标记（tools/build/icons/make_fluxlog_icons.py 生成，母版 fLog_dark.png，136×76 透明底深褐字标）。
    - assets/brand_mark.png
    - assets/brand_mark_dark.png  # 顶栏品牌标记 · 暗色主题奶白字标（与上一行同几何，仅 RGB 换亮色）
    # 托盘图标 · 浅色主题（浅米底方块 + 深褐字标，64×64）。
    - assets/tray_icon_light.png
    # 托盘图标 · 深色主题（深褐底方块 + 奶白字标，64×64）。
    - assets/tray_icon_dark.png
""",
    ),
    # ------------------------------------------------------- brand icon test
    (
        "apps/desktop/test/task48_brand_icon_test.dart",
        """/// 浅色主题品牌资产（黑字标）。
const String _lightAssetName = 'assets/brand_mark.png';

/// 暗色主题品牌资产（白字标，与浅色同几何，仅 RGB 换白）。
const String _darkAssetName = 'assets/brand_mark_dark.png';
""",
        """/// 浅色主题品牌资产（深褐字标）。
const String _lightAssetName = 'assets/brand_mark.png';

/// 暗色主题品牌资产（奶白字标，与浅色同几何，仅 RGB 换亮色）。
const String _darkAssetName = 'assets/brand_mark_dark.png';
""",
    ),
    (
        "apps/desktop/test/task48_brand_icon_test.dart",
        """  testWidgets('浅色主题：品牌位用黑字标 assets/brand_mark.png', (WidgetTester tester) async {
""",
        """  testWidgets('浅色主题：品牌位用深褐字标 assets/brand_mark.png', (WidgetTester tester) async {
""",
    ),
    (
        "apps/desktop/test/task48_brand_icon_test.dart",
        """  testWidgets('暗色主题：品牌位用白字标 assets/brand_mark_dark.png', (WidgetTester tester) async {
""",
        """  testWidgets('暗色主题：品牌位用奶白字标 assets/brand_mark_dark.png', (WidgetTester tester) async {
""",
    ),
    (
        "apps/desktop/test/task48_brand_icon_test.dart",
        """  testWidgets('暗色主题渲染不抛异常：品牌位 16 高、宽度按 231:76 等比、顶栏布局不挤', (
""",
        """  testWidgets('暗色主题渲染不抛异常：品牌位 16 高、宽度按 136:76 等比、顶栏布局不挤', (
""",
    ),
    (
        "apps/desktop/test/task48_brand_icon_test.dart",
        """    // 新字标 231×76（≈3.04:1）⇒ 16 高时宽 ≈48.63（旧素材 64×32 只有 32 宽）。
    // 精确到浮点：Image 按 intrinsic 比例算宽，没有像素吸附 ⇒ 3696/76 = 48.63157894736842。
    expect(
      mark.width,
      moreOrLessEquals(231 / 76 * 16, epsilon: 1e-9),
      reason: '实测宽度 ${mark.width}',
    );
""",
        """    // 新字标 136×76（≈1.79:1）⇒ 16 高时宽 ≈28.63（fLog 字标比上一代更方正）。
    // 精确到浮点：Image 按 intrinsic 比例算宽，没有像素吸附 ⇒ 2176/76 = 28.63157894736842。
    expect(
      mark.width,
      moreOrLessEquals(136 / 76 * 16, epsilon: 1e-9),
      reason: '实测宽度 ${mark.width}',
    );
""",
    ),
    (
        "apps/desktop/test/task48_brand_icon_test.dart",
        """      // 已知几何：两份都是 231×76。
      expect(_beUint32(png, 16), 231, reason: '$name 宽');
      expect(_beUint32(png, 20), 76, reason: '$name 高');
""",
        """      // 已知几何：两份都是 136×76（B65 换用 fLog 字标，宽高比 1.79）。
      expect(_beUint32(png, 16), 136, reason: '$name 宽');
      expect(_beUint32(png, 20), 76, reason: '$name 高');
""",
    ),
    (
        "apps/desktop/test/task48_brand_icon_test.dart",
        """    expect(light.length, 231 * 76);
""",
        """    expect(light.length, 136 * 76);
""",
    ),
    # ------------------------------------------------------------- packaging
    (
        "tools/build/make_installer.ps1",
        """  [string]$IconPath   = '',
""",
        """  [string]$IconPath   = '',
  [ValidateSet('light','dark')]
  [string]$IconTheme  = 'light',
""",
    ),
    (
        "tools/build/make_installer.ps1",
        """if ([string]::IsNullOrWhiteSpace($IconPath))   { $IconPath   = Join-Path $root 'apps\\desktop\\windows\\runner\\resources\\app_icon.ico' }
""",
        """if ([string]::IsNullOrWhiteSpace($IconPath)) {
  # Theme selection (B65): light -> app_icon.ico, dark -> app_icon_dark.ico.
  # The exe icon is baked into the binary from resources\\app_icon.ico, so a
  # dark-theme build must run tools\\build\\icons\\apply_windows_icon.ps1
  # -Theme dark BEFORE the flutter build.
  if ($IconTheme -eq 'dark') {
    $IconPath = Join-Path $root 'apps\\desktop\\windows\\runner\\resources\\app_icon_dark.ico'
  } else {
    $IconPath = Join-Path $root 'apps\\desktop\\windows\\runner\\resources\\app_icon.ico'
  }
}
""",
    ),
    (
        "tools/build/make_installer.ps1",
        """  'estimated_size_kb   = ' + $estimatedKb
""",
        """  'estimated_size_kb   = ' + $estimatedKb
  'icon_theme          = ' + $IconTheme
  'icon_path           = ' + $IconPath
""",
    ),
    (
        "tools/build/make_sfx.ps1",
        """  [string]$IconPath  = '',
""",
        """  [string]$IconPath  = '',
  [ValidateSet('light','dark')]
  [string]$IconTheme = 'light',
""",
    ),
    (
        "tools/build/make_sfx.ps1",
        """if ([string]::IsNullOrEmpty($IconPath)) {
  $IconPath = Join-Path $RepoRoot 'apps\\desktop\\windows\\runner\\resources\\app_icon.ico'
}
""",
        """if ([string]::IsNullOrEmpty($IconPath)) {
  # Theme selection (B65): light -> app_icon.ico, dark -> app_icon_dark.ico.
  if ($IconTheme -eq 'dark') {
    $IconPath = Join-Path $RepoRoot 'apps\\desktop\\windows\\runner\\resources\\app_icon_dark.ico'
  } else {
    $IconPath = Join-Path $RepoRoot 'apps\\desktop\\windows\\runner\\resources\\app_icon.ico'
  }
}
""",
    ),
    (
        "tools/build/make_sfx.ps1",
        """"sfx_out = $OutExe"
""",
        """"icon_theme = $IconTheme"
"icon_path = $IconPath"
"sfx_out = $OutExe"
""",
    ),
]

NEW_PS1 = r"""# FluxLog Windows icon theme switch (B65).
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
"""


def read_text(path: str):
    with open(path, "rb") as fh:
        blob = fh.read()
    bom = blob.startswith(b"\xef\xbb\xbf")
    text = blob.decode("utf-8-sig")
    crlf = b"\r\n" in blob
    return text.replace("\r\n", "\n"), bom, crlf


def write_text(path: str, text: str, bom: bool, crlf: bool) -> None:
    out = text.replace("\n", "\r\n") if crlf else text
    blob = out.encode("utf-8")
    if bom:
        blob = b"\xef\xbb\xbf" + blob
    with open(path, "wb") as fh:
        fh.write(blob)


def main() -> None:
    # group edits per file so each file is read/written once
    per_file = {}
    for rel, old, new in EDITS:
        per_file.setdefault(rel, []).append((old, new))

    failures = []
    prepared = {}
    for rel, edits in per_file.items():
        path = os.path.join(REPO, rel)
        if not os.path.exists(path):
            failures.append("%s: file missing" % rel)
            continue
        text, bom, crlf = read_text(path)
        original = text
        for idx, (old, new) in enumerate(edits):
            count = text.count(old)
            if count != 1:
                failures.append(
                    "%s: anchor #%d matched %d times (expected 1)\n--- expected ---\n%s\n--- actual ---"
                    % (rel, idx + 1, count, old)
                )
                continue
            text = text.replace(old, new, 1)
        if text == original:
            continue
        prepared[rel] = (path, text, bom, crlf)

    if failures:
        print("FATAL: %d anchor(s) did not match; nothing was written." % len(failures))
        for f in failures:
            print(f)
        sys.exit(1)

    for rel, (path, text, bom, crlf) in prepared.items():
        write_text(path, text, bom, crlf)
        print("patched %s" % rel.replace("\\", "/"))

    # new file: the Windows icon theme switch (ASCII, CRLF).
    ps1_rel = "tools/build/icons/apply_windows_icon.ps1"
    ps1_path = os.path.join(REPO, ps1_rel)
    blob = NEW_PS1.replace("\n", "\r\n").encode("ascii")
    with open(ps1_path, "wb") as fh:
        fh.write(blob)
    print("created %s" % ps1_rel.replace("\\", "/"))

    print("total edits applied: %d" % len(EDITS))


if __name__ == "__main__":
    main()
