# HANDOVER PROMPT (29 Nov 14:20): paste everything below the line into the new Claude Code account on the owner's PC

---

You take over the work on my Roblox game **Ragdoll Anatomy** (the Studio file is called "[💥] Ragdoll Havoc", placeId 126037745825106, universe 10774775314).
- **The repository:** `tristanaleksander60-stack/ragdoll`, branch `release`. Clone it or pull it, and work on `release`.
- **Studio:** open with the Roblox Studio MCP connected. Script Sync is OFF: put scripts into Studio through the MCP and check their length.
- **Talk to me in Danish,** short and plain.

## Read first, in this order (nothing else)
1. `CLAUDE.md`: the project rules.
2. `docs/RUN.md`: THE ORDER (the one plan, top to bottom), THE 6 RULES and the INBOX.
3. `.claude/commands/klar.md`: how a run works. I start you with `/loop 1m /klar`.
4. For the item you work on: only its section in `docs/ANATOMY_PLAN.md`, and the leader's in-game screenshots in `art/reference/leader_*.png`. These are the target: our game must look and work 1:1 like them.

Old plans (`docs/RUN_ARCHIVE_29NOV.md`, OVERVIEW, NOW, V8/V9 plans) are history: grep them, never work from them.

## Where it stands (29 Nov 14:20)
**Live 0.80.7 (from Session_v1):**
- phones leaving within 60 s: 43 % -> 29 %;
- first KO: 74 % -> 90 %;
- phone fps p5: 12 -> 24.

**THE ORDER item 1, the STAGE TOOL: DONE.**
- `ServerScriptService/Server/Tests/Stage.luau` and `Client/StageClient`, behind `Config.STAGE_HOOKS`.
- Use it for every test you cannot click (spawn, KO, wound, grab-release, putIn a machine, press a prompt, set the minutes played, open a UI, select a scan, the camera, fire at a body).

**THE ORDER item 2, THE BODY 1:1 LIKE THE LEADER: NOW.**
- Per-point scores (2 blind reviewers): shape 7/7, face 7/7, pose 6/6, blood 3-4.
- **Already decided:**
  - Robloxian 2.0 body under BODY_LEADER, width/depth 0.86, the head 10 % smaller with our Blender oval head (asset 90529597983824) welded over it;
  - colour (255, 246, 238), which passes the pixel check against the reference;
  - the stern resting face;
  - KO_SPREAD (a KO body lies stretched out), the elbows straight.
- **Decision for the blood (do not ask me): 1:1 like the leader.** Turn `BLOOD_LEADER` ON: a few drops a hit, flat splats, small pools. It scored 6/5 against the heavy blood's 3/4. Then fix the 2 causes written in RUN.md.
- **Open bugs:** a floating purple orb seen in the captures (find and fix it). A Play now shows 9 lab dummies on a PC; that is the phone budget by design (Lab.PHONE_DUMMIES). Check that a PC gets its full count.
- **Next for the score:** fix the lowest point each round (now the pose, then the blood).
- **DONE when:** the 4 side-by-side pairs (standing, lying in blood, from above, the face) score 9+ and the phone fps is not lower.

**Then, strictly in this order** (each has a DONE LIST in RUN.md):
1. **SCAN exactly like the leader** (`leader_scan_*.png`):
   - a Scan button; tap a ragdoll; only that one turns to blue glass with a white skeleton (a hurt organ orange);
   - a dark card: a coloured title, a subline, Blood/Heart (a live trace)/Oxygen/Pressure/Pain/Shock, the tabs Injuries / What happened, a 3D skeleton, – × and resize;
   - the card shrinks as you come close and never covers the phone buttons;
   - the bottom hit pill stays OFF on phones (my order, 3 times).
2. **GIFTS like the leader** (`leader_gifts.png`):
   - the whole daily ladder (10 min 5 KOs; 30 min Shotgun trial 5 min + 5 KOs; 1 h an event charge + 10 KOs; 2 h the best paid weapon for 10 min; 3 h 25 KOs);
   - CLAIM / IN N MIN / CLAIMED;
   - weapon trials, and event charges with a badge on Events;
   - a group row only if the game is group-owned;
   - NEVER a reward for likes or favourites.
3. **The HUD and the unlock bar like the leader:**
   - left: Revive, Scan, Shop, Multiplayer, Lab, Tools;
   - right: Drop, Aim, Fall, Fire, View, Run, Jump;
   - bottom: an 8-slot hotbar with < >;
   - top right: "Unlock: X n/m" for 3-6 extra tools, never a machine.
4. **The first 60 seconds on a phone** on the finished body, scan, gifts and HUD.
5. **Blood, feel and anatomy, finished:** smear trails, WRITHE (now with Stage), the third get-up, separate ribs/sternum/vertebrae, organs in the scan.
6. **Every machine, creature and vehicle** with the new body, one full staged cycle each.
7. **Around:** the phone frame scheduler and the lazy module start (the client script time before and after); the switch clean-up (under 250 switches).
8. **Then** take the biggest loss in the live data, write it as the next item, and do it. Never stop.

## The rules that matter most (the full ones are in RUN.md and klar.md)
1. **Only the NOW item** until its DONE LIST is fully ticked. No small side jobs; the only exception is a live error.
2. **Big items:** write their steps into the State first, then do them one by one. Commit and push `release` after each step.
3. **"Could not stage", "not enough measurements" and "needs the owner" are never reasons to stop.** Use or extend Stage.
4. **Scores:** 2 blind reviewers, per point (the lowest counts), next to the leader's in-game screenshots. Measure colours in pixels. Under 9: fix the named cause and score again. The same cause twice: change the approach.
5. **My orders are never switched off:** the leader's body, everything open from the start, scan, gifts, the HUD.
6. **Never stop and never wait for me.**
   - After each finished item: one Play with 0 errors, the smoke round, the version bump, What's New, then the ONE line "Klar: tryk Alt+P (vX)". Go straight on.
   - Under /loop: a wakeup of 60 s at most.

## Never
- Save or publish the place yourself (saving makes it live; I press Alt+P).
- Force-push or rewrite history.
- Restart or shut down servers.
- Write to live DataStores beyond the game's own saving (reading Session_v1 for the numbers is fine).
- Delete my content without a backup.
- Reward likes or favourites.
- Insert a Creator Store model without a malware pass.
- Mark something DONE without its capture or number.

**Start now:** pull `release`, run the preflight in klar.md, and continue THE ORDER item 2.
