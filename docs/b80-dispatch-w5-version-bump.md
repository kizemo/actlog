# B80 · W5 派工书 —— 抬版本到 1.2.21+19（出包装机验收的前置）

- 批次：B80 · 角色：worker（实现者）
- 上游真源：`docs\b80-ledger.md`（裁决 D1–D8）、`docs\handoff-b80-20261210.md`（§6/§7 待授权项）
- 触发原因：用户当轮授权「出包装机验收」。**只做本地安装包 + 静默装机 + 真机验收**；站内替换 / GitHub Release / tag / APK / commit / push **一律不做**（AGENTS.md R3）。本派工只负责**抬版本**这一步。

---

## 1. 目标（唯一）

把应用版本从 **`1.2.20+18`** 抬到 **`1.2.21+19`**，并保证**所有钉死该版本号的测试断言同步更新**，使 desktop 全量测试仍然全绿、analyze 仍逐字 `No issues found!`。

**不要**出包、不要装机、不要 commit、不要改任何功能逻辑。

---

## 2. 事实基线（控制器已盘上回读）

当前版本字面量分布（`apps\desktop` 内，**排除 `build\`**）：

| 文件 | 位置 | 现状 |
|---|---|---|
| `apps\desktop\pubspec.yaml` | L11 | `version: 1.2.20+18` |
| `apps\desktop\lib\src\app_version.dart` | L9 | `const String kAppVersion = '1.2.20';` |
| `apps\desktop\lib\src\app_version.dart` | L12 | `const String kAppBuildNumber = '18';` |
| `apps\desktop\test\b38_learning_alignment_test.dart` | L575-590 | group 名「版本抬到 1.2.20+18」+ 3 条 `expect` + 1 条 `RegExp` 逐字匹配 |
| `apps\desktop\test\b37_learning_display_test.dart` | L628-643 | group 名「版本 1.2.20+18（D-37-g）」+ 3 条 `expect` + 1 条 `RegExp` 逐字匹配 |
| `apps\desktop\test\b43_learning_seed_test.dart` | L121-130 | 用例名「版本号已升到 1.2.20+18」+ `contains('version: 1.2.20+18')` + 2 条 `expect` |
| `apps\desktop\test\task46_font_version_test.dart` | L11-47 | 文档注释 + `match.group(0)` / `group(1)` / `group(2)` / `kAppVersion` / `kAppBuildNumber` / `kAppVersionFull` 六处 |

**不需要改的地方（已确认，勿动）**：
- `apps\desktop\windows\runner\Runner.rc` 用的是 `#define VERSION_AS_STRING FLUTTER_VERSION`（构建时由 Flutter 从 pubspec 注入），**没有硬编码版本字面量** ⇒ 不改。
- `apps\desktop\android\app\build.gradle.kts` 用的是 `flutter.versionCode` / `flutter.versionName`（同样从 pubspec 注入）⇒ 不改。

---

## 3. 写集（严格）

**允许改（且仅允许改）**：

1. `apps\desktop\pubspec.yaml`
2. `apps\desktop\lib\src\app_version.dart`
3. `apps\desktop\test\b37_learning_display_test.dart`
4. `apps\desktop\test\b38_learning_alignment_test.dart`
5. `apps\desktop\test\b43_learning_seed_test.dart`
6. `apps\desktop\test\task46_font_version_test.dart`
7. **你自己 grep 出来的、还有别处钉死 `1.2.20` / `18` 的 `apps\desktop\test\*.dart`**（已知候选：`task39_about_version_test.dart`、`task45_about_page_gaps_test.dart`、`task73_snapshot_settings_test.dart` —— 但要**以你自己 grep 的结果为准**，并在报告里列出你实际改了哪些）

**禁止改**：`apps\desktop\lib\**` 的其它文件、`packages\**`、`docs\**`、`reports\**`、`AGENTS.md`、门禁脚本、任何功能逻辑、任何断言的语义（只允许把版本字面量同步到新值）。

---

## 4. 具体改动

### 4.1 生产侧（2 个文件）

```dart
// apps/desktop/pubspec.yaml
version: 1.2.21+19

// apps/desktop/lib/src/app_version.dart
const String kAppVersion = '1.2.21';
const String kAppBuildNumber = '19';
```

`kAppVersionFull` 是插值常量（`'$kAppVersion+$kAppBuildNumber'`），**不要硬写**。

### 4.2 测试侧（钉死字面量必须同步）

把上述测试里所有 `1.2.20` → `1.2.21`、`'18'`（版本号语境）→ `'19'`、`1.2.20+18` → `1.2.21+19`，**包括 group 名 / 用例名 / 注释里的版本叙述**（注释里的版本史叙述可保留历史链条，但**末尾那句「本轮抬版 …」要同步到 1.2.21+19**）。

### 4.3 必须保留的判别力

- `b37` 用例里的「`lib/` 下无 `1.2.2` 残留」检查用的是 `RegExp(r'1\.2\.2(?!\d)')` —— **保留这个正则不动**。`1.2.21` 不会误命中（`1.2.2` 后面跟数字 `1`），判定仍成立。
- 各用例的**断言条数与语义一条不许删**。只许改版本字面量。

---

## 5. 验收判据（逐条给证据）

1. `flutter analyze --no-pub`（`apps\desktop`）**逐字** `No issues found!`（贴原始行 + exit code）。
2. **版本相关测试文件全绿**：`flutter test --no-pub test\b37_learning_display_test.dart test\b38_learning_alignment_test.dart test\b43_learning_seed_test.dart test\task46_font_version_test.dart test\task39_about_version_test.dart` —— 贴尾行与用例数。
   （`flutter test` 一次只接受一个路径时请分次跑，分次贴各自尾行。）
3. **全仓残留扫描**：在 `apps\desktop` 下（**排除 `build\`**）grep `1\.2\.20` 与 `kAppBuildNumber = '18'`，报告命中数。要求：**生产代码 0 命中**；测试文件里只允许出现「历史版本叙述」语境（若你把历史链条也留下了，在报告里逐条列出并说明是叙述而非断言）。
4. **版本一致性自证**：报告里给出 `kAppVersion` / `kAppBuildNumber` / `kAppVersionFull` / pubspec `version:` 四处的**盘上回读**原文（带行号）。
5. **未验证项**：本批**未出包、未装机、未跑 desktop 全量**（全量由控制器在门禁里跑），请如实标注。

---

## 6. 本机工具坑（务必遵守）

- **代理坑（坑 179）**：跑任何 flutter/dart 命令前先清 5 个代理变量
  `$env:ALL_PROXY=$null; $env:http_proxy=$null; $env:https_proxy=$null; $env:HTTP_PROXY=$null; $env:HTTPS_PROXY=$null`
  并设 `$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'`。desktop 段一律加 `--no-pub`。
- **flutter 路径**：`F:\soft\flutter\flutter\bin\flutter.bat`。
- **test_cache 坑（坑 178）**：跑测前用 **`Rename-Item`** 把 `apps\desktop\build\test_cache\build` 改名挪走（`Move-Item` 会被安全策略硬拦）。
- 一律**绝对路径**，不要 `Set-Location`；git 用 `git --no-pager -C F:\soft\00selfmade\fluxlog status --porcelain -uall`（裸 `git status` 会以 0xE9 崩，坑 177）。
- **R4 不删文件**：永久删除禁止，只允许改名。
- 权限策略拦「同一命令里改工作目录 + 写文件」的组合 ⇒ 跑测与写日志拆成两次调用。

---

## 7. 交付报告（六段）

1. 改了哪些文件（绝对路径 + 行级改动）
2. 四处版本口径的**盘上回读**原文（带行号）
3. analyze 原始输出行 + exit code
4. 版本相关测试的尾行与用例数
5. 残留扫描结果（`1.2.20` / `build 18` 在 `apps\desktop` 非 build 目录下的命中清单）
6. 未验证 / 存疑项

---

## 8. 明确不做

- 不出包、不装机、不构建 release 树（控制器做）。
- 不抬第二个版本号、不动 `Runner.rc`、不动 `build.gradle.kts`。
- 不改功能逻辑、不改断言语义。
- 不改 `docs\` / `reports\` / `AGENTS.md` / 门禁脚本。
- 不 commit / push / tag / Release / 发 APK。
