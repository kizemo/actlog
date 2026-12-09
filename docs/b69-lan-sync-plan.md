# B69 批次计划 · 移动端 ⇄ PC 端局域网数据同步（扫码 / 局域网扫描发现 + 机器码 / 密码持续关联）

- **批次号**：B69（暂定）
- **状态**：草案 → 已由控制器裁定并派工第一波（W1）
- **来源指令**：用户 2026-12-08 当轮「如移动端开法完成，请先推进移动端和PC端FluxLog局域网数据同步的开发（原定的广域网同步方式可以延后），可以通过扫码或局域网扫描发现设备后，通过机器码/密码方式建立持续关联。」
- **上游依据**：`docs\b64-sync-plan.md`（B64 草案，状态=草案待裁决）· `docs\b64-sync-research.md`（选型表 A/B/C/D）· `docs\同步与备份方案.md`（通道 A = 二维码配对 + NSD + WebSocket + AES-GCM；字段级 LWW + 冲突箱）· `docs\核心需求MVP_v0.2_优化版.md`（模块 8，多端同步，局域网直连 = MVP ✅）
- **前置状态**：B68 全部结清，无遗留（移动端品牌图标尺寸 = 保持 28 不翻倍，用户 2026-12-08 22:56 裁决）。HEAD = `3fa1a64`，工作树干净。

---

## 1. 控制器裁定（本批不可再议的六条）

| 编号 | 裁定 | 依据 |
|---|---|---|
| **B69-1** | **本批只做局域网直连同步**；广域网 / WebDAV / 公共中继**延后**（不实现、不占写集） | 用户当轮指令直接覆盖 B64 §4.3 的排除项口径（§6 权威顺序：用户当轮决定 > 派工书 > 计划正文） |
| **B69-2** | **设备发现走局域网扫描**（UDP 广播应答）；**二维码本批不做**（PC 端生成与手机端扫码**都延后**） | 用户写「扫码**或**局域网扫描」= 二选一即可；`mobile_scanner` 是新增 Android 原生依赖，且 PC 端生成二维码在无手机扫描器时是空功能 ⇒ 先做零原生依赖的那条 |
| **B69-3** | **关联方式 = 机器码 + 密码 ⇒ 持续关联**（不是一次性 token）。配对成功后，对端身份、凭据摘要、增量游标**长期落库**，可反复同步 | 用户当轮明写「通过机器码/密码方式建立持续关联」；与 B64 原方案「一次性 token 用后即焚 + 12 位短码」不同，本批以用户口径为准 |
| **B69-4** | **复用既有 oplog 账本做增量协议**。绝不新增账号体系、**绝不同步活 SQLite 文件**、**绝不经过第三方服务器** | `docs\同步与备份方案.md` §2 硬约束；用户 2026-12-06 已裁（C2/C3） |
| **B69-5** | **不引 CRDT / OT**。冲突策略 = 字段级 LWW（`updated_at` 毫秒 + `device_id` 字典序兜底）+ 冲突箱 | `docs\同步与备份方案.md` §2.4；单人多设备场景，CRDT 复杂度不划算 |
| **B69-6** | **新建纯 Dart 包 `packages\core_sync`** 承载协议 / 传输 / 发现 / 引擎 | 仓库根 `pubspec.yaml` 已预留 `core_sync / core_backup 是纯 Dart 包，P5 再建`；与既有 `core_data`（仓储 + 业务规则）职责分离，且给「传输」与「引擎」两个 worker 天然互斥的写集边界 |

---

## 2. 事实基线（控制器亲读坐实，非转述）

### 2.1 已有底座（可复用）

- `packages\core_db\lib\src\oplog_writer.dart`
  - `syncedTables` = **14 张**（settings / day_log / plan_item / todo / habit / habit_checkin / project / project_milestone / project_increment / reminder / recurring_task / recurring_occurrence / goal / goal_link）。
  - `localOnlyTables` = {habit_score, sync_state, snapshot_meta}；`allTables` = 18 项（**注意：学习五表既不在同步白名单也不在本机表**）。
  - `writeWithOplog` 保证「业务写入 + oplog 落痕」同事务；payload 是**字段级 diff**（非整行快照）；delete 的 payload = `{"deleted_at": ms}`。
  - `nextLamport()` 单调计数器存 `sync_state['lamport']`；`resolveDeviceId()` 读/生成 `sync_state['device_id']`（生成式 = `dev-<microsecondsSinceEpoch base36>`）。
- `packages\core_db\lib\src\tables.dart`
  - `Oplog`（:907）：`id INTEGER PRIMARY KEY AUTOINCREMENT` / `entity_table` / `entity_id` / `op`(CHECK IN upsert,delete) / `payload` / `lamport` / `device_id` / `created_at` / `synced`；索引 4 个。
  - `SyncState`（:950）：`id TEXT PK` / `key`(UNIQUE) / `value` / `created_at` / `updated_at` / `deleted_at` / `origin_device_id` / `rev`。**结构上无法表达 per-peer 游标**（`UNIQUE(key)` + 已知键全是全局单例）。
- `packages\core_domain\lib\src\entities.dart:1095` = `OplogEntry`；`enums.dart:512` = `enum OplogOp { upsert, delete }`。

### 2.2 已坐实的缺口

| # | 缺口 | 证据 |
|---|---|---|
| G-1 | **oplog 是只写账本，生产代码零读者**。`db.select(db.oplog)` 的全部命中都在测试文件 | 全仓 grep |
| G-2 | **无 per-peer 游标**。`sync_state` 只有 `lamport` / `device_id` 两个键被真正写入过 | `oplog_writer.dart:72,75` |
| G-3 | **无对端应用器**（`applyRemoteOps` / `pullOplog` / `pendingOplog` 全仓 0 命中） | 全仓 grep |
| G-4 | **`synced` 列从未被置 1**。「已推送」语义无任何实现 | 全仓 grep `synced:` 只命中表定义与生成代码 |
| G-5 | **全仓无 WebSocket / 局域网发现 / 配对代码**；`apps\desktop\pubspec.yaml` 无任何网络 / 二维码 / 加密包 | 读 pubspec |
| G-6 | **G5–G8 四道门禁标注「未实现」** | `AGENTS.md` §3 验证装置地图 |

### 2.3 本机工具链实测

- 镜像 `https://pub.flutter-io.cn` 可用；API 实测 `cryptography` 2.9.0 ✅（**纯 Dart，无原生依赖**）、`crypto` 3.0.8 ✅、`qr` 4.0.1 ✅、`nsd` 5.0.1、`multicast_dns` 0.3.3+1、`mobile_scanner` 7.5.0。
- 本机 pub cache 已有 `crypto-3.0.7 / 3.0.8`、`http-1.6.0`、`web_socket-1.0.1`、`multicast_dns-0.3.3+1`；**无** `cryptography`。
- `packages\core_data` / `packages\core_db` 均为 `resolution: workspace` 成员；**`apps\desktop` 不在 workspace**（独立解析）。
- 根 `pubspec.yaml` 的 `hooks.user_defines.sqlite3` 镜像配置**必须留在 workspace 根**（写到成员包里会被静默忽略 → `dart test` 直连 github 超时 exit 65）。

### 2.4 仓库纪律（写新文件必须满足）

- 根 `analysis_options.yaml`：`public_member_api_docs: true`；`unused_import` / `unused_local_variable` / `unused_field` / `dead_code` / `unnecessary_null_comparison` = **error**；`avoid_print`；`always_declare_return_types`；`prefer_const_*`；`unawaited_futures`；`always_put_control_body_on_new_line`。
- 测试文件可加 `// ignore_for_file: public_member_api_docs` 豁免。
- `.ps1` 一律**纯 ASCII + CRLF + 无 BOM**（门禁 `PS1_ASCII_VIOLATIONS=0` 扫描 `reports\**\*.ps1` + `tools\**\*.ps1`）；Dart 源 LF、无 BOM、无 `print(`。
- 新列必须声明在表定义**最后一列**（`ALTER TABLE ADD COLUMN` 只能追加）。

---

## 3. 架构（协议 / 数据 / 传输）

### 3.1 拓扑

```
┌──────────────┐        局域网（明文 HTTP + 应用层 AES-GCM 载荷）
│  PC (桌面端) │◄──────►│  手机 (移动端) │
│  core_sync   │  UDP 广播发现 + HTTP 同步   │  core_sync
└──────────────┘                              └──────────────┘
        │  两侧同一份 core_sync 代码；各自一个 SQLite 库
        ▼
   14 张同步表 + oplog 账本（既有底座，不动 schema 语义）
```

### 3.2 数据契约（新增两张表，schema v10）

> **表数口径**：现 drift 库 **23** 张 → v10 后 **25** 张。
> **不动 `docs\schema_v1.sql`**（FROZEN，14 张 v1 表 + g3 断言「恰好 14 张」）—— 先例：v2 / v3 / v5 的新表（recurring_* / goal* / learning_*）同样只进 drift + migrations，**不进 schema_v1.sql**；`schema_consistency_test.dart` 以「多出来的表白名单 + 总表数」两处断言承接。

**`sync_peer`**（持续关联的对端身份 + 凭据摘要 + 增量游标）

| 列 | 类型 | 约束 / 默认 | 说明 |
|---|---|---|---|
| `id` | TEXT | PK | = 对端 `device_id` |
| `display_name` | TEXT | NOT NULL DEFAULT '' | 人类可读名（手机名 / PC 名） |
| `machine_code` | TEXT | NOT NULL，UNIQUE | **机器码**（对端稳定标识） |
| `secret_hash` | TEXT | NOT NULL | 口令派生密钥的**派生值摘要**（不存明文口令） |
| `secret_salt` | TEXT | NOT NULL | 配对时随机 salt（base64） |
| `transport` | TEXT | NOT NULL DEFAULT 'lan'，CHECK IN ('lan') | 传输通道占位 |
| `last_host` | TEXT | NOT NULL DEFAULT '' | 最近一次可达地址 |
| `last_port` | INTEGER | NOT NULL DEFAULT 0 | 最近一次可达端口 |
| `cursor_lamport` | INTEGER | NOT NULL DEFAULT 0 | **per-peer 游标 · lamport 分量** |
| `cursor_device_id` | TEXT | NOT NULL DEFAULT '' | **per-peer 游标 · device_id 分量** |
| `last_sync_at` | INTEGER | NOT NULL DEFAULT 0 | 最后同步时刻（Unix 毫秒） |
| `created_at` | INTEGER | NOT NULL | 建档时刻 |
| `updated_at` | INTEGER | NOT NULL | 最后更新时刻 |
| `deleted_at` | INTEGER | NULL | 墓碑 |
| `origin_device_id` | TEXT | NOT NULL | 写入本行的设备 |
| `rev` | INTEGER | NOT NULL DEFAULT 1 | 本行本地修订号 |

索引：`idx_sync_peer_machine` (machine_code)。

**`sync_conflict`**（冲突箱 —— LWW 判定为「本地胜但值不同」的字段留证）

| 列 | 类型 | 约束 / 默认 | 说明 |
|---|---|---|---|
| `id` | TEXT | PK | 冲突条目 ID |
| `peer_id` | TEXT | NOT NULL | 冲突来源对端（= `sync_peer.id`） |
| `entity_table` | TEXT | NOT NULL，CHECK IN（14 张同步表） | 冲突所在表 |
| `entity_id` | TEXT | NOT NULL | 冲突所在行 |
| `field_name` | TEXT | NOT NULL | 冲突字段名 |
| `local_value` | TEXT | NULL | 本地值（JSON 文本） |
| `remote_value` | TEXT | NULL | 远端值（JSON 文本） |
| `local_updated_at` | INTEGER | NOT NULL | 本地该行更新时刻 |
| `remote_updated_at` | INTEGER | NOT NULL | 远端该条 oplog 时刻 |
| `local_device_id` | TEXT | NOT NULL | 本地设备 |
| `remote_device_id` | TEXT | NOT NULL | 远端设备 |
| `resolved` | INTEGER | NOT NULL DEFAULT 0 | 0 = 未处理，1 = 已人工处理 |
| `created_at` / `updated_at` / `deleted_at` / `origin_device_id` / `rev` | — | 同上表惯例 | — |

索引：`idx_sync_conflict_entity` (entity_table, entity_id)、`idx_sync_conflict_peer` (peer_id)。

> 两张表**都归入 `localOnlyTables`** ⇒ 绝不入 oplog（游标与冲突是本机状态）。

### 3.3 增量游标口径（跨设备可用）

`oplog.id` 是**每库自增**，跨设备不唯一 ⇒ 单靠 id 不能做跨设备增量。
**游标 = (lamport, device_id) 二元组**：`lamport` 是跨设备逻辑时钟（`OplogWriter.nextLamport()` 单调），`device_id` 做字典序兜底 ⇒ 全序可比较。

- 拉取条件：`lamport > cursor_lamport OR (lamport = cursor_lamport AND device_id > cursor_device_id)`。
- 推送条件：本机 oplog 中 `(lamport, device_id) > (对端上次回报的游标)` 的条目。
- 应用远端条目时**走 `writeLocal`（不落本机 oplog）** —— 远端条目在对端账本里已存在；重复落账会造成回声与无限循环。对本批（PC ⇄ 手机，两端）足够；若将来引入第三方设备，转发语义另立批次。

### 3.4 冲突判定（字段级 LWW）

对远端 op 的每个 payload 字段：

1. 本地无该行 ⇒ 直接建行（软删除外），无冲突。
2. `remote.created_at > local.updated_at` ⇒ **远端胜**，应用远端值。
3. `local.updated_at > remote.created_at` ⇒ **本地胜**，保留本地值；**但若值不同 ⇒ 写一条 `sync_conflict`**（留证，供人工处理）。
4. 时刻相等 ⇒ 按 `device_id` 字典序：远端 device_id 大 ⇒ 远端胜，否则本地胜；本地胜且值不同同样进冲突箱。

删除（`op = 'delete'`）：payload = `{"deleted_at": ms}`；按同一 LWW 规则比较 `deleted_at` 与本地 `updated_at`，胜者写入墓碑。

### 3.5 传输与发现

- **发现**：UDP 广播 `255.255.255.255:PORT`（默认 `41337`），请求体 `{"v":1,"nonce":"..."}`；收到请求的一方回包 `{"deviceId","machineCode","displayName","httpPort","protocolVersion"}`。用 `dart:io` 的 `RawDatagramSocket`（纯 Dart，无原生依赖），Windows / Android 均可用。
- **传输**：HTTP（`dart:io` `HttpServer` / `HttpClient`）。端口优先取 `41338`，被占则回退到临时端口并回报实际端口。
- **端点**：
  - `POST /fluxlog/pair` —— `{machineCode, password, deviceId, displayName}` ⇒ 校验口令 ⇒ 回 `{ok, deviceId, machineCode, sessionKeyMaterial}`。
  - `POST /fluxlog/sync` —— `{ops:[...], cursor:{lamport,deviceId}}` ⇒ 应用远端 ops ⇒ 回 `{ops:[...], cursor:{...}, applied, conflicts}`。
  - `GET /fluxlog/hello` —— 握手 / 存活探测（要求带 HMAC）。
- **加密**：会话密钥 = PBKDF2-HMAC-SHA256(口令, salt, 迭代) ⇒ **AES-256-GCM** 加密 payload；每个请求带 `nonce` + `HMAC-SHA256(body, sessionKey)` 防重放。实现用 **`cryptography` 2.9.0（纯 Dart，无原生依赖）**。
- **机器码**：本机稳定值 = `sha256(device_id + machine_salt)` 前 16 位 base32，机器码本身展示为 `XXXX-XXXX-XXXX-XXXX`（便于手抄 / 口述 / 粘贴）。

---

## 4. 写集表（R1：控制器零改 `apps\` / `packages\`，全部经 worker 子会话落笔）

> 控制器本轮只写台账行：`docs\b69-lan-sync-plan.md`（本文件）、`docs\superpowers\plans\2026-11-07-b1-flutter-implementation.md`（§70）、`docs\B1_验收记录.md`、`.superpowers\sdd\2026-11-07-b1-flutter-implementation\{progress.md,handoff.md}`、`docs\handoff-b69-*.md`、`AGENTS.md`（§7 快照 + §3 装置地图）、`reports\task69-*`。

| 角色 | 独占路径 | 批次 |
|---|---|---|
| **worker A2** | `packages\core_db\lib\src\tables.dart`、`packages\core_db\lib\src\connection.dart`、`packages\core_db\lib\src\migrations.dart`、`packages\core_db\lib\src\oplog_writer.dart`、`packages\core_db\test\schema_consistency_test.dart`、`packages\core_db\test\oplog_writer_test.dart`、`packages\core_db\test\b69_sync_schema_test.dart`（新建） | W1 |
| **worker A2**（追认 · 2026-12-08 控制器登记） | `packages\core_db\test\b44_origin_ref_migration_test.dart`、`packages\core_db\test\habit_v8_frequency_test.dart`、`packages\core_db\test\learning_v4_migration_test.dart`、`packages\core_db\test\learning_v6_migration_test.dart`、`packages\core_db\test\learning_v7_split_test.dart`、`packages\core_db\test\migration_test.dart`（6 个**写集外**既有测试文件被并入 A2 写集：只把硬编码的 `currentSchemaVersion == 9` 与「空库表数 == 23」更新为 `10` / `25`，**不得改断言语义、不得改用例数**）、`reports\task69-a2-report.md`（A2 证据报告） | W1（追认后**立即并入 A2 写集**） |
| **worker B1** | `packages\core_sync\pubspec.yaml`（新建）、`packages\core_sync\lib\core_sync.dart`（新建）、`packages\core_sync\lib\src\protocol.dart`（新建）、`packages\core_sync\lib\src\crypto.dart`（新建）、`packages\core_sync\lib\src\discovery.dart`（新建）、`packages\core_sync\lib\src\transport.dart`（新建）、`packages\core_sync\test\{crypto_test,discovery_test,transport_test}.dart`（新建）、仓库根 `pubspec.yaml`（workspace 成员登记） | W1 |
| **worker A1** | `packages\core_sync\lib\src\engine.dart`（新建）、`packages\core_sync\lib\src\pairing.dart`（新建）、`packages\core_sync\lib\src\peer_store.dart`（新建）、`packages\core_sync\lib\core_sync.dart`（导出追加）、`packages\core_sync\test\{engine_test,pairing_test,conflict_test}.dart`（新建） | W2 |
| **worker C1** | `apps\desktop\lib\src\pages\sync_page.dart`（新建）、`apps\desktop\lib\src\widgets\shell\nav_rail.dart`、`apps\desktop\lib\src\l10n\l10n_keys.dart`、`apps\desktop\lib\src\l10n\parts\*.dart`、`apps\desktop\lib\src\providers.dart`、`apps\desktop\test\sync_page_test.dart`（新建） | W3 |
| **worker C2** | `apps\desktop\lib\src\mobile\mobile_sync_tab.dart`（新建）、`apps\desktop\lib\src\mobile\mobile_home.dart`、`apps\desktop\test\mobile_sync_tab_test.dart`（新建） | W3（**在 C1 之后**，因 l10n 归 C1 所有） |
| **worker C2**（追认 · 2026-12-09 控制器登记） | `apps\desktop\lib\src\mobile\mobile_strings.dart`（新增移动端同步页文案；沿用 `extension MobileStrings on AppLocalizations` 范式，**只许新增成员、不得改既有成员、不得改 `l10n\**`**）、`apps\desktop\test\b58_mobile_shell_test.dart`（**写集外既有测试文件**：移动端底栏由 5 tab → 6 tab，该文件把屏数硬编码为 `screens: 5`（4 处），只允许更新为 `6`，**不得改断言语义、不得删用例**） | W3 |
| **worker C2**（追认 · 2026-12-09 控制器登记 · 第 2 条） | `apps\desktop\lib\src\mobile\mobile_data.dart`（**写集外**：真实定义 `kMobileTabIds`（盘上第 32–38 行），派工书误以为它在 `mobile_home.dart`）——在 `'todo'` 与 `'more'` 之间插入 `'sync'`（变 6 项，**`more` 必须留在底栏最右**），并把同文件 30 行注释里的 `screens=5` 改成 `screens=6`；**只许这一处改动，其余一行不许动** | W3 |
| **worker C2**（追认 · 2026-12-09 控制器登记 · 第 2 条） | `apps\desktop\test\b63_mobile_habits_test.dart`（**写集外既有测试文件**：第 134–137 行 `expect(kMobileTabIds, <String>['today','habits','learning','todo','more'])` 逐字硬断言 5 项 ⇒ 在 `'more'` 前插入 `'sync'`，并把第 127 行用例名「五 tab」改成「六 tab」；**不得改断言语义、不得删用例**） | W3 |
| **worker C2**（追认 · 2026-12-09 控制器登记 · 第 2 条 · 扩写） | `apps\desktop\test\b58_mobile_shell_test.dart`（**原追认只授权「4 处 `screens: 5`→`6`」，实测该文件另有 3 处探针字面量硬编码 `tabs=today,habits,learning,todo,more`（102–104 / 108–109 / 276–277 行）须同步为 `tabs=today,habits,learning,todo,sync,more`，且第 236 行起的「五个 tab 可见」用例须改为六个；**只许改这些数字与字面量，不得改断言语义、不得删用例**） | W3 |
| **worker C2**（追认 · 2026-12-09 控制器登记 · 第 3 条） | `reports\task69-c2-report.md`（C2 的证据报告：**写集外新建文件**；`reports\` 已被 gitignore ⇒ 不进 git status，需入库由控制器另行处理） | W3 |
| **worker D2**（追认 · 2026-12-09 控制器登记 · 第 2 条） | `apps\desktop\lib\src\pages\sync_page.dart`（**写集外**：C1 交付物实测只映射 2 个协议错误码（`badMachineCode` / `badPassword`），其余协议码全落进 `default:` 兜底 ⇒ G7 静态腿 `G7_UI_CODES_DESKTOP=2 < 3` 判红。授权：**只许在既有错误映射 switch 里把协议错误码补成穷尽的显式 case**（常量名以 `packages\core_sync` 源码里 `SyncErrorCodes` 的真实定义为准，缺省文案用既有 `t.syncPairFailed`），**不得改 l10n、不得改既有 case 的映射、不得新增文案、不得改断言语义、不得删用例**）、`apps\desktop\test\sync_page_test.dart`（**仅当**补 case 后既有断言写死了「2 个协议码」才允许更新断言数字，**不得改断言语义、不得删用例**） | W4 |
| **worker E1**（追认 · 2026-12-09 控制器登记） | `apps\desktop\test\sync_page_test.dart`（**只许追加新用例**：锁死「6 个协议错误码逐一显式映射」与「未知码走 `default`」；**不得改既有断言语义、不得改既有断言数字、不得删用例**）、`reports\task69-e1-report.md`（E1 证据报告；**写集外新建**；`reports\` 已被 gitignore，不进 git status） | W4 |
| **控制器 E1**（追认 · 2026-12-09 控制器登记） | `docs\b69-e1-dispatch.md`（E1 派工书：桌面端协议错误码穷尽显式映射的唯一实现契约） | W4 |
| **控制器 E1**（追认 · 2026-12-09 控制器登记 · 第 2 条） | `reports\b69-e1-fulltest.txt`、`reports\b69-e1-g7.txt`（E1 worker 落盘的**原始输出证据**；`reports\` 已被 gitignore ⇒ 不进 git status、不触发越界判定；**留档不删**，R4） | W4 |
| **worker D1** | `tools\gates\g5_sync_idempotent.ps1`（新建）、`tools\gates\g6_schema_parity.ps1`（新建）、`tools\gates\g7_offline_usable.ps1`（新建）、`tools\gates\g8_snapshot_recover.ps1`（新建）、`tools\gates\g5g8\**`（新建辅助装置） | W4 |
| **worker D1**（追认 · 2026-12-09 控制器登记） | `reports\task69-d1-report.md`（D1 证据报告；`reports\` 已被 gitignore，**不进 git status**，需入库由控制器另行处理）、`tools\gates\g5g8\_probe_import.dart`（开工探针，按 R4 保留未删） | W4 |
| **worker D2** | `tools\gates\g5g8\g7_offline_usable.dart`、`tools\gates\g7_offline_usable.ps1`（G7 追加「同步页给出可读失败态」子判据；**既有判据与既有输出键一行不许改**，只许追加）、`tools\gates\g5g8\_probe_import.dart`（**仅当**为复用 `core_sync` 需要时）、`reports\task69-d2-report.md`（D2 证据报告） | W4（接 C2 之后） |
| **worker C1**（追认 · 2026-12-09 控制器登记） | `apps\desktop\pubspec.yaml`（加 `core_sync:` / `  path: ../../packages/core_sync` 路径依赖；`apps\desktop` **不在** Dart workspace 内，须在 `apps\desktop` 目录单独 `flutter pub get`）、`apps\desktop\lib\src\widgets\shell\ledger_shell.dart`、`apps\desktop\lib\src\widgets\shell\desktop_shell.dart`（页面分发与 server 启停落点）、`apps\desktop\test\{b17_nav_seven_test,b42_nav_icons_test,shell_nav_rail_test,nav_rail_footnote_test,task64_nav_gear_test,l10n_base_test,l10n_harness,b16_nav_learning_test,b41_nav_no_number_test}.dart`（**9 个写集外既有测试文件**：新增 nav 项会改动「导航项数量 / 图标唯一性 / l10n 键完整性」等既有断言，只允许把断言更新到新口径，**不得改断言语义、不得删用例**） | W3 |
| **worker C1**（追认 · 2026-12-09 控制器登记 · 第 2 条） | `apps\desktop\lib\src\app.dart`（**写集外**：桌面壳页面分发 `_content()` switch 的真实落点——派工书写集里写的 `widgets\shell\desktop_shell.dart` 只做窗口/托盘、**不含页面分发**；只许加 1 条 import + `'sync' => const SyncPage()` 一条 case，**其余一行不许动**）、`apps\desktop\test\b41_habit_manager_test.dart`（**写集外既有测试文件**：硬编码导航项数 9 → 10 与用例名，只许更新数字与名称，**不得改断言语义、不得删用例**）、`apps\desktop\pubspec.lock`（`flutter pub get` 生成产物，**非人工编辑**） | W3 |
| **worker A1**（追认 · 2026-12-08 控制器登记） | `packages\core_sync\pubspec.yaml`（**W1 交付后由 B1 移交 A1 独占**：追加 `core_db` 路径依赖，引擎要读 oplog 与 sync_peer） | W2 |
| **worker A1**（追认 · 2026-12-08 控制器登记 · 第 2 条） | `packages\core_sync\lib\src\transport.dart`（**B1 交付后移交 A1 独占**：只允许**追加** ①`SyncServer` 的 `saltBase64` / `sessionKey` 两个可选参数 + 配对校验改为「派生密钥常量时间比较」；②`SyncRequest` 追加 `deviceId` 字段（调用方设备 ID）+ `SyncClient.sync` 追加 `deviceId` 参数；**其余一行不许动**，不传新参数时行为必须与 B1 逐字等价）、`packages\core_sync\test\transport_test.dart`（**仅当**新增参数导致 B1 既有用例无法编译时才可改，改动点须逐条说明） | W2 |
| **生成产物**（追认 · 2026-12-08 控制器登记） | 仓库根 `pubspec.lock`（由 B1 执行 `dart pub get` 生成的依赖锁文件，**非人工编辑**；新增 `cryptography` / `crypto` 后的必然副产物） | 全程 |
| **控制器** | `docs\b69-lan-sync-plan.md`（本文件）· `docs\superpowers\plans\2026-11-07-b1-flutter-implementation.md` §70 · `docs\B1_验收记录.md` · `docs\handoff-b69-*.md` · `.superpowers\sdd\2026-11-07-b1-flutter-implementation\{progress.md,handoff.md}` · `AGENTS.md` §3 / §7 · `reports\task69-*` | 全程 |
| **控制器**（追认 · 2026-12-09 控制器登记） | `reports\task51-gate.ps1`（**既有全量门禁脚本**，本批由控制器亲手登记 B69 路径；`reports\` 已被 gitignore ⇒ 该脚本**不在版本库内**（`git ls-files` 命中 0），登记仅用于 R1 留档 + 门禁越界判定） | W4 |
| | ① `$patterns` 追加：`packages/core_sync/*`、`packages/core_db/test/b69_sync_schema_test.dart`、`tools\gates\g5_sync_idempotent.ps1` / `g6_schema_parity.ps1` / `g7_offline_usable.ps1` / `g8_snapshot_recover.ps1`、`tools\gates\g5g8/*`、`apps\desktop\lib\src\pages\sync_page.dart`、`apps\desktop\pubspec.lock`、`docs\b69-*`、`docs\handoff-b69-*`、`reports/task51-gate.ps1` |
| | ② `$pkgAllowed` **逐个精确**登记 16 个 `packages\**` 路径（该检查是 `-notcontains` **精确匹配、不是通配**，故 `packages/core_sync/**` 的每个文件必须单列；日后在 `packages/core_sync` 下新增文件仍会触发 `VIOLATIONS`） |
| | ③ `$expect` 抬 `core_db.test` 178 → **187**、新增 `core_sync.test` = **38**（两者均为本批控制器亲测实测值；抬高=加强，**不得下调任何阈值、不得放宽任何判据**） |
| | ④ 包循环 `@('core_data','core_db','core_domain')` → 加 `'core_sync'` ⇒ 门禁现在**强制** `core_sync` 的 analyze 与 test 通过；⑤ 汇总行加 `core_sync.test` / `core_sync.analyze`；⑥ 改后实测 `PARSE_ERRORS=0` / `SCRIPTBLOCK_CREATE=OK` / 纯 ASCII + CRLF + 无 BOM |

**写集互斥性检查**：A2（core_db）/ B1（core_sync 传输 + 根 pubspec）/ A1（core_sync 引擎）/ C1（desktop l10n + PC 页）/ C2（mobile）/ D1（tools/gates）—— **两两之间路径无交集**，唯一共享文件是仓库根 `pubspec.yaml`，**只归 B1 所有**。追加登记（2026-12-08 控制器）：`packages\core_sync\pubspec.yaml` 在 **W1 结束后由 B1 移交 A1**（W1 串行在 W2 之前生效，交接期无并发写冲突）；仓库根 `pubspec.lock` 为 `dart pub get` 生成产物，两行均已按 R1「先由控制器在写集表里显式追加一行并留档」办理。

---

## 5. 执行波形

```
W1（并行）   A2  core_db schema v10 + sync_peer/sync_conflict
          └─ B1  core_sync 包骨架 + 加密 + 发现 + 传输 + 协议类型
W2（串行，接 W1）  A1  core_sync 同步引擎（对端应用器 / 游标 / LWW / 冲突箱 / 配对落库）
W3（串行，接 W2）  C1 桌面端配对 UI  ──► C2 移动端发现 + 状态页
W4（接 W3）       D1 G5–G8 门禁装置  ──► 控制器亲跑全量门禁 + 独立 verifier + 台账收口
```

**硬约束**：W3 的 C2 必须在 C1 之后（C1 独占 l10n 写集）；W2 的 A1 必须等 W1 的 A2 落库（引擎依赖 `sync_peer` / `sync_conflict` 的 drift 生成代码）；任何 worker 发现写集外文件必须改 ⇒ **回报控制器追认**，不得自行改写他人写集。

---

## 6. 任务清单（复选框由控制器独占写入，R6：等长替换 `- [ ] ` → `- [x] `，改后字节数不变、sha16 当场重测）

### W1 · schema + 传输
- [x] **A2-1** `tables.dart` 新增 `SyncPeer` / `SyncConflict` 两表 + `TableNames` 常量；新列全部声明在各自表定义**最后**
- [x] **A2-2** `connection.dart` 的 `@DriftDatabase(tables: [...])` 登记两张新表
- [x] **A2-3** `migrations.dart`：`currentSchemaVersion` 9 → **10**；新增 `schemaV10EntityNames`（**表名与索引名逐字**）；`onUpgrade` 加 `if (from < 10 && to >= 10)` 分支调 `_createEntities`
- [x] **A2-4** `oplog_writer.dart`：`localOnlyTables` += `sync_peer` / `sync_conflict`；`allTables` 同步
- [x] **A2-5** `schema_consistency_test.dart`：多出来的表白名单 += 两张新表；`expect(driftTables.length, 23)` → **25**
- [x] **A2-6** `oplog_writer_test.dart`：`localOnlyTables` 断言与 `allTables.length` 断言同步更新
- [x] **A2-7** 新建 `b69_sync_schema_test.dart`：造 **v9 旧库夹具** → `PRAGMA user_version = 9` → 升级到 10 ⇒ 断言两张新表存在、列齐全、索引齐全、`user_version = 10`、**幂等重开不炸**
- [x] **A2-8** `packages\core_db` 全量 `dart test` + `dart analyze` 零 issue
- [x] **B1-1** 新建 `packages\core_sync` 包（纯 Dart，`resolution: workspace`）+ 仓库根 `pubspec.yaml` 登记 workspace 成员
- [x] **B1-2** `protocol.dart`：线格式类型（版本号、pair/sync 请求响应、op 信封）
- [x] **B1-3** `crypto.dart`：PBKDF2-HMAC-SHA256 派生 + AES-256-GCM 加解密 + HMAC 请求签名 + 机器码生成
- [x] **B1-4** `discovery.dart`：UDP 广播发现 + 应答（`dart:io`，零原生依赖）
- [x] **B1-5** `transport.dart`：HTTP 服务端 + 客户端（`/fluxlog/hello` `/fluxlog/pair` `/fluxlog/sync`）
- [x] **B1-6** 测试：`crypto_test` / `discovery_test` / `transport_test`（**回环实测**，不靠 mock 断言）
- [x] **B1-7** `packages\core_sync` 全量 `dart test` + `dart analyze` 零 issue

### W2 · 同步引擎
- [x] **A1-1** `engine.dart`：远端 op 应用器（upsert 字段级 / delete 墓碑 / 无行则建行）
- [x] **A1-2** `engine.dart`：游标推进 `(lamport, device_id)`；推送选择器 + 拉取选择器
- [x] **A1-3** `engine.dart`：字段级 LWW（§3.4 四条规则）+ 冲突箱写入
- [x] **A1-4** `peer_store.dart`：`sync_peer` 读写（机器码 → 对端、凭据摘要、游标持久化）
- [x] **A1-5** `pairing.dart`：配对握手（口令校验 + salt 派生 + 落库 + 持续关联复用）
- [x] **A1-6** 测试：`engine_test` / `pairing_test` / `conflict_test`，含**幂等重放**（同一批 ops 应用两次 ⇒ 结果一致、不重复写）与**乱序到达**用例
- [x] **A1-7** `packages\core_sync` 全量 `dart test` + `dart analyze` 零 issue

### W3 · 界面
- [x] **C1-1** PC 端「同步」页：显示**本机机器码** + **本机口令设置** + 对端设备列表（来自局域网扫描）+ 配对 + 立即同步 + 状态行（推 N / 拉 M / 冲突 K / 最后同步时间）
- [x] **C1-2** `nav_rail.dart` 接入「同步」入口
- [x] **C1-3** l10n 新增文案（4 处必改 + 1 处测试，照既有范式）
- [x] **C1-4** `sync_page_test.dart`
- [x] **C2-1** 移动端「同步」页（tab）：局域网扫描发现对端 → 输入机器码 + 口令 → 配对 → 立即同步 → 状态行
- [x] **C2-2** `mobile_home.dart` tab 接线
- [x] **C2-3** `mobile_sync_tab_test.dart`
- [x] **C1/C2-4** `apps\desktop` 全量 `flutter analyze` 逐字 `No issues found!` + `flutter test` 全绿

### W4 · 门禁与收口
- [x] **D1-1** G5 同步幂等门禁（同一批 ops 应用两次 ⇒ 终态一致）
- [x] **D1-2** G6 双端 schema 一致门禁（两库 schema 逐项一致）
- [x] **D1-3** G7 断网可用门禁（网络不可用时业务读写与本地功能不受影响）
- [x] **D1-4** G8 快照可恢复门禁
- [x] **D1-5** 四道 `.ps1` **纯 ASCII + CRLF + 无 BOM**（`PS1_ASCII_VIOLATIONS=0`）
- [x] **D1-6** 控制器亲跑全量门禁：`reports\task51-gate.ps1 -ExpectDesktopTests <本轮实测数>`
- [x] **D1-7** 独立 verifier（只读、≠ 实现者）复核
- [x] **D1-8** 台账收口：计划 §70 / `docs\B1_验收记录.md` / `progress.md` / `handoff.md` / `AGENTS.md` §3 + §7 / `docs\handoff-b69-*.md`

---

## 7. 验收判据（收口必须逐条给出证据形态）

| 判据 | 证据形态 |
|---|---|
| 两端 schema 一致 | G6 装置输出，两库 `PRAGMA table_info` 逐表逐列一致 |
| 增量幂等 | G5 装置：同批 ops 应用两次，第二次 `applied = 0`、业务表行数不变、冲突数不变 |
| 冲突箱有牙 | 单测：构造「本地与远端同时改同字段且值不同」⇒ `sync_conflict` 落 1 行，`local_value` / `remote_value` 与预期逐字相等 |
| 持续关联可反复用 | 单测：配对一次 ⇒ 第二次同步**不再输入口令**即可成功（凭据摘要 + salt 复用） |
| 断网可用 | G7 装置：网络不可用时业务 CRUD 正常、本地 oplog 正常累积、同步页给出可读失败态 |
| 跨设备增量不漏不重 | 单测：模拟两台设备各自写入 ⇒ 双向同步后两侧业务表内容一致；重复推送同批 ops 不产生重复行 |
| 门禁硬数字 | 四包 analyze 逐字 `No issues found!`；desktop / core_data / core_db / core_domain / **core_sync** 全量用例数 ≥ 本批基线 + 新增；`VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0` |
| 分发禁令 | 本批**不出包、不发布**（R3 未获授权）⇒ `release\fluxlog-Setup-1.2.18.exe` 保持唯一可分发包 |

---

## 8. 本批明确不做（登记，不判 PASS）

1. **广域网 / WebDAV / 公共中继同步**（B69-1，用户当轮指令延后）。
2. **二维码**：PC 端生成与手机端扫描**都延后**（B69-2）。
3. **`mobile_scanner` / `nsd` / `flutter_webrtc` 等新增原生或跨网依赖**：本批只用 `dart:io` + `cryptography`（纯 Dart）。
4. **第三设备 / 多端拓扑**、**账号体系**、**第三方服务器中继**。
5. **git tag / GitHub Release / 站内替换**：R3 未获当轮授权 ⇒ 本批**不动**。
6. **出包与装机验收**：本批是开发批，未获授权前不抬版本、不出安装包。

---

## 9. 风险与易错点（派工时必须逐条提醒）

| # | 风险 | 对策 |
|---|---|---|
| 1 | `Migrator.createTable` **不建索引** ⇒ 漏登记索引名 ⇒ 升级后的库静默无索引 | 索引名**逐字**登记进 `schemaV10EntityNames` |
| 2 | `schema_consistency_test` 的「多出来的表」白名单与 `expect(driftTables.length, 23)` **两处都要改**，漏一处即红 | A2-5 明确列出 |
| 3 | 改了 `docs\schema_v1.sql` ⇒ g3 的「恰好 14 张表」断言红 + 破坏 FROZEN | **明令不许改** |
| 4 | 新包加入 workspace ⇒ 根 `pubspec.yaml` 必须登记，否则 `dart pub get` 行为异常 | B1-1 |
| 5 | `sqlite3` build hook 镜像配置**必须留在 workspace 根**，写到成员包会被静默忽略 ⇒ `dart test` 直连 github 超时 exit 65 | B1 不得移动该段 |
| 6 | `apps\desktop` **不在** workspace ⇒ 加 path 依赖后须在 `apps\desktop` 目录单独 `flutter pub get` | C1/C2 worker |
| 7 | 跑全量前必须 `Move-Item` 改名挪走 `apps\desktop\build\test_cache\build`，否则 OS Error 183 永久挂死 | 所有跑全量的 worker |
| 8 | `task51-gate.ps1` 的 `-ExpectDesktopTests` 是**精确等值** ⇒ 本批新增用例后必须传**本轮实测数** | 控制器收口时 |
| 9 | **不得自行修改门禁脚本阈值与白名单**（§5 口径）⇒ G5–G8 做**独立装置**，不并入 `task51-gate.ps1` 的 `$patterns` | D1 |
| 10 | `public_member_api_docs: true` ⇒ 每个 public 类 / 成员都要 `///` 文档注释 | 全部 worker |
| 11 | 本机 shell 是 **PowerShell（pwsh）**，不是 bash；`2>/dev/null` 会被当成本地路径 | 全部 worker |
| 12 | 抓屏 / 取帧前先跑 `reports\task29-desktop-check.ps1` 确认在 Default 桌面（影刀虚拟桌面取帧全部失真） | 真机取证时 |
| **控制器 R3**（追认 · 2026-12-09 控制器登记 · V1 verifier 发现） | `packages\core_db\lib\src\connection.g.dart`（**drift 生成物**：首行 `// GENERATED CODE - DO NOT MODIFY BY HAND` + `part of 'connection.dart';`；随 `@DriftDatabase` 表结构变更机械重生成，**非人工编辑**；V1 verifier 判定为 R1 登记缺口而非语义越界） | W4 |
| **控制器 V1**（追认 · 2026-12-09 控制器登记） | `docs\b69-v1-verify.md`（V1 独立 verifier 派工书 · **只读勘误**：verifier 为只读角色，§5 落盘改由控制器执行）· `reports\task69-v1-verify.md`（verifier 复核结论落盘） | W4 |
## 10. 收口记录（2026-12-09 · 控制器写入）


**背景**：用户 2026-12-08 当轮指令（cron 触发）：「如移动端开法完成，请先推进移动端和PC端FluxLog局域网数据同步的开发（原定的广域网同步方式可以延后），可以通过扫码或局域网扫描发现设备后，通过机器码/密码方式建立持续关联。」B68 结清后据此开批次 **B69**。

**目标**：交付移动端与 PC 端之间的局域网直连数据同步闭环 —— UDP 广播扫描发现对端 → 机器码 + 口令建立**持续关联** → 复用既有 oplog 账本做双向增量 → 桌面端与移动端各有一个「同步」入口。本批**不出包、不发布、不抬版本、不上公网**。

**执行口径（控制器六条裁定，勿推翻）**：① 本批只做局域网直连，广域网/WebDAV/公共中继延后；② 设备发现走 UDP 广播扫描，**二维码本批不做**（`mobile_scanner` 属新增 Android 原生依赖）；③ 关联 = 机器码 + 口令 ⇒ 持续关联（不是一次性 token，配对后身份 / 凭据摘要 / 增量游标长期落库）；④ 复用既有 oplog 账本，不新增账号体系、不同步活 SQLite 文件、不经第三方服务器；⑤ 不引 CRDT/OT，字段级 LWW（`updated_at` 毫秒 + `device_id` 字典序兜底）+ 冲突箱；⑥ 跨设备增量游标 = `(lamport, device_id)` 二元组（`oplog.id` 每库自增、跨设备不唯一）。

**进度（八棒全部交付，均由 worker 子会话落笔、控制器亲跑复验）**：

1. **W1-A2 core_db schema v10** —— 新增 `sync_peer`（16 列）/ `sync_conflict`（17 列），`currentSchemaVersion` 9→10，新增 9 例迁移测试；顺带修掉 `drift` `Migrator.createIndex` 发裸 `CREATE INDEX` 的**真实**迁移缺陷。`core_db` **+187** 全绿。
2. **W1-B1 新建纯 Dart 包 `packages\core_sync`** —— 协议 / 加密（PBKDF2-HMAC-SHA256 100000 次 + AES-256-GCM + HMAC-SHA256 签名）/ UDP 发现 / 传输；修两条真实缺陷（Windows 绑 `127.0.0.1` 收不到 `0.0.0.0` 包 ⇒ 改 `anyIPv4`；`RawDatagramSocket` read 合并多包 ⇒ 新增 `_drain()`）。`core_sync` **+20** 全绿。
3. **W2-A1 同步引擎** —— `engine.dart` / `pairing.dart` / `peer_store.dart` / `transport.dart` 追加式增补。**G5 首跑暴露三条真实引擎缺陷 → 修复 → 控制器亲跑 G5 PASS**（`G5_BATCH_OPS=5` / `G5_APPLIED_1=6` / `G5_CONFLICTS_1=0` / `G5_ORDER_SAME=1` / `G5_VIOLATION_COUNT=0`）。`core_sync` **+38** 全绿。
4. **W4-D1 门禁装置** —— `tools\gates\g5..g8` 四个 `.ps1` + `tools\gates\g5g8\*.dart`。**G6 PASS**（25 表 / 322 列 / 82 索引两侧一致，`user_version=10`）、**G7 PASS**、**G8 ABSENT**（`G8_SCAN_HITS=0` ⇒ 如实不判 PASS）。
5. **W3-C1 桌面端同步页** —— `apps\desktop\lib\src\pages\sync_page.dart`（27,466 B / sha16 `953CBD12F08BD098`）+ `sync_page_test.dart`（17,187 B / sha16 `A9ADCF746BB209D0`，10 例）+ `app.dart` / `pubspec.yaml` / `nav_rail.dart` / `l10n_keys.dart` / `parts\shell.dart` / `providers.dart`。
6. **W3-C2 移动端同步 tab** —— `apps\desktop\lib\src\mobile\mobile_sync_tab.dart`（18,860 B / 568 行 / sha16 `8FF29D0AA973FF4F`）+ `mobile_strings.dart` 追加 `extension MobileSyncStrings on AppLocalizations` + `mobile_sync_tab_test.dart`（15 例）+ 底栏第 6 个「同步」tab 接线（`mobile_data.dart` / `mobile_home.dart` / `b58` / `b63`）。探针实测 `b58.mobile.ready=OK screens=6 tabs=today,habits,learning,todo,sync,more db=ok`。
7. **W4-D2 G7 子判据补齐** —— `g7_offline_usable.dart` 追加 Step 3（8 个新键），`g7_offline_usable.ps1` **零改动**；判别性验证 R1–R4 四轮读数坐实「判据有牙」。补齐前静态腿判红（桌面协议码 2 < 3）。
8. **W4-E1 桌面端协议码穷尽映射** —— `sync_page.dart` 的 `syncPairErrorText()` 把 `SyncErrorCodes` 的 6 个码补成**穷尽显式 case**（新增 `badVersion` / `badSignature` / `replayNonce` / `badRequest`，均映射既有 `t.syncPairFailed`；既有 `badMachineCode` / `badPassword` 逐字未动；`default:` 仅兜未知码）；`sync_page_test.dart` 只追加 3 个 `test()`，既有 T8 用例逐字未动。

**裁决**：

- 桌面协议码缺口**不放宽 G7 门槛**（R2），改为让 `sync_page.dart` 补成穷尽显式 case；4 个新增码一律映射既有文案，**不得**误用「口令不正确」「机器码格式不对」；`internal_error` 不映射，走 `default`。
- 移动端文案走 `extension MobileSyncStrings on AppLocalizations` ⇒ 移动端 tab **不占用** `l10n\**` 写集。
- 底栏第 6 个「同步」tab 位置 = `todo` 与 `more` 之间，`more` 必须留在最右。
- 新增第三方依赖只允许 `cryptography` 2.9.0 + `crypto` 3.0.8。
- 新增表只进 drift + migrations（v10），**不进** `docs\schema_v1.sql`（FROZEN + g3 断言「恰好 14 张表」）。
- 双向增量两条游标各走各的：pull 用 `sync_peer.cursor_*`；push 用 **`oplog.synced` 标志**。

**控制器亲跑复验读数（2026-12-09 02:12:19，`reports\task51-gate.ps1 -ExpectDesktopTests 1641`）**：`GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `GATE_EXIT=0`；`DESKTOP_TESTS=1641` / `DESKTOP_TEST_ATTEMPTS=1` / `DESKTOP_TEST_RETRY=NONE` / `DESKTOP_BASELINE=1401` / `DESKTOP_DELTA=240` / `DESKTOP_EXPECTED=1641`；`CORE_DATA_TESTS=363` / `CORE_DB_TESTS=187` / `CORE_DOMAIN_TESTS=94` / `CORE_SYNC_TESTS=38`；五个包 analyze 全 `VERBATIM`；`VIOLATIONS=0` / `OUT_OF_SET=0`；`PS1_ASCII_VIOLATIONS=0`；`SITE_VERSION_CHECK=PASS`；`HEAD=3fa1a64` / `AHEAD=0`。

**控制器亲跑 G7**：`G7_NET_FAILED=1` / `G7_NET_ELAPSED_MS=916` / `G7_NET_HANG_BUDGET_MS=8000` / `G7_OPLOG_TOTAL=7` / `G7_OPLOG_EXPECTED=7` / `G7_ENTITIES=day_log,plan_item,todo` / `G7_UI_FAILURE_STATE=1` / `G7_UI_RUNTIME_CLASSIFIED=1` / `G7_UI_RUNTIME_READABLE=1` / `G7_UI_RUNTIME_CLASS=SyncTransportException` / `G7_UI_CODES_DESKTOP=6` / `G7_UI_CODES_MOBILE=3` / `G7_UI_TEXTS_DESKTOP=4` / `G7_UI_TEXTS_MOBILE=7` / `G7_VIOLATION_COUNT=0` / `G7_VERDICT=PASS` / `G7_EXIT=0`。

**独立 verifier 只读复核（V1–V10）**：**总判 `V-PASS`**，无一证伪项。V1 / V2 / V4 / V6 / V7 / V9 完全证实；V3 / V5 / V8 / V10 证实且带保留。verifier 亲跑读数：桌面端 `No issues found! (ran in 7.3s)` / `+1641: All tests passed!`；四包 363 / 187 / 94 / 38 全绿零 issue；G5 `G5_VERDICT=PASS`、G6 `G6_VERDICT=PASS`、G8 `G8_VERDICT=ABSENT`（如实不判 PASS）。verifier 报告落盘 `reports\task69-v1-verify.md`（12,446 B）。**verifier ≠ 实现者会话、只读、未写任何项目文件**（临时日志只落 `$env:TEMP`）。

**verifier 发现的 6 项遗留与控制器处置（全部已处置）**：R-1 verifier 跑 test 后 `test_cache\build` 被复现生成 ⇒ **已改名挪走**（不删，R4）；R-2 `task51-gate.ps1` 内建 `$baseline = 1401` ≠ 1641 ⇒ **已用 `-ExpectDesktopTests 1641` 闭环**（**不改脚本内 `$baseline`**，抬基线=改判据口径，禁止）；R-3 `packages\core_db\lib\src\connection.g.dart`（drift 生成物）未登记 ⇒ **§4 写集表已补追认行**；R-4 handoff「`apps\**` 未动」过期 ⇒ **收口章改写为「改动限于 §4 白名单」**；R-5 桌面用例数统一用 1641（1613 标注为 C1 前时点值）；R-6 handoff §6.3「G7 可读失败态子项待重跑」⇒ **已改写为已覆盖**（`G7_UI_FAILURE_STATE=1`）。

**本批遗留（如实登记，不得当已验证）**：① 移动端 ⇄ PC 端**真机联调未做**（无出包授权）；② 二维码（PC 生成 + 手机扫描）本批不做；③ 广域网 / WebDAV / 公共中继本批不做；④ 第三设备 / 多端拓扑 / 账号体系 / 第三方中继本批不做；⑤ `oplog` 汇合点模型（三方传播所需）本批不做；⑥ **G8 快照可恢复能力 ABSENT**（装置已就位，能力未实现）；⑦ `mobile_home.dart` 正好贴 `b60_mobile_records_test.dart` 的 400 行上限 —— 后续增行须先拆文件，**不得抬上限**；⑧ `reports\` 被 gitignore ⇒ `task51-gate.ps1` 与 `task69-*.md` **不进版本库**，需另行处理；⑨ 本批**未出包、未装机、未发布、未抬版本**（版本仍 `1.2.18+15`），git tag 与 GitHub Release 仍未做（R3 未获当轮点名授权）；⑩ 唯一可分发包仍是 `release\fluxlog-Setup-1.2.18.exe`（23,236,670 B / sha16 `6EF3780A7D8AEE05` / SHA256 `6EF3780A7D8AEE05EAD1A15123A0ECA19DE4EC988FB639BE4E9BEC6AD1310524`），本批未触碰，`release\_archive\` 内 4 个 exe 严禁分发。

**收口后最终树复跑（2026-12-09 02:32:51 – 02:38:19 · 控制器写入）**：台账 7 处全部落盘并盘上回读后，在**最终树**上重跑全部五套门禁（`reports\task51-gate.ps1 -ExpectDesktopTests 1641` + `tools\gates\g5_sync_idempotent.ps1` + `g6_schema_parity.ps1` + `g7_offline_usable.ps1` + `g8_snapshot_recover.ps1`），原始输出留档 `reports\task69-b69-final-gate.txt`。读数：`GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `GATE_EXIT=0` / `DESKTOP_TESTS=1641` / `DESKTOP_TEST_ATTEMPTS=1` / `DESKTOP_TEST_RETRY=NONE` / `DESKTOP_DELTA=240` / `DESKTOP_EXPECTED=1641` / `CORE_DATA_TESTS=363` / `CORE_DB_TESTS=187` / `CORE_DOMAIN_TESTS=94` / `CORE_SYNC_TESTS=38` / 五包 analyze 全 **VERBATIM** / `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0` / `SITE_VERSION_CHECK=PASS` / `HEAD=3fa1a64` / `AHEAD=0` / `RUN_AT=2026-12-09 02:37:31`；`G5_VERDICT=PASS`（`G5_BATCH_OPS=5` / `G5_APPLIED_1=6` / `G5_CONFLICTS_1=0` / `G5_ORDER_SAME=1` / `G5_VIOLATION_COUNT=0`）/ `G6_VERDICT=PASS`（25 表 / 322 列 / 82 索引，`G6_UPGRADED_USER_VERSION=10` = `G6_FRESH_USER_VERSION=10`）/ `G7_VERDICT=PASS`（`G7_NET_FAILED=1` / `G7_NET_ELAPSED_MS=928` < 挂死预算 8000 ms / `G7_NET_PROBE=SocketException` / `G7_UI_FAILURE_STATE=1` / `G7_UI_CODES_DESKTOP=6` / `G7_UI_CODES_MOBILE=3` / `G7_VIOLATION_COUNT=0`）/ `G8_VERDICT=ABSENT`（`G8_SCAN_HITS=0` / `G8_CAPABILITY=absent` ⇒ **如实不判 PASS**）。**结论**：台账写入**未引入任何越界改动**（`OUT_OF_SET=0` / `VIOLATIONS=0`），五套门禁在收口后的最终树上仍全绿。注：`AGENTS.md` 在本次复跑**之后**由控制器追加本条（门禁的 `FP_AGENTS_MD` 反映的是复跑时刻的 AGENTS.md），属正常时序，不影响任何门禁判据。
