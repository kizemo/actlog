# Relay Stage 4 · A1「760 宽英文真页面 11px 红线余量 ≥ 1.00px」· 收口报告

- **环次**：stage 4 / `max_stages = 6`（`docs\relay.json`）
- **标题**：`b14-760-margin`（台账项 **A1** = `docs\relay\stage-1-inventory.md` §2 第 2 行 → §3「A1（#2）」）
- **控制器会话**：`mvs_56fced0736fe474e85b7e54b6430de7c`
- **HEAD**：`1b42e7cee219bae01cc099244813055a5e59d91c`（本环**未做任何 git 写操作**）
- **结论**：**判据达成**。英文真页面 760 宽实测余量 **1.1973px ≥ 1.00px**；11px 红线逐字节未动；中文 760 缩放仍为 **1.000000**；新增余量断言经阳性对照证明有鉴别力（红 → 绿）；desktop 全量 **1041 例全绿**。

---

## 1. 目标与逐条判据（A1 原文 → 本环实测）

| # | 判据（`stage-1-inventory.md` §3 A1 / `stage-4-prompt.md`） | 本环实测 | 判定 |
|---|---|---|---|
| 1 | 真实页面 760 宽**英文态**显示字号 ≥ 12.00px，即相对 11px 红线的**余量 ≥ 1.00px** | T6 `group=page-760-en`：`display=12.20`、`margin=1.1973` | ✅ |
| 2 | **11px 红线不得放宽**；`_redLineFontPx = 11` 与 `clearsRedLine` 逐字节不变 | `b14_tab_scale_test.dart:81` `_redLineFontPx = 11`、`:167` `clearsRedLine => displayFontSize >= _redLineFontPx - 1e-9` 均**未出现在该文件 diff 的删除行里**（见 §6） | ✅ |
| 3 | 中文态 760 缩放**保持 1.000000**，不得为救英文把中文推过红线 | T1 `group=zh-760`：`scale=1.000000`、`margin=4.0000` | ✅ |
| 4 | 既有的 `displayFontSize >= 11.0` 对余量**无鉴别力**，必须新增一条 `margin ≥ 1.0` 断言 | 新增 `_requiredMarginPx = 1.0`（`:92`）+ `marginPx` getter（`:164`）+ T3（`:462`）/ T6（`:569`）各一条断言 | ✅ |
| 5 | **阳性对照必红**：临时把标签水平内边距加回去，新断言必须转红；恢复后必须转绿 | 见 §5：T3 `Actual: <0.6743471582181257>` / T6 `Actual: <0.39784946236559016>` 转红，且**旧的 ≥11px 断言同时仍 PASS**；恢复后 `+6: All tests passed!` | ✅ |
| 6 | 测试改动与产品改动**同阶段原子落地**，不留红测试树 | 本环结束时 desktop 全量 `+1041: All tests passed!`（控制器独立复跑，见 §4） | ✅ |
| 7 | `git status --porcelain -uall` 下 `packages\**` / `reports\**` / `release\**` **无任何改动** | 该三项输出为**空** | ✅ |

---

## 2. 根因与「唯一解」的算术

英文态 760 宽真页面的四个档位标签，**自然宽**（`FittedBox` 的 child 自然尺寸）由两部分构成：

- **字形宽 830.5px**：55 个字形 × 15.1px，由**字号 15**（`_tabFontSize`，B13 已定死）与**固定文案**决定 ⇒ **不可压**。
- **标签左右内边距合计 4 × 2 × 18 = 144px**：由 `_tabPadding` 决定 ⇒ **唯一可压的杠杆**。

`scale = available / natural`，`display = 15 × scale`，`margin = display − 11`。

**封顶论证（证明页面侧宽度改动够不到判据）**：即便把可用宽推到理论上限 760（全出血：零卡片 padding、零标签条 inset），`natural` 仍是 976.5 ⇒ `display = 15 × 760/976.5 = 11.6743px` ⇒ 余量 **0.6743px < 1.00px** ⇒ **任何页面宽度侧的改动都救不了**，必须动内边距。

**10 是硬下限**：再降到 9，中文 320 宽那组（natural 323.6 / available 320）就不再触发 `scaleDown` ⇒ `b14_tab_scale_test.dart` 的 **T4 量具自检失效**（那组靠 `scale = 0.988875 < 1` 证明量具本身在按 `scaleDown` 语义工作）。

**因此唯一解 = 三处内边距同时收紧**（自然宽 976.5 → 912.5，可用宽 730.0 → 742.0）：

| 位置 | 改前 | 改后 | 作用 |
|---|---|---|---|
| `goal_blueprint_matrix.dart:198` `_tabPadding` | 18 | **10** | 自然宽 −64px（4 标签 × 2 侧 × 8px） |
| `goal_blueprint_matrix.dart:474` 标签条 `EdgeInsets.only(left:)` | 4 | **0** | 可用宽 +4px |
| `goals_blueprint_page.dart:690` `_GoalCard` `EdgeInsets.all()` | 12 | **8** | 可用宽 +8px |

`scale = 742 / 912.5 = 0.813151` ⇒ `display = 15 × 0.813151 = 12.1973px` ⇒ 余量 `12.1973 − 11 = 1.1973px` ✅。

---

## 3. 改动清单与指纹（改动前 = `HEAD`，改动后 = 本环落盘态，逐字节回读）

| 文件 | 改动前（HEAD） | 改动后（工作树） | 写集行 |
|---|---|---|---|
| `apps\desktop\lib\src\widgets\goal_blueprint_matrix.dart` | 50052 B / 1157 行 / sha16 `0F99C0C569AA3981` | **51092 B / 1171 行 / sha16 `C461AE96CCAD0605`** | 4 |
| `apps\desktop\lib\src\pages\goals_blueprint_page.dart` | 25969 B / 713 行 / sha16 `E21B2DD1B2A1A0EE` | **26150 B / 715 行 / sha16 `D5DD0A0FE6238B2E`** | 4 |
| `apps\desktop\test\b14_tab_scale_test.dart` | 21045 B / 526 行 / sha16 `28E2160B3B9F6D4C` | **24223 B / 575 行 / sha16 `377934AD63238A15`** | 4 |
| `apps\desktop\test\b13_polish_test.dart` | 21479 B / 568 行 / sha16 `517554FFB3817770` | **22300 B / 577 行 / sha16 `FCC5A9EC5DBB7988`** | **4a**（+ **4b** 注释对齐） |

> 指纹回读方法：字节数与 SHA-256 由 `Get-Item` / `Get-FileHash` 当场取盘上产物；改动前的对照值由 `git cat-file blob HEAD:<path>` 取 git 对象库原始字节重算，并以 `git cat-file -s` 声明字节数做**自校验**（4/4 `MATCH`）。
> `b14_tab_scale_test.dart` 末行**无 trailing newline**（HEAD 与工作树末字节同为 `0x7D`）—— 与改动前一致，未被引入。

### 3.1 写集行 4a（控制器依 AGENTS.md R1 追补，留档于 `stage-1-inventory.md` §6）

`apps\desktop\test\b13_polish_test.dart` 的 `B4-2` 把标签水平内边距**钉死为 18** ⇒ `_tabPadding` 由 18 改 10 后**必然转红**（worker 全量实测 `+1040 -1`，唯一红点即该断言）。故由控制器在写集表显式追加 4a 行授权同一 worker 重钉为 10，**该文件其余内容一字不动、用例数不变**（该文件仍报 `+12`）。

### 3.2 写集行 4b（控制器二次追补）

worker 首轮交付后，控制器全仓扫描注释，发现 **2 处注释与盘上值矛盾**（代码本身正确）：`b13_polish_test.dart:11` 头部清单仍写「水平内边距 18」；`goal_blueprint_matrix.dart:535` 仍写「B13 第 2 条：水平内边距 10 → 18」。经 4b 行授权，worker 只改这 2 行注释并复跑全绿。**注释与盘上值现已一致。**

> 保留项：`goal_blueprint_matrix.dart:186` 仍记「B13 第 2 条：10 → 18」—— 这是**历史陈述**，其后紧跟 B14 段（18 → 10 的推导），全文不与盘上值矛盾，故不改。

---

## 4. 控制器独立验收（**控制器自己跑**，不采信 worker 自报）

### 4.1 desktop 全量套件（控制器本机复跑）

- 产物：`docs\relay\stage-4-full-suite.log`（298968 B / sha16 `07CB673B34AB0F06`）
- 结论字段（逐字）：**`01:44 +1041: All tests passed!`**
- 日志内 `Some tests failed` / `FAILED` / `Expected:` / `Actual:` 匹配数：**0**
- ⇒ **当轮实测 DESKTOP 用例数 = 1041**（stage 5 的 `-ExpectDesktopTests` 必须用这个数）

### 4.2 `flutter analyze`（控制器本机复跑）

- 产物：`docs\relay\stage-4-analyze.log`
- 结论字段（逐字）：**`No issues found! (ran in 4.7s)`**

### 4.3 本轮 B14 量具读数（控制器自己那次全量跑出的 `[B14-TAB-SCALE]` 行，逐字）

```
group=zh-760      window=760.0  strip=760.0 available=760.0 natural=323.6 scale=1.000000 scaleY=1.000000 expected=1.000000 font=15.00 display=15.00 requiredScale=0.733333 criticalAvailable=237.3 redLine=11.00 margin=4.0000 verdict=PASS
group=zh-1440     window=1440.0 strip=1440.0 available=1440.0 natural=323.6 scale=1.000000 scaleY=1.000000 expected=1.000000 font=15.00 display=15.00 requiredScale=0.733333 criticalAvailable=237.3 redLine=11.00 margin=4.0000 verdict=PASS
group=en-760      window=760.0  strip=760.0 available=760.0 natural=912.5 scale=0.832877 scaleY=0.832877 expected=0.832877 font=15.00 display=12.49 requiredScale=0.733333 criticalAvailable=669.2 redLine=11.00 margin=1.4932 verdict=PASS
group=zh-320      window=320.0  strip=320.0 available=320.0 natural=323.6 scale=0.988875 scaleY=0.988875 expected=0.988875 font=15.00 display=14.83 requiredScale=0.733333 criticalAvailable=237.3 redLine=11.00 margin=3.8331 verdict=PASS
group=page-760    window=760.0  strip=742.0 available=742.0 natural=323.6 scale=1.000000 scaleY=1.000000 expected=1.000000 font=15.00 display=15.00 requiredScale=0.733333 criticalAvailable=237.3 redLine=11.00 margin=4.0000 verdict=PASS
group=page-760-en window=760.0  strip=742.0 available=742.0 natural=912.5 scale=0.813151 scaleY=0.813151 expected=0.813151 font=15.00 display=12.20 requiredScale=0.733333 criticalAvailable=669.2 redLine=11.00 margin=1.1973 verdict=PASS
```

- **T6（`page-760-en`）= 验收落点**：`display=12.20`、`margin=1.1973`、`verdict=PASS`
- **T1（`zh-760`）= 1.000000**（中文未被推过红线）
- **T4（`zh-320`）= 0.988875 < 1** ⇒ **量具自检仍然有效**（确实触发了 `scaleDown`，两条独立路径读数一致）

### 4.4 越界检查

`git -C F:\soft\00selfmade\practilog status --porcelain -- packages reports release` ⇒ **输出为空**（零改动）。`HEAD` 全程未变（`1b42e7cee219bae01cc099244813055a5e59d91c`），**无 commit / push / tag / stash / checkout**。

---

## 5. 阳性对照（红 → 绿）—— 新断言的鉴别力证明

由 **worker** 执行（R1：控制器不得自行改 `apps\**`），控制器以「worker 报告的运行时读数 + 控制器独立算术复核 + 控制器独立复跑」三方对齐验收。

| 步骤 | `_tabPadding` | T3（`en-760`） | T6（`page-760-en`） | 旧的 `displayFontSize >= 11.0` |
|---|---|---|---|---|
| 改动前基线 | 18 | 余量 0.21px | 余量 0.21px | PASS（**对余量无鉴别力**） |
| **阳性对照：临时改回 18** | 18 | **红**：`Actual: <0.6743471582181257>` | **红**：`Actual: <0.39784946236559016>` | **仍 PASS**（display 11.67 / 11.40）⇒ 证明旧断言无鉴别力 |
| **恢复 10** | 10 | **绿**：`margin=1.4932` | **绿**：`margin=1.1973` | PASS |

控制器**独立算术复核**（不依赖 worker 自报）：
- T6：natural 976.5 → 742/976.5 = 0.759854 ⇒ display 11.3978 ⇒ 余量 **0.3978px** ⇒ 与 worker 实测 `0.39784946236559016` 一致（尾差来自打印时 natural 保留 1 位小数）。
- T3：760/976.5 = 0.778289 ⇒ display 11.6743 ⇒ 余量 **0.6743px** ⇒ 与 worker 实测 `0.6743471582181257` 一致。
- 恢复后：natural 912.5、available 742 ⇒ 0.813151 ⇒ display 12.1973 ⇒ 余量 **1.1973px** ⇒ 与控制器自己跑出的 `margin=1.1973` 一致。

⇒ **新断言确有鉴别力**：内边距一改回就转红，恢复就转绿。

---

## 6. 「11px 红线逐字节未动」的证明

`git diff -U0 -- apps/desktop/test/b14_tab_scale_test.dart` 中，命中 `redLine|clearsRedLine|_redLineFontPx|requiredMargin|marginPx` 的行**全部是新增行 `+`**（新增的余量判据代码与引用红线的注释），**没有任何一行以 `-` 开头** ⇒ `_redLineFontPx = 11`（现 `:81`）与 `clearsRedLine`（现 `:167`）的**原有行未被删除或修改**。

盘上现值（回读）：
- `b14_tab_scale_test.dart:81` → `const double _redLineFontPx = 11;`
- `b14_tab_scale_test.dart:167` → `bool get clearsRedLine => displayFontSize >= _redLineFontPx - 1e-9;`
- `b14_tab_scale_test.dart:92` → `const double _requiredMarginPx = 1.0;`（**新增**判据，红线仍是 11px）

---

## 7. 诚实边界（三档）

**已验证（控制器本机亲跑）**
- desktop 全量 `+1041: All tests passed!`（日志 298968 B / sha16 `07CB673B34AB0F06`）。
- `flutter analyze` → `No issues found! (ran in 4.7s)`。
- T6 余量 1.1973px、T1 zh-760 = 1.000000、T3 余量 1.4932px、T4 = 0.988875（本轮 `[B14-TAB-SCALE]` 原始行）。
- 四个交付文件的字节数 / 行数 / sha16（改动前取自 `git cat-file` 并以 `cat-file -s` 自校验，4/4 MATCH）。
- 红线两行未被 diff 删除。
- `packages` / `reports` / `release` 零改动；HEAD 未变；无 git 写操作。
- 阳性对照的红/绿数值（worker 运行时读数 + 控制器独立算术复核，与控制器自己复跑的绿态读数三方一致）。

**推断（已标注依据，未实测）**
- 「可用宽封顶 760 时余量仍只有 0.6743px < 1.00px」—— 由算术推出（natural 976.5 是实测值），非独立实测。
- 「`_tabPadding = 9` 会让中文 320 组不再触发 scaleDown」—— 由 natural 323.6 > 320 的算术关系推出；本环未把 9 实测一遍（改回 18 的实测旁证了「内边距越大余量越小」的方向）。

**未验证**
- **视觉观感**：标签水平内边距 18 → 10、标签条左 inset 4 → 0、卡片内边距 12 → 8 ⇒ 四档标签在宽视口下更紧凑。**用户尚未肉眼验收**（台账 C1），本环**未打包安装器**。
- 跨屏 DPI / 系统缩放下的观感。
- `docs\b14-dispatch.md` 契约里「衬线 12px」「四列」等旧数值**仍是文档瑕疵**（stage 3 已裁定为文档问题，**产品代码 15px / 三列为准**）；本环**未改产品代码去凑文档**，也未再动该文件。

---

## 8. 未闭合 / 移交下一环

| 项 | 归属 | 移交方式 |
|---|---|---|
| **B14 观感最终验收**（用户肉眼） | 台账 C1（需人看） | 仍挂账，见 `stage-1-inventory.md` §5 C1 清单；本环**不假装闭合** |
| **权威门禁复跑 + 台账追加** | **stage 5** | 写集 `reports\task51-gate\*` + `docs\handoff-ledger-b9-w4.md` 追加一节；派工书 `docs\relay\stage-5-prompt.md` |
| **`AGENTS.md` 回写 + 收口报告 + 停链** | **stage 6** | 写集 `AGENTS.md`（仅授权段）+ `docs\relay\stage-6-report.md`；**不 commit**（人工验收点） |
| 标签内边距收紧后的观感 | C1 | 若用户验收不通过，需回滚 `_tabPadding` 10 → 18 并改回 `b13` B4-2 期望值（**会重新跌回 0.21px 余量**，与 A1 判据冲突）—— 属取舍，需人拍板 |

**stage 5 的硬约束（写进派工书）**：`reports\task51-gate.ps1` 不显式传 `-ExpectDesktopTests` 会回落到历史常量 **596** ⇒ **必假红**。本环当轮实测数为 **1041**，stage 5 必须**先跑一次拿当轮 `DESKTOP_TESTS`，再按该数复跑**，且 `DESKTOP_TESTS` 必须等于**同一次跑**里的计数。

---

## 9. 证据路径（全部在 `F:\soft\00selfmade\practilog` 内）

| 产物 | 路径 |
|---|---|
| 本报告 | `docs\relay\stage-4-report.md` |
| 控制器全量套件日志 | `docs\relay\stage-4-full-suite.log`（298968 B / sha16 `07CB673B34AB0F06`） |
| 控制器 analyze 日志 | `docs\relay\stage-4-analyze.log` |
| 写集表（含 4a / 4b 追补行） | `docs\relay\stage-1-inventory.md` §6 |
| stage 4 派工书 | `docs\relay\stage-4-prompt.md` |
| stage 5 派工书 | `docs\relay\stage-5-prompt.md` |
| 状态机 | `docs\relay.json` |
| 锁脚本 | `docs\relay\relay-lock.ps1` |
| 契约（含 stage 3 勘误段） | `docs\b14-dispatch.md` |
| 计划 | `docs\b15-plan.md` |

> 本环**未删任何文件**；测试缓存一律 `Rename-Item` 改名挪走（`build_stale_*`）。
