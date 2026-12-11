# B75 验收记录 · 设置标签化 + 关于并入设置（2026-12-09 · 控制器）

> **批次性质**：产品缺陷修复 + 设置页信息架构改造。用户指令（原话）：「请修改windows版的“关于”页面，当前一旦进入关于，就无法关闭退出。请修改为设置的一个标签页，把设置页根据内容区分为几个标签页，保证进入关于可以退出」。
> **发布边界**：延续 B74 用户裁决「暂不发布，保留候选包」—— 本批只重新构建 / 打包到候选目录 + 装机验证；不发布、不做任何 git 写操作。

## 1. 设计裁决（固定，已执行并验证）

1. 设置页按内容拆 **6 个标签**：`appearance / system / plan / other / snapshots / about`。标签栏 = `Wrap(key: ValueKey('settings-tabs'))` + 6 个 `_ChoiceChip`，内容 = 6 区条件渲染。**禁 TabBarView / ListView / IndexedStack**（设置与关于都是壳内内容体，根是 `mainAxisSize: min` 的 Column 外套透明 Material，滚动由 LedgerPaper 的 SingleChildScrollView 负责）。
2. 关于并入 `about` 标签，内容直接 `const AboutPage()`；`settings-open-about` 保留 key、移入 `other` 标签，onTap 改就地切标签。
3. `/about` 深链改向 `const ShellHost(initialNavId:'settings', initialSettingsTab:'about')`；**删除壳外 `_AboutRoute` 类**（全仓零命中）⇒ 左导航恒在，结构性保证「进入关于可以退出」。
4. 版本：营销号保持 1.2.19，构建号 +16 → +17（`app_version.dart:12` `kAppBuildNumber='17'`、`pubspec.yaml:11` `version: 1.2.19+17`），给装机验收一个可判别产物。
5. 持久化走既有 SettingsRepository 通用 KV；文案复用既有 l10n key，未新增。

## 2. 派工与实现落点（R8）

- worker task `bg_80031232-7907-4554-a8f6-1e869ee1a54f` / session `mvs_cec03ba436b94d159b158462670813dd`，`model=custom_provider:provider-aa5659/deepseek-v4.1-flash-1017` / `effort=high` ⇒ **succeeded**。派工书 `docs\b75-settings-about-tabs-dispatch.md`（§1–10，task id 已回填）。
- `apps\desktop\lib\src\pages\settings_page.dart`：`initialTab` 参数（:42/:45）、`kTabIds`（:53）、initState 校验（:109-110）、`_selectTab` 同值早退、标签栏（:513）+ 6 chip（`settings-tab-appearance|system|plan|other|snapshots|about`，:518/:524/:530/:536/:542/:548）、`settings-open-about`（:837）、about 标签内容 `const AboutPage()`（:930）、`settings-status` 移出 system 块使所有标签可见。
- `apps\desktop\lib\src\app.dart`：`/about` 路由（:183-185）、`ShellHost.initialSettingsTab`（:209/:217）、`_content()` settings 分支传 initialTab（:380）、`_AboutRoute` 已删除。
- 测试：`task39_settings_page_test.dart` 改断 7 个标签 key + 新增 3 条 B75 判别性用例；`task45_about_page_gaps_test.dart` 删 `/about` 路由注册改走标签路径；`task73_snapshot_settings_test.dart` 新增 `_mountWithSnapshots()` 替换 8 处、:298 断言改 findsWidgets。
- 版本同步：`app_version.dart` + `pubspec.yaml` + b37 / b38 / b43 / task46 四测试；历史注释只追加不改写。

## 3. 门禁读数（控制器亲跑 · 真源 `reports\task51-gate\summary.txt`）

- `RUN_AT=2026-12-09 15:17:51` / `GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `GATE_EXIT=0`。
- desktop **1654** = `DESKTOP_EXPECTED=1654`（`ATTEMPTS=1` / `RETRY=NONE` / `BASELINE=1401` / `DELTA=253`）；core_data **363** / core_db **209** / core_domain **94** / core_sync **38**。
- 五套 analyze 全 `VERBATIM`（逐字 `No issues found!`，第五套 core_sync）。
- `VIOLATIONS=0` / `OUT_OF_SET=0` / `GATE_EXCLUDED=7`；`PS1_SCANNED=774` / `PS1_NEW_NON_ASCII=0` / `PS1_ASCII_VIOLATIONS=0`。
- `SITE_VERSION_CHECK=PASS`（`SITE_PKG_COUNT=1`，`fluxlog-Setup-1.2.18.exe`，23,236,670 B / sha16 `6EF3780A7D8AEE05`，LOCAL + PUBLIC 双腿全匹配）。
- `STATUS_LINES=17` / `HEAD=3227d33` / `AHEAD=0` / `GIT_EXIT=0`；`ANDROID_GATE=SKIP`。
- **时序声明**：此跑先于 B75 台账回写；回写只动白名单内 `.md` 文本，`FP_*` 只登记不断言，随写入漂移属正常。

## 4. 门禁白名单登记（控制器侧）

`reports\task51-gate.ps1` 在 B74 块后追加 B75 注释块 + `'docs/b75-*',` + `'reports/b75-*'`：**78,403 → 78,971 B**，sha16 `282795C4143DFEEF` → **`042ADEC3F79A5A6A`**，CRLF 1,492 → **1,502**，`NON_ASCII=0` / `parseErrors=0`。版本 / 测试文件由既有通配覆盖，无需新增登记。

## 5. 构建与打包（流水线 `reports\b75-final-run.ps1` · 日志 `reports\b75-final-run.log`）

- 构建：`flutter build windows --release` ⇒ `BUILD_EXIT=0`。
- 旧候选归档（R4 不删）：`release\_candidate-1.2.19\archive\fluxlog-Setup-1.2.19-build16-superseded.exe` = **23,375,242 B / sha16 `11CB3D2032349E46`**（= B74 旧候选，只对旧树有效）。
- 打包：`make_installer.ps1 -Version 1.2.19 -OutDir release\_candidate-1.2.19` ⇒ `PACK_EXIT=0`。
- 新候选包：`release\_candidate-1.2.19\fluxlog-Setup-1.2.19.exe` = **23,375,799 B / SHA256 `26F2C9F00DBB5DD0078A3EB766C5DD70F2D96E47BF8F518280A7C888B5956C92` / sha16 `26F2C9F00DBB5DD0`**（控制器独立回读，不信任装置自述）。
- `release\` 顶层 exe 仍 = 1（`fluxlog-Setup-1.2.18.exe`）⇒ 站内版本检查不破。

## 6. 装机与启动

- 静默 `/S` 装机 ⇒ `SETUP_EXIT=0`；`D:\Program Files\fluxlog\fluxlog.exe` **FileVersion=1.2.19+17**（本轮再次回读）。
- 启动 ⇒ `LAUNCH_PID=187144`，本轮回读 `ALIVE=True`。应用保留运行，供用户人眼确认设置标签与关于退出。
- `CANDIDATE_FILEVERSION=1.2.19`（安装包版本资源只显示营销号）属正常；装机版本判别看已安装 exe 的 FileVersion。

## 7. 工作树与写集

`STATUS_LINES=17` / `HEAD=3227d33`（未 commit）：M `AGENTS.md` / `app.dart` / `app_version.dart` / `settings_page.dart` / `pubspec.yaml` / b37 / b38 / b43 / task39 / task45 / task46 / task73 七测试 / `docs/B1_验收记录.md`；?? `docs/b74-dispatch-w1-version-1.2.19.md` / `docs/b74-handoff-20261209.md` / `docs/b74-release-1.2.19-acceptance.md` / `docs/b75-settings-about-tabs-dispatch.md`。本轮回写再增 `docs/b75-settings-about-tabs-acceptance.md` 与 `docs/b75-handoff-20261209.md`（均在白名单）。`reports\` 被 gitignore（`.gitignore:57`），流水线脚本 / 日志不计行。

## 8. 判别性测试（desktop 1651 → 1654，+3）

1. 默认 appearance 标签：其它区内容 `findsNothing`（证条件渲染真拆分，不是全量堆叠）。
2. ShellHost 内进关于再切走：NavRail 恒在（证「可退出」是结构性的，不依赖返回按钮）。
3. `FluxLogApp` `pushNamed('/about')`：落壳内 `settings-tabs` + `about-page`（证深链不再走壳外）。

另 task39 改断 7 个标签 key（`settings-tabs` + 6 个 `settings-tab-*`）。

## 9. 明确未做 / 未验证（诚实边界）

1. **人眼验收未做**：设置 6 标签观感、关于长页面 TOC 跳转滚动位置（`about_page.dart` 7 个 GlobalKey + `Scrollable.ensureVisible` 嵌入标签后编译 / 测试通过，但像素级正确性只有真机 / 人眼能确认；本模型不能可靠读像素）。应用运行中（PID 187144），待用户确认。
2. `settings_page.dart` / `about_page.dart` 存量不符合 dart format，本批未整体格式化以免无关大 diff（门禁不查此项）。
3. changelog 文案增补（1.2.19 条目描述设置标签化）属后续开放项。
4. **发布全程未授权**：未 commit / push、未打 tag、未 GitHub Release、未站内替换、未 APK；唯一可分发包仍 1.2.18。
5. 最终树复跑（台账回写后再跑一遍门禁）本轮未做 —— 回写只动白名单 `.md`，属可选项。

## 10. 证据索引

- 门禁真源：`reports\task51-gate\summary.txt`（`RUN_AT=2026-12-09 15:17:51`）
- 流水线日志：`reports\b75-final-run.log`；脚本：`reports\b75-final-run.ps1`（纯 ASCII + CRLF，parseErrors=0）
- 派工书：`docs\b75-settings-about-tabs-dispatch.md`
- 交接件：`docs\b75-handoff-20261209.md`（本批唯一权威交接文档，自带完整全文）
- AGENTS.md 字节备份（§7 编辑前）：`reports\b75-agents-backup-before-s7.md`（sha16 `101BCD97F6068C7F`）
- 前批交接：`docs\b74-handoff-20261209.md` / `docs\b74-release-1.2.19-acceptance.md`
