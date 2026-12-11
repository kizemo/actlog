# B75 派工书 · 设置页标签化 + 「关于」并入设置标签（修复进入关于无法退出）

- 批次：B75
- 日期：2026-12-09
- 控制器：root session `mvs_82da14cf21024b6babcb623d3a50327a`
- 执行者：worker（R8 显式 model + effort，见文末）
- worker task id：`bg_80031232-7907-4554-a8f6-1e869ee1a54f`（session `mvs_cec03ba436b94d159b158462670813dd`）
- 真源规范：`F:\soft\00selfmade\fluxlog\AGENTS.md`（R1–R9、§3 验证装置、§5 工具坑）。**动手前完整读 AGENTS.md，再读本派工书，再盘上读实下列源码。不要凭本派工书的行号盲改——行号是控制器上一轮勘察值，可能因并行台账写入漂移，一律以你盘上读到的当前内容为准（R5）。**

---

## 1. 背景与用户原话

用户最新指令（逐字）：

> 请修改windows版的"关于"页面，当前一旦进入关于，就无法关闭退出。请修改为设置的一个标签页，把设置页根据内容区分为几个标签页，保证进入关于可以退出

前序 B74（1.2.19 出包 + 装机验收）已收口，用户裁决「暂不发布，保留候选包」。B74 候选包只对 `HEAD=3227d33` 那棵树有效；本批要改 `apps\desktop`，候选包随之失效，收口阶段由控制器重新构建/打包/装机（worker 不做发布动作）。

## 2. 根因（控制器已盘上坐实，worker 须复核）

- `apps\desktop\lib\src\app.dart`
  - routes 表约 177–184：`'/settings'` → `ShellHost(initialNavId:'settings')`（壳内，左导航恒在）；`'/about'` → `const _AboutRoute()`（约 183）。
  - `_AboutRoute`（约 194–207）是**壳外**一个裸 `Scaffold(backgroundColor: tokens.paper, body: SingleChildScrollView(padding 24, child: AboutPage()))`，**没有 NavRail、没有返回按钮**⇒ 用户从设置点「关于」被 push 进这个壳外页后，无法切回任何页，被困住。这就是缺陷根因。
  - `ShellHost._content()`（约 376–402）：`'settings' => const SettingsPage()`（约 387），无 `'about'` 分支。`_go`/`_onNavSelected` 只切 `_nav` 状态、不 push。
  - 注释（约 217–219）明示旧设计「/about 走壳外，关于页没有导航项，只在设置页与深链里可达」——本批就是要推翻这条旧设计。
- `apps\desktop\lib\src\pages\settings_page.dart`（约 1142 行）
  - 根 build（约 447–453）：`Material(transparency) > Column(key: ValueKey('settings-page'), crossAxisAlignment: stretch, mainAxisSize: min)`。**不自建 Scaffold**，滚动由壳 `LedgerPaper` 的 `SingleChildScrollView` 负责。
  - 现有 6 个内容区（拆标签的天然分组）：
    1. 外观 `sectionAppearance`（约 466–568：主题 system/light/dark、配色 ink/green/blue、语言 zh/en）
    2. 系统集成 `sectionSystem`（约 570–614：开机启动 switch、桌面快捷方式按钮、executablePath、_status）
    3. 每天计划窗口 `sectionPlanWindow`（约 616–650：planStart/planEnd 整点下拉、planWindowHint）
    4. 其它 `sectionOther`（约 654–728：密度 compact/comfortable/roomy、优先级 quadrant/abc、恢复默认按钮）
    5. 数据快照 `sectionSnapshots`（约 730–806：备份/刷新/校验/恢复/打开目录 + 快照列表，B72）
    6. 关于入口（约 808–822）：按钮 key `settings-open-about`（约 817），`onTap: () => Navigator.of(context).pushNamed('/about')`（约 819）——**正是这一 push 把用户送进壳外死路**。
  - footnote 约 825。
  - 私有组件：`_SettingRow`、`_ChoiceChip`（InkWell+Container，selected 用 ink 底）、`_ActionButton`、`_HourDropdown`（option key `settings-hour-option-$hour`）、`_sectionTitle`、`_hintStyle`、`_monoStyle`。
  - initState（约 80）postFrame → `_loadBootState` + `_refreshSnapshots`。
- `apps\desktop\lib\src\pages\about_page.dart`（约 509 行）
  - `AboutPage extends ConsumerStatefulWidget`（约 20）；根 `Material(transparency) > Column(key: ValueKey('about-page'), stretch, min)`（约 140–146）。
  - 标题 `t.aboutTitle`（约 147）+ 简介（约 156）+ 本页导航 TOC `Wrap`（约 164–174，7 条 `_TocEntry`，onTap → `_scrollToSection`）。
  - 7 区块用 `_anchors[0..6]`（GlobalKey）：版本(约179)/最近变更(约251)/数据与隐私(约261)/仓库(约271)/开发者(约298)/其它软件(约319)/许可证(约355)。
  - `_scrollToSection`（约 109–119）用 `Scrollable.ensureVisible`，注释明示「滚动容器在外层，自己找最近 Scrollable，不依赖本页自建滚动视图」⇒ **嵌进设置标签后仍可用，AboutPage 本体几乎不需要改**。

## 3. 固定设计裁决（控制器已定，worker 执行，不要再发问卷/不要再改方向）

1. **设置页标签化**：`SettingsPage` 内部按现有 6 个内容区拆成 6 个标签：
   - `appearance`（外观）、`system`（系统集成）、`plan`（每天计划窗口）、`other`（其它）、`snapshots`（数据快照）、`about`（关于）。
   - 标签控件：一排标签按钮，**用 `Wrap` 承载**（避免窄窗溢出；`Wrap` 在无界高度下安全）。每个标签按钮 `ValueKey('settings-tab-<id>')`，id 取上面 6 个。视觉复用现有 `_ChoiceChip` 风格（selected 用 ink 底），或新建一个等价的 `_SettingsTab` 私有组件——**禁止 `TabBarView` / `ListView` / 任何需要有界高度的控件**（壳内拿无界高度会抛 `RenderBox was not laid out`，源码注释已明示这条纪律）。
   - 内容渲染：**条件渲染选中区**（`if (_tab == 'appearance') sectionAppearance(...) else if ...`），不要 `IndexedStack` 常驻构建全部隐藏页（避免隐藏标签触发 AboutPage/快照的 initState 副作用）。根仍是 `Column(mainAxisSize: min)`，外套透明 `Material`，**不自建 Scaffold**。
   - 状态：`SettingsPage` 新增 `String _tab`，默认 `'appearance'`。新增可选构造参数 `final String initialTab;`，`const SettingsPage({this.initialTab = 'appearance'})`，initState 里 `_tab = widget.initialTab`。
   - 标签文案：**优先复用现有各区段标题的 l10n key**（worker 盘上读 l10n 确认，例如 `t.settingsAppearance` 之类是否已存在）；「关于」标签复用 `t.aboutTitle`。只有确实缺失时才新增 l10n key，且**中英双语都要补**。不新增仓库方法、不改 schema、不动 `SettingsRepository`。
   - 切标签时建议 postFrame 用 `Scrollable.ensureVisible` 把 `settings-page` 根滚到顶（提升观感，非硬判据；做不到不阻塞）。
   - footnote 保留在标签内容下方、所有标签都可见。
2. **「关于」并入设置标签**：`about` 标签的内容直接 `const AboutPage()`（AboutPage 公共 API 保持不变，根 key `about-page` 保留）。AboutPage 本体原则上不改；若因嵌入需要微调，必须保留全部既有 ValueKey 锚点（见 §5）。
3. **`settings-open-about` 按钮改向**：保留该按钮与 key，`onTap` 从 `pushNamed('/about')` 改为 `setState(() => _tab = 'about')`（就地切到关于标签，不再 push 壳外路由）。
4. **`/about` 深链改向（关键：保证可退出）**：
   - `app.dart` routes 里 `'/about'` 改为构建 `ShellHost(initialNavId: 'settings', initialSettingsTab: 'about')`（壳内 ⇒ 左导航恒在 ⇒ 天然可退出）。
   - `ShellHost` 新增可选参数 `final String? initialSettingsTab;`，在 `_content()` 的 `'settings'` 分支把它透传给 `SettingsPage(initialTab: ...)`（默认 appearance）。
   - **移除 `_AboutRoute` 这个壳外裸 Scaffold 类**（这是类删除，不是文件删除，不违反 R4）。移除前先 grep 全仓（含 test）确认没有其它引用；有引用一并改向。
   - 复核：grep 全仓 `pushNamed('/about')` / `'/about'` 的其它调用点（顶栏、深链、测试），全部改向到「壳内 settings + about 标签」语义，不得再有任何把用户送进壳外无导航页的路径。
5. **版本构建号抬升（Phase 2，UI 改完且测试绿之后再做）**：
   - 营销版本保持 `1.2.19`（B74 候选包未发布），**只把 build number `+16` 抬到 `+17`**，给装机验收一个可判别的新产物。
   - worker 先读 `docs\b74-release-1.2.19-acceptance.md` 里 W1 版本抬升触及的文件清单，按同一组落点把 `16`→`17`（pubspec.yaml 的 `version: 1.2.19+16`→`+17`、版本常量、以及任何断言 `+16` 的测试）。**不要动营销号 1.2.19，不要动 changelog 文案**（changelog 增补属后续开放项，本批不做）。
   - Phase 2 单独汇报触及文件与测试改动。若 Phase 1 已绿但 Phase 2 受阻，如实报「Phase 1 done / Phase 2 pending」，不要硬凑。

## 4. 写集 / 禁写集（R1）

**worker 允许写（apps/packages 内，本批唯一写者）：**
- `apps\desktop\lib\src\pages\settings_page.dart`
- `apps\desktop\lib\src\pages\about_page.dart`（仅在嵌入确需微调时；优先不改）
- `apps\desktop\lib\src\app.dart`
- `apps\desktop\lib\src\l10n\` 下相关语言文件（仅补缺失标签文案，中英双语）
- `apps\desktop\pubspec.yaml`（Phase 2 build number）
- Phase 2 版本常量落点文件（按 B74-W1 清单，worker 盘上确认）
- 相关测试文件（见 §6），以及 grep 出来的其它引用 `/about`、`settings-open-about`、`_AboutRoute`、`+16` 的测试/源码落点。

**禁写：**
- 控制器台账：`docs\*`、`AGENTS.md`、`reports\*`、`.superpowers\*`、计划文件——worker 一律不碰（控制器收口时写）。
- `release\*`、任何分发产物、git commit/push/tag/Release——**本批全程未授权**（R3）。
- 不删任何文件（R4）；要归档一律 `Move-Item` 改名，且 worker 不做归档动作（控制器负责）。
- 不改 `packages\core_*` 的 schema/仓库方法；不动移动端 APK。

## 5. 必须保留的测试锚点 ValueKey（改结构不许丢）

- 关于：`about-page`、`about-version`、`about-check-update`、`about-online-upgrade`、`about-online-upgrade-reason`、`about-check-result`、`about-copy-result`、`about-open-releases`、`about-changelog`、`about-privacy`、`about-repo-url`、`about-open-repo`、`about-copy-repo`、`about-developer`、`about-open-developer`、`about-open-alpha`、`about-open-pageweaver`、`about-pageweaver-unverified`、`about-licenses`。（worker 盘上核对 about_page.dart 实际 key 全集，以盘上为准，本清单是控制器勘察值。）
- 设置：`settings-page`、`settings-theme-*`、`settings-accent-*`、`settings-lang-*`、`settings-launch-on-boot`、`settings-shortcut-button`、`settings-executable-path`、`settings-status`、`settings-plan-start`、`settings-plan-end`、`settings-plan-window-hint`、`settings-density-*`、`settings-priority-*`、`settings-reset-button`、`settings-reset-cancel`、`settings-reset-confirm`、`settings-snapshot-*`、`settings-hour-option-$hour`、`settings-open-about`。
- 新增：`settings-tab-appearance|system|plan|other|snapshots|about`。

## 6. 测试义务（R2：改结构会动既有断言，必须同步改测试并报新计数）

既有测试（worker 盘上确认文件名/行数，控制器勘察值）：
- `apps\desktop\test\task39_settings_page_test.dart`（约 408 行，~11 例）
- `apps\desktop\test\task39_about_page_test.dart`（约 403 行）
- `apps\desktop\test\task45_about_page_gaps_test.dart`
- `apps\desktop\test\task46_about_licenses_test.dart`
- 以及 grep 出来的其它引用 `/about`、`_AboutRoute`、`settings-open-about`、`+16` 的测试。

改造要点：
1. 凡是「pump SettingsPage 后直接找某区段控件」的用例：拆标签后非激活区不可见 ⇒ **必须先 tap 对应 `settings-tab-<id>` 再断言**。逐例改，不要简单删用例。
2. 凡是断言「所有区段同时可见」的用例：改为「逐标签切换后各自可见」。
3. AboutPage 单独 pump 的用例（task39_about / task45 / task46）：AboutPage 公共 API 不变 ⇒ 原则上仍绿；若因嵌入微调导致红，按新结构修，保留锚点。
4. **新增判别性用例（必须有，好/坏样本都能区分，R5/verification-discipline）：**
   - 设置页默认落在 `appearance` 标签；tap `settings-tab-about` 后 `about-page` 可见，且**左导航/壳仍在**（断言壳内可退出语义：例如 NavRail 或 settings 其它标签按钮仍可见，tap `settings-tab-appearance` 能切回 ⇒ 证明「进入关于可以退出」）。
   - `settings-open-about` 按钮 tap 后**不发生路由 push**（不再进壳外页），而是就地切到 about 标签（`about-page` 可见、`settings-tab-about` 选中）。
   - `/about` 深链：pump 带 routes 的 MaterialApp，`pushNamed('/about')` 后落点是 **ShellHost 壳内 settings + about 标签**（左导航在、`about-page` 可见），**不再是壳外裸 Scaffold**。这条是根因回归测试，必须能判别旧坏行为（旧 `_AboutRoute` 无导航）与新好行为。
   - 6 个标签各自 tap 后对应区段锚点可见（appearance/system/plan/other/snapshots/about 各一条或合并参数化）。
5. Phase 2：任何断言 `1.2.19+16` 的测试同步改 `+17`。
6. **报新 desktop 全量计数**（B74 基线 1651，本批必然变化）。控制器最终门禁用 `-ExpectDesktopTests <你报的新值>`，所以你的计数必须来自盘上真跑（`--reporter compact` 不打印通过用例名，0 命中≠没跑；要不可辩驳证据用 `--reporter json`，见 §7 坑）。

## 7. 验证装置与命令（worker 跑 analyze + desktop 全量；最终门禁控制器跑）

镜像必须**进程内**设置；flutter 用绝对路径；`dart` 裸命令不在 PATH。

```powershell
# analyze（五套都要逐字 No issues found!）
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
cd 'F:\soft\00selfmade\fluxlog\apps\desktop'; & 'F:\soft\flutter\flutter\bin\flutter.bat' analyze
# 其余四套 core_domain / core_db / core_data /（按 AGENTS.md §3 的五套清单）同样 analyze

# desktop 全量测试前先把 test_cache\build 改名挪走（不删），否则 OS Error 183 挂死
cd 'F:\soft\00selfmade\fluxlog\apps\desktop'
if (Test-Path 'build\test_cache\build') { Move-Item 'build\test_cache\build' 'build\test_cache\build_b75bak' }
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
& 'F:\soft\flutter\flutter\bin\flutter.bat' test --reporter compact 2>&1 | Select-Object -Last 30
"TEST_EXIT=$LASTEXITCODE"
```

- 全量 desktop 约 8 分钟属正常（多进程并行，跑批结束才落盘），不是卡死。
- 最终树门禁（**控制器跑，worker 不跑**）：`reports\task51-gate.ps1 -ExpectDesktopTests <新值>`，脚本自挪 test_cache。硬判据：desktop 精确等值、五套 analyze 逐字 `No issues found!`、`VIOLATIONS=0`、`OUT_OF_SET=0`、`.ps1` 纯 ASCII+CRLF、Dart 源 LF 无 BOM、`print(`=0。
- worker 新增/改动的 Dart 源：**LF 行尾、无 BOM、无 `print(`**。若写任何 `.ps1` 辅助脚本：纯 ASCII + CRLF，编辑后 `Parser::ParseFile` 校验（本批原则上不需要 worker 写 ps1）。

## 8. 工具坑速查（AGENTS.md §5 相关条，worker 动手前读全 §5）

- `reports\` 被 `.gitignore` 忽略 ⇒ grep 工具默认跳过；搜 reports 内文件必须显式给文件路径，否则 0 命中是假象。
- 读 AGENTS.md §7 大行会被截断 ⇒ 逐字内容按行取。
- 控制器侧 `Move-Item` 可能被安全网关按删除类拦截；worker 侧挪 test_cache 若被拦，如实报，不要改用永久删除。
- PowerShell 数组字面量尾逗号致整脚本 ParserError；计数一律 `@(...).Count`；`python -c` 含双引号被引号规则破坏 ⇒ 落 `.py` 再跑。
- `--reporter compact` 不打印通过用例名 ⇒ 0 命中≠没跑；不可辩驳证据用 `--reporter json`。
- 抓屏只用 `PrintWindow`，先确认 Default 桌面（影刀虚拟桌面内取帧失真）；本模型不能可靠读像素，**界面观感由用户人眼确认**，worker 不要声称「看过界面没问题」。
- 对同一 task 连续三次 task_output 会触发停止轮询提醒 ⇒ 控制器侧用独立 mtime 等待或直接 read summary。

## 9. 汇报格式（worker 最终回复必须含，控制器据此跑门禁 + 收口）

1. **Phase 1（UI + 测试）**：逐文件列出改动（路径 + 一句话改了什么）；6 标签实现方式（Wrap + 条件渲染确认）；`/about` 改向与 `_AboutRoute` 移除确认；`settings-open-about` 改向确认；grep 其它 `/about` 调用点的处置。
2. **新增/修改测试清单** + 判别性用例说明（尤其「进入关于可退出」回归用例怎么判别新旧行为）。
3. **五套 analyze 结果**（逐字 `No issues found!` 与否）。
4. **desktop 全量新计数**（真跑值，附 TEST_EXIT；若用 json reporter 附通过/失败统计）。
5. **Phase 2（build number 16→17）**：触及文件清单 + 测试改动 + 是否 done/pending。
6. **git 状态**：`git status --porcelain -uall` 行数与清单（区分本批写集 vs 控制器既有台账 11 行）；`HEAD` 短 sha（应仍 `3227d33`，worker 不 commit）。
7. **边界声明**：未 commit/push/tag/Release、未删文件、未碰控制器台账、未动 packages schema、未出 APK。
8. 任何受阻/未验证项如实列，不要硬凑绿。

## 10. R8 派工登记

- model（显式，逐字）：`custom_provider:provider-aa5659/deepseek-v4.1-flash-1017`
- effort（显式）：`high`
- agent：`worker`
- 派工书路径（本文件）：`F:\soft\00selfmade\fluxlog\docs\b75-settings-about-tabs-dispatch.md`
- worker task id：`<待回填>`

> 接力提示（控制器收口时用，worker 忽略）：本批 governed by AGENTS.md R1–R9。控制器只写派工书/台账/跑验证装置；实现交 worker。收口需：门禁 PASS（新 ExpectDesktopTests）→ 重新构建/打包到候选目录（旧 1.2.19+16 候选包 Move-Item 归档，不删）→ 静默装机 → FileVersion 1.2.19+17 → 启动验证 → 台账（docs\b75-*、AGENTS.md §7、B1 验收记录、.superpowers progress/handoff）→ 回答正文给一句话接力 prompt。发布仍属未授权（用户 B74 裁决「暂不发布」延续，除非用户新指令）。