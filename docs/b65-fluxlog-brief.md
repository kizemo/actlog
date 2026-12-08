# B65 FluxLog 改名批 · 派工书（真源）

- 批次编号：B65
- 立项日期：2026-12-08
- 上游基线：B63 已收口（commit `e8270fd5374ebaaf5ac76139b5ed23a2f07fae10`，已 push；门禁 PASS desktop 1589 / core_data 363 / core_db 177 / core_domain 94）
- 盘点真源：`reports\b65-fluxlog-inventory.md`（44,341 B / sha16 `03BE4ECAE5E02A5F` / 373 行）
- 本书真源地位：本文件是 B65 的**唯一派工口径**；AGENTS.md §2 铁律 > 本书 > 计划正文 > handoff。

---

## 0. 目标（一句话）

把产品从 actlog / 知行日志 全面改名为 **FluxLog**，把图标换成用户提供的 `fLog` 素材（深色背景用浅色标、浅色背景用深色标），把 GitHub 仓库与站内目录一并改名并让**旧路径自动跳转到新路径**，最后把本地项目目录从 `practilog` 改名为 `fluxlog`。

## 1. 用户当轮指令（逐字口径，不可自行缩减）

1. 修改项目名称为 FluxLog，App 也同样修改为 FluxLog，软件中所有涉及 actlog 的都要改为 FluxLog；同步修改 GitHub 中所有相关名称，**包括仓库名称**。
2. 软件图标修改为 `fLog_浅.png`（深色背景）与 `fLog_深色.png`（浅色背景），适配不同使用环境；Windows 托盘与任务栏图标、软件左上角图标、安卓端图标都要对应修改。
3. 项目所在目录从 `practilog` 改为 `fluxlog`；撰写 handoff 与一句话 prompt，新会话在 MiniMax Code 新开项目指向新目录时能顺利交接。
4. （2026-12-08 补充）修改项目名称时，也要修改**网站 aiec.fun 项目上传目录的名称**、**自动更新要检查的文件路径**；指向旧路径的要支持**自动跳转新路径**。

### 1.1 GitHub 仓库改名授权状态

「同步修改 GitHub 中所有相关名称，包括仓库名称」＝**用户已显式授权** `kizemo/actlog` → `kizemo/fluxlog`（含 remote URL、仓库描述/展示名等 GitHub 侧名称）。站内 aiec.fun 同批改名发布同样由第 4 条补充指令授权（含公开上传）。**worker 不得执行任何 git 写操作或 GitHub 侧写操作**（R8：git 写由控制器执行），站点的公开上传按本书 §6 执行并留下证据。

## 2. 四项裁决与当前采用口径

四问问卷已于 2026-12-08 发出（Q1 安卓 applicationId / Q2 中文显示名 / Q3 fLog 素材入库 / Q4 站点范围）。**在用户回答案前按下列默认推进**（每一项都标注了「若用户改判，只需改哪一处」，回滚成本低）：

| # | 议题 | 本批采用 | 若用户改判的最小改动面 |
|---|---|---|---|
| Q1 | 安卓 applicationId / namespace | `com.practilog.actlog` → **`com.fluxlog.app`**（applicationId 与 namespace 同步改，Kotlin 目录一并搬迁） | 改 `apps\desktop\android\app\build.gradle.kts` 两处 + Kotlin 目录名 + 重打 APK。**后果**：手机上的旧测试安装无法覆盖升级，须卸载重装；旧应用数据留在旧应用内不丢。安卓仅取证/测试通道，无正式用户数据 |
| Q2 | 中文显示名「知行日志」 | **统一为 FluxLog**（中英文界面都显示 FluxLog） | 改 l10n 中文字符串 |
| Q3 | fLog 源素材入库 | **4 件全部入库**，按 R9 改 ASCII 名：`fLog_浅.png`→`fLog_light.png`、`fLog_深色.png`→`fLog_dark.png`；`fLog.png` / `fLog.psd` 名本身已是 ASCII，原名保留（**改名不删除**，R4） | 若是「只入两张 PNG」，从提交清单里去掉 PSD 与 fLog.png 即可 |
| Q4 | 站点范围 | **同批改名 + 重新发布**（第 4 条补充指令已授权） | 若改为不动站点，站点侧全部回退（不删除，只改名归档） |

## 3. 写集纪律（R1 / R4 / R6 / R8 / R9）

- **控制器写集**：`AGENTS.md`、`docs\`、`reports\`（含门禁装置）、`tools\` 装置脚本、git 写。
- **worker 写集**：`apps\`、`packages\`、`tools\build\` 打包脚本、`tools\verify\` 中与本批命名直接相关的探针、`reports\b65-*` 新建证据文件、`docs\b65-*` 报告（仅本批新建文件）。**不得改** `AGENTS.md`、既有 `docs\b63-*` / `docs\handoff-b63-*`、`reports\task51-gate\` 既有文件、`reports\b63-android\` 既有文件。
- **零 git 写**：commit / push / tag / gh api 全部由控制器执行。
- **不删文件**（R4）：旧目录、旧安装包、旧素材一律 `Move-Item` 改名归档。
- **文件名纯 ASCII**（R9）：正文中文不限；新文件名不得含中文/非 ASCII。
- **复选框只控制器打**（R6）：`docs\b63-plan.md` 等既有台账的复选框 worker 不得勾。
- **证据纪律**：所有数字（字节数 / sha256 / 行数 / 命中数）**当场盘上回读**再写进报告；落盘后再独立回读复核一次；「不存在」结论必须直读确认；静态计数不能替代实跑。
- **代码风格**：Dart 一律 LF / 无 BOM / 无 `print(`；`.ps1` 纯 ASCII + CRLF + 无 BOM；Python 纯 ASCII + LF + 无 BOM（中文用 `\u` 转义），执行用 `python -B`。
- **环境**：`flutter = F:\soft\flutter\flutter\bin\flutter.bat`；镜像须在**进程内**设置 `$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'` 与 `$env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'`；`adb = C:\Tools\android\platform-tools\adb.exe`。

## 4. 改名口径表（唯一真源，禁止各写各的）

| 对象 | 旧 | 新 |
|---|---|---|
| 产品展示名 | 知行日志 / actlog / PractiLog | **FluxLog** |
| GitHub 仓库 | kizemo/actlog | **kizemo/fluxlog** |
| 仓库内 workspace 名 | `actlog_workspace`（pubspec） | `fluxlog_workspace` |
| Flutter 包名（pubspec `name:`） | `actlog` | `fluxlog` |
| 桌面可执行文件 | `actlog.exe` | `fluxlog.exe` |
| 装机落点 | `D:\Program Files\actlog` | `D:\Program Files\fluxlog` |
| 仓内安装包 scheme | `actlog-Setup-{v}_{stamp}.exe` | `fluxlog-Setup-{v}_{stamp}.exe` |
| 站内安装包 scheme | `actlog-Setup_{v}_x64-setup.exe` | `fluxlog-Setup_{v}_x64-setup.exe` |
| 站内目录（远端） | `/var/www/wordpress/actlog` | `/var/www/wordpress/fluxlog` |
| 站内 URL 前缀 | `https://www.aiec.fun/actlog/` | `https://www.aiec.fun/fluxlog/` |
| 站内版本清单 | `/actlog/version.json` | `/fluxlog/version.json`（**旧路径须能自动跳转**，见 §5.3） |
| 站内资料库 | `/actlog/study/` | `/fluxlog/study/` |
| Android applicationId / namespace | `com.practilog.actlog` | `com.fluxlog.app` |
| Windows AUMID | `com.actlog.actlog` | `com.fluxlog.app` |
| 数据目录链 | `actlog` → `practilog` | `actlog` → `practilog` → **`fluxlog`**（第三代，见 §5.2） |
| 仓库 URL（软件内常量） | `https://github.com/kizemo/actlog` | `https://github.com/kizemo/fluxlog` |
| 版本号 | 1.2.15 | **不抬**（本批只改名；装机文件版本号保持 `1.2.15+12` 或重新构建后的等价 build 号，禁止借改名抬版本） |

**版本不抬**：改名会触发全量重编，但版本号仍为 1.2.15；`release\` 顶层唯一可分发包在新包产出前**保持原包不动**（R3：新包未落盘前旧包仍是唯一可分发包）。

## 5. 逐项工作项（worker 必须全部落地并留下证据）

### 5.1 产品内改名（apps / packages）

1. **显示名与文案**：l10n 中文/英文的「知行日志」「actlog」品牌串 → FluxLog；`about_page.dart`、`nav_rail.dart`、`goals.dart` 等页面内的旧名串；窗口标题（`kAppTitle`）后缀；托盘菜单项。
2. **常量与仓库 URL**：`app_version.dart` 的 `kAppRepositoryUrl` → `https://github.com/kizemo/fluxlog`；`providers.dart` 的 `kLatestReleaseUrl` → `https://api.github.com/repos/kizemo/fluxlog/releases/latest`。
3. **可执行名 / 安装落点 / AUMID**：`BINARY_NAME`、`Runner.rc`、`main.cpp` 的 AUMID、卸载/安装脚本里的 `actlog.exe` 与 `D:\Program Files\actlog`。
4. **Android 身份**：applicationId + namespace → `com.fluxlog.app`；Kotlin 源目录随之搬迁（`app/src/main/kotlin/com/practilog/actlog/` → `.../com/fluxlog/app/`）；`AndroidManifest.xml` 内相关包名；**`connection.g.dart`（drift 生成，212 处）禁手改**——靠改源码 + 重新生成解决。
5. **数据目录三代迁移（风险 A，R4）**：`app_paths.dart`（盘点 22 处 / 15 文件，须盘上复核）改为**三代只读搬迁层**：优先使用 `fluxlog` 新目录；若不存在而存在旧目录 `practilog`（或更早 `actlog`），则**只读复制/软链**到新目录并**保留旧库原文件不删不移**；任一环节失败须给出可读提示而不是静默丢数据。禁止 move/delete 旧库。
6. **文案/测试同步**：既有测试里的旧名字面量按新口径改（版本测试除外，版本不抬）。

### 5.2 图标（用户第 2 条，四个落点全覆盖）

素材（仓库根目录，**改名不删除**）：`fLog_浅.png`→`fLog_light.png`（**深色背景用**）、`fLog_深色.png`→`fLog_dark.png`（**浅色背景用**）、`fLog.png`、`fLog.psd`。

素材实测前置事实：两 PNG 为 **RGB 无 alpha**（背景被烤进像素）、字标 961×541（宽高比 1.78，与现行母版 3.04 不兼容）；现行 `tools\build\make_aag_icon.py` **不产 Android mipmap**。因此本批必须**新增一条图标管线**：

1. **去底 + 转 RGBA**：把浅/深两张 PNG 的背景抠成透明，输出带 alpha 的母版（落地为 `tools\build\icons\` 下的 ASCII 名产物）。
2. **Windows 产物**：浅/深两套 `.ico`（多尺寸：16/24/32/48/64/128/256），分别供**深色主题**与**浅色主题**使用；打包脚本按当前主题挑选对应 `.ico` 写入安装包（任务栏图标 = 可执行文件图标 = 同一 `.ico`）。
3. **运行时托盘图标**：托盘图标随主题切换选浅/深变体（`desktop_shell.dart` 托盘构造处，盘点触点 :31/:324）。
4. **左上角 brand_mark**：`app_top_bar` 已有 dual-state 机制，直接接新素材做主题感知切换（浅色主题用深色标，深色主题用浅色标）。
5. **Android 产物**：新增**五密度 mipmap**（mdpi/hdpi/xhdpi/xxhdpi/xxxhdpi），并同时产自适应图标前景（`mipmap-anydpi-v26` foreground/background）——这一步是现行管线缺失项。
6. **判据**：产出文件清单 + 尺寸/格式/alpha 通道实测（PNG 必须含 alpha、像素存在透明度分布），并**实跑**确认托盘/任务栏/左上角/安卓四落点均引用到新资产（引用路径 grep + 运行期图标源断言，静态计数不足以判绿）。

### 5.3 站内改名 + 旧路径自动跳转（用户第 4 条，风险 C）

站点本地源目录：`E:\办公文件\L1网站\actlog` → **改名为** `E:\办公文件\L1网站\fluxlog`（跨项目目录，R7 边界，本批已获用户当轮授权）。

远端：`/var/www/wordpress/actlog` → `/var/www/wordpress/fluxlog`。服务器凭证在 `E:\办公文件\L1网站\.vscode\sftp.json`（密码**只读不打印不落盘**），SFTP 上传走 paramiko（`ssh_exec.py` 同款写法）。**注意**：本机 `~/.ssh` 无私钥，服务端只收密码 ⇒ 不能用 scp。

必须处理的文件（本地源目录内，路径以改名为准）：

- `_upload_actlog_files.py` → 改名 `_upload_fluxlog_files.py`；`LOCAL_BASE` → `...L1网站\fluxlog`；`REMOTE_BASE` → `/var/www/wordpress/fluxlog`；`INSTALLER_PREFIX` → `fluxlog-Setup_`；`INSTALLER_SUFFIX` 保持 `_x64-setup.exe`；`CRITICAL_FILES` / `SITE_FILES` 清单随目录结构同步；脚本内所有 `aiec.fun/actlog/` 文案 → `aiec.fun/fluxlog/`。
- `download.php`（顶层）＋ `study\software\download.php`：`INSTALLER_PATTERN` → `fluxlog-Setup_...`；**保留**「扫目录取最高版本 302 跳转」逻辑；两处扫描目录范围保持原语义（顶层扫顶层+子目录，子目录版只扫本目录）。
- `version.json`（顶层 + `study\software\`）：`release_url`、`platforms.windows-x86_64.url`、`notes` 里的 `/actlog/study/` 路径 → fluxlog 新路径；`version` 保持 `1.2.15`；`sha256`/`bytes` 与实际上传的新包逐字一致。
- `index.html`（顶层 + `study\software\` + `study\index.html` + `study\manifest.json` 等资料库入口）：站内链接 `/actlog/...` → `/fluxlog/...`。
- `study\` 资料库整体随目录改名迁移（学习资料、诗词文学、语言等目录不动内容，只改宿主路径）。

**旧路径自动跳转（硬要求）**——按优先级实现，逐级降级并在报告中记录实际落地层级：

1. **首选（最干净）**：nginx 层 `location /actlog/ { return 301 /fluxlog$request_uri; }`（等价 rewrite）。改 `www.aiec.fun` 的 server 块并 `nginx -t` 通过后 reload。落地前先备份原配置（`cp` 出 `.bak-20261208`，**不删**）。若服务器无免密 sudo 权限 ⇒ 降级到第 2 层。
2. **降级 1（无 root 权限时）**：在旧路径 `/actlog/` 保留一个**桩目录**：`index.html` 用 meta refresh + JS 指向 `/fluxlog/`；`download.php` 用 PHP `header('Location: /fluxlog/download.php', true, 302)` 跳转；`version.json` 保留一份**内容指向新路径**的清单（`release_url` 与 `platforms.*.url` 全部指向 `/fluxlog/...`，使任何按旧路径取清单的客户端自动拿到新地址）。此层保证「旧路径取到的东西自动指向新路径」。
3. **降级 2**：以上都不可用时（服务器不可写），如实记录「旧路径跳转未落地 + 原因 + 手工待办」，**不得谎报完成**。

另外，**软件自身的更新检查**：`providers.dart` 的检查走 GitHub Releases API。GitHub 仓库改名后，旧的 API 路径 `api.github.com/repos/kizemo/actlog/releases/latest` 由 GitHub 侧 **301 自动跳到新仓库名**（dart:io HttpClient 默认跟随重定向）⇒ 这条「旧路径自动跳转」在 GitHub 侧天然成立；软件内常量直接改成新路径即可，但**必须实跑验证**更新检查仍返回 `upToDate`/`newer`（不是 networkError），并确认旧 API 路径确实 301 → 新路径。

### 5.4 装置与门禁同批订正（否则门禁必红）

- `tools\build\make_installer.ps1`（:75 包名 scheme）、`tools\build\installer.nsi`（:49/:59-65 身份宏、:77-81 LEGACY PractiLog 升级链）、`tools\build\make_sfx.ps1`（:31 命名、:12-15 硬编码 `practilog` 绝对路径）**全部改名**（保留 LEGACY 升级链功能：旧 `actlog` 安装可被新包识别升级）。
- 门禁装置 `reports\task51-gate\`：:18 `$root`、:767、:1144-1163、:1181 `ExpectDbFile 'actlog.db'` 等旧名触点**同批订正**；`SITE_VERSION_CHECK` 的站内路径改 `/fluxlog/version.json`；R3 真源行文本与新包名同步。**修装置不得放松任何阈值**。
- `reports\b57-android-gate`（:40/:41/:58）、`reports\b53-site-version-check`（:41/:42/:121）的旧名触点同批订正。
- 硬编码绝对路径的**活体装置**须同批订正（AGENTS.md:201、relay.json:4、`docs\relay` 指针、`tools\verify` 20 行/14 文件）；**历史证据文档不改写**。
- `AGENTS.md` RELAY-PORT 托管块**禁触**（现 L634–670）；正文不得复制 BEGIN/END 标记字面量（B18 截断坑）。
- `AGENTS.md` §7 分发禁令真源行（R3）：**控制器**在收口时按新包名与新 sha 改写该行（新包落盘后才写）。

### 5.5 绝对路径活体清单（改名后必须还能跑）

`F:\soft\00selfmade\practilog\...` 的硬编码出现在：`tools\build\make_sfx.ps1:12-15`、`AGENTS.md:201`、`docs\relay\*`、`tools\verify\*`（20 行 / 14 文件）、`reports\*` 装置、`.superpowers\sdd\2026-11-07-b1-flutter-implementation\*`（relay.json:4 等）。**目录改名是本批最后一个工具动作**（控制器执行），因此 worker 阶段把这些路径改为**相对仓库根或环境变量**的形式，避免改名后装置失效。

## 6. 控制器收口动作（在 worker 交付之后，顺序固定）

1. 独立回读 worker 报告与全部证据文件（盘上字节/sha/行数），核对报告里的每个数字。
2. 跑门禁（`reports\task51-gate\`，**跑前必须 `Rename-Item` 挪走 `apps\desktop\build\test_cache\build`，不删**；**门禁与 flutter build 严禁并行**）；desktop 期望数按**改名前后实测**精确传入（当前基线 1589）。
3. 出新安装包（`tools\build\make_installer.ps1`）→ 新包名 `fluxlog-Setup-1.2.15_{stamp}.exe`；旧包按 R4 改名归档到 `reports\_release_archive_b65\`，**`release\` 顶层保持恰好 1 个 exe 且只有它可分发**。
4. 出安卓 APK（`flutter build apk --release --target-platform android-arm64 --split-per-abi`），**取证包不进 `release\`、不上传、不抬版本**。
5. 设备正控/负控（沿用 W5 装置，`reports\b63-android\b63_device_accept_w5.py` 同款结构）——**模拟器结果不外推真机**；真机装机确认由用户手机侧人工放行华为纯净模式（W4 先例 9/9 通过）。
6. **站内改名发布**：本地源目录改名 → 改脚本/清单 → SFTP 上传新目录 → 落地旧路径跳转（§5.3 三级降级）→ **公网回读验证**（版本清单 JSON 逐字、下载直链 302 目标、**公网整包 sha256 与本地包对拍**、旧路径跳转实测带 cache-busting 参数）→ 证据落 `reports\b65-site\`。
7. **GitHub 仓库改名**：`gh repo rename fluxlog --repo kizemo/actlog --yes`（或等价 API）→ 改本地 remote URL → `git remote -v` 回读 → 记录旧名是否自动 301 到新名。
8. **git 收口**：commit（写集显式路径，禁 `git add .` 连带 fLog* 之外的东西）+ push（R8 已获授权）；提交后 `porcelain` 应只剩明确的未跟踪项；`rev-list --left-right --count origin/main...HEAD` = 0/0。
9. **台账**：`AGENTS.md` §7 分发禁令真源行改写、§7 收口 bullet 追加（B62 先例：只追加新收口 bullet，勿回写历史 bullet）、`docs\b63-plan.md` 如需追加 B65 行（**复选框只控制器打**）、活体 progress 追加一条（`progress.md` 末行非空行起头，0 基 2137 行处 ㉗ → 本批 ㉘/㉙）。
10. **目录改名（最后一个工具动作）**：`Rename-Item F:\soft\00selfmade\practilog → F:\soft\00selfmade\fluxlog`。改名**前**必须：① 新 handoff 与一句话 prompt **按新路径**写好并 commit/push；② 所有活体装置的绝对路径已改为相对/环境变量；③ 确认无进程持有句柄。
11. 收口后写 `docs\handoff-b65-*.md`（**自包含全文**：背景/目标/裁决链/逐项进度/已验证·推断·未验证/工具坑/下阶段/全路径指针），并在**最终回答正文**给一句话接力 prompt（只给全路径指针，不复述 handoff 内容；prompt 不另落文件）。

## 7. 风险登记（须在报告中逐条给结论）

- **风险 A｜数据迁移**：`app_paths.dart` 22 处 / 15 文件；`actlog.db` / `practilog.db` 两代链 + `ACTLOG_DATA_DIR`；第三代替换层必须是**只读搬迁**（复制不删移），任何失败都要有可读提示。
- **风险 B｜安卓身份**：改 applicationId = 新 app，旧测试安装不能覆盖升级、旧数据不可跨 app 迁移（无 root）；安卓仅取证/测试通道 ⇒ 后果有限但属用户数据类（已在 §2 记录默认口径与回滚面）。
- **风险 C｜安装包 + 站点**：两套包名 scheme 须同步改；站内文件/version.json 重做 + 旧路径跳转；站点源在**仓外**目录 ⇒ R7 边界，已获当轮授权。
- **风险 D｜门禁耦合**：门禁 `SITE_VERSION_CHECK` 与 R3 文本锚定旧包名；`task51-gate:1181` `ExpectDbFile 'actlog.db'` 同为触点；不同批改 ⇒ 门禁必红。
- **风险 E｜图标管线**：素材 RGB 无 alpha + 宽高比 1.78 ⇒ 现有 `make_aag_icon.py` 不产 mipmap，必须新增去底/RGBA/五密度 resize；左上角 brand_mark 受宽高比影响（`app_top_bar` 已有 dual-state 机制可用）。
- **风险 F｜额度墙**：Token Plan 2056 曾撞墙；worker 继承主会话模型（**省略 model 参数**）以避开显式覆盖；若再撞 ⇒ 停下向用户报告（升级套餐 / 购积分），不得自行降级。
- **风险 G｜目录改名**：本会话 bash 每次在旧 workspace 起步，改名后可能无法再启动；改名必须是最后动作，改名前 handoff/prompt 已按新路径写好并 push。
- **风险 H｜WMI 脱管**：长任务一律 `run_in_background`，禁用 WMI 脱管。

## 8. 交付物（worker）

1. `docs\b65-fluxlog-report.md`（新写，自包含全文：改动清单 / 每项盘上回读证据 / 未做与未验证 / 风险结论）。
2. `reports\b65-*` 下的证据文件（图标管线产物清单与 alpha 实测、l10n/文案命中计数、数据目录三代迁移用例与负控、安装包/图标/改名各触点的引用断言、站内改名前后对照）。
3. 明确的**写集清单**（改了哪些文件，逐个路径）与**未完成清单**。
4. 不得有：git 写、`AGENTS.md` 改动、既有 b63 文档改动、既有门禁文件改动（除 §5.4 明示的装置订正项）、任何删除操作。

## 9. 验收判据（控制器收口时逐条判定）

1. 全仓 `actlog` / `知行日志` 命中只剩**允许清单**内的项（历史证据文档、LEGACY 升级链、迁移层读旧目录常量等），每一条都要有理由说明；`grep` 数字盘上回读。
2. 四包 `flutter analyze` 输出逐字 `No issues found!`；`flutter test` 全绿；门禁 `GATE_VERDICT=PASS / GATE_FAILURES=0 / VIOLATIONS=0 / OUT_OF_SET=0 / PS1_ASCII_VIOLATIONS=0`，desktop 测试数**精确等于**当轮实测值。
3. 图标四落点实测引用到新资产；PNG 含 alpha 通道有实测证据；安卓 mipmap 五密度齐全。
4. 新安装包产出且 `release\` 顶层恰好 1 个 exe；旧包改名归档未删除。
5. APK 产出；设备正控全绿、负控结构性红。
6. 站内：新目录发布成功；版本清单与新包 sha/bytes 逐字一致；旧路径（`/actlog/version.json`、`/actlog/download.php`、`/actlog/` 首页）**实测能自动指向新路径**；公网整包 sha256 与本地包对拍一致。
7. GitHub 仓库已改名 `kizemo/fluxlog`；旧仓库路径 301 到新路径；本地 remote URL 已更新并 push；`rev-list` = 0/0。
8. 台账三件（AGENTS.md §7 真源行 + 收口 bullet、progress 追加、plan/日志）已落盘并独立回读；`AGENTS.md` RELAY-PORT 托管块逐字未动。
9. 目录改名完成；新 handoff 已按**新路径**写好；一句话接力 prompt 已落在最终回答正文。

## 10. 工具坑（B65 追加，写入 AGENTS.md §5 的候选）

1. **app-state 硬门禁**：任何 bash 命令把 MiniMax Code 自有状态路径（会话快照 JSONL / 数据库 / 凭据 / 后台任务记录）与**文件写调用**放在同一条命令里，一律被拒（其错误文本建议的「单条 plain Copy-Item 拷出」通道**自身也被同一错误拒绝**）⇒ 快照提取路线彻底封死，不要重试；改走「按规格重写脚本」路线。
2. **Bash 硬门禁自我矛盾以实测为准**：错误文本说「Reading is fine」，但同一命令里只要出现写调用就整条拒绝。
3. **pwsh here-string 范式**：`$py = @'…python…'@; python -B -c $py; if ($LASTEXITCODE -ne 0) { throw }` —— 中文字面量、raw 路径串、`.format` 注入均实证可用。
4. **门禁与 flutter build 严禁并行**（曾致 COUNT=1109）。
5. **`git push` 两条路都要试**：default 路由失败（unexpected eof ⇒ 代理断）→ 兜底 `git -c http.proxy= -c https.proxy= push`（Recv failure ⇒ 直连断）；**不得改用户全局 git config**。
6. **单轮工具调用预算**：hook 会按轮统计；超 20 次必须停止试探、改为一次取齐（窄 grep / 一次 dump）。
7. **不得据静态计数判绿**：判据须好/坏样本各跑一次（好绿坏红才算有鉴别力）。
8. **站点凭据只读不打印**：`E:\办公文件\L1网站\.vscode\sftp.json` 的密码只在脚本内使用，禁打印/禁落盘/禁进证据文件。
9. **服务器只收密码、无私钥** ⇒ 必须 paramiko SFTP，不能用 scp；改 nginx 需 sudo，`nginx -t` 通过才 reload，改前备份 `.bak-20261208`。
10. **Cloudflare 缓存**：公网回读必须带 cache-busting query（如 `?_=ts`），否则会读到旧缓存。
