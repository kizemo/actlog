# 提升 GUI 设计美观度 / 统一设计风格的 Agent Skill 对比与落地建议

- 日期：2026-12-03（★ 均为当日 GitHub API 实拉值）
- 适用对象：**actlog**（Flutter/Dart Windows 桌面端）、**AFM**（Vue3 + TS + Vite + Tauri 2）
- 上游报告：`docs/ui-research-github-20261203.md`（本文件是其中的「skill 专章」）
- 方法：GitHub REST API 实拉 + 拉取 `pbakaus/impeccable`、`nextlevelbuilder/ui-ux-pro-max-skill` 的 README 核对能力边界 + 盘点本机已装/已克隆的 skill

---

## 0. 结论（先看这三条）

1. **「统一风格 + 管理 GUI 设计」的最直接答案：`nextlevelbuilder/ui-ux-pro-max-skill`（★157,955，MIT）**。它能生成完整设计系统、支持 `--persist` 出 `MASTER.md + pages/*.md` 分层（全局规范 + 单页覆盖），能导出 **DTCG / CSS 双格式 token**，且 **22 个技术栈里同时含 Flutter 与 Vue/Nuxt UI**；**官方支持 MiniMax Code**（`uipro init --ai minimax`，落到 `.minimax/skills/`）⇒ 装一次两个项目都能用。
2. **审美提升最直接的 skill：`pbakaus/impeccable`（★121,282，Apache-2.0）**。24 条命令（bolder/quieter/typeset/layout/critique/audit/polish/harden…）+ **62 条确定性「AI 味」规则（不烧 LLM、不用 API key）** + `PRODUCT.md`/`DESIGN.md` 上下文文件。**但有一条硬边界必须记住**：它的 *native audit 能直接读 Flutter/SwiftUI/Compose/React Native 源码*，而 **detector（像素级规则）、live mode、edit hook 是 web-only**（因为它们跑在浏览器里的 HTML/CSS 上）。⇒ actlog 只能用它的**审计与上下文层**，不能用它的像素 detector。
3. **本机已有两份现成资产，别重复安装**：`F:\soft\00selfmade\taste-skill`（★124,989，MIT，内含 13 个子 skill：`brandkit` / `redesign-skill` / `image-to-code-skill` / `imagegen-frontend-web` / `imagegen-frontend-mobile` / `minimalist-skill` / `soft-skill` / `brutalist-skill` / `stitch-skill` / `output-skill` / `taste-skill` 等）与 **MCode 环境已可用**的 `impeccable`、`frontend-design`（Anthropic `frontend-design`，上游 `anthropics/skills` ★203,888）。

---

## 1. 为什么不能只看星标：三条判据轴

选型时星标只说明「有多少人在用」，不说明「能不能用在你这个栈上」。必须同时看：

| 轴 | 问题 | 取值 |
|---|---|---|
| **A. 作用面** | 它怎么“看”界面？ | ① 纯文本启发式（读代码/文档规则）② 代码静态扫描（解析源码）③ 渲染像素（需要浏览器）④ 运行时交互（需要 dev server + 浏览器） |
| **B. 栈覆盖** | 它读得懂你的 UI 吗？ | Web（HTML/CSS/JSX/TSX） / Vue / Flutter 源码 / 原生桌面 |
| **C. 产物形态** | 它留下什么可长期持有的东西？ | 一次性建议 / 可执行门禁（CI 退出码）/ **可持久化的设计系统文件**（MASTER.md + tokens） |

**关键推论**：actlog 是 **Flutter 桌面端**（不是 WebView）⇒ 凡是作用面落在 ③/④（浏览器像素、dev server）的工具，对 actlog 的真实界面**一律不适用**，只能用于 `design-demos/` 里的 HTML 原型。AFM 的前端是 **Vue 跑在 WebView2 里** ⇒ 作用面 ③/④ 对它的**前端层**有效，但**打包后的真机界面仍然只能用 WebDriver 取帧**（这条与 AFM 既有验收纪律一致）。

---

## 2. 总对比表

★ = 2026-12-03 实拉；「作用面」按 §1 的 ①②③④ 编号。

| # | Skill / 仓库 | ★ | 许可证 | 作用面 | 栈覆盖 | 产物 | **对 actlog** | **对 AFM** |
|---|---|---|---|---|---|---|---|---|
| 1 | **ui-ux-pro-max-skill**（nextlevelbuilder） | **157,955** | MIT | ① + ③（Python 检索引擎，纯标准库） | 22 栈：**含 Flutter、SwiftUI、Compose、WinUI3、WPF、Uno、JavaFX、Vue、Nuxt UI、React/shadcn** | **设计系统生成器**：`MASTER.md` + `pages/*.md` + `tokens.json(DTCG)` + `tokens.css` + `preview.html` | ★★★★★ **首选**：`--stack flutter` 出 Flutter 规范；`--tokens dtcg` 导出 DTCG token | ★★★★★ **首选**：`--stack vue` / `nuxt-ui`；token 直接落 `src/assets/tokens.css` |
| 2 | **impeccable**（pbakaus） | **121,282** | Apache-2.0 | ① + ② + ③（native audit 读源码；detector 扫 DOM/URL） | Web 全部；**native audit 支持 Flutter/SwiftUI/Compose/RN** | `PRODUCT.md`、`DESIGN.md`、24 命令、**62 条确定性规则**（CI 退出码 0/1/2、SARIF、GitHub Annotations） | ★★★★☆ **只取上下文层 + native audit**；**detector/live/hook 是 web-only，对 Flutter 无效** | ★★★★★ 全可用：`/impeccable init`→`document` 出 DESIGN.md，`detect src/` 或 `detect http://localhost:5173` 进 CI |
| 3 | **taste-skill**（Leonxlnx） | **124,989** | MIT | ① + ③ + ④（art direction + 参考图 + 浏览器实检） | Web / 移动（本地 13 个子 skill） | art-direction 提示词 + 参考图工作流 | ★★★☆☆ 可用**判据层**（审美原则与参考图），浏览器实检环节对 Flutter 无效 | ★★★★☆ 可用；`redesign-skill` / `image-to-code-skill` 直接对口「改已有界面」 |
| 4 | **awesome-design-md**（VoltAgent） | **131,849** | MIT | ①（文档语料） | 与栈无关 | `DESIGN.md` 模板语料（各品牌设计系统解析） | ★★★★☆ actlog 的 `DESIGN.md` 可直接对标品牌语料补齐 | ★★★★★ AFM 缺 DESIGN.md，这是最合适的起点 |
| 5 | **ux-ui-agent-skills**（plugin87） | **3,272** | MIT | ① + ②（**52 道会让构建失败的闸门**） | any-framework code | DTCG token + WCAG 2.2 AA→AAA + 26 skills + 52 gates | ★★★★☆ 闸门思路可移植（Flutter 侧要自己写等价检查） | ★★★★★ 与 AFM 现有 `npm run check` 门禁文化同构，改造成本最低 |
| 6 | **handfeel**（maximilianfeix） | **1** | MIT | ②（静态扫描，输出 SARIF） | **Expo/RN/Flutter/SwiftUI/Compose** | “AI 味” lint 规则集 | ★★★★☆ **少数专门支持 Flutter** 的工具；★ 低但**形态正对**，作为判据来源而非依赖 | ★★☆☆☆ 只覆盖移动端，对 Web 无效 |
| 7 | **pixelslop**（gabelul） | **10** | Apache-2.0 | ③（Playwright 实开页面量像素） | Web | 设计质量扫描 + 自动修 | ★★☆☆☆ 只能用于 `design-demos/` 的 HTML 原型 | ★★★★☆ 可扫 Vite dev server；不能代替打包真机验收 |
| 8 | **happyhands**（ShuaiMXu） | **545** | MIT | ③ + ④（看截图、圈定改动范围、前后对比） | 截图驱动 ⇒ 与栈无关 | 本地评审工作台 | ★★★★☆ Flutter 截图（golden PNG）可喂进去 | ★★★★☆ 打包产物截图可喂进去 |
| 9 | **design-canon**（asimons81） | **1** | MIT | ① + ② + ③ | 通用 | 设计策略编译器 + linter + 视觉 QA | ★★★☆☆ 形态对（策略即代码），规模太小，只抄判据 | ★★★☆☆ 同上 |
| 10 | **oil-ui**（oil-oil） | **4,230** | MIT | ① + ③ + ④（多方向探索、并列对比、对真实截图迭代） | Web 为主 | UI 设计 skill | ★★★☆☆ 可用于 `design-demos/` 的方向探索；Flutter 界面需喂截图 | ★★★★☆ 可用 |
| 11 | **superdesign-prompts**（superdesigndev） | **96** | MIT | ① | 通用（Web 语境） | 128 条视觉筛选的 UI prompt | ★★★☆☆ prompt 素材可参考 | ★★★☆☆ 同 |
| 12 | **refactoring-ui-skill**（jaywilburn） | **118** | MIT | ① | 原则与栈无关（偏 Tailwind 语汇） | 层级/排版/色彩启发式 | ★★★★☆ **纯启发式，对 Flutter 同样成立** | ★★★★☆ 同 |
| 13 | **ui-design-brain**（carmahhawwari） | **914** | 无声明 | ① | 通用 | 组件知识 + 布局模式 | ★★★☆☆ | ★★★☆☆ |
| 14 | **32-ui-design-styles**（Spikesix） | **49** | 无声明 | ① + HTML 样例 | Web | 32 风格 / 64 配色 + 可跑 HTML | ★★☆☆☆ | ★★★☆☆ 适合当“风格参考图库” |
| 15 | **tasteful-ui-skill**（DonkeyKing01） | **28** | MIT | ① | 通用 | taste-first 设计 skill | ★★☆☆☆ | ★★☆☆☆ |
| 16 | **emilkowalski/skills** | **62,351** | MIT | ① | Web 动效/前端哲学 | 动效与交互手感方法论 | ★★☆☆☆ 桌面端动效参考 | ★★★☆☆ 交互反馈可参考 |
| 17 | **anthropics/skills**（含 `frontend-design`） | **203,888** | 无声明 | ① | Web | Anthropic 官方前端设计 skill（本机已可用 `frontend-design:frontend-design`） | ★★☆☆☆ 面向网页 | ★★★☆☆ 已是本机现成能力，零安装 |
| 18 | **happyhands / sheet / artboards** 等工具类 | 545 / 150 / 39 | MIT / AGPL / MIT | ④ | — | 本地设计工作台/画布 | ★★☆☆☆ | ★★☆☆☆ 协作成本大于收益 |

> 说明：第 11–18 项的作用是**补品味与启发式**，不是补工程能力；真正能「管理」设计风格的是第 1、2、4、5 项。

---

## 3. 分层推荐

### 第一梯队：立刻用（解决「统一 + 管理」）

| Skill | 动作 | 落点 |
|---|---|---|
| **ui-ux-pro-max** | `npm i -g ui-ux-pro-max-cli` → `uipro init --ai minimax --global`（装到 `~/.minimax/skills/`）→ 在项目里 `uipro init --ai minimax` | 生成 `design-system/<slug>/MASTER.md` + `tokens.css` + `preview.html`，**两个项目各生成一份**，从此「风格」有单一真值源 |
| **impeccable** | 本机已可用；`/impeccable init`（写 `PRODUCT.md`）→ `/impeccable document`（把现有视觉体系抽成 `DESIGN.md`） | AFM 立刻可做；actlog 只做上下文层 |
| **awesome-design-md** | 取 2–3 份目标风格（Apple HIG / Fluent 2 / Material 3）的 DESIGN.md 当模板 | 两项目的 `DESIGN.md` 结构对齐，便于同一套 Agent 流程 |
| **taste-skill** | 直接用本地副本 `F:\soft\00selfmade\taste-skill`（`redesign-skill` / `image-to-code-skill`） | AFM 的「改已有界面」场景；actlog 取判据层 |

### 第二梯队：判据 / 门禁层（让审美可回归）

`ux-ui-agent-skills`（52 闸门 + WCAG 2.2）· `handfeel`（Flutter 专属 AI 味 lint）· `pixelslop`（Playwright 像素）· `happyhands`（截图前后对比）· `design-canon`（策略即代码）。
用法统一：**只抄判据，不当依赖**——把规则落成我们自己仓里的检查脚本，先跑好/坏样本校准阈值。

### 第三梯队：品味/素材层

`refactoring-ui-skill` · `ui-design-brain` · `emilkowalski/skills` · `superdesign-prompts` · `32-ui-design-styles` · `oil-ui` · 本机已有 `frontend-design`、`huashu-design`。

---

## 4. actlog（Flutter/Dart）专门建议

**A. 用 ui-ux-pro-max 生成 Flutter 规范**
`python search.py "desktop habit tracker productivity" --design-system --stack flutter --tokens dtcg --persist -p "ActLog"` → 产出 `design-system/actlog/MASTER.md` + `tokens.json` + `preview.html`。
Flutter 侧落地：`tokens.json` → `ThemeExtension`（`ColorScheme` + `TextTheme` + spacing/radius），一次生成、全局生效。**注意**：AFM 与 actlog 的 token 结构要一致（都用 DTCG），两个项目可共用同一套命名。

**B. impeccable 只取两层，别装 detector**
- 可用：`/impeccable init` → 写 `PRODUCT.md`（产品定位、约束）；`/impeccable document` → 把 `design-demos/` 里已定稿的 v1/v2/v3 三代方向抽成 `DESIGN.md`；`/impeccable critique`（对截图）/ `audit`（**native audit 直接读 Flutter 源码**）。
- **不可用**：detector（像素规则）、live mode、edit hook —— 上游明写这三者 web-only。装之前若选了带 hook 的安装方式，要确认 hook 不会对 `.dart` 文件做无效扫描。

**C. 现有 `design-demos/` 是资产不是垃圾**
`v1-bigtype / v2-ledger / v3-grid` 三代 HTML 原型 + `b11-blueprint-*` + `COMPARE.md` 已经是一套「方向对比」的工作流 ⇒ 用 Playwright 对这些 HTML 建截图基线（**这一层 pixelslop 类工具完全适用**），把定稿方向锁死。
Flutter 真界面用 `flutter_test` 的 `matchesGoldenFile` 做 golden 测试，**不要**用浏览器工具测它。

**D. Flutter 专属「AI 味」检查**：handfeel 的规则形态（静态扫描 + SARIF）最对路，★ 虽低但形态正对 ⇒ 把它的规则集读出来，落成 actlog 自己的 Dart/正则检查脚本。

---

## 5. AFM（Vue + Tauri）专门建议

**A. 一条命令补齐设计系统（最高杠杆）**
```
npm i -g ui-ux-pro-max-cli
uipro init --ai minimax --global          # 装 skill 到 ~/.minimax/skills/
cd F:\soft\00selfmade\filemanager\sigma-file-manager
uipro init --ai minimax                  # 项目级
python .minimax/skills/ui-ux-pro-max/scripts/search.py "desktop file manager" --design-system --stack vue --tokens css --persist -p "AFM"
```
产物 `tokens.css` 直接对接 AFM 现有的 `src/assets/index.css`（**纯 CSS + BEM，不引 Tailwind**，与 `sigma-ui.config.json` 的 `styleSystem: "css"` 一致）。

**B. impeccable 在 AFM 能用满**
- `/impeccable init` → `PRODUCT.md`；`/impeccable document` → 从 `docs/brand/` + `docs/screenshots/` 抽 `DESIGN.md`（AFM 现在完全缺这一份）。
- **CI 门禁**：`npx impeccable detect src/`（源码规则）→ 退出码 2 = 有发现；`npx impeccable detect http://localhost:5173`（渲染页规则：对比度、字号过小）→ 接进现有 `npm run check` 链（与 `lint:eslint:check` / `lint:stylelint:check` 同级）。
- SARIF 上传 GitHub code scanning：新增发现才失败，符合我们「不推翻历史」的判据口径。

**C. 与既有纪律对齐的两点**
- 62 条规则里包含**「Inter 字体 overuse」「紫蓝渐变」「卡片套卡片」「灰字压彩色底」「每个标题上放圆角图标块」** 等典型 AI 味 —— 与 AFM 文档里记的「图标按钮只有 lucide class、没有无障碍名」正好同一类问题，**一次扫描同时覆盖审美与可访问性**。
- 像素级结论仍以**打包产物 + WebDriver 取帧**为准（`tauri dev` 下路由页空白是已知特性）；impeccable/pixelslop 只在 dev server 或前端 build 上成立。

**D. 组件范式**：AFM 已用 `reka-ui`（Radix 同源），参考 `nuxt/ui`（★7,116，Vue3+Reka）组织组件与暗色模式；**不引 Tailwind**，避免与 `stylelint-selector-bem-pattern` 双轨。

---

## 6. 推荐组合（怎么搭配、别重复）

| 层 | 选谁 | 产物落在哪 |
|---|---|---|
| 风格真值源 | ui-ux-pro-max（MASTER.md + tokens） | `design-system/<slug>/`（两项目同结构） |
| 上下文合同 | impeccable（`PRODUCT.md` + `DESIGN.md`）+ awesome-design-md 语料 | 项目根，随代码入库 |
| 品味/改造手法 | taste-skill（本地副本）+ refactoring-ui 原则 + frontend-design | 用在具体页面改造，不产生文件 |
| 门禁 | impeccable detect（AFM）+ ux-ui-agent-skills 闸门思路 + handfeel 规则（actlog） | CI 退出码 + SARIF |
| 视觉回归 | Playwright 截图基线（actlog HTML 原型 / AFM 前端层）+ WebDriver 取帧（AFM 打包层）+ golden（actlog Flutter 层） | 各自仓内基线目录 |

**避坑**
- 同一个目标别同时上 3 个功能重叠的 skill（例如 impeccable 与 taste-skill 都做「改好看」）：Agent 会在多套规则间摇摆，产出反而不稳定。**每层只留一个主**。
- 个位数 ★ 的工具（handfeel 1★、design-canon 1★、pixelslop 10★）**不要上生产依赖**，只抄判据。
- 别把 web-only 工具（detector / live / pixelslop）套到 actlog 的 Flutter 界面上——它扫不到，等于「0 命中 = 生效」的假绿。
- 许可证提示：actlog 仓库目前**未声明许可证**（NOASSERTION），AFM 是 GPL-3.0。MIT/Apache-2.0 的 skill 产物（DESIGN.md / tokens / 判据脚本）可直接入库；若要**直接复制上游源码**进仓，AFM(GPL) 兼容 MIT/Apache，但 actlog 需先选定许可证。

---

## 7. 数据来源与核验

- 星标/许可证/最近推送：`https://api.github.com/repos/{owner}/{repo}`（未认证，2026-12-03）
- 能力边界核对：拉取 `pbakaus/impeccable` README、`nextlevelbuilder/ui-ux-pro-max-skill` README（2026-12-03）；impeccable 的「native audit 读 Flutter 源码 / detector 与 live mode 为 web-only」为 README 原文
- 本机盘点：MCode `available_skills` 已含 `impeccable`、`frontend-design:frontend-design`、`huashu-design`；`F:\soft\00selfmade\taste-skill` 已克隆（13 个子 skill）
- 栈事实：actlog = `F:\soft\00selfmade\practilog\apps\desktop\pubspec.yaml`（Flutter）；AFM = `F:\soft\00selfmade\filemanager\sigma-file-manager\package.json` + `sigma-ui.config.json`（Vue3 + Tauri2 + 纯 CSS/BEM）
- ⚠️ 边界：ui-ux-pro-max 的**检索与设计系统生成已在本机实测**（见 §8）；impeccable 的**具体输出质量仍未实测**，结论基于 README 声明 + 栈匹配推导；落地时需按「先跑一组好/坏样本再定阈值」的口径校准

---

## 8. 本机安装与实测记录（2026-12-03，落地后回填）

### 8.1 安装前核对：确认此前**未**安装

| 核对位置 | 结果 |
|---|---|
| `E:\Users\Duanyi\.minimax\.minimax\skills`（65 个技能） | `ui-ux-pro-max` 命中 **0** |
| `E:\Users\Duanyi\.minimax\.minimax\.builtin-skills`（34 个） | 命中 **0** |
| `E:\Users\Duanyi\.minimax\.minimax\plugins`（0 个） | 命中 **0** |
| 本会话 `available_skills` | 无 `ui-ux-pro-max` |

⇒ 安装前状态：**未安装、未配置**。

### 8.2 安装落点与规模

- **来源**：GitHub `nextlevelbuilder/ui-ux-pro-max-skill`（MIT，★157,973，克隆 commit `eceaaca`）→ 本机留一份源克隆 `F:\soft\00selfmade\ui-ux-pro-max-skill`（便于后续 `git pull` 更新）。
- **落点**：`E:\Users\Duanyi\.minimax\.minimax\skills\ui-ux-pro-max\`（MCode 真实用户级技能目录），另按上游 minimax 目标一并装入 6 个兄弟子技能：`banner-design` / `brand` / `design` / `design-system` / `slides` / `ui-styling`。
- **刻意没装到** `~/.minimax/skills\`：那是上游 CLI 的全局约定路径，但**本机不存在该目录、MCode 也不读它**（上游注释里的约定 ≠ 本机实际）；只装一份，避免同名技能双份导致选择摇摆。
- **规模**：85 个文件 / 3.7 MB（22 个栈的 CSV 数据 + 7 个 Python 脚本 + 模板）。
- **结构验收**（对齐上游 `cli/tests/e2e/minimax-skills.spec.ts` 断言）：`SKILL.md` / `scripts/search.py` / `data/` 存在；6 个子技能各有 `SKILL.md`；frontmatter `name: ui-ux-pro-max`、`description` 以 `UI/UX design intelligence` 开头；**未替换占位符残留 = 0**；SKILL.md 内引用的脚本路径可解析到真实文件（467 行）。
- **安装器**：`F:\soft\00selfmade\ui-ux-pro-max-skill\tools\install-minimax-skill.mjs`（零依赖 Node，严格复刻上游 `cli/src/utils/template.ts` 的渲染与拷贝逻辑）。**为什么不用上游 CLI**：上游 `cli/src/index.ts` 是 TS + commander，本机 bun 1.4.3 解析 `commander/lib/argument.js` 报 `error: Unexpected`，node 26 的类型剥离又不重写 `./x.js` → `./x.ts` 说明符。

### 8.3 鉴别性实测（好样本 / 坏样本各跑一次）

| 样本 | 命令要点 | 结果 |
|---|---|---|
| 好 | `--domain product "habit tracker"` | **HIT** → `Product Type: Habit Tracker`（关键词 habit/streak/routine/daily/tracker/goals/consistency/discipline） |
| 好 | `--domain product "file manager"` | **HIT** → `Product Type: File Manager & Transfer` |
| 好 | `--stack flutter "theming"` | **HIT** → 12 条 Flutter 指南（Theming / Layout / Use ThemeData …） |
| 好 | `--domain style "dashboard"` | **HIT** → `data-dense-dashboard` 等 44 条 |
| 坏 | `--domain product "zzzqqqxyzzy gibberishtoken987654"` | **MISS**（`No matches`） |
| 坏 | `--stack flutter "zzzqqqxyzzy gibberishtoken987654"` | **MISS** |

**关键发现：两个产品的定位在产品库里已直接命中**（actlog = Habit Tracker，AFM = File Manager & Transfer）⇒ 两个项目的设计系统可以直接对着现成 profile 生成，不必从零描述产品。

### 8.4 ⚠️ 修正本文件 §4 A / §5 A 的命令写法（**以本节为准**）

原写法 `search.py "..." --design-system --stack flutter --tokens dtcg --persist -p "ActLog"` 中，**`--stack` 在 `--design-system` 模式下会被上游忽略**（上游 note 原文：`--stack flutter is ignored in --design-system mode; run a separate --stack query for stack-specific guidelines`）。正确做法是**两段式**：

```powershell
$SKILL='E:\Users\Duanyi\.minimax\.minimax\skills\ui-ux-pro-max'
$PY='C:\Python314\python.exe'

# 第 1 步：生成设计系统（栈无关；--output-dir 可指定输出根，不必切目录）
& $PY "$SKILL\scripts\search.py" "desktop habit tracker productivity" `
  --design-system --tokens dtcg --project-name "ActLog" --persist --output-dir '<项目根>'

# 第 2 步：单独取栈专项指南（关键词必须是栈指南词，不是产品词）
& $PY "$SKILL\scripts\search.py" "theming layout accessibility" --stack flutter --max-results 5
& $PY "$SKILL\scripts\search.py" "theming layout accessibility" --stack vue --max-results 5
```

实测产物（本次生成于临时目录验证，未写入任何项目仓）：
`design-system/actlog/{MASTER.md 6,277 B, tokens.json 3,479 B}`、`design-system/afm/{MASTER.md 6,409 B, tokens.json 3,465 B, tokens.css 798 B}`。

### 8.5 中文查询注意

- `--domain product "习惯打卡"` 实测 **0 命中**（上游虽有 CJK 别名测试，但未覆盖该词）⇒ **产品检索用英文关键词**（"habit tracker" / "file manager" 均命中）。
- `--stack` 检索必须用**栈指南关键词**（theming / layout / animation），用产品词会 0 命中（`--stack flutter "desktop habit tracker productivity"` 实测 `Found: 0`）。
- 检索不到时上游会明确提示 `No matches` 并给出 `Closest known terms`（如 query "ticker"、"files"、"filter"）⇒ 拿它改写查询词再试，比盲目换词有效。

### 8.6 生效方式

新装入的技能**需新开会话**才会出现在 `available_skills`（技能清单按会话注入）。
