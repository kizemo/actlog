# B64 · 同步技术调研（GitHub / pub.dev，2026-12-06）

- 落盘：2026-12-06 21:3x GMT+0800 · 控制器会话 `mvs_45a5afe7100e40afbfd95d63effb5c9b`
- 触发：用户当轮裁决 D1-a ＝「导入、导出要做，希望通过 P2P 方式同步，来实现无服务器同步。请在 GitHub 仓库对同步软件进行调研，查看有无成熟的方法可以引入」。
- 上游文件：`F:\soft\00selfmade\practilog\docs\b64-sync-plan.md`（方案草案，本文件为其调研附录，不替代其正文）
- 状态：**调研完成 + 选型建议已定，等用户就 §6 选型表做最终确认后再派实现 worker**。

## 1. 用户约束（verbatim，同轮裁决）

- 「手机端软件需要能实现和 PC 端的数据同步，但不希望建立账号系统和在服务器上传数据。」（上一轮）
- 「导入、导出要做，希望通过 P2P 方式同步，来实现无服务器同步。请在 github 仓库对同步软件进行调研，查看有无成熟的方法可以引入」（本轮 D1-a）

推导出四条硬约束：
- **C1 双向增量同步**（不是单向备份、不是手动搬运）。
- **C2 无账号体系、无第三方服务器中继**（数据不经过任何非本机进程）。
- **C3 同步发生在 App 内部**（用户装的是 PractiLog 移动端 + PractiLog 桌面端，不应被要求另装第三方同步软件才能用）。
- **C4 导入 / 导出必须同时具备**（离线搬家、备份、跨设备一次性搬运）。

## 2. 调研方法（可复现）

- GitHub 元数据：`GET https://api.github.com/repos/{owner}/{repo}`（取 stars / pushed_at / license.spdx_id / archived / language），**本轮实测取值**，非转述。
- 包元数据：`GET https://pub.dev/api/packages/{name}`（取最新版本号 / 发布时间）。
- 方案文本检索：web 检索交叉核对（仅用于了解各方案工作方式，结论以仓库/包元数据为准）。

## 3. 候选清单与实测元数据（本轮实测）

| 候选 | 仓库 / 包 | stars | 最后推送 | 许可 | 归档 | 对我们的适配度 |
|---|---|---|---|---|---|---|
| Syncthing 核心 | `syncthing/syncthing` | 91,361 | 2026-12-06 | MPL-2.0 | 否 | 文件级同步，需外部进程/配置；**我们不同步活 SQLite 文件**，只能同步导出包 ⇒ 退化为「导出包 + 文件夹同步」，不值得引入 |
| Syncthing Android 客户端 | `syncthing/syncthing-android` | 4,298 | 2024-12-03 | MPL-2.0 | **是（archived）** | 上游已归档 ⇒ 手机端要靠社区 fork，**不能作为 App 内嵌方案** |
| LocalSend | `localsend/localsend` | 102,479 | 2026-12-05 | Apache-2.0 | 否 | Flutter 写的局域网 P2P 传输（多播发现 + HTTPS），零账号零云；**协议公开**（`localsend/protocol` 605★，2026-08-07 更新）⇒ 思路可借鉴/部分兼容 |
| magic-wormhole | `magic-wormhole/magic-wormhole` | 23,137 | 2026-11-26 | MIT | 否 | PAKE 配对短语 + 直连（需 rendezvous 服务器做中继兜底）；**有服务器参与**，与 C2 冲突 ⇒ 只借其「配对短语」理念 |
| croc | `schollz/croc` | 41,114 | 2026-12-06 | MIT | 否 | 同上，CLI 进程级工具，无法内嵌 |
| Nearby Connections | `google/nearby` | 994 | 2026-12-05 | Apache-2.0 | 否 | Android SDK 强，**PC 端只有官方 app** ⇒ 需用户另装软件，违反 C3；`nearby_connections` 包 4.3.0 停在 2025-02-19 |
| flutter_webrtc | `flutter-webrtc/flutter-webrtc` | 4,499 | 2026-12-03 | MIT | 否 | 包 `flutter_webrtc` 1.7.0（2026-11-27）；WebRTC DataChannel 可纯 P2P，但 ICE 通常需 STUN/TURN（外部服务器）⇒ 与 C2 有张力，仅适合同网 host candidate |
| flutter_pear（Pear/Hyperswarm/Hypercore） | `HolepunchTo/pear` | 440 | 2026-12-04 | Apache-2.0 | 否 | 包 `flutter_pear` **0.4.15（2026-11-30，仍 <1.0）**；最贴需求（无服务器 + 追加日志 + 配对码 + E2E），但移动端要内嵌 Bare worklet、桌面端要拉起 bare CLI 子进程 ⇒ 打包/调试成本高、pre-1.0 API 可能破坏 |
| Atomic / Loro | `ontola/atomic-server` | 1,647 | 2026-12-06 | **NOASSERTION（混合）** | 否 | Rust CRDT 同步 + FFI，官方称「不连服务器也能用」，但需 Rust 工具链、首次原生编译约 10 分钟、许可不单一 ⇒ 本批不引入 |
| nsd / flutter_nsd | `sebastianhaberey/nsd`（包 `nsd` 5.0.1，2026-04-04） | — | — | — | — | 纯 Dart NSD 服务发现，可用于局域网发现（若走自研通道时选用） |
| multicast_dns | `flutter/core-packages`（包 0.3.3+1，2026-06-09） | — | — | — | — | Flutter 官方多播 DNS 发现包，纯 Dart |
| flutter_p2p | `mintware-de/flutter_p2p`（包 0.1.1，**2019-12-20**） | — | — | — | — | 早已停更，不考虑 |
| flutter_synckit | pub（0.0.3，2026-04-18） | — | — | MIT | — | WebDAV 通道 ⇒ **需要服务器**，与 C2 直接冲突，排除 |

## 4. 逐条结论

1. **「引入一个成熟同步程序」这条路对 C3 是死的**：Syncthing / LocalSend / wormhole / croc 全是**独立进程或独立 App**。用户装的是我们自己的移动端与桌面端 App，引入它们等于要求用户额外装软件并配置，还把我们的数据库语义降级成「同步文件夹」。所以**不引入同步程序本体**。
2. **可引入的是「传输层库」**：真正值当引入的是两类东西——①成熟的多播/NSD 发现包（纯 Dart：`nsd` / `multicast_dns`）；②成熟的 P2P 传输库（`flutter_webrtc`，MIT，活跃）。二者都能内嵌进我们的 App，满足 C3。
3. **但 WebRTC 的默认路径要外部 STUN/TURN**，与 C2 冲突；纯局域网可以只用 host candidate 自签对（把 offer/answer 塞进二维码，即用户想要的「扫码 + 密钥」），但工程复杂度和调试成本明显高于「多播发现 + HTTPS」。
4. **增量协议层没有值得引入的 Dart 库**：我们的数据模型是 SQLite 表行 + 既有 oplog（14 表白名单、lamport 单调计数、墓碑删除），不是文档也不是 CRDT 图。Atomic/Loro 强推 CRDT 会推翻既有 LWW 口径并引入 Rust 工具链。**这层自研，成本集中在 4 个可单测的纯逻辑件**：对端增量应用器、游标、幂等去重、LWW 合并。
5. **导入/导出与增量同步共用一套逻辑**：导出包＝「oplog 增量 或 全量快照 + manifest + SHA-256 + AES-GCM 密文」；导入＝「解密 → 校验 → 幂等应用」⇒ 走的是同一套增量应用器，额外成本很小，却同时满足 C4 和「不引第三方」。

## 5. 结论：推荐架构（三层 + 一条并行通道）

```
┌ 呈现层   移动端「同步」页 ／ 桌面端「同步」页（配对码 + 二维码 + 同步日志）
├ 协议层   SyncEngine：拉增量（游标）→ 幂等应用 → LWW 合并 → 回写本地 oplog
│           ＋ ImportExport：导出 .actsync 加密包 ／ 导入并幂等应用
├ 传输层   Discovery：多播/NSD 局域网发现（纯 Dart 包）
│           ＋ Channel：HTTPS/TLS 分块传输 + AES-GCM 会话密钥（App 自实现，不引第三方同步程序）
└ 持久层   既有 oplog（core_db oplog_writer.dart：syncedTables 14 表 / lamport / 墓碑）
```

- **配对**：PC 端生成一次性会话密钥（AES-GCM-256）＋ 12 位人工码，**二维码内承载 {版本, 设备名, 局域网地址:端口, 会话密钥, 人工码}**；手机扫码即建立互信（同密钥＝共享秘密，无需服务器），人工码为手机无法扫码时的备选。**密钥解决信任建立，不承担传输路径**。
- **导入/导出并行通道**：①同一局域网内用上面的通道互传 `.actsync` 包；②用户自行拷贝文件（USB / 聊天软件 / 网盘）——两种都不需要服务器。
- **传输层库的可选加料**：若后续要跨网再评估 `flutter_webrtc`（MIT，已活跃）；本批**不引入**（STUN/TURN 与 C2 有张力、跨网本身被 D1-b 排除）。

## 6. 选型表（需用户最终确认，见 §7）

| 方案 | 内容 | 引入依赖 | 代价 | 结论 |
|---|---|---|---|---|
| **A（推荐）** | 自研 App 内同步：多播发现 + HTTPS 传输 + AES-GCM 会话密钥 + 复用 oplog 的增量协议；导入导出走 `.actsync` 加密包 | 仅纯 Dart 发现包（`nsd` 或 `multicast_dns`）＋ 现有 `http`/`crypto` | 协议层 4 件自研逻辑，可离线单测 | **建议采用** |
| B | 引入 `flutter_webrtc` DataChannel 做通道 | 原生插件（Android/Windows） | 需 ICE/STUN 兜底、多平台调试重 | 留作跨网备选，本批不做 |
| C | 引入 Syncthing/LocalSend 作为外部同步程序 | 需用户另装并配置 | 违反 C3；降级为文件夹同步 | 排除 |
| D | 引入 flutter_pear / Atomic-Loro | pre-1.0 插件、Rust 工具链、许可不单一 | 打包重、API 不稳、推翻既有口径 | 排除 |

## 7. 裁决登记（用户当轮，已回）

- **D1-a＝选项「其他」**：导入、导出要做，希望通过 P2P 方式同步实现无服务器同步，并要求先做 GitHub 成熟方案调研 → **本文件即调研交付**；选型待用户在 §6 的 A/B/C/D 中确认（控制器建议 A）。
- **D1-b＝跨网络不做**（沿用上一轮口径）：C3 前提下跨网物理上需要服务器或用户自备 NAS/WebDAV ⇒ 写为排除项。
- **D1-c＝排在 B63 四批收口之后**：B64 不插队、不抢占 B63 写集，独立编号 S0–S4。
- **D1-d＝授权新增 Android 扫码依赖**：S4 可引入扫码库（仅此一处新增原生依赖）。
- **D1-e＝commit + push 授权在 B63 全部收口时给**：本批仍不动 git。

## 8. 分期（相对 `b64-sync-plan.md` §5 的修订）

- **S0 导入 / 导出**（纯逻辑，无网络）：`.actsync` 包格式（manifest + oplog 增量/全量 + SHA-256 + AES-GCM）、导出、导入幂等应用；桌面端 + 移动端各一入口。
- **S1 对端增量应用器 + 游标 + 幂等 + LWW 合并**（纯逻辑，`core_data` 内）：可离线单测，差样本/好样本对照。
- **S2 传输层**：多播/NSD 发现 + HTTPS/TLS 分块传输 + AES-GCM 会话密钥握手（**Dart-only，零新原生依赖**）。
- **S3 桌面端配对 UI + 二维码生成**。
- **S4 移动端扫码 + 同步执行 UI**（此棒才引入扫码原生依赖）。

## 9. 诚实边界（本轮未做／未验证）

- 上述 stars / pushed_at / 许可 / 版本号为本轮 API 实测取值，可复现；但**各方案的真实可用性未经本机代码验证**（未跑任何第三方同步程序的 PoC）。
- 未评估移动端与桌面端**跨网**场景（已被 D1-b 排除）。
- 未做性能评估（数据量 10⁵ 行级 oplog 增量的传输耗时、合并耗时）⇒ S1 阶段需补基准。
- `docs\同步与备份方案.md` §3.1 早已选定「通道 A＝局域网直连（扫码配对 + NSD + WebSocket + AES-GCM）」；本轮调研结论与之一致（NSD 发现 + 加密直连），仅把 WebSocket 通道细化为 HTTPS/TLS 分块传输，且把「密钥」的语义从同步码细化为会话密钥。
