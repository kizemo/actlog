# B74 派工书 · W1：源码版本抬到 1.2.19+16

> 本文件是 W1 的唯一依据。控制器（root session）按 R1 **不得改 `apps\**`**，
> 因此版本落笔全部交给本派工书。控制器负责构建 / 打包 / 装机 / 门禁。

## 0. 一句话目标

把源码版本从 `1.2.18+15` 抬到 **`1.2.19+16`**，六个文件逐字一致；
除这六个文件外一个字节都不改。

## 1. 写集（唯一允许改的六个文件）

| # | 路径 | 改什么 |
|---|---|---|
| 1 | `apps\desktop\pubspec.yaml` | 第 11 行 `version: 1.2.18+15` → `version: 1.2.19+16` |
| 2 | `apps\desktop\lib\src\app_version.dart` | `kAppVersion = '1.2.19'`、`kAppBuildNumber = '16'` |
| 3 | `apps\desktop\test\b37_learning_display_test.dart` | 断言字面量 + 组标题（见 §2） |
| 4 | `apps\desktop\test\b38_learning_alignment_test.dart` | 同上 |
| 5 | `apps\desktop\test\b43_learning_seed_test.dart` | 同上（含 test 名） |
| 6 | `apps\desktop\test\task46_font_version_test.dart` | 同上（含文件头注释） |

写集之外**一律不动**：`AGENTS.md`、`docs\**`、`progress.md`、`handoff.md`、
`tools\**`、`packages\**`、`reports\**` 全部禁止。

## 2. 逐字替换口径

1. 断言字面量：`'1.2.18'` → `'1.2.19'`；`'1.2.18+15'` → `'1.2.19+16'`；
   单独的构建号断言（如 `'15'` 或 `+15`）→ `'16'` / `+16`。
2. 组标题 / `test(...)` 名字里的 `1.2.18+15` → `1.2.19+16`
   （例：`B37 W1 T5 · 版本 1.2.18+15（D-37-g）` → `… 1.2.19+16 …`）。
3. 历史抬版注释链（形如
   `B49 出包前抬版 1.2.13+10；…；本轮出包前抬版 1.2.18+15；`）**保留既有历史不改**，
   只在末尾追加一段 `；B74 出包前抬版 1.2.19+16`。
4. `task46_font_version_test.dart` 文件头注释里「版本口径统一到 `1.2.18` + build `14`」
   改为「版本口径统一到 `1.2.19` + build `16`」。
5. 不要动与版本无关的其它字面量（`1.2.5+6` 注释、URL、作者名、许可文本等）。
6. 行尾与编码保持原样：`.dart` / `.yaml` 均为 LF、无 BOM，不要引入 `\r`。

## 3. 必须自己跑的验证（贴原始输出，不要概括）

```powershell
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'
$env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
cd 'F:\soft\00selfmade\fluxlog\apps\desktop'
& 'F:\soft\flutter\flutter\bin\flutter.bat' test --reporter compact `
  test\task46_font_version_test.dart `
  test\task39_about_version_test.dart `
  test\b37_learning_display_test.dart `
  test\b38_learning_alignment_test.dart `
  test\b43_learning_seed_test.dart
```

判据：命令退出码 **0** 且末行为 `All tests passed!`。

补充逐字复核（自己跑一遍并贴结果）：

```powershell
Select-String -Path 'apps\desktop\pubspec.yaml','apps\desktop\lib\src\app_version.dart' -Pattern '1\.2\.1[89]'
Select-String -Path 'apps\desktop\test\*.dart' -Pattern '1\.2\.18' 
```

第二条**必须 0 命中**（`test\` 下不允许残留 `1.2.18`）。

## 4. 禁止事项

- 禁止任何 git 写操作（`add` / `commit` / `push` / `tag` / `checkout` / `restore`）。
- 禁止删除、改名、移动任何文件（R4）。
- 禁止跑全量 `flutter test`（1651 例，由控制器的门禁统一跑）。
- 禁止 `flutter build`（构建由控制器执行，避免与抬版并发）。
- 禁止改门禁脚本、白名单、台账。

## 5. 报告格式（缺一项即算未完成）

1. 六个文件的 `git diff --stat` 片段（只贴这六个文件）。
2. `kAppVersion` / `kAppBuildNumber` / pubspec 版本行的**逐字**现值。
3. 五个测试文件的 flutter test 原始末行 + 退出码。
4. 第二条 grep（`test\` 下 `1.2.18`）命中数 = 0 的原文输出。
5. 声明：除写集六个文件外未改任何字节。