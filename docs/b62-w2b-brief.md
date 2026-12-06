# B62 W2b 派工书 —— core_data 午夜时间窗测试缺陷修复（test-only）

- 控制器会话：`mvs_3b70feef7fb44c41aeb29d6f6cc3b28e`（root / mavis）。
- 本文件是 W2b 的**唯一实现契约**；与 `docs/b62-plan.md` 正文冲突时以本文件为准。
- 派工基线：HEAD=`53256e938e2363b27e2beb172e31a1f7cd4bd246`（=origin/main）；开工时盘上复核。
- 性质：B62 辅助项（W2 采证时发现的既有测试缺陷）。不在 plan §5 新增复选框；收口由控制器折进 handoff-b62。

## 0. 必读顺序

1. `AGENTS.md` 全文（尤其 §2 铁律 R1–R8、§5 本机工具坑速查）。
2. 本派工书。
3. 靶测试 `packages/core_data/test/b44_habit_backfill_time_test.dart`（重点 133–151 行）。
4. 实现 `packages/core_data/lib/src/repositories.dart` 2248–2292 行（`_backfillHabitPlanItem`）与 2338–2370 行（`incrementCheckinAndBackfill`）——**只读，不得改**。
5. 证据（W2 采证、控制器已复核）：
   - `reports/b62-w2/probe-habit-midnight.log`（00:14:28 红：Expected 15 / Actual 13）
   - `reports/b62-w2/probe-habit-after-15.log`（00:15:01 绿）
   - `reports/b62-w2/test-core_data-rerun.log`（+363 全绿）
6. 先例 runner `reports/b62-w2/run_checks.ps1`（只参考，不改）。

## 1. 缺陷定性（已坐实，无需重新排查）

- 用例「不传 checkinMinute：用本机当前时刻折算当日分钟」（b44 测试 :133–151）。
- :149 `expect(end - start, kHabitBackfillSpanMinutes)` 硬编码时长=15。
- 实现语义（repositories.dart，只读确认）：
  - `resolvedMinute = (checkinMinute ?? 当前当日分钟).clamp(0,1439)`（:2351–2352）。
  - `start = (m - 15).clamp(0,1439)` ⇒ m<15 时 start=0（:2255–2256）。
  - `end = m`；但 m=0 时 end=start=0，实现**有意「补 1 分钟避免零长度」**⇒ planned_end=1（:2257–2259，有显式注释，属有意行为）。
  - 故实际时长 `f(m) = max(1, min(15, m))`：m=0→1；1≤m<15→m；m≥15→15。
- 墙钟 00:00–00:14 ⇒ m<15 ⇒ 时长≠15 ⇒ :149 必红。**既有缺陷，非 B62 引入**；夹 0 与补 1 均为有意实现，错在测试断言。
- :148（`|end-nowMinute|≤1`）与 :150（`start≥0`）本身正确，**一字不动**。

## 2. 目标（test-only）

只把 :149 断言改为「窗口感知期望」，任何墙钟时刻都绿，且不弱化判据。不改实现、不增减用例数（core_data 保持 **363**）。

## 3. 修复契约

- 调用前取 now（测试 :135 已有 `now`，复用），调用后再取 `after = DateTime.now()`；`mBefore = now.hour*60+now.minute`，mAfter 同理。
- 期望时长 `f(m) = max(1, min(kHabitBackfillSpanMinutes, m))`（用常量，不写字面量 15）。
- 断言：`end-start ∈ [f(mBefore), f(mAfter)]`（f 单调不减，正常 mAfter≥mBefore）。
- 跨午夜边界（调用恰好跨过 00:00，mAfter<mBefore）：候选集 `{f(mBefore), f(mAfter)}`，断言 `end-start` 属于该集合。
- 不得在窗口内跳过断言、不得 sleep 等窗口、不得放宽成恒真。
- :148 在 23:59→00:00 跨夜瞬间存在毫秒级竞态（end=1 对 nowMinute=1439），属**已知残留**，不在本轮范围；如遇到只记录进报告，不扩大改动。
- 若执行中发现实现本身与 §1 语义矛盾 ⇒ **停工报告**，不得改实现。

## 4. 写集（唯一声明）

- 永久：`packages/core_data/test/b44_habit_backfill_time_test.dart`（仅 :149 断言及必要的局部变量/注释）。
- 临时：`packages/core_data/test/b62_w2b_midnight_probe_test.dart`（判别探针，见 §5；跑完**必须 Rename-Item 归档**为 `reports/b62-w2b/b62_w2b_probe_test.dart.txt`，不得留在 test/）。
- 证据：`reports/b62-w2b/*`（日志、探针归档、报告）。
- 不得触碰其它任何文件。控制器脏路径（apps/desktop 产品与 b60 测试、b62 两个新测试、docs 四份、handoff-b61）一律不动。

## 5. 判别性证据（R5：必须证明判据能看见坏样本）

当前墙钟已过午夜窗口，无法自然复现红 ⇒ 用**显式 checkinMinute** 模拟（实现 doc :2342–2344 明说测试应显式传入以固定结果；显式路径与默认路径共用同一套 clamp/回填代码）：

- 临时探针测试对 `checkinMinute ∈ {0,1,7,13,14,15,16,720,1439}` 逐一调用 `incrementCheckinAndBackfill`，读回 planned_start/planned_end，打印实际时长，并与旧期望（常量 15）和新期望 f(m) 对比：
  - 必须展示：m=13 时实际=13，旧期望 15 ⇒ **MISMATCH**（坏样本可见）；新期望 13 ⇒ MATCH。
  - m=0 例必须展示实际时长=1（验证补 1 规则），新期望 f(0)=1 ⇒ MATCH。
- 探针日志落 `reports/b62-w2b/probe-window.log`；跑完 Rename-Item 归档探针文件（R4 不删文件）。
- 全量 363 跑必须在探针归档**之后**（探针不得膨胀计数）。

## 6. 验证（证据全部落盘）

- 镜像进程内设置：`PUB_HOSTED_URL=https://pub.flutter-io.cn` / `FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn`。
- core_data 全量：**363 全绿**（日志尾 `+363: All tests passed!`），落 `reports/b62-w2b/test-core_data.log`。
- analyze core_data 逐字 `No issues found!`，落 `reports/b62-w2b/analyze-core_data.log`。
- runner 参考 W2 先例（dart.bat test 或 flutter test；若 flutter test 涉及 `apps/desktop/build/test_cache/build`，先按 AGENTS §5 用 Rename-Item 挪走，不删）。core_data 本身不涉及 desktop 缓存。
- 靶文件保持原行尾（LF）；新增 .ps1（如有）纯 ASCII+CRLF 无 BOM。

## 7. 硬约束

- 零 git 写（不 commit/push/tag/stash/checkout）；不跑官方 task51 门禁；不打任何复选框；不删文件（归档一律 Rename-Item）。
- 门禁白名单**已确认含本靶路径**（`reports/task51-gate.ps1:1015`），无需任何白名单动作。
- 不动 `release/`、不出包、不抬版本、不做站内替换。
- 单 worker，不得再派子会话。

## 8. 交付与回报格式

- `reports/b62-w2b/w2b-report.md`：自包含（背景/定性、改动 diff 摘要、探针判别结论、验证输出尾、证据路径清单、遗留项）。
- 最终回报格式：状态（DONE/BLOCKED）+ 改动行数 + 探针 MISMATCH/MATCH 结论 + 363 绿尾 + analyze 逐字 + 报告路径（字节数/sha16）。
