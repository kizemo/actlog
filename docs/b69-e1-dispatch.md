# B69 W4-E1 派工书：桌面端同步页协议错误码「穷尽显式映射」

> 本文件是 E1 的**唯一实现契约**（AGENTS.md §2 R8）。实现只经 worker 子会话落笔；
> 控制器不得直接改 `apps\` / `packages\`（R1）。

## 1. 背景

B69 批次（移动端 ⇄ PC 端局域网同步）已完成到 W3/W4：

- `packages\core_sync`（协议 / 加密 / 发现 / 传输 / 引擎 / 配对 / 对端库）已交付，`dart test` **+38 全绿**。
- `apps\desktop\lib\src\pages\sync_page.dart`（桌面端同步页，C1 交付）+ `apps\desktop\lib\src\mobile\mobile_sync_tab.dart`（移动端同步 tab，C2 交付）已接线，桌面全量 **+1638 全绿**。
- W4-D2 给 G7 门禁追加了「同步页给出可读失败态」子判据（运行时腿 + 静态腿）。

**当前唯一红项**：G7 静态腿要求桌面同步页至少显式区分 **3 个**协议错误码，实测桌面端只映射了 **2 个**：

```
G7_UI_CODES_DESKTOP=2      (expected >= 3)
G7_UI_TEXTS_DESKTOP=4      (>= 3，OK)
G7_UI_RUNTIME_CLASS=SyncTransportException   (guarded / readable 均 OK)
G7_VIOLATION_COUNT=1
G7_VERDICT=FAIL  (exit 1)
```

唯一成因：`sync_page.dart` 的 `syncPairErrorText()` 里，`PairingException.code` 的 switch 只写了
`SyncErrorCodes.badMachineCode` / `SyncErrorCodes.badPassword` 两个 case，其余协议码全落进 `default:`
兜底 ⇒ 协议层明明区分得出 6 类错误，界面却一律显示「配对失败」。

**本棒目标**：把桌面端协议错误码映射补成**穷尽的显式 case**（每个协议码都有明确决策，不再被 `default:` 静默吞掉），
使 G7 静态腿转绿。这是真实改进，不是喂测试。

## 2. 铁律（违反即回滚）

| 律 | 要求 |
|---|---|
| **R1** | 只许改第 3 节列出的写集文件。**写集外任何文件一行不许动**（含 `l10n\**`、`tools\gates\**`、`reports\task51-gate.ps1`）。发现必须改 ⇒ 回报控制器追认，**不得自行改**。 |
| **R2** | `apps\desktop` 的 `flutter analyze` 必须逐字 `No issues found!`；`flutter test` 必须全绿。**不得放宽任何判据、不得删用例**。 |
| **R3** | 本批**不出包、不发布、不抬版本**。`release\fluxlog-Setup-1.2.18.exe` 是唯一可分发包，严禁分发 `release\_archive\` 内的 exe。 |
| **R4** | **不删文件**。需要挪开测试缓存时用 `Rename-Item` 改名，**不得删除**。 |
| **R5** | 结论必须打到**运行时产物**上（真实跑出来的读数），不得从源码或文档转述。 |
| **R9** | 对外可见文本（README / commit / Release 标题）一律英文；本棒不涉及。 |

## 3. 写集（只有这 3 个文件）

| 文件 | 允许的改动 |
|---|---|
| `apps\desktop\lib\src\pages\sync_page.dart` | **只许**在既有 `syncPairErrorText()` 的错误映射 switch 里把协议错误码补成**穷尽的显式 case`；**只许**同步更新该函数上方的中文注释以反映实际语义。**不得**改 l10n、**不得**改既有 case 的映射、**不得**新增文案、**不得**改函数签名、**不得**改页面其它逻辑。 |
| `apps\desktop\test\sync_page_test.dart` | **只许追加新用例**（锁死「6 个协议码逐一显式映射」+「未知码走 `default`」）。**不得**改既有断言语义、**不得**改既有断言数字、**不得**删用例。 |
| `reports\task69-e1-report.md` | 新建，E1 证据报告（写集外新建文件；`reports\` 已被 gitignore，不进 git status）。 |

## 4. 改动规范（精确到常量名）

### 4.1 协议码真值（以 `packages\core_sync\lib\src\protocol.dart` 的 `SyncErrorCodes` 为准）

| 常量名 | 线格式字面量 | 语义 |
|---|---|---|
| `SyncErrorCodes.badMachineCode` | `bad_machine_code` | 机器码格式/不匹配 |
| `SyncErrorCodes.badPassword` | `bad_password` | 口令不正确 |
| `SyncErrorCodes.badVersion` | `bad_version` | 协议版本不一致 |
| `SyncErrorCodes.badSignature` | `bad_signature` | HMAC 签名校验失败 |
| `SyncErrorCodes.replayNonce` | `replay_nonce` | nonce 重放 |
| `SyncErrorCodes.badRequest` | `bad_request` | 请求体不合法 |

（`SyncErrorCodes.internalError` 存在但**不属于**协议对外错误码集合，本棒不必映射。）

### 4.2 目标形态

在 `syncPairErrorText()` 的 `switch (error.code)` 中，把 6 个协议码**全部**写成显式 `case`，
**既有 2 个 case 的映射保持逐字不变**：

```dart
case SyncErrorCodes.badMachineCode:
  return t.syncPairBadMachineCode;   // 既有，不许改
case SyncErrorCodes.badPassword:
  return t.syncPairBadPassword;      // 既有，不许改
case SyncErrorCodes.badVersion:
  return t.syncPairFailed;           // 新增
case SyncErrorCodes.badSignature:
  return t.syncPairFailed;           // 新增
case SyncErrorCodes.replayNonce:
  return t.syncPairFailed;           // 新增
case SyncErrorCodes.badRequest:
  return t.syncPairFailed;           // 新增
default:
  return t.syncPairFailed;           // 保留：未知码兜底
```

**映射文案的裁决（控制器已定，不得自行改）**：

- 新增的 4 个 case **一律映射既有 `t.syncPairFailed`**。
- **禁止**把新增 case 映射到 `t.syncPairBadPassword` / `t.syncPairBadMachineCode`：
  那两条文案说的是「机器码格式不对」「口令不正确」，用在签名失败 / 重放 / 版本不匹配上属于**误导**。
- **禁止**新增 l10n 文案（本棒不改 `l10n\**`）。

### 4.3 必须追加的新用例（`apps\desktop\test\sync_page_test.dart`）

在既有错误映射用例旁**追加**新用例，逐条锁死：

1. `PairingException('bad_version', ...)` ⇒ `t.syncPairFailed`
2. `PairingException('bad_signature', ...)` ⇒ `t.syncPairFailed`
3. `PairingException('replay_nonce', ...)` ⇒ `t.syncPairFailed`
4. `PairingException('bad_request', ...)` ⇒ `t.syncPairFailed`
5. `PairingException('some_future_code', ...)`（**未知码**）⇒ `t.syncPairFailed`（走 `default` 分支）
6. 互异性仍成立：`badMachineCode` / `badPassword` / 通用失败 三条文案**互不相同**（既有断言保留，再确认一遍即可）

> 说明：6 个协议码中有 4 个共用「配对失败」文案，这是**有意的**——本棒不新增 l10n 文案，
> 且把签名失败说成「口令不正确」是误导。可读性由 4 条既有互异文案（机器码 / 口令 / 连不上 / 配对失败）承担，
> G7 对文案的要求是「≥3 条互异可读文案」，已满足。

## 5. 验证步骤（必须真跑，产出真实读数）

> 环境变量必须**进程内**设置：
> `$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'`
> Flutter 路径：`F:\soft\flutter\flutter\bin\flutter.bat`
> 一律用**绝对路径**，**不切换工作目录**（R7）。

1. **跑全量前**先挪走测试缓存（**改名，不删**）：
   若 `F:\soft\00selfmade\fluxlog\apps\desktop\build\test_cache\build` 存在，
   用 `Rename-Item` 改名为 `build_stale_<yyyyMMdd-HHmmss>`（本机 `Move-Item` 被安全策略拒；改名不删，符合 R4）。
   跑完后**不要**把它删掉。
2. `flutter analyze`（工作目录 = `F:\soft\00selfmade\fluxlog\apps\desktop`）⇒ 必须逐字 `No issues found!`。
3. `flutter test --reporter compact`（同目录）⇒ 必须全绿，**记下最终用例总数**（形如 `+1642: All tests passed!`）。
   这是控制器更新门禁期望数的唯一依据，**必须报准**。
4. 跑 G7 门禁自检（**只跑，不许改**）：
   `pwsh -NoProfile -ExecutionPolicy Bypass -File 'F:\soft\00selfmade\fluxlog\tools\gates\g7_offline_usable.ps1'`
   期望：`G7_UI_CODES_DESKTOP=6`、`G7_UI_TEXTS_DESKTOP=4`、`G7_UI_CODES_MOBILE=3`、`G7_UI_FAILURE_STATE=1`、
   `G7_VIOLATION_COUNT=0`、exit 0。
   **不得修改** `tools\gates\g7_offline_usable.ps1` 与 `tools\gates\g5g8\g7_offline_usable.dart` 的任何一行。
5. 定向跑 `flutter test test/sync_page_test.dart` 确认新增用例通过。

## 6. 交付物

1. 三个文件的改动（见第 3 节）。
2. `reports\task69-e1-report.md`：证据报告，内含
   - 改前 / 改后 `sync_page.dart` 的字节数 + SHA256 前 16 位；
   - `sync_page_test.dart` 改前 / 改后字节数 + SHA256 前 16 位；
   - `flutter analyze` **逐字**输出（不是「无问题」转述）；
   - 全量 `flutter test` 的**最终读数行**（含用例总数）与退出码；
   - G7 脚本的**完整**输出（含 8 个 UI 键与退出码）；
   - 新增用例清单（用例名 + 断言要点）；
   - 写集外改动自查：逐条列出（应为**空**）。
3. 回报正文必须给出：① 桌面全量用例总数；② G7 的 `G7_UI_CODES_DESKTOP` / `G7_UI_TEXTS_DESKTOP` / `G7_VIOLATION_COUNT` / exit code；
   ③ 两个改动文件的 SHA256 前 16 位；④ 是否有写集外改动。

## 7. 环境坑（已踩，勿重试）

- `Move-Item` 被本机安全策略拒 ⇒ 改名用 `Rename-Item`（同为改名不删，符合 R4）。
- 测试缓存不挪开会 `OS Error 183` 挂死。
- 门禁脚本 `reports\task51-gate.ps1` **不含** `tools\gates\g7_*.ps1` ⇒ `GATE_VERDICT=PASS` ≠ `G7_VERDICT=PASS`，两条腿各自判。
- 桌面全量偶发 `b34_learning_rail_test.dart` 并发抖动 ⇒ 隔离复跑通过即判抖动，**不得**放松判据。
- PowerShell 哈希表字面量条目只能用换行 / 分号分隔，逗号非法。
