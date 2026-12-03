# B47 计划 · README 重写 + 版本抬升 + GitHub 推送 + 站内发布（2026-12-03）

> 状态：**B47 已收口**（2026-12-03 · 控制器）。派工书（brief）是唯一实现契约（R8），本文件是写集表与裁决真源（R1）。
> 上游：B46 已收口并推送（HEAD `c27bb6b`，AHEAD=0 / BEHIND=0），1.2.11 已装机 PASS。
> 门禁基线（R2 表）：desktop **1401** / core_data **355** / core_db **177** / core_domain **94**（2026-12-03 17:32:48 实测）。
> 接力链：`docs\relay.json` = `status: done`（无并发链，写集无冲突）。

## 0. 用户当轮指令（原文四条，范围即这四条）

1. 请参考《用日志帮助精进》的内容，修改github的readme部分，更清楚地体现actlog的作用、价值和优势。
2. 确保只启动一个应用端，避免重复启动应用端。
3. 确认修改后的版本，已经升级版本号commit、push，提交到github。
4. 在 www.aiec.fun，参考 filemanager 项目，同样上传exe文件和版本文件到这个网站，搭建一个下载页，点击下载页中的下载按钮，可以直接下载最新版本。注意当前已经在网站建立了一个上传学习资料的文件夹，请把软件也上传到这个文件夹中，可以在这个文件夹中建立子文件夹。

**授权口径（控制器裁决）**：

- 第 3 条 = **commit + push 明确授权**（R3 / R8 满足）。
- 第 4 条 = **站内替换明确授权**（R3 满足）。
- **git tag 与 GitHub Release 未被当轮指令提及 ⇒ 本批不做**，须另行裁决（R3）。
- 第 1 条改写只动 `README.md` / `README.zh-CN.md`，属公开面文本 ⇒ 正文一律英文（R9；`README.zh-CN.md` 属中文版，可留中文）。

## 1. 目标

| 编号 | 目标 | 判据 |
|---|---|---|
| G-1 | README 重写：以《用日志帮助精进》的论证骨架讲清 actlog 的**作用 / 价值 / 优势**，并订正 README 里已过时的硬数据 | 两份 README 落盘；门禁 PASS；README 中不再出现 1.0.0 包 / 旧基线等过时数 |
| G-2 | 源码版本抬升到 **1.2.12**（构建号 +9 不变，与 B45/B46 先例一致） | `pubspec.yaml` / `app_version.dart` / 4 个版本测试字面量一致；`flutter analyze` 逐字 `No issues found!` |
| G-3 | 出包 + 装机客观验收 + **全流程单实例** | `release\` 顶层 exe = 1；装机 `PAYLOAD_MATCH=1`、userdata 哈希不变；任何时刻 `actlog` 进程数 = 1 |
| G-4 | 站内发布：软件落到已存在的「学习资料」文件夹下的子文件夹，建独立下载页，按钮直下最新版 | 公网回读：`study/software/version.json` 版本正确；`study/software/download.php` 302 + `X-Latest-Version`；顶层页按钮可下载 1.2.12 |
| G-5 | commit + push GitHub | 远端 `main` = 本地 HEAD；commit subject 英文（R9） |

## 2. 写集表（独占路径，R1）

| 行 | 写集（独占路径） | 写者 | 状态 |
|---|---|---|---|
| W-47-1 | `apps\desktop\pubspec.yaml`、`apps\desktop\lib\src\app_version.dart`、`apps\desktop\test\b37_learning_display_test.dart`、`b38_learning_alignment_test.dart`、`b43_learning_seed_test.dart`、`task46_font_version_test.dart` | worker A | **已完成**（1.2.11→1.2.12 等长替换；`analyze` 逐字 `No issues found!`；4 文件 `+33` 全绿） |
| W-47-2 | `README.md`、`README.zh-CN.md` | worker B | **已完成**（两轮派工：价值主张段 + 1.2.12 真值段；控制器盘上复扫 CJK 0、旧 sha 0 命中） |
| W-47-3 | `docs\b47-plan.md`、`docs\handoff-b47-20261203.md`、`docs\B1_验收记录.md`、`AGENTS.md`（§2 R3 真源行 + §7 状态快照） | 控制器（台账写集） | **已完成** |
| W-47-4 | `reports\task51-gate.ps1`（白名单登记 `docs/b47-*` / `docs/handoff-b47-*`）、`reports\b47-*`、`reports\task51-gate\*` | 控制器（台账写集） | 白名单已登记 |
| W-47-5 | 站点源目录 `E:\办公文件\L1网站\actlog\`：`index.html`、`download.php`、`version.json`、`study\software\*`（新建）、`_upload_actlog_files.py`（关键文件清单补登记） | 控制器（站点源目录，非本仓库；R7 既有惯例例外口径） | **已完成**（`study/software/` 落地 + 顶层三件套更新 + 全量上传 120 文件 + 公网回读 PASS） |

> W-47-1 的两个「必须改但原表没写」的文件（`b37/b38/b43` 三个版本测试）已由 A33/B44/B45/B46 历轮登记进门禁白名单（`reports\task51-gate.ps1:617/704/758`），本批不新增白名单条目。

## 3. 裁决（控制器定，worker 照办；偏离须回报理由）

### D-47-a 版本号口径

- 源码版本 = **1.2.12**，构建号 **+9 不变**（`1.2.12+9`）。先例：B45 出包 1.2.10 / 源码 1.2.8 的「版本偏离」已判为缺陷并修复（B46），本批**必须源码版本 = 安装包版本**。
- `tools\build\make_installer.ps1:16` 的 `$Version` 默认值仍是 `1.0.0` —— **写集外，不改**；出包时显式传 `-Version 1.2.12`。

### D-47-b README 改写口径

- **不推翻现有工程事实段落**：模块表、架构表、目录结构、门禁口径、路线图等继续保留（真实且可核）。
- **新增/重写的是「价值主张段」**：放在正文靠前位置，用《用日志帮助精进》的论证骨架（多数人的日志败在第三天 → 三种失败形态 → 同一个动作要不要在第二个地方再录一遍 → 一本账、五条线、一个落点 → 日志的价值不在写、在回看），并给出一张**优势表**（作用 / 价值 / 优势三列视角）。
- **顺手订正已过时的硬数据**（README 是公开面，错数即失信）：
  - 用例数基线表：`+1225 / +204 / +98 / +91` → **+1401 / +355 / +177 / +94**；
  - 「当前唯一可分发包」块：`1.0.0 / 22,909,256 B / sha16 F256E48408059669` → 本批实测的 1.2.12 包真值（文件名含构建时刻、字节数、sha256 由控制器盘上回读后填入）；
  - 「GitHub release 已发布为 v1.0.0」→ 本批**不发布 GitHub Release**（未授权），改为指向站内下载页与 `version.json`；
  - 截图段「v1.0.0 应用的真实渲染画面」→ 改为「早期版本的真实渲染画面」（画面本身仍是 Task 40 那批真渲染，不谎称是 1.2.12）。
- **不得新增宣传性谎言**：不写「提升效率 X%」这类无证据数字；所有优势句必须能落到仓库里真实存在的功能。

### D-47-c 单实例口径

- 现场口径：`actlog.exe` 进程数必须**恒为 1**。当前 1 个（PID 285340，`D:\Program Files\actlog\actlog.exe`）。
- 装机前必须先结束旧实例（安装器 `installer.nsi` 的 `SecMain` 会 `taskkill /IM actlog.exe /F`）；装机后**只启动一个**实例，不得出现第二个。
- 记录点：出包前 / 装机前 / 装机后 / 收口各复核一次进程数。

### D-47-d 站内落点与命名

- 站内源目录 `E:\办公文件\L1网站\actlog\`，远端根 `/var/www/wordpress/actlog`。
- **软件落到用户指定的「学习资料」文件夹下的子文件夹**：`study/software/`（远端 `/actlog/study/software/`）。
  - `study/software/actlog-Setup_1.2.12_x64-setup.exe`（23 MB 安装包）
  - `study/software/version.json`（该子站的版本清单）
  - `study/software/download.php`（**同目录扫描** + 302 + `X-Latest-Version`，与顶层同款逻辑 —— 顶层 `download.php` 只扫同目录，子目录必须自带，否则扫不到）
  - `study/software/index.html`（独立下载页：下载按钮直指最新版）
- 顶层：`index.html` 增加「软件下载」卡片指向 `./study/software/`；顶层 `version.json` 的 `platforms.windows-x86_64.url` 指向 `https://www.aiec.fun/actlog/study/software/actlog-Setup_1.2.12_x64-setup.exe`；顶层 `download.php` 改为**同时扫顶层与 `study/software/`** 两个目录取最高版本（保证顶层旧按钮仍指向最新版）。
- 旧顶层 1.2.5 包：本地与远端均**改名**为 `.superseded-20261203`（R4 不删）。
  - **执行偏差（如实登记）**：远端顶层旧包**未改名**（SFTP 只上传不删改），本地已改名 `.superseded-20261203`；不影响「按钮永远下最新版」（双目录扫描取最高版本）。
- 文件名/目录名一律英文（R9）；密码只从 `E:\办公文件\L1网站\.vscode\sftp.json` 读，**绝不打印、绝不硬编码**。
- 回读验证必须带 cache-busting（`?_=<ts>`），防 CDN 旧缓存假绿。

## 4. 验收判据（硬数字）

| 判据 | 期望 |
|---|---|
| `flutter analyze`（apps\desktop） | 逐字 `No issues found!` |
| desktop 全量 `flutter test` | **+1401**（版本字面量替换不改用例数，基线不变） |
| core_data / core_db / core_domain | **+355 / +177 / +94** |
| 越界比对 | `VIOLATIONS=0` 且 `OUT_OF_SET=0` |
| `release\` 顶层 exe 计数 | **= 1**（旧包先改名归档到 `reports\_release_archive_b47\`） |
| 装机 | `PAYLOAD_MATCH=1`、userdata 哈希前后一致 |
| 进程 | `actlog` 进程数 **= 1**（每个记录点复核） |
| 站内回读 | `study/software/version.json` 版本 = 1.2.12；`study/software/download.php` 302 + `X-Latest-Version: 1.2.12`；顶层 `download.php` 302 + `X-Latest-Version: 1.2.12` |
| GitHub | 远端 `main` sha = 本地 HEAD；commit subject 英文 |

## 5. 勾选清单（**只有控制器能打勾**，R6；没通过的不许打勾）

- [x] 门禁白名单登记 `docs/b47-*` / `docs/handoff-b47-*`
- [x] W-47-1 版本抬升 1.2.11 → 1.2.12（等长替换，6 文件）
- [x] 门禁复跑 PASS（1401 / 355 / 177 / 94，VIOLATIONS=0）
- [x] 出包 1.2.12 + 旧包改名归档（顶层 exe = 1）
- [x] 装机客观验收 PASS（PAYLOAD_MATCH / userdata 哈希不变）
- [x] W-47-2 README 两份重写落盘
- [x] 站点 `study/software/` 落地 + 顶层三件套更新 + 上传
- [x] 公网回读验证 PASS（cache-busting）
- [x] commit + push GitHub（英文 subject）
- [x] 交接文档 `docs\handoff-b47-20261203.md` 落盘 + 接力 prompt 写在回答正文

## 6. 诚实边界（本批不做 / 不承诺）

- **GitHub Release 与 git tag 本批不做**（R3：须当轮明确授权；用户第 3 条只授权 commit + push）。
- **不发布 GitHub Release 资产** ⇒ README 中不出现「GitHub release v1.2.12」这类断言。
- 站内替换已获当轮授权，但**观感项仍由用户肉眼裁决**：控制器只提供客观证据（版本号、SHA-256、字节数、302 指向、整包实拉对拍）。
- Android 端 / `core_sync` / `core_backup` 未开始，README 不许写成已交付。
