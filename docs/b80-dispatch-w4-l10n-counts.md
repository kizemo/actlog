# B80 · W4 派工书 —— l10n 计数常量与访问器表补齐（desktop 全量收口阻塞项）

- 批次：B80（Task 80）· 角色：worker（实现者）
- 上游真源：`docs\b80-ledger.md`（B80 裁决 D1–D8）、`docs\b80-dispatch-w2-desktop-todo-time-review-sync.md`（W2 派工）
- 本派工解决的是 **W2 收口时明写「写集外阻塞项」的那一条**：W2 在 `apps\desktop\lib\src\l10n\` 新增 17 条键，但 `apps\desktop\test\l10n_base_test.dart` 的硬编码计数断言与 `apps\desktop\test\l10n_harness.dart` 的访问器表没有同步 ⇒ desktop 全量必然转红。

---

## 1. 目标（唯一）

让 desktop 的 l10n 自检恢复绿色，并向控制器交付**当轮真实的 desktop 全量用例数**（控制器要用它做门禁 `-ExpectDesktopTests` 硬判据）。

不要顺手改任何其它功能。本派工是「计数同步」任务，不是「界面返工」任务。

---

## 2. 事实基线（控制器已盘上回读，不必再验一遍）

| 事实 | 位置 |
|---|---|
| 新增 17 条键常量 | `apps\desktop\lib\src\l10n\l10n_keys.dart:3910-3928` |
| `byGetter` 已登记这 17 个 getter 名 → 键 | `apps\desktop\lib\src\l10n\l10n_keys.dart:3729-3745` |
| 17 个 getter 的中英双态都已实现、非空、中英不同 | `parts\timeline.dart`(2) / `parts\dialog.dart`(4) / `parts\today.dart`(3) / `parts\shell.dart`(8) |
| 模块前缀白名单**已含 `sync-`** | `apps\desktop\test\l10n_base_test.dart:155-173` ⇒ 新键前缀合规，不需要动白名单 |
| 实测真实值：`L10nKeys.byGetter.length` = **853**（836+17） | 控制器实跑 |
| 实测真实值：键总数 = **927**（910+17） | 控制器实跑 |

**17 个键与 getter 一一对应（常量名 = getter 名）**：

- timeline 2：`timelinePickHour` / `timelinePickMinute`
- dialog 4：`dialogPoolEditTitleHint` / `dialogPoolPickDue` / `dialogPoolChangeImportant` / `dialogPoolChangeUrgent`
- today 3：`todayReviewSaveToDay` / `todayReviewSavedToDay` / `todayReviewSaveToDayHint`
- sync(shell) 8：`syncOverviewDevice` / `syncOverviewCredential` / `syncOverviewServer` / `syncOverviewPeers` / `syncOverviewConflicts` / `syncOverviewReady` / `syncOverviewNotSet` / `syncOverviewLoading`

---

## 3. 写集（严格）

**只允许改这两个文件**：

1. `apps\desktop\test\l10n_base_test.dart`
2. `apps\desktop\test\l10n_harness.dart`

禁止改：`apps\desktop\lib\**`、`packages\**`、`docs\**`、`reports\**`、`AGENTS.md`、任何门禁脚本。

如果你判断「必须改 lib 才自洽」，**停下并报告**，不要自行改（R1：派工书是唯一实现契约）。

---

## 4. 具体改动清单

### 4.1 `apps\desktop\test\l10n_base_test.dart`

| 行 | 现状 | 改为 |
|---|---|---|
| 27 | `test('836 条 getter 全部登记在对照表里', ...` | `test('853 条 getter 全部登记在对照表里', ...` |
| 28 | `expect(L10nKeys.byGetter.length, 836);` | `853` |
| 29 | `expect(l10nAccessors.length, 836);` | `853` |
| 128 | `test('全部键值不重复（836 + 6 + 68 = 910）', ...` | `test('全部键值不重复（853 + 6 + 68 = 927）', ...` |
| 134 | `expect(all.length, 910);` | `927` |

**不得改动任何其它断言的语义**（包括 L32 的集合相等断言——它本来是对的，补齐访问器表后自然成立）。

### 4.2 `apps\desktop\test\l10n_harness.dart`

在 `l10nAccessors` 表中补齐 **17 行**，格式与既有行逐字同构：

```dart
  L10nKeys.timelinePickHour: (AppLocalizations t) => t.timelinePickHour,
```

分组建议（跟随既有文件的分组注释风格）：timeline 2 条 / dialog 4 条 / today 3 条 / sync 8 条。键名一律用 `L10nKeys.<常量名>`，不要写字面量字符串。

同时把文件头部/表上方注释里已经过期的陈年数字改成实测值（例如「705 条 getter」「列表型 4 条」之类），使**注释与代码一致**。注释改动不得影响任何可执行代码。

### 4.3 鉴别力自检（必须做一次，坏样本）

删掉 `l10nAccessors` 里任意一行 → `l10n_base_test.dart` 的 L29/L32 断言必须转红；然后**还原**。在报告里写明「坏样本验证：删 X 行 ⇒ 哪条用例转红 ⇒ 已还原并复跑全绿」。
（R5：「0 命中 / 看起来对」不算证据；必须有能转红的坏样本。）

---

## 5. 验收判据（你必须逐条给证据）

1. **analyze**：`flutter analyze --no-pub` 在 `apps\desktop` 下必须**逐字**输出 `No issues found!`（贴原始那一行 + exit code）。
2. **l10n 单文件**：`flutter test --no-pub test\l10n_base_test.dart` 全绿，贴尾行。
3. **desktop 全量**：`flutter test --no-pub` 在 `apps\desktop` 下**全绿**，并贴出**当轮真实用例总数**（形如 `All tests passed! (NNNN tests)`）。这个 N 是控制器门禁的硬判据：
   - **必须是实测值**，不得估算、不得从任何摘要/记忆里抄。
   - 若因超时/进程残留未跑完，请重跑到真正结束再报数；**不要报一个半截数字**。
4. **其它红**：若全量里除 l10n 外还有别的红，**如实报告**（文件名 + 用例名 + 报错原文）。只有当红因确实来自 B80 的 17 键 / 新增 UI 时才可修，且须在报告里逐条说明改动理由；否则不要为了凑绿去改写无关断言。

---

## 6. 本机工具坑（务必遵守，已踩过）

- **代理坑（坑 179）**：跑任何 flutter/dart 命令前，先在同一命令里清 5 个代理变量
  `$env:ALL_PROXY=$null; $env:http_proxy=$null; $env:https_proxy=$null; $env:HTTP_PROXY=$null; $env:HTTPS_PROXY=$null`
  并设 `$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'`。不清 ⇒ errno 1225。
- **flutter 路径**：`F:\soft\flutter\flutter\bin\flutter.bat`。
- **test_cache 坑（坑 178）**：跑测前必须把 `apps\desktop\build\test_cache\build` **改名挪走**：
  `Rename-Item -Path 'F:\soft\00selfmade\fluxlog\apps\desktop\build\test_cache\build' -NewName "build_stale_<yyyyMMdd-HHmmss>"`
  **`Move-Item` 会被安全策略硬拦，只能用 `Rename-Item`**。不挪 ⇒ OS Error 183 挂死。
- **desktop 段统一加 `--no-pub`**（analyze 与 test 都加）。
- 一律**绝对路径**，不要 `Set-Location`；git 用 `git -C F:\soft\00selfmade\fluxlog`。
- **坑 177**：裸 `git status` 会以 0xE9 崩 ⇒ 用 `git --no-pager -C ... status --porcelain -uall`。
- **R4 不删文件**：永久删除禁止，只允许改名归档。
- 权限策略拦「同一命令里改工作目录 + 写文件」的组合 ⇒ 跑测与写日志要拆成两次调用。
- `reports\` 被 gitignore ⇒ 别指望用 glob 找 `reports\*.ps1`；用 `read`/`grep` 指定 path。
- 并发：`flutter test` 在同一 package 会撞 `build\test_cache` ⇒ 本批桌面段**串行**，不要再开第二个跑测进程。

---

## 7. 交付报告格式（七段，缺一不可）

1. 改了什么文件（绝对路径 + 行级改动摘要）
2. `l10n_harness.dart` 新增的 17 行键名清单（核对齐全）
3. analyze 原始输出行 + exit code
4. l10n 单文件测试尾行
5. desktop 全量测试尾行 + **当轮真实用例总数 N**
6. 坏样本鉴别力验证结果（删哪行 → 哪条红 → 已还原 → 复跑结果）
7. 未验证 / 存疑项 / 全量中其它红（若有）

---

## 8. 明确不做

- 不改任何 `lib\` 生产代码（含 l10n 键、part 文件）。
- 不改门禁脚本、不改 `reports\`、不写 `docs\`。
- 不抬版本、不出包、不 commit（AGENTS.md R3）。
- 不做真机/装包验收。
