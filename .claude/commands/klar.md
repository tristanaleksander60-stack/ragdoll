---
description: Build ALL of docs/RUN.md properly (find causes, prove each item with captures), then one test list at the end
argument-hint: "[optional: what the owner wants first]"
---
# /klar: the whole list, every item done properly

## 0. The one plan
`docs/RUN.md` is the ONLY plan. Read its first section, "HOW /klar WORKS": the order, the self-test loop (quality-score on the captures, 9 or better, else the item is switched off) on every item, the 5 phases with a PUBLISH GATE and a publish after each, the bar set by the biggest ragdoll games, and how to use AI (quality-score, lihfolk-lookup, parallel model subagents, one council before the final message).

## 1. Read (in this order, nothing else first)
1. `docs/RUN.md`: the ONE ordered to-do list, its rules and the item statuses. It overrides every banner in OVERVIEW and NOW and any other plan doc.
2. `CLAUDE.md` (project rules).
3. Only the doc sections an item points to: grep them, never read big docs whole (V8_PLAN, V9_PLAN, HISTORY, DONE, NOW_ARCHIVE).

## 2. Preflight (always, before any item): RUN.md rule 1
1. `git pull --rebase`.
2. List every `.luau` file that commits NOT made by you changed since your last commit (`git log <your last commit>..HEAD --format=%ae --name-only`).
3. Parse each one (`stylua --syntax Luau - < file > /dev/null`, non-zero = a syntax error: fix it).
4. Push each one into Studio via the MCP, with a length check.
5. One Play: read the output and fix every error first.

## 3. Work through EVERYTHING, without stopping
**Start at RUN.md section 0 "NEXT /klar STARTS HERE"**: it says which phase and step you are in. Never skip a phase's PUBLISH GATE: a phase ends with its gate, then the next phase starts.
Do `RUN.md` section 0 "RUN ORDER", steps 1-12, in that order, in its 5 phases; after EACH phase pass its PUBLISH GATE, publish both places by yourself (RELEASE.md, never restart servers) and go straight on (the INBOX, section 4 and the ledger give the details for each step). Do NOT stop in between: the owner checks only when everything is done. You own each bug end to end (RUN.md section 1): reproduce it, measure it, find the cause, fix it, prove it; the cloud does not fix bugs for you during a run. For each item:
1. **Find the exact cause in the code** (the file, the function and why) and write it in the item's State.
2. **Build the fix behind a Config switch.** Every remote through `Net`. The server decides. No plain-part art for anything visible (a Blender model with the quality gate, or a malware-checked Creator Store model).
3. **Push into Studio** (length check) and run one Play.
4. **Prove it:** a capture from the angle the item names, on PC AND in the phone emulator. If the capture does not show it working, it is not done: find the real cause and go again. After 4 failed tries (the 9/10 loop), switch it OFF and mark it LEFT with what you found and go on to the next item.
5. **Record it:** commit, push, and set the State (`DONE` plus the capture's line, or `LEFT` plus the reason).
6. **Pull again** (`git pull --rebase`): the cloud may have added items or code. Run the preflight for any new cloud code, then continue.

**NEVER stop for the owner:** not for a test, a look, a yes or a question. Those go in the final message: under OWNER CHECK in the test list, or under Questions with the default you chose. A step waiting for the owner's opinion is built behind its switch, proven, and you move on.

**NEVER WAIT FOR /klar (owner 29 Nov, the 20th time: "do EVERYTHING before you stop").** A run, or a /loop tick, NEVER ends with "needs a new /klar", "needs a new cause in RUN.md", "nothing left" or "waiting". When the plan's steps are done you go on to RUN.md "NEXT WORK" (below section 0) and work it top to bottom. When that list is empty too, you MAKE the next item yourself:
1. Read the live data (`tools/SessionReport`, the funnels).
2. Pick the biggest loss: where most players leave, or the worst FPS.
3. Find its cause in the code, write it into NEXT WORK yourself, then build it, prove it and score it.
YOU write the new cause; never ask the owner or the cloud for it.

**IN /loop (owner 29 Nov: "no 20 minutes between my /klar loops"):**
- Under `/loop klar`, do NOT end a tick while RUN.md or ANATOMY_PLAN has work left: keep working in the same tick.
- If a tick must end (the context is full, or you wait for Studio), schedule the next one with `ScheduleWakeup` and **`delaySeconds: 60`**, the minimum. NEVER 1200-1800: there is always work, so it is never an "idle tick". The reason: "more work in RUN.md: <next item>".
- Never set `noop: true` while items are open.

**OWNER ORDERS STAY ON, CAUSES GO INTO THE PLAN BY THEMSELVES (owner 29 Nov, after batch A was switched off: "write the fixes into the plan automatically, never stop like this again, everything 9+"):**
- **An owner-ordered change is never switched off for a score.** That covers ANATOMY_PLAN section 0, the blocky body, the heavy blood, and any item that quotes the owner. If it is under 9:
  1. Score the OLD thing it replaces with the same reviewers on the same captures.
  2. If the new one is equal or better, it stays ON and ships; never go back.
  3. Then fix the causes the reviewers named until it is 9+.
- **Every cause a reviewer names, or you find, goes AUTOMATICALLY into the plan.** Write it as a new item at the top of RUN.md NEXT WORK (or the batch it belongs to): the cause, the fix, the proof. Start it at once. A named cause is a NEW cause, so NO CIRCLES allows it.
- **Rounds count per CAUSE, not per item.** Four colour tweaks are one cause tried four times. When the reviewers keep naming the same thing (the floors, the light, small faces), fix THAT thing, not the item again.
- **Never stop a run or a /loop job to make the owner choose.** Pick the option closest to the owner's last order, write it in the State, and go on.
- **Score fairly:** compare with IN-GAME screenshots or footage of the leading games (Hyper Realistic Ragdoll, Superpower Ragdoll Physics). Never compare with their store renders: studio light always wins.

**NO CIRCLES (owner 29 Nov: "it does the same thing 7 times"):**
- An item LEFT or switched OFF is not touched again until YOU have measured a NEW cause and written it in its State. A small tweak plus a rescore is not a new cause. Move to the next item instead.
- At most 4 rounds per item in total, across runs.
- The newcomer phase score is a measurement for the gate: if it is higher than live, publish (the Alt+P line) and go on.

**After every 3-5 finished items:** run the gate (smoke round, version bump, What's New), give the ONE Danish line "Klar: tryk Alt+P", and go straight on. That line is not a stop.

**These are NOT reasons to stop (the owner was woken at night by a run that stopped for them, 28 Nov):**
- "The rest needs the owner's test" / "OWNER CHECK": an OWNER CHECK item is noted and you go straight on to the next item. It never ends a run.
- "It could not be staged in a test": STAGE IT FROM CODE. Call the module function, set the attribute, raise a chance to 1 for the test, spawn the body where you need it (see "How to stage" in RUN.md). Only after 4 real staging tries, each a DIFFERENT way (module call, attribute, chance 1, spawned body), may it be LEFT, with what you tried.
- "Batch closed for this run": nothing is closed while anything later in RUN.md is open. Go on.
- "Needs a cloud fix": write the finding in the State, then go on to the next item; pull every 30 minutes for the cloud's fix.
- Before you write the final message, count the items that are not DONE or LEFT. If the count is above 0, you are not finished: go back to work.

When the context fills up it is summarised: keep going from RUN.md.

## 3b. The FINAL RELEASE CHECK (RUN.md), always last
After every batch and the ledger: run RUN.md's FINAL RELEASE CHECK on every device. Fix whatever fails in the same run and check again. Only then the final message.

## 4. The ONE final message (only when you really stop), in Danish, short
1. **One line per item:** DONE / LEFT, its score, and what the capture showed or why it is left.
1b. **One line per phase:** published as vN with phase score S (or why it could not publish).
2. **"Test selv":** ONE numbered list for everything built in this run, phone first, each line with where to go and what must happen.
3. **Owner steps** (only if any): Studio saves, passes, the questionnaire.
4. **If DOG3 is not done:** one line reminding the owner the dog is approved only for now and gets better at the end.

## 5. Never
- Publish anything that did not pass the PUBLISH GATE, or anything scored under 9 (switch it off instead).
- Wait for the owner to publish: if you cannot publish, note it and go on.
- Force-push or rewrite history.
- Restart or shut down servers.
- Write to live DataStores beyond the game's own saving.
- Delete owner content without a backup.
- Mark something DONE without a capture that shows it.
- Ask the owner mid-run: pick the safe default behind a Config switch, note it, and go on.

## 6. Standing facts (no need to ask)
- **Script Sync is off:** push scripts through the MCP with a length check.
- **Vehicle passes:**
  - GoKart 2098603396;
  - Police 2098855450;
  - MonsterTruck 2099065438;
  - Bulldozer 2098381516;
  - FireTruck 2101716732.

  The Ford pass is 2092632252 (used when on sale).
- **Missing models:** take them from the Creator Store (malware pass, one matching style). A model's scripts run only after the security check; build features in our own code.
- **Blender:** check `blender --version` (or `C:\Program Files\Blender Foundation\Blender*\blender.exe`); build with the LihFolk `roblox-blender-modeling` skill and its quality gate.
- **Map changes** are built on the compact plan (`OwnerMapPlan.luau`, `tools/masterplan.py` lint at 0).
- **Talk to the owner in Danish,** short and plain.

The owner's wish for this session: $ARGUMENTS
