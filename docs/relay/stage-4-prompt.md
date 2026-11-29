You are relay stage 4 of an unattended relay chain in this repository.

WORKSPACE: F:\soft\00selfmade\practilog (absolute path, backslashes). Work only inside it.

READ FIRST (full paths, read in this order):
1. F:\soft\00selfmade\practilog\docs\relay.json                      (state machine truth: status must be "running", current_stage must be 4)
2. F:\soft\00selfmade\practilog\docs\AGENT-RELAY.md                (protocol)
3. F:\soft\00selfmade\practilog\docs\RELAY-ADAPTATION.md           (project adjudication, wins over the generic protocol)
4. F:\soft\00selfmade\practilog\AGENTS.md                          (house rules; read R1 / R2 / §7.1 / §8 and the RELAY-PORT block)
5. F:\soft\00selfmade\practilog\docs\relay\stage-1-inventory.md    (section "A1" is your brief; section 6 is the stage-to-writeset map)
6. F:\soft\00selfmade\practilog\docs\relay\stage-2-blocked.md       (§11.5 records the current desktop test baseline: 1041)
7. F:\soft\00selfmade\practilog\docs\b14-dispatch.md                (the contract; its "勘误（2026-11-27 stage 3 回读）" section is binding — do NOT change product code to match the stale numbers there)
8. F:\soft\00selfmade\practilog\docs\relay\relay-lock.ps1           (lock protocol)

YOUR STAGE: 4 / 6 — title "b14-760-margin" (A1). Deliverables: F:\soft\00selfmade\practilog\apps\desktop\lib\src\** (page styles) and F:\soft\00selfmade\practilog\apps\desktop\test\b14_tab_scale_test.dart

WRITE SET (the only files that may change):
- F:\soft\00selfmade\practilog\apps\desktop\lib\src\** — page styles only
- F:\soft\00selfmade\practilog\apps\desktop\test\b14_tab_scale_test.dart
- Zero changes under packages\**, to AGENTS.md, to docs\b14-dispatch.md, to docs\relay\stage-2-blocked.md, to reports\**.
- No git write operations at all (commit / push / tag / stash / checkout are human checkpoints — never perform them).
- R1 (AGENTS.md §2): YOU are this stage's controller and must NOT modify apps\** yourself. Dispatch ONE worker sub-session (agent_name="worker") whose single allowed write set is exactly the two paths above; the worker writes the code, and YOU independently re-run the verification. A worker's self-report is never evidence.

WHAT TO DO (from stage-1-inventory.md section "A1"; verify every quote against the files on disk, never copy the inventory's wording as fact):
- Goal: the real T5 page at 760 width in English must show margin >= 1.00px (display font size >= 12.00px). The previous batch measured 0.747568 / 11.21px => margin 0.21px.
- The red line stays 11px — do not relax it. `_redLineFontPx = 11` (apps\desktop\test\b14_tab_scale_test.dart:69) and `clearsRedLine` (:136) must stay byte-identical.
- The Chinese 760 case must still yield scale 1.000000. Do not push the zh layout past the red line to save the en case.
- The existing assertion `displayFontSize >= 11.0` has NO discriminating power for the margin (0.21px passes it). Add a margin >= 1.0 assertion.
- Positive control is mandatory: temporarily reintroduce the label horizontal padding, the new assertion MUST go red; restore it and it MUST go green again. Without that red/green control, "hardened" is not proven and the stage is not done.
- Land the test change and the product change ATOMICALLY in the same stage. Never leave a red test tree for the next stage.
- Any change to label padding / separators / label text length must re-run b14_tab_scale_test.dart.
- Do NOT "fix" the numbers stage 3 just documented as stale in docs\b14-dispatch.md (section "勘误（2026-11-27 stage 3 回读）"): `_tabFontSize` is 15 (goal_blueprint_matrix.dart:181) and the matrix is three columns 领域 : 目标 : 起止 with ratio 2 : 5 : 4 (columnWidths at :218-223). Editing product code to match the contract's old "12px" / "四列" wording is forbidden — stage 3 ruled those to be documentation defects, and product code wins.

HARD DISCIPLINE:
- "Do not change product code to make the document self-consistent" is written into the plan — see F:\soft\00selfmade\practilog\docs\b15-plan.md §1.
- Every concrete value you write (line numbers, byte counts, sha16, scale ratios) must be read back from the file on disk at that moment, not inferred from a summary.
- After the change, read every touched file back and report: bytes, line count, sha16, the exact 760-en display font size and margin, the zh-760 scale, and the positive-control red/green evidence.
- `git status --porcelain --untracked-files=all` must show no new modification under packages\** and no unrelated file.
- Run tests from inside F:\soft\00selfmade\practilog\apps\desktop (the repo root has no test/ dir). Before a full run, MOVE (never delete) apps\desktop\build\test_cache\build to a renamed build_stale_<ts> folder, otherwise OS Error 183 hangs forever.
- Mirrors must be set in-process: $env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'

LOCK AND CONCURRENCY:
- You are the relay lock holder for stage 4. Refresh it periodically: pwsh -NoProfile -ExecutionPolicy Bypass -File F:\soft\00selfmade\practilog\docs\relay\relay-lock.ps1 -Action renew
- If a command reports LOCK_HELD / exit code 4, stop, write status=blocked in docs\relay.json, and do NOT steal the lock.
- Git write operations are a human checkpoint: never perform them, stop and report instead.
- Write intermediate artifacts to files. Keep the conversation to pointers and conclusions. Do not fabricate acceptance evidence.

ON COMPLETION:
1. Append your own entry to F:\soft\00selfmade\practilog\docs\relay.json (reload it before merging, append only): stages[3].status="done", stages[3].session_id=<your session id>, current_stage=5, status="running", sessions[] += your session id, updated_at refreshed.
2. Then start stage 5 with session_create using the same recipe: agent_name="me", title="relay-5-gate-rerun", workspace_dir="F:\soft\00selfmade\practilog" (backslashes, absolute), model="minimax/MiniMax-M3" (fallbacks per docs\relay.json model_policy and RELAY-ADAPTATION.md §9.1/§9.2), content = the full text of the stage-5 prompt file F:\soft\00selfmade\practilog\docs\relay\stage-5-prompt.md (that file does not exist yet — you must create it first, and it must contain only full-path pointers plus the stage-5 brief, not a restatement of the documents).
   session_create has NO effort / defer_first_turn / parent_session_id field. Never pass them.
3. Then hand the lock over: pwsh -NoProfile -ExecutionPolicy Bypass -File F:\soft\00selfmade\practilog\docs\relay\relay-lock.ps1 -Action adopt -SessionId <new session id> -Stage 5
4. Verify with session get that workspace_dir / effective_model / status.type are correct before registering the new session id.
5. If the chain must stop (human checkpoint, ambiguity, max stages reached): write status=blocked with what is missing, release the lock with relay-lock.ps1 -Action release, and explain in the final reply. Never start a next session in that case.

MODEL / EFFORT:
- Preferred model: minimax/MiniMax-M3. session_create has no effort field — do not pass one. If session_create fails or the new session shows a quota/model failure in its first turn, degrade per RELAY-ADAPTATION.md §9.2 and record the actual model in stages[4].

STAGE 5 BRIEF IN SHORT (for writing the stage-5 prompt file — details are in stage-1-inventory.md section 6):
- Title "gate-rerun-ledger". Deliverables: F:\soft\00selfmade\practilog\reports\task51-gate\* and F:\soft\00selfmade\practilog\docs\handoff-ledger-b9-w4.md.
- Acceptance: GATE_VERDICT=PASS, GATE_FAILURES=0, and DESKTOP_TESTS must equal the count measured IN THAT SAME RUN (never reuse an old number — reports\task51-gate.ps1's default -ExpectDesktopTests falls back to the historical constant 596 and reports a false red). The ledger gets one appended section.
