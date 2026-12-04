# B56 计划 · 中文 README 海报渲染核对 + 台账订正（2026-12-04 夜）

> 纯控制器批：零产品代码改动、不抬版本、不出包、不动门禁判据（只做写集登记）。

## 1. 背景

- 上一棒（B54 / B55）已收口：英文品牌海报入仓并完成渲染核对；AGENTS.md §7 历史正文瘦身归档。
- 中文 README 海报换中文版 `docs/assets/actlog-hero-zh.jpg`（106,170 B / sha16 F85EDBAC7CE72284），
  随 `48875e8` 提交并推送；但台账（AGENTS.md §7 挂账行 + `docs\handoff-b54-20261204.md` 附录续行）
  仍写「未提交，待当轮授权 commit+push」—— 与盘上事实矛盾，属**陈旧登记**。
- B55 附录留话：「白名单登记发生在快照之后，其效果由下一棒完整跑批覆盖验证」⇒ 本棒必须跑一次完整门禁。

## 2. 目标与裁决

- **C1 门禁**：完整跑批 `reports\task51-gate.ps1 -ExpectDesktopTests 1445`，覆盖 B55 遗留的白名单登记验证义务。
- **C2 渲染核对**：GitHub 侧中文 README 海报必须真的渲染出来。三证齐才算 PASS ——
  ① 渲染 HTML 命中 `<img>` 且指向仓库内路径；② 公网拉到的图片字节与仓内文件 sha256 逐字一致；
  ③ 真实浏览器（Edge）截图目视。
- **C3 台账订正**：把「未提交」改成盘上事实（已随 `48875e8` 提交并推送，AHEAD/BEHIND=0 0），
  并按惯例把本棒收口 commit 的 sha 留给下一棒补登。
- **C4 alt 文本**：中文 README 的海报 alt 仍描述英文海报原文 ⇒ 按同文件既有惯例（中文界面截图用中文 alt）改为中文描述。
- **C5 边界**：不改产品代码、不抬版本、不出包、不做站内替换 / tag / GitHub Release；git 写操作是人工验收点。

## 3. 写集表（控制器独占）

| 路径 | 角色 | 本轮动作 |
|---|---|---|
| `reports\task51-gate.ps1` | 门禁脚本 | 仅追加 B56 白名单登记（3 条），不动判据 / 阈值 / 计数 |
| `README.zh-CN.md` | 对外文案 | 海报 alt 文本改为中文描述（第 3 行，等长替换） |
| `docs\b56-plan.md` | 计划 | 本文件 |
| `docs\handoff-b56-20261204.md` | 交接 | 本棒完整交接 |
| `docs\handoff-b54-20261204.md` | 交接 | 订正附录续行的陈旧登记 |
| `AGENTS.md` | 台账 | §7 git 行 + 挂账行订正 + B56 收口条目 |
| `reports\b56-verify\*` | 证据 | 门禁快照 + GitHub 侧核对日志 + 浏览器截图 |

写集之外零改动，门禁 `OUT_OF_SET=0` 为判据。

## 4. 复选框（只有控制器能打勾，等长替换 `- [ ] ` → `- [x] `）

- [x] T1 读 AGENTS.md §2/§7 + 交接指针，核实现状（git 实况 / 台账 / 挂账逐条对账）
- [x] T2 门禁写集登记（3 条白名单，纯登记）+ 脚本 ASCII / CRLF / PS 解析 0 错复核
- [x] T3 完整跑批门禁（-ExpectDesktopTests 1445）⇒ GATE_VERDICT / VIOLATIONS / OUT_OF_SET
- [x] T4 GitHub 侧中文海报渲染核对（三证：渲染 HTML img 命中 / 图片字节 sha256 对拍 / Edge 截图目视）
- [x] T5 台账订正（AGENTS.md §7 两行 + handoff-b54 附录续行）+ alt 文本订正
- [x] T6 收口交接文档 `docs\handoff-b56-20261204.md` + 复选框全打勾
- [ ] T7 人工验收点：commit + push 授权（用户当轮裁决）

## 5. 证据索引

- 门禁真源：`reports\task51-gate\summary.txt`（RUN_AT 见文件内）
- 本棒快照：`reports\b56-verify\b56-gate-summary.txt`
- GitHub 侧核对：`reports\b56-verify\b56-github-check.txt`（含公网实拉字节/sha256 对拍）+ `reports\b56-verify\blob-readme-zh.html`（渲染页 HTML，458,467 B，海报命中 5 处）+ `reports\b56-verify\raw-readme-zh.md`（raw README，35,258 B，海报行命中）+ `reports\b56-verify\actlog-hero-zh.pub.jpg`（公网图片副本 106,170 B）
- 浏览器截图腿**未取到**（诚实边界）：`reports\b56-verify\github-home-en.png` = 1440×1700 全白，是 Edge 无头失败路径的**负控**留证，不是渲染成功的证据
