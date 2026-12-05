# B60 计划 · 移动端记录页拆分与可用性修补

> 批次：B60
> 立项日期：2026-12-05
> 前置：B59（移动端记录页可用化，desktop 测试基线 1485）
> 规范真源：`AGENTS.md`（§2 铁律 R1–R9、§5 坑速查、§7 状态快照）
> 本文件是 B60 的进度台账；复选框只有控制器（root session）可以打勾。

## §0 控制器判断（为什么是这四件事）

B59 交接 §9 留了两条产品侧挂账（① `mobile_home.dart` 1,127 行未拆；③ 搜索框无障碍标签缺失），
§10 又列了移动端继续可用化的候选。控制器对四��候选逐一核对源码后裁决如下（证据见 §1）：

| 候选 | 裁决 | 理由 |
|---|---|---|
| 记录页拆分 | **做**（T1） | 是 B59 挂账①，且是本轮两处改动（无障碍、惰性渲染）的载体；一次拆完比拆两次便宜 |
| 搜索框无障碍 | **做**（T2） | 是 B59 挂账③，真缺陷：`mobile_home.dart:548-570` 的搜索框只有 `hintText`，无任何语义标签 |
| 软键盘位移 | **先证后改**（T4） | B59 踩的坑是**取证坐标过期**，不是产品缺陷：`_EntryDetailSheet` 已用 `MediaQuery.viewInsetsOf(context).bottom` 顶起 + `SingleChildScrollView` 兜底（`mobile_home.dart:814-820`）。本轮用判据证明它成立，成立就只加回归锁、不动产品逻辑 |
| 长列表性能 | **做**（T3） | 真缺陷：记录页把 30 天全部条目**一次性**构造成 `ListView(children: ...)`（`mobile_home.dart:543-650`），条目多了就是一次全量构建 |

不纳入 B60（留给 B61）：习惯管理新增/编辑、记录页自定义区间、详情弹层复用为「新增」入口 ——
这三项是功能增量，与本轮「修补 + 重构」性质不同，混在一批里会让回归面失控。

## §1 背景（盘上实测事实，非转述）

- `apps\desktop\lib\src\mobile\mobile_home.dart` = 39,143 B / 1,127 行，一个文件里塞了：
  壳（`MobileShellHome` / `MobileShellOffline` / `_MobileBottomBar`）+ 三个 tab
  （`_TodayTab` / `_RecordsTab` / `_CaptureTab`）+ 详情弹层（`_EntryDetailSheet`）+ 行组件（`_EntryRow`）。
- 搜索框：`mobile_home.dart:548-570`，`InputDecoration` 只有 `hintText` / `prefixIcon` / `border`，
  **没有** `labelText`、**没有** `Semantics(label:)` ⇒ 无障碍树里没有可读标签（B59 实测 `desc=""`）。
- 记录页列表：`mobile_home.dart:543` 起把标题 / 搜索框 / 筛选 chip / **全部**日期头 / **全部**条目
  拼成一个 `List<Widget> children`，最后交给 `ListView(children: children)`（:644-649）⇒
  N 条记录 = N 个条目 widget 一次性构建，条目越多首屏越慢。
- 详情弹层：`_EntryDetailSheet`（:658-907）已经用
  `Padding(bottom: MediaQuery.viewInsetsOf(context).bottom)` + `SingleChildScrollView`
  顶起键盘（:814-820）⇒ **键盘位移本身大概率已具备**，但没有任何用例锁住它。
- 仓储层能力不变：`mobile_data.dart` 的 `mobileHistoryEntriesProvider` 走 `listRange`（30 天窗口），
  `filterMobileRecords` 是纯函数 ⇒ T1/T2/T3/T4 **全都不需要改 `packages\**`**，也不需要改 DB schema。

## §2 目标

1. **可维护**：`mobile_home.dart` 拆成按职责分文件，每个新文件 ≤ 500 行，主文件 ≤ 400 行；
   **零行为变化**（既有 key / 文案 / 交互 / 断言全部不变）。
2. **可读**：记录页搜索框带可被无障碍树识别的标签（设备侧判据：uiautomator 上搜索框暴露
   **与占位符不同的专属控件名「搜索记录」**；Flutter 把 `Semantics(label:)` 走 hint 通道，
   `content-desc` 仍为空 —— 2026-12-05 控制器裁决，证据见 `reports\b60-android\`）。
3. **不卡**：记录页改惰性渲染，N 条记录只构建可视行。
4. **键盘可达**：用判据证明软键盘顶起后「保存 / 标记 / 删除」仍可达；成立就加回归锁，不成立就修。

## §3 非目标（本批明确不做）

- 不改 `packages\**` 任何文件（含 core_data / core_db / core_domain）；三包测试数必须一字不变。
- 不改数据库 schema、不新增迁移、不改 `SettingsRepository`。
- 不新增第三方依赖（`pubspec.yaml` 的 dependencies 零变更）。
- 不动 `lib\main.dart` 的 `startDesktop` 分支；桌面端行为零改动。
- 不做习惯管理新增/编辑、不做记录页自定义区间、不做详情弹层复用为「新增」入口。
- 不做 git 写操作（commit / push / tag 一律留给控制器在用户授权后执行）。
- 不出 Windows 分发包、不抬版本、不做站内替换 / GitHub Release（R3）。

## §4 写集

| 角色 | 可写范围 |
|---|---|
| worker（W1） | `apps\desktop\lib\src\mobile\**`、`apps\desktop\test\b60_*.dart`、`reports\b60-w1\**`（自己的日志与报告） |
| 控制器 | `docs\**`、`reports\**`（除 `reports\b60-w1\**`）、根 `AGENTS.md`（台账行）、`reports\task51-gate.ps1`（**只加白名单行**） |

派工契约（R8）：worker 必须显式指定模型
`custom_provider:provider-aa5659/deepseek-v4.1-flash-1017` 与 `effort=max`。
派工书 `docs\b60-w1-brief.md` 是唯一实现契约，比本文件正文优先。

## §5 棒次

- [x] T1 拆分：`mobile_home.dart` 按职责拆成 ≤ 500 行/文件（壳 + 今日 tab + 记录 tab +
      详情弹层 + 快速记一条），**纯搬家、零行为变化**；既有 key / 文案 / 交互不变。
- [x] T2 搜索框无障碍标签：搜索框带语义标签，widget 断言语义标签非空，
      设备侧 uiautomator 暴露与占位符不同的专属控件名「搜索记录」
      （2026-12-05 控制器裁决：Flutter 走 hint 通道，`content-desc` 判据不可达，见 §6 判据 8）。
- [x] T3 记录页惰性渲染：日期头 + 条目扁平化成模型，`ListView.builder` 只构建可视行；
      widget 断言「注入 N 条 → 实际构建的条目 widget 数 << N」。
- [x] T4 键盘可达性：注入 `viewInsets.bottom` 的用例证明详情弹层的「保存 / 标记 / 删除」
      仍可达；**已满足则只加回归锁**，不满足才修并写明修法。
- [x] T5 测试：新增 `apps\desktop\test\b60_mobile_records_test.dart`，≥ 10 例；
      既有 `b58_mobile_shell_test.dart` 13 例 + `b59_mobile_records_test.dart` 16 例必须保持全绿
      （**不得删改既有断言**；确需改必须写明理由并保证覆盖不减）。
- [x] T6 worker 自验门禁：`flutter analyze` 逐字 `No issues found!`；desktop 全量
      `1485 + 新增例数` 全绿；`packages\` 三包测试数不变（363 / 177 / 94）；
      `git status --porcelain -uall` 只含声明写集内路径；**零 git 写操作**。
- [x] T7 控制器复核 + 设备验收：控制器独立复跑 analyze / 全量 / `reports\task51-gate.ps1`
      （带 `-WithAndroid` 开态）；模拟器上验搜索框标签、键盘可达、长列表滚动到底。
- [x] T8 收口：`docs\handoff-b60-20261205.md`、本文件复选框全打勾、`AGENTS.md` §7 插入 B60 收口行。

## §6 验收判据（硬）

1. `flutter analyze`（desktop）逐字 `No issues found!`，不许用关键词计数代替。
2. desktop 全量测试 = `1485 + 本轮新增例数`，0 fail（实测数字以当轮为准，收口时盘上回读）。
3. `packages\core_data` 363 / `core_db` 177 / `core_domain` 94 三包测试数一字不变。
4. 越界比对：worker 交付路径全部落在 `apps\desktop\lib\src\mobile\**` 或
   `apps\desktop\test\b60_*.dart` 内；`VIOLATIONS=0`、`OUT_OF_SET=0`。
5. 新增/修改的 `.ps1`（如有）纯 ASCII + CRLF + 无 BOM；Dart 源 LF、无 BOM、`print(` 计数 0。
6. 行数判据：`mobile_home.dart` ≤ 400 行；`apps\desktop\lib\src\mobile\**` 下每个文件 ≤ 500 行。
7. 拆分零行为变化：既有 29 例（b58 13 + b59 16）全绿且**断言未被删改**。
8. 设备验收：模拟器上搜索框暴露与占位符不同的专属控件名「搜索记录」（`content-desc` 通道在
   Flutter 上不可达，判据改认 hint 通道的专属名，**改前 dump 必须同一判据判红**）；
   软键盘弹出后保存按钮可达；长列表滚动到底仍能加载出末尾条目。
9. `release\` 顶层 exe 计数保持 1，唯一可分发包不发生替换（R3）。

## §7 风险与已知坑

- **拆分是本批最大回归面**：私有类跨文件必须改成公开类并补 doc 注释（本仓 lint 要求公开成员带注释）。
  拆完必须**逐字对照**移动前的 key 与文案，任何一个 key 变了都会让 b58 / b59 既有 29 例变红。
- **无障碍标签不能靠猜**：Flutter 的 `TextField` 语义标签来源有多个（`labelText` / `hintText` /
  `Semantics(label:)`），**必须用 widget 断言 + 设备 dump 双证**确认真的非空，
  不许凭源码推断（对齐 R5：替代手段不算证据）。
- **惰性渲染判据要有鉴别力**：断言「构建的条目 widget 数远小于 N」时，**改前的写法（一次性构建）
  必须在同一判据下判红**，否则该判据没牙。可用「改前实现 vs 改后实现同一断言」的对照说明。
- **磁盘**：`apps\desktop\build\test_cache` 累计约 47 GB，F 盘余量约 14.5 GB。跑全量前必须先把
  `apps\desktop\build\test_cache\build` 用 `Rename-Item` 改名挪走（同卷改名不耗空间），
  否则 OS Error 183 挂死。按 R4 不得删除归档目录。
- **门禁测试数**：`reports\task51-gate.ps1` 对 desktop 用例数是精确等值比较，复跑必须带
  `-ExpectDesktopTests <当轮实测>`；脚本内建 `$baseline=596` 输出的 `DESKTOP_DELTA` 不是本轮增量。
- **`.ps1` 中文**：内嵌中文会触发 `PS1_ASCII_VIOLATIONS=1`，中文一律 `[char]0x....` 拼。
- **git**：worker 不做任何 git 写操作（commit / push / stash / checkout / tag 一律禁止）。

## §8 收口动作（控制器）

1. 独立复跑 analyze + 桌面/三包全量 + `reports\task51-gate.ps1 -ExpectDesktopTests <N>`。
2. 开态设备验收：装新 APK，逐项操作（搜索框标签 / 键盘可达 / 长列表滚动）+ 落证据。
3. 写 `docs\handoff-b60-20261205.md`（完整全文，含盘上回读数字）。
4. 本文件 T1–T8 全打勾（等长替换 `- [ ] ` → `- [x] `）。
5. `AGENTS.md` §7 插入 B60 收口行（带当轮实测数字）。
6. git 写操作仅当用户当轮明确授权。
