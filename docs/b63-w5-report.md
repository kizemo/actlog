# B63 · W5 复盘（G4）收口报告

- 日期：2026-12-07
- 角色：控制器（验证-only 接管；W5 实现 worker `bg_80f37889` 撞 Token Plan 2056 额度墙 failed，代码死前已落盘）
- 会话：`mvs_90f8fa714e3b41688aa327006097ff32`
- 派工书：`docs\b63-w5-brief.md`（20,376 B／sha16 `06646CE5B6A55837`／300 行）
- 交接书：`docs\b63-w5-handoff.md`（24,875 B／sha16 `A261E2CD9FAC17D7`／194 行）
- 基线提交：`d1c3e09e9df615c0228a0ff46d3508deb79b8064`（B62 收口，父 `53256e938e2363b27e2beb172e31a1f7cd4bd246`）
- 体例参照：`docs\b63-w4b-report.md`（316 行）

> 本报告所有数字均为盘上回读实测值（证据 dump `reports\b63-android\w5_report_evidence3.txt` 784 行＋本轮二进制安全指纹复核）。
> 行数口径统一 `splitlines()`。设备 results 中文标签被 ASCII 渲染成 `?`，逐字引用并注明口径，语义由 DB marker 兜底。
> 报告禁止 `___xxx___` 占位符（brief §6 第 7 条），本文件无占位符。

---

## 0. 额度接管始末

W5 实现 worker `bg_80f37889-7adb-46a3-a95c-37798815e50c` 在跑动中撞 Token Plan 用量上限 failed（错误码 2056：「已达到 Token Plan 用量上限：请升级 Token Plan 套餐或购买积分补充用量」）。**代码在 worker 死前已全部落盘**（6 文件写集指纹见 §2，与 brief 写集一致）。控制器按 W4 先例做**验证-only 接管**：不重写产品代码，只跑门禁、构 APK、跑设备正/负控、修装置脚本 bug、写本报告。

子代理模型口径本轮实证：显式 `model="MiniMax-M3"` 被运行时拒绝（须 provider/model 语法，不得猜键重试，见 `bg_0557525a` failed）；**省略 model 参数＝继承主会话模型**，B65 盘点 worker `bg_841c9162` 以此成功跑完 40+ 分钟未撞额度墙。后续 B65 实现派工沿用省略 model 口径。

---

## 1. 验收判据①–⑪结论表（brief §7 逐条核）

| 判据 | 内容（brief §7 摘要） | 实测证据 | 结论 |
|---|---|---|---|
| ① | `mobile_data.dart` `StandupBuilder.build` ≥1 命中；`import '../providers_p1.dart'` 0 命中 | `StandupBuilder` 4 命中；`import providers_p1` 0 命中（providers_p1 仅 4 处注释提及 L285/291/325/350，复用桌面晨定计划构建逻辑不 import 桌面 providers）；设备 D3_standup_sections PASS 佐证运行时生效 | PASS |
| ② | `mobile_review_sheet.dart` `saveReview` ≥1；`ReviewDraft` 的 controllable/uncontrollable 取当日行原值（非恒空串） | L131 `await repo.saveReview(logId, _draft)`；L109 `ReviewDraft get _draft => ReviewDraft(`；L113 `controllable: _log?.controllable ?? ''`；L114 `uncontrollable: _log?.uncontrollable ?? ''`（取当日行原值）；防抖 L137 Timer 700ms、L142/L153 `unawaited(_persistTo(...))`、L147 dispose flush | PASS |
| ③ | `mobile_more_tab.dart` 有复盘入口（开弹层），非占位/Toast | `Toast_lines=0`；L66 `key: const ValueKey<String>('mobile-more-review-entry')`；L68 `showModalBottomSheet<void>(`；L71 `builder: ... => const MobileReviewSheet()`；L74 `child: Text(t.mobileReviewOpen)` | PASS |
| ④ | 晚复盘三段标题走 l10n（复用 `todayReviewFieldLearn\|Good\|Improve`），0 处硬编码中文 | abstract getter L142/145/148/151/154/157；zh L393 '学到了什么'/L401 '做得好'/L409 '待改进'（＋Hint L397/405/413）；en L623 'What I learned'/L629 'What went well'/L635（＋Hint L626/632/638）；CJK noncomment：sheet=0／more_tab=0／mobile_data=0（mobile_strings noncomment=271 是 l10n 源预期） | PASS |
| ⑤ | 移动端 0 处直接 INSERT `day_log`（只走仓储） | `MOBILE_DART_COUNT=23`；`DIRECT_INSERT_DAY_LOG=0` | PASS |
| ⑥ | 门禁 `summary.txt`：VIOLATIONS=0、OUT_OF_SET=0、desktop 精确等值、四包 analyze 逐字 | 见 §3：VIOLATIONS=0／OUT_OF_SET=0／DESKTOP_TESTS=1589=EXPECTED／四包 ANALYZE=VERBATIM | PASS |
| ⑦ | 正控：弹层可开、三段写入重启仍在（库可读给 day_log 原文）、晨定计划三段有内容 | D2_sheet_opens PASS／D4_review_writes PASS（day_log row 原文）／D6_restart_keeps PASS／D3_standup_sections PASS；14/14 全绿，见 §4 | PASS |
| ⑧ | 负控：W4b 冻结包装上后「更多」tab 没有复盘入口（坏样本红） | D1_more_entry FAIL `entry_boxes=[]`（靶＝w4b-204139 冻结包），见 §4 | PASS（结构性红） |
| ⑨ | 鉴别力：好样本绿且坏样本红；0 命中≠生效 | 正控 14/14 绿（PY_EXIT=0）＋负控 D1 红（PY_EXIT=1）；负控 early-return 证明判据真的探到被测对象 | PASS |
| ⑩ | `docs\b63-plan.md` §4 W5 复选框由控制器打勾（R6），worker 不碰 | 本报告落盘后 P5 由控制器打勾 L82（P3＝W5）；worker 全程未碰复选框 | P5 执行（控制器） |
| ⑪ | 本棒不做 commit/push（R3＋待用户当轮授权） | W5 棒零 git 写（HEAD 仍 d1c3e09、AHEAD=0）；P5 收口 commit/push 有用户当轮授权（排除 fLog*／b64*），属另一棒不属本棒 | PASS |

> 注意区分两个「⑥」：brief §7 判据⑥＝**门禁**（PASS）；b63-plan 共同出口判据⑥＝**用户真机确认**（仍挂账，见 §7）。AGENTS.md §7 W4 行「待用户真机确认判据⑥」指后者。

---

## 2. 写集指纹（6 文件，盘上回读，splitlines 口径）

| 文件 | 字节 | sha256 前 16 | 行 |
|---|---|---|---|
| `apps\desktop\lib\src\mobile\mobile_review_sheet.dart` | 15,817 | C520BC868134C0A9 | 447 |
| `apps\desktop\lib\src\mobile\mobile_more_tab.dart` | 2,988 | 181175AEF98AA96F | 79 |
| `apps\desktop\lib\src\mobile\mobile_data.dart` | 15,938 | 3BF4C58A92CD6A02 | 365 |
| `apps\desktop\lib\src\mobile\mobile_strings.dart` | 37,356 | F43307C24471A918 | 981 |
| `apps\desktop\test\b63_mobile_review_test.dart` | 15,107 | B27EFC1ED119F8A3 | 434 |
| `reports\b63-android\w5-run-gate.ps1` | 2,860 | 94BDBC1EB2C9DD6C | 59 |

写集与 brief 声明一致，门禁 `OUT_OF_SET=0` 坐实无偏离。新增测试 10 例＝8 `testWidgets`＋2 plain `test()`（L406 '计划行映射保号：象限与 ABC 原样带过'、L427 '新增文案中英确实不同（不是单语硬编码）'）⇒ 1579（W4b 基线）＋10＝1589。

---

## 3. 门禁（两轮，终值 PASS 1589）

### 3.1 轮次表

| 轮 | 任务 ID | 期望 | 实测 | 判定 | 存档 |
|---|---|---|---|---|---|
| 1 | `bg_912c57a9` | 1587（误设：只数 testWidgets） | 1589 | FAIL（期望≠实测） | **被第 2 轮复跑覆盖**（summary.txt 刷新），FAIL 证据仅存任务记录＋wrapper 注释 |
| 2 | `bg_33c255da` | 1589（订正：8 testWidgets＋2 plain test） | 1589 | PASS | `reports\task51-gate\summary.txt`（活体）＋`w5-gate1.out.txt`（第 2 轮 stdout） |

**期望订正依据**（`w5-run-gate.ps1` L36–38 逐字）：

```text
ExpectDesktopTests 1589 = W4b baseline 1579 + 10 new W5 cases
(8 testWidgets + 2 plain test() at L406/L427 in the review test;
gate run1 measured 1589, controller's testWidgets-only 1587 was wrong)
```

**存档覆盖如实记**：第 1 轮 FAIL 的 summary.txt 被第 2 轮复跑覆盖（done.txt `SUMMARY_REFRESHED=True`），盘上已无第 1 轮 FAIL 存档。这是装置复跑机制的既有行为（summary.txt 是活体单文件），本报告如实记录，不追溯补造存档。

### 3.2 活体 PASS 记录＝`summary.txt`（订正 WH §6.3 措辞）

**`reports\task51-gate\w5-gate2-summary.txt` 盘上不存在（MISSING 实证）。** WH §6.3 原文提「summary.txt＋w5-gate2-summary.txt」属措辞误；活体 PASS 记录就是 `summary.txt` 本身（第 2 轮刷新）。本报告引 `summary.txt`。

`summary.txt`：5,398 B／sha16 `15F205F653265926`／147 行。关键行逐字：

```text
GATE_VERDICT=PASS                                  (L11)
GATE_FAILURES=0                                    (L12)
DESKTOP_TESTS=1589                                 (L13)
DESKTOP_TEST_ATTEMPTS=1                            (L14)
DESKTOP_TEST_RETRY=NONE                            (L15)
DESKTOP_BASELINE=1401                              (L16)
DESKTOP_DELTA=188                                  (L17)
DESKTOP_EXPECTED=1589                              (L18)
CORE_DATA_TESTS=363                                (L19)
CORE_DB_TESTS=177                                  (L20)
CORE_DOMAIN_TESTS=94                               (L21)
（四包 ANALYZE=VERBATIM，L22–25，逐字 No issues found!）
VIOLATIONS=0                                       (L26)
OUT_OF_SET=0                                       (L27)
GATE_EXCLUDED=8                                    (L28)
STATUS_LINES=55                                    (L37)
HEAD=d1c3e09                                       (L38)
AHEAD=0                                            (L39)
GIT_EXIT=0                                         (L40)
PS1_ASCII_VIOLATIONS=0                             (L51)
SITE_VERSION_CHECK=PASS                            (L99)
FP_PLAN=2026-11-07-b1-flutter-implementation.md|687890|3E84FD8BAADF9907   (L155)
RUN_AT=2026-12-07 22:03:39                         (L157)
```

PS1 扫描：`PS1_SCAN_EXIT=0`／`PS1_MODE=Check`／`PS1_SCANNED=752`／`PS1_NON_ASCII_TOTAL=62`／`PS1_ASCII_CLEAN=690`／`PS1_NEW_NON_ASCII=0`／`PS1_ASCII_FLIPPED=0`／`PS1_RESOLVED=0`／`PS1_CHANGED_SAME_FLAG=1`／`PS1_MISSING_FROM_BASELINE=0`／`PS1_ASCII_VIOLATIONS=0`（L41–51）；`PS1_BASELINE_SHA16=5247D49A400CC3F9`（L53）。

### 3.3 wrapper 执行证据

`w5-run-gate.ps1`（59 行）：L28–33＝跑前 `Rename-Item` 挪走 `apps\desktop\build\test_cache\build`（→`build_moved_w5_`＋stamp，不删，避 OS Error 183）；L42–45＝`Start-Process` 真实 pwsh exe＋`task51-gate.ps1 -ExpectDesktopTests 1589`。

- `w5-gate1.done.txt`（6 行逐字）：`GATE_START=2026-12-07T21:57:44.2325626+08:00`／`GATE_END=2026-12-07T22:03:39.8312795+08:00`／`GATE_EXIT=0`／`SUMMARY_MTIME_BEFORE=2026-12-07T13:55:10.6136375Z`／`SUMMARY_MTIME_AFTER=2026-12-07T14:03:39.7375404Z`／`SUMMARY_REFRESHED=True`。
- `w5-gate1.wait.txt`：`BUSY_AFTER_WAIT=0`（门禁与 flutter build 未并行）。
- `w5-gate1.err.txt`：0 B／sha16 `E3B0C44298FC1C14`（空）。
- `w5-gate1.out.txt`：6,092 B／sha16 `B3C2D543C148450F`／157 行＝第 2 轮 stdout（L11 PASS、L13 1589）。

---

## 4. 设备正/负控（模拟器 emulator-5554，鉴别力闭环）

### 4.1 D2 装置根因修复始末（修装置不改产品）

正控首跑（`bg_2b7d9f55`）D2_sheet_opens 红。按 systematic-debugging 四阶段定案：**装置 bug，非产品 bug**——旧定位器靠 label 文本匹配找复盘输入框，但产品用裸 `labelText` 字段（无独立 label widget），匹配天然失效。补丁 v2（`w5_patch_locator.py`，186 行）改装置为**结构化定位**：精确「复盘」锚＋其下方恰 3 个 EditText 按 top 排序取 field#0/1/2；D4/D5 逐列 DB marker 断言兜底顺序鉴别力。**产品代码零改动**（写集指纹 §2 与首跑前一致）。

装置指纹（盘上回读）：

| 文件 | 字节 | sha16 | 行 |
|---|---|---|---|
| `reports\b63-android\b63_device_accept_w5.py`（现行） | 21,511 | A1591528902EAF70 | 542 |
| `reports\b63-android\b63_device_accept_w5.py.bak-pre-locator`（修前备份） | 20,531 | BC5FF8830F866B0D | 519 |
| `reports\b63-android\w5_patch_locator.py`（补丁脚本） | 7,713 | BEA7C16E86FEC470 | 186 |

守卫计数：`find_field_lines=0`／`find_review_fields_lines=4`（旧失效函数已清零，新结构化函数 4 处）。本轮再证一致。

### 4.2 正控 14/14 全绿（`bg_33fac794` succeeded，PY_EXIT=0）

results：`reports\b63-android\w5-device-pos\w5-results.txt`（1,210 B／sha16 `8C86AB9FB4BE6470`／14 行，TAB 分隔）。逐字：

```text
D0_install	PASS	apk=app-arm64-v8a-release-b63w5-20261207-220806.apk
D0b_db_access	PASS	serial=emulator-5554 db_path=/data/data/com.practilog.actlog/files/actlog.db
D0c_device_today	PASS	today=2026-12-07
D0d_seed_plan	PASS	yesterday=2026-12-06 today=2026-12-07
D1_more_entry	PASS	err=None entry_boxes=[(42, 674, 1038, 800)]
D2_sheet_opens	PASS	title=True field_indices=[0, 1, 2]
D3_standup_sections	PASS	sections={'????': 1, '????': 1, '???': 1} seeded_highlight=2
D4_review_writes	PASS	typed={'?????': "True/field#0='W5L01'", '???': "True/field#1='W5G02'", '???': "True/field#2='W5I03'"} row={'learning': 'W5L01', 'good': 'W5G02', 'improve': 'W5I03', 'controllable': '', 'uncontrollable': ''}
D5a_legacy_seed	PASS	row={'learning': 'W5L01', 'good': 'W5G02', 'improve': 'W5I03', 'controllable': 'W5CTRL', 'uncontrollable': 'W5UNCTRL'}
D5_legacy_columns	PASS	typed=True/field#0='W5L05' row={'learning': 'W5L05', 'good': 'W5G02', 'improve': 'W5I03', 'controllable': 'W5CTRL', 'uncontrollable': 'W5UNCTRL'}
D6_restart_keeps	PASS	err=None marker=W5L05 where='W5L05'
D7a_fs200_entry	PASS	entry_boxes=[(42, 674, 1038, 800)]
D7b_fs200_sheet	PASS	scale=2.0
D7c_fs200_alive	PASS	app still in the foreground
```

任务 stdout 末行 `W5 DEVICE ACCEPT: PASS (14 criteria)`、`PY_EXIT=0`、`FONT_SCALE_RESTORED=1.0`（出自任务 stdout，不在 results 文件内）。

> `?` 口径：results 文件以 ASCII 落盘，中文标签（「复盘」「学到了什么」等）渲染成 `?`，逐字引用如上；语义由 DB marker（W5L01/W5G02/W5I03/W5CTRL/W5UNCTRL/W5L05）兜底，D4/D5 的 `row={...}` 是 day_log 库原文，证明三段＋legacy 两列真实写入。D5 证明 legacy controllable/uncontrollable 列在复盘保存后**不被清空**（取当日行原值，判据②运行时坐实）。D7a–c 证明 200% 字号下弹层不 overflow、app 仍前台。

正控证据目录 `w5-device-pos\`：32 项（30 xml＋`dump-texts.txt` 8,205 B/C1551AB4F6B99349/102 行＋`w5-results.txt`）。

### 4.3 负控结构性红（`bg_5ada1bd2` failed＝预期，PY_EXIT=1）

靶＝W4b 冻结包 `app-arm64-v8a-release-b63w4b-20261207_204139.apk`（40,869,309 B／sha16 `0CCC3570A2F2092B`，无复盘入口的坏样本）。

results：`reports\b63-android\w5-device-neg\w5-results.txt`（309 B／sha16 `651FEBD4AC78A888`／5 行）。逐字：

```text
D0_install	PASS	apk=app-arm64-v8a-release-b63w4b-20261207_204139.apk
D0b_db_access	PASS	serial=emulator-5554 db_path=/data/data/com.practilog.actlog/files/actlog.db
D0c_device_today	PASS	today=2026-12-07
D0d_seed_plan	PASS	yesterday=2026-12-06 today=2026-12-07
D1_more_entry	FAIL	err=None entry_boxes=[]
```

任务 stdout 末行 `W5 DEVICE ACCEPT: FAIL (1 criterion/criteria not PASS)`、`PY_EXIT=1`、`FONT_SCALE_RESTORED=1.0`。D1 红后 early-return，D2 及以后未执行＝**结构性红**（与 W4b 先例体例一致）。`PY_EXIT=1`／任务 failed 均是预期，非事故。

负控证据目录 `w5-device-neg\`：3 项（2 xml＋`w5-results.txt`）。

### 4.4 鉴别力结论

好样本（w5 包）14/14 绿＋坏样本（w4b 冻结包）D1 红 ⇒ 判据有鉴别力（brief 判据⑨）。负控 `entry_boxes=[]` 证明探针真的枚举了「更多」tab 控件并确认复盘入口不存在，不是 0 命中假绿。

---

## 5. arm64 取证包（R3：不进 release/、不上传、不抬版本）

二进制安全指纹（本轮 bash 实证，APK/exe 禁 utf-8 decode）：

| 文件 | 字节 | sha16 |
|---|---|---|
| `reports\b63-android\app-arm64-v8a-release-b63w5-20261207-220806.apk`（W5 正控包） | 40,935,093 | 5FC29FA65BBD56A5 |
| `apps\desktop\build\app\outputs\flutter-apk\app-arm64-v8a-release.apk`（构建树） | 40,935,093 | 5FC29FA65BBD56A5 |
| `reports\b63-android\app-arm64-v8a-release-b63w4b-20261207_204139.apk`（负控靶） | 40,869,309 | 0CCC3570A2F2092B |
| `reports\b63-android\app-arm64-v8a-release-b63w4b-20261207_203644.apk` | 40,869,309 | 0CCC3570A2F2092B |
| `reports\b63-android\app-arm64-v8a-release-b63w4-20261207_094719.apk` | 40,869,309 | 95F0C0BC31064147 |
| `reports\b63-android\b63w3-arm64-release-20261207_000520.apk` | 40,803,709 | 7CEDAF7D7BB0D122 |
| `release\actlog-Setup-1.2.15_20261204-124550.exe`（唯一可分发包，R3 未破） | 23,077,075 | 7A953D5D1194CDC1 |

构建树 APK 与 w5 归档 APK 指纹相同＝同一次构建。构建 stdout（`w5-build.out.txt` 4 行逐字）：

```text
Running Gradle task 'assembleRelease'...
Font asset "MaterialIcons-Regular.otf" was tree-shaken, reducing it from 1645184 to 8592 bytes (99.5% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Running Gradle task 'assembleRelease'...                           61.9s
√ Built build\app\outputs\flutter-apk\app-arm64-v8a-release.apk (39.0MB)
```

`w5-build.err.txt` 2 行＝镜像警告（`Flutter assets will be downloaded from https://storage.flutter-io.cn...`），非错误。构建命令：镜像进程内设置＋`flutter.bat build apk --release --target-platform android-arm64 --split-per-abi`（`bg_eae5cc63` succeeded）。

---

## 6. 冲突检查（旧会话并行执行核对）

- `HEAD=d1c3e09e9df615c0228a0ff46d3508deb79b8064`／`BRANCH=main`／`AHEAD=0`／本会话截至本报告零 git 写。
- `git status --porcelain -uall`＝**56 行**（13 M＋43 ??）。13 M：AGENTS.md、AndroidManifest.xml、mobile_data/habit_sheet/home/strings/today_tab.dart、b58/b59/b60/b61/b62 测试、docs/b63-plan.md。43 ??：14 mobile lib 新＋8 b63 测试新＋15 docs/b63-*＋2 b64*＋4 fLog*。
- **门禁 STATUS_LINES=55 vs 当前 porcelain 56 差值解释**：门禁 RUN_AT=22:03:39 时 `docs\b63-w5-handoff.md` 尚未写（设备验收后才写），故门禁快照 55 行；当前 56 行含 w5-handoff。差值＝1 文件，非冲突。
- `git check-ignore` rc=0：`.gitignore:46:reports/`、`.gitignore:47:.superpowers/`；`TRACKED_SUPERPOWERS=0` ⇒ reports/ 与 .superpowers/ 不入库（门禁装置、证据、活体台账均盘上续写不进 commit）。
- 13 M 中 b58–b62 测试与 AndroidManifest.xml 均在门禁写集内（`OUT_OF_SET=0` 坐实），非旧会话越界改动。
- **提交排除裁决（用户当轮）**：提交全部脏文件**排除 6 件**（`fLog.png`/`fLog.psd`/`fLog_浅.png`/`fLog_深色.png`＋`docs\b64-sync-plan.md`/`docs\b64-sync-research.md`），再加 2 件新文档（本报告＋`docs\handoff-b63-20261207.md`）＝**52 文件**。fLog* 入库与否归 B65 裁决；b64* 属另一批不混入。
- 注意：gate `GATE_EXCLUDED=8` 是另一套口径（docs/relay/*、relay.json、AGENT-RELAY.md、RELAY-ADAPTATION.md、RELAY-SOP.md、plan-relay.md、b15-plan.md、fLog*），b64* 不在 gate 排除里、只是提交排除。两套口径不混淆。

---

## 7. 未做 / 未验证清单

1. **真机判据⑥（plan 共同出口）未做**：Mate 30（`88Y0219903000584`）华为纯净模式增强防护三层拦截，需用户手机侧人工放行；脚本化密码两次被判错**不得再试**；`pure_mode_state` 读 0 是假值；模拟器证据不外推真机。W4b/W5 真机确认均挂账，待用户装机目测。
2. **W5 取证包未交用户装机**：P5 第 7 步交用户（`app-arm64-v8a-release-b63w5-20261207-220806.apk`），不进 release/、不上传。
3. **iOS / 其他 ABI 未构建**：本批只 arm64 分包（brief 范围）。
4. **通知权限运行时申请、桌面端回归**：非本棒范围，未触。
5. **P5 收口产物本报告落盘时尚未生成**：handoff-b63、AGENTS §7 新行、b63-plan 台账＋复选框、活体 progress ㉘、commit/push 均由控制器在本报告之后执行；新提交 sha 见盘上 git log 与 progress ㉘（本报告随批提交不含自身 sha）。

---

## 8. 本棒踩到的坑

1. **只数 testWidgets 定期望必错**：plain `test()` 也计入 DESKTOP_TESTS。1587（8 testWidgets）漏了 2 plain test ⇒ 第 1 轮门禁 FAIL。订正＝1589。教训：期望值＝基线＋全部新增例（testWidgets＋test），跑前盘上数清。
2. **门禁复跑覆盖 FAIL 存档**：summary.txt 是活体单文件，第 2 轮刷新后第 1 轮 FAIL 存档消失。如需保留每轮存档须装置侧改（本棒未改，如实记录）。
3. **装置 label 匹配对裸 labelText 天然失效**：产品用 `labelText` 字段（无独立 label widget），旧定位器找 label 文本 0 命中 ⇒ D2 假红。修装置（结构化定位：精确锚＋下方恰 3 EditText 按 top 排序）不改产品。判红先问「探针真的执行到被测对象了吗」。
4. **负控 early-return＝结构性红，PY_EXIT=1/任务 failed 是预期**：D1 红后不跑 D2+，证明坏样本真的缺入口。不要把预期红当事故重试。
5. **二进制文件禁 utf-8 decode 做指纹**：APK/exe 用 `open(p,'rb').read()`＋hashlib；早先 stat 脚本对 APK utf-8 decode 崩溃（`0xbf invalid start byte`），dump F 段全是 MISSING 假象，本轮二进制安全复核订正。
6. **WH §6.3 措辞误**：`w5-gate2-summary.txt` 根本不存在，活体 PASS 记录就是 summary.txt。引证据先盘上确认文件存在，不照抄交接书文件名。
7. **显式 model="MiniMax-M3" 被运行时拒**：须 provider/model 语法，不得猜键重试；省略 model＝继承主会话模型（实证避开额度墙）。
8. **progress.md 行号须盘上重读**：压缩摘要记的「㉗在 L2137」与早先 dump 的 PR 标号不一致；本轮直读真实尾部确认 L2137＝㉗ W1b 收尾，新节＝㉘。台账数字一律盘上回读，禁从摘要抄（坑 100）。

---

## 9. 交付物清单（盘上回读）

| # | 文件 | 字节 | sha16 | 行 |
|---|---|---|---|---|
| 1 | `apps\desktop\lib\src\mobile\mobile_review_sheet.dart` | 15,817 | C520BC868134C0A9 | 447 |
| 2 | `apps\desktop\lib\src\mobile\mobile_more_tab.dart` | 2,988 | 181175AEF98AA96F | 79 |
| 3 | `apps\desktop\lib\src\mobile\mobile_data.dart` | 15,938 | 3BF4C58A92CD6A02 | 365 |
| 4 | `apps\desktop\lib\src\mobile\mobile_strings.dart` | 37,356 | F43307C24471A918 | 981 |
| 5 | `apps\desktop\test\b63_mobile_review_test.dart` | 15,107 | B27EFC1ED119F8A3 | 434 |
| 6 | `reports\b63-android\w5-run-gate.ps1` | 2,860 | 94BDBC1EB2C9DD6C | 59 |
| 7 | `reports\task51-gate\summary.txt`（活体 PASS） | 5,398 | 15F205F653265926 | 147 |
| 8 | `reports\b63-android\w5-gate1.out.txt` | 6,092 | B3C2D543C148450F | 157 |
| 9 | `reports\b63-android\b63_device_accept_w5.py` | 21,511 | A1591528902EAF70 | 542 |
| 10 | `reports\b63-android\w5_patch_locator.py` | 7,713 | BEA7C16E86FEC470 | 186 |
| 11 | `reports\b63-android\w5-device-pos\w5-results.txt` | 1,210 | 8C86AB9FB4BE6470 | 14 |
| 12 | `reports\b63-android\w5-device-neg\w5-results.txt` | 309 | 651FEBD4AC78A888 | 5 |
| 13 | `reports\b63-android\w5-device-pos\dump-texts.txt` | 8,205 | C1551AB4F6B99349 | 102 |
| 14 | `reports\b63-android\app-arm64-v8a-release-b63w5-20261207-220806.apk` | 40,935,093 | 5FC29FA65BBD56A5 | — |
| 15 | `reports\b63-android\w5-build.out.txt` | — | — | 4 |
| 16 | `reports\b63-android\w5_report_evidence3.txt`（全量证据 dump） | — | — | 784 |
| 17 | `docs\b63-w5-report.md`（本文件） | 定稿后回读 | 自指行 | — |

> 第 17 行是自指行：文件不能写入自身摘要，请控制器对盘上文件回读字节数与 sha256 前 16 位。其余 16 行全部为盘上回读值（第 14 行 APK 为二进制安全指纹，行数不适用记 —；第 15/16 行字节/sha 见证据 dump，行数已注）。
> P5 收口产物（handoff-b63、AGENTS §7、b63-plan 台账＋复选框、progress ㉘、commit）在本报告之后生成，指纹见 handoff-b63 与盘上 git log。
