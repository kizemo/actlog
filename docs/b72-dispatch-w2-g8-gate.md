# 派工书 · B71-W2「G8 真判据装置（扫描器 → 实跑探针）」

> **契约真源**：`docs\b72-g8-snapshot-plan.md` **§3（W2 派工书）** —— 探针输出契约、
> 五步流程、ps1 重写要求、自验清单以该节**逐字**为准。本文件是补充（环境、回报格式、
> 歧义规则），**与真源冲突时以真源为准**；拿不准的写进报告的 `AMBIGUITIES` 段，
> **不要自行扩面**。
> 模型 / effort 按 AGENTS.md §2 R8。
>
> ⚠️ **W2 在 W1 之后开工**：W2 的探针要调用 W1 刚落地的
> `package:core_db/core_db.dart` 里的快照 API。**开工第一件事**是确认
> `packages\core_db\lib\src\snapshot.dart` 已在盘上；若不在，先回报控制器。

## 0. 环境与硬约束

- 仓库根 `F:\soft\00selfmade\fluxlog`（**旧根 `00selfmake` / `practilog` 已作废**）。
  开工第一件事：**完整读 `AGENTS.md`**，再读 `docs\b72-g8-snapshot-plan.md` 全文
  （尤其 §0 / §1 / §3），以及 `tools\gates\g7_offline_usable.ps1` 与
  `tools\gates\g5g8\g7_offline_usable.dart`（**调用范式照抄这两个**）。
- **写集纪律**：只许动 §1 表里的 3 个路径。**严禁**改 `tools\gates\g5*.ps1` /
  `g6*.ps1` / `g7*.ps1`、`tools\gates\g5g8\g7_offline_usable.dart` /
  `g5_sync_idempotent.dart` / `g6_schema_parity.dart` / `_probe_import.dart`、
  `packages\**`、`apps\**`、`docs\**`（除 `reports\task72-w2-report.md`）。
- **不许新增 package / 依赖 / `dart pub get`**；探针只许用工作区已解析的
  `package:core_db` / `package:sqlite3`。
- Dart 源纪律：**LF 换行、无 BOM、无 NUL 字节、`print(` 计数 = 0**
  （一律用 `stdout.writeln`）。
- `.ps1` 纪律：**纯 ASCII**（中文一律 `[char]0x....` 码点拼）、**CRLF**、**无 BOM**。
  改 `.ps1` 时**必须保持 CRLF**（逐字节核对 lone-LF 计数 = 0）。
- 探针运行时需要镜像环境变量（照抄 G7 ps1）：
  `$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'`、
  `$env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'`。
- 探针工作目录放在**项目内**（如 `tools\gates\g5g8\_work`，与 G7 一致），
  **不得**写到项目外。

## 1. 独占写集（3 项）

| # | 路径 | 本棒用途 |
|---|---|---|
| 1 | `tools\gates\g5g8\g8_snapshot_recover.dart` | **新建**：实跑探针（输出契约见真源 §3.3） |
| 2 | `tools\gates\g8_snapshot_recover.ps1` | **整体重写**：删旧扫描段，改成实跑探针 + 退出码互证 |
| 3 | `reports\task72-w2-report.md` | **新建**：证据报告（骨架见 §4） |

## 2. 必做清单

- [ ] 确认 `packages\core_db\lib\src\snapshot.dart` 已在盘上（否则回报控制器）。
- [ ] 新建探针：五步流程（造真实 FluxLog 库 → 造快照 → 破坏 → 恢复 → **负控**）
      逐字按真源 §3.4；**负控每次都真跑**，不许只写常量。
- [ ] 探针支持 `--negative-only`（只跑负控腿并以退出码 1 结束），用于端到端红演示。
- [ ] 重写 ps1：保留 ASCII/CRLF/BOM 自检；解析 `^G8_VIOLATION_COUNT=\d+$` 与
      `^G8_DART_FATAL=`；**退出码与计数互证**；输出 `G8_VERDICT=PASS|FAIL`
      （**不再输出 `ABSENT`**）；**删掉旧的能力扫描段**。
- [ ] 真源 §3.6 的 4 项自验全部跑完，原始输出进报告。

## 3. 验收清单（worker 自验，做完才算交付）

| 判据 | 自验方式 |
|---|---|
| 正常腿绿 | 探针 `G8_VIOLATION_COUNT=0`、退出码 0 |
| **端到端红演示** | `--negative-only` ⇒ violation ≥ 1、退出码 1（**这是「判据有牙」的证据**） |
| ps1 绿 | `G8_VERDICT=PASS`、exit 0 |
| 输出契约完整 | 11 个 `G8_*` 键逐个出现在输出里 |
| ps1 格式 | 逐字节：无非 ASCII、无 BOM、lone-LF = 0 |
| dart 格式 | 逐字节：无 BOM、全 LF、`print(` = 0 |
| 未越写集 | `git -C F:\soft\00selfmade\fluxlog status --porcelain -uall` 里只有本棒 2 个产品路径 + 报告 |

## 4. 回报格式（`reports\task72-w2-report.md`）

```
# Task 72 · W2 报告（G8 真判据装置）
## 1. 交付物（路径 / 行数 / 字节数 / sha16）
## 2. 探针输出契约（11 个键逐个对照真源 §3.3）
## 3. 五步流程实现说明（含「负控如何真跑」的代码位置）
## 4. 原始输出（正常腿 / --negative-only 红演示 / ps1 三次运行的原始输出）
## 5. ps1 改动说明（尤其「删掉旧扫描段」的段落与理由）
## 6. 文件卫生自检（逐字节结果）
## 7. 写集核验（git status 原文）
## 8. AMBIGUITIES / 未做的事（如实登记）
```

## 5. 歧义规则

- 真源没写、但必须定的：**按「判据要有牙」的原则自己定**，并在报告 §8 写明理由。
  宁可多判红，也不可让判据退化成「只读不判」。
- 涉及**改 schema / 加依赖 / 动 packages / 动 apps / 改 G5/G6/G7 装置** ⇒ 一律不做，
  写进 `AMBIGUITIES` 等控制器追认。
- **不得**自行 commit / push / tag / 出包 / 装机 / 发布 / 抬版本（无授权）。
