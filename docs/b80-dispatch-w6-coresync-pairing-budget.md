# B80-W6 派工书 · core_sync 配对预算与发现窗口修复

- 批次：B80
- 派工编号：W6
- 派出方：控制器（root session）
- 执行方：worker 子会话
- 写入模式：**直接改盘**
- 依据铁律：AGENTS.md §2 R1（控制器不得改 `packages/**`）、R5（证据纪律）、R8（派工契约优先于计划正文）

---

## 1. 背景：本轮唯一的门禁阻塞点

B80 五项需求与 W5 抬版本均已落盘。最终树门禁首跑结果（`reports\b80-gate-final3.txt` 与 `reports\task51-gate\summary.txt`）：

```
GATE_VERDICT=FAIL
GATE_FAILURES=3
FAIL_ITEM=core_sync.test:EXIT=1
FAIL_ITEM=core_sync.test:RESULT=FAIL
FAIL_ITEM=core_sync.test:COUNT=36 EXPECT=38
DESKTOP_TESTS=1678   （精确等值通过）
CORE_DATA_TESTS=380  CORE_DB_TESTS=212  CORE_DOMAIN_TESTS=94
其余 5 个 analyze 全部 VERBATIM（No issues found!）
VIOLATIONS=0 OUT_OF_SET=0
```

桌面端 1678 条精确等值通过，四个包的 analyze 逐字通过，`VIOLATIONS=0`、`OUT_OF_SET=0`。
**唯一红项是 `core_sync.test`**。

## 2. 根因判定（已坐实，非推测）

### 2.1 不是 B80 的代码回归

- B79 最终树门禁 `reports\b79-gate-final-tree.txt`（2026-12-10 15:27:57）：
  `ITEM=core_sync.test EXIT=0 TESTS=38 FAILS=0 RESULT=PASS`、`GATE_VERDICT=PASS`、`CORE_SYNC_TESTS=38`。
- `git status --porcelain -uall` 中 **`packages/core_sync` 命中 COUNT=0**（本批 91 行改动里没有任何 core_sync 文件）。
- ⇒ 出问题的代码字节与昨天 15:27 全过的代码**完全一致**。这是**时机边缘用例**，在今天的机器负载下越过了阈值。

### 2.2 失败原文（控制器复跑 `dart test --reporter expanded`，日志 `reports\b80-coresync-retry.txt`）

```
00:02 +23 -1: test\discovery_test.dart: repeated replies from one device collapse by deviceId [E]
  Expected: <2>
    Actual: <1>
00:07 +28 -2: test\transport_test.dart: pairing accepts the shared password and rejects a wrong one [E]
  SyncTimeoutException: POST /fluxlog/pair to 127.0.0.1:54771 exceeded 5000 ms
00:15 +30 -3: test\transport_test.dart: a sealed batch reaches the handler as plaintext semantics [E]
  SyncTimeoutException: POST /fluxlog/pair to 127.0.0.1:54783 exceeded 5000 ms
00:22 +30 -4: test\transport_test.dart: a bad signature and a reused nonce are both rejected [E]
  SyncTimeoutException: POST /fluxlog/pair to 127.0.0.1:54787 exceeded 5000 ms
00:28 +30 -5: test\transport_test.dart: a body that fails authentication is rejected [E]
  SyncTimeoutException: POST /fluxlog/pair to 127.0.0.1:54792 exceeded 5000 ms
```

### 2.3 为什么只有"要口令"的用例超时

同一端点 `POST /fluxlog/pair` 的两种路径命运不同：

| 用例 | 是否需要口令派生 | 结果 |
|---|---|---|
| `pairing rejects a foreign machine code` | 否（机器码先比对，先返回 `badMachineCode`） | **秒过** |
| `unknown paths answer 404 / wrong methods answer 405` | 否（不走派生） | **秒过** |
| `hello reports the peer identity` | 否 | **秒过** |
| `a slow peer produces an explicit timeout` | 否（期望超时） | **秒过** |
| `pairing accepts the shared password and rejects a wrong one` | **是** | 超时 |
| `a sealed batch reaches the handler as plaintext semantics` | **是**（先 `_pair`） | 超时 |
| `a bad signature and a reused nonce are both rejected` | **是**（先 `_pair`） | 超时 |
| `a body that fails authentication is rejected` | **是**（先 `_pair`） | 超时 |

⇒ 端点、路由、请求体读取、响应通路**全部正常**；慢的只有**口令派生**这一步。

### 2.4 机制（`packages\core_sync\lib\src\transport.dart`）

服务端 `_handlePair`（约 349-353 行）：

```dart
final String salt = _saltBase64 ??= saltBase64 ?? generateSaltBase64();
final Uint8List expected =
    sessionKey ?? await deriveKey(password ?? '', base64Decode(salt));   // 第 1 次 PBKDF2
final Uint8List presented =
    await deriveKey(pair.password, base64Decode(salt));                    // 第 2 次 PBKDF2
```

- `packages\core_sync\lib\src\crypto.dart:21`：`const int pbkdf2Iterations = 100000;`（PBKDF2-HMAC-SHA256，纯 Dart 实现）。
- 一次配对请求，服务端**串行跑满 2 次 10 万轮 PBKDF2**（第 1 次的结果还可以被重复算，见 §3.1）。
- 客户端 `SyncClient({this.timeout = const Duration(milliseconds: defaultRequestTimeoutMs)})`，`defaultRequestTimeoutMs = 5000`。
  `_send` 用 `.timeout(timeout)` 包裹请求，超时即抛 `SyncTimeoutException`。

⇒ **配对这一步的成本是密码学级重活，却被一个"通用请求 5 秒"的预算砍掉。** 这不只是测试问题：桌面端真实配对走的是同一个 `SyncClient.pair`，在慢机器/高负载下**用户会真的配不上对**。这是一个被门禁暴露出来的真实产品缺陷。

### 2.5 discovery 那一条为什么红

`packages\core_sync\lib\src\discovery.dart:191-247` 的收集逻辑本身是对的：整个窗口内持续监听、按 `deviceId` 去重、`_drain` 专门处理 Windows 上多个 datagram 合并成一个 read 事件（源码注释已写明这个坑）。
红的原因只有一个：**测试给的窗口只有 800 ms**（`discovery_test.dart:133` `timeout: const Duration(milliseconds: 800)`），在今天这台机器的负载下（20 核 / 40 GB 空闲，但常驻火绒 `HipsDaemon` 累计 55,381 CPU 秒、`AlibabaProtect`、ToDesk、DingTalk 等）不足以收齐回复，于是 `found.length` 只剩 1。

## 3. 要 worker 做的三件事

### 3.1 服务端缓存"本机期望密钥"（去掉每次配对的第 1 次 PBKDF2）

`_saltBase64` 已经缓存了盐，却**没有缓存由该盐 + 本机口令派生出的期望密钥**，导致每个配对请求白跑一次 10 万轮 PBKDF2。
要求：把这一步改成**每台 server 只算一次**的惰性缓存（盐与口令不变 ⇒ 派生结果不变，语义等价）。
预期效果：服务端单次配对的 PBKDF2 次数由 2 次降为 1 次，配对延迟约减半。

### 3.2 配对使用独立于"通用请求"的超时预算（生产修复，不是测试补丁）

要求：
- 保留 `defaultRequestTimeoutMs = 5000` 作为**通用请求**的默认值，`hello` / `sync` 等行为不变；
- 新增一个**配对专用**的预算常量（建议 `defaultPairTimeoutMs`，取值 ≥ 20000 ms），让 `SyncClient.pair` 这一步用更宽的预算；
- `_send` 增加**可选**的 per-call timeout 参数，**默认值保持原行为**，任何不传该参数的调用方行为完全不变；
- 新常量与新参数必须在 `packages\core_sync\lib\core_sync.dart` 正确导出（若该文件未 `export` 整个 `transport.dart`，则显式导出）。

**这条是生产代码修复**：桌面端配对在这台机器上目前会真的超时失败，必须随 1.2.21 一起修掉。

### 3.3 放宽 discovery 用例的收集窗口（保持断言不变）

- 把 `packages\core_sync\test\discovery_test.dart` 里那个 800 ms 的收集窗口放宽到 **≥ 3000 ms**；
- **断言必须一字不改**（仍然是"三条回复塌缩成两条"、仍然是 `found.length == 2`、仍然是 dev-dup 恰好 1 条）；
- **鉴别力必须自证**（见 §5）：窗口放宽后，用一条"人为破坏去重"的坏样本证明该用例**仍会红**。窗口放宽 ≠ 判据放松。

## 4. 写集（只允许改这四个既有文件，**不得新增任何文件**）

```
packages/core_sync/lib/src/transport.dart
packages/core_sync/lib/src/discovery.dart        （仅当确有必要改实现时；原则上不必改）
packages/core_sync/test/transport_test.dart      （仅当确有必要改用例时；原则上不必改）
packages/core_sync/test/discovery_test.dart
packages/core_sync/lib/core_sync.dart             （仅当需要导出新符号时）
```

> **硬约束：门禁对 `packages/core_sync` 的写集检查是逐条精确匹配（`-notcontains`，非通配）。**
> 这四个文件**都已在册**（`reports\task51-gate.ps1` 的 `$pkgAllowed`：`packages/core_sync/lib/src/transport.dart`、`.../lib/src/discovery.dart`、`.../lib/core_sync.dart`、`.../test/transport_test.dart`、`.../test/discovery_test.dart`），
> **改它们不会触发 `VIOLATIONS`**；但**在 `packages/core_sync` 下新增任何新文件（哪怕一个临时测试文件）都会触发 `VIOLATIONS`/`OUT_OF_SET`**。
> 因此：**禁止在 `packages/core_sync` 下创建任何新文件**（临时脚本、bench、探针一律不行）。

## 5. 明确禁止

1. **禁止**修改 `reports\task51-gate.ps1`（门禁装置）、**禁止**改期望值 `core_sync.test = 38`、**禁止** `-ExcludePaths`、**禁止**删减/跳过任何用例。
2. **禁止**修改 `packages/core_sync` 之外的任何文件（尤其 `apps\**`；`apps\desktop` 只允许**只读**检查调用方）。
3. **禁止**降低 `pbkdf2Iterations`（100000 是 B69 派工书定下的下限；注释已写明"提高只增加配对延迟，不影响线路兼容性"）。
4. **禁止**删除或重命名任何现有公开成员（`SyncClient`、`SyncServer`、`deriveKey`、`defaultRequestTimeoutMs` 等）。只允许**新增可选参数 / 新常量 / 新私有字段**。
5. **禁止**为了让用例变绿而删断言、改期望值、加 `skip`、加 `tags: skip`、或把断言改弱。
6. **禁止** `git commit` / `git push` / `git tag` / 任何对外分发动作（AGENTS.md R3：本轮只授权本地出包装机验收）。
7. **禁止**永久删除任何文件；临时产物留在原处或改名归档。

## 6. 验收判据（worker 自验，全部要贴真实输出）

在 `F:\soft\00selfmade\fluxlog\packages\core_sync` 下执行（**Windows / pwsh**；`dart` 用 `F:\soft\flutter\flutter\bin\cache\dart-sdk\bin\dart.exe`）：

| 判据 | 命令 | 期望 |
|---|---|---|
| C1 静态 | `dart analyze` | 逐字 `No issues found!` |
| C2 用例数 | `dart test --reporter compact` | **38 passed / 0 failed**（用例总数必须仍是 38） |
| C3 确定性 | 同上**连跑 3 次** | 三次全绿 |
| C4 鉴别力 | 临时破坏去重逻辑 → 只跑 discovery 用例 | **必须红**；随后恢复并复跑 → 绿 |
| C5 延迟 | `dart test test/transport_test.dart --reporter json` | 提取配对相关用例的 `duration` 字段，与修复前对比，给出具体毫秒数 |
| C6 调用方兼容 | 只读检查 `apps\desktop` 中 `core_sync` 的调用点 | 列出全部调用点，确认无破坏性影响 |

**关于 C4 的执行纪律**：`packages/core_sync` 下**不得新增文件**。鉴别力实验请用**改现有文件再改回**的方式做，并在报告里贴出"改坏→红→改回→绿"三段真实输出。（若你认为某个既有测试文件无法承载该实验，请说明理由并给出替代方案，但**仍不得新增文件**。）

## 7. 机器环境（已知坑，务必照做）

- 本机 `dart`/`flutter` 命令**联网前必须清 5 个代理环境变量**：
  `$env:ALL_PROXY=$null; $env:http_proxy=$null; $env:https_proxy=$null; $env:HTTP_PROXY=$null; $env:HTTPS_PROXY=$null`
  并设 `$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'`。
- 本机有常驻火绒 HIPS（`HipsDaemon`/`HipsMain`）、`AlibabaProtect`、ToDesk、DingTalk 等后台占用，**CPU 争用是常态**。这正是本批两条用例越界的环境背景；自验时请在**机器相对空闲**时跑，别与其它重负载任务并发。
- `packages\core_sync` 是纯 Dart 包，**不需要**动 `apps\desktop\build\test_cache\build`（那是 desktop `flutter test` 的坑，与你无关）。
- 本仓 bash 工具实为 PowerShell；**不要**用 POSIX 写法（`for` 循环、`export`、`/dev/null`）。一律**绝对路径** + `git -C F:\soft\00selfmade\fluxlog`，**不要** `Set-Location` 后再写/删文件。
- `reports\` 被 gitignore，查它要用 `read`/`grep` 指定 path，不要用 glob。

## 8. 交付物（worker 的最终回复里必须包含）

1. **改了什么**：逐文件列出改动点 + 每处的 before/after 关键代码片段。
2. **判据实测**：C1–C6 的**真实输出原文**（不要转述、不要摘要）。
3. **鉴别力证据**：坏样本"红"与好样本"绿"的原文（§6 C4）。
4. **延迟对比**：修复前 vs 修复后的配对延迟毫秒数（C5），以及"5 秒预算下服务端是否仍会超时"的明确结论。
5. **未做/未验证**：明确列出。
6. **诚实边界**：若 38 条里有任何一条在机器负载下仍不稳定，**直接说**，不要修饰。

## 9. 控制器后续动作（你不用管）

worker 交付并自验通过后，控制器会：
1. 复跑最终树全量门禁（`-ExpectDesktopTests 1678`，期望 `core_sync.test` 回到 38 且 `GATE_VERDICT=PASS`）；
2. `flutter build windows --release` → `make_installer.ps1 -Version 1.2.21` → 静默装机 → 抓屏验收；
3. 回填 `docs\handoff-b80-20261210.md` / `docs\b80-ledger.md` / `AGENTS.md` §7。
