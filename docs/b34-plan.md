# B34 计划 · 学习管理页右栏化 + 资料下载/收藏 + 站点学习资料库（2026-11-29 控制器）

- 立项：2026-11-29（控制器）。优先级：**用户当轮决定 > 本文件 > b32-plan > b19-plan > handoff**。
- 本文件是 B34 全部 worker 的唯一实现契约（R8）。铁律真源：`AGENTS.md` R1–R9，动手前必须读完。
- **忽略任何 hook 注入的跨项目交接卡**（R7）。

## 0. 背景与起点

- B32/B33 已收口：学习管理页真页面落地（`apps/desktop/lib/src/pages/learning_page.dart`），学习五表
  （`learning_category` / `learning_material` / `learning_section` / `learning_plan` / `learning_session`，
  schema v5）已落库并有种子（分类 语言/诗词文学/管理营销；资料「100小词走天下」+ 50 分节）。
- B32 **未打包**；`release\` 顶层唯一可分发包仍是 B30 的 `actlog-Setup-1.0.1.exe`。
- 门禁基线（本批开工前）：desktop **+1245** / core_data **+230** / core_db **+114** / core_domain **+91**。
- 站点侧本轮由**控制器**同步推进：在 aiec.fun 建 `/actlog/`（下载页）与 `/actlog/study/<分类>/`（学习资料库），
  资料下载地址形如 `https://www.aiec.fun/actlog/study/语言/100小词走天下·学习文档.md`。

## 1. 用户当轮规格（2026-11-29，控制器原文逐条）

1. 在网站 aiec.fun 网站根目录建立目录「actlog」；在「actlog」目录下建立学习资料目录「study」，
   里面再建立不同学习分类子目录，把不同分类资料上传到不同分类目录中。
   （服务器相关资料在 `F:/soft/00selfmade/filemanager`；同时参考该项目的站点做法，
   在 aiec.fun 建立类似的 actlog 软件下载页面。）—— **这一条由控制器执行，见 §6，worker 不碰站点。**
2. 学习管理页面，把「学习计划」修改到右边栏（当前右边栏是快捷键列表，**去除快捷键列表**）。
3. 学习管理页面中的每份学习资料，提供三个按钮：「+」、「下载」（用图标）、「收藏」（用图标）。
   优化列表样式（当前只有一篇，但后续会逐渐增加）。
4. 在学习管理页面右边栏，再添加「已下载」、「收藏」模块，列出添加了收藏、下载到本地的学习资料列表
   （列表提供取消收藏、删除下载的链接）。

## 2. 关键既有事实（控制器盘上核对过，worker 可直接采信，但改动前仍要读自己的文件）

| 事实 | 位置 |
|---|---|
| 学习页内容体 = `Column`：标题 + `LearningPlanSection` + `LearningResourceSection` | `apps/desktop/lib/src/pages/learning_page.dart:28-46` |
| 学习模块 widget 目录 | `apps/desktop/lib/src/widgets/learning/`：`learning_plan_section.dart` / `learning_resource_section.dart` / `learning_module_header.dart` / `learning_button_style.dart` / `add_learning_plan_dialog.dart` |
| 右轨（宽 290）由调用方以 `railPanels` 注入；**壳层强制追加快捷键面板** | `apps/desktop/lib/src/widgets/shell/ledger_shell.dart:109-116` |
| 想在某一页去掉快捷键面板 ⇒ 传 `keyHints: const []`（空数组 ⇒ `resolvedKeyHints.isNotEmpty` 为 false ⇒ 不渲染） | 同上（`keyHints` 参数声明见 `ledger_shell.dart:35`） |
| 窄屏（<1280）右轨落到正文下方；`>=1920` 还有第三栏（`secondaryRailPanels`，286） | `ledger_shell.dart:170-186` |
| 已有 l10n getter（勿重复造） | `apps/desktop/lib/src/l10n/parts/learning.dart`：`learningPageTitle` / `learningPlanModuleTitle` / `learningResourcesModuleTitle` / `learningMaterialEmpty` / `learningMaterialInPlan` / `learningPlanAdd`（=「加入学习计划」）/ `learningPlanDialogTitle` / `learningErrorRetry` 等 |
| 学习五表定义 | `packages/core_db/lib/src/tables.dart:1411-1560` 附近（`LearningMaterial` / `LearningSection` / `LearningPlan` / `LearningSession`） |
| 种子 | `packages/core_db/lib/src/learning_seed.dart`（`lmat-seed-100words`，分类 `lcat-seed-language`） |
| schema 版本 | 当前 v5；`packages/core_db/lib/src/migrations.dart` |
| 「加入学习计划」已有对话框 | `apps/desktop/lib/src/widgets/learning/add_learning_plan_dialog.dart` |

## 3. 数据模型契约（schema v5 → **v6**，W1 实现）

只**增列**，不增表（表数仍 23 ⇒ `TableNames` 与既有「表数 18→23」断言不用改）。

`learning_material` 新增 4 列：

| 列 | 类型 | 含义 |
|---|---|---|
| `favorite` | INTEGER NOT NULL DEFAULT 0 | 收藏标记（0/1） |
| `source_url` | TEXT（可空） | 资料在站点上的下载地址；空 ⇒ 无下载源 |
| `downloaded_path` | TEXT（可空） | 已下载到本地的文件绝对路径；空 ⇒ 未下载 |
| `downloaded_at` | INTEGER（可空，Unix 毫秒） | 下载完成时刻 |

硬性要求：

1. `PRAGMA user_version` 5 → **6**；`migrations.dart` 增 `if (from < 6) _addLearningMaterialMeta()`（**ALTER TABLE ADD COLUMN**，
   不得重建表、不得动 v5 五表既有列与种子行）；`schemaV5EntityNames` 一类「按版本列实体名」的断言要一并处理
   （若该断言写死了 v5 的实体集合，v6 的实体集合 = v5 集合 **不新增实体**，只需把版本号抬到 6）。
2. 迁移**幂等**：重复开库不重复加列、不清数据；旧库（v5）升级后 `learning_material` 行数与内容不变。
3. 种子 `lmat-seed-100words` 的 `source_url` = `https://www.aiec.fun/actlog/study/语言/100小词走天下·学习文档.md`
   （**逐字**，中文路径不预编码；客户端必须用 `Uri.parse` 让 Dart 自己编码，禁止字符串拼 URL）。
   其余分类种子（诗词文学 / 管理营销）**不**给 `source_url`（⇒ 后续加资料时再补）。
4. `favorite` / `source_url` / `downloaded_path` / `downloaded_at` 四列的**默认值**必须是 `0` / `NULL` / `NULL` / `NULL`。
5. 判据必须**先红后绿**：红 = v5 旧库升级后列不存在 / seed 无 `source_url`；绿 = 列存在 + 种子 URL 正确 + 重复打开不变 +
   v5→v6 迁移不丢行。

## 4. 数据访问契约（core_data，W2 实现；W3/W4 按此调用）

`packages/core_data/lib/src/learning.dart` 里现有的 repository 上**新增**下列方法（方法名可微调但语义与参数不得变；
若现有类名/风格不同，跟随该文件既有风格，并**回报实际签名**）：

```dart
Future<List<LearningMaterial>> listFavorites();            // favorite = 1，按 sortOrder/标题排序
Future<List<LearningMaterial>> listDownloaded();            // downloaded_path IS NOT NULL
Future<LearningMaterial> setFavorite(String materialId, {required bool value});
Future<LearningMaterial> markDownloaded(String materialId, {required String localPath});
Future<void> clearDownload(String materialId);              // 只清记录（不删本地文件；删文件由 UI 层负责）
```

- 「取消收藏」= `setFavorite(id, value: false)`；「删除下载」= `clearDownload(id)` + UI 层删本地文件。
- 只读列表方法**不得**写库；写入方法写完要能立即读回（同一 repository 实例内可刷新 provider）。
- 新增测试至少覆盖：收藏置位/取消、列表只含已收藏项、下载记录写入后 `listDownloaded` 命中、
  `clearDownload` 后不再命中、**未收藏/未下载的资料不出现在两个列表里**（鉴别力用例：负样本必须真的被排除）。

## 5. l10n 契约（W3 实现；W4 按此名消费，**getter 名逐字照抄，不得改**）

新增 getter（zh / en 逐字如下）：

| getter | zh | en |
|---|---|---|
| `learningDownload` | 下载 | Download |
| `learningDownloadHint` | 下载到本地 | Download to local |
| `learningDownloading` | 下载中… | Downloading… |
| `learningDownloaded` | 已下载 | Downloaded |
| `learningDownloadFailed` | 下载失败 | Download failed |
| `learningDownloadNoSource` | 该资料没有下载源 | No download source |
| `learningDownloadedPanelTitle` | 已下载 | Downloaded |
| `learningDownloadedPanelEmpty` | 还没有下载过的资料 | Nothing downloaded yet |
| `learningRemoveDownload` | 删除下载 | Remove download |
| `learningFavorite` | 收藏 | Favorite |
| `learningUnfavorite` | 取消收藏 | Remove favorite |
| `learningFavoritesPanelTitle` | 收藏 | Favorites |
| `learningFavoritesPanelEmpty` | 还没有收藏的资料 | No favorites yet |
| `learningOpenDownloaded` | 打开 | Open |

「+」按钮**复用已有** `learningPlanAdd`（= 加入学习计划），**不要**新造同义键。

登记要求（与 B32 同型先例，缺一必红）：`apps/desktop/lib/src/l10n/l10n_keys.dart` + `apps/desktop/lib/src/l10n/parts/learning.dart`
（`AppLocalizations` 抽象声明 + zh/en 两套实现）+ zh/en arb 文件（按项目既有路径）+ **`apps/desktop/test/l10n_harness.dart`
必须逐条登记新 getter**（该文件是「全部 getter 已登记」用例的挂靠点）。

## 6. 波次与写集（写集不重叠才并行；表外改动 = 违规）

### W1 · core_db（schema v6 + 种子）
- 写集：`packages/core_db/lib/src/tables.dart`、`packages/core_db/lib/src/migrations.dart`、
  `packages/core_db/lib/src/learning_seed.dart`、`packages/core_db/lib/src/connection.dart`（仅当开库路径需同步版本号）、
  `packages/core_db/test/**`（新增 v6 迁移测试）。
- 禁触：`apps/**`、`packages/core_data/**`、`packages/core_domain/**`、`docs/**`、`tools/**`、`release/**`。

### W2 · core_data（repository 方法）
- 写集：`packages/core_data/lib/src/learning.dart`、`packages/core_data/lib/src/repositories.dart`、
  `packages/core_data/test/learning_repository_test.dart`（及必要的新测试文件）。
- 禁触：`apps/**`、`packages/core_db/**`（**W1 未落地前若编译不过属预期**，照写、如实汇报，不许自行改 core_db）。

### W3 · l10n（新键）
- 写集：`apps/desktop/lib/src/l10n/l10n_keys.dart`、`apps/desktop/lib/src/l10n/parts/learning.dart`、
  `apps/desktop/lib/src/l10n/app_localizations.dart`、zh/en arb、`apps/desktop/test/l10n_harness.dart`、
  `apps/desktop/test/l10n_base_test.dart`。
- 禁触：`apps/desktop/lib/src/l10n/parts/shell.dart`、`apps/desktop/lib/src/pages/**`、`apps/desktop/lib/src/widgets/**`。

### W4 · UI（学习页右栏化 + 三个按钮 + 列表样式）
- 写集：`apps/desktop/lib/src/pages/learning_page.dart`、`apps/desktop/lib/src/widgets/learning/**`（含新增
  `learning_downloaded_panel.dart` / `learning_favorites_panel.dart` / `learning_download_service.dart` 或同职责新文件）、
  `apps/desktop/lib/src/app.dart`（接线：学习页的 `railPanels` 与 `keyHints`）、
  `apps/desktop/test/**`（learning 相关新测试）。
- 禁触：`apps/desktop/lib/src/l10n/**`（W3 所有）、`packages/**`、`docs/**`。

### 控制器（不派工）
- 站点侧（§1 第 1 条）：`E:\办公文件\L1网站\actlog\` 建站 + SFTP 上传 + 公网回读；**worker 不碰站点**。
- 全量门禁、台账、`AGENTS.md` 补登、打包/发版裁决。

## 7. UI 细则（W4 逐条落地）

1. **右栏三模块，顺序：学习计划 → 已下载 → 收藏。**
   - 「学习计划」模块复用既有 `LearningPlanSection`（`widgets/learning/learning_plan_section.dart`），
     把它从学习页正文 `Column` 里**移走**，改为右轨 `ShellRailPanel`（`title` = `l10n.learningPlanModuleTitle`）。
   - 「已下载」：标题 `learningDownloadedPanelTitle`，列表项 = 资料标题 + 打开（`learningOpenDownloaded`）+
     **删除下载**（`learningRemoveDownload`，文字链接，不是图标按钮）；空态 `learningDownloadedPanelEmpty`。
   - 「收藏」：标题 `learningFavoritesPanelTitle`，列表项 = 资料标题 + **取消收藏**（`learningUnfavorite`，文字链接）；
     空态 `learningFavoritesPanelEmpty`。
   - 两模块只列**真实命中**的资料（`downloaded_path IS NOT NULL` / `favorite = 1`），不得显示全量。
2. **去除快捷键列表**：学习页这一屏 `keyHints: const []` ⇒ 右轨不再出现「快捷键」面板。
   **只作用于学习管理页**，其他页面的快捷键面板保持不变（用户当轮原话限定在「学习管理页面」）。
   实现上要保证 `LedgerShell` 仍收到**非 null** 的 `keyHints`（空数组即可），不要改成不传（不传会回落到默认清单）。
3. **每份资料三个按钮**（在资源列表项行内，右侧一组）：
   - 「+」= 加入学习计划 ⇒ 复用 `add_learning_plan_dialog.dart`，**预置当前资料**；沿用既有 `learningPlanAdd` 文案。
   - 「下载」= **图标按钮**（`Icons.download_outlined` / 下载中 `Icons.downloading` / 已下载 `Icons.download_done`），
     tooltip 用 `learningDownloadHint`；点击 = 把 `source_url` 的文件下载到本地并落库（§3/§4）。
   - 「收藏」= **图标按钮**（未收藏 `Icons.star_outline` / 已收藏 `Icons.star`），tooltip 未收藏 `learningFavorite` /
     已收藏 `learningUnfavorite`；点击 = `setFavorite` 切换。
   - 三个按钮都要有 `tooltip`（图标按钮无文字标签 ⇒ tooltip 是唯一语义来源，也是测试抓手）。
   - 三个按钮都要有**稳定 key**（如 `learning-material-download-<materialId>` / `-favorite-` / `-add-`），供 widget 测试定位。
4. **下载行为**：
   - 目标目录 = 应用数据目录下的 `downloads/<分类名>/<文件名>`（应用数据目录取法**沿用项目既有做法**，
     先在 `apps/desktop/lib/src/` 里找到 DB 文件（`userdata/actlog.db`）所在目录的解析逻辑再复用，**不要另造一套路径常量**）。
   - 用 `dart:io` 的 `HttpClient`（**不要新增 pub 依赖**，避免 `pub get` 风险）；URL 必须 `Uri.parse(url)` 后请求。
   - 先写 `.part` 临时文件、成功后 `rename` 到正式名（避免半截文件被当成已下载）。
   - 失败（网络/404/磁盘）⇒ **不得**写库，且给出可见提示（复用既有 toast/snack 机制；文案 `learningDownloadFailed`）。
   - `source_url` 为空 ⇒ 下载按钮**禁用**（tooltip `learningDownloadNoSource`）。
5. **列表样式优化**（面向「后续会逐渐增加」）：每条资料一行卡片化（标题 + 分类标签 + 分节数 + 总时长 + 三个按钮），
   行间留白清楚、hover 有底色反馈、按钮组右对齐；保持项目既有 token（`ThemeTokens` / `AppTokens`）与字级，**不引入新配色**。
6. **空态**：分类下无资料时显示既有 `learningCategoryEmpty`；总无资料时 `learningMaterialEmpty`（既有键，勿改文案）。
7. **不动左导航**：仍是 7 项，学习 = 第 06 位、`Ctrl+6`（`app.dart:261-263` 盘上权威）。

## 8. 判据

- **W1**：先红后绿（红 = 无 v6 列 / seed 无 `source_url`；绿 = 列齐 + 种子 URL 逐字正确 + 重复开库不变 +
  v5 旧库升级不丢行）；`packages/core_db` 全量 `dart test` 全绿并报**新总数**；`dart analyze` 逐字 `No issues found!`。
- **W2**：`packages/core_data` 全量 `dart test` 全绿并报新总数；`dart analyze` 逐字 `No issues found!`；
  负样本用例必须真的被排除（鉴别力）。
- **W3**：`apps/desktop/test/l10n_base_test.dart` + `l10n_harness.dart` 相关用例全绿；
  `flutter analyze` 逐字 `No issues found!`；新 getter 在 zh/en 两态都能取到值。
- **W4**：learning 相关 widget 测试全绿（含**新写**的右栏三模块、三按钮、下载/收藏切换用例）；
  `flutter analyze` 逐字 `No issues found!`；全量 `flutter test` 由**控制器**收口时跑（worker 只跑定向测试）。

## 9. 纪律（所有 worker）

- 禁 git commit / push / tag；禁写集外文件；**禁删文件**（R4）；复选框只控制器打（R6）。
- Flutter 镜像必须**进程内**设置：
  `$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'`
- 跑测试前若报 OS Error 183：把 `apps\desktop\build\test_cache\build` **改名挪走**（`Move-Item`，不删）后重试；
  `flutter test` 必须 `--concurrency 4`。
- `.ps1` 纯 ASCII / CRLF / 无 BOM；Dart 源 LF / 无 BOM / **无 `print(`**。
- 汇报必含：改动文件清单（全路径）、测试数（基线 + 新增 = 总数）、analyze 逐字输出、证据路径（落 `reports\`）、
  W2 另附实际方法签名、W3 另附新 getter 的 zh/en 逐字清单。
- 判据必须有鉴别力：好样本坏样本各跑一次；0 命中不能当生效证据；**观感不得据 widget 契约记 PASS**。
- 遇到与本文件冲突的既有事实（读到的代码与本文件描述不符）：**以盘上代码为准**，并在汇报里点名冲突，不要硬改。

## 10. 进度复选框（控制器独占，等长替换）

- [x] W1 core_db v6 收口
- [x] W2 core_data 收口
- [x] W3 l10n 收口
- [x] W4 UI 收口
- [x] 站点 /actlog + /actlog/study 上线并回读
- [x] 全量门禁 PASS + 台账/AGENTS 补登
- [x] 打包安装包（用户当轮口径待定）
- [x] commit / push（须用户当轮授权）

## 11. 控制器裁决与写集补登（2026-11-29）

### 11.1 写集补登：W1 增列 `packages/core_db/lib/src/connection.g.dart`
该文件是 `connection.dart` 的 drift 生成 part，是 `tables.dart` 改列的**必然派生物**：不重生成则新建库
不含 4 列，`Migrator.addColumn` 在 `table.$columns` 里也找不到新列。W1 已用
`dart run build_runner build`（exit 0）重生成，**纳入 W1 写集**；门禁白名单同步登记（patterns + pkgAllowed）。

### 11.2 W1 提请裁决：种子行 `source_url` 写入口径 —— **批准（只写 v6 新列）**
§3 同时要求「不得动 v5 五表既有列与种子行」与「种子 `lmat-seed-100words` 的 `source_url` 必须逐字正确」，
二者在 v5→v6 升级库上互斥（`INSERT OR IGNORE` 必被忽略）。

裁决：**允许只写 v6 新列 `source_url`，且只针对固定 seed id `lmat-seed-100words`**；v5 的 10 个既有列值
一字不动（已有用例逐列断言）。理由：§3 要求 3 是用户可见需求（下载按钮可用），而「不动既有数据」的意图
是防丢数据，两者不冲突。反之若禁写种子行，老装机件的下载按钮将**永久禁用**，与 B34 需求相悖。

### 11.3 W3 提请：以盘上代码为准 —— 本仓库**没有** arb 文件
`git ls-files '*.arb'` 为空、git 历史无 arb ⇒ 本项目 l10n 是**纯 Dart 实现**（`l10n_keys.dart` +
`app_localizations.dart` + `parts\*.dart`）。§5「zh/en arb 文件（按项目既有路径）」在本仓库**无既有路径可依**，
按 §9「以盘上代码为准」**未臆造** arb 目录/格式；新 getter 经 `parts\learning.dart` 的 mixin 自动流入
`app_localizations.dart`，故该文件**未改**（「别多改」）。ARB 是将来项，非本批交付物。

### 11.4 门禁基线更新（本批实测）
- `core_db` 114 → **125**（schema v6 4 列 + 种子 source_url + v6 迁移套件 11 例）
- `core_data` 230 → **242**（收藏/已下载 5 个方法 + 磁盘库套件 12 例）
- `desktop` 1245 → **1255**（2026-11-29 23:43 门禁实测精确命中；本批 +10：W4 +8、l10n +2）
- 门禁白名单新增：`docs/b34-plan.md`、`apps/desktop/lib/src/l10n/l10n_keys.dart`、
  `apps/desktop/lib/src/l10n/app_localizations.dart`、`apps/desktop/test/l10n_base_test.dart`、
  `apps/desktop/test/l10n_harness.dart`、`apps/desktop/lib/src/app.dart`、
  `apps/desktop/test/b34_*`、`apps/desktop/test/*learning*`、`reports/b34-*`、
  `packages/core_db/test/learning_v6_migration_test.dart`、
  `packages/core_data/test/learning_favorite_download_disk_test.dart`
- 沿用 B32 口径：`-ExcludePaths preview.png`（历史删除项，非本批产物）

### 11.5 F1 裁决：clearDownload 缺 id 口径 —— 采纳「静默幂等、与 archiveMaterial 同口径」，订正派工措辞

独立 verifier 亲跑实测（`reports\b34-verifier-data\verdict.md` F1，盘上回读核实）：对不存在的资料 id 调
`clearDownload` **不抛任何异常**（CLEAR_MISSING_THREW=false），与派工措辞「不存在 id 抛 ArgumentError」冲突。
实现 `packages/core_data/lib/src/learning.dart:434–444` 注释明写「幂等：资料不存在、或本来就没下载过，都不报错
（与 archiveMaterial 同口径）」——有意为之；worker 测试 `learning_repository_test.dart:888–890` 显式断言
「资料不存在也不报错」。计划 §4:80 对缺 id 行为沉默。

裁决：**采纳实现口径，派工措辞订正为「clearDownload(id) 只清库记录、不删文件、幂等；资料不存在或从未下载过
均不报错（与 archiveMaterial 同口径）」**。理由：
1. 与仓库既有约定一致（archiveMaterial 同为静默幂等），实现有意且有文档注释；
2. 「清除」语义 = 确保不存在，天然幂等，对 UI 双击 / 陈旧列表竞态更安全；「设值」语义（setFavorite /
   markDownloaded）缺 id 仍抛 ArgumentError（verifier 亲跑 PASS），两口径并存不矛盾；
3. 用户可见需求（指令 4「提供删除下载的链接」）不受影响，主流程全部实测正确；
4. 若改抛错需再派工改码改测试，零用户收益且破坏与 archiveMaterial 的一致性。

处置：verifier VERDICT=FAIL 的唯一依据 F1 由本裁决覆盖；其余各项全 PASS——① 两包门禁 +125/+242、
② 语义探针 26/26 功能项全绿（第 27 项即 F1 口径项）、③ 判别力坏样本 2/2 红、④ schema 28/28。
**数据层放行**。原派工措辞与冲突全文保留在 verdict.md F1 备查，不掩盖。
