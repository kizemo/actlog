# B36 计划 · 学习页正文内联（用户调整点 1）

> 状态：进行中。真源 = 本文件 + `AGENTS.md`。控制器只写 `docs\**` / `reports\**` / `AGENTS.md` / `release\**`（R1）；实现一律派 worker（R8：显式 model `custom_provider:provider-aa5659/deepseek-v4.1-flash-1017` + effort，只接受 high/max，本批主棒用 max）。
> 派工书（§4）是唯一实现契约，比本计划正文优先；worker 不得自行扩大范围。

## 1. 背景与用户规格

- B35 已全链收口：台账 `docs\handoff-ledger-b9-w4.md` §11.53 + 补遗（推送回执）；远端 main = `14d29809f1ad24692d969705eee18c53ab23538b`；本地 HEAD = `ac2baa4`（内容已全量在远端，`origin/main` 引用陈旧待 git 通道恢复对齐）；唯一可分发 = `release\actlog-Setup-1.2.0_20261130-115526.exe`（22,989,349 B / sha16 `00AF151EFFEF9B4E`）。
- 站点下载件替换被用户**暂缓**（「需要调整界面后再谈」）。调整清单由用户亲自列出，不代拟。
- **调整点 1**（2026-11-30 13:41 用户原话）：「在学习界面中，应当直接显示启动的该节正文内容，不仅仅显示标题。可以在这个界面中，完成学习。」
- 后续调整点若在 W1 运行期间到达：门禁/出包前纳入同批（写集重叠 ⇒ task_append 并入同一 worker；不重叠 ⇒ 串行第二棒）。本计划只覆盖调整点 1。

## 2. 盘上勘察结论（控制器只读实测）

1. **正文不在库里**：`LearningMaterial`（`packages\core_db\lib\src\tables.dart:1426-1479`）字段 = id/categoryId/title/source?/summary?/totalMinutes/archived/sortOrder/createdAt/updatedAt/favorite/sourceUrl?/downloadedPath?/downloadedAt?，**无正文列**；`LearningSection`（`:1486-1521`）= id/materialId/title/minutes/sortOrder/createdAt/updatedAt，**无正文列**。
2. **正文真源 = Markdown 讲义文件**。种子资料「100小词走天下」（`packages\core_db\lib\src\learning_seed.dart`）：`source` 列 = 本机讲义路径 `G:/study/100小词走天下·学习文档.md`（96,453 B / 2759 行 / 50 条 `## Day N｜…` 二级标题，OCR 清理文本，前 90 行无图片语法）；`source_url` = `https://www.aiec.fun/actlog/study/语言/100小词走天下·学习文档.md`。**种子 INSERT 不写 downloaded_path**（列清单实测，:188-203）⇒ 新库该列为 NULL，除非用户走过下载。
3. **站点讲义可达**：控制器本轮 HEAD 实测上述 source_url（percent-encode 后）= **HTTP 200** ⇒ 自动下载兜底可行。
4. **下载设施现成**：`learning_download_service.dart`（apps\desktop，202 行；`downloadLearningMaterial({required material, required categoryName, required root, required repository, HttpClient? client}) → Future<String>`，:122 起；目标 `<下载根>/<分类名>/<文件名>`，`.part`→rename，失败抛 `LearningDownloadException` 不写库，成功 `repository.markDownloaded`）。可注入 provider：`learningDownloadRootProvider` / `learningHttpClientProvider` / `learningFileOpenerProvider`。
5. **页面结构**：`apps\desktop\lib\src\pages\learning_page.dart`（168 行）是壳内内容体、不自建 Scaffold，**滚动由 LedgerPaper 承担**；`apps\desktop\lib\src\widgets\learning\learning_study_view.dart`（523 行）现仅渲染：进度头（资料标题+进度文字+逐片条+悬停目录按钮+TOC 弹层）、`_StudySectionCard`（第 N 节+标题+时长+`learning-study-mark-done` 按钮/已学文字）、prev/next Row。`_currentIndex` = 显式节→第一个未完成→最后一节；`plan==null` 时无标记按钮、显示 `learningStudyNoPlan`。
6. **片标题形态**：v7 片 id `<原id>#<i>`、标题尾部带全角后缀 `（i/N）`（如 `Day 1｜小词 break（1/2）`）。Day 30 标题 `Day 30｜（无课件图片）` 自带全角括号但**不是**片后缀。
7. **无 markdown 渲染依赖**：`apps\desktop\pubspec.yaml` grep `markdown|cached_network|http:|url_launcher` = 0 命中（下载走 dart:io HttpClient）⇒ 不引新依赖，自研最小子集渲染。
8. **版本常量**：`apps\desktop\lib\src\app_version.dart:9` `kAppVersion = '1.2.0'`，:15 `kAppVersionFull`，另有 `kAppBuildNumber`（worker 盘上回读现值）。

## 3. 裁决（控制器定稿，worker 不得偏离）

- **D-36-a 不改 schema**：无 v8 迁移、不加表不加列；正文不落库，运行时从文件读取。`packages\**` 零改动。
- **D-36-b 取文优先级**（单一「取文档」函数，逐层兜底，全部失败 ⇒ 诚实提示态，绝不显示假正文）：
  1. `downloadedPath` 非空且文件存在 ⇒ 直接读；
  2. `source` 是**绝对路径**且以 `.md` 结尾（忽略大小写）且文件存在 ⇒ 直接读（种子资料在本机离线可显示）；
  3. `sourceUrl` 非空 ⇒ 复用 `downloadLearningMaterial` 自动下载（root/categoryName/repository 一律复用管理标签既有下载调用点的 provider 接线，**不得新造下载通道**），成功后读；
  4. 皆无/失败 ⇒ 提示态 + 重试按钮。文件丢失、下载失败、无匹配块分别给对应文案。
- **D-36-c 片→正文映射**：片标题用正则 `RegExp(r'（\d+/\d+）$')` 剥尾部片后缀（全角括号），与源文件 `## ` 标题文本（去 `## ` 前缀、trim 后）**逐字精确匹配**，取该标题到下一个同级/更高级标题之间的块。**同一 Day 的两片显示同一段正文**（15 分钟是时间片，不切正文）。匹配不到 ⇒ 提示态。禁止模糊匹配。注意 Day 30 的 `（无课件图片）` 不匹配该正则、不得误剥。
- **D-36-d 渲染**：纯 Dart+Flutter 自研最小 markdown 子集：段落、`- ` 无序列表、`1.`/`1）` 有序列表、`> ` 引用块、`#`/`##`/`###` 标题、行内加粗/行内代码。图片语法若出现：相对 URL 按 sourceUrl 解析 + `Image.network`（失败占位）；链接复用既有外部打开通道，无可用通道则渲染为可见文本，不做死按钮。**不做应用内音频播放器**。不新增任何 pub 依赖。
- **D-36-e 布局**：进度头 → 节卡（第 N 节+标题+时长，**标记按钮移出节卡**）→ 正文块（内联渲染，随 LedgerPaper 外层滚动，**不新增内层滚动**）→ 「标记本节已学」按钮（移到正文下方，**保留 key `learning-study-mark-done`**）→ prev/next。悬停目录、逐片进度条、TOC 弹层全部保留。取文期间正文区显示加载态，不阻塞头部/导航。**不自动前进**（用户未裁决，保持 B35 现状）。`plan==null` 时正文照常显示、标记按钮仍按 B35 语义不出现。
- **D-36-f 版本抬升 1.2.1**：`app_version.dart` `kAppVersion='1.2.1'`、`kAppBuildNumber` = 盘上现值 +1；`pubspec.yaml` `version: 1.2.1+<新build号>`。既有断言 `1.2.0` 的测试同步更新（grep 定位，逐个列入报告）。
- **D-36-g l10n**：新键只增不减，zh/en 双语，登记进 `apps\desktop\lib\src\l10n\parts\learning.dart`（W3 先例），命名沿用 `learningStudy*` 前缀。语义至少覆盖：加载中/自动下载中、无正文来源、文件丢失、下载失败、无匹配节、该节无文字正文、重试。对外文本英文（R9）；l10n 纯 Dart 无 arb。
- **D-36-h 写集仅 apps/desktop**（§4 白名单）⇒ core 三包测试数不变：core_data 258 / core_db 144 / core_domain 91；desktop 基线 1268。

## 4. W1 派工契约（单 worker，effort=max）

**写集白名单（越界即违约）**：
1. `apps\desktop\lib\src\widgets\learning\learning_study_view.dart`（改）
2. `apps\desktop\lib\src\widgets\learning\learning_study_body.dart`（新：取文+解析+渲染；如需拆分允许 `learning_study_body_*.dart` 同目录新文件）
3. `learningDownloadRootProvider` 所在既有 provider 文件（grep 定位；仅当需要为正文取文新增 provider 时改动，不得新建 provider 文件）
4. `apps\desktop\lib\src\l10n\parts\learning.dart`（只增键）
5. `apps\desktop\lib\src\app_version.dart`（版本）
6. `apps\desktop\pubspec.yaml`（版本）
7. `apps\desktop\test\**`（新 b36 用例文件 + 必要的既有断言更新）
8. `reports\b36-w1-report.md`（worker 自己的回报文件，新建）

**禁止**：`packages\**`、schema 变更、新 pub 依赖、`docs\**`（本回报除外）、`AGENTS.md`、`release\**`、git 写操作（commit/push/add）、`print(`、arb 文件、跑 `reports\task51-gate.ps1`（控制器职责）、与任何其它 dart/flutter 测试并发。

**执行纪律（R2/R9）**：镜像进程内设置 `$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'`；flutter = `F:\soft\flutter\flutter\bin\flutter.bat`；全量测试前先 `Move-Item` 挪走 `apps\desktop\build\test_cache\build`（**不删**）；`flutter test --concurrency 4`；Dart 源 LF/无 BOM。

**验收判据（全部盘上可回读）**：
1. 四包 `flutter analyze` 逐字 `No issues found!`。
2. desktop 全量测试 = **1268 + N**（N = 本轮新增用例数，精确等值；报告写明 N 与逐文件用例清单）；既有断言更新逐个列明。
3. 新用例必须覆盖（判据要有鉴别力，坏样本自证）：
   - 片后缀剥离：`（1/2）` 剥掉；Day 30 `（无课件图片）` 不误剥；
   - 同 Day 两片映射到同一正文块；无匹配 ⇒ 提示态；
   - 取文优先级四层：downloadedPath 命中 / source 绝对 .md 命中 / 注入 fake client 自动下载 / 全失败提示态；下载失败、文件丢失各自提示态；
   - markdown 子集解析：段落/无序/有序/引用/标题/行内；坏样本（错误层级标题不得被当作节边界）；
   - widget：正文渲染在节卡下方、`learning-study-mark-done` 在正文下方且 key 不变、prev/next 与进度头保留、加载态存在。
4. 版本号盘上回读 = 1.2.1+<新build号>，pubspec 与 app_version 一致。
5. 回报 `reports\b36-w1-report.md`：改动/新建文件清单+行数、N 与用例清单、analyze/test 原始输出尾段、版本回读、新 l10n 键清单、既有断言更新清单。最终消息只留指针+结论。

## 5. 控制器后续（W1 收工后，复选框只控制器打，R6）

- [x] W1 收工复核：写集对拍（git status 白名单外零改动）+ 报告盘上回读
- [x] 全量门禁：`reports\task51-gate.ps1 -ExpectDesktopTests <1268+N>`，只认 `reports\task51-gate\summary.txt` 的 `GATE_VERDICT=PASS`
- [x] 出包 1.2.1（`tools\build\make_installer.ps1` 显式 `-Version`）+ 装机验收 + 真机取证（正文可见：真实学习页帧像素 + DB 双证；抓屏走 Default 桌面、PrintWindow）
- [x] 台账 §11.54 + AGENTS §7 补登（数字一律盘上回读）
- [x] commit/push（gh api Git Data API 通道，blob 用 LF 规范化内容；docs 回执第二笔）
- [ ] 用户观感 ⇒ 站点替换裁决（仍暂缓，须当轮明确授权）

## 6. 调整点登记（用户亲列，到一条记一条）

1. 学习页直接显示当前节正文、能在该界面完成学习 —— **已派工 W1**（2026-11-30，effort=max，task `bg_b39037a8-4867-4c19-ae79-d1d415929474` / session `mvs_465d5b79b08343f68de24f1952ab3810`）。**W1 已收工**（succeeded，14:12），回报 `reports\b36-w1-report.md`（11,713 B）已盘上回读。

## 7. W1 收工复核与偏离裁决（控制器，2026-11-30）

**复核结论（实测）**：
- 写集对拍：`git status` 中 `packages/**` 等改动全部为 B35 未提交遗留（本地 HEAD `ac2baa4` 陈旧、B35 推送走 gh api 所致，非 W1 改动）。mtime 判别：9 个 packages 改动文件 LastWriteTime 全部早于 W1 派工时刻 13:48 ⇒ `PKG_MTIME_CHECK=PASS`，W1 白名单外零改动。
- 版本盘上回读（控制器实测）：`kAppVersion='1.2.1'`、`kAppBuildNumber='2'`、`pubspec.yaml` `version: 1.2.1+2`，一致。
- W1 自报：desktop 1289/1289（1268+21，N=21 逐条见回报 §8）、四包 analyze 逐字 `No issues found!`、`print(` 零命中、Dart 源 LF/无 BOM。控制器门禁亲跑复核中。

**3 条契约偏离裁决：全部批准**
1. `l10n/l10n_keys.dart` 机械连带（+7 const +7 `byGetter`）：l10n 硬计数（712 getters / 777 合计）不联动则全量必红，属白名单疏漏；最小登记、未改既有键 ⇒ **批准**，§4 白名单第 4 项补入 `l10n_keys.dart`（只增登记）。
2. 片后缀正则放宽为 `[（(]\d+/\d+[）)]\s*$`：D-36-c 的超集，S1 锁全角、S2 锁半角、S3 锁 `（无课件图片）`/`（Part 1）` 不误剥 ⇒ **批准**。
3. 有序列表正则放宽全角 `）`（`^\s*(\d+[.)）])\s+(.*)$`）：真实讲义实测 95 处 `1）`，只认半角会渲染成段落 ⇒ **批准**。

**链接渲染兜底确认**：仓库内确无外部打开通道（无 `url_launcher`、无 `Process.start`），链接渲染为可见文本 `label（url）` 属 D-36-d 预设兜底分支 ⇒ 认可，不视为偏离。

**门禁**：控制器亲跑 `reports\task51-gate.ps1 -ExpectDesktopTests 1289`（后台 task `bg_2decf3d7-f05e-42ae-9a22-53f09a5cbe39`；跑前已字面路径 `Move-Item` 挪走 `test_cache\build` → `build_stale_b36gate_20261130`，不删）。判据只认 `reports\task51-gate\summary.txt` 的 `GATE_VERDICT`。

## 8. 收口记录（控制器，2026-11-30）

- 门禁：`reports\task51-gate\summary.txt` `GATE_VERDICT=PASS / GATE_FAILURES=0`（RUN_AT 2026-11-30 14:30:54 / HEAD=ac2baa4 / AHEAD=4）；desktop **1289 = 1268 + 21**（本轮真实新增 21 例；summary 的 BASELINE=1255/DELTA=34 是装置常量口径，见 AGENTS R2）/ core_data 258 / core_db 144 / core_domain 91；四包 analyze 逐字 `No issues found!`；`VIOLATIONS=0 / OUT_OF_SET=0 / PS1_ASCII_VIOLATIONS=0 / STATUS_LINES=30`。
- 出包：`release\actlog-Setup-1.2.1_20261130-143251.exe`（23,006,282 B / sha16 `71ABDAEB4B4CB926` / 全串 `71ABDAEB4B4CB9260916F0F847DE658A935CCA2ABE57990673AB20F0BB4A6235` / mtime 14:33:27）；构建树 app.so 9,798,536 B / `ED26302533D70CB9`（≠ B35 `BB69DAC8EF916C2E` ⇒ 确为重编）；1.2.0 改名归档 `reports\_release_archive_b36\actlog-Setup-1.2.0_20261130-115526.exe`（22,989,349 B / `00AF151EFFEF9B4E`，R4 未删）；`RELEASE_EXE_COUNT=1`。
- 装机：`reports\b36-install\b36-install-verify.txt`（70 行）`INSTALL_EXIT=0 / PAYLOAD_MATCH=1`；v7 · 100 节 · SUM=1500 守恒 · integrity ok；6 份 DB 备份在 `reports\b36-install\backup-20261130\`；Default 桌面取证。
- 真机取证：`reports\b36-install\frames\` 3 帧（`b36-study-body.png` / `b36-study-bottom.png` / `b36-study-marked.png`）+ WinRT OCR 剥空白复查 **8/9 命中**；点「标记本节已学」(1198,1965) ⇒ DB `done=1`（`lsec-seed-01#1`，completed_at 1796021558175）+ 界面「已学1/100」「第2节（2/2）」；bottom 帧「下一节」OCR MISS 如实登记、不作生效证据；**无取消标记通道**（`_MarkSectionDone` done 态只渲染 Text）⇒ done=1 保留并向用户披露（备份可恢复）。
- 推送：gh api Git Data API 第一笔 **`d0edd0b11cbf3781082ba04ca2d9211ad72a51c9`**（30 路径，READBACK_MISMATCHES=0，回执 `reports\b36-push\b36-push-commit1.txt`）；第二笔（本收口 docs）sha 以 `reports\b36-push\b36-push.txt` 回执与远端 git log 为准；装置 `reports\b36-push.ps1` 树闸门改编为**期望父校验**（非 FollowUp 期望 `14d29809f1ad…`，FollowUp 自读 commit1 回执；本地 HEAD tree 陈旧是 API 推送必然结果，非阻塞）。
- 台账与 AGENTS：台账 `docs/handoff-ledger-b9-w4.md` **§11.54**（L2960 起，自带全文）；AGENTS.md R2 基线 **+1289**、R3 真源行（2026-11-30 15:35:25）、§7 标题与「批次 B36 收口」条补登。
- 站点替换仍暂缓（上方第 6 个复选框不打）：须界面调整完成 + 用户观感通过 + 当轮明确授权。