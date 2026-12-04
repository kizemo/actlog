# B54 批次计划 · README 标题上方插入 actlog 海报图

- 批次：**B54**（2026-12-04 · 控制器批）
- 触发：用户当轮指令「请在 GitHub 项目的 readme 页的标题上面，插入附图的海报图」
- 附件原件：`E:\Users\Duanyi\.minimax\.minimax\v2\assets\2026\12\04\19-48-01-872-asset_20261204-194801-872_697de3268403_7cc759cd-image.png`
  - 1376×768 PNG / 281,186 B / SHA256 `697DE32684033A63F0594B05EC985E93AE04A4A6CB962B5EAE37CDB9905F8227`
  - 图内容：左侧大字标语 `Log the Action. / Compound the Growth.`，下一行 `Time Grid · Learning Vault · 8D Mindset · Unified Review`，左下品牌名 `actlog`，右侧为 actlog 日视图界面截图。即本仓库产品的品牌海报。
- GitHub 对象：远端 `origin = https://github.com/kizemo/actlog.git`，README 页标题 = `README.md` 的 `# Actlog`

## 1. 目标

1. 海报图作为仓库内文件入库（R7：产出不得留在项目目录之外），README 用仓库相对路径引用，GitHub 渲染时能直接取到。
2. 在**标题上方**插入该图：`README.md`（英文主页，GitHub 默认渲染）与 `README.zh-CN.md`（中文版）两份都插，位置统一放在语言切换徽章行之后、`#` 标题行之前。
3. 新资源目录进门禁写集白名单，避免后续批次门禁跑被 `OUT_OF_SET` 判红（B53 跑#1 的教训）。

## 2. 不做

- 不改产品代码（R1：`apps\` / `packages\` 零改动）。
- 不改门禁任何计数 / 阈值 / 判据，只加白名单条目（B42/B47/B50/B52/B53 同例）。
- 不抬版本号、不出包、不动站内。
- 不执行 git 写操作（commit / push / tag 属 R8 人工验收点，须用户当轮授权）。

## 3. 写集（登记进 `reports\task51-gate.ps1` 的 `$patterns`）

| 路径 | 动作 | 说明 |
|---|---|---|
| `docs/assets/actlog-hero.png` | 新增 | 海报图入仓，逐字节等于附件原件（SHA256 对拍） |
| `README.md` | 改 | 标题上方插图（对外文本 ⇒ alt 用英文，R9） |
| `README.zh-CN.md` | 改 | 同上；alt 沿用该文件既有「英文描述」惯例 |
| `reports/task51-gate.ps1` | 改 | 仅登记 `docs/assets/*` + `docs/b54-*` + `docs/handoff-b54-*` + `reports/b54-*` |
| `reports/b54-verify.txt` | 新增 | 落盘校验记录（行尾 / ASCII / 解析 / 图片哈希 / 写集） |
| `reports/b54-gate-run1.log` | 新增 | 本批门禁跑日志 |
| `docs/b54-plan.md` | 新增 | 本文件 |
| `docs/handoff-b54-20261204.md` | 新增 | 收口交接 |
| `AGENTS.md` | 改 | §7 快照加 B54 收口轮 + 标题批次链 |

## 4. 判据（B54 自查）

| # | 判据 | 期望 | 装置 |
|---|---|---|---|
| C1 | 仓内 PNG 与附件原件逐字节一致 | SHA256 相等 | `reports\b54-verify.txt` |
| C2 | 两份 README 各命中 1 处 `docs/assets/actlog-hero.png`，且该行在首个 `# ` 标题行之前 | HITS=1 / IMG_LINE < TITLE_LINE | 同上 |
| C3 | 门禁脚本仍为纯 ASCII / CRLF / 无 BOM / PowerShell 解析 0 错 | NONASCII=0 LONE_LF=0 BOM=False PS_PARSE_ERRORS=0 | 同上 |
| C4 | 全量门禁 PASS，`OUT_OF_SET=0`（含新图）、desktop 1445 | `GATE_VERDICT=PASS` | `reports\task51-gate.ps1 -ExpectDesktopTests 1445` |

## 5. 计划

- [x] T1 附件复制进 `docs/assets/actlog-hero.png`，SHA256 对拍
- [x] T2 `README.md` / `README.zh-CN.md` 标题上方插图
- [x] T3 门禁白名单登记 + C1–C3 落盘校验
- [x] T4 全量门禁跑（期望 desktop 1445，`OUT_OF_SET=0`）
- [x] T5 台账（AGENTS.md §7）+ 本计划打勾 + 收口交接文档
- [ ] T6 人工验收点：是否授权 commit + push（GitHub 侧可见的前提）
