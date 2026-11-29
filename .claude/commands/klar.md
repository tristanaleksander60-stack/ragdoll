---
description: Work docs/RUN.md THE ORDER top to bottom, the NOW item until its DONE LIST is ticked, never stop
argument-hint: "[optional: what the owner wants first]"
---
# /klar (rewritten 29 Nov 13:00; the old file is docs/KLAR_ARCHIVE_29NOV.md)

## 0. THE WAY WE WORK (owner, 29 Nov 2026; wins over every Play, capture, gate and reviewer line below)
Read it in `docs/RUN.md` ("THE WAY WE WORK"). Short: the owner tests; Claude never starts Play; build the whole item, check it without Play (compile in Edit, grep the names, read the diff against the references), push into Studio, commit, and give ONE Danish test list (what to press, what he should see). His screenshots are the captures.

## 1. Read (nothing else first)
1. `docs/RUN.md`: THE ORDER, THE RULES and the INBOX. It is the only plan.
2. `CLAUDE.md`.
3. For the NOW item, only its section in `docs/ANATOMY_PLAN.md` and the reference pictures it names in `art/reference/`.

## 2. Preflight (every start)
1. `git pull --rebase`.
2. Parse every `.luau` file changed by commits that are not yours since your last commit (`stylua --syntax Luau - < file`).
3. Push them into Studio via the MCP with a length check.
4. No Play (THE WAY WE WORK): compile the changed modules in Edit instead.

## 3. THE 6 RULES (they win over everything else in every file)
1. **Only the NOW item** (the first in THE ORDER not DONE). Never start the next item, or a small side job, before the NOW item's DONE LIST is fully ticked. The only exception is a live script error or crash: fix it, then go back.
2. **Big items are split first:** write the steps into the item's State, then do them one by one, committing after each.
3. **Never stop for these:** "could not stage", "not enough measurements", "needs the owner".
   - Use or extend `Tests/Stage.luau` and take the measurement.
   - BLOCKED only when Roblox or Studio itself makes it impossible: name the exact API or limit, give one Danish line, and still do every other line of the DONE LIST.
4. **Scores:** 2 blind reviewers (`quality-score`), next to the leader's in-game screenshots in `art/reference/`.
   - Under 9: fix the named causes and score again, with no round limit while the causes are new.
   - The same cause twice: change the approach.
5. **Owner orders are never switched off.** Keep them ON and make them 9+.
6. **Never stop, never wait:**
   - after each item: the gate (one Play with 0 errors, the smoke round, the version bump, What's New) and ONE line "Klar: tryk Alt+P (vX)", then go straight on;
   - under /loop: if a tick must end, ScheduleWakeup 60 s, never more;
   - stop only if Studio cannot be reached 3 times, or the owner says stop;
   - when THE ORDER is done: item 10 (make the next item from the live data).

## 4. Each item, step by step
1. Write the steps and the DONE LIST into its State (RUN.md).
2. **Each step:**
   - find the cause or the code (file, function);
   - build it behind its Config switch;
   - push it into Studio;
   - Play;
   - capture it on PC and on the A06 phone emulator;
   - commit and push.
3. When every step is in: tick every line of the DONE LIST with its capture or number. Then the scores (rule 4). Then the gate and the Alt+P line.
4. Every cause a reviewer or you find goes into the item's State as a new step, at once.

## 5. Never
- Publish yourself or save the place (save_place makes it live: the owner presses Alt+P).
- Force-push or rewrite history.
- Restart or shut down servers.
- Write to live DataStores beyond the game's own saving.
- Delete owner content without a backup.
- Reward likes or favourites.
- Mark something DONE without its capture or number.

## 6. Standing facts (no need to ask)
- **Script Sync is off:** push scripts through the MCP with a length check.
- **Vehicle passes:** GoKart 2098603396, Police 2098855450, MonsterTruck 2099065438, Bulldozer 2098381516, FireTruck 2101716732. Ford 2092632252 (when on sale).
- **Missing models:** from the Creator Store (malware pass, matching style). Build features in our own code.
- **Blender:** `blender --version` (or `C:\Program Files\Blender Foundation\Blender*\blender.exe`), with the LihFolk `roblox-blender-modeling` skill and its gate.
- **Map changes:** on the compact plan (`OwnerMapPlan.luau`, `tools/masterplan.py` lint at 0).
- **Talk to the owner in Danish,** short and plain.

The owner's wish for this session: $ARGUMENTS
