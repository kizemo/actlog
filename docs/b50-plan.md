# B50 计划 · actlog GUI 全主题美化（ui-ux-pro-max 补全口径）

状态：待开工（等 B49 = 1.2.13 发布链收口后启动，避免与打包争用构建产物）。
授权：用户 2026-12-03 当轮指令第 2 条「请调用 /ui-ux-pro-max 对 actlog 的 GUI 所有主题进行一次美化」。
发布顺序裁决（用户问卷）：先发 1.2.13 修复版，美化另起一批，完成后再单独出包上传（预期 1.2.14）。

## 1. 设计口径（硬约束）

- 定稿方向 = B `v2-ledger`（墨径账页流），见 `design-demos\direction-approved.md`。不收色相、不收母题。
- `design-demos\TOKENS.md` 是设计权威，本批**只许改 §8**；其余节一律不动。
- ui-ux-pro-max 是**补全器不是替换器**：其 `--design-system` 输出（Claymorphism 风格、橙/琥珀配色
  primary #D97706 / secondary #F59E0B / accent #059669）与定稿冲突，**整体驳回色相与母题**；
  只采纳间距节奏、对比度、状态一致性、排版阶梯等补全类建议。
- 每条采纳/驳回必须逐条落 `design-demos\MERGE-NOTES.md`（新文件，英文名），给出依据与落点。
- 覆盖矩阵 = 浅色/深色 × AppAccent ink/green/blue × DensityProfile 三档，共 18 个组合；
  任何改动必须在全部组合下成立，不许只修浅色或只修 ink。

## 2. 输入（已落盘，直接读）

- `reports\b49-uiux\01-design-system.md`（3145 B）
- `reports\b49-uiux\02-tokens-dtcg.json`（3479 B）
- `reports\b49-uiux\03-stack-flutter.txt`（1528 B）
- `reports\b49-uiux\04-ux-dark-contrast.txt`（1235 B）
- `reports\b49-uiux\05-style.txt`（1916 B）
- `reports\b49-uiux\06-typography.txt`（3177 B）
- `docs\gui-design-optimization-plan-20261203.md`（四机制方案，B48 产物）
- 主题真源：`apps\desktop\lib\src\theme\theme_tokens.dart`（颜色真源，lightFor/darkFor）、
  `app_theme.dart`（浅/深装配）、`app_tokens.dart`（尺寸）、`density_profile.dart`（三档）、
  `app_fonts.dart`、`contrast.dart`。

## 3. 写集（worker 唯一写集；控制器不改 apps\ / packages\）

| 编号 | 路径 | 说明 |
|---|---|---|
| W-50-1 | `apps/desktop/lib/src/theme/*` | 颜色/尺寸/密度/字体装配的补全类调整 |
| W-50-2 | `apps/desktop/test/b50_*_test.dart`（新增）+ 既有主题测试（theme_tokens_*、app_theme、dark_color_scheme、timeline_contrast） | 判别性测试：好/坏样本各一；计数变化须报控制器 |
| W-50-3 | `design-demos/TOKENS.md`（仅 §8）+ `design-demos/MERGE-NOTES.md`（新增） | 设计台账 |
| W-50-4 | `docs/b50-*`、`reports/b50-*` | 计划/报告（控制器登记门禁） |

越界红线：不改 `packages\**`；不改 widgets 业务逻辑（若某补全必须动 widget，先停下报控制器裁决）；
不做任何 git 写操作；不删文件（改名挪走）。

## 4. 验证（worker 自跑，全部留证）

1. `flutter analyze`（apps\desktop）末行逐字 `No issues found!`。
2. 主题相关测试全绿：`theme_tokens_*_test.dart`、`app_theme_test.dart`、`dark_color_scheme_test.dart`、
   `timeline_contrast_test.dart` + 新增 b50 测试。widget 测试内仓储/DB 调用必须包 `tester.runAsync`，禁 `pumpAndSettle`。
3. `tools\gates\g4_contrast.ps1` 对比度门禁 PASS（18 组合全覆盖口径以该装置为准）。
4. 跑全量前先把 `apps\desktop\build\test_cache\build` 用 Move-Item 改名挪走（若存在）。
5. 镜像环境变量进程内设置：PUB_HOSTED_URL / FLUTTER_STORAGE_BASE_URL（flutter-io.cn）。

## 5. 收口（控制器）

- 门禁登记：`apps/desktop/lib/src/theme/*`（核对既有登记）、`apps/desktop/test/b50_*`、
  `design-demos/TOKENS.md`、`design-demos/MERGE-NOTES.md`、`docs/b50-*`、`reports/b50-*`；
  desktop 期望数 = 1403 + 新增 b50 用例数（worker 报实测）。
- 版本抬升 1.2.13+10 → 1.2.14+11（同 B49 六文件形态，派 worker 或复用装置）。
- 出包 → 装机验收 → commit + push（英文 subject）→ 站内上传 + 公网回读对拍。
- git tag / GitHub Release 仍不做（未授权）。

## 6. 诚实边界

- 美化效果的真机像素证据需装机后取证；若控制台锁屏等客观阻塞，如实记阻塞，不虚报。
- ui-ux-pro-max 的建议若与既有判别性测试冲突，以测试与定稿方向为准，驳回并记录。
