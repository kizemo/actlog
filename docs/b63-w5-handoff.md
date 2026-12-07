# B63 接力交接卡 · W5 设备验收＋报告＋P5 收口（控制器额度接管后交棒）

- 生成时间：2026-12-07 夜（W5 取证包归档 22:08:06 之后）
- 交棒会话：`mvs_90f8fa714e3b41688aa327006097ff32`（控制器）
- 交棒原因：① W5 worker 撞 Token Plan 额度墙（2056）failed，控制器已接管验证-only 收尾并完成门禁＋APK；② 本会话单轮调用预算严重超标（用户偏好 ≤25 次/轮、上下文 >60% 换新会话）。交棒点＝稳定点：门禁 PASS、取证包已落盘归档、无正在跑的后台任务、零 git 写。
- 本卡自带完整背景/目标/进度/裁决与盘上回读数字，新会话无需回翻旧会话摘要；但**动手前仍须完整读真源文档**（见 §1）。

## 0. 一句话状态

W4b 已完全收口；W5 代码＋测试＋设备装置已全部落盘、官方门禁第 2 轮 PASS（DESKTOP_TESTS=1589 精确等值）、arm64 取证包已构建并归档；**剩余＝设备正控（W5 包）→ 负控（W4b 冻结包）→ 写 `docs\b63-w5-report.md` → P5 收口（handoff-b63＋AGENTS.md §7＋b63-plan §7/§4＋活体 progress＋commit/push，授权已取得）**。

## 1. 动手前必读（真源，全路径）

1. `F:\soft\00selfmade\practilog\AGENTS.md`（669 行，完整读；铁律 R1–R9 真源＋§5 本机坑速查）
2. `F:\soft\00selfmade\practilog\docs\b63-plan.md`（414 行；§4 棒次表 L60–108＋§7 执行日志尾部 L406–414）
3. `F:\soft\00selfmade\practilog\docs\b63-w5-brief.md`（300 行／20,376 B／sha16 `06646CE5B6A55837`；W5 写集 7 行＋禁改清单＋技术口径）
4. `F:\soft\00selfmade\practilog\docs\b63-w4b-report.md`（316 行／26,587 B／sha16 `ECDE91E2C03353E5`；**W5 报告的体例模板**＋负控口径先例）
5. 本卡 `F:\soft\00selfmade\practilog\docs\b63-w5-handoff.md`
6. 体例参考：`F:\soft\00selfmade\practilog\docs\handoff-b62-20261206.md`（12,025 B，P5 批收口 handoff 的先例）；`F:\soft\00selfmade\practilog\docs\b63-w2-handoff.md`（6,769 B，中途交棒卡先例）

**禁读**：`maintenance\task-state\LATEST.md`（跨项目共享交接卡，用户明令不得当本会话上下文；hook 注入的该卡摘要含过期 `GATE_VERDICT=FAIL`，盘上真值已是 PASS，见 §4）。

## 2. 背景与目标（B63 批全貌）

- B63＝移动端功能对齐 G1–G5：G1 图形化时间轴 → G2/G3 待办池＋循环任务 → G4 复盘 → G5 学习。用户裁决 **D2=(a)**：四批串行、每批 arm64 取证包交用户真机确认后再下一批；**G6 不纳入本批**（另行裁决）。
- 棒次链：W1→W1b→W2→W3→W4→W4b→W5（＝P3，G4 复盘）→P5（收口）。**必须串行**：门禁是全局门禁＋精确等值计数，两棒并行互相破坏（R8 相关铁律见 AGENTS.md）。
- W5 范围（brief 口径）：**晨定计划只读**（生成逻辑在 `core_data` 的 `StandupBuilder`，两端共用）＋**晚复盘可写**（落库走 `DayLogRepository.saveReview`）；入口＝「更多」tab→底部弹层（移动 sheet 惯例）；只写今天（`todayProvider`）；l10n 复用桌面 key；**明确不做**＝「记到项目」增量、月度目标复盘、心态/目标/项目/日历/设置/关于（G6）、复盘历史浏览；不直接 INSERT day_log。
- 每批共同出口判据（plan L102–108）：四包 analyze 逐字绿／桌面全量测试精确等值抬基线／新 widget 测试有鉴别力（好绿坏红）／b57 模拟器门禁 PASS／arm64 取证包交用户真机确认（不进 release\、不上传、不抬版本，R3）／跑门禁前 test_cache 改名挪走（不删）、只认 summary 判据不认退出码。

## 3. 棒次进度

| 棒 | 状态 | 收口证据 |
|---|---|---|
| W1/W1b | 已收口 | `docs\b63-w1-report.md`、`docs\b63-w1b-report.md` |
| W2 | 已收口（worker 被用户叫停接力，报告永久缺失，交接卡代） | `docs\b63-w2-handoff.md` |
| W3 | 已收口（用户真机确认通过） | `docs\b63-w3-report.md` |
| W4 | 已收口（真机 9/9，P4 已打勾） | `docs\b63-w4-report.md`、`reports\b63-phone-w4-real-device.md` |
| W4b | **已完全收口**：门禁第 4 轮 PASS（DESKTOP_TESTS=1579，报告载值）；设备正控 8/8、负控（W3 冻结包）结构性红；报告已交付 | `docs\b63-w4b-report.md`（26,587 B／`ECDE91E2C03353E5`／316 行）；中间产物 `reports\b63-android\w4b-progress.md`（5,147 B） |
| W5 | **代码＋测试＋装置已落盘；门禁 PASS；APK 已归档。设备正/负控未跑（装置从未执行过）；报告未写** | 见 §4 指纹表 |
| P5 | **四项全未做**：handoff-b63、AGENTS.md §7 新行、b63-plan §7 日志＋§4 复选框、commit/push（＋活体 progress，见 §6.4） | — |

W5 派工与额度事故：worker `bg_80f37889-7adb-46a3-a95c-37798815e50c`／session `mvs_228fa6ebcb8145359c59d22e9950157e`，终态 **failed**，错误＝「已达到 Token Plan 用量上限：请升级 Token Plan 套餐或购买积分补充用量。(2056)」。**代码在死前已全部写盘**（§4 指纹即盘上现状）。控制器接管验证-only 收尾（先例＝W4 控制器亲自复跑负控）：门禁复跑 `bg_33c255da-8cab-42a5-9c87-dbec27be35f1` succeeded／PASS；APK 构建 `bg_eae5cc63-3cd3-40c1-83aa-2c64cf7c7166` succeeded／BUILD_EXIT=0。全部后台任务已终态，无并行冲突。

## 4. 已验证事实（本卡生成轮盘上回读，2026-12-07 夜）

### 4.1 官方门禁（W5 第 2 轮，PASS）

存档 `F:\soft\00selfmade\practilog\reports\b63-android\w5-gate2-summary.txt`（5,398 B）；活体 `reports\task51-gate\summary.txt` 同值：

- `RUN_AT=2026-12-07 22:03:39`／`GATE_VERDICT=PASS`／`GATE_FAILURES=0`
- `DESKTOP_TESTS=1589`＝`DESKTOP_EXPECTED=1589`（精确等值）／`DESKTOP_DELTA=188`（基线 1401）
- 四包 `DESKTOP/CORE_DATA/CORE_DB/CORE_DOMAIN_ANALYZE=VERBATIM`（逐字 No issues found!）
- `VIOLATIONS=0`／`OUT_OF_SET=0`／`PS1_ASCII_VIOLATIONS=0`（`PS1_ASCII_CLEAN=690`／`FLIPPED=0`）
- `SITE_VERSION_CHECK=PASS`（R3 未破：release\ 仍单包 `actlog-Setup-1.2.15_20261204-124550.exe`，23,077,075 B／sha16 `7A953D5D1194CDC1`）
- `STATUS_LINES=55`／`HEAD=d1c3e09`／`AHEAD=0`

**1589 的由来（核心订正，已坐实）**：`b63_mobile_review_test.dart` 盘上＝**8 个 testWidgets＋2 个纯 test()（L406、L427）＝10 条**；1579（W4b 收口值）＋10＝1589。第 1 轮门禁 FAIL 是控制器误把期望设成 1587（只数 testWidgets 漏了纯 test()），**非产品回退**；改回 1589 后第 2 轮实测命中。教训已入 AGENTS.md §5 坑口径：**定门禁期望必须数全部 test()＋testWidgets()，以实测为准**（实测 > worker 转述 > 控制器静态计数）。

### 4.2 APK 盘清（reports\b63-android\，非递归枚举＋SHA256 前 16 位）

| 文件 | 字节 | sha16 | 用途 |
|---|---|---|---|
| `app-arm64-v8a-release-b63w5-20261207-220806.apk` | 40,935,093 | `5FC29FA65BBD56A5` | **W5 正控包**（与源产物 `apps\desktop\build\app\outputs\flutter-apk\app-arm64-v8a-release.apk` 同指纹，源 mtime 22:06:33） |
| `app-arm64-v8a-release-b63w4b-20261207_204139.apk` | 40,869,309 | `0CCC3570A2F2092B` | **W5 负控靶**（W4b 冻结包，用这份） |
| `app-arm64-v8a-release-b63w4b-20261207_203644.apk` | 40,869,309 | `0CCC3570A2F2092B` | 同指纹早份，归档不动 |
| `app-arm64-v8a-release-b63w4-20261207_094719.apk` | 40,869,309 | `95F0C0BC31064147` | W4 冻结包（历史负控靶） |

构建日志：`reports\b63-android\w5-build.out.txt`（424 B，尾含 `√ Built ...app-arm64-v8a-release.apk (39.0MB)`）／`w5-build.err.txt`（206 B）；Gradle assembleRelease 61.9s（暖缓存）。**arm64 取证包不进 release\、不上传、不抬版本（R3）**。

### 4.3 W5 写集指纹（盘上回读；全 LF 无 BOM 口径由门禁 VIOLATIONS=0 背书）

| 文件（apps\desktop\ 下除注明外） | 字节 | 行 | sha16 | 新建/改 |
|---|---|---|---|---|
| `lib\src\mobile\mobile_review_sheet.dart` | 15,817 | 447 | `C520BC868134C0A9` | 新建 |
| `lib\src\mobile\mobile_more_tab.dart` | 2,988 | 79 | `181175AEF98AA96F` | 改（复盘入口 key `mobile-more-review-entry` L66→showModalBottomSheet） |
| `lib\src\mobile\mobile_data.dart` | 15,938 | 365 | `3BF4C58A92CD6A02` | 改（mobileYesterdayProvider L293／mobileDayLogProvider L306／mobileStandupBriefProvider L326／StandupBuilder.build L338；PROVIDERS_P1_IMPORTS=0） |
| `lib\src\mobile\mobile_strings.dart` | 37,356 | 981 | `F43307C24471A918` | 改（条件性，brief 允许） |
| `test\b63_mobile_review_test.dart` | 15,107 | 434 | `B27EFC1ED119F8A3` | 新建（8 testWidgets＋2 test()＝10） |
| `reports\b63-android\b63_device_accept_w5.py` | 20,531 | 519 | `BC5FF8830F866B0D` | 新建设备装置，**从未跑过** |
| `reports\b63-android\w5-run-gate.ps1` | 2,860 | 59 | `94BDBC1EB2C9DD6C` | 控制器门禁 runner（期望 1589，内置挪 test_cache） |
| `docs\b63-w5-brief.md` | 20,376 | 300 | `06646CE5B6A55837` | 派工书（控制器） |

W5 技术要点（worker 实现，brief 口径内）：saveReview 走 `DayLogRepository`（sheet L131）；ReviewDraft.controllable/uncontrollable 取 _log 原值（L113–114）；700ms Timer 防抖（L137）＋关弹层冲一次（L148）；mobileToStandupPlanRow carriedOverDays:0（mobile_data L356–364）。

### 4.4 git 与设备

- git：`HEAD=d1c3e09`／`status --porcelain -uall` **55 行**（门禁时点；本卡落盘后为 **56 行**，增量恰为本卡 `?? docs/b63-w5-handoff.md`，已盘上回读坐实）／`AHEAD=0`／本会话零 git 写。新会话开工先比对 56 行基线，行数/内容异动 ⇒ 先查旧会话是否复活，再动手。
- 设备双在场（adb devices -l 实测）：`emulator-5554`（sdk_gphone64_x86_64，ARM 翻译桥可装 arm64 包）＋真机 `88Y0219903000584`（TAS-AL00，HUAWEI Mate 30，Android 12／EMUI 12）。
- 台账落点（盘上回读）：`docs\b63-plan.md` 414 行／52,220 B，§4 复选框 **L82（P3＝W5）、L87（W4b）、L98（P5）均 `- [ ]`**；§7 末条 L406–414（2026-12-07 ~20:15 W4 真机 9/9＋W4b 派工＋W5 brief 落盘）。`AGENTS.md` 669 行，§7 末条 B63 行 **L618**（W4 实现完成），L619 空行，**L620＝`## 8. 维护本文件`** ⇒ 新行插 L618 与 L620 之间。**L632 起是 RELAY-PORT 托管块，禁触；正文不得复制 BEGIN/END 标记字面量（B18 口径，AGENTS §8）。**
- 活体 progress：本卡在 root/docs/reports 非递归枚举**未找到活体 progress.md**（只有 4 份历史备份 `reports\progress-bak-20261125-w4.md`、`reports\progress-before-ledger-fix.md`、`reports\progress-before-task15.md`、`reports\progress-before-task16-20261109-140934.md`）。B62 收口行提到「活体 progress.md ㉕」⇒ 新会话用 glob `**/progress.md`（reports 被 gitignore，须 include_ignored）定位；若确不存在，如实记并以 b63-plan §7 为活体台账，不得虚构追加。

## 5. 推断／未验证（如实边界）

1. **W5 设备正/负控未跑**：装置 `b63_device_accept_w5.py` 是 worker 死前写完的，从未执行。首跑可能暴露装置 bug（先例：W4b 首跑 3/6、W4 D4 首轮红均为装置 bug 非产品缺陷）。
2. **真机判据⑥（W4b/W5）未做**：Mate 30 装包撞华为「纯净模式增强防护」三层拦截（packageinstaller 风险提示→appmarket 安全提示需勾 hidden_card_checkbox→华为账号密码框），需**用户手机侧人工放行**；脚本化密码两次被判错，**不得再试**。`settings get secure pure_mode_state` 读到 0 是假值。模拟器结论不外推真机。
3. W5 报告、handoff-b63、AGENTS §7 新行、plan §7 日志/§4 复选框、活体 progress、commit/push 全未做。
4. **worker 通道被额度卡死**：同模型再派大概率再撞 2056（task 工具禁未经用户指定自选模型）。验证-only 工作控制器可自做；**若坐实产品 bug 须改 `apps\`/`packages\`（R1 控制器禁改）⇒ 停下问用户**（升级套餐/购积分/明确指定其它模型），不得绕过。
5. W4b 门禁 1579、设备正控 8/8、负控结构性红＝`docs\b63-w4b-report.md` 载值（本卡未独立复读其门禁存档；新会话写 W5 报告引用时以该报告＋其证据目录为准）。

## 6. 下一步执行计划（严格串行；命令全绝对路径）

### 6.1 设备正控（W5 包，emulator）

```powershell
$env:B63_SERIAL='emulator-5554'
python -B F:\soft\00selfmade\practilog\reports\b63-android\b63_device_accept_w5.py --apk F:\soft\00selfmade\practilog\reports\b63-android\app-arm64-v8a-release-b63w5-20261207-220806.apk --out-dir F:\soft\00selfmade\practilog\reports\b63-android\w5-device-pos --label w5-pos
```

- CLI 已探明：`--apk --out-dir --label`（默认 b63w5）`--font-scale`（默认 2.0）`--settle`（默认 8）；`SERIAL=os.environ.get("B63_SERIAL","emulator-5554")`，adb 每次强制 `-s <serial>`；`run_live` L324／`main` L489／D7 L450–474（D7 用 W3.set_font_scale，收尾复原 old_scale）。
- 判据：D0_install／D1_more_entry／D2_sheet_opens／D3_standup_sections／D4_review_writes／D5_legacy_columns／D6_restart_keeps／D7_font_scale_200（含 D7b_fs200_sheet）。**期望全绿**；汇总看 out-dir 的 results.txt＋`RUN SUMMARY` 行。
- 长任务走 bash `run_in_background=true`（WMI 脱管在本环境彻底不可用）；完成通知自动回来，同一任务连续读 3 次后停轮询等通知。
- **若红**：先分清装置 bug vs 产品 bug（历史坑：表单不聚焦 `input text` 静默空操作；弹层标题不在页面标题带；200% overflow 只能靠 widget 测试）。装置 bug ⇒ 改 `reports\` 装置（R1 只护 apps\packages，控制器可改装置；修脚本不得放松阈值）；产品 bug ⇒ 额度阻塞，升级用户（§5.4）。
- 抓屏/像素取证前确认在 Default 桌面（**不进影刀虚拟桌面**；探针 `reports\task29-desktop-check.ps1`；抓帧优先 PrintWindow）。

### 6.2 负控（W4b 冻结包，证判据有鉴别力）

```powershell
$env:B63_SERIAL='emulator-5554'
python -B F:\soft\00selfmade\practilog\reports\b63-android\b63_device_accept_w5.py --apk F:\soft\00selfmade\practilog\reports\b63-android\app-arm64-v8a-release-b63w4b-20261207_204139.apk --out-dir F:\soft\00selfmade\practilog\reports\b63-android\w5-device-neg --label w5-neg
```

- **核心期望＝复盘判据 D1–D6 红**（W4b 包无复盘入口/弹层/落库）；D0 装机预期绿（同包名覆盖安装）；D7/D7b 如实记录不作硬判据。负控 PY_EXIT 非 0 是预期，不是事故。体例参照 `docs\b63-w4b-report.md` 负控节（W4 先例：D0 PASS＋其余全 FAIL＝结构性红）。
- 正控绿＋负控红才算判据有鉴别力；两跑都留 out-dir 证据（UI 语义树 XML＋截图＋results.txt）。

### 6.3 写 W5 报告（控制器）

`F:\soft\00selfmade\practilog\docs\b63-w5-report.md`（新建，ASCII 文件名）。体例照 `docs\b63-w4b-report.md`（316 行模板）。必载：① 额度接管始末（worker failed 2056、代码已落盘、控制器验证-only 接管、先例 W4）；② 1589 订正（1587 误判→8 testWidgets＋2 test()→第 2 轮 PASS，附 w5-gate2-summary.txt 关键行）；③ 门禁实测值（§4.1 全量）；④ 设备正/负控实测（判据逐条＋证据路径＋RUN SUMMARY）；⑤ 写集指纹表（§4.3）；⑥ 真机判据⑥挂账（华为拦截，模拟器不外推）；⑦ 未做/未验证清单。**所有数字盘上回读后再写，落盘后独立回读复核（字节数/sha16/行数），不信任生成装置自己的断言。**

### 6.4 P5 收口（控制器；git 写授权已在手，见 §7.3）

1. **handoff-b63**：`docs\handoff-b63-20261207.md`（体例照 `docs\handoff-b62-20261206.md`）。正文自带完整背景/目标/进度/裁决（用户偏好：新会话无需回翻派工书或摘要），指针全路径可解析。
2. **AGENTS.md §7 新行**：插 L618（W4 实现完成行）与 L620（`## 8`）之间，覆盖 W4b 收口＋W5（额度接管/1589/门禁/设备）＋P5；只写长期成立口径，具体数字指真源（§8 维护规则）；禁触 L632 起 RELAY-PORT 托管块、正文不复制其标记字面量。
3. **b63-plan §7 日志**：追加在 L414 之后，体例＝`- YYYY-MM-DD ~HH:MM **标题**（角色）`＋①–⑧子项（照 L406–414 末条）；覆盖 W4b 收口、W5 额度接管＋门禁＋APK、设备正/负控、P5 收口与提交 sha（提交 sha 若本行随批提交则不含自身，照 B62 口径）。
4. **§4 复选框（R6 只控制器打）**：L82（P3＝W5）、L87（W4b）、L98（P5）`- [ ]`→`- [x]` 等长替换。口径沿 W4 先例（plan §7 ~20:15 条④）：用户当轮指令推进＋设备证据成立即打勾；**W4b/W5 真机判据⑥挂账须在日志如实标注**（华为拦截待用户人工放行，取证包已交/待交），观感逐项签字未单独留痕也如实记。
5. **活体 progress**：先定位（§4.4 末条）；存在则追加 B63 收口节（B62 体例㉕圈号顺延），不存在则如实记、以 plan §7 为活体台账。
6. **commit＋push**：`git -C F:\soft\00selfmade\practilog add` **精确 B63 写集**（先枚举 56 行脏清单分类（含本交接卡，属 docs\b63-* 应一并提交）：apps\desktop\lib\src\mobile\*、apps\desktop\test\b63_*、docs\b63-*、docs\handoff-b63-*、AGENTS.md、reports\task51-gate.ps1 若有改动；reports/ 被 gitignore 不入库）。**排除**：`fLog.png`/`fLog.psd`/`fLog_浅.png`/`fLog_深色.png`（用户裁决，走 gate `$excluded` 的 `fLog*`，非 .gitignore）＋`docs\b64-sync-plan.md`/`docs\b64-sync-research.md`（控制器判定非 B63 范围）。提交信息体例照 git log 近期 B63 提交。push 两条路都要试（unexpected eof⇒代理断，Recv failure⇒直连断；**别改用户全局 git config**）。提交后回读 HEAD/status/AHEAD 复核。
7. **交用户真机确认**：P5 后把 W5 取证包（§4.2）交用户装机确认（plan L99 出口）；华为拦截需用户手机侧放行（§5.2），可选备选路径 adb push＋文件管理器安装（增强防护仍可能拦）。**R3：不进 release\、不上传、不抬版本。**

### 6.5 门禁复跑（仅在产品/测试再改动时才需要；当前预期不需要）

```powershell
& pwsh -NoProfile -ExecutionPolicy Bypass -File F:\soft\00selfmade\practilog\reports\b63-android\w5-run-gate.ps1
```

内置：挪 `apps\desktop\build\test_cache\build`→`build_moved_w5_<ts>`（Rename-Item 不删，否则 OS Error 183 挂死）＋`-ExpectDesktopTests 1589`。**门禁与 flutter build 严禁并行**（W4b 第 2 轮自造坑 COUNT=1109）。复跑会覆盖 `reports\task51-gate\summary.txt`——现有 PASS 已存档 `w5-gate2-summary.txt`，复跑前先确认存档在。只认 summary 硬判据（VIOLATIONS=0/OUT_OF_SET=0/PS1_ASCII_VIOLATIONS=0/精确等值/四包逐字），不认退出码。

## 7. 裁决与口径（已定，勿重开）

1. **门禁期望终值 1589**：review 测试＝8 testWidgets＋2 纯 test()（L406/L427）＝10 条，1579＋10＝1589；「订正 1589→1587」已被第 2 轮实测推翻、不再有效。定期望必须数全部测试条目，以实测为准。
2. **控制器接管 W5 收尾**：worker 额度死、代码落盘、门禁全绿，剩余＝跑装置＋写台账，无产品改动；先例＝W4 控制器亲自复跑负控。接管须留档进台账（W5 报告＋plan §7）。若需改 apps\packages 仍须 worker（R1）⇒ 额度阻塞时升级用户。
3. **commit/push 授权**：用户已在 2026-12-07 本会话当轮明确授权 B63 范围 commit＋push（R8 满足）；接力 prompt 复述该授权 ⇒ 新会话首轮即携带用户当轮授权。**范围＝仅 B63**，排除 fLog* 四件（用户裁决）＋docs\b64-* 两件（控制器判定）。
4. **提交排除清单**（同 §6.4.6）：fLog.png／fLog.psd／fLog_浅.png／fLog_深色.png／docs\b64-sync-plan.md／docs\b64-sync-research.md。
5. **负控靶＝W4b 冻结包 204139 份**（`0CCC3570A2F2092B`）；设备红优先改装置不改产品；修装置不得放松阈值。
6. **真机挂账口径**：W4b/W5 真机判据⑥未做，按 W4 先例如实记；模拟器不外推真机；华为密码不脚本化。
7. **R3 全程**：release\ 唯一可分发包 `actlog-Setup-1.2.15_20261204-124550.exe`（23,077,075 B／`7A953D5D1194CDC1`）不动；arm64 取证包只在 reports\，不上传不抬版本；SITE_VERSION_CHECK 须保持 PASS。
8. **R4 不删文件**（改名归档）；**R9 新文件名纯 ASCII**（正文可中文）；**.ps1 纯 ASCII/CRLF/无 BOM；Dart LF/无 BOM/无 print(；Python 纯 ASCII/LF/无 BOM**；`python -B` 防 __pycache__ 污染写集。
9. **冲突优先级**：用户当轮决定 > 派工书 > 计划正文 > handoff > README；证据：实测 > 运行时产物 > 源码 > 文档转述。

## 8. 工具坑速查（本环境实证，勿重试）

- **bash 硬安全策略**：命令内 `Set-Location` 改 cwd 后再做相对路径写/删 ⇒ 拒绝（"write/delete targets cannot be verified safely after a command working directory change"）。规避＝写操作全绝对路径，或 `Start-Process -WorkingDirectory`（子进程 cwd，不改 shell cwd）。APK 构建实证命令：

```powershell
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
$p = Start-Process -FilePath 'F:\soft\flutter\flutter\bin\flutter.bat' -ArgumentList 'build','apk','--release','--target-platform','android-arm64','--split-per-abi' -WorkingDirectory 'F:\soft\00selfmade\practilog\apps\desktop' -Wait -PassThru -NoNewWindow -RedirectStandardOutput 'F:\soft\00selfmade\practilog\reports\b63-android\w5-build.out.txt' -RedirectStandardError 'F:\soft\00selfmade\practilog\reports\b63-android\w5-build.err.txt'
```

- 长任务一律 bash `run_in_background`（WMI 脱管三路全不可用）；同一后台任务连续读 3 次后停轮询等自动完成通知；有未终态后台任务时禁止收轮。
- 门禁与 flutter build 严禁并行；跑门禁前挪 test_cache\build（不删）。
- 递归 `Get-ChildItem -Recurse` 枚举 reports 全树会挂死（gradle 目录）⇒ 非递归＋精确 pattern。
- PowerShell 默认编码读中文文档 mojibake ⇒ 用 read 工具或 python UTF-8 解码；改文件编码用 python 字节级或 edit/write，不用 PowerShell 管道。
- 镜像必须进程内设置（$env:PUB_HOSTED_URL / $env:FLUTTER_STORAGE_BASE_URL）。
- 勿重试：WMI 三路；脚本化华为安装密码；同模型重派 worker（2056）；门禁期望只数 testWidgets。
- 设备：adb 强制 `-s <serial>`（B63_SERIAL 环境变量路由）；字号收尾复原（D7 内置 old_scale 恢复）；抓屏不进影刀虚拟桌面。
- git push 两条路都试；别改用户全局 git config；rebase 会按仓库 EOL 重写工作树副本 ⇒ 文档 sha 须盘上重读（B40 口径）。

## 9. 关键文件全路径索引

- 仓库根：`F:\soft\00selfmade\practilog`（win32／pwsh 7.7.0／HEAD=d1c3e09）
- 真源：`AGENTS.md`／`docs\b63-plan.md`／`docs\b63-w5-brief.md`／`docs\b63-w4b-brief.md`（19,555 B）
- 报告模板：`docs\b63-w4b-report.md`；批收口 handoff 模板：`docs\handoff-b62-20261206.md`
- 门禁：`reports\task51-gate.ps1`（runner）／`reports\task51-gate\summary.txt`（活体＝PASS 1589）／`reports\b63-android\w5-gate2-summary.txt`（存档）／`reports\b63-android\w5-run-gate.ps1`
- 装置：`reports\b63-android\b63_device_accept_w5.py`（519 行，未跑过）；冻结先例 `b63_device_accept_w3.py`／`b63_phone_accept_w4.py`（禁改冻结源码，运行时覆盖）
- 取证包与证据：`reports\b63-android\app-arm64-v8a-release-*.apk`（§4.2）／`w5-build.{out,err}.txt`／正负控 out-dir（待产出 w5-device-pos／w5-device-neg）
- W5 产品文件：§4.3 表
- 环境：flutter＝`F:\soft\flutter\flutter\bin\flutter.bat`；adb＝`C:\Tools\android\platform-tools\adb.exe`；pwsh 真实 exe＝`C:\Users\Duanyi\AppData\Local\Microsoft\WindowsApps\Microsoft.PowerShell_8wekyb3d8bbwe\pwsh.exe`
- 后台任务 ack（跨会话共享，合并保留他人条目只追加自己）：`E:\Users\Duanyi\.minimax\.minimax\maintenance\.bgtask_ack.json`；当前无未终态任务，新会话起长任务时按 harness 闸门维护。

## 10. 新会话开工检查单

1. 完整读 §1 真源（AGENTS.md 全文必読）。
2. `git -C F:\soft\00selfmade\practilog status --porcelain -uall` 比对 56 行基线（55＋本交接卡）＋`rev-parse --short HEAD`＝d1c3e09；异动先查旧会话。
3. `adb devices -l` 确认 emulator-5554 在场。
4. 按 §6.1→6.2→6.3→6.4 串行推进；每步数字盘上回读；收口回答末尾给一句话接力 prompt（若再交棒）。
