# Relay Stage 5 · B39 台账补登（AGENTS.md + plan §5.1 + 台账 §11.60 + stage 6 简报）

> 全部数字当场盘上回读；口径冲突时优先级 = 用户当轮指令 > AGENTS.md > docs\relay.json > docs\AGENT-RELAY.md > docs\b39-plan.md > 证据：实测 > 运行时产物 > 源码 > 文档转述。

| 项 | 值 |
|---|---|
| 环次 | stage 5 / `max_stages = 6`（台账 `current_stage=5`） |
| 本环会话 | `mvs_bf27d08bee224c1ca022d57aa9c4dc02` |
| 锁 | `docs\relay\.relay.lock`：stage 5 期间 holder = 本会话（`mvs_bf27d08bee224c1ca022d57aa9c4dc02`）；收尾时 `relay-lock.ps1 -Action adopt -Stage 6` 交给 stage 6 会话 `mvs_3e6bdb84f4f141f7b38cbc0672733fe4` |
| 目标 | 把 B39 收口事实补登进台账：`AGENTS.md`（§5 坑 146 / §7 快照 / R2 基线 / R3 真源行）、`docs\b39-plan.md` §5.1 复选框、`docs\handoff-ledger-b9-w4.md` §11.60、stage 6 简报 |
| 判据 | plan §5 第 5 环两行 + AGENTS.md R1/R2/R4/R5/R6/R7 + 派工书 §A/§C/§D/§E/§F |
| 上一环交付物 | `docs\relay\stage-4-inventory.md` |
| 本环写集 | 见 §0 |
| 结论 | **PASS（2 项如实登记的遗留：窄窗像素帧「未取证（证据断点）」、活库三项变更已裁决 = A 保持现状）** |

---

## 0. 写集表（派工书 §E）

| # | 路径 | 性质 | 结果 |
|---|---|---|---|
| 1 | `AGENTS.md` | §5 坑 146 / §7 快照 / R2 基线行 / R3 真源行 | ✅ |
| 2 | `docs\handoff-ledger-b9-w4.md` | **只新增** §11.60 | ✅ |
| 3 | `docs\b39-plan.md` | **只动** §5.1 复选框 | ✅ |
| 4 | `docs\relay\next-relay-prompt.txt` | 改写为 stage 6 版 | ✅ |
| 5 | `docs\relay\stage-5-inventory.md`（本文件） | 阶段结论 | ✅ |
| 6 | `docs\relay\stage-5-patch-append.json` / `-done.json` / `-next.json` | 台账 CAS 补丁 | ✅ |
| 7 | `docs\relay.json` | **仅经 `relay-ledger.ps1`**（禁手改） | ✅ |

**本环在 `apps\**` / `packages\**` 的手写行数 = 0**；**git 写操作 = 0**（commit / push / tag / stash / checkout 全不做）；**未动用户活库** `D:\Program Files\actlog\userdata\actlog.db`；未装机、未发布、未改 `release\*`。

---

## 1. `AGENTS.md` 落盘回读（544,882 B / sha256 `AAB63432D5CE2A5532AD192101325539E8EE26D24260F0710E5A205FC77A4F7C` / 817 行 / 纯 LF）

| 位置 | 改了什么 | 判据 |
|---|---|---|
| §5 坑 146 | 新增「睡眠 / 时钟跳变」坑词条，a1/a2 由 stage-5 派工书 §A-1 / §A-2 **逐字提取**后拼接 | 逐字一致 |
| R2 基线行（desktop） | `+1310` → `+1313`，阶梯补 `→ 1313(B39 +3)` | 门禁实测 |
| R2 基线行（core_data） | `+258` → `+266`（B39 +8） | 门禁实测 |
| R2 基线行（core_db / core_domain） | 144 / 91 **不动** | 门禁实测 |
| R3 真源行 | 新增 B39 行，**插在 B38 行之上** | 见下 |
| §7 状态快照 | 标题整行改写为 B39 快照 + 新增 B39 主 bullet 与 8 条子 bullet（位置在 `### 7.1` 之前） | 盘上回读 |

**R2 数值来源**（`reports\task51-gate\summary.txt`，RUN_AT=2026-12-01 01:38:26）：`DESKTOP_TESTS=1313 / DESKTOP_EXPECTED=1313 / DESKTOP_BASELINE=1255 / DESKTOP_DELTA=58 / CORE_DATA_TESTS=266 / CORE_DB_TESTS=144 / CORE_DOMAIN_TESTS=91 / GATE_VERDICT=PASS / VIOLATIONS=0 / OUT_OF_SET=0 / PS1_ASCII_VIOLATIONS=0`。注：`DESKTOP_BASELINE=1255 / DELTA=58` 是装置内建常量，**不是本环增量**；本环只做阶梯补 `1310 → 1313`。

**R3 B39 真源行要点**：唯一指定可分发 = `release\actlog-Setup-1.2.4_20261201-013949.exe`（23,006,194 B / sha16 `CE438B55F13A1575` / 全串 sha256 `CE438B55F13A15753F1DA678A8BD08B5E9F00C0702408937EEDB01BCEBC6F244` / mtime 2026-12-01 01:40:19）；1.2.3 包已改名归档 `reports\_release_archive_b39\`（**未删**，R4）即日起失效；站内仍供 v1.2.3，未做站内替换、未发 GitHub Release；重编证据 app.so sha16 `C2E93BD1A4DAD046` ≠ B38 树 `B4147B515BD33EEB`；git 写操作零。

---

## 2. `docs\b39-plan.md` §5.1 复选框（23,393 B / sha256 `C430950AEC6513D514C537E07A98780C34EDA41753C328EAAEA6672237259EDA` / 245 行 / 纯 LF）

- §5.1 内第 **173–180 行共 8 条**：`- [ ] ` → `- [x] ` **整行长替换**（R6：只控制器打勾），`touched = 8`。
- 第 **181 行**「第 6 环：提交简报落地，链停在人工验收点（status=blocked）」**保持 `- [ ] `**，留给 stage 6。
- §5.1 之外逐行比对**未变**（含 §7 收口记录：stage 5 写集只允许动 §5.1，§7 留给 stage 6 补填）。
- 坑：`docs\b39-plan.md` 全文件未勾行共 9 条（含 181），勾选时必须排除 `- [ ] 第 6 环：`，否则会误勾 stage 6 的行。

---

## 3. 台账正文 `docs\handoff-ledger-b9-w4.md` §11.60（534,067 B / sha256 `1CDA065EC19C41FCAC220EC4E85013B926FC09D049C8F801D2F9173174FA6402` / 6,089 行 / **CRLF 保持**）

- §11.60 起于第 **6068 行**，标题 `## 11.60 B39 收口（2026-12-01 · 控制器 · stage 5 台账补登）`。
- **自带完整全文**：背景 / 目标 / 每阶段进度 / 结论 / 遗留 / 证据路径，新会话无需回翻派工书或摘要。
- 只**新增**该节，未改动既有 §11.1–§11.58。
- 写入手段：读原字节 → 内存改 → 写前 22 项自检全过才写盘 → 写盘后回读 sha256 / 行数 / 关键串；任一自检失败即 `exit 3` 且**磁盘零副作用**。

---

## 4. stage 6 简报 `docs\relay\next-relay-prompt.txt`（13,537 B / sha256 `644C7B893ED5DEA1D4DD836E9D3B3A541FBBA43666F18038C3116F4F40DF81E0` / 119 行）

- 已由 stage 5 版改写为 **stage 6 版**：READ FIRST 14 条全路径清单、§A 活库三选项（逐字承自 stage-5 派工书 §C）、§B 窄窗与时钟两处口径（逐字承自 §A）、§C 人工验收点、§D 台账配方、§E 写集、§F 纪律。
- §A 的三选项、§B 的两说在 prompt 里是**逐字承袭**的（C_BLOCK / A_BLOCK 由派工书原文程序化提取，不是重写）。
- 提示语只给指针（不替用户做决定、不用「建议」以外的措辞施压）。

---

## 5. 台账提交回读（`docs\relay.json`，**仅经 `relay-ledger.ps1`**）

**三次独立 CAS commit（每次先 `-DryRun` 再真提交，每步回读新 sha256）**：

| # | 补丁 | before sha256 | after sha256 | 台账变化 |
|---|---|---|---|---|
| 1 | `stage-5-patch-append.json`（`append_stage` id=5） | `41160976565EF7CADC8C0DF49FC660D6989D37CCDE4377D08067B9E871BCAC2A` | `7C6F719FBE3149A9ED80E4CEA71973E8CB06D8D5D1794C9363ED45F2D013A98B` | stages 4→5 |
| 2 | `stage-5-patch-done.json`（`stage_done=5` + `stage_fields` + `ledger_docs_append` + `notes_append` + `bump_current_stage`） | `7C6F719FBE3149A9ED80E4CEA71973E8CB06D8D5D1794C9363ED45F2D013A98B` | `C5ED521DB3544975855071AC029C70B060B63A36911E921F03B05B7D681F18AC` | sessions 4→5、notes 2→3、current_stage 5→6；`LEDGER_SESSION_REGISTERED session=mvs_bf27d08bee224c1ca022d57aa9c4dc02 stage=5 source=stage_field` |
| 3 | `stage-5-patch-next.json`（`next_session_id`） | `C5ED521DB3544975855071AC029C70B060B63A36911E921F03B05B7D681F18AC` | `267253695D5A2C2CA660008161862DC8B26988BC8FB5BE43E99EBF0F854FB083` | next_session_id = `mvs_3e6bdb84f4f141f7b38cbc0672733fe4` |

**台账回读**（`relay-ledger.ps1 -Action status`）：`sha256=267253695D5A2C2CA660008161862DC8B26988BC8FB5BE43E99EBF0F854FB083 / status=running / current_stage=6 / max_stages=6 / stages=5 / sessions=5 / notes=3 / updated_at=2026-12-01 10:23:22`；`LEDGER_CHAIN cap_reached=true / stages=1:done..5:done / all_done=true / open_stages=0`。

**锁交接**：`relay-lock.ps1 -Action adopt -SessionId mvs_3e6bdb84f4f141f7b38cbc0672733fe4 -Stage 6` ⇒ `LOCK_ADOPTED holder=mvs_3e6bdb84f4f141f7b38cbc0672733fe4 prev_holder=mvs_bf27d08bee224c1ca022d57aa9c4dc02 stage=6`；回读 `LOCK_STATE state=LIVE / holder=mvs_3e6bdb84f4f141f7b38cbc0672733fe4 / stage=6 / ttl_s=1800`。**本环之后不再续租本锁**（已归 stage 6）。

---

## 6. 窄窗口径：**未取证（证据断点）**

- 监控源码推理：「不成立」（`todo_pool_page.dart:261-264` 表头 = 固定列 + `Expanded` 标题；固定列合计 470 = 34+72+72+64+96+132（第 436-442 行），行标题是 `Flexible` ⇒ 宽度不够时省略、不产生横向溢出）。
- stage 4 实测：「疑似成立」（960 最小宽钳制下 OCR 只见到 7 个表头列中的 3 个），但支撑帧 `b39-s4x-22-narrow-scroll1.png` 被后续重跑**同名覆盖**（盘上现为今日页帧 sha16 `43B82FAE26AEDCA5`）、日志 `b39-s4x-narrow2.txt` 同被覆盖。
- **两说并列保留，本环不下结论**：不写「疑似成立」/「已坐实」/「不成立」。
- 即使坐实也属**既有缺陷**（列宽常量 436-442 与表头结构 261-267 非 B39 改动，B39 只新增 `_wDone = 34`），**不计入 B39 回归**。
- 按派工书 §D（可选项）**本环未做补证**，如实登记「未做 + 原因」：关键帧同名覆盖风险、窄窗导航折叠成顶栏导致探针三次未切页。

---

## 7. 活库三项变更：**已裁决 = A 保持现状**（stage 5 当时待裁决；2026-12-01 11:47:15 用户当轮原话「保持现状，不动活库」；本环未动，见 `docs\relay\stage-6-inventory.md` §8）

stage 4 验收改了用户活库 `D:\Program Files\actlog\userdata\actlog.db`（`reports\b39-install\b39-plan-item-diff.txt`：`plan_item` 27 → 30）。① `plan_item` rowid 28 = 2026-12-01「早会」（`source_type=manual`，01:47:03，应用自身当日循环物化）；② `plan_item` rowid 29 = 2026-12-04「计划」（`source_type=todo` + `source_todo_id 01a21d7c-86aa-7659-ba73-5d7ff125e3f5`，08:34:33，点「加入主页计划」把用户真实待办物化进 plan，具体手势未坐实）；③ `plan_item` rowid 30 = 2026-12-01「B39FIXTURE」（`source_type=todo`，08:41:05，stage 4 自造夹具）+ todo「第二部分」在 2026-12-01 08:35:00 变 done（来源未坐实）。当前活库：todo 9 条（open 4 / done 5）、plan_item 30 行。

**三选项（原样转述）**：

- **A（建议）**：保持现状，不动。用户数据保留本轮验收痕迹；夹具 B39FIXTURE 会留在今日计划里（计划层 pending），需用户自行知悉。
- **B**：恢复 —— 回滚到装前备份 `F:\soft\00selfmade\practilog\reports\b39-install\backup-20261201-b39\actlog.db`。会连同用户真实待办的状态一起回滚（「第二部分」等），风险高。
- **C**：只清夹具行 —— 必须**同时清两层**：todo 层的 B39FIXTURE（已 done）+ plan_item 层的 rowid 30（仍 pending）。只清一层会留下「今日计划里挂着 B39FIXTURE」的残迹。

**未获用户当轮明确答复前保持现状不动**（用户已明确裁决：不得用撤销变更的方式「修复」验收痕迹）。任何情况下都不许把「只清 todo 层」当成 C 的执行。stage 6 简报必须**再次显式呈现**这三个选项。

---

## 8. 未做 / 遗留（stage 6 只报告，一律不执行）

| # | 事项 | 说明 |
|---|---|---|
| 1 | git commit / push / tag / stash / checkout | **人工验收点**，本链只报告 |
| 2 | 站内替换 | 站内 https://www.aiec.fun/actlog/ 仍供 v1.2.3（B39 包未上站），须用户当轮明确授权（R3 + C15） |
| 3 | GitHub Release | 未发，须用户当轮明确授权 |
| 4 | `docs\b39-plan.md` §7 收口记录 | stage 5 写集只允许动 §5.1 ⇒ 留给 stage 6 补填（同一批内容已在本文件与台账 §11.60） |
| 5 | `tools\build\make_installer.ps1` :16 的 `$Version` 默认值仍是 `1.0.0` | 写集外，本轮靠显式 `-Version '1.2.4'` 传参绕开 |
| 6 | todo「第二部分」变 done 的来源 | 未坐实 |
| 7 | 窄窗像素帧 | 证据断点（见 §6） |

**git 纪律**（零写操作判据）：HEAD 仍 `ac2baa4`、reflog 最后提交 2026-11-30 01:16、stash 0、分支 main、无 push、无 tag、无官网与 GitHub Release 发布。工作树 73 条未提交变更（`docs/` 34 / `apps/` 27 / `packages/` 11 / `AGENTS.md` 1；stage 5 自己的写入使 docs 段 +6，`apps/` 与 `packages/` 逐条未变 ⇒ stage 5 未碰产品代码）属本链设计内产物；判「某环有没有碰产品代码」看**文件 mtime**而非 git 条目数。

---

## 9. 证据路径

`docs\b39-plan.md`（契约 + §5.1 复选框）· `docs\relay\stage-1-inventory.md` / `stage-2-inventory.md` / `stage-3-inventory.md` / `stage-4-inventory.md` / `stage-5-inventory.md` · `docs\handoff-ledger-b9-w4.md` §11.60 · `reports\b39-w1-report.md` · `reports\task51-gate\summary.txt` · `reports\task51-gate\`（analyze / test 日志） · `release\actlog-Setup-1.2.4_20261201-013949.exe` · `reports\_release_archive_b39\` · `reports\b39-install\b39-install-verify.txt` · `reports\b39-install\b39-plan-item-diff.txt` · `reports\b39-install\backup-20261201-b39\` · `reports\b39-frames\b39-s4x-frame-manifest.txt`（91 帧指纹） · `reports\b39-narrow-probe.ps1` · `reports\task29-desktop-check.ps1` · `AGENTS.md` §5 坑 146 / §7 / R2 / R3。

---

## 10. 本轮踩到的坑

1. **墙钟会跳**：2026-12-01 机器 02:14 睡眠、07:51 唤醒（约 6 h）。长间隔后第一件事就是 `relay-lock.ps1 -Action renew`，并同时读 `Get-Date` 与锁文件 mtime 判年龄。
2. **自检串必须与正文逐字一致**：本环曾用 `须同时清两层` 去查正文，而正文实际是 `必须**同时清两层**`（`**` 夹在「必须」与「同时清两层」之间）⇒ 真实子串是 `同时清两层`。自检串写错会让**写前闸门误判失败**，两次被拦下时磁盘零副作用。
3. **写前自检必须全过才写盘**：22 项自检任一失败即 `exit 3`，磁盘零改动；通过后写盘再回读 sha256 / 行数 / 关键串复核。
4. **会话快照可作脚本恢复源**：脚本在 compaction 后从 `...\sessions\...\snapshots\g*.jsonl` 里提取原文、在内存中 `exec` 执行，不在仓库外落任何临时文件（符合 R7）。
5. 长文本含 `%` 时禁 `%` 运算符格式化（早前 `TypeError: not all arguments converted during string formatting`）⇒ 改用唯一 token + `.replace()`。
6. Python 列表推导里不能内嵌条件表达式（`[x for x in y if cond else z]` → SyntaxError）⇒ 先算索引再切片。
7. `docs\b39-plan.md` §5.1 未勾行共 9 条（含 181）⇒ 勾选必须排除 `- [ ] 第 6 环：`。
8. `AGENTS.md` 其它章节本来就有 `- [ ] ` 复选框 ⇒ 不可断言整文件未勾计数为 0。
9. stage 6 起环后，监控第 10 封指出简报口径缺口（窄窗两说须标注「非结论」、取证偏离未进简报要求）⇒ 已往 `next-relay-prompt.txt` 补 2 条「状态标签 = 未取证（证据断点）」口径行（在 (A-3)/(A-4) 段首，原话**逐字未改**）+ 1 条取证偏离要求，并另用 `session_send` 把补丁同步给 stage 6 会话（盘上 14,344 B / sha256 `1C9E05E9234DC0710919820FDCC4F63185E8A40506028437C1DA98FFBD234E60` / 122 行）。
