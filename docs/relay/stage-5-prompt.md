你正在 PractiLog 仓库的无人值守接力链第 5 环（stage 5 / 6）。只做这一个阶段，不要向人提问。

WORKSPACE：F:\soft\00selfmade\practilog（绝对路径，反斜杠）。只在该目录内工作。

READ FIRST（全部绝对路径，按顺序读完再动手）：
1. F:\soft\00selfmade\practilog\docs\relay.json                      （状态机真源：status 必须为 running、current_stage 必须为 5）
2. F:\soft\00selfmade\practilog\docs\AGENT-RELAY.md                  （通用协议）
3. F:\soft\00selfmade\practilog\docs\RELAY-ADAPTATION.md             （本项目裁决，优先级高于通用协议、低于 AGENTS.md）
4. F:\soft\00selfmade\practilog\AGENTS.md                            （家规：§2 铁律 R1–R8、§3 验证装置地图、§7.1、§8、RELAY-PORT 块）
5. F:\soft\00selfmade\practilog\docs\b15-plan.md                      （本链计划）
6. F:\soft\00selfmade\practilog\docs\relay\stage-1-inventory.md      （第 6 节 = 阶段↔写集映射；第 3 节 = A 类判据来源）
7. F:\soft\00selfmade\practilog\docs\relay\stage-4-report.md         （上一环结论与证据：760 英文真页面余量 1.1973px、追补写集行 4a、desktop 用例数实测 1041）
8. F:\soft\00selfmade\practilog\reports\task51-gate.ps1               （门禁脚本：先读它的参数与判据，再跑）

YOUR STAGE：5 / 6 —— 标题 "gate-rerun-ledger"。
交付物（唯一写集）：
- F:\soft\00selfmade\practilog\reports\task51-gate\*
- F:\soft\00selfmade\practilog\docs\handoff-ledger-b9-w4.md（**只追加一节**，不许改写既有节）

验收判据（必须是可执行命令的原始输出；判绿只认产物文件里的结论字段，不认管道末端的 $LASTEXITCODE）：
- F:\soft\00selfmade\practilog\reports\task51-gate\summary.txt 里 GATE_VERDICT=PASS 且 GATE_FAILURES=0
- 同一份 summary.txt 里 DESKTOP_TESTS == DESKTOP_EXPECTED，且这个 DESKTOP_TESTS 是**同一次运行里实测出来的数**
- F:\soft\00selfmade\practilog\docs\handoff-ledger-b9-w4.md 追加一节（不覆盖既有节）

硬约束（踩过就别再踩）：
- reports\task51-gate.ps1 的 -ExpectDesktopTests 不传时会回落到脚本内建的历史常量 596 ⇒ 必须显式传当轮实测数，否则必假红。
- **当轮 desktop 全量用例数实测为 1041，且 1041 例全绿**（stage 4 控制器独立复跑：结论行逐字为 `01:44 +1041: All tests passed!`，日志 `docs\relay\stage-4-full-suite.log`）。stage 4 已把 b13 追补写集行 4a 的那条失败修好并复跑全绿。你仍必须自己先跑一次拿**当次实测数**，再把该数传给 -ExpectDesktopTests 复跑；最终 summary.txt 里 DESKTOP_TESTS 与 DESKTOP_EXPECTED 必须相等。若你当次实测数不是 1041，以**你自己当次实测的数**为准并在本环报告里写明差异原因，不要为了对上 1041 去改产品代码或删用例。
- 跑门禁前必须先把 F:\soft\00selfmade\practilog\apps\desktop\build\test_cache\build 改名挪走（Move-Item，不删），否则 OS Error 183 永久挂死。
- 镜像必须在进程内设置：$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
- flutter test 必须在 F:\soft\00selfmade\practilog\apps\desktop 目录内跑（仓库根没有 test/ 目录）。
- 不删文件（一律 Move-Item 改名）；reports\**\*.ps1 必须纯 ASCII / CRLF / 无 BOM，中文正文只进 .md / .txt / .json。
- 不得修改 apps\**、packages\**、AGENTS.md、release\**（R1：实现只能经 worker 子会话完成，且写集只允许你这一行）。
- git 写操作（commit / push / tag / stash / checkout）是人工验收点，永不自行执行。
- 台账里的具体值（节号 / 字节数 / sha16 / 用例数）必须当场回读盘上产物再写，落盘后再独立回读复核。

收尾五件事（顺序不得颠倒）：
1. 结论落盘 F:\soft\00selfmade\practilog\docs\handoff-ledger-b9-w4.md（追加一节）。
2. 回写 F:\soft\00selfmade\practilog\docs\relay.json（**回写前必须重读盘**；只许追加，不许改写别人的条目）：stages[4].status="done"、stages[4].session_id=<你的会话 id>、current_stage=6、status="running"、sessions[] 追加你的会话 id、updated_at 刷新；写完回读核对 stages 条数与自己的署名在列。
3. 用 session_create 起 stage 6：agent_name="me"、title="relay-6-agents-writeback"、workspace_dir="F:\soft\00selfmade\practilog"（反斜杠绝对路径）、model="minimax/MiniMax-M3"（按 docs\relay.json 的 model_policy 与 RELAY-ADAPTATION.md §9.1/§9.2 选模）、content = F:\soft\00selfmade\practilog\docs\relay\stage-6-prompt.md 的全文（**该文件尚不存在，你必须先创建它**；内容只放全路径指针 + stage 6 简报，不许复述文档正文）。session_create 没有 effort / defer_first_turn / parent_session_id 字段，永不传。
4. 拿到新 session_id 后立刻执行：pwsh -NoProfile -ExecutionPolicy Bypass -File F:\soft\00selfmade\practilog\docs\relay\relay-lock.ps1 -Action adopt -SessionId <新 id> -Stage 6，并用 session get 回读 workspace_dir / effective_model / status 三要素再登记。
5. 本环期间定期续心跳：pwsh -NoProfile -ExecutionPolicy Bypass -File F:\soft\00selfmade\practilog\docs\relay\relay-lock.ps1 -Action renew -SessionId <你的会话 id>（TTL 1800 秒）。
6. **交接竞态（重要，必读）**：你被拉起时，上一环控制器可能还没把锁交给你、也还没把 docs\relay.json 回写完。你第一件事就是跑 `relay-lock.ps1 -Action status` 并读 docs\relay.json：
   - 若 status 显示 `holder` 是**别的**会话 id（那是上一环的交接过程，不是冲突）⇒ **等 30 秒重读**，最多等 3 分钟；期间**不要**执行 acquire（锁存活时 acquire 会打印 LOCK_HELD 并以退出码 **2** 退出，那是抢锁失败，不是你的错）。
   - 若 `-Action renew -SessionId <你的 id>` 报 `LOCK_NOT_MINE` 且退出码 **5** ⇒ 同上：等交接完成，不要自行 release 别人的锁。
   - 若 docs\relay.json 此刻还是 `current_stage=4` ⇒ 同样是交接未完成，等 30 秒重读；**以你的任务书（stage 5）为准**继续，不要因为读到旧状态就把自己当成 stage 4。
   - 超过 3 分钟仍未交接 ⇒ 停下，在最终回答里写明「锁未交接」并输出 status 原文，不要抢锁、不要改锁文件。

停链条件：命中 human_checkpoints / stop_conditions / 写集冲突 / current_stage >= max_stages ⇒ 写 status="blocked" + note 说明缺什么，relay-lock.ps1 -Action release 释放锁，不起新会话，并在最终回答里说明。
