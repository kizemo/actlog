# B37 计划 · 学习页阅读体验三改（用户调整点 1 / 2 / 3）

> 状态：进行中。真源 = 本文件 + `AGENTS.md`。控制器只写 `docs\**` / `reports\**` / `AGENTS.md` / `release\**`（R1）；实现一律派 worker（R8：显式 model `custom_provider:provider-aa5659/deepseek-v4.1-flash-1017` + effort，本批主棒用 `max`）。
> 派工书（§4）是唯一实现契约，比本计划正文优先；worker 不得自行扩大范围。
> 前置批次：B36 已收口（台账 `docs\handoff-ledger-b9-w4.md` §11.54；门禁 PASS desktop 1289；v1.2.1 出包装机运行；远端 main = `d0edd0b11cbf3781082ba04ca2d9211ad72a51c9`）。

## 1. 背景与用户规格

- 用户 2026-11-30 17:2x 亲列三条调整点（B36 之后的第一批调整，清单由用户亲列，到一条记一条）：
  1. **学习页面 md 文档显示样式优化**：「请优化 md 文档的显示样式，区分 标题、加粗、列表等等的样式（字体大小、颜色、行间距等等），改善阅读体验。」
  2. **右栏学习计划列表的「结束」按钮改文案**：「修改『结束』按钮的文字，表达出点击是移出学习计划，避免使用者理解为是完成学习而误点。」
  3. **学习管理左侧资源分类优化**：「当前行间距过窄，太拥挤。」
- 三条都是**界面观感**，无 schema / 数据语义变更 ⇒ 同批一棒 worker 落地（写集三个文件互不重叠，但版本号与 l10n 键表是共同面，拆两棒反而多一次连带风险）。
- 站点下载件替换仍**暂缓**（用户 2026-11-30 「需要调整界面后再谈」）⇒ 本批不出站点发布动作。

## 2. 盘上勘察结论（控制器只读实测）

1. **md 渲染落点**：`apps\desktop\lib\src\widgets\learning\learning_study_body_markdown.dart`（490 行）。`parseLearningMarkdown`（纯函数解析器）+ `buildLearningInlineSpans`（行内 span）+ `LearningMarkdownView`（渲染层）。现状：正文 base = 13px / height 1.7 / `ink2`；行内加粗 = w700 + `ink`；行内代码 = mono 12 + `hairSoft` 底；标题 = 17 / 15 / 13.5，height 1.5，w600，`ink`；`_blockGap = 8`、`_itemGap = 2`。
   ⇒ **用户「行间距窄 / 挤」的根因就在这两个常量 + 列表无悬挂缩进**：`_itemGap = 2`（列表项几乎贴在一起）、有序列表是裸 Text（`left: 2`，无 marker 列 ⇒ 换行不缩进）、标题与正文只差 0.5–4px 字号且同为 `ink`/`ink2` 两档色。
2. **既有断言对样式无硬钉**：`apps\desktop\test\b36_learning_study_body_test.dart` 只在 `buildLearningInlineSpans` 的**调用侧**自带 `const TextStyle base = TextStyle(fontSize: 13)`（参数化传入，与视图常量无关 ⇒ 改视图样式不会撞它）；全文无对 `_blockGap` / `_itemGap` / 视图字号的断言。
3. **「结束」按钮落点**：`apps\desktop\lib\src\widgets\learning\learning_plan_section.dart:220-227`，`TextButton(key: learning-plan-end-<planId>, child: Text(l10n.learningPlanEnd))`，动作 = `repo.setPlanStatus(plan.id, LearningPlanStatus.done)`（把它从生效中列表里摘掉）。l10n：`l10n\parts\learning.dart` 抽象类 `:143-144`（`learningPlanEnd`）、zh 实现 `:396` = `'结束'`、en 实现 `:636` = `'End'`。
   ⇒ 该按钮**就是右栏「学习计划」面板**用的（`learning_rail_panels.dart` 复用 `LearningPlanSection(showHeader: false)`），改一处覆盖右栏。
   ⇒ 既有测试 `apps\desktop\test\b35_learning_study_test.dart:242` 断言 key `learning-plan-end-<planId>` **存在** ⇒ **key 必须保持不变**。
4. **资源分类落点**：`apps\desktop\lib\src\widgets\learning\learning_resource_section.dart`：左列 `Container(width: 168, padding: right 12, border right hairSoft)` → 标题「资源分类」（11px / meta）→ `SizedBox(height: 6)` → `_CategoryTab` 若干（**彼此之间零间距**）。`_CategoryTab`（:233-273）= `IntrinsicHeight` + `Row`[`ColoredBox` 3px 指示条 + `SizedBox(6)` + `Expanded(TextButton)`]，按钮样式来自**共享** `learningTextButtonStyle`（`learning_button_style.dart`，`padding: horizontal 10 / vertical 6`）。
   ⇒ **拥挤的根因 = tab 之间零间距 + 按钮上下内边距只有 6px**；共享样式被「立刻学习 / 结束 / 加入计划」等按钮复用 ⇒ **不许改共享默认值**，只做局部覆盖。
   ⇒ 既有断言 `b19_learning_page_test.dart:243-247` 只要求 `dy` 严格递增（相对序）、`:311-312` 要求指示条宽度 == 3 ⇒ 放宽行距不会撞它，但**指示条 3px 必须保持**。

## 3. 裁决（控制器定稿，worker 不得偏离）

- **D-37-a 范围**：只做本计划三条调整点。**不改** schema / `packages\**` / 取文四级回退 / 节→正文映射 / 学习页布局顺序 / 悬停目录 / 进度条 / prev-next / 标记按钮语义。
- **D-37-b 调整点 1（md 样式）**：**只改渲染层**（`LearningMarkdownView` + 样式常量 + 列表行构造），**解析器 `parseLearningMarkdown` 与 `buildLearningInlineSpans` 的签名与语义冻结**（D-36-c/d 的纯函数契约不许破）。尺寸口径如下（**逐项照抄，不得自行发挥**）：

  | 元素 | 字号 | 字重 | 颜色 | 行高(height) | 块上距 | 块下距 |
  |---|---|---|---|---|---|---|
  | H1 `#` | 20 | w700 | `t.ink` | 1.4 | 18 | 6 |
  | H2 `##` | 16.5 | w700 | `t.ink` | 1.45 | 16 | 5 |
  | H3 `###` | 14.5 | w600 | `t.ink` | 1.5 | 14 | 4 |
  | 段落 | 13.5 | w400 | `t.ink2` | 1.85 | — | — |
  | 行内加粗 | 随所在块 | w700 | `t.ink` | 随所在块 | — | — |
  | 行内代码 | 12（mono） | w400 | `t.ink2` + `t.hairSoft` 底 | 1.6 | — | — |
  | 列表项 | 13.5 | w400 | `t.ink2` | 1.8 | 项间 6 | — |
  | 引用 | 13.5 | w400 | `t.meta` | 1.8 | — | — |
  | 普通块之间 | — | — | — | — | — | 12 |

  - 标题块上距与下距**叠加在块间距 12 之上**（即标题前 12+上距、标题后 12+下距）；标题前若非首个块仍保留上距。
  - 字体族沿用现状：正文/标题 = `AppFonts.body` + `AppFonts.bodyFallback`；行内代码 = `AppFonts.mono` + `AppFonts.monoFallback`。
- **D-37-c 列表呈现**：无序与有序**统一走同一个 marker 列结构** —— marker 列宽 **20**（右对齐），文字在 marker 右侧 ⇒ **悬挂缩进**（长行折行后与首行文字左对齐）。无序 marker 保持 `'·'`（U+00B7，**不许换新字形**，避免字体缺字），但放大到 **15px / w700 / `t.ink`**（原为 body 13 / `t.faint`）；有序 marker 保留原序号文本（`1.` / `1）`），样式 **13.5 / w700 / `t.ink`**。列表块整体左缩进 **6**。
- **D-37-d 引用与代码**：引用块 = 左竖条 2px `t.hair` + 背景 `t.sunken` + 内边距（上下 6 / 左 12 / 右 10）+ 文字 `t.meta`；行内代码保持 `t.hairSoft` 底。图片分支**不动**。
- **D-37-e 调整点 2（按钮文案）**：新增 l10n 键 **`learningPlanRemove`**（zh = `'移出计划'`，en = `'Remove from plan'`），按钮改用它；**按钮 key `learning-plan-end-<planId>` 保持不变**（既有测试依赖）；**动作不变**（仍 `repo.setPlanStatus(plan.id, LearningPlanStatus.done)`）；旧键 `learningPlanEnd` **保留原义原字面不删不改**（键表只增不减），只是不再用于该按钮。窄栏不溢出（见 T3 判据）。
- **D-37-f 调整点 3（资源分类行距）**：在 `learning_resource_section.dart` 内**局部**加宽行距，**不改** `learning_button_style.dart` 的共享默认值 —— ① `_CategoryTab` 外层加上下内边距 **4**（按钮自身 6 + 4 ⇒ 视觉上下各 10）；② 相邻 `_CategoryTab` 之间插入 **4** 间隔；③ 标题「资源分类」与首个 tab 的间距 **6 → 10**；④ 指示条宽度**仍 3px**；⑤ 左列宽度**仍 168**，标签字号/字重不动。
- **D-37-g 版本抬升 1.2.2**：`app_version.dart` `kAppVersion='1.2.2'`、`kAppVersionBuildNumber` 取盘上现值 +1（现为 `2` ⇒ `3`）；`pubspec.yaml` `version: 1.2.2+3`；**所有**断言旧版本字面量的既有测试同步更新（`grep -rn "1\.2\.1" apps\desktop` 逐处列明，见 §4 验收 5）。
- **D-37-h l10n**：新键只增 1 个（`learningPlanRemove`），zh/en 双语；`l10n\l10n_keys.dart` 按既有格式登记并同步硬计数（B36 先例：机械连带白名单已批准）。
- **D-37-i 写集仅 apps/desktop**（§4 白名单）⇒ `packages\**` 零改动 ⇒ core 三包测试数不变（core_data 258 / core_db 144 / core_domain 91）；desktop 基线 **1289**。
- **D-37-j 不做清单**（明令禁止，避免跑偏）：不加 pub 依赖、不做应用内音频/外链播放器、不新增内层滚动、不改解析器语义、不改 `packages\`、不改 schema、不新增空态/确认弹窗（按钮语义只改文案，**不加二次确认弹窗** —— 用户要的是文案表意，不是拦一道）、不改站点、不 commit / push。

## 4. W1 派工契约（单 worker，effort=max）

**写集白名单（越界即违约）**：
1. `apps\desktop\lib\src\widgets\learning\learning_study_body_markdown.dart`（改：渲染层 + 样式常量 + 列表行）
2. `apps\desktop\lib\src\widgets\learning\learning_plan_section.dart`（改：按钮文案）
3. `apps\desktop\lib\src\widgets\learning\learning_resource_section.dart`（改：行距）
4. `apps\desktop\lib\src\l10n\parts\learning.dart`（只增 1 键，zh + en）
5. `apps\desktop\lib\src\l10n\l10n_keys.dart`（登记新键 + 同步硬计数）
6. `apps\desktop\lib\src\app_version.dart`（版本）
7. `apps\desktop\pubspec.yaml`（版本）
8. `apps\desktop\test\**`（新 b37 用例文件 + 版本字面量同步 + 必要的既有断言更新）
9. `reports\b37-w1-report.md`（worker 自己的回报文件，新建）

**禁止**：`packages\**`、schema 变更、新 pub 依赖、`docs\**`（本回报除外）、`AGENTS.md`、`release\**`、`tools\**`、git 写操作（commit/push/add）、`print(`、arb 文件、跑 `reports\task51-gate.ps1`（控制器职责）、与任何其它 dart/flutter 测试并发。

**执行纪律（R2/R9）**：镜像**进程内**设置 `$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'`；flutter = `F:\soft\flutter\flutter\bin\flutter.bat`；**跑全量前先 `Move-Item` 挪走 `apps\desktop\build\test_cache\build`（改名不删）**；`flutter test --concurrency 4`；Dart 源 LF / 无 BOM；`.ps1` 一律纯 ASCII + CRLF + 无 BOM。

**验收判据（全部盘上可回读）**：
1. 四包 `flutter analyze` 逐字 `No issues found!`。
2. desktop 全量测试 = **1289 + N**（N = 本轮新增用例数，**精确等值**；报告写明 N 与逐文件用例清单）。
3. **新用例必须有鉴别力**（撤销修复即红；报告须写明每条用例在**旧实现**上的失败结果）—— 至少覆盖：
   - **T1 md 样式**：渲染含 H1/H2/H3 / 段落 / 无序 / 有序 / 引用的样例，断言字号、字重、颜色、行高逐项符合 D-37-b 尺度表；断言相邻块垂直间距 ≥ 12、列表项间距 ≥ 6、标题块上下距符合尺度表。
   - **T2 列表悬挂缩进**：断言有序列表与无序列表的 marker 列宽 == 20，且**长行折行后**文字左边界与首行文字左边界一致（旧实现无 marker 列 ⇒ 必红）。
   - **T3 按钮文案**：渲染 `LearningPlanSection` ⇒ key `learning-plan-end-<planId>` 存在、其 `Text` 文案 == `'移出计划'` 且 **≠** `'结束'`；en locale == `'Remove from plan'`；点击后仍触发 `setPlanStatus(..., LearningPlanStatus.done)`（**行为不变**）；窄栏宽度下 `tester.takeException()` 为 `null`（不溢出）。
   - **T4 分类行距**：渲染 `LearningResourceSection` ⇒ 相邻分类标签 `topLeft.dy` 之差 ≥ 阈值（阈值取「旧值 + 4」，实现后回报具体值并写进断言）；指示条宽度仍 == 3；`b19` 既有断言（`dy` 严格递增）仍绿。
   - **T5 版本**：`kAppVersion == '1.2.2'`、`kAppBuildNumber == '3'`、`pubspec` == `1.2.2+3`。
4. 既有断言更新**逐个列明**（哪条、为什么必须改、改后是否更强）；**不许**为了让绿而弱化或删除既有断言（改弱 = 违约）。
5. 回报 `reports\b37-w1-report.md`：改动/新建文件清单 + 行数（用 `(Get-Content …).Count`，**不用** `Measure-Object -Line`）、N 与逐文件用例清单、analyze / test 原始输出尾段、版本回读、新 l10n 键清单、既有断言更新清单、**每条新用例在旧实现上的失败结果（鉴别力自证）**。最终消息只留指针 + 结论。

## 5. 控制器后续（W1 收工后，复选框只控制器打，R6）

- [x] W1 收工复核：写集对拍（`git status` 白名单外零改动 + mtime 判别）+ 报告盘上回读
- [x] 全量门禁：`reports\task51-gate.ps1 -ExpectDesktopTests <1289+N>`，只认 `reports\task51-gate\summary.txt` 的 `GATE_VERDICT=PASS`（实测 N=12 ⇒ 期望 **1301**，`RUN_AT=2026-11-30 18:43:14`，`GATE_VERDICT=PASS / GATE_FAILURES=0 / DESKTOP_TESTS=1301 / VIOLATIONS=0 / OUT_OF_SET=0`）
- [x] 出包 1.2.2（先 `flutter build windows --release` 再 `tools\build\make_installer.ps1 -Version '1.2.2'`，**严格两步**）+ 1.2.1 改名归档（R4 不删）+ 装机回读 + 真机取证（学习页正文样式 / 右栏按钮文案 / 分类行距 三帧，Default 桌面 + `PrintWindow`）—— 实测：包 `release\actlog-Setup-1.2.2_20261130-184508.exe`（23,007,053 B / sha16 `CEAC604CC3BE6D22`）、1.2.1 归档 `reports\_release_archive_b37\`、`release\` 顶层 EXE_COUNT=1；装机回执 `reports\b37-install\b37-install-verify.txt`（`INSTALL_EXIT=0 / PAYLOAD_MATCH=1 / DB 守恒 v7·100 节·SUM=1500·SESSION=26`）；真机三帧 `b37-plan-crop.png` / `b37-cat-crop.png` / `b37-study-list.png` 坐实三条调整点
- [x] 台账 §11.55 + `AGENTS.md` §7 / R2 基线 / R3 真源行补登（数字一律盘上回读）—— 已补登：R2 基线 **+1301**（阶梯 `1289(B36 +21) → 1301(B37 +12)`）、R3 新真源行（1.2.2 包 / 构建树 sha16 / 两轮门禁 / 装机回读 / 三帧 / 推送回执）、§7 快照标题改写 + 「批次 B37 收口」条、§5 工具坑 **133–136**
- [x] commit / push（gh api Git Data API 通道，blob 用 LF 规范化；docs 回执第二笔）—— 第一笔 **`77947e43f2f696ca8f63226edae2e7908a5464da`**（tree `c83ff0a1…`，33 路径，`READBACK_MISMATCHES=0 / PUSH_VERDICT=PASS`，回执 `reports\b37-push\b37-push-commit1.txt`）；第二笔（台账 §11.55 + AGENTS 补登 + 本节）sha 以 `reports\b37-push\b37-push.txt` 回执与远端 git log 为准（自指不可能）
- [x] 用户观感 ⇒ 站点替换裁决 —— **用户 2026-11-30 当轮明确授权**（「观感已过，现在替换」）⇒ 站内 https://www.aiec.fun/actlog/ 已替换为 **v1.2.2**（站内包 `actlog-Setup_1.2.2_x64-setup.exe` 23,007,053 B / sha256 `CEAC604CC3BE6D22…`，与 `release\` 包逐字节同源）；旧 v1.0.1 在**本地与远端均改名归档** `…superseded-20261130`（未删，R4），旧直链公网 **404**；`version.json` 重写（version 1.2.2 / bytes 23007053 / sha256 ceac604c… / history 记 1.0.1）；`download.php` 公网回读 `X-Latest-Version: 1.2.2`；**`SITE_VERIFY=PASS 29/29`**（`reports\b37-site-verify.log`，含公网整包 sha256 字节级对拍）

## 6. 调整点登记（用户亲列，到一条记一条）

1. ~~学习页直接显示当前节正文、能在该界面完成学习~~ —— B36 已收口（§11.54）。
2. **md 文档显示样式优化（标题 / 加粗 / 列表分级：字号、颜色、行间距）** —— 本批 W1（调整点 1）。
3. **右栏学习计划「结束」按钮改文案为「移出计划」语义** —— 本批 W1（调整点 2）。
4. **学习管理左侧资源分类行距放宽（现过窄拥挤）** —— 本批 W1（调整点 3）。

## 7. W1 收工复核与偏离裁决（控制器，2026-11-30）

**收工事实**：W1 任务 `bg_3c25c1bf-b632-4967-82ed-5cc8ee98d1d3` 终态 = succeeded（控制器实测终态，非据输出自述）；回报文件 `reports\b37-w1-report.md` = **229 行 / 14,077 B**，§5 占位符 `<!--GATE-->` 回读 **0 命中**，内含 `+1301: All tests passed!`（1 处）与 `No issues found!`（7 处）。

**写集对拍（mtime 判别，cut = 2026-11-30 17:28:00，控制器只读实测）**：

白名单 9 项**全部命中**，且**无一条落在白名单外**：

| 文件 | 行数 | 字节 |
|---|---|---|
| `apps\desktop\lib\src\widgets\learning\learning_study_body_markdown.dart` | 609 | 18,410 |
| `apps\desktop\lib\src\widgets\learning\learning_plan_section.dart` | 232 | 8,584 |
| `apps\desktop\lib\src\widgets\learning\learning_resource_section.dart` | 636 | 22,229 |
| `apps\desktop\lib\src\l10n\parts\learning.dart` | 784 | 21,098 |
| `apps\desktop\lib\src\l10n\l10n_keys.dart` | 3,424 | 138,445 |
| `apps\desktop\lib\src\app_version.dart` | 66 | 2,529 |
| `apps\desktop\pubspec.yaml` | 89 | 3,083 |
| `apps\desktop\test\b37_learning_display_test.dart`（新建） | 653 | 24,513 |
| `apps\desktop\test\l10n_harness.dart` / `l10n_base_test.dart` / `task46_font_version_test.dart`（机械同步） | — | — |

白名单外被触碰 12 条，**逐条判定全部非 W1 越界**：

- **9 条** = flutter 工具自生产物 `apps\desktop\.dart_tool\**`（`package_graph.json`、`version`、`hooks_runner\*.lock`）+ 仓库根 `.dart_tool\version`；`.gitignore` 回读 `DART_TOOL_IGNORED=True` ⇒ 非源码改动。
- **3 条** = **控制器自己**写的文件（`docs\b37-plan.md` 17:30:51、`reports\b37-pkg-build.ps1` 17:35:05、`reports\b37-install-verify.ps1` 17:35:05）⇒ 非 W1 产物。

`packages\**` 触碰 = **0 条** ⇒ core 三包源码零改动，core 测试数不变（core_data 258 / core_db 144 / core_domain 91）。
**裁决：W1 源码面越界 = 0（VIOLATIONS=0）。**

**偏离裁决（worker 自报 7 项，逐条判定）**：

1. `_listMarkerGap = 6`（marker 列右对齐后「·」贴正文）⇒ **接受**。D-37-c 只钉列宽 20 + 右对齐 + 悬挂缩进，6px 空隙不改变列宽与悬挂缩进语义，T2a/T2b 已绿。
2. 无序 marker 行高 **1.62**（15×1.62 ≈ 13.5×1.8 = 24.3，求 marker 与首行正文基线对齐）⇒ **接受**（字号 15 / w700 / `t.ink` 三项硬指标未动）。
3. 块 `Padding` 增 `ValueKey('md-block-$i')` ⇒ **接受**（仅测试可读性，不改布局与语义，D-37-b 未禁 key）。
4. 「旧实现必红」用**临时反向补丁**而非 git diff ⇒ **有条件接受**：目标文件在 HEAD 中不存在（untracked，gh api 推送未建本地提交）⇒ 无历史基线可 diff；worker 已逐处断言「恰好命中 1 次」→ 跑红 → 还原后回读校验（`restored=13 of 13 bg12=True mw20=True h185=True crlf=False bom=False`）。**不接受任何未经盘上回读的自述。**
5. B 轮未回退 `pubspec.yaml` ⇒ **接受**：T5 首断言 `kAppVersion` 已红，回退 pubspec 只多一条同因红却触发 `flutter pub get` 重解析，判别力不减。
6. D-37-f ① 与 ② 同时实现 ⇒ 相邻分类标签 `dy` 差 = 旧按钮高 + **12**（契约下限只要求 +4）⇒ **接受**（强于契约；T4a 用 `>= 旧高+4` 锁下限 + `closeTo(旧高+12)` 锁实测）。
7. 旧键 `learningPlanEnd` 保留未删 ⇒ **符合** D-37-e（键表只增不减）。

**既有断言更新复核**：仅 4 处机械同步（`l10n_base_test` 712→713 / 777→778 两处等值、`l10n_harness` 新键映射、`task46_font_version_test` 6 处版本字面量），**无一条被弱化或删除**；`b35_learning_study_test.dart:242`（key 断言）与 `b19_learning_page_test.dart:243-247` / `:311-312`（dy 递增 / 指示条 3px）**未改**且仍绿。

**版本回读（盘上）**：`kAppVersion = '1.2.2'`、`kAppBuildNumber = '3'`、`pubspec.yaml` = `version: 1.2.2+3`。

**判定：W1 通过。** 下一步：控制器亲跑全量门禁（期望 desktop **1301**）。

## 8. 收口记录（控制器，2026-11-30）

**收口状态**：三条调整点全部落地并**真机坐实**；门禁两轮 PASS；v1.2.2 已出包 + 装机 + 取证；代码与文档已推送（两笔）。

1. **W1 交付**（worker `bg_3c25c1bf-b632-4967-82ed-5cc8ee98d1d3`；控制器零触碰 `apps\`/`packages\`，R1）：7 个生产文件 + 1 个新测试文件，desktop 基线 **1289 → 1301（N = 12，精确等值）**，core 三包零改动（258 / 144 / 91）。
2. **门禁（控制器亲跑，串行两轮）**：run#1 `RUN_AT=2026-11-30 18:43:14` PASS；**收官重跑（最终树状态）`RUN_AT=2026-11-30 19:15:50`** ⇒ `GATE_VERDICT=PASS / GATE_FAILURES=0 / DESKTOP_TESTS=1301=DESKTOP_EXPECTED / CORE_DATA_TESTS=258 / CORE_DB_TESTS=144 / CORE_DOMAIN_TESTS=91 / 4×ANALYZE=VERBATIM / VIOLATIONS=0 / OUT_OF_SET=0 / PS1_ASCII_VIOLATIONS=0 / STATUS_LINES=33`。
3. **出包 + 归档**：构建树 `app.so` **9,814,920 B / `6AF80AD047609A25`**（≠ B36 树 `ED26302533D70CB9` ⇒ 确为重编）→ `release\actlog-Setup-1.2.2_20261130-184508.exe`（**23,007,053 B / sha256 `CEAC604CC3BE6D22C9553D339B2939599BB0BCA653E30644AD1E970F644427B9`**）；1.2.1 改名归档 `reports\_release_archive_b37\actlog-Setup-1.2.1_20261130-143251.exe`（23,006,282 B / `71ABDAEB4B4CB926`，R4 未删）；`release\` 顶层 `EXE_COUNT=1`。
4. **装机客观验收**：`reports\b37-install\b37-install-verify.txt` `INSTALL_EXIT=0 / PAYLOAD_MATCH=1 / DB_BEFORE_USER_VERSION=7 / SECTION_COUNT=100 / MINUTES_SUM=1500 / SESSION_COUNT=26` ⇒ 装机后 `USER_VERSION=7 / SESSION=26` 守恒；备份 `reports\b37-install\backup-20261130\`。
5. **真机取证（Default 桌面 + `PrintWindow` + 放大裁剪）**：
   - **调整点 1** = `b37-head41.png`（2584×1380）+ `b37-h3-crop.png`（×2.6）：正文 **H3 标题「31—try（续）」**（md `### 31—try（续）`）+ 行内加粗（`例：`）+ 有序列表 **marker 列右对齐 + 悬挂缩进** + 段落行距；H1（文档标题）/ H2（节卡标题）另见 `b37-study-head.png` / `b37-study-sechead.png`。
   - **调整点 2** = `b37-plan-crop.png`：右栏学习计划行 = 「**立即学习**」+「**移出计划**」（旧文案「结束」）。
   - **调整点 3** = `b37-cat-crop.png`：左侧资源分类（全部 / 语言 / 诗词文学 / 管理营销）行距明显放宽。
   - 副作用核查：批量推进 30 节后活库 `learning_session` `status='done'` = **1**、`count` = **26** ⇒ **未误触「标记本节已学」**。
6. **推送（gh api Git Data API）**：第一笔 **`77947e43f2f696ca8f63226edae2e7908a5464da`**（tree `c83ff0a10b3d38366e7628778b6a1fab5439e65d`，33 路径，`READBACK_MISMATCHES=0 / PUSH_VERDICT=PASS`，回执 `reports\b37-push\b37-push-commit1.txt`）；第二笔（台账 §11.55 + AGENTS 补登 + 本节）sha 以 `reports\b37-push\b37-push.txt` 回执与远端 git log 为准（自指不可能）。
7. **诚实边界**：① **界面观感仍属人工裁决**，控制器不代裁 —— 用户对新装机件（1.2.2）的观感裁决仍挂用户；② **站内下载件已按用户当轮明确授权替换为 v1.2.2**（2026-11-30，用户「观感已过，现在替换」）—— 公网回读 `SITE_VERIFY=PASS 29/29`：含**公网整包实拉 sha256 字节级对拍**、旧 v1.0.1 直链 **404**、`X-Latest-Version: 1.2.2`、study 107 份资料未受影响；旧包本地 + 远端**改名归档未删**（R4）；③ `_MarkSectionDone` **无取消标记通道** ⇒ done=1 保留（备份可恢复）；④ mcode-tools 多模态 connector **402 余额耗尽** ⇒ 帧分析全走本地 read 工具 + 放大裁剪；⑤ 本地 `origin/main` 引用未刷新（git 传输通道断），对齐留待通道恢复；⑥ 真机画面覆盖的是 `###` 级标题 / 列表 / 加粗 / 段落，**引用块（`>`）与行内代码的真机画面未单独取证**（`>` 块在 Day 21，本次推进止于 Day 19 续），由鉴别力单测 T1b 坐实。
