# 接力协议 × PractiLog 既有纪律 —— 裁决文档

> 本文件只解决一件事：`docs/AGENT-RELAY.md`（通用接力协议）与本项目 `AGENTS.md`（278 KB 真源）
> 冲突时**谁赢**。答案永远是 `AGENTS.md`。
> 绑定时间：2026-11-24 21:20 左右，由 root 会话 `mvs_1711739d1ff3435a824c226a42c5db48` 写入。
> 起链授权：用户在本会话明确指令「绑真实项目起链」+ 选定本项目 + 选定「第 1 环强制只读盘点」。

---

## 1. 裁决顺序（硬）

1. **用户当轮明确指令** >
2. **`AGENTS.md` 全部既有硬规则**（R1 写集表 / R2 门禁判据 / 分发禁令 / 脚本编码判据）>
3. **`docs/relay.json` 状态机** >
4. **`docs/AGENT-RELAY.md` 通用条款** >
5. 会话内口头推断

冲突时：通用协议里任何一条若与 `AGENTS.md` 相抵，**视为不适用**，按 `AGENTS.md` 执行，并在本环交付文档里写明「哪一条被压制、为什么」。不得反向修改 `AGENTS.md` 来迁就接力协议。

## 2. 与本项目既有角色纪律的对接

`AGENTS.md` 规定：**控制器（root 会话）不得修改 `apps\**` 与 `packages\**` 下任何文件；实现只能经 worker 子会话完成**。

接力链上每一环都是用 `session_create` 新建的 root 会话 ⇒ 因此：

- 链上任一环节要改代码，**必须在本环内派 `worker` 子会话**去做，本环自己不动 `apps\` / `packages\`。
- 本环可直接写的只有 `AGENTS.md` 授权给控制器的台账位：计划文档、`docs\B1_验收记录.md`、`progress.md`、handoff 类文档，**且必须按写集表只写自己那一行**。
- 验收结论必须来自**独立 `verifier` 子会话或门禁脚本的原始输出**，不接受实现者自我声明，也不接受「大概过」。
- 派子会话 **不要传 `effort`**：本项目运行时实测 MiniMax M3 只支持 `on`/`off`，传 `high` 会直接失败。

## 3. 写集与并发检测（source: answers）

- 允许被 agent 修改的目录 / 文件（逐条列全，写死）：
  - `apps/desktop/lib/**`
  - `apps/desktop/test/**`
  - `packages/core_domain/**`
  - `packages/core_db/**`
  - `packages/core_data/**`
  - `docs/**`
  - `reports/**`
- 禁止触碰（发布脚本、CI、签名、密钥、用户数据、门禁阈值）：
  - `release/**`
  - `scripts/installer.ps1`
  - `docs/installer.ps1`
  - `AGENTS.md R3 source line`
  - `apps/desktop/pubspec.lock`
  - `apps/desktop/windows/flutter/GeneratedPluginRegistrant.*`
  - `.vscode/**`
  - `docs/relay.json of another chain`
- 并发检测口径（先跑什么命令，看到什么就停）：
  - `git status --porcelain --untracked-files=all ; plus RELAY-ADAPTATION.md section 5: target file mtime within 30s means another writer is active`
  - 退出码 4 或输出含 `LOCK_HELD` ⇒ 立刻停链回写 `blocked`，**不要抢锁**。

> `source=defaults` 表示本节三段是安装器的**探测值**，不是用户确认值：起链前必须按
> `docs/relay/adaptation-questions.md` 向用户逐项发问，拿到答案后用 `-AnswersFile` 重跑安装器。

## 4. 验收门禁（source: answers）

- 门禁命令：`pwsh -NoProfile -ExecutionPolicy Bypass -File F:\soft\00selfmade\practilog\reports\task51-gate.ps1 -ExpectDesktopTests 1012 ; plus flutter analyze == 'No issues found!' and flutter test --reporter compact >= +1012 per AGENTS.md R2`
- 判绿口径：**只认产物文件里的结论字段，不认管道末端的 `$LASTEXITCODE`**。当前口径：`GATE_VERDICT`
- 核数口径：`git status --porcelain` 一律带 `--untracked-files=all`。
- 门禁脚本的阈值与白名单属**人工验收点**，agent 不得自行修改。

## 5. 模型与额度策略（source: answers）

- 首选：`custom_provider:provider-aa5659/deepseek-v4.1-flash-1017`
- 日间回退：`custom_provider:provider-aa5659/deepseek-v4.1-flash-1017`（08:00-19:00 Asia/Shanghai）
- 夜间回退：`custom_provider:provider-aa5659/deepseek-v4.1-flash-1017`（19:01-08:00 Asia/Shanghai）
- 上面两条 `custom_provider:provider-*` 是**本机 provider 注册 id**，属 device-specific, refill 项：换机器或换
  profile 必须重填，否则回退那一环会指向不存在的 provider，白烧一轮才暴露。`tool\scripts\install-relay.ps1`
  不会替你校验它（静态审计见 `tool\references\portability-audit-2026-11-25.md`）。
- `session_create` **没有** `effort` 字段，任何情况下都不传；同样禁传 `defer_first_turn` / `parent_session_id`。
- 建环即开跑（`turn.mode=activated`）：建环后立刻 `session get` 回读 `workspace_dir` / `effective_model` / `status` 三要素再登记。
- 判活看 `session messages` 末条 timestamp，**不看** `session get.updatedAt`。

## 6. 状态与判据口径

- `docs\relay.json` 的 `goal` 是**元目标**（把台账里最近一个未闭环批次推到门禁全绿），不是新发明的需求。具体做什么，只认项目自己的台账真源：`docs\B1_验收记录.md`、`docs\开发计划.md`、`AGENTS.md` 里最新的真源行。
- acceptance 判据**必须是可执行命令的原始输出**（门禁脚本、`dart analyze` 逐字 `No issues found!`、测试计数精确等值），不接受形容词。多包仓库的 analyze 判据要**逐包**跑。
- 取证到的「具体值」（口令、ID、哈希、路径）必须当场回读文件取该行并给校验位，禁止按形态推断。
- 路径指针落盘后必须逐字校验可解析（`Test-Path` 命中）；少后缀 / 少目录 = 真缺陷，直接修，不回头问人。

## 7. 链长与成本

`max_stages = 6`。本项目单轮实际成本明显高于探针工作区（一次唤醒可达上百次工具调用），所以：

- 每环工具调用控制在预算内，中间产物一律落文件，对话只留指针 + 结论；
- 第 6 环结束仍未闭环 ⇒ 写 `status=blocked`、`note` 说明剩余项，停链等人，不许自行加长 `max_stages`；
- 环内不得留未终态后台任务（等完 / `task_stop` / 写 `.bgtask_ack.json` 三选一）。

## 8. 链是怎么起的（防止自我起链）

- 起链动作由**人类明确指令**触发，已完成：root 会话 `mvs_1711739d1ff3435a824c226a42c5db48` 于 2026-11-24 21:2x 用 `session_create` 起 stage 1。
- 链上任何一环**不得**在目标未闭环时提前宣布 `done`；也不得在本环之外再起第二条链（`auto_relay` 只允许「自己 → 下一环」一条边）。
- 每一环的接力 prompt 正文只给**全路径指针**，不复述文档内容（用户交付偏好）。

## 9. 模型策略（用户 2026-11-24 21:17 补充要求）

### 9.1 选模顺序（每一环起下一环时，按**当时时刻**计算）

| 优先级 | 模型 key | effort | 生效时段（北京时间） |
|---|---|---|---|
| 1 | `minimax/MiniMax-M3` | **`"on"`**（M3 无 high 档，见 9.3） | 全天，只要 MiniMax 计划可用 |
| 2 | `custom_provider:provider-aa5659/auto` | **不传** | **08:00–19:00**，M3 不可用时 |
| 2' | `custom_provider:provider-aa5659/deepseek-v4.1-flash-1017` | **不传** | **19:01–次日 08:00**，M3 不可用时 |

`docs\relay.json` 的 `model_policy` 字段固化本表，起环前必读。

### 9.2 「额度用完」的可编程判据 —— 只能事后判，不能预检

MCode **没有**读取剩余额度的运行时接口（2026-11-24 查过 local-runtime 暴露的 24 个工具，无额度读取项），
所以「额度用完自动切换」只能按**失败信号**触发。以下任一命中即判定「M3 这一环不可用」：

1. `session_create(model=minimax/MiniMax-M3)` 直接返回错误；
2. 新会话首轮即失败，`mavis "session get"` / `session messages` 中出现额度 / 配额 / quota /
   insufficient / rate limit / 无可用模型 一类字样；
3. 新会话零工具调用即结束（被创建成模型不可用的空转态）。

命中后**按顺序**执行，且**同一跳最多降级一次**：

```
a) 【2026-11-24 21:5x 订正，见 9.5】本运行时 **没有 defer 姿势可用**：`session_create` 建环即开跑。
   唯一可行起环姿势 = 建环时显式传 `model` + `workspace_dir` → 立刻 `mavis "session get"` 回读
   `effective_model` / `workspace_dir` / `status.type`，三者对得上才算起环成功。
b) 会话已建但模型不可用 → mavis "session update" 改 model 为 9.1 第 2 / 2' 档，**自下一轮生效**；
   由于不存在 defer 窗口，首轮多半已随失败信号一起烧掉 ⇒ 该环按 c 重建，不要指望 update 能救回本轮。
c) session_create 直接失败 → 放弃 M3，用第 2 / 2' 档重建本环。
d) 任一降级都要：在 stages[current_stage] 回写**实际生效**的 model，并在 relay.json 追加一条降级事件
   （含触发信号原文，不得只写「已切换」）。

**代价（因无 defer 窗口而必然存在）**：降级只能事后判，所以每一次降级都要付出「一轮失败或空转」。
⇒ 判据 3（零工具调用空转）**不能只看 `status=started`**，必须 `session messages` 回读该轮是否真有工具调用。
```

仍失败 → 写 `status=blocked` 停链回报，**禁止**静默换模型硬撑、禁止改 `max_stages`。

### 9.3 effort 档位硬规则（本机实测，违反即 failed）

| 模型 | effort | 依据 |
|---|---|---|
| `minimax/MiniMax-M3` | 只接受 **`on` / `off`**；传 `high` → `failed: Invalid model thinking.effort` | 2026-11-21 后台任务 `bg_8a8b40e8` |
| 百炼 `auto` | 传 `high` 不报错、可正常完成 | 2026-11-24 `bg_a3852d31` `bg_8457886a` `bg_b53d61a9` `bg_27982133` 四次实测 |
| 百炼**显式**模型 | **传 effort 直接 failed** | 2026-11-24 08:03 cron 会话 `mvs_c51f3111f5a94e4b84f5b3fba207afd8`，同日子会话亦 `INCONCLUSIVE` |

⇒ 用户要的「推理程度高」在 M3 上**最大可行表达是 `effort:"on"`**；百炼侧**一律不传 effort**。

### 9.4 已实测 vs 待验证（不得混淆）

- **已实测（2026-11-24 本轮，`mavis "session list"` 回读原值）**：`minimax/MiniMax-M3`、
  `custom_provider:provider-aa5659/auto` 都是运行时正在使用的 key；
  `deepseek-v4.1-flash-1017` 是 `auto` 路由**实际落到过**的模型名（`bg_b53d61a9`、`bg_27982133` 完成时的 model 字段）。
- **推断、未实测**：加前缀的完整 key `custom_provider:provider-aa5659/deepseek-v4.1-flash-1017`
  未被直接观测过（前缀格式由 `.../auto` 推得）。**首次启用只能在起环时直接传该完整 key 并用
  `session get` 回读验证**（9.2(a) 已订正：本运行时无 defer 窗口）；
  若创建即报错，则 key 写法有误，就地订正本节并留证。
- **未验证**：会话**跑到一半**额度耗尽时运行时是否会自行换模型 —— 已知**不会**（会话 model 固定，
  只能 `session_update` 自下一轮生效）。⇒ 「额度用完切百炼」**只在接力跳上成立**；
  单环内部烧穿额度仍会失败，此时该环要按 9.2 的 b/c 由**下一环的发起方**补救。
- 跨 19:00 边界长时间运行的会话，模型**不会**随时间自动切换；策略只在起环那一刻生效。

### 9.5 `session_create` 的真实 schema（2026-11-24 `tool_search` 回读，权威）

`input_schema` 只接受这些字段（`required: ["content"]`）：`content` / `agent_name` / `title` /
`workspace_dir` / `location{mode|branch|base|worktree_dir}` / `model`。**没有 `effort`，没有
`defer_first_turn`，没有 `parent_session_id`。**

- **无 `effort`** ⇒ 用户要的「推理程度高」在**接力跳上不可表达**（`session update` 也只有
  title / archived / model）。这属**已知运行时限制**，不是待修缺陷，不得为此改用其他起链路径绕过。
  M3 档位由运行时决定；stage 1 在**未传 effort** 的情况下正常完成 78 次工具调用并交付盘点文档
  ⇒「不传 effort 可用」已实证，接力链照此运行。
- **无 `defer_first_turn`** ⇒ `content` 即首轮消息、随建随跑，**不存在「先建后发」的预检窗口**；
  9.2(a) 原稿所述 defer 姿势作废，起环后必须立刻 `session get` 回读三要素。
- **无 `parent_session_id`** ⇒ 起链溯源只能靠运行时自动记录的 `createdBySessionId`，
  加上 `relay.json.sessions[].trigger` 的人工登记，两者缺一不可。

本节由 stage 1 会话（`mvs_f0f4b5b2d4804d3fabd8f23d1e35544c`）21:46 起环时实测发现、
父会话（`mvs_1711739d1ff3435a824c226a42c5db48`）21:5x 用 `tool_search` 独立回读 schema 坐实后落地。
