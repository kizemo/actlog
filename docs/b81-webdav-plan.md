# B81 · WebDAV 同步方案（先出方案，再实现）

> **文档状态**：**方案稿（PLAN ONLY）**。B81 尚未实现任何代码。本批（B80 收尾）只产出本文件 + 门禁 `$patterns` 登记，**不改 `apps\**` / `packages\**` 任何一行**。
>
> **授权来源**：用户 2026-12-11 当轮决定 —— 「WebDAV 另起 B81，先出方案再实现」。
>
> **裁决变更**：本方案**推翻** B69 收口裁决 ㉟ 的第 ① 条中「**WebDAV** 延后」部分（原文：只做局域网直连，广域网 / WebDAV / 公共中继延后）。**「公共中继延后」仍然有效** —— B81 不做第三方中继服务器。局域网（LAN）能力**不被推翻**，B81 是**增量**通道。

---

## §1 背景

B69 交付了 **局域网**同步（UDP 广播发现 41337 / HTTP 41338 / 机器码 + 口令配对 / AES-256-GCM 密封体 / oplog 增量拉取 / 字段级 LWW + 冲突箱）。它的前提是 **两台设备在同一局域网、且能直连**。

实际使用中有一类场景局域网方案无法覆盖：设备不在同一网络（家庭宽带 + 蜂窝网 / 公司 + 家里）、对端设备只开不常开、或用户希望把账本托管到自己的**私有云盘 / NAS**（Nextcloud、ownCloud、SYNOLOGY、群晖 WebDAV 等）。这类场景的共同点是：**双方都能访问同一个第三方 WebDAV 端点**。

B81 的目标就是给同步引擎增加第二条通道：**WebDAV**。

## §2 目标与非目标

### 2.1 目标

| # | 目标 | 可验收口径 |
|---|---|---|
| G1 | 现有局域网同步**零回归** | 现有 `core_sync` 38 例 / `core_db` 212 例 / `core_data` 380 例 / desktop 1680 例**逐条不删不改**，新增用例只加不减 |
| G2 | WebDAV 与局域网**共用同一套密封协议语义** | 配对密钥派生、oplog 批次、字段级 LWW、冲突箱**逐字复用**，不另造加密 |
| G3 | 端到端加密不被 WebDAV 服务器破功 | 服务器上落盘的只有密文（密文自证：服务器侧读取到的 `.fluxop` 字节与明文 JSON 无共同子串） |
| G4 | 局域网 / WebDAV **双通道并存** | 同一台机器可在两条通道上各有一个对端条目；两个通道互不干扰 |
| G5 | 断网 / 断服务器时本地照常可用 | 离线可读可写（沿用 G7 门禁的既有口径，扩展一条 WebDAV 失败态） |
| G6 | 可鉴别性验收 | 每个新判据都有**好样本 / 坏样本**各跑一次的对照实验，不靠「0 命中」冒充生效 |

### 2.2 非目标（明确不做）

- ❌ **不做第三方公共中继服务器**（B69-1 ① 保留部分）。
- ❌ **不引入 CRDT / OT** —— 冲突裁决沿用字段级 LWW（`updated_at` 毫秒 + `device_id` 字典序兜底）。
- ❌ **不同步活 SQLite 文件**，不同步整个 `userdata` 目录。
- ❌ **不做多用户共享文件夹 / 团队空间** —— 一台设备一个账号，一对设备一条配对。
- ❌ **不把 WebDAV 账号口令明文落盘**（见 §5.6）。
- ❌ **不改协议体格式**（`protocolVersion` 仍为 1，见 §5.2）。
- ❌ **B81 不做浏览器端 / 第三方客户端**。

---

## §3 现状盘点（盘上回读，2026-12-11）

> 行号以当前工作树为准；实现批次启动时必须重新回读一次，行号可能漂移。

### 3.1 协议与传输层（`packages\core_sync`，纯 Dart 包）

| 位置 | 事实 |
|---|---|
| `packages\core_sync\lib\core_sync.dart` | 导出 7 个源文件：`crypto / discovery / engine / pairing / peer_store / protocol / transport` |
| `packages\core_sync\lib\src\transport.dart:183` | `class SyncServer` —— 局域网 HTTP 服务端（`start()` / `stop()`） |
| `packages\core_sync\lib\src\transport.dart:527` | `class SyncClient` —— 局域网 HTTP 客户端 |
| `packages\core_sync\lib\src\transport.dart:555` | `SyncClient.hello(String host, int port)` —— **入参是 host + port**，无 URL 概念 |
| `packages\core_sync\lib\src\transport.dart:575` | `SyncClient.pair({...})` |
| `packages\core_sync\lib\src\transport.dart:626` | `SyncClient.sync({...})` |
| `packages\core_sync\lib\src\transport.dart:79` | `typedef SyncHandler = Future<SyncResponse> Function(SyncRequest request)` —— 引擎侧只认 handler，**不认识传输**（这是好消息：引擎无需感知通道） |
| `packages\core_sync\lib\src\transport.dart:9` | `defaultRequestTimeoutMs = 5000` |
| `packages\core_sync\lib\src\transport.dart:18` | `defaultPairTimeoutMs = 20000`（配对含 100k 轮 PBKDF2，单独放宽） |
| `packages\core_sync\lib\src\protocol.dart` | `DiscoveryRequest/Response`、`PairRequest/Response`、`SyncCursor`、`SyncOp`、`SyncRequest`、`SyncResponse`、`HelloResponse` |
| `packages\core_sync\lib\src\crypto.dart` | 机器码、PBKDF2（100000 轮 / 32 字节）、AES-256-GCM（12 字节 nonce）、HMAC-SHA256 签名（`X-Fluxlog-Nonce` + `X-Fluxlog-Sig`） |
| `packages\core_sync\lib\src\discovery.dart:77` | `DiscoveryResponder` —— UDP 广播探测应答端 |
| `packages\core_sync\lib\src\engine.dart:285` | `class SyncEngine` —— `syncWithPeer()` / `handleIncoming()` / `applyRemoteOps()` / `collectUnsentOps()`（上限 500 条） |
| `packages\core_sync\lib\src\engine.dart:587` | `SyncEngine.handlerForTransport()` —— 引擎把自己的 handler 交给传输层，**传输层不直接碰数据库** |
| `packages\core_sync\lib\src\pairing.dart:103` | `class PairingService` —— `pairWithPeer()` / `sessionKeyFor()` / `loadLocalCredential()` / `ensureLocalCredential()` |
| `packages\core_sync\lib\src\peer_store.dart:137` | `class PeerStore` —— `listPeers` / `findById` / `findByMachineCode` / `upsertPeer` / `savePullCursor` / `markSynced` / `removePeer` |

### 3.2 数据层（`packages\core_db`）

| 位置 | 事实 |
|---|---|
| `packages\core_db\lib\src\migrations.dart:58` | `const int currentSchemaVersion = 11;` |
| `packages\core_db\lib\src\migrations.dart:55-56` | v11 的注释明确写着：**SQLite 不能 ALTER 追加约束** —— 这是 B81 改 `CHECK` 的关键约束 |
| `packages\core_db\lib\src\tables.dart:1699` | `TextColumn get transport => text().withDefault(const Constant('lan'))();` |
| `packages\core_db\lib\src\tables.dart:1734` | `CONSTRAINT sync_peer_machine_code_unique UNIQUE (machine_code)` |
| `packages\core_db\lib\src\tables.dart:1735` | `CONSTRAINT sync_peer_transport_check CHECK (transport IN ('lan'))` |
| `packages\core_db\lib\src\tables.dart:1702` | `TextColumn get lastHost`（空串 = 从未连过） |
| `packages\core_db\lib\src\tables.dart:1705` | `IntColumn get lastPort`（0 = 从未连过） |
| `packages\core_db\lib\src\tables.dart:1707-1711` | `cursorLamport` + `cursorDeviceId` —— **「已从该对端拉到的 lamport 上界」**，WebDAV 可直接复用 |
| `packages\core_db\lib\src\tables.dart:1693-1696` | `secretHash` / `secretSalt` —— 配对口令的**派生摘要**，不存明文 |
| `docs\schema_v1.sql` | 存在（FROZEN 的 v1 权威 DDL）；`tables.dart` 是它的逐字段转写，两者由 `test\schema_consistency_test.dart` 比对 |

### 3.3 已知硬约束（实现时必须正面处理）

| # | 约束 | 后果 |
|---|---|---|
| C1 | `sync_peer_transport_check CHECK (transport IN ('lan'))` | 写 `'webdav'` 会被 SQLite **直接拒绝** ⇒ 必须 **重建表**（v12） |
| C2 | SQLite 不支持 ALTER 追加/修改 CHECK（`migrations.dart:55-56`） | 重建表是**唯一**路径；drift 的 `TableMigration(newConstraints: ...)` 走「建临时表 → 拷数据 → 换名」 |
| C3 | `UNIQUE (machine_code)` | 同一台机器在 LAN 与 WebDAV 两条通道上各有一个条目 ⇒ 唯一键须放宽为 `UNIQUE (machine_code, transport)` |
| C4 | `findByMachineCode()` 无通道参数 | 放宽唯一键后该方法**不再唯一命中** ⇒ 必须改成 `findByMachineCode(machineCode, transport)`，调用点全量排查 |
| C5 | `pairing.dart:191` 写死 `transport: 'lan'` | 配对写入路径必须通道感知 |
| C6 | `SyncClient` 入参是 host + port | WebDAV 是 URL（含路径、端口可选、可能 https），**不能塞进 `lastHost/lastPort` 两字段** ⇒ 需要新的 URL 字段 |
| C7 | `packages\core_sync\pubspec.yaml` 依赖仅 `core_db / crypto / cryptography / drift` | **没有 `http` 包**；但 `dart:io` 的 `HttpClient` 支持自定义方法（`PROPFIND` / `MKCOL` / `MOVE`）⇒ **不新增依赖**即可实现 WebDAV（见 §5.3） |
| C8 | `apps\desktop\pubspec.yaml` **没有安全存储插件**（无 `flutter_secure_storage`） | WebDAV 账号口令的落盘方案必须显式裁决（见 §5.6、§9 未决项 Q2） |
| C9 | `defaultRequestTimeoutMs = 5000` | WebDAV 往返（公网 + TLS 握手）常超 5 s ⇒ 需要**独立超时预算**（§5.11） |

---

## §4 总体设计

### 4.1 核心思路：换载体，不换协议语义

局域网与 WebDAV 的差异只在**「字节怎么送到对端」**：

- 局域网：对端跑着我们的 `SyncServer`，HTTP 请求体是密封 JSON。
- WebDAV：对端是第三方服务器，我们把密封 JSON 当成**文件**存上去，对端来取。

因此 B81 **不改协议体**：`SyncRequest` / `SyncResponse` / `SyncOp` / `SyncCursor` 的 JSON 形状、密封方式（nonce + HMAC 签名 + AES-GCM 载荷）、密钥派生（PBKDF2 100000 轮）**逐字复用**。WebDAV 只是把「一次 HTTP 请求」换成「一组文件读写」。

**收益**：加密、冲突裁决、oplog 语义、幂等性**零改动**；风险集中在文件布局与并发写，范围可控。

### 4.2 传输抽象层

新增 `packages\core_sync\lib\src\transport_base.dart`：

```dart
/// 同步传输抽象：局域网与 WebDAV 两种实现的共同接口。
abstract class SyncTransport {
  /// 通道标识，落库到 sync_peer.transport（'lan' | 'webdav'）。
  String get transportId;

  /// 探测对端可达性并核对协议版本。
  Future<HelloResult> hello();

  /// 建立（或复用）配对关系。
  Future<PairResult> pair({required String peerMachineCode, required String password});

  /// 双向增量同步：拉对端 ops + 推本机 ops。
  Future<SyncResult> sync({required SyncCursor cursor, required List<SyncOp> ops});
}
```

实现两支：

- `LanSyncTransport` —— 现有 `SyncClient` 的**薄封装**（host/port 由构造参数给出），逻辑**逐字搬运**，不新增行为。
- `WebDavTransport`（新文件 `packages\core_sync\lib\src\webdav_transport.dart`）—— 新实现。

**引擎侧零改动**：`SyncEngine.syncWithPeer()` 内部目前直接构造 `SyncClient`。改造为「按 `peer.transport` 选传输实现」，分支点收敛到**一处工厂函数** `SyncTransportFactory.create(peer, credentials)`，其余代码不动。

> **兼容性铁律**：`SyncClient` / `SyncServer` 的**公开 API 与行为一字不改**（`core_sync` 现有 38 例是回归护栏），新接口**并行**提供。

### 4.3 WebDAV 目录布局

根目录（用户配置，如 `https://cloud.example.com/remote.php/dav/files/me/FluxLog`）：

```
fluxlog/                                  ← 用户指定的应用根
  v1/                                     ← 布局版本号（未来演进时并行开新目录）
    peers/
      <machineCode>/                      ← 每台设备**只写自己的**子树（无写竞争）
        device.json                       ← 公开档：deviceId / machineCode / displayName / protocolVersion / spoolVersion / updatedAt
        pair/<peerMachineCode>.json       ← 与某一对端之间的配对元数据：salt / keyCheck / 对端显示名 / updatedAt
        out/<peerMachineCode>/<seq>.fluxop ← 我发给该对端的 op 批次（密封密文）
        in/<peerMachineCode>/<seq>.fluxop  ← 对端发给我的 op 批次（密封密文）
```

**布局纪律**：

1. **每台设备只写自己 `peers/<own>/` 子树** —— 天然避开两台设备同时写同一目录的竞争。
2. 批次文件名用**零填充序号**保证字典序 = 写入序：`000001.fluxop`、`000002.fluxop` …
3. **上传先写 `.part` 再 `MOVE` 改名** —— 读方只认最终名，半截文件被忽略（WebDAV 的 `MOVE` 是原子的）。
4. 批次**不可变、只追加** —— 读方按文件名排序逐个吃，游标只需记「已吃到第几个」。
5. `device.json` / `pair/*.json` 是**公开元数据**（机器码、显示名），**不含**密钥；密钥只在 `.fluxop` 密文内部。

### 4.4 配对与密钥派生（WebDAV）

局域网配对是「谁先发起谁给 salt」。WebDAV 是**共享目录**，没有天然的发起方 ⇒ 改为**确定性 salt**：

```
salt = sha256("fluxlog-pair-v1|" + min(machineA, machineB) + "|" + max(machineA, machineB))[0..16]
key  = PBKDF2-HMAC-SHA256(password, salt, 100000 次, 32 字节)      ← 与 B69 逐字一致
```

- 双方各自知道**自己的**机器码，也知道**对端的**机器码（从 `peers/` 目录列举或用户手输）⇒ **谁先发起都不影响结果**。
- `pair/<peer>.json` 里的 `keyCheck = HMAC(key, "fluxlog-pair-check")` 用于**互相验证**「口令一致」，口令不一致立刻失败（可鉴别）。
- `secretHash` / `secretSalt` 两列继续沿用 B69 语义：存 `keyCheck` 与 `salt` 的摘要，**不存口令明文**。

### 4.5 批次与游标

| 项 | 取值 | 理由 |
|---|---|---|
| 单批 ops 上限 | 500 条 | 与 `SyncEngine.collectUnsentOps({limit = 500})` 对齐，避免两处口径漂移 |
| 单批密文上限 | 4 MiB | 超出则拆批；WebDAV 服务端对单文件大小限制不一 |
| 拉取游标 | `sync_peer.cursorLamport` + `cursorDeviceId` | **复用既有列**，不改表结构即可表达「已从对端吃到的批次水位」 |
| 推送幂等 | 按批次文件名去重（已吃过的 `seq` 直接跳过） | 重复上传同一批不产生重复应用 |
| 冲突裁决 | 字段级 LWW（`updated_at` 毫秒 + `device_id` 字典序）+ 冲突箱 | **沿用 B69，不改** |

### 4.6 认证与凭据（**需裁决，见 §9 Q2**）

两层凭据，必须分清：

| 层 | 凭据 | 作用 | 是否落盘 |
|---|---|---|---|
| 传输层 | WebDAV 账号 + 口令（Basic / Digest） | 连上服务器 | **必须**（否则每次连接都要人输） |
| 应用层 | 配对口令（配对时用户输入） | 派生密封体密钥 | **否**，只存 `secretHash` / `secretSalt` / `keyCheck` |

传输层凭据的三个候选：

- **A（推荐，v1 默认）**：口令用**设备本地密钥**加密后落库（密钥由 `machineCode` + 一份随机盐经 PBKDF2 派生，存在 `sync_peer` 的新列里）。安全性 = 「拿到数据库文件的人还需要拿到本机密钥文件」，比明文强，但不是硬件级。
- **B（更保守）**：口令**不落盘**，每次连接由用户输入。安全性最高，UX 差。
- **C（最合规）**：接 Windows **DPAPI / 凭据管理器**（需要新增插件依赖，越过 C8）。安全性最好，但引入平台依赖。

> **v1 默认选 A**，同时保留 B 作为「隐私模式」开关（同步页一个开关：每次连接问口令）。C 留作后续批次评估。

### 4.7 数据模型与 schema v12

**改动结构 = 版本号 +1 + 迁移分支，不允许原地改既有表的定义**（沿用 `migrations.dart` 既有纪律）。

```
schema v12 = v11 + `sync_peer` 的
  (a) CHECK 放宽：transport IN ('lan','webdav')
  (b) UNIQUE 放宽：UNIQUE (machine_code, transport)
  (c) 新增 4 列（纯加列）
```

新增列（默认值均为「未配置」，**不影响现有 LAN 用户**）：

| 列 | 类型 | 含义 |
|---|---|---|
| `endpoint` | TEXT，默认 `''` | WebDAV 根 URL（如 `https://cloud.example.com/remote.php/dav/files/me/FluxLog`） |
| `remote_user` | TEXT，默认 `''` | WebDAV 账号名 |
| `remote_secret` | BLOB，可空 | §4.6-A 加密后的账号口令密文 |
| `remote_secret_salt` | BLOB，可空 | 口令密文的派生盐 |

**为什么必须重建表**：`transport` 的 CHECK 与 `machine_code` 的 UNIQUE 都是**表级约束**，SQLite 不能 `ALTER`（C1/C2）。drift 侧用 `Migrator.alterTable(TableMigration(..., newConstraints: [...]))` 走「建临时表 → 拷数据 → 换名」。

**必须满足的一致性**：`test\schema_consistency_test.dart` 会把「全新库（onCreate 生成）」与「从 v11 升级的库」**逐项比对**（表 / 列 / 约束 / 索引）⇒ 重建分支产出的表定义必须与 `tables.dart` 生成的**逐字等价**（约束名也要一致）。这是 v12 最大的技术风险，**必须在 W1 用判别性测试钉死**。

### 4.8 双通道并存策略

| 场景 | 处理 |
|---|---|
| 同一台机器，LAN 与 WebDAV 各配一次 | `sync_peer` 两行（`transport` 不同）⇒ 依赖 C3 的 UNIQUE 放宽 |
| 同一台机器的 LAN 条目 + WebDAV 条目，**oplog 游标独立** | `cursorLamport` / `cursorDeviceId` 是**每行**的 ⇒ 天然独立 |
| 一条 WebDAV 条目指向的服务器上没有对应设备 | `device.json` 缺失 ⇒ 明确失败态「服务器上找不到该设备」，不静默成功 |
| 两条通道同时在线 | 两条通道**各自独立同步**，冲突裁决共用同一套 LWW + 冲突箱 ⇒ 结果一致（同一 op 无论从哪条通道到达，裁决规则相同） |
| 迁移期的老库 | `transport` 默认 `'lan'` ⇒ 老用户零感知，无需迁移脚本 |

### 4.9 配置与界面

**桌面端**（`apps\desktop\lib\src\pages\sync_page.dart`）：

1. 顶部新增**通道切换**（分段控件）：「局域网」/「WebDAV」。
2. WebDAV 面板：**服务器地址**（URL 文本框）、**账号**、**口令**（密码框，勾选「记住」对应 §4.6-A）、**「测试连接」**按钮（发一个 `PROPFIND` + 读自己的 `device.json`）。
3. 设备列表：WebDAV 通道下**没有 UDP 扫描**，改为「**扫描服务器**」（PROPFIND `peers/` 列目录）+「**手动输入机器码**」两个入口。
4. 每个对端条目显示通道徽标（LAN / WebDAV），并显示该通道的最近同步时刻。
5. 失败态文案**穷尽显式 case**（沿用 B69 的 `syncPairErrorText()` 体例：每个协议码一个 case，不留 default 吞掉）。

**移动端**（`apps\desktop\lib\src\mobile\mobile_sync_tab.dart`）：同样加一个「WebDAV」入口（手输服务器地址 + 账号口令 + 机器码）。

### 4.10 安全边界（明确写下来，避免误用）

| 项 | 边界 |
|---|---|
| 服务器可见内容 | 只有 `device.json`（机器码 / 显示名）、`pair/*.json`（salt / keyCheck）、`.fluxop`（**密文**） |
| 端到端加密 | `.fluxop` 内容 = AES-256-GCM 密文，密钥由配对口令派生 ⇒ **服务器无法解密** |
| 已知泄漏面 | **机器码与显示名是公开的**（服务器可见）—— 这是刻意取舍（对端要靠机器码定位目录） |
| 口令强度 | 配对口令沿用 B69（100000 轮 PBKDF2），**不强制复杂度** |
| 本地口令 | §4.6-A 的设备密钥若明文落盘，等于「拿到 db + 拿到密钥文件 = 拿到账号口令」⇒ 密钥文件必须限制 ACL（仅当前用户） |

### 4.11 失败模式与错误码

| 场景 | 判别方式 | 对用户文案 |
|---|---|---|
| 服务器不可达 / DNS 失败 | 连接异常 | 「连不上服务器」 |
| 认证失败 | HTTP 401 | 「账号或口令不对」 |
| 目录不存在 | HTTP 404 | 「服务器上没有这个目录」 |
| 权限不足（不能写） | HTTP 403 | 「这个账号没有写权限」 |
| 空间不足 | HTTP 507 | 「服务器空间不够」 |
| 超时 | 超过 WebDAV 专用预算（**15 s**，比局域网 5 s 宽） | 「服务器响应太慢」 |
| 口令不匹配 | `keyCheck` 不符 | 「配对口令不一致」 |
| 服务器上找不到对端 | `peers/<m>/device.json` 缺失 | 「服务器上找不到这台设备」 |

> **纪律**：每个错误码都必须有**可鉴别**的触发路径（自造夹具，见 §7.3），不接受「理论上会这样」。

---

## §5 分棒计划

> 每棒的写集**互不重叠**（R1）。实现批次启动时，控制器按本表逐棒派工（R8：显式模型 + effort）。

| 棒 | 范围 | 写集（唯一拥有者） | 验收判据（摘） | 测试增量 |
|---|---|---|---|---|
| **W0** | 凭据方案裁决 + 脚手架 | `docs\b81-webdav-*.md` | §9 Q2 有结论 | 0 |
| **W1** | schema v12（重建 `sync_peer` + 4 列） | `packages\core_db\lib\src\{tables,migrations}.dart`、`packages\core_db\test\b81_webdav_schema_test.dart` | v11 → v12 升级后：新 CHECK 生效（写 `'webdav'` 成功 / 写 `'ftp'` 失败）；`UNIQUE(machine_code, transport)` 允许同机双行、拒绝同机同行；**新建库与升级库逐项一致**（`schema_consistency_test` 绿） | core_db **+2~4** |
| **W2** | WebDAV 传输实现（目录布局 / 批次读写 / 列目录 / 测试连接） | `packages\core_sync\lib\src\webdav_transport.dart`、`packages\core_sync\lib\src\transport_base.dart`、`packages\core_sync\test\b81_webdav_transport_test.dart` | 对**自造 WebDAV 夹具**（§7.3）：列目录 / PUT+MOVE / GET / 404 / 401 / 403 全部按预期；`device.json` 往返逐字一致 | core_sync **+8~12** |
| **W3** | 配对（确定性 salt + keyCheck）+ `PeerStore` / `PairingService` 通道感知 | `packages\core_sync\lib\src\{pairing,peer_store}.dart`、对应测试 | 同口令双向 keyCheck 互相通过；异口令**立即失败**；`findByMachineCode` 改签名后**所有调用点**已改（编译期即证据） | core_sync **+4~6** |
| **W4** | 引擎侧双通道（工厂函数 + 游标 + 幂等） | `packages\core_sync\lib\src\engine.dart`、对应测试 | 同一批 `seq` **重复吃两次**⇒ 应用结果**逐条相同**（幂等）；WebDAV 通道下 `cursorLamport` 正确推进 | core_sync **+4~6** |
| **W5** | 桌面端 UI（通道切换 / 服务器配置 / 测试连接 / 设备列表 / 失败态） | `apps\desktop\lib\src\pages\sync_page.dart`、`apps\desktop\test\b81_webdav_sync_page_test.dart` | 界面契约：配置项可见、可保存、失败态文案穷尽、**离线可用**（沿用 G7 口径） | desktop **+6~10** |
| **W6** | 移动端 WebDAV 入口 | `apps\desktop\lib\src\mobile\mobile_sync_tab.dart`、对应测试 | 不依赖 UDP 扫描即可走 WebDAV；失败态可读 | desktop **+3~5** |
| **W7** | 仓储 + 门禁 + 台账 | `packages\core_data\**`、`tools\gates\g9_webdav.ps1`、`tools\gates\g9webdav\**`、`reports\task51-gate.ps1`（`$expect` 数字 + `$patterns` 登记） | G9 全绿；`$expect` 四包 + desktop 数字与实测逐字相等；`VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0` | core_data **+2~4** |

### 5.1 批次顺序与依赖

```
W0 ──► W1 ──► W2 ──► W3 ──► W4 ──► W5 ──► W6 ──► W7
      (schema)  (传输)  (配对)  (引擎)  (桌面)  (移动)  (门禁)
```

- **W1 必须最先**：W3/W4 依赖 `sync_peer` 的新列与新约束。
- **W2 与 W3 可并行**（不同文件），但 W3 依赖 W2 的「确定对端机器码」读取能力 ⇒ **W3 实际依赖 W2 的 `device.json` 列举**。
- **W7 最后**：门禁数字必须等各棒交付后再定。

---

## §6 门禁与判据

### 6.1 既有门禁的影响

| 门禁 | 影响 | 处置 |
|---|---|---|
| `reports\task51-gate.ps1`（主门禁） | 四包 + desktop 测试数上升 | `$expect` 与 `-ExpectDesktopTests` 同步抬，**由 W7 按实测值登记** |
| `tools\gates\g5_sync_idempotent.ps1` | 引擎分支增加 | **扩展为双通道**（LAN + WebDAV 各跑一遍），判据不加码 |
| `tools\gates\g6_schema_parity.ps1` | 两侧 `user_version` 从 10/11 → **12** | **必须同步抬**，否则 G6 假红 |
| `tools\gates\g7_offline_usable.ps1` | 同步页失败态集合变化 | 追加 WebDAV 失败态子判据，**既有 8 键逐字不动** |
| `tools\gates\g8_snapshot_recover.ps1` | 不受影响 | 保持 `ABSENT` 如实判定 |

### 6.2 新增 G9（WebDAV 门禁）

`tools\gates\g9_webdav.ps1` + `tools\gates\g9webdav\*.dart`：

| 判据 | 内容 |
|---|---|
| J1 | 夹具 WebDAV 服务起停，端口就绪 |
| J2 | `device.json` 写入 → 读回**逐字节一致** |
| J3 | 批次上传（`.part` → `MOVE`）→ 读回密文长度与 sha256 一致 |
| J4 | 对端能拉到本机批次并**解密封**（用配对派生密钥） |
| J5 | **幂等**：同一批次重复投递，第二次应用结果逐条相同 |
| J6 | **密文自证**：服务器侧文件字节与明文 JSON 无公共子串（≥ 32 字节采样） |
| J7 | 401 / 403 / 404 / 507 四类失败**各自**产出对应错误码（可鉴别） |
| J8 | 断网（夹具下线）⇒ 本地仍可读写，失败态可读 |

### 6.3 破坏性验收用自造夹具

用户既有偏好：**破坏性验收的靶子必须是自己造的夹具**。因此：

- G9 的 WebDAV 服务端是**项目内自造**的最小实现（PROPFIND / MKCOL / PUT / GET / DELETE / MOVE / 认证），**不依赖公网服务器**。
- 对**真实**服务器（Nextcloud / ownCloud / SYNOLOGY）的联调列为**人工验收清单**（§9 Q3），不进自动化门禁（不可复现）。

---

## §7 风险与回退

| # | 风险 | 影响 | 缓解 |
|---|---|---|---|
| R1 | **重建 `sync_peer` 表**后新旧库结构不一致 | 升级即坏库 | W1 用 `schema_consistency_test` 逐项比对 + 失败时**拒绝升级**（drift 迁移失败即中止，不半途升级） |
| R2 | `UNIQUE(machine_code, transport)` 放宽 ⇒ `findByMachineCode` 语义变化 | 静默取错对端 | 改签名为**必填通道参数**（编译期强制），W3 逐个调用点排查 |
| R3 | WebDAV 服务端对 `PROPFIND` / `MOVE` 支持不一 | 部分服务器不可用 | 能力探测：**`MOVE` 不可用 ⇒ 退回「临时名 + 列表过滤」**；`PROPFIND` 不可用 ⇒ 明确报错而非静默 |
| R4 | 批次文件并发写（两设备同时发） | 丢批次 | 每设备只写自己子树；批次不可变只追加；**重名即同内容** |
| R5 | 公网传输慢 ⇒ 5 s 超时不够 | 假失败 | 独立超时预算 15 s（§4.11） |
| R6 | 账号口令泄露 | 服务器被登 | §4.6-A + ACL 限制 + 可选「不记住」 |
| R7 | 范围膨胀（做到通用云盘客户端） | 拖死批次 | §2.2 非目标清单；W2 只做 §4.3 布局一种 |

**回退策略**：B81 全部代码位于**新增文件** + `sync_peer` 的新增列 ⇒ 回退 = 降级 schema（SQLite 无 down migration ⇒ **恢复快照**，沿用 `migrations.dart` 头部既定策略）+ 删除新增文件。`transport` 列的 CHECK 放宽**不可逆**（SQLite 限制），但**放宽的约束对旧数据无害**（`'lan'` 仍在集合内）⇒ 回退不需要改数据。

---

## §8 未决项（需后续裁决）

| # | 问题 | 建议 | 影响面 |
|---|---|---|---|
| **Q1** | WebDAV 与 LAN 是否允许**同一对端同时启用**（双写同一 oplog） | **允许**（§4.8：游标与裁决天然独立） | 低 |
| **Q2** | 账号口令的落盘方案（§4.6） | **A**（本地密钥加密）为 v1 默认，B 作隐私模式开关 | **高** —— 需在 W0 前拍板 |
| **Q3** | 真实服务器（Nextcloud / ownCloud / NAS）人工联调清单 | 至少 1 个 Nextcloud + 1 个 NAS | 中（W7 之后） |
| **Q4** | 是否允许**匿名** WebDAV（无账号） | **不允许**（无法区分多用户，且口令无从配对） | 低 |
| **Q5** | WebDAV 通道是否支持**自动定时同步** | v1 **仅手动触发**（与 LAN 一致），定时留后续批次 | 中 |

---

## §9 与 B80 的关系

- B80（5 项用户需求 + B80 需求 1 修复）已收口并发布 1.2.21；B81 是**下一批**。
- B81 **不改** B80 的任何代码路径；B80 的 `sync_page.dart` 会被 W5 **扩展**（加通道切换），属**新增**而非改写，既有 B80 行为与用例必须逐条不回归。
- B81 **不抬版本号**：B81 全部实现完成并通过门禁后，才评估是否出 1.2.22。

---

## §10 附录

### 10.1 计划涉及的文件清单（实现批次预览）

```
新增：
  packages/core_sync/lib/src/transport_base.dart
  packages/core_sync/lib/src/webdav_transport.dart
  packages/core_sync/test/b81_webdav_transport_test.dart
  packages/core_sync/test/b81_webdav_pairing_test.dart
  packages/core_sync/test/b81_webdav_engine_test.dart
  packages/core_db/test/b81_webdav_schema_test.dart
  apps/desktop/test/b81_webdav_sync_page_test.dart
  tools/gates/g9_webdav.ps1
  tools/gates/g9webdav/*.dart
改：
  packages/core_db/lib/src/tables.dart
  packages/core_db/lib/src/migrations.dart
  packages/core_sync/lib/src/{pairing,peer_store,engine}.dart
  apps/desktop/lib/src/pages/sync_page.dart
  apps/desktop/lib/src/mobile/mobile_sync_tab.dart
  packages/core_data/lib/src/**（WebDAV 配置仓储）
  reports/task51-gate.ps1（$expect 数字 + $patterns 登记）
```

### 10.2 命名规范

- 文件名 / 目录名：**纯英文 ASCII**（与项目既有约定一致）。
- 新增 Dart 文件顶部写职责注释（与 `core_sync` 既有风格一致）。
- 新增 `.ps1` 门禁文件：**纯 ASCII**（`PS1_ASCII_VIOLATIONS=0` 是硬判据）。
- 门禁脚本内的中文注释**一律不放**（同 C8 坑 100 的口径）。
