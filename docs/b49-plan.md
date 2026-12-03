# B49 计划 · 版本抬升出包 + 推送 + 站内发布 + GUI 全主题美化（2026-12-03）

> 批次 **B49**。控制器 = root session（`mvs_bf8656acb2cb49d49d1b3dfc5f729b35`）。
> 上游：`docs\handoff-b48-20261203.md`（B48 收口，门禁 PASS，工作区 dirty，未出包、零 git 写操作）。
> 用户当轮指令两条：
> 1. 升级版本号、打包最新安装文件（B48 未出包）、commit + push 到 GitHub 与 aiec.fun，**包括版本文件**；
> 2. 调用 `/ui-ux-pro-max` 对 actlog 的 GUI **所有主题**进行一次美化。

---

## 1. 授权口径（当轮）

| 事项 | 裁决 | 依据 |
|---|---|---|
| 版本抬升 + 出包 | **授权** | 用户当轮指令第 1 条 |
| git commit + push | **授权** | 用户当轮指令第 1 条 + R8（用户 2026-12-03 当轮明确要求） |
| 站内（aiec.fun）替换 | **授权** | 用户当轮指令第 1 条「提交到 github 和 aiec.fun」+ R3 |
| **git tag** | **未授权 ⇒ 不做** | R3：须当轮明确授权；本轮只说 commit + push |
| **GitHub Release** | **未授权 ⇒ 不做**；README 已写明本仓库不发布 Release 资产 | 同上 |
| GUI 全主题美化 | **授权** | 用户当轮指令第 2 条 |

## 2. 写集表（R1 / R8 · 独占路径）

| 行 | 写集 | 写者 | 状态 |
|---|---|---|---|
| W-49-1 | `apps\desktop\pubspec.yaml`、`apps\desktop\lib\src\app_version.dart`、`apps\desktop\test\b37_learning_display_test.dart`、`apps\desktop\test\b38_learning_alignment_test.dart`、`apps\desktop\test\b43_learning_seed_test.dart`、`apps\desktop\test\task46_font_version_test.dart` | worker A（`custom_provider:provider-aa5659/deepseek-v4.1-flash-1017`，effort=high） | 派工中 |
| W-49-2 | `docs\b49-plan.md`、`docs\handoff-b49-*.md`、`docs\B1_验收记录.md`、`AGENTS.md`（§2 R3 + §7） | 控制器（台账写集） | 本文件 |
| W-49-3 | `reports\task51-gate.ps1`（登记 `docs/b49-*`、`docs/handoff-b49-*`、`reports/b49-*` 等）、`reports\b49-*`、`reports\task51-gate\*`、`reports\_release_archive_b49\` | 控制器 | 待执行 |
| W-49-4 | 站点源目录 `E:\办公文件\L1网站\actlog\`（`version.json`、`study\software\*`、`_upload_actlog_files.py`） | 控制器（R7 既有惯例例外口径：站点源目录在项目外） | 待执行 |
| W-49-5 | GUI 主题美化写集（`apps\desktop\lib\src\theme\*` 及相关 widget） | worker（待用户裁决发布顺序后确定） | 待定 |

**并发**：写集重叠则串行，同一文件只允许一个写者（R8）。W-49-1 与 W-49-5 都落在 `apps\desktop` ⇒ **串行**。

## 3. 已知前置事实（盘上回读，2026-12-03）

- `git`：分支 `main`，`HEAD=2137ccc`（B47 closeout），`AHEAD=0 / BEHIND=0`；工作区 dirty（B48 代码 + 文档未提交）。
- `release\` 顶层 exe 实测 **1**：`actlog-Setup-1.2.12_20261203-204720.exe`（23,075,749 B）。
- 源码版本 **1.2.12+9**（`pubspec.yaml` / `app_version.dart`）。
- B48 门禁（`reports\task51-gate\summary.txt`，`RUN_AT=2026-12-03 22:02:31`）：desktop **1403** / core_data **363** / core_db **177** / core_domain **94**，四包 analyze 逐字 `No issues found!`，`VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0`，`GATE_VERDICT=PASS`。
- 主题结构：`apps\desktop\lib\src\theme\`（`app_theme.dart` 浅色/深色两档 × `AppAccent` × `DensityProfile`；`theme_tokens.dart` 27,730 B 为颜色真源；`app_tokens.dart` 只留尺寸）。
- 站内落点：`/actlog/study/software/`（`index.html` / `download.php` / `version.json`），上传脚本 `E:\办公文件\L1网站\actlog\_upload_actlog_files.py`（paramiko SFTP，密码只从 `.vscode\sftp.json` 读、绝不打印）。

## 4. 顺序裁决

发布顺序（修复版先发 / 美化后发 / 合成一次发布）**由用户当轮裁决**，裁决到达后在本节登记结论并据此排 W-49-5 与出包次序。

## 5. 硬纪律（本批沿用）

- 跑门禁 / 全量测试前，先把 `apps\desktop\build\test_cache\build` 用 `Move-Item` **改名挪走**（R2，不删）。
- 门禁 desktop 用例数是**精确等值**：`-ExpectDesktopTests` 必须传当轮新数（B48 后 = **1403**）；`core_data` 硬等值 **363**。
- `flutter build windows` 必须用 `ProcessStartInfo.WorkingDirectory=apps\desktop`（§5 坑 1）。
- `tools\build\make_installer.ps1` 的 `$Version` 默认值仍是 `1.0.0` ⇒ 出包**必须显式传参**。
- 旧安装包**改名归档**（R4 不删）到 `reports\_release_archive_b49\`；`release\` 顶层 exe 计数必须回到 **1**。
- commit subject 一律英文（R9）；中文证据指针放 body。
- 装机脚本 `reports\b43-closeout\b43-install.ps1` 在应用运行时必失败 ⇒ **先结束 `actlog` 进程再跑**。
- 站内回读必须带 `?_=<ts>` cache-busting；取 302 头用 `curl.exe -s -D - -o NUL`（`Invoke-WebRequest -MaximumRedirection 0` 拿不到头）。
