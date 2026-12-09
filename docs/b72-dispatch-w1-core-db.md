# 派工书 · B71-W1「core_db 快照/恢复能力落地」

> **契约真源**：`docs\b72-g8-snapshot-plan.md` **§2（W1 派工书）** —— API 契约、语义、
> 单测逐条要求以该节**逐字**为准。本文件是补充（环境、回报格式、歧义规则），
> **与真源冲突时以真源为准**；拿不准的写进报告的 `AMBIGUITIES` 段，**不要自行扩面**。
> 模型 / effort 按 AGENTS.md §2 R8。

## 0. 环境与硬约束

- 仓库根 `F:\soft\00selfmade\fluxlog`（**旧根 `00selfmake` / `practilog` 已作废**）。
  开工第一件事：**完整读 `AGENTS.md`**，再读 `docs\b72-g8-snapshot-plan.md` 全文
  （尤其 §0 / §1 / §2），以及 `packages\core_db\lib\src\tables.dart` 的
  `Settings` 类与 `packages\core_db\lib\src\connection.dart`。
- **写集纪律**：只许动 §1 表里的 4 个路径。**严禁**改
  `packages\core_db\lib\src\{tables,migrations,connection,connection.g}.dart`、
  任何 `pubspec.yaml` / `pubspec.lock`、`packages\` 下其它文件、`apps\**`、
  `tools\**`、`docs\**`（除 `reports\task72-w1-report.md`）。
- **不许新增 package / 依赖 / `dart pub get` / `flutter pub clean`**。
  快照能力只许用已声明的 `sqlite3` 与 `drift`。
- 纯 Dart 包，`dart test` 直接在 `packages\core_db` 目录内跑即可（**不需要** Flutter）。
- Dart 源纪律：**LF 换行、无 BOM、无 NUL 字节、`print(` 计数 = 0**；公开成员一律带
  `///` 文档注释（`public_member_api_docs: true`）；文件名纯英文 ASCII。
- 本机 `dart` 裸命令**不在 PATH** ⇒ 用 `F:\soft\flutter\flutter\bin\dart.bat`
  （或 `F:\soft\flutter\flutter\bin\cache\dart-sdk\bin\dart.exe`）。
- 删东西一律**改名**不许真删（R4）；本棒只在**测试自己造的临时目录**里清理。

## 1. 独占写集（4 项）

| # | 路径 | 本棒用途 |
|---|---|---|
| 1 | `packages\core_db\lib\src\snapshot.dart` | **新建**：快照 / 校验 / 恢复三件套（API 契约见真源 §2.3） |
| 2 | `packages\core_db\lib\core_db.dart` | **只许追加一行** `export 'src/snapshot.dart';`（既有 5 行 export 逐字不动） |
| 3 | `packages\core_db\test\snapshot_recover_test.dart` | **新建**：至少 9 条用例（真源 §2.5 T1–T10） |
| 4 | `reports\task72-w1-report.md` | **新建**：证据报告（骨架见 §4） |

可**只读**参考（不许改）：`packages\core_db\lib\src\connection.dart`、
`packages\core_db\lib\src\tables.dart`、`packages\core_db\lib\src\migrations.dart`、
`packages\core_db\test\oplog_writer_test.dart`（测试写法范例）、
`packages\core_db\test\b69_sync_schema_test.dart`。

## 2. 必做清单

- [ ] 读完全部必读文件，列出 `AMBIGUITIES`（没有就写「无」）。
- [ ] 新建 `packages\core_db\lib\src\snapshot.dart`：三个类 + 三个顶层函数，
      逐字按真源 §2.3 的签名与语义；异常一律转 `SnapshotException`。
- [ ] `core_db.dart` 追加 **恰好一行** export（改完用 grep 复核只多一行）。
- [ ] 新建 `packages\core_db\test\snapshot_recover_test.dart`：真源 §2.5 的
      T1–T10 全部落地（磁盘库 + 临时目录 + 负控）。
- [ ] `dart analyze` 逐字 `No issues found!`。
- [ ] `dart test` 全绿，**记录最终用例总数**（控制器要把它写进门禁期望值）。
- [ ] 文件卫生自检（LF / 无 BOM / 无 NUL / `print(`=0）。
- [ ] 写 `reports\task72-w1-report.md`。

## 3. 验收清单（worker 自验，做完才算交付）

| 判据 | 自验方式 |
|---|---|
| API 契约逐字符合 | 对照真源 §2.3 逐条核 |
| 用例数 ≥ 9 且含 3 条负控 | `dart test` 输出里的用例名逐条可见 |
| analyze 零 issue | `dart analyze` 输出逐字 `No issues found!` |
| 未越写集 | `git -C F:\soft\00selfmade\fluxlog status --porcelain -uall` 里只有本棒 3 个产品路径 + 报告 |
| 依赖未动 | `pubspec.yaml` / `pubspec.lock` **零改动** |
| 文件卫生 | 逐字节检查（LF / BOM / NUL / `print(`） |

## 4. 回报格式（`reports\task72-w1-report.md`）

```
# Task 72 · W1 报告（core_db 快照/恢复能力）
## 1. 交付物（路径 / 行数 / 字节数 / sha16）
## 2. API 实现要点（逐条对照真源 §2.3，标明 VACUUM INTO 用的是绑定参数还是转义字面量）
## 3. 单测清单（T1–T10 逐条：用例名 + 断言要点）
## 4. 原始输出（dart analyze / dart test 的尾部原始行，含最终用例总数）
## 5. 文件卫生自检（逐字节结果）
## 6. 写集核验（git status 原文）
## 7. AMBIGUITIES / 未做的事（如实登记）
```

## 5. 歧义规则

- 真源没写、但必须定的：**按「最小改动 + 可回退 + 有判别性测试」的原则自己定**，
  并在报告 §7 写明理由。
- 涉及**改 schema / 加依赖 / 动其它包 / 动 apps / 动 tools** ⇒ 一律不做，
  写进 `AMBIGUITIES` 等控制器追认。
- **不得**自行 commit / push / tag / 出包 / 装机 / 发布 / 抬版本（无授权）。
