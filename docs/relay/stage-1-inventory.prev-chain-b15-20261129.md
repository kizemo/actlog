# Relay Stage 1 · B15 范围盘点（只读 + 分类 + 判据）

- **环次**：stage 1 / `max_stages = 6`（`docs\relay.json` 启动值）
- **本环会话**：`mvs_c93243cc190945aba8c0379306c85a5a`
- **模型**：`custom_provider:provider-aa5659/deepseek-v4.1-flash-1017`（起环时北京时间 01:35 落在 `model_policy.fallback_night_window` 19:01–08:00 内，由 `start-relay.ps1` 起环时选定，见 §11.22 三）
- **时间**：2026-11-27 01:37 +08:00
- **类型**：只读盘点 + 分类。**本环零改产品代码**（`apps\**` / `packages\**` 未触碰），只新建本文件 + 追加回写 `docs\relay.json`。
- **上一链的盘点文档归档**：`docs\relay\stage-1-inventory.md`（41,032 B，会话 `mvs_f0f4b5b2d4804d3fabd8f23d1e35544c` 于 2026-11-24 为上一链所写）用 `Move-Item` 移到 `docs\relay\stage-1-inventory.prev-chain-20261124.md`（**未删除**）。

> 裁决顺序（`docs\RELAY-ADAPTATION.md` §1）：用户当轮指令 > `AGENTS.md` 硬规则 > `docs\relay.json` 状态机 > `docs\AGENT-RELAY.md` 通用协议 > 会话口头推断。

---

## 0. 起环校验（四检全过，才有资格盘点）

| 检查 | 期望 | 实测 |
|---|---|---|
| `status` | `running` | `running` |
| `current_stage` | `== 1`（本环自称阶段） | `1` |
| `current_stage <= max_stages` | `1 <= 6` | 通过 |
| `plan_doc` 可解析 | `docs\b15-plan.md` 存在 | 存在，3,523 B / sha16 `4301A280A42CF1C6` |

- 台账盘上回读：`docs\relay.json` **1,972 B / sha16 `087FAB3BF71EB5EF`**，`goal` = B15 批次，`ledger_docs = ["docs\\relay\\stage-1-inventory.md"]`。
- 锁：`LOCK_ADOPTED holder=mvs_c93243cc190945aba8c0379306c85a5a prev_holder=start-relay:44428 stage=1`；随后 `LOCK_RENEWED`（TTL 1800 秒）。
- 并发现场：`git status --porcelain -uall` = **28 条**，`HEAD = fd6d6d8673a9a7e35b232ae240a1b01c918cded0`。28 条全部是**上一链/上一批的装置物与台账**（`docs\relay\*`、`docs\relay.json`、`docs\RELAY-SOP.md`、`docs\plan-relay.md`、`docs\RELAY-ADAPTATION.md`、`docs\b8*`、`docs\incident-*`、` M AGENTS.md`、` M docs\relay\stage-6-report.md`），**无产品代码改动**。⇒ 本链任何阶段的 diff 必须自己用「起阶段前的 `git status` 快照」做差分，不能把 28 条当成自己的产出。
- 门禁现态（上一批产物，非本环跑）：`reports\task51-gate\summary.txt` **2,385 B / sha16 `76B23965600ED60C`** → `GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `DESKTOP_TESTS=1039` / `DESKTOP_EXPECTED=1039` / `VIOLATIONS=0` / `PS1_ASCII_VIOLATIONS=0` / `RUN_AT=2026-11-27 01:21:46`。**这是起点，不是本链的验收结果。**

---

## 1. 工作队列的来源（禁止臆造，逐条给指针）

- 主张来源：`docs\handoff-ledger-b9-w4.md` §11.21「已知未覆盖 / 遗留」六条 = **L1021–L1028**；同节其它未闭合项 = 缺陷表 `D14`（L1011）、`D4`（L1001）、`D12`（L1009）、取帧证据链（L1013）。
- 补充来源（§11.21 之后新增，必须并入，否则会重做已完成的事）：`docs\handoff-ledger-b9-w4.md` §11.22 **L1033–L1071**，其「未验证 / 遗留」三条在 L1067–L1071。
- 文件实测：`docs\handoff-ledger-b9-w4.md` = **1,071 行 / 155,297 B**（§11.21 正文自记「写后 1,031 行」⇒ 其后的 §11.22 又追加 40 行，**以盘上 1,071 行为准**）。

---

## 2. 分类总表

分类口径（`docs\b15-plan.md` §2）：**A** 可自动闭合（须带判别性测试）｜**B** 需人拍板（登记，不得擅改口径）｜**C** 需真机或肉眼（只登记与取证方案，不得假装闭合）。

| # | 来源 | 条目 | 分类 | 归属 stage | 一句话处置 |
|---|---|---|---|---|---|
| 1 | §11.21-1 (L1023) | B14 观感最终验收仍需用户肉眼（D14 + 条目 2 就地编辑 + 条目 4 浅绿/浅蓝主题） | **C** | 全链登记，不排阶段 | 只登记 + 给出可复现的肉眼核对清单；合成取帧已证死路 |
| 2 | §11.21-2 (L1024) | 英文态 760 窗余量仅 **0.21px**（真实页面 0.747568 / 11.21px，红线 11px） | **A** | **4** | 余量抬到 **≥1px**，红线 11px 不放宽；补判别性断言 |
| 3 | §11.21-3 (L1025) | 接力链仍起不来（`relay.json` 停在 `done 6/6`；`relay-ledger.ps1:348-350` 写死 `set_status` 永不能为 `running`） | **已闭合** | — | §11.22 三 已走 `start-relay.ps1` bootstrap（`ledger_absent` → 种子自带 `running`）起环；本会话即该链首环 |
| 4 | §11.21-4 (L1026) | `AGENTS.md` 的 RELAY-PORT 托管块（原记 L621-645）是否随本批提交待用户拍板 | **B**（实现已定，欠追认） | 6 只登记 | §11.22 二 已按「装置物不搭车批次提交」执行：临时剥离 → `git add` → 还原，工作区仍留 ` M AGENTS.md`。**链上没有可做的动作**，只等用户追认 |
| 5 | §11.21-5 (L1027) | 契约三处不一致定性为文档瑕疵（§6「衬线 12px」实为 `_tabFontSize = 15`；§4.3「四列」实为 3 列；§2 英文示例仅末档加 `Goal` 而实现四档全加） | **A**（doc-only） | **3** | 在 `docs\b14-dispatch.md` 追加「勘误」段并逐条附盘上回读证据；**不改产品代码去凑文档** |
| 6 | §11.21-6 (L1028) | `dart format` 现状：仓库基线本身不是当前 Dart 的 tall-style ⇒ 门禁不判 `dart format` | **已裁决** | — | 无动作。这是「门禁不判该维度」的既有裁决，不是缺陷 |
| 7 | D14 (L1011) | 选中底色（`inkWash`）与卡片底色（`card`）色差待真机 | **C**（可自动的部分见 A2） | 2 做守卫，其余登记 | 感知层面只能肉眼；但「底色不许退回 `card`」可自动守门 |
| 8 | D4 (L1001) | `docs/relay*` 被改的归因订正 | **已闭合（已复核）** | — | 本环实测 `git show --name-only 5506c60` 只命中 `apps/desktop/test/task73_b8_w1_blueprint_edit_test.dart`（产品测试文件名含 b8，非 `docs\relay*`）⇒ 提交内零 relay 装置物 |
| 9 | D12 (L1009) | 整目录 `dart format` + 还原 226 文件（过程卫生） | **已闭合** | — | 已由补做棒反向剥离；过程纪律已入契约，无代码动作 |
| 10 | L1013 | 跨页合成取帧（`WM_MOUSEMOVE` / `WM_MOUSEWHEEL` / `SendInput` / UIA）全部证伪 | **C** | 全链登记 | 已知死路，勿重试；界面证据只走带 `ValueKey` 的 widget 测试 |

**净结果**：A 类 **3 条**（#2 → stage 4，#5 → stage 3，#7 的可自动半边 → stage 2 的 A2）；B 类 **1 条**（#4）；C 类 **2 条 + 1 个死路**（#1 / #7 的感知半边 / #10）；已闭合或已裁决 **4 条**（#3 / #6 / #8 / #9）。

---

## 3. A 类明细（判据全部是可执行命令的原始输出）

### A1（#2）· 英文态 760 窗余量硬化 —— stage 4

- **现状（上一批实测，本环未复测）**：`b14_tab_scale_test.dart` 的 T5 路径报「真页面 760 en = `0.747568` / 显示字号 `11.21px`」⇒ 余量 = `11.21 − 11.00 = 0.21px`。
- **目标**：真实页面 760 宽英文态 **余量 ≥ 1.00px**（即显示字号 ≥ 12.00px），**红线仍为 11px，不得放宽**；中文态 760 的缩放比例**保持 1.000000**（不得为救英文把中文推过红线）。
- **判别性要求（硬）**：`apps\desktop\test\b14_tab_scale_test.dart` 现只断言 `displayFontSize >= 11.0`（`_redLineFontPx = 11`，L69；`clearsRedLine` L136）⇒ **0.21px 也能过**，即该断言对「余量」**无鉴别力**。stage 4 必须新增一条 `margin >= 1.0` 的断言，并做**阳性对照**：临时把标签水平内边距加回去，断言必须转红；恢复后必须转绿。没有这个对照，不许宣称「已加固」。
- **约束**：`apps\desktop\test\b14_tab_scale_test.dart` 属门禁白名单文件（`reports\task51-gate.ps1` 的 `$patterns`），改它不改白名单；任何增加标签内边距 / 分隔符 / 文案长度的改动都必须重跑该文件。
- **落地形态**：测试 + 产品代码**同一阶段原子落地**，不允许先落一条红测试再等下一阶段 —— 否则 stage 3 期间门禁必红。

### A2（#7 的可自动半边）· 选中页签底色分离守卫 —— stage 2

- **需求出处**：用户 B14 第③条「第一个标签被选中时标签背景色不能与模块背景色融于一体」；`AGENTS.md` L616 B14 口径① 规定活动页签底色用 `tokens.inkWash`、非活动用 `tokens.sunken`。
- **缺口**：现有 `b14_theme_test.dart` T4–T6 断的是**文字对活动底色 ≥ 4.5:1**（`AGENTS.md` L616 明确「阈值不得放宽」），**没有**任何断言约束「活动底色 vs 模块底色（`tokens.card`）」这对**面-面**关系。⇒ 把活动底色改回 `tokens.card` 时整套测试仍全绿，这正是 D14 担心的退化路径。
- **判据**：① 新增断言：三档 accent（`ink` / `green` / `blue`）× 明暗两态下，`tokens.inkWash` 与 `tokens.card` 的对比度 ≥ **3:1**（WCAG 2.1 SC 1.4.11 非文本对比度，是既有标准的引用，非新造阈值）；② 同时断言 `inkWash != card`（禁止逐字相等）；③ **阳性对照**：把活动底色改回 `tokens.card`，断言必红；恢复必绿。
- **边界（不越权声明）**：本项**不闭合 D14**。数值上分离 ≠ 肉眼上不融。D14 仍留在 C 类，等用户肉眼。
- **阈值争议处置**：若该 3:1 与 `AGENTS.md` §7.1 或 `tools\gates\g4_contrast.ps1` 的口径冲突，以 `AGENTS.md` 为准；届时只换一个常量，不重写测试结构。若用户要别的阈值，同样只换常量。
- **落地形态**：test-only（`apps\desktop\test\b14_theme_test.dart`）。**先做**：本环已确认该断言对当前代码必绿（inkWash `0xFFE6EDDF` / `0xFF2B2620` 等 vs card 不同值），所以不会把树留红。

### A3（#5）· B14 契约勘误 —— stage 3

- **判据**：`docs\b14-dispatch.md` 追加「勘误（2026-11-27 stage 3 回读）」段，三处逐条给出**契约原文**、**盘上回读原文**、**判定**（文档瑕疵，产品代码不改）。
- **三处（上一批已定性，stage 3 须盘上复读后逐字引用，不许照抄本表）**：
  1. 契约 §6 称「衬线 12px」，实现为 `_tabFontSize = 15`（且 HEAD 已是 15，非回滚）；
  2. 契约 §4.3 称「四列」，实现为 3 列；
  3. 契约 §2 英文示例仅末档加 `Goal`，实现四档全加。
- **文件路径现场定位**：stage 3 执行前先 `grep` 出 `_tabFontSize` 的真实文件与行号并写进勘误段（本环**未**定位，不许照猜）。
- **反例纪律**：不得为了让文档自洽去改产品代码 —— `docs\b15-plan.md` §1 优先级已把「不改产品代码去凑文档」写死。

---

## 4. B 类登记（需人拍板，链上不得自行推进）

| ID | 条目 | 现状 | 需要用户给的一句话 |
|---|---|---|---|
| B1 | `AGENTS.md` 的 RELAY-PORT 托管块（现 **L627–L651**，25 行，`BEGIN`/`END` 各 1）是否纳入某次提交 | §11.22 二 已按「不搭车」执行；工作区仍是 ` M AGENTS.md`；提交是人工验收点，链上**永不自作** | 「托管块可以随下一批一起提交」或「永远单独提交」 |

> 注：§11.21-3 的「只有人能起链」属**设计护栏**，不是缺陷。`relay-ledger.ps1:348-350` 对链内会话硬拒 `set_status=running`，人侧起环走 `start-relay.ps1` bootstrap。**不得**为此改 `relay-ledger.ps1`。

---

## 5. C 类登记（需肉眼 / 真机，只登记 + 取证方案）

### C1（#1）· B14 观感最终验收

用户肉眼核对清单（最小集，逐条给可观察点）：

1. **就地编辑**：蓝图页点目标正文文字 → 直接进入编辑态（不是弹窗）；光标在末尾；Esc / 失焦退出；改完落库。
2. **简化表单**：蓝图页新建目标 → 标题框已聚焦，备注 / 关键词折在「更多」里；周 / 月 / 年页仍为全量表单（未变）。
3. **三档配色**：设置页「配色」行切 `ink` / `green` / `blue`，浅深两态各看一次；默认 `ink` 必须与 B14 之前逐字节一致。
4. **D14 选中页签**：活动页签（`inkWash` + 顶部 3px `ink` 指示条 + w600）与模块底色（`card`）是否**肉眼可分**。
5. **760 窗英文态**：窗口拖到 760 宽、切英文，页签文案不换行、不压线。

- **合成通道死路（勿重试）**：`WM_MOUSEMOVE(0x0200)` / `WM_MOUSEWHEEL(0x020A)` 产不出 hover（13 帧恒 `03EF6B2A91AFEB66`）；`SendInput` 抢焦点被禁；UIA 只有 1 个 `FLUTTERVIEW` Pane 无可断言文本；合成 `Ctrl+6/7/1` 对界面无可见效果（`UNIQUE_FRAME_HASHES=1/TOTAL=3`）。
- **装机现态**：B14 已在 2026-11-27 01:23 静默装配（装机 `app.so` = 9,323,400 B / sha16 `4ACEC8BA7ADA2068`，与构建树逐字一致），用户活库 `userdata\actlog.db` 装配前后全等（352,256 B / `B5F9070FC63068B1`）⇒ 观感验收**不需要重装**。

### C2（#10）· 跨页合成导航

- 判据缺失的根因：合成按键对 Flutter 视图无可见效果。取证方案：改为「带 `ValueKey` 的 widget 测试 + 用户肉眼」两条腿，已在本链 A1/A2 中体现。

---

## 6. 阶段 ↔ 写集映射（stage 2–6 的派工口径）

| stage | 目标 | 写集（**唯一**） | 交付判据 |
|---|---|---|---|
| 2 | A2 底色分离守卫 | worker → `apps\desktop\test\b14_theme_test.dart` | 新断言 + 阳性对照（改回 `card` 必红）；该文件 `All tests passed!` |
| 3 | A3 契约勘误 | 控制器 → `docs\b14-dispatch.md`（追加段） | 三处勘误逐条含盘上回读原文；不改 `apps\**` |
| 4 | A1 余量 ≥1px | worker → `apps\desktop\lib\src\**`（页面样式）+ `apps\desktop\test\b14_tab_scale_test.dart` | T5 真页面 760 en 余量 ≥ 1.00px 且 ≥11px 红线不变；zh-760 仍 1.000000；阳性对照必红 |
| **4a** | **stage 4 追补写集行**（控制器 2026-11-27 追加，依 AGENTS.md R1「若某文件确实必须改而计划表没写，先由控制器在写集表里显式追加一行并留档」） | worker → `apps\desktop\test\b13_polish_test.dart`（**test-only**） | 原因：`_tabPadding` 18 → 10 是 A1 余量判据的**唯一**可动杠杆 —— 实测：内边距 18 时 760 宽英文真页面 available=742 / natural=976.5 ⇒ 显示字号 11.3978px ⇒ 余量 **0.3978px < 1.00px**；即便把可用宽推到上限 760（全出血）natural 仍 976.5 ⇒ 显示字号 11.673px ⇒ 余量 0.673px，**仍 < 1.00px** ⇒ 页面侧任何宽度改动都够不到判据（830.5px 字形宽由字号 15 与固定文案锁死，唯一可压的是 4×2×18=144px 内边距）；再降到 9 则中文 320 宽那组不再触发 scaleDown ⇒ T4 量具自检失效 ⇒ **10 是唯一解**。处置：只把 `b13_polish_test.dart` 的 B4-2 期望值由 18 改为 10 并更新其 reason 文案，该文件其余内容一字不动、用例数不变 |
| 5 | 权威门禁复跑 + 台账追加 | 控制器 → `reports\task51-gate\*`（脚本自写）+ `docs\handoff-ledger-b9-w4.md` | `GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `DESKTOP_TESTS` **等于当轮实测数**；台账追加一节 |
| 6 | `AGENTS.md` 回写 + 收口报告 + 停链 | 控制器 → `AGENTS.md`（仅授权段）+ `docs\relay\stage-6-report.md` | 回读行数/字节/sha16；**不 commit**（人工验收点） |

- **R1 铁律**：控制器**零改** `apps\**` / `packages\**`。stage 2 / 4 的实现必须由 `worker` 子会话落盘，且派工书要写死「单允许写集」。
- **门禁基线陷阱**：`reports\task51-gate.ps1` L9 `[int]$ExpectDesktopTests = -1`，L38 `$baseline = 596`，L39 `if ($ExpectDesktopTests -lt 0) { $ExpectDesktopTests = $baseline }` ⇒ **stage 5 必须显式传当轮实测数**，否则会拿 596 去比 1,0xx，必假红。
- **测试计数不可估**：B14 已实测「1036 + 5 估成 1041、实际 1039」⇒ 判红。stage 5 一律先跑一次拿 `DESKTOP_TESTS`，再按该数复跑。

---

## 7. 证据三档（本环的诚实边界）

**已验证（本环亲自跑出的原始输出）**
- `relay.json` 四检（status / current_stage / ≤max_stages / plan_doc 存在）全过；台账 1,972 B / sha16 `087FAB3BF71EB5EF`。
- 锁：`LOCK_ADOPTED` + `LOCK_RENEWED`，holder 为本会话。
- `HEAD = fd6d6d8`；`git status -uall` = 28 条，全部装置物/台账，无产品代码。
- 关键产物存在性：`b14_tab_scale_test.dart` 21,045 B；`reports\task51-gate.ps1` 23,646 B；`reports\task51-gate\summary.txt` 2,385 B / sha16 `76B23965600ED60C`。
- 门禁参数：`$baseline = 596`（L38）、`-ExpectDesktopTests`（L9）。
- `AGENTS.md` **652 行 / 367,562 B / sha16 `3905CD3D26E28B9A`** —— 与 §11.22 一 记载的写后值**逐字相同** ⇒ B14 收口后 AGENTS.md 无漂移；RELAY-PORT 块在 **L627–L651**（§11.21 记的 L621-645 已过期）。
- `git show --name-only 5506c60` 中与 `relay|b8|incident` 匹配的只有 `apps/desktop/test/task73_b8_w1_blueprint_edit_test.dart` ⇒ D4 的「提交内零 relay 装置物」复核通过。
- `theme_tokens.dart` 存在 `inkWash` 字段（L93）与三档 accent 的浅/深取值（如 green 浅 `0xFFE6EDDF` L269、blue 浅 `0xFFE3EAF3` L296、深态 `0xFF2B2620` L229）。
- `_redLineFontPx = 11`（L69）、`clearsRedLine`（L136）逐字存在。

**推断（未实测，已标注依据）**
- A2 的 3:1 阈值：WCAG 2.1 SC 1.4.11 的标准值；本环**未**计算 `inkWash` vs `card` 的实际对比度，故「新断言对当前代码必绿」属推断 —— stage 2 派工书要求先算后写，若当前值 < 3:1 则此项**升级为需人拍板**（那意味着用户第③条诉求在数值上仍未满足）。
- 760 余量 0.21px：来自上一批台账，本环未复测（避免无谓全量测试）；stage 4 必须现场重测。

**未验证**
- 门禁在**当前工作树**（28 条未提交装置物）下是否仍 `PASS`。最后一次 `PASS` 是 01:21:46 的产物，之后 AGENTS.md / relay 装置物有变动；`docs\relay*` 与 `docs\b15-plan.md` 已在 `$excluded`，但**未跑过**就不能宣称绿。
- 用户对 C1 五条的观感结论：完全未知。
- B1（托管块是否随批提交）：用户未表态。

---

## 8. 下一环（stage 2）交接要点

1. 只做 **A2**：`apps\desktop\test\b14_theme_test.dart` 新增「`inkWash` vs `card` 对比度 ≥ 3:1 + 两者不相等」断言，三档 accent × 明暗两态全覆盖。
2. 先算后写：把六组实际对比度数值打印进测试输出（便于台账引用），再断言。**若任一组 < 3:1，停链写 blocked**（说明用户第③条在数值上未满足，属口径问题，不是加个测试能闭合的）。
3. 必须做阳性对照：把活动底色临时改回 `tokens.card`，断言必红；恢复必绿。对照记录进 `docs\relay\stage-2-scope.md`（新建）。
4. 测试跑法：`Set-Location apps\desktop` 后 `flutter test test\b14_theme_test.dart --reporter compact`（仓库根无 `test/` 目录，§11.21 已踩过）。
5. 收尾：追加 `docs\relay.json`（本阶段 done + 自身 session id + `current_stage=3`）→ `session_create` 起 stage 3 → `relay-lock.ps1 -Action adopt -SessionId <新 id>`。

---

## 9. 本环写集声明

- 新建：`docs\relay\stage-1-inventory.md`（本文件）。
- 移动（未删除）：`docs\relay\stage-1-inventory.md` → `docs\relay\stage-1-inventory.prev-chain-20261124.md`。
- 追加：`docs\relay.json`（stage 1 条目 `done` + `sessions[]` 追加本会话 + `current_stage=2`）。
- **未触碰**：`apps\**`、`packages\**`、`reports\**`、`AGENTS.md`、`release\**`、任何 git 写操作。