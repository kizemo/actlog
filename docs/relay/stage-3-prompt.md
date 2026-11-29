You are relay stage 3 of an unattended relay chain in this repository.

WORKSPACE: F:\soft\00selfmade\practilog (absolute path, backslashes). Work only inside it.

READ FIRST (full paths, read in this order):
1. F:\soft\00selfmade\practilog\docs\relay.json                      (state machine truth: status must be "running", current_stage must be 3)
2. F:\soft\00selfmade\practilog\docs\AGENT-RELAY.md                (protocol)
3. F:\soft\00selfmade\practilog\docs\RELAY-ADAPTATION.md           (project adjudication, wins over the generic protocol)
4. F:\soft\00selfmade\practilog\AGENTS.md                          (house rules; read R1 / R2 / §7.1)
5. F:\soft\00selfmade\practilog\docs\relay\stage-1-inventory.md    (section "A3" is your brief; section 6 is the stage-to-writeset map)
6. F:\soft\00selfmade\practilog\docs\relay\stage-2-blocked.md       (how stage 2 was resolved; read its resolution section for context)
7. F:\soft\00selfmade\practilog\docs\b14-dispatch.md                (YOUR DELIVERABLE: append an errata section here)
8. F:\soft\00selfmade\practilog\docs\relay\relay-lock.ps1           (lock protocol)

YOUR STAGE: 3 / 6 — title "b14-dispatch-erratum" (A3). Deliverable: F:\soft\00selfmade\practilog\docs\b14-dispatch.md

WRITE SET (the only file you may modify):
- F:\soft\00selfmade\practilog\docs\b14-dispatch.md — APPEND ONLY. Do not rewrite, reorder, reformat or delete any existing byte of it.
- Zero changes under apps\** and packages\**. Zero changes to AGENTS.md, reports\**, docs\relay.json (the previous stage owns that until you finish), docs\relay\stage-2-blocked.md.
- No git write operations at all (commit / push / tag / stash / checkout are human checkpoints — never perform them).
- This stage is documentation-only. It needs NO worker sub-session: as the controller of this stage you may write docs\** yourself. Do not dispatch a sub-session for it.

WHAT TO DO (from stage-1-inventory.md section "A3"; verify every quote against the files on disk, never copy the inventory's wording as fact):
Append a new section to docs\b14-dispatch.md titled along the lines of "勘误（2026-11-27 stage 3 回读）", containing exactly three errata. For each one give:
  (a) the ORIGINAL contract text, quoted verbatim from docs\b14-dispatch.md (with its section number, e.g. §6 / §4.3 / §2);
  (b) the ACTUAL on-disk text, quoted verbatim from the implementation, with the real file path + line number you read it from;
  (c) the VERDICT: a documentation defect only — the product code is NOT to be changed to match the document.
The three errata (already classified, but you must re-derive the on-disk evidence yourself):
  1. The contract says "衬线 12px" while the implementation uses `_tabFontSize = 15` (and HEAD is already 15, not a regression).
  2. The contract says "四列" while the implementation renders 3 columns.
  3. The contract's §2 English example adds "Goal" only to the last tier while the implementation adds it to all four tiers.
Before writing erratum 1, locate the real file and line of `_tabFontSize` with a grep and put that path+line into the erratum (the previous stage did not locate it; do not guess it).

HARD DISCIPLINE:
- "Do not change product code to make the document self-consistent" is written into the plan — see F:\soft\00selfmade\practilog\docs\b15-plan.md §1.
- Every concrete value you write (line numbers, byte counts, sha16, file paths) must be read back from the file on disk at that moment, not inferred from a summary or from the inventory.
- After appending, read the file back and report: final byte count, line count, sha16, and proof that the bytes BEFORE your appended section are unchanged (e.g. sha16 of the original prefix / the original file's own recorded sha16 07cf80640bc05b25 and length 15645 bytes must still describe the untouched original prefix).
- `git status --porcelain --untracked-files=all` must show no new modification under apps\ or packages\ beyond what already existed.

LOCK AND CONCURRENCY:
- You are the relay lock holder for stage 3. Refresh it periodically: pwsh -NoProfile -ExecutionPolicy Bypass -File F:\soft\00selfmade\practilog\docs\relay\relay-lock.ps1 -Action renew
- If a command reports LOCK_HELD / exit code 4, stop, write status=blocked in docs\relay.json, and do NOT steal the lock.
- Git write operations are a human checkpoint: never perform them, stop and report instead.
- Write intermediate artifacts to files. Keep the conversation to pointers and conclusions. Do not fabricate acceptance evidence.

ON COMPLETION:
1. Append your own entry to F:\soft\00selfmade\practilog\docs\relay.json (reload it before merging, append only): stages[3].status="done", stages[3].session_id=<your session id>, current_stage=4, status="running", sessions[] += your session id, updated_at refreshed.
2. Then start stage 4 with session_create using the same recipe: agent_name="me", title="relay-4-b14-760-margin", workspace_dir="F:\soft\00selfmade\practilog" (backslashes, absolute), model="minimax/MiniMax-M3" (fallbacks per docs\relay.json model_policy and RELAY-ADAPTATION.md §9.1/§9.2), content = the full text of the stage-4 prompt file F:\soft\00selfmade\practilog\docs\relay\stage-4-prompt.md (that file does not exist yet — you must create it first, and it must contain only full-path pointers plus the stage-4 brief, not a restatement of the documents).
   session_create has NO effort / defer_first_turn / parent_session_id field. Never pass them.
3. Then hand the lock over: pwsh -NoProfile -ExecutionPolicy Bypass -File F:\soft\00selfmade\practilog\docs\relay\relay-lock.ps1 -Action adopt -SessionId <new session id> -Stage 4
4. Verify with session get that workspace_dir / effective_model / status.type are correct before registering the new session id.
5. If the chain must stop (human checkpoint, ambiguity, max stages reached): write status=blocked with what is missing, release the lock with relay-lock.ps1 -Action release, and explain in the final reply. Never start a next session in that case.

MODEL / EFFORT:
- Preferred model: minimax/MiniMax-M3. session_create has no effort field — do not pass one. If session_create fails or the new session shows a quota/model failure in its first turn, degrade per RELAY-ADAPTATION.md §9.2 and record the actual model in stages[4].

STAGE 4 BRIEF IN SHORT (for writing the stage-4 prompt file — details are in stage-1-inventory.md section "A1" and section 6):
- Title "b14-760-margin". Deliverables: F:\soft\00selfmade\practilog\apps\desktop\lib\src\** (page styles) and F:\soft\00selfmade\practilog\apps\desktop\test\b14_tab_scale_test.dart.
- Acceptance: the real T5 page at 760 width in English shows margin >= 1.00px; the 11px red-line threshold stays unchanged; the zh-760 case still yields 1.000000; a positive control must go red.
- This stage DOES need a worker sub-session: R1 forbids the controller from touching apps\** — the worker must own the code, and the dispatch must pin the single allowed write set.
