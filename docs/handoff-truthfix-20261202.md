# B40 真源一致性订正 · 交接（2026-12-02 · 控制器会话 `mvs_3ff477a7dfe0428ca061925bbcda4372`）

> 本文件是**本轮（纯文档订正轮）**的交接入口。B40 批次的完整交接在 `docs\handoff-b40-20261202.md`（本轮已同步订正），
> 台账正文在 `docs\handoff-ledger-b9-w4.md`（本轮追加 §11.64），台账真值在 `docs\relay.json`。

## 1. 背景

B40 的实现 / 门禁 / 出包 / 装机 / 真机取证 / 发布收口**已在上一批闭合**（`docs\handoff-ledger-b9-w4.md` §11.62 真机取证补齐、§11.63 发布收口；
台账 `notes` 10 条 / `status=done` / `current_stage=6` / `max_stages=6` / `stages=6` / `sessions=6`，链 6/6 已封顶）。
平台本身无待办，但**三处真源文档落后于已发布事实** ⇒ 下一会话若照旧读数，会重复发包 / 误判门禁基线。

## 2. 本轮目标（用户当轮指令）

1. 先完整读四份真源（`AGENTS.md` / `docs\handoff-b40-20261202.md` / `docs\handoff-ledger-b9-w4.md` §11.63 / `docs\relay.json`），自行掌握背景·目标·进度·下阶段计划后再动手；
2. 控制器**不得改 `apps\**` 与 `packages\**`**（R1）；
3. 台账**只走 `notes_append`**，不得起新链、不得 bump `current_stage`；
4. 发布类动作（git commit/push/tag、站内替换、GitHub Release）**必须拿到用户当轮明确授权**才能执行（R8）。

## 3. 本轮做完的事（逐项，均在控制器写集内）

### 3.1 订正三处不一致（均为文档漏登，**非产品缺陷**）

| # | 不一致 | 订正 | 依据（盘上回读） |
|---|---|---|---|
| ① | `AGENTS.md` §2 R2 门禁基线仍写 desktop **+1313** / core_data **+266** | desktop `+1313 → +1319`（阶梯补 `1313(B39 +3) → 1319(B40 +6)`）、core_data `+266 → +274`（2026-12-02 实测，旧记 +266 已过期） | `reports\task51-gate\summary.txt`：`RUN_AT=2026-12-02 00:14:06` / `GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `DESKTOP_TESTS=1319=DESKTOP_EXPECTED` / `CORE_DATA_TESTS=274` / `CORE_DB_TESTS=144` / `CORE_DOMAIN_TESTS=91` / `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0`（四包 analyze 逐字 `No issues found!`） |
| ② | `AGENTS.md` §2 R3 分发禁令最新真源行仍是 **B39**（写着「可分发 = 1.2.4」「站内仍提供 v1.2.3」「GitHub Release 未发」） | §2 R3 **顶部新增 B40 真源行**：可分发 = `release\actlog-Setup-1.2.5_20261202-001657.exe`（23,008,745 B / sha16 `B8CCB674E66E693B` / 全串 sha256 `B8CCB674E66E693BA3ECAD7E833D5725D136F24BC48C8FD33594F9F8CBA789AC` / mtime 2026-12-02 00:17:31）、`release\` 顶层 exe 计数 **1**、旧 1.2.4 包改名归档 `reports\_release_archive_b40\`（**未删**，R4）、站内 = 1.2.5、GitHub Release `v1.2.5` 已发、门禁 1319/274/144/91、装机三判据、真机 43 帧 run6 全绿、git HEAD = 远端 main = `dd8c2ef5…`、tag `v1.2.5` 剥离后 = `0ae4ae2c…` ⇒ 覆盖下方 B39 / B38 / B37 / B36 / B35 / B34-PKG / B30 / B28 及更早全部旧读数 | `release\` 顶层实盘计数 = 1；`gh api repos/kizemo/actlog/releases/tags/v1.2.5` 回读 asset digest `sha256:b8ccb674…789ac` 与本地包逐位一致；`reports\b40-publish\*` 回执 |
| ③ | `docs\handoff-b40-20261202.md` §5 留着未替换的占位符 `{LEDGER_SHA}` | 当场回读填实为台账新 sha256 `23C78BA7DF9C49F35E00C85F59A2C387D1E748EE41832A3193C3437996F84D7B`；同时 §7 证据表台账行改 notes=11、§11 诚实边界新增第 ⑦ 条、§4.2 遗留表新增「站内边缘缓存窗口」行、§6.4 活跃读数 notes 9→11、§8 登记边缘缓存坑 | 占位符成因：上一轮回填脚本 `rep()` 把编辑追加到**模块级全局列表**、局部列表从未被填充 ⇒ `apply()` 拿空列表静默写回原内容（判据 = 日志只有 `[SAVED]` 没有 `[OK]`）；本轮脚本改为**逐条 anchor 命中数 == 1 才落盘**，否则零副作用中止 |

### 3.2 新登记口径（可复用）

**判定站内替换是否成功，必须 cache-bust 读源站，不得据裸读判「未替换」。**

2026-12-02 10:40 实测：

- 裸读 `https://www.aiec.fun/actlog/version.json` ⇒ `version=1.2.4`，响应头 `Cache-Control: max-age=7200` / `Age=4410` / `ETag W/"6b0ed75b-7d9"` / `Last-Modified Tue, 01 Dec 2026 14:19:07 GMT`；
- cache-bust 源站实读（`?cb=<unix ts>`）⇒ `version=1.2.5` / `bytes=23008745` / sha256 `b8ccb674…789ac` / history `[1.2.4,1.2.3,1.2.2,1.0.1]`（`ETag W/"6b0f75e0-c31"` / `Last-Modified Wed, 02 Dec 2026 01:35:28 GMT`）；
- `download.php` ⇒ `302 → ./actlog-Setup_1.2.5_x64-setup.exe` + `X-Latest-Version: 1.2.5` + `Cache-Control: no-store, must-revalidate, no-cache`；
- 新包 HEAD（cache-bust）`200` / `content-length=23008745`；旧 1.2.4 直链 `404`。

⇒ **站内替换成功**（§11.63 记录准确）；裸读拿到旧清单是**边缘缓存窗口**（`Age=4410` ⇒ 边缘副本约 09:26 入缓存，早于源站 09:35:28 的替换，TTL 至约 11:26）。
误判代价：会误报「未替换」并**重复发包**。主下载入口 `download.php` 为 `no-store` ⇒ 不受影响。

### 3.3 台账（只走 `notes_append`）

- 提交姿势：`docs\relay\relay-ledger.ps1 -Action commit -DryRun -ExpectSha256 <回读 sha> -Patch docs\relay\b41-truthfix-patch.json` → 再正式 commit。
- 标记链：`LEDGER_CAS_OK` → `LEDGER_RULES_OK` → `LEDGER_DRYRUN verified=true` → `LEDGER_COMMITED`（exit 0）。
- 结果：`notes 10 → 11`，`stages 6→6` / `sessions 6→6` / `current_stage 6→6` / **`status` 保持 `done`** ⇒ **未起新链、未 bump current_stage**。
- 盘上新 sha256 = `23C78BA7DF9C49F35E00C85F59A2C387D1E748EE41832A3193C3437996F84D7B`（61,142 B / CRLF，`updated_at=2026-12-02T10:55:04.6959187+08:00`）。
- 台账正文 `docs\handoff-ledger-b9-w4.md` 追加 **§11.64**（含背景、三处不一致、边缘缓存事实、订正内容、台账口径、本轮未做、证据路径）。
- 台账条目正文另存 `docs\relay\b41-truthfix-note.txt`，机器补丁 `docs\relay\b41-truthfix-patch.json`。

### 3.4 落盘脚本与备份（R4：不删文件）

- `reports\truthfix-20261202\fix_truth.py`（首版，因 R3 锚点失配零副作用中止）→ `fix_truth2.py`（真实中文锚点版，实际生效）→ `fix_truth3.py`（活跃读数收尾）→ `backfill_verify.py`（sha 回填 + 复核）。
- 锚点失配根因（值得记住）：AGENTS.md §2 R3 里 B39 真源行**上面一行是个孤立的 `-`**（不是空行）⇒ `"\n\n- **…B39"` 锚点命中 0；改用纯锚点（命中 1）+ `\n` 插入即可。
- 所有写前备份在 `reports\truthfix-20261202\backup\`（`*.bak` / `*.pre-sha-backfill` / `*.pre-v3`）。

## 4. 本轮**未做**（诚实边界）

- **未改任何 `apps\**` / `packages\**` 文件**（R1）——盘上 `VIOLATIONS=0` / `OUT_OF_SET=0`（git 写集仅 6 个控制器文件）。
- **未 commit / push / tag** 本轮订正内容（发布类动作，需用户当轮授权，R8）。工作树当前有 6 个待提交路径：
  `AGENTS.md` / `docs/handoff-b40-20261202.md` / `docs/handoff-ledger-b9-w4.md` / `docs/relay.json` / `docs/relay/b41-truthfix-note.txt` / `docs/relay/b41-truthfix-patch.json`（外加本文件）。
- **未主动 purge 站内边缘缓存**（同上，纯发布类动作）；默认等 TTL 自愈（约 11:26 后裸读即拿到 1.2.5）。
- 未删除任何文件；未代拟 B41 调整点（**须用户亲列**）。
- 未重跑门禁：本轮零产品代码改动，R2 基线取的是 `reports\task51-gate\summary.txt` 的权威读数（`RUN_AT=2026-12-02 00:14:06`），**不是本轮重跑**。

## 5. 遗留（B41 候选，**须用户亲列，不代拟**）

1. 窄窗「宽度不足则换行居中」真机补证（1656 px 宽未触发换行分支；取证脚本 `WINDOW_=0x0` 与窄窗 OCR 异常需先修）；
2. AJ-01 全角括号 marker 溢出（B38 遗留，未做）；
3. `live db plan_item` 30 → 31 的来源坐实；
4. `apps\desktop\test\task63_w7_l10n_test.dart` 三条旧列头断言清理（需用户点头，属既有文件改动）。

## 6. 证据路径（全路径）

- 门禁权威读数：`F:\soft\00selfmade\practilog\reports\task51-gate\summary.txt`
- 装机回执：`F:\soft\00selfmade\practilog\reports\b40-install\b40-install-verify.txt`
- 真机全绿：`F:\soft\00selfmade\practilog\reports\b40-frames-run6.log` + `F:\soft\00selfmade\practilog\reports\b40-frames\`
- 发布回执：`F:\soft\00selfmade\practilog\reports\b40-publish\b40-git-push-125.txt` / `b40-site-publish-125.txt` / `b40-site-verify-125.txt` / `gh-release-notes-125.md`
- 本轮产物：`F:\soft\00selfmade\practilog\reports\truthfix-20261202\`（脚本 + `backup\` + `verify.txt` + `verify-final.txt`）
- 真源：`F:\soft\00selfmade\practilog\AGENTS.md`（§2 R2/R3、§7 新增本轮快照条）/ `F:\soft\00selfmade\practilog\docs\handoff-b40-20261202.md` / `F:\soft\00selfmade\practilog\docs\handoff-ledger-b9-w4.md`（§11.64）/ `F:\soft\00selfmade\practilog\docs\relay.json`

## 7. 下一会话怎么读

1. `AGENTS.md`（唯一真源：§2 铁律 / §3 装置地图 / §5 坑位 / §7 快照【本轮新增条目在最前】/ §8 维护口径）；
2. 本文件 + `docs\handoff-b40-20261202.md`（B40 全量交接）；
3. `docs\handoff-ledger-b9-w4.md` §11.62 / §11.63 / §11.64（台账正文）与 `docs\relay.json`（台账真值，notes=11 / status=done / current_stage=6/6）；
4. 台账链 6/6 已封顶 ⇒ **不得重启接力链**；要续批走「用户当轮下令后先归档现台账再起新链」或「单会话内派 worker 收口、台账只走 `notes_append`」。
