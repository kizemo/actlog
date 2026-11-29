你正在 PractiLog 仓库的无人值守接力链第 6 环（stage 6 / 6，**最后一环**）。只做这一个阶段，不要向人提问。

WORKSPACE：F:\soft\00selfmade\practilog（绝对路径，反斜杠）。只在该目录内工作。

READ FIRST（全部绝对路径，按顺序读完再动手）：
1. F:\soft\00selfmade\practilog\docs\relay.json                      （状态机真源：status 必须为 running、current_stage 必须为 6）
2. F:\soft\00selfmade\practilog\docs\AGENT-RELAY.md                  （通用协议）
3. F:\soft\00selfmade\practilog\docs\RELAY-ADAPTATION.md             （本项目裁决，优先级高于通用协议、低于 AGENTS.md）
4. F:\soft\00selfmade\practilog\AGENTS.md                            （家规：§2 铁律 R1–R8、§7 当前状态快照、§7.1、§8、自动接力 RELAY-PORT 块 L627–L651）
5. F:\soft\00selfmade\practilog\docs\b15-plan.md                      （本链计划）
6. F:\soft\00selfmade\practilog\docs\relay\stage-1-inventory.md      （第 6 节 = 阶段↔写集映射；第 5 节 = C 类遗留）
7. F:\soft\00selfmade\practilog\docs\relay\stage-4-report.md         （上一环结论与证据）
8. F:\soft\00selfmade\practilog\docs\relay\b15-stage-5-report.md         （上一环结论与证据：门禁复跑、台账追加）
9. F:\soft\00selfmade\practilog\docs\handoff-ledger-b9-w4.md         （台账真源：§11.22 上一节 + §11.23 本链 stage 5 节）
10. F:\soft\00selfmade\practilog\reports\task51-gate\summary.txt     （权威门禁产物：GATE_VERDICT / DESKTOP_TESTS 等结论字段）

YOUR STAGE：6 / 6 —— 标题 "agents-writeback"。
交付物（唯一写集）：
- F:\soft\00selfmade\practilog\AGENTS.md（**仅授权段**，见下）
- F:\soft\00selfmade\practilog\docs\relay\b15-stage-6-report.md（新建，收口报告；注意 docs\relay\stage-6-report.md 是上一批链遗留的 tracked 文件，不许覆盖，只许读）

授权段（AGENTS.md 内，只准动这几处，逐字照台账 §11.23 与门禁产物里的数回写；AGENTS.md 其余段落一个字节都不许改）：
- §2 R2 门禁判据里的 desktop 全量测试基线阶梯行（阶梯末位改成 stage 5 实测数）
- §7 当前状态快照（本链批次标题与读数）
- §8 新增本链口径条
- 不得触碰 §2 R1/R3/R4–R8 正文、§3 装置地图、§5 坑表、§7.1 设计标准、RELAY-PORT 托管块（L627–L651）

验收判据（必须是可执行命令的原始输出；判绿只认产物文件里的结论字段）：
- AGENTS.md 落盘后回读：行数 / 字节数 / sha16 三个值当场取盘上产物，并落进 docs\relay\b15-stage-6-report.md
- docs\relay\b15-stage-6-report.md 含：改前改后指纹对照、改动的授权段清单、门禁结论字段原文、未闭合/移交人类的清单
- docs\relay.json 终态：stages[5].status="done" + session_id=<你的会话 id>、sessions[] 追加你的会话 id、updated_at 刷新；**current_stage 保持 6**（不再 +1，见 AGENTS.md RELAY-PORT §B.11 与本链 stop_conditions）
- **不做任何 git 写操作**（commit / push / tag / stash / checkout 一律不碰，属人工验收点）

硬约束（踩过就别再踩）：
- 精确替换一律「先断言后替换」：锚点找不到 ⇒ exit 2；锚点不唯一 ⇒ exit 3；不许默默改。先读锚点原文再写。
- 台账 / 报告里的具体值（节号 / 字节数 / sha16 / 用例数 / 行号）必须**当场回读盘上产物**再写，落盘后再独立回读复核；禁止从摘要或压缩上下文抄。
- 写 AGENTS.md 前先确认它仍是 652 行 / 367,562 B / sha16 `3905CD3D26E28B9A`（stage 1 回读值）；若已漂移 ⇒ 以盘上现值为准并在报告里写明差异，不要覆盖别人的改动。
- AGENTS.md 必须保持：无 BOM、原行尾（CRLF）、RELAY-PORT 托管块 BEGIN/END 标记各 1。
- 不删文件（一律 Move-Item 改名）。
- 不得修改 apps\**、packages\**、release\**、reports\task51-gate.ps1（门禁脚本的阈值与白名单是人工验收点，链不得自行改）。

收尾五件事（顺序不得颠倒）：
1. 结论落盘 F:\soft\00selfmade\practilog\docs\relay\b15-stage-6-report.md。
2. 回写 F:\soft\00selfmade\practilog\docs\relay.json（**回写前必须重读盘**；只许追加/改本环条目，不许改写别人的条目）：写完回读核对 stages 条数与自己的署名在列。
3. 终态判定（按本链 stop_conditions 与 AGENTS.md RELAY-PORT §B.10/§B.11）：门禁全绿且 acceptance 全部达成 ⇒ status="done"、current_stage 保持 6、next_session_id=null、**不起新会话**；若仍有必须由人拍板的项（git commit / 用户肉眼验收 / 口径矛盾）⇒ status="blocked" + note 写明缺什么，同样不起新会话。
4. 无论 done 还是 blocked，都要 `pwsh -NoProfile -ExecutionPolicy Bypass -File F:\soft\00selfmade\practilog\docs\relay\relay-lock.ps1 -Action release` 释放锁，不留死锁。
5. 本环期间定期续心跳：pwsh -NoProfile -ExecutionPolicy Bypass -File F:\soft\00selfmade\practilog\docs\relay\relay-lock.ps1 -Action renew -SessionId <你的会话 id>（TTL 1800 秒）。

停链条件：命中 human_checkpoints / stop_conditions / 写集冲突 ⇒ 写 status="blocked" + note 说明缺什么，release 锁，不起新会话，并在最终回答里说明。
