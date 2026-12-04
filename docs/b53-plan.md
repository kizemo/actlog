# B53 计划书 · 站内 version.json 与包一致性纳入门禁自动项

- 批次号：B53
- 日期：2026-12-04
- 性质：**纯控制器批**（台账 + 门禁装置），`apps\**` / `packages\**` 零改动
- 承接来源：`docs\handoff-b52-20261204.md` §9 下阶段计划第 3 项

## 1. 背景

B52 收口后，「唯一可分发包 = `release\` 顶层那一个 exe」与「站内 `version.json` 描述的就是这个包」
这两件事仍然靠**人工同步**判定：

- 出包后要人肉记得把 `version.json` 的 version / bytes / sha256 改成新包；
- 上传后要人肉记得回读公网 `version.json` 确认改过来了；
- 中间任何一步漏做，站内就会把访客指向旧版本或指向不存在的包。

AGENTS.md §2 R3 把「唯一可分发包」列为铁律，但**当时没有自动判据**去守它，只能靠人眼。

## 2. 本批目标

给「站内 `version.json` 与 `release\` 唯一包是否逐字对应」建一个**自动判据**，并接进门禁，
把这条从人工同步面里拿掉。

## 3. 判据定义（问一个不变量，两条腿比）

不变量：**站内 `version.json`（含 `study/software/version.json` 副本）描述的，必须恰好是
`release\` 顶层那唯一一个安装包。**

比对字段（四项全中才算过）：

| 字段 | 含义 |
|---|---|
| `version` | 版本串，如 `1.2.15` |
| `bytes` | 包字节数 |
| `sha256` | 包 sha256（小写十六进制） |
| `platforms.windows-x86_64.url` | 下载 URL 必须含同一版本号 |

两条腿：

- **腿 1（本地·离线）**：发布暂存目录 `E:\办公文件\L1网站\actlog`
  → 根 `version.json` 与 `study/software/version.json` 必须**逐字节一致**，且四项字段与 `release\` 包相符。
  暂存目录里的安装包副本只作**信息项**比对，不参与判定（上传工具可能改名）。
- **腿 2（公网·在线）**：`https://www.aiec.fun/actlog/version.json` 与
  `.../study/software/version.json` 必须逐字节一致且四项相符；
  另加 `download.php` 与 `study/software/download.php` 子判据：
  **访客不得被导向别的版本**（3xx 的 `Location` 含本版本号，且 `x-latest-version` 相符）；
  端点 404 ⇒ 该子项 SKIP。

判定：

- 任一腿 FAIL ⇒ `SITE_VERSION_CHECK=FAIL`（exit 1），并给出 `SITE_REMEDY`。
- 两条腿都 SKIP（无暂存目录 / 断网 / `release\` 无包或多于 1 包之外的情形）⇒ `SKIP`（exit 2），**不判红**。
- 其余 ⇒ `PASS`（exit 0）。

> 口径依据 AGENTS.md §2 R5：**拿不到证据 ≠ 有缺陷**。断网、无暂存目录 ⇒ SKIP；
> 而「暂存目录在、`version.json` 与包对不上」⇒ 有证据 ⇒ FAIL。

## 4. 装置

| 项 | 路径 |
|---|---|
| 判据装置 | `reports\b53-site-version-check.py`（纯 ASCII，Python 3） |
| 负控运行器 | `reports\b53-negctl-run.py` |
| 门禁补丁器 | `reports\b53-patch-gate2.py` |
| 门禁脚本 | `reports\task51-gate.ps1`（新增 B53 判据块 + summary 键） |

装置输出**一律 `KEY=VALUE`**，非 ASCII 路径用 `backslashreplace` 转义（控制台编码不会炸）。

## 5. 负控（判据必须有牙）

靶子**只用自造夹具**（`reports\b53-negctl\run-<stamp>\`），不碰真实站点任何写操作。

| 例 | 样本 | 期望 |
|---|---|---|
| NC1 | 假包 + 相符的暂存 `version.json` | exit 0 / PASS |
| NC2 | 同上，`sha256` 改一个字符 | exit 1 / FAIL |
| NC3 | 同上，`bytes` 改 1 | exit 1 / FAIL |
| NC4 | `release\` 放两个包（R3 唯一性） | exit 1 / FAIL |
| NC5 | 无暂存 + 无公网 | exit 2 / SKIP |
| NC6 | 假包对真实公网站点（只读） | exit 1 / FAIL |

## 6. 门禁接入

插入点：`reports\task51-gate.ps1` 中 PS1 ASCII 扫描块之后、`$verdict` 计算之前。

- 装置缺失 / `python` 不在 PATH ⇒ `SITE_VERSION_CHECK=SKIP`，**不判红**；
- 装置判 FAIL ⇒ `$failures += 'SITE_VERSION_CHECK=FAIL'` ⇒ 门禁 FAIL；
- summary 新增 `SITE_CHECK_EXIT=` 与全部 `SITE_*` 键。

**已知副作用（如实登记）**：「待发布窗口」（`release\` 已放新包、站内还是旧版）会判红。
这是**有意的压力**——这个窗口正是过去漏同步、漏上传的时段。解法二选一：
把包发布到站内，或在发布前把包移出 `release\`。

补丁器守则：目标文件必须保持纯 ASCII、无 BOM、不新增 lone LF，且**插入点之外字节逐字不变**
（去掉插入块后必须还原成原始字节）。

## 7. 台账更新（本批同步收口）

- `AGENTS.md` §2 R3：新增一条 B52/B53 真源行（取代下方全部旧读数），订正「唯一可分发包」与站内版本陈述；
- `AGENTS.md` §3：装置地图加 B53 一行；
- `AGENTS.md` §7：当前状态快照加 B53 条目；
- `README.md`：订正「站内仍是旧版」这句过期陈述；
- `docs\handoff-b53-20261204.md`：本批交接文档。

## 8. 验收口径

- 门禁全量跑：`-ExpectDesktopTests 1445`，期望 `GATE_VERDICT=PASS`、
  `VIOLATIONS=0`、`OUT_OF_SET=0`、`PS1_ASCII_VIOLATIONS=0`、
  `SITE_VERSION_CHECK=PASS`；
- 负控 6 例全中；
- 门禁脚本改后仍纯 ASCII / CRLF / 无 BOM，PowerShell 解析错误数 = 0。

## 9. 本批不做（人工验收点，须当轮授权）

- `git tag` / GitHub Release（1.2.15 仍未打 tag）；
- 站内重新上传 / 版本号抬升；
- 产品代码改动（`apps\**`、`packages\**` 零改动）。

## 10. 任务清单

- [x] T1 建判据装置 `reports\b53-site-version-check.py` 并跑通
- [x] T2 跑负控六例（好样本 PASS / 坏样本 FAIL / 不可判 SKIP）
- [x] T3 用补丁器把 B53 判据接入 `reports\task51-gate.ps1`
- [x] T4 跑门禁全量（`-ExpectDesktopTests 1445`）并回读 `summary.txt`
- [x] T5 订正 AGENTS.md §2 R3 / §3 / §7 与 README 过期陈述
- [x] T6 写 `docs\handoff-b53-20261204.md`
- [ ] T7 向用户征询两个人工验收点（tag/Release、commit+push）
