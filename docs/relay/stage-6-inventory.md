# Relay Stage 6 · B39 最终简报 + plan §7 收口 + 台账 blocked（停链）

| 项 | 值 |
|---|---|
| 环次 | stage 6 / `max_stages = 6`（`current_stage=6`） |
| 本环会话 | `mvs_3e6bdb84f4f141f7b38cbc0672733fe4` |
| 锁 | 继承自 stage 5（`holder=mvs_3e6bdb84f4f141f7b38cbc0672733fe4`，`prev_holder=mvs_bf27d08bee224c1ca022d57aa9c4dc02`，`stage=6`，`ttl_s=1800`）；本环结束时 `LOCK_RELEASED` / `LOCK_FREE` |
| 时间 | 2026-12-01 10:25–10:35 +08:00 |
| 类型 | **文档收口**。零产品代码改动、零 git 写操作、零用户活库改动、零出包/站点/GitHub Release 动作（R1 / R3 / R4） |
| 本环终点 | 台账 `status=blocked`，`current_stage=6 = max_stages`，**不再起下一环** |

---

## 0. 写集表（stage 6 全部写入）

| # | 路径 | 动作 |
|---|---|---|
| 1 | `reports\b39-brief.md` | 新建（最终简报） |
| 2 | `docs\b39-plan.md` | 改 §5.1 第 181 行复选框（等长替换）+ 改 §7 收口记录（其余字节不动） |
| 3 | `docs\relay\stage-6-inventory.md` | 新建（本文件） |
| 4 | `docs\relay\stage-6-patch-append.json` | 新建（台账 patch #1） |
| 5 | `docs\relay\stage-6-patch-done.json` | 新建（台账 patch #2） |
| 6 | `docs\relay.json` | **仅经 `relay-ledger.ps1 -Action commit -ExpectSha256`（CAS，只追加）**，控制器不手写 |

**写集外、未触碰**：`apps\**`、`packages\**`、`AGENTS.md`、`docs\handoff-ledger-b9-w4.md`、`release\**`、用户活库 `D:\Program Files\actlog\userdata\actlog.db`、站点、GitHub。

---

## 1. 最终简报 `reports\b39-brief.md`（盘上回读）

- **15,682 B / sha256 `CDC7F7334EA18446940EAF832CA777CAB0EC52708FF75293BFD53858C2FDC2FE` / 162 行 / 纯 LF**（定稿）
- ⚠️ **台账里记的是校正前的指纹**：已提交的 `stage_done=6` 字段 `brief` 与 `notes_append` 写的是 15,289 B / `4FB4D8D6…`。台账**只追加、已提交不可改**，故如实登记差异——差异**仅**来自本环最后一次「工作树计数口径校正」（原写 70 条与拆分 32+27+11+1 自相矛盾，实为基线 **71** / 收口后 **73**），简报正文改动只有该两行数字与「未做清单」表第 1 行的同口径替换，**无其它内容变动**。
- 含：B39 改动清单 / 权威门禁数字 / 唯一可分发安装包 / 真机帧证据 / **取证偏离** / 窄窗两说 / 活库三选项原样转述 / git 纪律事实 / 「未做（人工验收点）」清单 / 证据路径。
- **取证偏离如实写在明处**：派工书要求父窗 `PrintWindow(hwnd,hdc,2)`，但父窗 `PrintWindow` 帧恒白（sha16 `70BD5B6F1881DCEC`），真像素在 `FLUTTERVIEW` 子窗 ⇒ 实际取帧 = 子窗窗口 DC `BitBlt` + 进程内 `SetProcessDpiAwarenessContext(-4)`。
- `reports\` 被 `.gitignore` 忽略 ⇒ 简报**不进版本库**，属预期，不是漏交。

## 2. `docs\b39-plan.md` 收口（盘上回读）

- 改前：23,393 B / sha256 `C430950AEC6513D514C537E07A98780C34EDA41753C328EAAEA6672237259EDA` / 245 行 / 纯 LF。
- 改后（定稿）：**26,358 B / sha256 `2965C0DACA5DDBBACBACD8A34798A9F40C409BEB88BEA84C0D53BDC435D0E3F9` / 248 行 / 纯 LF / 无 BOM**（`crlf=0`）。中途为对齐「§7 简报指纹」做过一次小改，行数不变。
- §5.1 第 181 行：`- [ ] 第 6 环：提交简报落地，链停在人工验收点（`status=blocked`）` → `- [x] ...`，**等长替换** `- [ ] ` → `- [x] `（R6，控制器唯一有权打勾）。改后 §5.1 **未勾选 = 0 / 已勾选 = 12**（第 170–181 行逐行可查）。
- §7「收口记录」由占位模板（`<bg id>` / 空 bullet）替换为实测全文：worker 两轮 bg id、门禁全套数字、出包、装机、真机帧与判绿依据、取证偏离、窄窗口径、台账回写、活库三选项、诚实边界。标题「（第 5 环填写…）」同步改为「（第 6 环填写…）」——第 5 环写集不含 §7。
- §5.1 以外、§7 以外的所有字节未动。

## 3. 台账两次 CAS 提交回读（`docs\relay.json`，**仅经 `relay-ledger.ps1`**）

| 次序 | patch | ExpectSha256（提交前） | 提交后 sha256 | 规则行 |
|---|---|---|---|---|
| #1 | `docs\relay\stage-6-patch-append.json`（`append_stage` id=6） | `267253695D5A2C2CA660008161862DC8B26988BC8FB5BE43E99EBF0F854FB083` | `2D84FD065E02DF5A4B4D3CAA48FA69A9B2501918B078E0DCB9C1E69C77436FC8` | `LEDGER_CAS_OK` → `LEDGER_RULES_OK stages=5->6 sessions=5->5 notes=3->3` → `LEDGER_COMMITED` |
| #2 | `docs\relay\stage-6-patch-done.json`（`stage_done=6` + `stage_fields` + `ledger_docs_append` + `notes_append` + `blocked_on_append` + `set_status=blocked`） | `2D84FD065E02DF5A4B4D3CAA48FA69A9B2501918B078E0DCB9C1E69C77436FC8` | `DE1F770EA3851F41FF8810FEED1DF2237A327D4CCB31FBB072E7936ED9E0002B` | `LEDGER_CAS_OK` → `LEDGER_SESSION_REGISTERED session=mvs_3e6bdb84f4f141f7b38cbc0672733fe4 stage=6 source=stage_field` → `LEDGER_RULES_OK stages=6->6 sessions=5->6 notes=3->4` → `LEDGER_COMMITED` |

- 两次提交**各带一次 `-DryRun` 预演**，预演与实提的 sha 前后值一致。
- **`bump_current_stage` 未带**：`current_stage` 本环前后都是 6（= `max_stages`），带了就越界。
- `set_status=blocked` 被门禁接受（`set_status` 只禁 `running`）。
- `sessions` 由门禁按 `stage_field.session_id` 自动登记（`source=stage_field`），`notes` 3→4。
- `blocked_on_append` 5 条（活库三选项裁决 / git commit·push·tag / 站内替换 / GitHub Release / 窄窗证据断点），元素为纯字符串，与 B32 先例同形。

**最终台账状态回读**：`status=blocked` / `current_stage=6` / `max_stages=6` / `stages=6`（1:done…6:done，`all_done=true`，`open_stages=0`）/ `sessions=6` / `notes=4` / sha256 `DE1F770EA3851F41FF8810FEED1DF2237A327D4CCB31FBB072E7936ED9E0002B`。

## 4. 链锁释放

`LOCK_RELEASED holder=mvs_3e6bdb84f4f141f7b38cbc0672733fe4` → `LOCK_FREE path=F:\soft\00selfmade\practilog\docs\relay\.relay.lock`；`.relay.lock` 文件随释放删除。**链停在此处，不再起下一环。**

## 5. 工作树（`git status --porcelain -uall`，只读）

- stage 6 动手前基线 = **71 条**（`docs/` 32，含 `.relay.lock` / `apps/` 27 / `packages/` 11 / `AGENTS.md` 1）。
- stage 6 收口后 = **73 条**（`docs/` **34** / `apps/` **27** / `packages/` **11** / `AGENTS.md` **1**）：本环新增 3 个未跟踪文件（`stage-6-patch-append.json`、`stage-6-patch-done.json`、`stage-6-inventory.md`），`.relay.lock` 随锁释放消失（−1）。
- **零 git 写操作**：HEAD 仍 `ac2baa4`，reflog 末条提交 2026-11-30 01:16，stash 0，分支 main，tags 仅 `v1.0.0` / `v1.0.1`（11-29 旧物），无 push、无 tag、无站内替换、无 GitHub Release。

## 6. 未做 / 遗留（**人工验收点**，本环只报告不执行）

1. `git commit`（73 条工作树变更）——未做。
2. `git push` —— 未做。
3. `git tag` —— 未做。
4. **活库三项变更裁决** —— **已裁决（2026-12-01 11:47:15，用户当轮原话「保持现状，不动活库」）= 选项 A 保持现状**，见 §8；台账已 CAS 追加 note（`docs\relay.json` sha256 `FEB6A94DC8622D7C895D8A5C69B52FDC0453DC4750DADDB280AF94725017A924`，notes 4→5）。
5. 站内替换 —— 站点 `https://www.aiec.fun/actlog/` **仍供 v1.2.3**（`actlog-Setup_1.2.3_x64-setup.exe`，23,007,426 B / sha16 `E6D8C745859541EF`）；须用户当轮明确授权（R3）。
6. GitHub Release（1.2.4）—— 未创建。
7. **窄窗补证** —— 未做（理由见 §7）。
8. 仍悬：todo「part two」于 08:35:00 变 done 的来源、plan_item rowid 29 的确切手势 —— 均为**推断缺口**，不作结论。
9. 写集外、遗留未改：`tools\build\make_installer.ps1` 第 16 行 `$Version` 默认仍为 `1.0.0`（本轮以 `-Version '1.2.4'` 绕行）。

## 7. 窄窗口径：**未取证（证据断点）**

- 两说并列保留：**源码侧「不成立」**（`todo_pool_page.dart:261-264` 表头 = 固定列 + `Expanded` 标题；固定列合计 470 = 34+72+72+64+96+132（436-442 行），行标题为 `Flexible` ⇒ 宽度不足时省略而非横向溢出）；**第 4 环实测侧「疑似成立」**（960 px 最小宽度钳制下 OCR 只读到 7 个表头列中的 3 个）。
- 支撑像素帧 `b39-s4x-22-narrow-scroll1.png` 被同名重跑覆盖（盘上现为今日页帧 sha16 `43B82FAE26AEDCA5`），日志 `b39-s4x-narrow2.txt` 同样被覆盖 ⇒ 证据链断。
- 本环**不判成立、不判不成立**；**即便成立亦属既有缺陷**（列宽常量与表头结构非 B39 改动，B39 只增 `_wDone = 34`）⇒ **不计 B39 回归**。
- 不补证的理由：同名覆盖风险 + 窄窗导航折叠成顶栏（三次尝试未切到待办池页）。
- 台账、plan §7、简报三处口径统一为「未取证（证据断点）」，无「疑似成立 / 已坐实 / 不成立」当结论。

## 8. 活库三项变更：**已裁决 = A 保持现状（不动活库）**

- 活库：`D:\Program Files\actlog\userdata\actlog.db`（只读回读，收口后仍 606,208 B / mtime 2026-12-01 02:05:25 未变）。
- 读数：`TODO_TOTAL=9 / TODO_LIVE=9 / TODO_OPEN=4 / TODO_DONE=5`；`PLAN_TOTAL=30 / PLAN_LIVE=26 / PLAN_DELETED=4`；尾部行 `28|2026-12-01|早会|manual|pending`、`29|2026-12-04|计划|todo|pending`、`30|2026-12-01|B39FIXTURE|todo|pending`；夹具 todo 行 `01a22f0c-50a3-79cd-957b-ae2fc4c9a03b / B39FIXTURE / done / 1796086544036`。
- 三选项原样：**A（建议）保持现状** / **B 回滚到 `reports\b39-install\backup-20261201-b39\actlog.db`**（会一并回滚用户真实 todo 状态，风险高） / **C 只清夹具行，且必须同时清 todo 层 `B39FIXTURE` 与 plan_item rowid 30 两层**（只清一层会留下「B39FIXTURE 挂在今日计划」）。
- **只清 todo 层不构成 C 的合格执行。**
- **裁决（2026-12-01 11:47:15，用户当轮原话「保持现状，不动活库」）= 选项 A：保持现状，不动活库。** 本链对活库**未恢复 / 未删除 / 未清理任何一行**；B（回滚装前备份 `reports\b39-install\backup-20261201-b39\actlog.db`）与 C（只清夹具行、且须同时清 todo 层 `B39FIXTURE` 与 `plan_item` rowid 30 两层）**均未被选**。
- **已接受的后果**：`plan_item` rowid 28 / 29 / 30 全部保留；todo「第二部分」done 状态保留；**夹具 B39FIXTURE 仍挂在今日计划里**（todo 层 done，`plan_item` rowid 30 仍 pending）。
- 裁决落账：台账 `docs\relay.json` 经 `docs\relay\relay-ledger.ps1` 以 CAS（`-ExpectSha256 DE1F770EA3851F41FF8810FEED1DF2237A327D4CCB31FBB072E7936ED9E0002B` → 新 sha256 `FEB6A94DC8622D7C895D8A5C69B52FDC0453DC4750DADDB280AF94725017A924`）追加 note（notes 4→5），链状态保持 `status=blocked` / `current_stage=6` / `stages=6` / `sessions=6`。

## 9. 证据路径

| 用途 | 路径 |
|---|---|
| 最终简报 | `reports\b39-brief.md` |
| 计划与收口 | `docs\b39-plan.md`（§5.1 第 181 行、§7） |
| worker 报告 | `reports\b39-w1-report.md`（25,548 B / sha256 `647B0783E9EC6C34F9A7E5A1E697C1380FD7EF4E59133F9685EA22C6C902BAA8`） |
| 权威门禁 | `reports\task51-gate\summary.txt`（`RUN_AT=2026-12-01 01:38:26`） |
| 安装包 | `release\actlog-Setup-1.2.4_20261201-013949.exe`（23,006,194 B / sha16 `CE438B55F13A1575`） |
| 装机回执 | `reports\b39-install\b39-install-verify.txt` |
| 真机帧 | `reports\b39-frames\b39-s4x-frame-manifest.txt`（91 行）+ `reports\b39-frames\*.png`（目录 98 个） |
| 活库差异 | `reports\b39-install\b39-plan-item-diff.txt` |
| 台账 | `docs\relay.json`（经 `docs\relay\relay-ledger.ps1`） |
| 台账正文 | `docs\handoff-ledger-b9-w4.md` §11.60 |
| 真源快照 | `AGENTS.md` §7 / §5 坑 146 / R2 基线行 / R3 真源行 |

## 10. 本轮踩到的坑

1. **`Measure-Object -Line` 少算行数**（空行不计）：本轮一律用 `[IO.File]::ReadAllLines($p).Count`。
2. **`-like '- [ ] *'` 是通配符不是字面量**：`[ ]` 被当作字符类，`-like` / `-match` 都会误判 ⇒ 统计复选框要用 `.StartsWith('- [ ] ')`。
3. **`git status --porcelain -uall` 计数随本环自身写入漂移**：本环新增 3 个未跟踪文件、`.relay.lock` 随锁释放消失 ⇒ 「动手前基线」与「收口后实测」必须分别标注，否则两数必然打架（简报初稿的 70 条即属此类口径不一，已在收口时更正为基线 71 / 收口后 73）。
4. **台账 CAS 的 `ExpectSha256` 必须是上一次提交后回读的新 sha**，不能沿用上一轮摘要里的旧值；两次提交各带一次 `-DryRun` 预演最稳。
5. **`bump_current_stage` 在链尾是越界动作**：`current_stage` 已 = `max_stages`，stage 6 的 done patch 不带它。
6. **`set_status` 只禁 `running`**，`blocked` 合法；`blocked_on_append` 元素是纯字符串数组。
7. 窄窗取帧：**不要再重复尝试**——同名覆盖风险 + 窄窗导航折叠成顶栏，三次未切到待办池页；口径固定为「未取证（证据断点）」。
