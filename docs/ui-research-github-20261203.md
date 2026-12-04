# GitHub 高星 UI 设计开源项目调研 · 对 actlog / AFM 的价值评估

- 调研日期：2026-12-03
- 数据来源：GitHub REST API（`api.github.com/search/repositories` + `/repos/{owner}/{repo}`）实拉，星标数为当日快照
- 调研范围：软件 UI 设计相关（设计系统 / design token / 组件库 / 图标 / 视觉回归 / AI 代理的 UI 评审与「反 AI 味」工具）

---

## 1. 一句话结论

对这两个项目**最高杠杆的不是「换一个 UI 库」，而是把「设计意图 + 视觉判据」变成可执行、可回归的资产**：
actlog 缺一份落在代码仓里的 `DESIGN.md`（素材已经在 `design-demos/`），AFM 缺 token 单一来源与视觉回归基线；
GitHub 上已有成熟的开源实现可以抄判据（`awesome-design-md` / `taste-skill` / `ux-ui-agent-skills` / `handfeel` / `pixelslop`），
而不是从零发明规则。

---

## 2. 两个项目的基线（调研前提）

### actlog（知行日志 ActLog）

| 项 | 事实 |
|---|---|
| 源码位置 | `F:\soft\00selfmade\practilog\apps\desktop`（pubspec `name: actlog`，`version: 1.2.11+9`）；纯 Dart 业务包在 `packages/` |
| 技术栈 | Flutter / Dart（Windows 桌面端），本地 SQLite + JNI(`dartjni.dll`) + `flutter_local_notifications_windows` |
| 远端 | GitHub `kizemo/actlog`（Dart，公开，★1，**未声明许可证** NOASSERTION） |
| 已有设计资产 | `design-demos/`：`DESIGN.md`、`TOKENS.md`、`brand-spec.md`、`COMPARE.md`、`v1-bigtype/v2-ledger/v3-grid` 三代 HTML 原型、`b11-blueprint-*` 系列、`design-demos/*.png`；另有 `F:\soft\00selfmade\kizemo\design-demos` |
| 缺口 | 设计文档在**仓外/仓角**、不在 app 目录，AI 改界面时没有就近的「风格合同」；无 UI 视觉回归/截图基线 |

### AFM（sigma-file-manager / Alpha File Manager）

| 项 | 事实 |
|---|---|
| 源码位置 | `F:\soft\00selfmade\filemanager\sigma-file-manager`（v4.0.6） |
| 技术栈 | Vue 3.5 + TS + Vite 8 + **Tauri 2**（Rust）、Pinia、`reka-ui`（Radix Vue 同源）、`vaul-vue`、`vue-sonner`、`@lucide/vue`、vue-i18n（17 语言包，中文 locale code 是 `ch`） |
| 样式体系 | **纯 CSS + BEM**（`stylelint-selector-bem-pattern`），**不用 Tailwind**；`sigma-ui.config.json` 里 `styleSystem: "css"`、`setupTailwind: false` |
| 测试 | Vitest 单测 + `e2e-webdriver`（Edge 驱动，真实 WebView）；`npm run tauri:build` 出打包产物 |
| 远端 | GitHub `kizemo/alpha-file-manager`（TypeScript，公开，★4，GPL-3.0） |
| 已知 UI 痛点（AGENTS.md 实测记录） | ① tooltip/portal 卸载导致右键菜单连带消失（reka-ui `TooltipContentHoverable` × `ContextMenuPortal`）；② 侧边栏/设置页**图标按钮没有 UIA `Name`**；③ `tauri dev` 下路由页内容区空白 ⇒ 界面验收必须用打包产物；④ 缺陷多因「没人看见」而非「没人写」 |
| 缺口 | 无 `DESIGN.md`、无 token 单一来源（CSS 变量散在各处）、无视觉回归基线 |

---

## 3. GitHub 高星 UI 相关项目清单（★ 为 2026-12-03 实拉值）

### 3.1 设计系统内核 / Agent 设计约束（最贴我们「门禁 + 文档」文化的）

| 仓库 | ★ | 许可证 | 说明 | 对我们的价值 |
|---|---|---|---|---|
| [VoltAgent/awesome-design-md](https://github.com/VoltAgent/awesome-design-md) | 131,717 | MIT | 收集主流品牌设计系统的 `DESIGN.md` 解析，丢进项目即可让编码 Agent 生成同风格 UI | actlog/AFM 各写一份 `DESIGN.md` 的**范式参考**；AFM 目前完全空白 |
| [Leonxlnx/taste-skill](https://github.com/Leonxlnx/taste-skill) | 124,921 | MIT | 给 Agent「品味」：art direction + 参考图 + 浏览器实检，替代通用 AI 味页面 | 本地已有副本 `F:\soft\00selfmade\taste-skill`，直接复用不必再装 |
| [plugin87/ux-ui-agent-skills](https://github.com/plugin87/ux-ui-agent-skills) | 3,271 | MIT | DTCG token + WCAG 2.2 AA→AAA + 26 个 skill + **52 道会让构建失败的闸门** | 判据层直接可抄，契合我们「门禁数字」文化 |
| [style-dictionary/style-dictionary](https://github.com/style-dictionary/style-dictionary) | 4,914 | Apache-2.0 | 从单一 token 源构建跨平台样式产物 | AFM 的 CSS 变量收口的工业级做法 |
| [design-tokens/community-group](https://github.com/design-tokens/community-group) | 2,197 | — | **DTCG 官方规范**（Design Token Community Group） | token 文件格式的公开标准，避免自造格式 |
| [chakra-ui/panda](https://github.com/chakra-ui/panda) | 6,265 | MIT | 类型安全 CSS-in-JS 设计系统框架 | 不直接用，但「token → 类型安全产物」的流水线思路值得抄 |
| [nuxt/ui](https://github.com/nuxt/ui) | 7,116 | MIT | Vue3 + Reka UI + Tailwind 的组件库 | AFM 已在用 reka-ui ⇒ 可对标其组件组织与暗色模式（**不要**顺手引 Tailwind） |
| [shadcn-ui/ui](https://github.com/shadcn-ui/ui) | 129,849 | MIT | 组件源码直接进仓，自持可控 | 思路参考：AFM 若要沉淀自己的 UI 组件库，可复制「源码进仓 + 可改」的路线 |

### 3.2 AI 代理的 UI 评审 / 反「AI 味」工具

| 仓库 | ★ | 许可证 | 说明 | 对我们的价值 |
|---|---|---|---|---|
| [oil-oil/oil-ui](https://github.com/oil-oil/oil-ui) | 4,226 | MIT | UI 设计 skill：多方向探索、并列对比、对真实截图迭代 | 适合 actlog 定稿新界面方向（现有 `v1/v2/v3` 三代原型的做法可标准化） |
| [ShuaiMXu/happyhands](https://github.com/ShuaiMXu/happyhands) | 543 | MIT | 开源 AI 辅助 UI 评审：看截图、圈定改动范围、对比前后结果，本地工作台 | AFM「界面缺陷只有截图能确认」的痛点正对症 |
| [superdesigndev/superdesign-prompts](https://github.com/superdesigndev/superdesign-prompts) | 96 | MIT | 128 条经视觉筛选的 UI 设计 prompt | 生成新界面时的 prompt 素材库 |
| [maximilianfeix/handfeel](https://github.com/maximilianfeix/handfeel) | 1 | MIT | 扫 Flutter / React Native / SwiftUI / Compose 的「AI 味」 | **少数专门支持 Flutter** ⇒ actlog 直接对口 |
| [gabelul/pixelslop](https://github.com/gabelul/pixelslop) | 10 | Apache-2.0 | Playwright 实开页面量像素，抓 AI slop 模式并修 | 可直接跑 actlog `design-demos/` 里的 HTML 原型 |
| [asimons81/design-canon](https://github.com/asimons81/design-canon) | 1 | MIT | 设计策略编译器 + linter + 视觉 QA | 思路参考，不建议直接依赖 |

### 3.3 视觉回归 / 截图门禁

| 仓库 | ★ | 许可证 | 说明 | 对我们的价值 |
|---|---|---|---|---|
| [microsoft/playwright](https://github.com/microsoft/playwright) | 101,656 | Apache-2.0 | 跨浏览器 Web 测试与自动化 | 纯前端页面（Vite build 产物 / actlog HTML 原型）的截图基线主力 |
| [storybookjs/storybook](https://github.com/storybookjs/storybook) | 91,862 | MIT | 组件隔离式开发/文档/测试工作台 | AFM 组件工作台候选（成本中等，收益看组件复用度） |
| [oblador/loki](https://github.com/oblador/loki) | 1,915 | MIT | Storybook 视觉回归 | 若上 Storybook 再考虑 |
| [argos-ci/argos](https://github.com/argos-ci/argos) | 672 | MIT | 开源视觉测试平台，明确面向 AI agent | 自建视觉回归的替代方案（引入服务成本高，先别动） |

### 3.4 基础库（已在用 / 可对照）

| 仓库 | ★ | 许可证 | 说明 | 对我们的价值 |
|---|---|---|---|---|
| [tauri-apps/tauri](https://github.com/tauri-apps/tauri) | 113,483 | Apache-2.0 | 桌面应用框架 | AFM 底座，跟进上游即可 |
| [vuejs/core](https://github.com/vuejs/core) | 55,269 | MIT | Vue 3 | AFM 底座 |
| [lucide-icons/lucide](https://github.com/lucide-icons/lucide) | 26,236 | ISC(NOASSERTION) | 2000+ 线性图标 | AFM 已用 `@lucide/vue`；缺口是**图标按钮无 UIA 名**，属无障碍而非图标库问题 |
| [radix-ui/primitives](https://github.com/radix-ui/primitives) | 19,771 | MIT | 无障碍组件原语 | AFM 的 `reka-ui` 同源，踩坑（portal 卸载）时上游 issue 可搜 |
| [tailwindlabs/headlessui](https://github.com/tailwindlabs/headlessui) | 28,857 | MIT | 完全无样式、语义可及的组件 | 概念参考（AFM 用 reka 而非它） |
| [iampawan/Flutter-UI-Kit](https://github.com/iampawan/Flutter-UI-Kit) | 6,291 | Apache-2.0 | Flutter UI 样例集 | actlog 参考样例，但**是 demo 不是库**，别当依赖 |

### 3.5 参考性（React 生态，对我们不适用，仅记录避免重复调研）

`mui/material-ui` 99,435 ★ / `daisyui` 43,087 ★ / `chakra-ui/chakra-ui` 40,765 ★ / `vuetifyjs/vuetify` 41,048 ★（Vue）/ `tusen-ai/naive-ui` 18,630 ★（Vue）/ `gztchan/awesome-design` 17,853 ★ / `adobe/react-spectrum` 16,096 ★ / `markmead/hyperui` 12,290 ★ / `onlook-dev/onlook` 28,142 ★ / `DavidHDev/react-bits` 53,314 ★ / `ionic-team/ionic-framework` 52,785 ★。

---

## 4. 对 actlog（Flutter）的建议

**A1｜把设计资产搬进代码仓，就近立约（必做）**
`design-demos/DESIGN.md`、`TOKENS.md`、`brand-spec.md` 复制进 `apps/desktop/`（或 `packages/` 的 UI 包），并在仓内 `AGENTS.md` 写明「改界面先读 DESIGN.md」。
理由：素材已存在但不在 agent 改动路径上 ⇒ 每次改界面都等于重新发明视觉。

**A2｜用 `awesome-design-md` + 本地 `taste-skill` 做风格对照**
actlog 已有 `v1-bigtype / v2-ledger / v3-grid` 三代方向与 `COMPARE.md`；把选定方向写成 `DESIGN.md`，让后续 Agent 改动与之一致，而不是每次再产出「通用 AI 页」。

**A3｜UI 体检：Flutter 用 `handfeel`，HTML 原型用 `pixelslop`**
`design-demos/` 里的 HTML 原型可直接用 Playwright 跑像素判据（颜色数、圆角/阴影/间距分布、灰度层次），先把「定稿方向」用截图基线锁住；Flutter 桌面端界面本身用 `flutter_test` 的 `matchesGoldenFile` 做 golden 测试（不要用 Playwright 去测 Tauri/Flutter 原生壳）。

**A4｜可访问性门禁（对标 WCAG 2.2 AA）**
从 `ux-ui-agent-skills` 的 WCAG 清单里取触达尺寸、文字对比度、文本缩放三项，写成 actlog 的静态检查脚本接进流水线。
注意口径：这是**启发式判据**，不是像素判据 ⇒ 必须先跑一组「好样本 / 坏样本」校准阈值，否则 0 命中不等于生效。

**A5｜远端仓库补 LICENSE**
`kizemo/actlog` 公开但未声明许可证（NOASSERTION）。若打算公开，GPL-3.0（与 AFM 一致）或 MIT 需显式选定，否则他人无法合法复用。

---

## 5. 对 AFM（Vue + Tauri）的建议

**B1｜建立 `docs/brand/DESIGN.md` + token 单一来源（必做）**
AFM 现在没有任何设计文档。建议：① 从 `docs/brand/`、`docs/screenshots/` 现有资产反推一份 `DESIGN.md`；② 把散落的 CSS 变量收口到 `src/assets/tokens.css`；③ 用 `style-dictionary` 从单一 token 源生成产物，格式按 DTCG。
价值：`docs/` 下已有大量 UI 相关 handoff（`handoff-2026-10-30-theme-round2-tab-width.md` 等）说明外观反复调整 ⇒ 缺 token 合同是反复返工的根因。

**B2｜视觉回归基线（性价比最高的一条）**
AFM 已有 `e2e-webdriver`（Edge 驱动真实 WebView）与打包产物取帧流程。补一步：**关键页截图基线对比**——纯前端页面用 Playwright 跑 Vite build 产物截图；WebView 侧继续用现有 WebDriver + `PrintWindow(hwnd, hdc, 2)` 取帧（**不进影刀虚拟桌面**，抓屏要确认在 Default 桌面）。
直接收益：AGENTS.md 记录的 tooltip 面板卸载、图标按钮无 UIA 名这类缺陷，属于「改完没人看见」型，基线一上就变成红绿判据。

**B3｜无障碍专项：图标按钮补可及名称**
实测记录：侧边栏/设置页图标按钮**没有 UIA `Name`**（只有 lucide class）⇒ 「按名字找设置永远找不到」。做法：① 图标按钮加 `aria-label` / `title`；② WebView 前端侧用 `axe-core` 跑自动检查（WCAG 2.2 AA）；③ 原生侧沿用现有 UIA dump 断言 `Name` 非空。这一条对可访问性和自动化验收是同一个修复。

**B4｜组件范式对标 `nuxt/ui`，不引 Tailwind**
AFM 已用 `reka-ui`（与 Radix 同源），`nuxt/ui`（7,116★）是同族 Vue3 + Reka UI 实现 ⇒ 看它怎么做组件分层与暗色模式即可。**不要**把 Tailwind 引进来：与现有 BEM + `stylelint-selector-bem-pattern` 体系双轨，收益低于改造成本。

**B5｜`DESIGN.md` 同时当 Agent 的「风格合同」**
让后续 Agent 改动界面时读同一份文档，避免不同批次改出不同观感（`handoff-*.md` 里已出现多轮主题/间距/侧栏调整）。

---

## 6. 跨项目共用的三件套

1. **`awesome-design-md` + `taste-skill` + `ux-ui-agent-skills`**：一个给范式、一个给品味、一个给可执行判据。actlog 与 AFM 各写一份 `DESIGN.md`（actlog 是整理已有，AFM 是从零写），两份文档结构对齐，便于同一套 Agent 流程处理。
2. **反 AI 味走「像素判据 + 人工对照」**：lint 类工具（`pixelslop`/`handfeel`/`design-canon`）只作参考实现，判据要在自己的仓库里复刻并用好/坏样本校准；不能只信工具输出。
3. **视觉回归分层**：HTML 原型层（actlog）用 Playwright 截图基线；AFM 前端层用 Playwright + WebView 层用 WebDriver 取帧；Flutter 桌面层用 golden 测试。三层各用其对口工具，不要一个工具打天下。

---

## 7. 明确不建议

- 不把 React 生态（shadcn/MUI/chakra）搬进 AFM：Vue 项目不适用；AFM 要沉淀组件就照 shadcn 的「源码进仓、自持可改」思路，而不是引入依赖。
- 不为 actlog 引入 `Flutter-UI-Kit` 之类 demo 仓当依赖：它是样例集，不是库。
- 不给星标个位数的工具（`pixelslop` 10★、`handfeel` 1★、`design-canon` 1★）上生产依赖：只当思路来源。
- 不为 actlog 上 Argos/Storybook 这类重型视觉测试平台：先把 HTML 原型层用 Playwright 锁住，成本低得多。
- 不在 AFM 里同时维护 Tailwind + BEM 两套样式体系。

---

## 8. 优先级

| 序 | 事项 | 项目 | 成本 | 收益 |
|---|---|---|---|---|
| P0 | `DESIGN.md` 落到代码仓 + token 单一来源 | actlog / AFM | 低 | 高（停止反复返工 + Agent 有据可依） |
| P0 | 视觉回归/截图基线 | AFM（前）、actlog（HTML 原型层） | 中 | 高（把「只有截图能确认」变成红绿判据） |
| P1 | 图标按钮可及名称 + axe-core | AFM | 低 | 高（同时修可访问性与自动化定位） |
| P1 | AI 味扫描落地（handfeel/pixelslop 思路复刻） | actlog | 中 | 中高 |
| P2 | DTCG + style-dictionary 流水线 | AFM | 中 | 中 |
| P2 | 组件范式对标 nuxt/ui、组件库沉淀 | AFM | 中 | 中 |

---

## 9. 数据来源与方法

- 星标、许可证、语言、最近推送日期：`https://api.github.com/repos/{owner}/{repo}`（未认证，2026-12-03 拉取）
- 候选池：`https://api.github.com/search/repositories` 查询词 `topic:design-system`、`topic:design-tokens`、`topic:ui-components`、`topic:icon-library`、`topic:visual-regression`、`topic:accessibility`、`topic:tauri`、`topic:design-lint`、`"ui design" agent in:name,description`，按 `sort=stars&order=desc` 取前 12–25 条
- 项目基线事实来自本机：actlog = `F:\soft\00selfmade\practilog\apps\desktop\pubspec.yaml`；AFM = `F:\soft\00selfmade\filemanager\sigma-file-manager\package.json`、`sigma-ui.config.json`、`AGENTS.md`
- ⚠️ 未覆盖：Flutter 生态高星 UI 库（如 Material/Cupertino 封装、flutter_bloc 之类状态库）未专项检索；GitHub topic 标注不全，可能漏掉未打 topic 的高星仓库
