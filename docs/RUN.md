# RUN.md: the ONE plan (rewritten 28 Nov evening after the owner's review of how we work)
The old plan (1,183 lines, every proof and history) is `docs/RUN_ARCHIVE_28NOV.md`: grep it for an item's details. This file holds only what is open, and how we work.

## 1. WHAT WENT WRONG (the review the owner asked for) and the rule that replaces it
1. **Two engineers on one bug.** The cloud session (no Studio) guessed causes and pushed fixes blind; the PC proved them hours later; several were wrong or broke other things (V7_SAME_FRAME hid the holes; the near cap's shoo threw bodies into the map rim; LEG_ONE_WRITER left server bodies without a walk). **New rule: the PC owns every bug end to end** (it has Studio): reproduce, measure, find the cause, fix, prove. The cloud does NOT push game code while a /klar run is going, unless an item below is marked `CLOUD` (offline work the PC asked for). The cloud's job: write the owner's new reports into the INBOX (section 3) with his words and what his screenshot shows, plus code pointers marked HYPOTHESIS; review a diff when asked.
2. **Patches on patches.** 465 Config switches are on; a standing ragdoll is pushed by 6+ writers (balance, lift, drive, poses, stand hold, turn-to-player, guards) and every report added one more. That is why the same bugs come back. **New rule:** before adding a switch, find the system that already does it and change THAT; a new switch must name the switch or code it replaces, and the replaced path is deleted once the new one is proven (section 4.3).
3. **The real fix for the body was never built.** Stiff, gliding, no walk, leaning, swaying, legs bugging, lag: all symptoms of a body that balances on forces all the time (RAGDOLL_V7.md section 1). The best ragdoll games ANIMATE the body until it is hit. **New rule: V7-2 is priority 1** (section 2). No more patches on the balancing walk.
   - **State (PC 28 Nov evening): PART (the V7 paths DONE).** Deleted with RAGDOLL_V7 off for good: in SmoothBody `V7`, `v7Attach`/`v7Detach`, `V7_WELD`/`weldLocal`, V7_IDLE (the skip and the re-weld scan), V7_SAME_FRAME, every `v7weld`/`meshWeld`/`ballWeld`/`v7Dirty` (57163 -> 51301 bytes); in ActiveRagdoll the RAGDOLL_V7_ANIMATED block (168862 -> 167628); the Config lines V7_WELD, RAGDOLL_V7_ANIMATED, RAGDOLL_V7 (167690 -> 166790). Studio equals the disk by length. One clean Play in the phone emulator: 0 errors, 7 bodies drawn with the mesh on the pelvis (at most 0.5 studs), a hole on the shot arm, 60 fps (worst frame 27 ms). LEFT for later: the off probes and "10 more proven switches' off paths".
4. **DONE without the owner's case.** Proofs were traces, one angle, a standing body. **Rule:** DONE = a before/after capture of the OWNER'S situation (his screenshot's place, angle and action), on PC and phone, plus a quality-score of 9+ ("HOW /klar WORKS" below).
5. **Stopping and long plans.** Runs ended on "needs the owner" and the PC read a 1,000-line plan. **Rule:** never stop until every open item is DONE or LEFT (klar.md); this file stays short: done items move to the archive.

## 0. RUN ORDER (written 28 Nov late for the next /klar; do EXACTLY these steps, in this order, and do not stop until step 12 is done)

### NEXT /klar STARTS HERE (cloud, 29 Nov; overview for the owner; read this before the steps)
**Where we are:**
- Phase A: published by the owner as 0.80.1, with steps 2-4 inside it.
- Steps 1, 1a, 1b and 3: done.
- Steps 2 and 4: PART.
- Step 5: started. CPR and getting up were LEFT after only 2 tries; the rule is now 4 tries, each a different way.
- The newcomer score was **5.8**; the bar is 9. Phase B has NOT had its own gate yet.

**Do these in exactly this order:**

**Phase B, to 0.80.2 (the newcomer, 5.8 -> 9+):**
1. **The guide line for new players (the score's lowest point, T4 guidance).** The owner's 23 Nov order "no mission line on the screen" was about clutter for everyone. Answer (cloud, best for players and the owner's "first minutes" goal):
   - For a NEW player only, show one small guide line at the top centre during the first 3 minutes or until 3 KOs, whichever comes first.
   - Never over a button; gone after that, for good.
   - Behind `FTUE_LINE_NEW`. The order stays for everyone else.
2. **The first shot into first person (FP_DURING_GUIDE), staged from CODE, not with MCP clicks:**
   - call the same function the SHOOT button calls (or fire the client's shot path with a test body in front), with the fresh profile and `DevTouch`;
   - capture the camera at 0.5 studs, then the eye button out.
3. **FRIEND_INVITE_MP ON** (the dislikes' confirmed cause B1). The old invite never worked (a server of 1), and the new path falls back to "Could not get there" on a failed teleport, so ON cannot be worse than now. Add it to the Test selv list with 2 accounts.
4. **Step 2's rest:** the phone numbers on the A06 profile after the trims; the target is 30+ fps and no hitch over 100 ms.
5. **Step 4's rest:** the WEAPONS wiggle and the hospital monitor in the phone emulator (captures).
5b. **THE MAP LOADS ONLY A QUARTER** (owner 29 Nov, a good PC): the INBOX entry "MAP STREAMING". This goes before the gate: it is the first thing a new player sees.
6. **The phase B PUBLISH GATE:** the newcomer score again (2 blind reviewers, the mean) must be 9+, or the next lowest point gets fixed (up to 4 rounds). Then publish 0.80.2. The PC cannot save or publish by itself (save_place is refused), so write ONE Danish line in the chat: "Fase B klar: tryk Alt+P (Publish) i Studio". Do NOT wait; go on.

**Phase C, to 0.80.3 (realism, step 5):**
1. **CPR, tries 3 and 4.** The cause is measured: the kneel slides the pelvis 2.6 studs back because the lift keeps its old X/Z. While the mood is CPR, set the lift's target X/Z to the kneel spot (or anchor the pelvis there). Capture from the side: the hands on the chest, the compressions you can see.
2. **Getting up:** stage a real knock-down from code (the ragdoll button's function, or 3 hard hits through `VitalsService.wound`), then capture the get-up from the side.
3. **The run:** a side capture.
4. **Bandage, plaster and holes on the phone:** captures.
5. **Plasters that poke through** (owner 29 Nov): the INBOX entry "PLASTER POKES THROUGH".
6. **The torso is chalk too** (owner 29 Nov): the INBOX entry "TORSO CHALK": the ribs, sternum, spine, collarbones, shoulder blades and pelvis break shot by shot like the limbs.
7. quality-score on every capture, 9+ each (else its switch OFF). Then the gate, and 0.80.3.

**Phase D, to 0.80.4:** steps 6 (the 5 death effects), 7 (BOX_PICK_REWARD and the unproven items), 8 (the open items 1.8, 2.3, 2.6, 2.7, 2.5, 1.12, 1.7) and 9 (the ledger), then the gate.

**Phase E, to 0.81.0:** steps 10 (smoke), 11 (council) and 12 (the final release check), then the gate and the ONE final message.

Update this block's "Where we are" at every gate.

Steps 1-11 each end with: commit, push, the State line in this file (DONE + capture + quality-score, or LEFT + the exact reason after 4 real tries, each a different way, and its switch OFF). Already DONE this day and NOT to be redone: animations back (`RAGDOLL_V7 = false`), the flying KO (LIMP_REASSEMBLE), STAND_STIFF, LIFT_LEASH, X-ray meshes/crack/shatter/glass, COUNTDOWN_SEEN, WEAPONS_KO_COUNT, HOSPITAL_RIGHT2, the wheelchair, the bike/speedometers, DROWN_CARTOON, the 3 badges, the HUD labels.
1. **Preflight** (klar.md section 2).
1a. **PHONE DETECTION (owner 29 Nov, the hit card 3rd time):** the INBOX entry "HIT CARD ON PHONES": prove PHONE_HIT_CARD_TOUCH, measure, then `Shared/Device` for all 36 tests (phase A).
   - **State (PC 28 Nov evening): DONE for the hit card, the 36-place rewrite LEFT by measurement.** `PHONE_HIT_CARD_TOUCH` pushed (Config 167593, HitInfo 18804, equal to the disk) and proven in the phone emulator, which reports touch AND keyboard AND mouse (the Android case): 5 shots on a body, the card never showed (capture `hitcard_phone_off`); PC without touch keeps the old path. Measured first (step 2 of the entry): in the 320-visit sample only 1 of 226 touch visits reported a keyboard, and 0 of them had a phone-sized screen, so the 36 old tests treat almost no live phone as a PC. A `Shared/Device` rewrite of 32 files is not worth its risk now (no patch stacking); the hit card rule covers the case that was seen.
1b. **DISLIKES (owner 29 Nov, FIRST after the preflight):** the INBOX entry "DISLIKES RISING": measure (A), check every suspect (B), fix the causes found in this run, the table in the State (C). What it finds can move items up in steps 2-11.
2. **Phone performance (the owner's number 1 killer):** phone emulator, the lab with its 9 bodies, 2 minutes: FPS, frame time, client script time. Since `RAGDOLL_V7 = false` the client CPU rose ~7 -> 11 ms on PC. Target 30+ FPS steady on a phone, no hitch over 100 ms. If below: drive() every frame only for bodies near AND on screen (the rest at FAR_RATE, LAGFREE_SKIN), finger poses only within 15 studs, fewer v6 bodies on phones. Before/after numbers in the State.
   - **State (PC 28 Nov, 10): PART, measured in the device simulator (Samsung Galaxy A06, 705x338, landscape; set with StudioDeviceSimulatorService before Play), the lab's 9 bodies, 60 s, on the PC's CPU.** Before: 59 fps, p95 24.0 ms, p99 31.4, worst 70, 0 hitches over 100 ms, RenderCPU 7.5 ms. `PHONE_SKIN_TRIM` (SmoothBody): a phone (or a small touch screen) draws bodies every frame only within 28 studs (was 45) and in front, fingers only within 15. After: 60 fps, p95 22.3, p99 30.8, worst 81, 0 over 100 ms, RenderCPU 7.1. The simulator runs on the PC's CPU, so a real phone's FPS is still an OWNER CHECK. (PC view for reference: 18 bodies, 59 fps, p95 27, RenderCPU 8.4.)
3. **Clean-up of dead code (no behaviour change):** delete the V7 paths now that V7 stays off (`V7_WELD`/V7_IDLE, `V7_SAME_FRAME`, `v7Attach`/`v7Detach`, the `RAGDOLL_V7_ANIMATED` slice, `GyroRide`/`CALM`/`SWAY` probes that are off) and 10 more old switches that are ON and proven (their OFF paths). One Play clean after.
4. **The new player's first 3 minutes on a phone** (fresh profile via a Studio-only DataStore key, phone emulator, landscape): the guide, the first shot into first person (FP_DURING_GUIDE) and the eye out, the Next pill (NEXT_TOTALS), WEAPONS wiggle after the first unlock, the gift clock (COUNTDOWN_SEEN), the hospital monitor (HOSPITAL_RIGHT2) clear of every button. Captures of each.
   - **State (PC 28 Nov evening): PART.** Fresh profile (StudioFresh) + `DevTouch` (the emulator as a real phone: the touch layout with SHOOT, the quiet HUD): `NEXT_TOTALS` right ("Next: Launch 0 / 3 KOs" at 0 KOs, "Revolver 4 / 5 KOs" after 4; capture `ftue_before_shot`); the gift clock counts on the gift (0:39 -> 0:19); the guide runs (FirstVisitGoal "Knock a ragdoll over! -> follow the glow", then "Open WEAPONS for more") but its line is never on screen: the `Unseen` frame hides it on the owner's 23 Nov order "no mission line on the screen" (a Question for the owner; the blind FTUE score 5.8 names it as the lowest point). Not staged, 2 tries: the first shot into first person (`FP_DURING_GUIDE`): the MCP's mouse input reached neither the SHOOT button nor the world in the emulator (0 holes), so it stays OWNER CHECK on a real phone; WEAPONS wiggle was proven by measurement earlier today (PC HUD); the monitor clear of the buttons was proven earlier (`HOSPITAL_RIGHT2`).
5. **Realism pass, 10/10 bar (the owner: "everything must be super realistic, we cut gore"):** side and front captures at 3 m, PC and phone: walk and run (feet planted, no glide), standing still (0 sway), CPR (kneel, stacked hands, compressions, breaths), getting up after a fall, a bandage round a forearm and a shin, a plaster on the skin, holes on arm/leg/chest/head, the X-ray bones of an arm, a leg, the ribs and the skull from the first crack to the snap. quality-score each; fix what scores under 9.
   - **State (PC 28 Nov evening): STARTED.** Walk: a side capture of a walking lab body on the plaza (`real_walk_a`): mid-stride, one foot back on its toes, upright with a small forward lean, the newspaper in both hands on the drawn body. A 6 s check of every walker: 4 walked the whole time, 0 stuck (one earlier "Walking" body at speed 0 by a rail was a pause, not stuck). Still to do with captures and a quality-score each: run, standing still, CPR, getting up, bandage, plaster, holes, X-ray from the first crack to the snap. Note: the second screen capture hung the MCP for 120 s (stopped); one capture per call works.
   - CPR (PC 28 Nov evening): staged by killing 4 lab bodies (CPR comes at random: JOIN_CHANCE 0.85 x CPR_CHANCE 0.5); one helper went to CPR (moods seen: CPR, Check, Gasp). The side capture `real_cpr_side` was too close to read: the helper kneels with both arms reaching forward, but whether the hands are ON the chest cannot be told from it; the CPR then failed (an angry line and a grave, `real_cpr_wide`). NOT proven; next: a capture from 3 m side-on while the mood is CPR, and the drawn hands' distance to the victim's chest.
   - **CPR cause found and fixed (PART), `CPR_REACH` (Mourning):** measured over 7 samples the helper did CPR with its pelvis 5.0 studs from the victim's chest and its hands 3.6 studs off it (flat). The cause: in the "Walk" phase it counted as there at 3.2 studs from its kneel spot, and the CPR mood stops the walk, so it knelt short. Now it walks on to within 0.9 studs (or starts after 2.5 s within 3.2 studs if blocked). After: the helper reached 0.3-0.4 studs from its kneel spot (which is 1.6 studs from the chest) before the CPR mood started (log t6.0 gap 0.9 -> t7.0 CPROne gap 0.3). Not yet: a clean hands-on-chest number and a side capture (the game's camera takes the view back from a Scriptable camera; the next try sets the camera every frame). **Try 1 did NOT fix it:** measured again with CPR_REACH on (6 samples, aim = the victim's chest exactly): pelvis 5.0 studs from the chest, hands 3.7 flat and 0.9-1.9 up. So the kneel spot itself is far: HYPOTHESIS for try 2: in the "Act" phase `kneel = freeKneel(...) or pelvis.Position`; when no side is free there, Home becomes where the helper stands (3-5 studs off), which matches the earlier log (0.3 from Home yet 5 from the chest). Try 2: read Home, HomeLook and the pelvis together during CPR; if Home is the fallback, keep the Walk phase's free spot instead. **Try 2 (LEFT, CPR_REACH removed again):** read during one CPR together: in the Walk phase the helper's Home is 1.6 studs from the chest (as built) and it gets to 0.9 studs from Home (pelvis 2.4 from the chest), never closer, so CPR_REACH only added a 2.5 s wait; during CPRSlam the pelvis sits 3.2-3.4 studs from Home. So the cause is not the kneel spot: when the body kneels (ActiveRagdoll MOOD_LEGS: the lift only drops in height, its X/Z stays) the pelvis slides about 2.6 studs BACK from where it stood, so the hands end 3.7 studs short of the chest. Fix for a later run: move the lift's X/Z towards the patient by that slide as the kneel weight grows (or put the kneel spot 2.6 studs closer), then measure hands-to-chest under 1 stud and capture side-on. CPR_REACH deleted (no stacking of an unproven patch).
   - Getting up (PC 28 Nov evening): NOT staged in 2 tries: one shotgun shot to the shin made the body Stumble and stand again in 1.7 s (Stumble -> Recovering -> Standing, upright 0.98-1.00, which reads well); three to the chest killed it; a 45-stud/s push on the pelvis from the simulating client did not tip it (lift and balance held it). Next: knock one over with a real weapon from the tool bar (the bat) in Play, or call Knockables.knockForTest from a server Test script.
   - Already captured earlier today and not redone: X-ray from the first crack to the snap (XRAY_SHATTER, XRAY_CRACK_FX, XRAY_MESH_BONES, glass pieces 0.27 studs from the limb), bandage wraps on the drawn body (wrap_v7_off), holes on the drawn limb (0.53 studs on the upper arm this run), walk (real_walk_a), standing still (STAND_STIFF: 0 sway). Not done: run, the quality-score of each.
   - CPR try 3 (PC 28 Nov late): built `CPR_KNEEL_FWD` (ActiveRagdoll MOOD_LEGS: while a CPR mood kneels, the lift's X/Z moves from where it started to kneel towards the chest (HomeLook) by up to 2.6 studs, and back as it stands). Pushed (ActiveRagdoll 168949). NOT proven: in 3 staging rounds (8 kills) no CPR came (the bodies were revived and the helpers bandaged: WrapLow/WrapHigh, Cheer, PatientStill), so the switch is OFF until a CPR is measured with it (hands-to-chest under 1 stud) and captured. Staging try 5 (PC 28 Nov late): two idle lab bodies put 5 studs from a victim, the victim shot dead: the server took one as a helper at once (CommandedBy -2, the victim BeingHelped true), but the victim was Alive again within 45 s and no CPR mood ever came. NEW FINDING: something wakes a dead body although it is BeingHelped (Mourning's comment says it should not wake meanwhile), which would also explain why players almost never see CPR. Next: find the wake path that ignores BeingHelped (the auto-wake / DEATH_HEAL timer), then prove CPR_KNEEL_FWD. Staging try 4 (from code): a runtime Script set the live Mourning module's JOIN_CHANCE and CPR_CHANCE to 1 (printed "[TEMP] CPR staged 1"), then a lab body was shot dead, and once more with the body attribute `MournTest = true`: no helper came either time (BeingHelped stayed nil; the nearby bodies were busy boxing or cheering, and the victim was up again after ~20 s). LEFT for this run; next: put two idle bodies next to the victim first (PivotTo), then MournTest.
6. **Death effects for Robux (ANSWERS 3):** build the 5 (fireworks, confetti, ghost, gold sparkle, cartoon blast), kid-safe, a preview in the shop, hidden while the id is 0; names, descriptions, 512x512 icons and prices (49, 49, 79, 99, 99) ready for the final message.
   - **State (PC 28 Nov late): BUILT, PART proven, behind `DEATH_FX`.**
     - Shop.OFFERS: KO Fireworks 49, KO Confetti 49, KO Ghost 79, KO Gold Sparkle 99, KO Cartoon POW 99 (kind pass, id 0, `deathFx = true`, kid-safe names and lines). Hidden live while the id is 0; ShopArt gives them a card only once their picture is uploaded (T164 skips not-yet-sold ones).
     - Server: ProgressService.credit fires Progress "DeathFx" { kind, at } to every client when the KO'ing player owns one (the dearest first, OfferService.owns). Proven: a runtime Script granted DeathBlast in Studio, one KO by HitRequest -> the client got "DeathFx: DeathBlast at (1094.8, 6.6, -141.2)".
     - Client `DeathFx` (new): fireworks (3 bursts, 5 colours), confetti (5 colours), ghost (smoke + a ghost emoji rising), gold sparkle (+ a sparkle emoji), cartoon POW (puff + "POW!"). Captures `deathfx_v2` (multicolour fireworks in the sky, a confetti pile, the POW puff) and `deathfx_v4` (POW puff, ghost smoke, gold sparkle). The billboard text (POW!, the emojis) exists on screen by data (a BillboardGui 247x123 px over the point) but did not show in the MCP screen captures; OWNER CHECK by eye.
     - Shop PREVIEW button in the ShopV9 detail for a deathFx item (plays it 8 studs in front of you); shows once the card shows.
     - Still to do for the owner: make the 5 passes on the Creator Hub (names and prices above), send the ids, and upload the 5 icons (512 px) as shop pictures. Icons drawn: `art/passes/DeathFireworks.png`, `DeathConfetti.png`, `DeathGhost.png`, `DeathGold.png`, `DeathBlast.png` (512 px, the badges' flat round style: BOOM!, PARTY!, BOO!, GOLD!, POW! KO!), for the Creator Hub pass pages and the shop pictures. Not quality-scored yet.
7. **Unproven built items:** BOX_PICK_REWARD (stage a pick through the real remote), any INBOX entry still marked built-not-proven.
   - **BOX_PICK_REWARD: DONE (PC 28 Nov late), through the real path.** BOXING_V2: a lab body put on the RingCanvas started a fight; the client held the real "PickWinner" ProximityPrompt (InputHoldBegin/End). Fight 1, picked BLUE, RED won: "RED won. Better luck next fight!", bolts unchanged (18700). Fight 2, picked RED, RED won: "You picked the winner! +10 BOLTS", bolts 18700 -> 18720 (+10 from the pick; the other +10 came from the same fight, not the pick).
8. **OPEN ITEMS (section 4) in their order:** 1.8 the T-rex and the bear take the body in the mouth; 2.3 bones break by weapon and number of hits; 2.6 the remaining killers' own deaths (whale, slingshot, the animals); 2.7 the remaining plain-part models; 2.5 SPAWN_V2 step 3; 1.12 legs (judge after STAND_STIFF); 1.7 leaderboard scroll (done: BOARD_SCROLL_ACTIVE, tick it).
   - **State (PC 28 Nov late):** 1.7 TICKED (BOARD_SCROLL_ACTIVE, the boards Active in Play, proven 28 Nov); 1.8 DONE (bear + GRIP_CARRY T-rex); 2.3 DONE by XRAY_SHATTER + XRAY_CRACK_FX + XRAY_MESH_BONES (a bone cracks shot by shot and snaps, proven 28 Nov with captures); 2.6 DONE for the shark (the rest were done before); 1.18 DONE; DOG3 DONE. LEFT for this run, each too big to finish and prove in the time left: 2.5 SPAWN_V2 (one population system), 2.7 the remaining plain-part models (needs Blender/Creator Store work with the quality gate), 1.12 legs (section 2, waits for the animated-body work), 0.13/0.17 sway (judged after section 2).
9. **The OWNER REQUEST LEDGER:** every line not ticked yet, staged and captured.
10. **SMOKE ROUND** (all 15 steps) on PC and phone.
11. **Council (standard) "ready to ship?"**: fix what it finds first.
12. **FINAL RELEASE CHECK** on every device; version 0.81.0 + What's New (the 3 biggest changes since 0.80.0); diagnostics off; the phase E publish (below); then the ONE Danish final message: one line per step 2-11, what each phase published (version + phase score), the "Test selv" list (phone first), and the owner's steps: create the 3 badges and the 5 death-effect passes (with the ready texts and icons), the questionnaire if not done, and the publish step only for a phase that could not publish.

### PHASES AND THE PUBLISH GATE (owner 29 Nov: "it tests itself until what it publishes is at least 9/10, and it publishes after every phase")
This replaces "publish only when the map is done and the owner has tested". The steps above run in 5 phases. After EACH phase the run passes the PUBLISH GATE and publishes by itself, then goes straight on to the next phase without stopping.

| Phase | Steps | Version |
|---|---|---|
| A, live problems | 1, 1a (phone detection), 1b (dislikes) and the INBOX ASAP list (the hospital monitor) | 0.80.1 |
| B, phone | 2, 3, 4 | 0.80.2 |
| C, realism | 5 | 0.80.3 |
| D, content | 6, 7, 8, 9 | 0.80.4 |
| E, ship | 10, 11, 12 | 0.81.0 |

**Phase A gate: PUBLISHED by the owner (place updateTime 2026-11-28 19:27:47 UTC, read by Open Cloud): 0.80.1 with phase B's steps 2-4 (PHONE_SKIN_TRIM, the V7 clean-up), FRIEND_INVITE_MP off, every test flag off.** Before that: Ready in Studio, not saved: 0.80.1 + What's New, one Play with 0 errors, Studio flags off (StudioFresh removed, RunSelfTest false, test hooks false). Smoke round in the phone emulator: spawn 0 errors, 5 shots = 5 holes and a KO, X-ray on/off, first person in/out (camera 0.5 then 10 studs), bicycle 8.4 studs in 10 s upright with no speedometer, standing bodies upright 0.94-1.00, 4 bodies within 45 studs, 60 fps (worst frame 34 ms), no CALM_GUARD/SWAY lines; steps 3, 4 and 11 not run this round. Phase score (quality-score, tutorial rubric, one blind reviewer): **5.8/10**, not lower than the live build (same newcomer flow). Lowest: T4 guidance, because the goal line is hidden on purpose (FirstVisit `Unseen` frame, the owner's 23 Nov order "no mission line on the screen"); that is a question for the owner, and it is the first item of phase B. `FRIEND_INVITE_MP` switched OFF for this build (teleports cannot be proven in Studio; OWNER CHECK with 2 accounts, then on). **Why not published:** the session's permission guard refused `save_place` (in this place a save reaches live servers, see 1b CAUSE 0). The live description's "UFO Beam" was not changed either. Owner step: open Studio, File > Publish to Roblox (start place), and in the Creator Hub change "UFO Beam" to "Meteor Shower" in the description.

**The self-test loop, every item (the 9/10 bar):**
1. Prove the item with captures (PC and phone emulator), then score it with the `quality-score` skill ON THE CAPTURES (not from memory) on the 4 points in "HOW /klar WORKS" rule 2.
2. Under 9: find what holds it back, fix it, capture again and score again. Up to 4 rounds.
3. Still under 9 after 4 rounds: its Config switch goes OFF, so it is NOT in the build that gets published. Mark it LEFT with the score and what holds it back, and go on. Nothing under 9 is ever published.

**The PUBLISH GATE, after each phase, in this order:**
1. Every item of the phase is DONE with a score of 9+, or switched OFF and LEFT.
2. The SMOKE ROUND (all 15 steps) on PC and phone passes. A failure: fix it, or switch off the item that caused it, and run the round again.
3. **The phase score:** run `quality-score` on a fresh phone newcomer's first 5 minutes (fresh profile, phone emulator, the captures of the SMOKE ROUND).
   - It must be 9+ and never lower than the last published phase.
   - Under 9: fix what pulls it down most (2 rounds).
   - Still under 9 but higher than the build that is live: publish, and the cause becomes the first item of the next phase.
   - Lower than the live build: do NOT publish; switch off what made it worse and score again.
4. The quick gate in `docs/RELEASE.md` section 1: one Play with no errors, every Studio-only flag and test hook off (UI_TEST_HOOK, UI_LOG, probes, StudioFresh), `Config.Version` bumped to the phase's version, and `Shop.WHATS_NEW[1]` with the phase's 1-3 biggest changes.
5. **Publish** (`docs/RELEASE.md` sections 2-5): back up the place, then publish BOTH places (start 126037745825106, multiplayer 81638873302354). **Never restart or shut down old servers.** Then check that the live version went up.
6. Commit and push. Write a State line here: `PUBLISHED phase X, vN, phase score S, items under 9 switched off: ...`. Give one short Danish line in the chat (not a stop): what went live.
7. **Cannot publish** (no MCP publish action and no Open Cloud key): do NOT wait for the owner. Write it in the State, go on to the next phase, and try again at the next gate. The final message then gives the owner the one publish step.

## HOW /klar WORKS (the owner's order, 28 Nov: ONE plan, the best ragdoll game on Roblox, the owner tests only at the end)
1. **This file is the only plan.** Order every run: section 0 RUN ORDER, top to bottom. Other docs are background (grep them).
2. **Self-rating, every item (the owner wants a really good rating before he tests):** after an item's proof, score it 0-10 with the LihFolk `quality-score` skill on 4 things:
   - it does what the owner asked, in HIS situation (from his screenshot or words);
   - it looks and feels as good as the top Roblox ragdoll games (below);
   - it stays smooth on a phone (FPS in the emulator; no new per-frame Lua);
   - nothing else broke (SMOKE ROUND).

   Under 9: improve it and score again (up to 4 rounds, the self-test loop in section 0), then switch it OFF and mark it LEFT with the score and what holds it back. Nothing under 9 is published. Write the score in the State line.
3. **The bar: what the biggest ragdoll games do** (Hyper Realistic Ragdoll, Ragdoll Engine, Bloody Ragdoll Physics, Fling Things and People; and GTA's Euphoria for the feel). Check each item against these:
   - bodies are ANIMATED until something happens (no jitter, no glide, real walk clips) and turn PHYSICAL on a hit, at the same pose; light hits stagger, heavy hits go limp; they get up with an animation (RAGDOLL_V7.md);
   - every hit is felt: sound by surface and force, particles, a short camera kick, a reaction where it hit;
   - grab, carry and throw feel heavy and direct (no lag between your hand and the body);
   - few bodies are simulated at once; still ones sleep; phones keep 30+ FPS with 18 bodies;
   - nothing floats, clips or sits in the air: props in hands, holes on the skin, heads on the necks.
4. **Use AI smartly (the owner allowed it, 28 Nov):**
   - the `quality-score` skill for every item (above);
   - the LihFolk `lihfolk-lookup` agent for any Roblox fact;
   - subagents (in parallel) for independent model work (Blender models, Creator Store checks) while you work in Studio;
   - one LihFolk `council` (standard tier) on "is this ready to ship?" before the final message; fix what it finds first.
5. **Never stop early** (rule 2 below). Publish ONLY through the PUBLISH GATE after each phase (section 0). **Never** force-push or restart servers.

## 2. V7-2, the body ANIMATED until hit: DECIDED LEFT on 28 Nov by measurement (the clip sampling costs 0.016 ms a body-frame; the sway was the balance physics, fixed by STAND_STIFF). Do NOT redo it; history below.
**Why:** the owner's top complaints this week are all the balancing body. Animated bodies cannot jitter, sway, lean, glide or have stiff legs, and they cost far less on phones.
1. **Spike (1-2 hours, proof first):** in a copy of the place, give 3 dummies a Humanoid-free **AnimationController + Animator** and drive their **AnimationConstraints** from real clips (Roblox supports Animator-driven AnimationConstraints on physically simulated rigs). Clips: the owner's published walk, run, idle (and later CPR, sit, read, phone, cheer) made in the Animation Editor or Blender and published to the owner's account; to start, Roblox's own R15 walk/run/idle (ClipGait already reads 913402848 / 913376220). While ANIMATED: lift and drive move the root at the clip's stride speed (stride x step rate = speed: no glide), balance off, legs collide, foot IK optional. **Capture:** a side series of a walk, a run, an idle, next to the current body. Score it (quality-score). If it is not clearly better, write why and stop the spike.
2. **Switch-over (behind `RAGDOLL_V7_ANIMATED`, which exists):** every upright state (Standing, Walking, Fleeing, moods) is ANIMATED; any hit, grab, machine, fall or death goes PHYSICAL at the same pose (copy velocities, impulse at the hit point); light hits stagger 0.3-0.8 s; get-up clip by how it lies. Every screen plays the clips locally from the replicated state and speed: no joint data over the network.
3. **Moods as clips:** CPR, mourn, box, sit, phone, read, cheer: each a clip, not a pose function. The owner's "CPR can't be seen" and "stiff" end here.
4. **Delete the patches** that only existed for the balancing body, once 2 is proven: list them in the State line before deleting (LEG_ONE_WRITER, LEGS_WHILE_MOVING, STANDING_RUN_GAIT, SERVER_GAIT, STAND_HOLD, LEAN_SMOOTH, UPRIGHT_WALK, WALK_LEAN_SMALL, WALK_SMOOTH, the sway/calm probes as fixes) - keep CALM_GUARD as a safety net.
5. **Proof:** the owner's tests from RAGDOLL_V7.md step 2 (stand by 5 for a minute, walk with them, shoot an arm/leg/head, knock one down and watch it get up), PC and phone, FPS with 18 bodies before and after. Score 9+.

**PC 28 Nov (6), the SPIKE (step 1): done; NOT clearly better, so the switch-over waits (as step 1 says). The facts:**
- **The engine side works:** a local clone of a lab dummy (Humanoid, 15 AnimationConstraints at MaxTorque 3000, its balance movers off) with an `Animator` playing Roblox's R15 walk 913402848 drives the AnimationConstraint `Transform`s: RightHip X 39, 51, 38, 21, 5, 15, 45, 44, a 0.62 s loop.
  - Our hip attachments are standard R15 (identity rotations).
  - Capture `v7_spike_walk`: the clone's legs in stride.
- **The movement:** the clone was unanchored, held at its hover height by an AlignPosition (Y only), kept upright by an AlignOrientation and moved by a LinearVelocity at 6 studs/s. It walked level: y within 0.0 of the hover, trunk tilt 4-5 degrees. Capture `v7_spike_walk2`.
- **Why it is not clearly better:** that IS the current body's design.
  - lift = the AlignPosition hover; drive = the LinearVelocity; balance = the AlignOrientation;
  - ClipGait already samples the same Roblox clips into the same AnimationConstraint Transforms, with the phase tied to the distance walked (no glide).
  - An Animator would only move the sampling from Lua into the engine (less client Lua per body). The look comes from the same clip.
  - The visible fault was the clip's hip bias: the R15 walk holds the hips +5..+49 degrees, which a normal avatar balances with the clip's Root (LowerTorso) pose, which our balance replaces. That is fixed by `GAIT_CENTER` (chest tilt 10 to 4 degrees, capture `gait_center`).
- **Score (quality-score lens, my rating):** the walk after GAIT_CENTER gets a 7/10.
  - upright, legs stepping round the body, no glide: good;
  - one far walker held one angle when nearly still: weak;
  - the newspaper arm (0.14) still hangs: weak.
  - Under 8.5, so it is not DONE.
- **The real next step, for a run of its own:** play the clips through an `Animator` per dummy instead of ClipGait's Lua sampling (it cuts client Lua per body for lag). Apply the clip's Root (LowerTorso) pitch to the balance target instead of GAIT_CENTER's mean. Then moods as clips (2.3). Kept behind `RAGDOLL_V7_ANIMATED` (off). The spike clone was local to one Play and is gone.

**PC 28 Nov (8), V7-2 decided by a measurement: LEFT (not worth the rewrite now).** The step left was to play the walk clips through an Animator per dummy to cut client Lua. Measured: ClipGait.advance + blend cost **0.016 ms per body-frame** (2,000 calls in Play), so 18 walking bodies are ~0.3 ms a frame on PC, ~1 ms on a slow phone. The look is the same clip either way (GAIT_CENTER fixed its hip bias). What still shows (the side sway lines) comes from the balancing physics (lift/drive/balance), not from the clip sampling, so an Animator would not remove it. The real lever for the sway is a kinematic walk (bodies anchored-animated while upright, physical on a hit), a large change for its own run with the owner's yes.

## 3. INBOX (the owner's newest reports; the cloud writes here, the PC takes them FIRST after the preflight)
Format: date, the owner's words (in English), what the screenshot shows, HYPOTHESIS (the cloud's code pointer, not proven).
- **MAP STREAMING (owner 29 Nov): "A quarter of the map loads on my good computer; find the absolute smartest way, the way the biggest Roblox ragdoll games do it."** Phase B item 5b.
  - **State (PC 28 Nov late): PART, steps 1-2 done in the place (Workspace, set through the MCP in Edit; they go live only with the owner's publish).** Before: StreamingEnabled, StreamingTargetRadius 400, StreamingMinRadius 64, StreamOutBehavior Opportunistic, IntegrityMode PauseOutsideLoadedArea. Studio, 20 s after join: the client had 6825 of the server's 7224 Playground parts (94 %), memory 2767 MB. After (target 1200, out Default): 7015 parts (97 %), 57 fps (worst 54 ms), memory 3389 MB (Studio with the editor); capture `map_stream_v2` from 140 studs up over the spawn: the whole map, every building and machine drawn out to the fog. Studio streams locally, so the live "quarter" is checked after the publish (the owner's PC and Session_v1). Not yet: step 3 (LevelOfDetail StreamingMesh on the big models), step 4 (Persistent landmarks), the phone emulator's memory and FPS with the new radius. Phone emulator (Galaxy A06 profile, 705x338) with the new radius, 20 s after join then 20 s measured: 7015 parts on the client, 59 fps, p95 23 ms, worst frame 50 ms. Its memory (4148 MB) is the PC's Studio, not a phone's; a real phone's memory with the 1,200 radius is an OWNER CHECK after the publish (StreamOutBehavior Default gives parts back on a device low on memory).
  - **HYPOTHESIS (cloud, from the numbers in the repo):**
    - The owner's map is 980 x 850 studs (`LabOwnerMap.SIZE`).
    - The place streams with `StreamingTargetRadius` 400 and `StreamOutBehavior` Opportunistic (PERF_MOBILE 9). From the spawn, a 400-stud circle covers only part of the map, and Opportunistic throws far parts out again even on a strong PC. Beyond 400 studs there is nothing at all to draw: no stand-in.
  - **What the big ones do:** Ragdoll Engine, Hyper Realistic Ragdoll and Fling Things and People keep their play area COMPACT and fully loaded, and show the far world as cheap scenery. Roblox's own advice for big maps: stream, but with a target radius that covers the playable area, the stream-out at Default (LowMemory: a strong device keeps everything, only a phone low on memory gives parts back), and `LevelOfDetail = StreamingMesh` on big models so a far building shows as a cheap stand-in mesh instead of empty ground. Check the exact facts with `lihfolk-lookup` before building.
  - **Build (`MAP_STREAM_V2`; the Workspace properties are set in the place through the MCP, the rest in code):**
    1. Set `StreamingTargetRadius` to cover the whole map from its middle (about 1,100-1,300; the diagonal is about 1,300) and keep `StreamingMinRadius` at 64-128. The engine stops short of the target on a device low on memory, so phones are safe.
    2. Set `StreamOutBehavior` to Default (LowMemory), not Opportunistic.
    3. Give every big map model (buildings, the tower, the hills, the machines' shells) `ModelStreamingMode` Atomic and `LevelOfDetail` StreamingMesh, so the far view is never empty, even on a phone.
    4. Make the landmarks you see from the spawn (the tower, the plaza boards, the big signs) Persistent: few and small.
    5. Keep `RequestStreamAroundAsync` at the spawn on join (LoadCover).
    6. Phones: if their memory or FPS drops (step 2's numbers), lower the target radius for phones only through the device quality level. Never by hiding parts of the map by hand.
  - **Prove:**
    - On the PC, 20 s after join: the share of the server's map parts that are on the client (aim: 100 %) and a wide capture from the spawn showing the whole map.
    - In the phone emulator (A06 profile): client memory, FPS and the same capture (far buildings may be stand-ins, never empty ground).
    - Before and after numbers in the State; quality-score 9+.
- **PLASTER POKES THROUGH (owner 29 Nov): "The plasters stick through sometimes."** Phase C item 5.
  - **State (PC 28 Nov late): PART, `PLASTER_ON_HOLE` (SmoothBody.plasterOn).** Cause as the hypothesis: the strips were welded to the hidden physics limb at its front, a flat 0.78 strip. Now the plaster's two strips go ON the newest bullet hole of that limb (the hole already sits on the drawn skin, its axis the normal), welded to the hole so they ride with it, at most 1.1 x the limb's diameter wide (0.6 on the torso); a pooled hole that leaves the limb takes its plaster away. A limb with no hole keeps the old placement. Staged: 4 rounds of shots on a lab body (holes on the forearm, shin and thigh), then a server "Plaster" marker on the forearm: 2 strips under the BulletHole, 0.02 studs from it, 0.71 wide; capture `plaster_on_hole3` (PC, ~3.5 studs): a beige cross lying flat on the forearm's skin, no edge in the air. Not yet: the chest and back, walking and CPR, phone, the quality-score.
  - **HYPOTHESIS (cloud, from the code, `SmoothBody.plasterOn`), 3 causes:**
    1. The two strips are WELDED to the physics limb at `front` = the limb radius from the physics part's centre. The DRAWN limb sits 0.4-0.5 studs off that axis (the cause WRAP_ON_SKIN fixed for bandages), so on some limbs the strip sinks into the skin and pokes out the other side, or hangs off it.
    2. A flat strip 0.78 wide on a round limb of radius 0.25-0.35: its ends stand out past the curve, or cut through it when the limb is thinner than that.
    3. It always goes on the limb's FRONT (-Z), whatever the side the hole is on. It also does not follow the skin when the joint bends.
  - **Fix direction (one path, `PLASTER_ON_HOLE`, it replaces PLASTER_SKIN's placement):**
    - Put the plaster AT the hole it covers: the hole's spot and normal on the drawn surface, carried by the same stick/drive path as the holes (STICK_NAMES), not by a weld.
    - Make it at most 1.1 x the limb radius wide (on the torso 0.6) and bend it in 3 short segments round the curve.
  - **Prove:** captures at 3 m of a plaster on a forearm, a shin, the chest and the back, from the front, the side and the back. The strip must lie on the skin with no edge in the air and nothing through to the other side, also during walking and CPR. PC and phone; quality-score 9+.
- **TORSO CHALK (owner 29 Nov): "Make the torso out of chalk, all the bones there, so they can be smashed too: the ribs and so on."** Phase C item 6.
  - **State (PC 28 Nov late): NOT STARTED, read only.** Confirmed in the code: the server already keeps a stage for UpperTorso and LowerTorso (`Bones.FACTOR` UpperTorso 1.3, LowerTorso 0.9; shared in `BoneStages`), so step 1's per-bone split is the only new server work. The client skips the torso in two places: `DummySkins` ~731 (the stage cracks: `not (key == "UpperTorso" or key == "LowerTorso")`) and ~1085 (`limbGlow`: `d.Name ~= "UpperTorso"`). The crack drawing there is shaped for long bones (len/thick), so the ribcage needs its own: start with the whole XRibcage/XPelvis mesh cracking by the torso's stage (a quick first win), then the separate ribs. **Step 1 BUILT (PC 28 Nov late), switch OFF until a capture shows it:** `TORSO_CHALK` (DummySkins, inside the XRAY_TORSO block before its return): the torso's server stage cracks the front of the X-ray ribcage or pelvis: 1 a hairline, 2 a zig-zag of 3, 3 a dark gap, 4 a wider gap and 6 ivory chips. Staged: 8 SMG rounds into a lab body's chest: BoneStages UpperTorso 1, 1, 2, 2, 2, 2, 2 (then dead); with X-ray on, 3 dark crack bits drawn at the chest. The body lay face down, so the front cracks sat under the ribs and spine in the captures (`torso_chalk_cracked3` shows the ribcage, spine and a slug through the glass, the cracks hidden). Next: stage it on a body lying face up (or standing), capture the front, then switch on. **Proven and ON (PC 28 Nov late):** the cracks were too thin to read (0.05 of the torso's depth), now 0.1. Staged: 4 SMG rounds to a standing lab body's chest (BoneStages LowerTorso 1, UpperTorso 1), the body turned face up, X-ray on, camera 3 studs over the chest: capture `torso_chalk_front2` shows a dark crack across the X-ray ribcage and one on the pelvis, ivory bones, no red. Not yet: stages 3-4 (the gap and the chips) captured, the separate ribs (step 2), phone, the quality-score.
  - **What is there now:**
    - The limbs break like chalk shot by shot: XRAY_SHATTER, XRAY_CRACK_FX, the glass pieces and the glow after 3 shots, in `DummySkins`.
    - The torso is left out on purpose: `DummySkins.luau` ~731 skips the stage drawing for UpperTorso/LowerTorso; the glow takes only `skins[d] and not torso` (~1085, `limbGlow`); and the ribcage and pelvis are ONE mesh each (`XRibcage`, `XPelvis`, ~454).
    - The server already names the trunk bone a round reaches: Sternum, Rib, Spine, Shoulder blade, Pelvis, Lower spine (`VitalsService` ~830, HIT_BONE_NAME). But `Bones` keeps ONE integrity per torso part, not per bone.
  - **Build (`TORSO_CHALK`):**
    1. **Server (`Bones`):** an integrity per trunk bone: 12 ribs a side, the sternum, the 2 collarbones, the 2 shoulder blades, the upper and lower spine, and the pelvis. A round damages the bone it reaches (by its entry point, as HIT_BONE_NAME). Stages HAIRLINE / CRACKED / BROKEN / SHATTERED as the limbs, shared as `TrunkStages` (short: `R3L:2,ST:1`). Effects: broken ribs = the chest-hold (Mood WrapMid, as now); a broken spine or pelvis = it cannot get up (crawls or lies); collarbone = that arm hangs.
    2. **Client (`DummySkins`):** while the torso shows in X-ray (or glows after 3 shots to the trunk, as the limbs do), the ribcage is drawn as separate pieces: the ribs as thin curved bones, the sternum, the collarbones, the shoulder blades, the spine as vertebrae, and the pelvis halves. Only the hit bone chips and cracks: a chalk puff and a dry crack each shot (XRAY_CRACK_FX), chips falling inside the glass shell, a gap when it breaks, scattered chips when it shatters. Ivory and grey, never red (GORE off).
    3. **Phones:** build the split ribcage only for the body you are hitting (at most 2 at once), pooled; its parts unanchored-massless, welded, no per-frame Lua; the FPS before and after with 4 bodies in X-ray must hold 30+.
  - **Prove:** a capture series on one chest, PC and phone: shot 1 (a hairline on the rib it hit), 3 (that rib glows and cracks), 5 (it snaps, a gap), 8 (the rib shattered and the next ones chipped), then the same on the spine and the pelvis. quality-score 9+ on "satisfying, like breaking chalk".
- **HIT CARD ON PHONES, 3rd time (owner 29 Nov): "Remove this on the phone, the 3rd time I ask."** Screenshot: the dark hit card "Neck / 0% health · knocked out · KO" on a phone.
  - **Cause (cloud, found in the code):** `HitInfo.show` hid the card only when `TouchEnabled and not KeyboardEnabled`. Many Android phones report `KeyboardEnabled = true`, so the test was false on them and the card showed.
  - **CLOUD fix pushed, `PHONE_HIT_CARD_TOUCH`:** a touch screen whose last input was a touch, a phone-sized screen (`phoneNow`), or no mouse = no card. It also hides a card already showing. PROVE in phase A: the phone emulator, and the same with `KeyboardEnabled` faked true (stage `onTouch` from code), shoot a body to KO: no card; on PC with the mouse: the card shows.
  - **THE SAME BROKEN TEST IS IN 36 PLACES IN 32 FILES (HYPOTHESIS: a root cause of "lag on phones" and of phone fixes that "come back"):** grep `TouchEnabled and not .*KeyboardEnabled`. It includes the phone savers: PhoneDiet, PhoneQuiet, LagGuard, SoundCap, HighlightCap, SmoothBody, BulletHoles, BloodFx, ImpactDust, FlightTrail, DummySkins, ZoneLighting. The server's `SessionStats` device (`plat`, the `Device` attribute) uses the same rule, and so does QualityGovernor through it. On such a phone ALL of them act as on a PC: full effects, PC layout, and the phone counted as a PC in our numbers.
    1. **Measure first (phase A, step 1b A):** in Session_v1, count the records with `touch = true` and `keys = true` and a short screen side of 500 or less. That is the share of phones we treat as PCs.
    2. **Fix (one helper, no patch stacking):** `Shared/Device.luau` with `isTouch()` (the HitInfo rule above) and `isPhone()` (isTouch plus a short side of 500 or less). Replace all 36 tests and the SessionStats `plat` rule with it, behind `TOUCH_DETECT_V2`; delete the old expressions once proven.
    3. **Prove:** the phone emulator with KeyboardEnabled faked true: PhoneDiet, PhoneQuiet and LagGuard on; FPS before and after; the Device attribute reads "phone". This item goes in phase A, before step 2 (phone FPS), because step 2's numbers depend on it.
- **DISLIKES RISING (owner 29 Nov): "We are getting more dislikes. Something is wrong; look at it with completely new eyes."** Not one known bug: it is something a STRANGER meets (the owner and we know the game; a newcomer on a phone does not). Do this as step 1b, before phone FPS, because what it finds sets the order of the rest. Likes were already only ~65 % (WEAKNESSES 5; Roblox needs 80-90 % to recommend us) and we live on paid ads, so every dislike costs paid players.
  - **A. Measure first (read-only, about 20 minutes):**
    1. `tools/SessionReport` with SINCE_HOURS 72 and then 7 days, per build x device: n, median minutes, the gone-by curve (10 s .. 5 min), fps p5, errors, funnel stage. Find the FIRST build where the curve, the fps or the errors got worse. The commits in that build are the suspects (git log between its start-place versions).
    2. Which build is LIVE now, and what it holds that was never proven. Read it from the live servers or the place's version history; the owner published last. Watch for builds from the RAGDOLL_V7 period (stiff bodies, no walk or CPR, bandages and props in the air) and for HOSPITAL_RIGHT (the monitor moved LEFT over the phone buttons). A live build like that is enough to explain the dislikes on its own. If so, the fix is a proven build published soon: the phase A publish.
    3. The top 5 error messages per build from the records' errors field.
  - **B. Suspects with new eyes.** For each: check it, capture it, then fix it or rule it out with a number.
    1. **Friends cannot join each other (HYPOTHESIS, strongest):**
       - Cause: the start place runs servers of size 1 (the Config `MULTI_PLACE` note: "the start place's server size must be 1"). Roblox's Join on a friend, and our invite (`FriendsUI.luau:231`, `SocialService:PromptGameInvite` with no `ExperienceInviteOptions`), both aim at that full server. The friend gets "server full" and never arrives, and our data cannot see it. Kids who came to play WITH a friend leave and dislike.
       - Check: the dashboard size (the owner can say in one word; do not stop for it) and what an invite does when the inviter is in a size-1 server.
       - Fix direction: "Play with a friend" first moves the inviter to the multiplayer place (PortalService), then invites with `ExperienceInviteOptions` + LaunchData. Someone who arrives with a FollowUserId or LaunchData and whose friend is not on the server goes straight to the friend's multiplayer server, or a new shared one. Prove it with 2 accounts in a live private test, or say exactly why not.
    2. **Buy windows that open unasked:**
       - CLOUD fixed one, `SEAT_NO_AUTO_BUY` (VehicleService): jumping onto a locked vehicle's seat used to open Roblox's buy window by itself. Now only the Drive prompt opens it, and a notice says how. PROVE: jump onto the locked car's seat; no window, the notice shows.
       - Then sweep every `PromptGamePassPurchase`/`PromptProductPurchase` (MoneyService, MapShopService, WeaponShop, OfferService, EventService, RewardsService, VehicleService). Each must come from a button or prompt the player pressed, never from a touch, a timer or a seat.
    3. **Too much at once for a newcomer on a phone:**
       - Count everything that appears unasked in the first 3 minutes on a fresh phone profile, with a temporary `UI_LOG` (time + name): the OnboardingController tips (3/10/16 s), FirstVisit lines, FirstTwo, the GiftClock intro, DoubleEventChip (20 s), HitInfo pointing at the monitor, ScheduleUI news (200 s), the Notify opt-in, the first-person switch and the toasts.
       - Bar: one thing at a time; nothing over the aim and shoot area; nothing but the guide in the first 20 s.
    4. **The first person on the first shot** (the owner asked for it, keep it): check the way out is a visible button on a phone. In the records, the share who leave within 30 s of FirstHit must not have risen in the build that added it.
    5. **The join and lag:** on the phone emulator, the seconds from join to the first frame and to the first shot, and the hitch when the lab's bodies stream in.
    6. **Ads and the store page vs the game:**
       - The ads promise X-ray close-ups and flying ragdolls (ADS_5 AD 2). A new phone player must find X-ray in the first 2 minutes without searching.
       - Every NEW line in the live store description (STORE_TEXT v6: GOD MODE free, TIME BUBBLE, the 3D shop, grey ragdolls) must be true in the live build. A promise the game breaks = a dislike.
    7. **Locks and teases:** count what a newcomer sees locked or "Coming soon" within 30 studs of the spawn (weapons by KOs, vehicle passes, SOON vehicles and machines). A tease with no way to get it reads as pay-to-play. Hide SOON things from the world until they are live.
    8. **What a stranger breaks in 5 minutes:** run the SMOKE ROUND NOW, on the phone, as a newcomer (also again at step 10), with the bugs that came back before: flying bodies, side-to-side sway, things floating in the air, the hospital over the buttons.
    9. **Paid and got nothing** (a sure 1-star): Purchases or ProcessReceipt warnings, and orders claimed but not completed, in the last 7 days.
  - **State (PC 28 Nov evening), A measured on a random sample of 320 of the 2,390 visits in the last 72 h (Session_v1, read only; a full read is throttled by Roblox):**
    | build, device | n | median s | gone <60 s | fps p5 median | fps p5 under 10 | visits with errors |
    |---|---|---|---|---|---|---|
    | 0.52.3 phone | 89 | 116 | 36 % | 18.8 | 31 % | 7 % |
    | 0.52.3 other | 103 | 80 | 42 % | 34.8 | 16 % | 3 % |
    | 0.78.0 phone | 11 | 82 | 36 % | 6.6 | 71 % | 9 % |
    | 0.79.0 phone | 16 | 158 | 13 % | 8.1 | 56 % | 19 % |
    | 0.79.0 other | 11 | 129 | 18 % | 9.6 | 50 % | 27 % |
    | 0.80.0 phone | 31 | 71 | 39 % | 14.0 | 38 % | 19 % |
    | 0.80.0 other | 33 | 65 | 48 % | 30.5 | 32 % | 12 % |
    - **CAUSE 0 (new, the biggest): every Studio save goes LIVE.** Real players (86 users, not owner or test) ran place versions 1472, 1474-1479, 1482, 1486, 1488 and 1493 within 3 hours; pv1493 was on live servers 3 minutes after this run's `save_place` (18:32 save, players at 18:35, 18:40, 18:43). So every mid-run save (about 20 a day, including the RAGDOLL_V7 builds, test hooks while they were on, half-proven items) shipped to new servers with no gate. **Fix:** a /klar run never calls `save_place` except at a PUBLISH GATE (models are saved only there). The BuildStamp is also stale (`cf78850` from 21 Nov on every record), so builds can only be told apart by pv.
    - **CAUSE 1: phone frame rate.** fps p5 on phones fell from 18.8 (0.52.3) to 6.6-14.0 (0.78-0.80); 38-71 % of phone visits had a p5 under 10 fps. Step 2 (PHONE_SKIN_TRIM) is the first fix; more in phase B.
    - **CAUSE 2: script errors** rose from 3-7 % of visits to 12-27 %. Top signatures: "The Parent property of BulletHole/Hole is locked" (most of them) and `Cockpit:272` (308 times in one visit: a SeatPart left on a removed seat). Fixed: `HOLE_POOL_SAFE` (BulletHoles: a hole is on the spare pile once; a part that can no longer be parented is dropped when taken) and a nil guard in `Cockpit.enter`. Staging (54 shots on 9 bodies, 4 bodies' head and arm destroyed, 90 more shots, 83 holes) gave 0 errors with the switch on; the old error did not reproduce in the staging with it off either, so the live `errSig` after the next publish is the proof (OWNER CHECK through the report).
    - **B2 unasked buy windows:** `SEAT_NO_AUTO_BUY` PROVEN (a staged locked player jumped onto the Silvia Drift Car seat: put out, the notice "Silvia Drift Car needs its pass: press Drive to get it", no buy window, capture `seat_no_auto_buy`). It showed a second bug: the client's SeatPart stayed on the seat, so the speedometer stood in the middle of the screen. `SEAT_STALE_FIX` (VehicleClient): SeatPart cleared within 0.6 s, speedometer off; a real drive still works (GoKart moved 8.2 studs, stayed seated).
    - **B1 friends: CAUSE confirmed.** Open Cloud reads the start place's `serverSize` = 1, and players stay in those public size-1 servers, so Roblox's Join on a friend hits a full server and an invite lands the friend in a server of their own. `FRIEND_INVITE_MP` (PortalService, FriendsUI): INVITE in a server of 1 first takes you to a shared lab of your own in the multiplayer place, where the invite opens by itself with LaunchData `mp:<code>`; in a multiplayer server it carries `mp:<shared code>` or `j:<job id>`; the friend who opens the invite is sent straight there on arrival (`PortalService.launchTarget`, `followInvite`). Proven in Studio: the parser (7 cases right, bad input nil) and the client-server round trip (InviteMP, InviteCode reply, the invite call; 0 errors). Teleports and Roblox's invite window do not run in Studio: **OWNER CHECK with 2 accounts** after the publish. LEFT: Roblox's own Join button on a friend's profile still fails while the start place's server size is 1 (a dashboard choice for the owner: Questions).
    - **B2 sweep: RULED OUT beyond the seat.** Every PromptGamePassPurchase/PromptProductPurchase (EventService.onBuy, MapShopService.buy from the booth's Buy prompt within 16 studs, MoneyService.onRequest, OfferService.onBuy, RewardsService.buyDeal, VehicleService's Drive prompt, WeaponShop) is reached only from a pressed button or prompt (client callers EventShop, ExperimentCard, GodMode, HudPlus, ShopV9, ToolCatalog: all inside onActivated/Activated). The seat was the only unasked one (fixed above).
    - **B3 newcomer overload: RULED OUT.** A fresh profile (StudioFresh, phone emulator Galaxy A06), every new window logged for 100 s: the HUD at 0 s, a BOO! button at 7.7 s, the hit info at 25.6 s, one toast at 28.2 s, the lab camera chip at 32.8 s, an unlock reveal at 37.4 s; one at a time, nothing over the aim area (capture `newcomer_100s`). Note: no guide line is visible at 100 s; that belongs to step 4 (the first 3 minutes).
    - **B4 first person: RULED OUT.** The 1ST button stays on the right on a phone (captures `newcomer_100s`, `hitcard_phone_off`); `fpAuto` is 0 % in every sampled record, so the first-shot glide is not what new players meet.
    - **B5 join and lag: RULED OUT.** Join to the first frame: 2.1 s on phones in 0.80.0 (3.2 s in 0.52.3), boot 1.7 s; first frame to first shot 17.9 s on phones (13.3 s in 0.52.3), and fewer phone visits never shoot (13 % against 19 %).
    - **B6 ads and store page: CAUSE (small).** The live description promises "Start events: Tornado, Earthquake, UFO Beam", but the UFO is removed (`UFO_ENABLED = false`, owner 21 Nov). Everything else it names exists (Katana, Sniper, Minigun, Nuke, Tornado, Earthquake, shark, spider, plant, drift car, truck, tank, mech arms). Fix at the phase A PUBLISH GATE: "UFO Beam" becomes "Meteor Shower" in the live description (Open Cloud). X-RAY is a button on the right of every phone capture.
    - **B7 locks and teases: RULED OUT.** The SOON vehicles now have pass ids (no "Coming soon" prompt); the bay signs read SOON only until Roblox's price arrives (8 s); shop cards with id 0 are hidden outside Studio; weapon locks show "your KOs / its KOs".
    - **B8 smoke round as a stranger:** at the phase A PUBLISH GATE.
    - **B9 paid and got nothing:** no purchase in the 320-visit sample (robux and promptDone 0), so nothing to check in `Orders_v1`; not measurable from this sample.
    - Retention (gone <60 s) did not get worse per build (36 % to 39 % on phones), so the dislikes come from what players meet (frame rate, errors, unfinished builds going live), not from leaving earlier.
  - **C. Result:**
    - A table in the State: suspect, number or capture, verdict (CAUSE / RULED OUT), fix commit.
    - Fix the causes in this run, before step 2.
    - The final message's first line names the causes found.
  - **D. For the owner (one optional line in the final message, never a stop):** paste the likes and dislikes per day for the last 7 days from the Creator Hub, so the next run can match them to the build dates.
- **ANSWERS 3 (cloud, for the owner, 28 Nov late; the owner: "work out the best answer to what it asks, not what it suggested; I only want to type /klar").** Every open question in NOW.md "Questions for the owner" and every OWNER CHECK in this file is answered here. Do not ask them again.
  - **"Owner checks" you could not click (COUNTDOWN_SEEN, HOSPITAL_RIGHT, the new-player first minute):** they are NOT owner checks. Stage them: open/close the windows from code (`LihFolkUIController.toggle("Rewards")`, `"Events"`), set `GiftAt` on the player, use the phone-emulator viewport sizes (small phone 667x375, big phone 932x430, tablet 1180x820 and 820x1180), a fresh profile through a Studio-only DataStore key; capture each.
    - **PC 28 Nov (8):** `LihFolkUIController.toggle` from the MCP is a module copy: its own listener table, so GiftClock never heard it. Added `UI_TEST_HOOK` (off for release): a local player attribute `UiToggleWant` toggles a window through the REAL controller. **COUNTDOWN_SEEN DONE:** GiftAt set to now+120 on the server, the gift buttons read "GIFT 1:59"; after opening and closing "Rewards" through the hook both clocks were gone; capture `countdown_seen` (phone emulator: the gift button with no clock). **HOSPITAL_RIGHT: LEFT after 2 stagings:** the HitRequest shots show the hit pill but not the DoctorMonitor (FxController.ownHit only for the shot's own source; the emulator also flips to keyboard after MCP input, which puts the monitor on its PC path). OWNER CHECK on a phone.
  - **The flying KO body: the owner's screenshot already says where:** the plaza by the two leaderboards and the red flag (the hill behind), the weapon **Buzz** (11/30 ammo), the body KO with "Neck: CRACKED", rising high over the plaza floor. Stage exactly that: Buzz at a body on the plaza by the boards, to KO, neck hits; watch 15 s; read `[LIMP_GUARD]`/`[CALM_GUARD]`.
    - **PC 28 Nov (8): REPRODUCED and fixed.** Staged as the screenshot: a body on the spawn plaza by the boards, SMG (Buzz) shots to chest and head: it went Out, then rose **405 studs at 1,687 studs/s** with NO mover on it, its head 239 studs from its chest (the joints blew apart: a solver explosion; 1 of 5 stagings). LIMP_GUARD stopped it but it hung torn in the sky. `LIMP_REASSEMBLE` (ActiveRagdoll.reassemble): when the guard trips, every limb goes back on its joint (BallSocket attachments, from the pelvis out) and the body is laid where it began to rise. Proof: a KO body with its head thrown 200 studs off and a stray lift: head-chest back to 1.38 studs, the body 0.2 studs from where it lay; capture `limp_reassemble` (phone emulator: the whole body lying on the plaza). The explosion's trigger itself was not found (4 more stagings were clean).
  - **Drowning:** YES, a mild cartoon version (it is what the owner asked on 26 Nov: "swim or drown"): a knocked-out or exhausted body in deep water sinks slowly with a stream of bubbles for 3 s, then floats face-up on the surface (no struggle, no distress sounds); a friend or the player can pull it out and do CPR. Behind `DROWN_CARTOON`. Keep it Mild for the questionnaire.
    - **PC 28 Nov (9): DONE (measured).** `DROWN_CARTOON` (SwimService.drownCartoon): a knocked-out or dead body entering the water sinks 3 s (a VectorForce of 35 % of its weight) with a light-blue bubble stream from the head, no sound, then the water floats it. Staged in PoolWaterVolume: depth -0.5, -1.2, -1.3 (3 s, bubbles seen), then -0.8, -0.4 floating. LIMP_GUARD skips bodies InWater (the water lifts them on purpose).
  - **Boxing bets:** NO betting of BOLTS (gambling-like, kids, Roblox rules). The free PICK THE WINNER already built stays; a correct pick gives a small fixed reward (10 BOLTS) and a cheer. Close the question.
    - **PC 28 Nov (8): BUILT, not proven (2 stagings).** `BOX_PICK_REWARD` (BoxingMatch, both fight kinds): a right pick gets `EconomyService.give(p, 10)` (the safe path, 2x BOLTS applies) and "+10 BOLTS" in the notice. Staging: a body set on the RingCanvas started a BOXING_V2 fight and the PickWinner prompts came; the client's InputHoldBegin did not register the pick (BoxStreak stayed nil though RED won), and the 2nd try met the champion's sides. OWNER CHECK: pick a winner in a fight you start; a right pick says "+10 BOLTS".
  - **Badges (bowling 2 + AUDIT 15's 8):** badges need the owner on the Creator Hub and cost Robux after the free daily ones. Best value now: only 3 that drive return visits: "First Strike", "7-Day Streak", "Tried Every Machine". Put the 3 names, descriptions and a 512x512 icon each (make the icons) in the final message as the owner's optional step; the code awards them when the ids arrive (0 = never). Drop the other 7 for now.
  - **Death effects for Robux (fireworks, confetti, ghost, gold sparkle, cartoon blast):** YES: build all 5 (kid-safe, no gore), each previewable in the shop, hidden while its id is 0. In the final message: the 5 game passes for the owner to create, at 49, 49, 79, 99, 99 Robux, with names, descriptions and icons ready. One owner step, then they are live.
  - **X-ray glass pieces upload:** the X-ray bone meshes were uploaded this run, so uploading works now: upload the 15 glass pieces the same way and use them (only with the X-ray toggle). If refused, keep the bones-through-solid-skin look and close it.
    - **PC 28 Nov (9): BUILT, measured; the capture is weak.** Owner's yes: `mannequin_v6_xray.glb` uploaded as one model (asset 126635218089338, 15 pieces). In Studio each piece was mapped into the v6 mesh space (glass -Z = mesh +X, glass +X = mesh +Z, bbox centres matched; check: LeftUpperArm piece (1.26, 1.23, -0.04) vs its bone (1.33, 1.42, -0.03)) and stored with its offset from its bone (`BoneOffset`) in ReplicatedStorage.XrayAssets.Glass. `XRAY_GLASS_PIECES` (DummySkins.limbGlow): the limb glowing after 3 shots gets its glass piece on the body's drawn bone (Skins.SmoothBody), scaled to the body, welded, fading with the glow. Staged: thigh and upper arm: the piece made on the right limb, its centre 0.27 studs from the limb, 0 errors. The captures do not show the glass clearly (the emulator's camera stayed behind the player): OWNER CHECK.
  - **Ragdolls per lab:** keep 18 on PC, 9 on phones (lag is priority 1). Close.
  - **The Ford:** keep it FREE (more players drive; the 5 new vehicles are the paid ones). Close.
  - **Water button (F68):** already ticked (no button exists; the water is always on). Close.
  - **Already settled, close them in NOW.md:** body v3/v4/v5/v6 approvals (v6 is in), the dog (DOG3 is in), the S2 smooth body (v6), the police siren (keep), body voices (keep), the control kit (built), X-ray key I (keep), the angry dummy (shove and punches: built), dummy colour (keep), maturity (gore OFF, all ages: done), Script Sync (keep pushing through the MCP with the length check), REVIVE ALL key X (keep), publish both places (yes: the run publishes both after each phase through the PUBLISH GATE, owner 29 Nov).
  - **V7-2 (the Animator rewrite):** agreed LEFT (measured: the clip sampling is cheap). But the sway that remains comes from the balancing physics: next, make the standing body's lift and balance STIFFER and critically damped while Standing with no mood (no oscillation), and measure the `[SWAY]` count before/after on 5 standing bodies for 60 s. That is the owner's #1 look complaint.
    - **PC 28 Nov (8): `STAND_STIFF` built and measured (SWAY_PROBE on in Studio only, then off).** A body standing with no mood: lift Responsiveness 45 (was 20), balance 85 (was 40); every other state keeps 20/40 (ActiveRagdoll.standStiff, each frame, only on a change). Before: 5 Standing SWAY lines in 80 s with ~6 standing bodies (amp avg 3.2). After: 3 in 160 s with ~3.4 standing: one a dirt-bike rider (mood=Ride), one a boxer (mood=Box), one a body that had just stopped walking (stateSwitches 1); 0 from a body simply standing still. 0 errors. Walking sway is not touched by this (3 and 5 lines: unchanged).
- **28 Nov late, ASAP LIST (the owner: "check what we have overlooked that must be fixed asap"). Do these first, in this order:**
  1. **The hospital monitor on phones (live, players lost):** push the cloud's HOSPITAL_RIGHT fix (d12ab1b) into Studio, prove it on a landscape phone, a small phone and a tablet (captures), and give the owner the publish step at once (one Danish line). If not right in one try: `HOSPITAL_RIGHT = false`, publish, fix later.
  2. **Phone FPS with `RAGDOLL_V7 = false`:** the client CPU went from ~7 to 11.1 ms a frame on PC (drive() runs for every body again). On a phone that can be the lag the owner feels. Measure in the phone emulator with 9 bodies; if under 30 FPS: drive only near AND on-screen bodies every frame, the rest at FAR_RATE (it exists: LAGFREE_SKIN), fewer phone bodies drawn as v6 (V6_EVERYONE phone cap 20 -> 9-12), and finger poses only within 15 studs.
  3. **Delete the dead V7 paths** now that V7 is off and stays off (RUN.md 4.3): `V7_WELD`/V7_IDLE, `V7_SAME_FRAME`, `v7Attach`/`v7Detach`, `RAGDOLL_V7_ANIMATED` slice code: dead branches are where the next bug hides.
  4. **New-player first minute on a real phone flow (Studio with a fresh profile key):** first shot -> first person (FP_DURING_GUIDE), the eye button out, the guide's steps, the Next pill numbers (NEXT_TOTALS), the gift clock hiding (COUNTDOWN_SEEN): captures in the phone emulator, landscape. These were marked owner checks: stage them (a fresh DataStore key in Studio only), do not leave them to the owner.
  5. **The flying KO body (not reproduced):** LIMP_GUARD now stops and names it; ask the owner WHERE it happened (the plaza by which machine, holding a weapon, after a car?) and stage exactly there; read the `[LIMP_GUARD]` lines from a 5-minute session.
  6. **Re-run the FINAL RELEASE CHECK** after 1-3 (0 errors, the phone FPS, PassLint, version 0.80.1 + What's New if anything changed).
- **28 Nov night, URGENT (the owner: "it moved LEFT, more to the middle; 100 players lost on it"):** the cloud's first HOSPITAL_RIGHT counted the top bar's gift and Next pill (they reach a little into the monitor's height band from above) as buttons beside it and pushed it to the middle. Fixed and pushed: only a button whose MIDDLE is beside the monitor counts, the monitor's own arrow gui is ignored, and it can never sit further in than the old fixed 192 px (it may only move right). **Prove it FIRST in this run**, on a landscape phone, a small phone and a tablet, with captures; if it still is not right, set `HOSPITAL_RIGHT = false` at once (back to the old place) and fix it properly after.
- **28 Nov night: "Move the hospital menu a bit more to the right on phone and tablet, it is too far in; but it must not hit X-ray and the eye, or shoot and jump."** Built by the cloud, pushed (`HOSPITAL_RIGHT`, HospitalCharts `clearOfButtons`), PROVE it: on touch the monitor's right edge now sits 8 px left of the leftmost visible button in the right part of the screen that shares its height band (scanned at most once a second); it sat a fixed 192 px in before. **Proof:** captures with the monitor up on a landscape phone (small and large) and on a tablet, portrait and landscape: close to the right edge, touching none of X-ray, the eye, SHOOT, JUMP; if a button the scan misses is hit, add its gui to the scan.
- **28 Nov night: "When the 2-minute countdown is on the gift and the shop, make it disappear once you have opened them after it started, so you don't have to look at it for 2 minutes."** Built by the cloud, pushed (`COUNTDOWN_SEEN`), PROVE it: opening the gift window (`Rewards`) while its clock runs hides the clock (HudV3 gift button and the WEAPONS tile tag, GiftClock) until the gift is ready ("GIFT!" shows again); opening the shop (`Events`) while the free-ULTRA clock runs removes the shop button's clock pill for that countdown (EventShop). **Check** whether any OTHER 2-minute countdown sits on the shop button or the gift (a deal, a starter pack) and treat it the same way. **Proof:** phone and PC captures: the clock, open the window, close it, the clock gone; the gift ready shows "GIFT!".
- **28 Nov night: "Make the first shot put you in first person: on a phone with a brand-new account I was asked to shoot a dummy, I shot, and did not go into first person."** Cause found (cloud) and fixed, pushed, PROVE it: `FirstShotFP.autoEnter` returned early while the first-visit guide (`FirstVisitGoal` in PlayerGui) was on screen, and that guide's step is "shoot a dummy". `FP_DURING_GUIDE` lets the shot go in. **Also check** that `st.window` is not true during the guide on a phone (a guide window counted as an open window would block it the same way). **Proof:** phone emulator, a fresh profile (clear the test player's data in Studio only): the first shot at the guide's dummy puts you in first person, the eye button takes you out; capture both.
- **28 Nov night (small, the cloud built them, pushed; PROVE them): "Make WEAPONS wiggle when you unlock a new weapon, on the phone and all; remove the ragdoll that cycles and park the bicycle in its bay; make Next say how many KOs you have in all and how many the next one needs in all."**
  - `WEAPON_WIGGLE` (HudV3): the WEAPONS square swings in short bursts after a new item lands in `Owned`, until it is opened (max 20 s). **Check the PC HUD too:** if the PC shows WEAPONS elsewhere (PokeController's tools slab or HudPlus's card), make that one wiggle the same way.
  - `CYCLIST = false`: no ragdoll rides the free bicycle; `BIKE_PARKED` keeps it upright in its bay.
  - `NEXT_TOTALS` (HudV3.drawNext): the Next pill reads "37 / 50 KOs" (your KOs in all / the next weapon's total). **Check every other place that shows the next goal** (HudPlus "NEXT: X 3/5", ProgressUI) and make them say the same.
  - **Proof:** captures on phone and PC: the wiggle after an unlock; the bicycle in its bay after 3 minutes; the Next pill's numbers matching the player's KOs and the weapon's unlock number.
  - **State (PC, 28 Nov): PART.** Cloud code pushed into Studio by length, Play clean. `WEAPON_WIGGLE` proven by measurement: after a new item in `Owned` the PC HUD's `HudV3.Root.Left.Weapons` card turned 13, 6, -11, -1, 8, 0, -6, 0, 3, 0 degrees over 0.5 s (the capture `weapon_wiggle` fell between two bursts). `CYCLIST` off works: the bicycle (LabBicycle) stands parked with no rider; the ragdoll seen riding is on the DIRT BIKE (LabBike, Mood=Ride), a separate feature: OWNER CHECK whether that rider should go too. `NEXT_TOTALS`, `FP_DURING_GUIDE` need an account without all weapons / a fresh profile: OWNER CHECK (phone). PC 28 Nov (8): FP_DURING_GUIDE checked in code: FIRST_SHOT_FP is off, so only `autoEnter` runs, and there the guide no longer blocks (`guidedBlocks`); `state().window` reads Controller.getCurrent(), not the guide. COUNTDOWN_SEEN and HOSPITAL_RIGHT need real taps (opening the gift window, the monitor after a real shot): the MCP's require gets its own module copy, so they cannot be staged from code: OWNER CHECK.
- **28 Nov night, TOP: "I shot one, and then it flies further and further away."** (Screenshot: a knocked-out body ("Neck: CRACKED", 0% health, KO) curled up high in the air over the plaza, rising away; a big white bone lies on the plaza floor below.) The same as the owner's earlier "punched one goes 20 m away and keeps going" (0.2), which the near-cap fix did not cover for a KO'd body.
  - **Reproduce first:** shoot a lab body to KO on the plaza; for 10 s log every 0.5 s its pelvis velocity, `RagdollState`, `Vital`, and every enabled force on it: the rig's lift/drive/balance, and ANY AlignPosition, LinearVelocity, VectorForce or BodyMover in the model (name and parent), plus who simulates it (`DummyControl.ownerOf`).
  - **HYPOTHESES (cloud, newest first):** (1) `V7_WELD`/V7_IDLE (cloud, 28 Nov, unproven): on the screen that SIMULATES the body, the mesh, the round head and props are now welded unanchored to its parts; check the body's assembly mass and center with V7_WELD off vs on; (2) a lift (AlignPosition) left enabled when the body went limp, pulling it to an old or far target (TELEPORT_LIFT_RESET, SETDOWN_FREE, the stand hold); (3) a machine or creature hold (GrabCarry, CreatureGrip, DropSpots) still attached; (4) the big white bone on the floor: what is it (an X-ray bone that fell off its limb? a dog treat?).
  - **Proof:** shoot 5 bodies to KO in different places: each falls and lies still within 2 s, never rises; capture series; and the white bone explained or gone.
  - **State (PC, 28 Nov): LEFT, not reproduced in 3 stagings.** (1) a lab body shot to KO through HitRequest (SMG, 14 shots): falls, lies at y 4.4-5.2, v 0.0 for 10 s; (2) the same with head/chest shots so the X-ray glow builds (36 bones): still, and the bones stay anchored by SmoothBody (0 free bones); (3) a KO body laid on OwnerPlazaTop: pelvis 0.92 above the floor, Unstick's `solidAt` false, v 0.0 until it got up. Checked and ruled out: a Lift/Balance left on (on the CLIENT, where the movers live, both are off from the KO frame), `Unstick` pushes (only fire when the pelvis box is inside an anchored part; never on the plaza floor), V7_WELD (RAGDOLL_V7 is off, its paths need `B.v7`), loose X-ray bones. Left suspect: a `Surprises` event lift (UFO beam +14 up, MoonGravity) running at that moment. Owner (28 Nov): NO event was on. A 4th staging: a KO inside a slow-motion bubble (a tagged SlowmoBubble, the real SlowMotion module): falls and lies still (v 0.0 after 1.2 s). Also read: `Unstick.deathGuard` pushes DOWN only; `PathSwap` adds no force; Bowling's curl needs a player at the lever. The big white bone on the floor is explained: it is the robot dog pet's toy bone at the spawn (capture hud_check), not part of a body. **PC 28 Nov (later): the likely cause FOUND and fixed (`LIFT_LEASH`).** Watching every body from the first frame of a Play: a STANDING body's lift (AlignPosition) pointed **247-311 studs** away and dragged it across the map at **42 studs/s** (the CALM_GUARD boot fling, every boot). Cause: a body the server parks (`Parked`: `ActiveRagdoll.update` skips it with `continue`) or a far one the phone LOD skips is not stepped, so when the server moves it (a set-down, PathSwap, Unstick, the vehicles' home move at boot) nothing moves its lift, and TELEPORT_LIFT_RESET / STAND_HOLD only run in its own steps. Now, before any skip, an upright unseated body whose lift is over 12 studs away (flat) gets it back under the pelvis, still. Proof (2 boots, measured): before 1 CALM_GUARD fling a boot and seconds of 42 studs/s; after: 0 CALM_GUARD lines and 0 errors in 60 s, 1 single fast frame, the leash caught 6 bodies. A KO body that gets up with such a stale lift is caught the same way. OWNER CHECK: tell me if a body ever flies off again. Earlier: Still LEFT: next try needs the owner's exact steps (which weapon, where on the plaza, how many shots, held or not) or a short clip.
- **28 Nov night: "You still lag a lot in general, on all devices."** MEASURE FIRST, then fix the 3 biggest costs, then measure again. No guessing.
  - **Measure (one 2-minute Play each: PC, phone emulator; with 1 player in the lab and 18 bodies):**
    1. client FPS and frame time; the MicroProfiler's top 10 labels (scripts, physics, render);
    2. server heartbeat (`Stats` HeartbeatTimeMs / server FPS) and its top scripts (the Script Performance window);
    3. network: data received KB/s and ping (`Stats` DataReceiveKbps): 18 physics bodies of ~16 parts each replicate all the time;
    4. render: draw calls, the count of parts and of lights with shadows (the map has ~63 lamps), particle emitters and Highlights;
    5. client memory on the phone.
  - **State (PC, 28 Nov): PART, measured on PC.** Server: 60 fps, worst frame 21 ms, HeartbeatTimeMs 0.5, physics 0.9 ms, sends 10 KB/s; StreamingEnabled on. Client (1 player in the lab, 18 bodies): frame 16.7 ms mean (vsync), p95 20.6, worst 36 ms; RenderCPU 7.4 ms; memory 2.6 GB (Studio). MicroProfiler (2 frames): worker threads mostly asleep; Render PrepareBound 3.5 + PreRender 2.9 ms, scripts ~4.5 ms (Script_Main 2.4, deferred 2.2), Heartbeat jobs ~3.3, Simulation ~2.2. World: 14,677 parts (1,559 unanchored), 206 lights (20 with shadows), 11 emitters, 0 highlights. The X-ray toggle was the one big spike (916 ms, now 50 ms: XRAY_LITE). The PC is not CPU-bound; the phone numbers need a REAL phone (the emulator runs on the PC CPU): OWNER CHECK, the FPS in the lab with 18 bodies and on the plaza.
  - **Suspects from the code (cloud, to check against the numbers):** 72 client modules hook a per-frame event (RenderStepped/Heartbeat); the server has 116 `while` loops and 20 per-frame hooks, many scanning every dummy every 0.25-0.5 s (Mourning, FirstAid, RagdollDirector, MapMachines per machine, LabCreatures, ...); the bodies' physics (4.6 ms measured); lamps casting shadows; the X-ray parts (entry above).
  - **Typical wins once measured:** fewer bodies SIMULATED at once (sleep the still ones, the server keeps far ones parked); one shared scan per tick for all systems instead of one per system; per-frame hooks only while their feature is on screen; lamps without shadows except a few; StreamingEnabled with a sensible radius if it is off; static props merged or anchored and CanTouch/CanQuery off.
  - **Targets:** phone 30+ FPS steady, PC 60, server heartbeat 55+, no hitch over 100 ms. Write the before and after numbers in the State; quality-score 9+.
- **28 Nov night, the owner approved the bone idea: "make it like that for ALL the bones, so it is like cracking chalk, and super satisfying".** This extends the two entries below (bones smashed shot by shot; X-ray lag). The spec:
  - **Every bone, not only the long ones:** upper arm, forearm (2 bones), hand, thigh, shin (2 bones), foot, the ribs, the spine, the pelvis, the shoulder blades and collarbones, the skull and jaw. Each a real MeshPart from Blender (quality gate), built once per body and reused (the X-ray lag entry).
  - **Like chalk cracking:** each hit on a bone = a hairline crack line first, then chips flaking off with a little white dust puff (a small ParticleEmitter burst, chalky white, 0.3 s), then a chunk breaking out, then the bone snapping in two with a gap. The pieces that break off fall a little inside the glass limb and rest there (the limb holds them; no flying bits). Matte ivory, no red, no meat (kid-safe, GORE stays off).
  - **Satisfying:** a crisp short "chalk crack" sound on each crack (a light snap that rises in pitch as the bone weakens; a deeper crunch on the final snap), a tiny camera kick on the snap, the bullet staying lodged where it hit; the damage stays until the body is revived.
  - **Every weapon and the fists:** heavier rounds and the bat crack more per hit (Bones.CLASS, BONES_RETUNE); the number of hits to a snap stays as tuned.
  - **Proof:** a capture series per bone group (an arm, a leg, the ribs, the skull) from the first hairline to the snap, PC and phone, the FPS with 4 bodies in X-ray, quality-score 9+; the questionnaire answer for "violence" stays mild (cartoon, no blood).
  - **State (PC, 28 Nov): PART.** Built without new uploads: `XRAY_CRACK_FX` (DummySkins.crackFx): each new hit on a limb showing in X-ray plays a dry crack (ProSoundEffects "Wood Break 5" 9120801906, kid-safe, no gore sound) rising in pitch as it weakens, and a puff of chalk-white dust at the newest hole; with XRAY_SHATTER the bone chips shot by shot. Proof: shots 4 and 5 on a thigh gave 2 dust puffs and 2 cracks (pitch 1.07, 1.14, playing); capture `xray_crack_fx` in the PHONE emulator (the thigh's bone through the leg, HUD "Left leg: CRACKED"). **Mesh bones DONE (owner's yes to the upload, 28 Nov):** 5 Blender bones (`art/models/bones/build_bones.py`, metaballs, 700-1,600 tris, renders `review/`): XLongBone 102963175532570, XHand 139163536108531, XFoot 81386693916435, XRibcage 106099987039905, XPelvis 115422304801337 (group assets), in ReplicatedStorage.XrayAssets. `XRAY_MESH_BONES`: a whole bone is one mesh, the ribcage and pelvis one mesh each; a shot bone keeps the chipping slices. X-ray on 7 bodies: 171 bone parts (108 meshes), was 1,554; toggle spikes 48-86 ms (as before: the spike is elsewhere); found: the toggle's refresh loop ran every body's showHurt in ONE frame; now 2 bodies a frame (XRAY_LITE): worst 39/55/32 ms over 3 toggles (was 48/86/50), mean 16.7 ms, 120 bone parts, 0 errors, steady 17.4 ms; 0 errors. Capture `xray_mesh_bones` (phone emulator: glass bodies with ribcage, spine and long bones). Left: the camera kick and a deeper final snap; the bone through a bent thigh.
- **28 Nov night: "X-ray is very laggy."** Measure first (MicroProfiler / script time with X-ray on: the toggle on 3-4 bodies, and a 3-shot limb glow), PC and phone.
  - HYPOTHESIS (cloud): `DummySkins.xrayBone` builds every bone from many small Parts (13 slices per long bone, two bones in a forearm or shin, splinters, knuckles; the torso skeleton with ribs and vertebrae: well over 100 Parts a body), each with its own WeldConstraint, and DESTROYS and REBUILDS them on every new hit; each glow adds an AlwaysOnTop `Highlight` (expensive, cap GLOW_MAX); with `V7_ON_AXIS` every piece is also a stuck item SmoothBody places. On the X-ray toggle this happens for several bodies at once.
  - Fix direction: ONE MeshPart per bone (Blender, the quality gate; the skull is already a mesh: XRAY_SKULL_MESH), built once per body and reused; a hit only adds a chip or a decal and a slug, never a rebuild; at most 1-2 Highlights on screen, or none (the glass skin already shows the bones); bones welded once (V7_WELD), never moved per frame. Prove the script time before and after, and FPS on a phone with X-ray on 4 bodies.
  - **State (PC, 28 Nov): PART, measured and cut.** Turning X-ray on (XRayWant hook) built **4,176** bone Parts at once (each with a weld): worst frame **916 ms**, mean 42 ms over 4 s. `Config.XRAY_LITE`: a run of whole slices is ONE cylinder (sliced only where shot), no finger/toe knuckles, 2 rods a rib, limbs built ~2 a frame (`nextBuildDelay`). After: **1,554** Parts on 7 bodies (222 a body), worst frame **50 ms**, mean 18 ms. Left: one MeshPart per bone (the chalk spec above), and the phone FPS with 4 bodies. Phone note (28 Nov, 7): the toggle already X-rays only the nearest 6 bodies on a phone (16 on PC, `XRAY_ALL_MAX`, within 80 studs), about 1,300 parts built ~2 limbs a frame, i.e. the same load as the PC measurement (7 bodies, worst frame 50 ms). The next real cut is the mesh bones (one MeshPart per bone).
- **28 Nov night: "You must SEE the bones being smashed: with X-ray off, 3 shots on a limb make its X-ray come on; if you keep shooting, you see those shots smash the bone, and you see the earlier shots in the limb before that."** (Screenshot: a lying body, right leg glowing after 12 hits "Right leg x4 +8", one pale whole bone and a small splinter, no bullets in the bone.)
  - HYPOTHESIS 1 (cloud): `DummySkins.xrayBone` clears every shot mark when `Config.GORE == false` ("the bone stays whole in X-ray", line ~455), so the bone is NEVER shot away; GORE is off for the age rating. Make a kid-safe cartoon shatter its own switch (for example `XRAY_SHATTER`: chips, cracks and gaps in the ivory bone, no red, no meat) that works with GORE off, and keep it mild for the questionnaire.
  - HYPOTHESIS 2: the limb glow (`limbGlow`) lasts `XRAY_TIME` and then the count starts again from 0 (`x.from = x.n`), so shots 4, 5, 6... on the same limb do not show. Each new hit on a glowing limb should redraw its bone with the new mark AND extend the glow, so you watch it break shot by shot.
  - HYPOTHESIS 3: the bullets in the bone (`XraySlug`) are made from the `BulletHole` children of the PHYSICS limb (`limb:GetChildren()`); if holes are parented elsewhere now (the skin piece, SmoothBody's stick), there are no slugs and no marks: check where holes are parented on a v6/v7 body.
  - Also: is it the bone of the limb that was hit, lying INSIDE the drawn limb (`V7_ON_AXIS`), from the side and the front.
  - **Proof:** a capture series on one thigh: shot 1-2 (holes on the skin, no X-ray), shot 3 (the leg glows: the bone with 3 bullets in it), shots 4-8 (each one a new chip, the bone visibly breaking, a gap at the end); PC and phone; quality-score 9+.
  - **State (PC, 28 Nov): PART.** Cause H1 and H2 confirmed in `DummySkins`: `GORE == false` cleared every mark (line ~455), and the 3 s end reset the count, a new hit did not extend it. Fix `Config.XRAY_SHATTER`: with GORE off the marks stay (gaps and chips in ivory, the shadow grey `CHIP`, never red; the D12 stage gap grey too), and each new hit on a showing limb moves its end on (`endLater`). H3 (holes on the physics limb) not yet checked. Capture series still owed: Studio's viewport went white in Play during the capture (render, not the code), retry next run. The mesh-bone chalk spec (entry above) is the next step. **PC 28 Nov (2nd try): capture FAILED.** Staged on a walking v6 body (LegProbe): 3 SMG shots at LeftUpperLeg (one registered as Belly), then 4 more on the leg: holes on the skin (capture xray_shot3), the HUD read "Left leg +1", but NO X-ray glow and 0 XrayBone parts. Cause found (3rd try): the STAGING, not the code: the server picks the zone from the shot's own line, and shots fired from behind the leg hit the kidney and liver (Wounds: LeftKidney, Liver, ...). Fired at the thigh from its outside: Wounds LeftThigh x3 -> the X-ray comes on (20 bone parts), and each new shot chips more off (26, 29, 37, 39 parts). **DONE on PC: capture `xray_shatter_leg3`** (the thigh's ivory bone through the leg, gaps and chips, no red; the HUD "Left leg x3"). Score 7.5/10: the bone reads as broken, but it pokes a little out of the drawn thigh when the leg is bent; phone not captured.
- **28 Nov, pre-launch static check by the cloud (owner asked):** all 542 .luau files parse; a lint pass (selene) over the game code found ONE real bug, fixed and pushed: SmoothBody `placeProps` used `V7_WELD`/`weldLocal` before they were defined (globals = nil), so held props were never welded under V7; the two are now defined above it. `NAV_BUMP_LOG` and `REMOVAL_LOG` (prints in live servers) set OFF for launch. Remotes outside Net (PurchaseChat, LabCreatures, MechArms) checked: server-to-client only or validated and rate-limited. No unknown Config keys used. **Prove in the preflight Play:** no errors; the paper in the hand.
- **LAUNCH BLOCKER until proven:** the TOP entry below (the skin may not follow the body under `RAGDOLL_V7`). Do not let the owner launch before its 10-minute on/off test is done and the walk, CPR and the paper look right.
- **28 Nov evening, TOP: "Bandages, plasters and wounds still show wrong. Still no animations: walking, CPR, everything. It must all be 10/10 and super realistic, since we cut gore for all ages."**
  - **The PC's own finding (0.14, c824e41) points at ONE cause for all of it:** on the newspaper carrier the physics right hand and its skin Bone were raised to the chest, but the DRAWN right arm hung straight down by the hip. So on that body the skin does NOT deform with the bones. If that is true for every v7 body, the owner sees bodies in their rest pose: no walk, no CPR, no gestures ("stiff"), props floating at the real hand, bandages and holes off the drawn limb. The complaints started after `RAGDOLL_V7` step 1 went on (28 Nov ~04:00).
  - **HYPOTHESIS (cloud, not proven):** with `RAGDOLL_V7`, `v7Attach` moves the 15 R15 Bones out of the skinned MeshPart onto the physics parts. Skinning may ignore Bones outside the MeshPart's own hierarchy (or lose them on a pooled mesh after `v7Detach`, or once V7_IDLE welds the mesh), so the mesh stays in its bind pose. The V7-1 spike captures (limp) may have been taken while drive() still wrote the bones.
  - **Do first (10 minutes, decides everything):** in one Play, take a walking body, a CPR giver and the newspaper carrier; capture them with `RAGDOLL_V7 = true`, then with `RAGDOLL_V7 = false` (V7_WELD and V7_IDLE follow it off). Also check with `lihfolk-lookup` what Roblox needs for a skinned MeshPart to follow Bones parented to other parts.
  - **PC 28 Nov (6), DECIDED: the hypothesis is TRUE; `RAGDOLL_V7 = false` (in the repo and Studio, Config 160810).**
    - **V7 on** (capture `paper_in_hand`): the newspaper carrier's physics hand and its skin Bone were raised to the chest, but the drawn arm hung by the hip. The skinned mesh does not follow Bones moved onto the physics parts: the bodies stand in their bind pose.
    - **V7 off, the same Play setup:**
      - capture `paper_v7_off`: the carrier walks with the paper IN its raised right hand, the legs mid-stride, the left arm swinging;
      - capture `walk_v7_off`: a walker with its round head on its neck;
      - capture `cpr_v7_off`: a CPR giver (`CPRFast`, staged with MournTest) kneeling with its arms out on the lying body. CPR is visible.
    - **Cost:** client CPU per frame 11.1 ms with V7 off against about 7 with V7 on (drive() runs again), still about 90 FPS on PC. Phones keep their 9 bodies.
    - V7_WELD and V7_IDLE only act under V7, so they are off with it. GAIT_CENTER (the walk clip's hip) works on either path.
    - **Bandages with V7 off:** 2 low wounds each on a standing body's left forearm and right shin gave 6 rings. Capture `wrap_v7_off`: white rings wrapped round the drawn forearm (the arm raised to its head, the hurt gesture) and round the shin, none floating.
    - **FINAL CHECK part 1 again, after all of this:** 0 script errors and 0 warnings from our scripts. The only asset error is the owner's avatar hat (81504106, not ours).
    - **Next:** cut the V7-off Lua cost (drive only near and visible bodies at full rate; far ones already run at FAR_RATE). Bandage rings on the V7-off path were proven earlier (WRAP_AXIS on the drawn axis, `wrap_axis3`).
    - If the limbs move with V7 off: **keep `RAGDOLL_V7 = false`** (the per-frame bone drive that worked before 28 Nov), fix what V7 was for (the head on the neck, holes and wraps on the drawn limb) on that path, and cut the Lua cost another way (drive only near and visible bodies, and drive by a few bones at a time far away). Prove the walk, the CPR and the paper in the hand with side captures.
    - If they do not move either way: the cause is elsewhere (the joint targets are not applied on this screen): measure `AnimationConstraint.Transform` on the simulating screen and the visible pose, and find the writer.
  - **Then 10/10 realism (the owner's bar):** walk and run from real clips with the feet planted, CPR (kneel, stacked hands, compressions you can see, the breaths), gestures, getting up; bandages wrapped round the drawn limb, plasters on the skin, bruises; each scored with quality-score 9+ and captured from the side and the front at 3 m, PC and phone.
- 28 Nov: cloud code pushed today and NOT yet proven (prove each, or revert it if it is wrong): `V7_WELD` + V7_IDLE (head/props/holes/mesh welded to the physics parts under V7; drive() only when something new), `SERVER_GAIT`, `WALK_LEAN_SMALL`, `BIKE_PARKED`, FREE plaque, `ONE_SPEEDO`, `REVERSE_TURN`. Details: archive items 0.14-0.16.
- 28 Nov: "Ragdolls still don't hold the phone; the head does not stay on the body when they walk; they lean forward; they have no walk animation" -> HYPOTHESIS: V7_WELD (above) for the head and phone; the rest is section 2.
- 28 Nov: "You can't see CPR, they are completely stiff, no animations" (screenshot: a body standing upright next to a lying one, "Here comes air!") -> bisect as in archive item 0.15, then section 2.3.
- 28 Nov: "Make it so you can reverse and turn at the same time; the bicycle makes no motor sound; not 2 speedometers; the bike must stay where it should" (screenshot: an empty bay with the plaque "BICYCLE SOON", a "0 km/h" panel and a round gauge) -> archive item 0.16.
- 28 Nov: "Ragdolls are still laggy; lag is our number 1 killer" -> measure first (MicroProfiler: client script time per body, physics time, the number of simulated bodies), PC and phone emulator; then section 2 and V7_IDLE.

## 4. OPEN ITEMS (everything else not DONE; details in the archive under the same number)
1. **0.13 / 0.17** walking sway lines: judge visually after section 2 (likely gone with animated bodies).
2. **1.5** too many ragdolls by you (PART), **2.5** SPAWN_V2 step 3: one population system.
3. **1.7** leaderboard scroll (prove with a scripted scroll; feel = owner check).
   - **PC 28 Nov (7): the real cause FOUND and fixed (`BOARD_SCROLL_ACTIVE`).** `WorldGuiPass` (the fix for the mouse being caught by world signs) makes every world GUI with no button or text box INACTIVE, and the boards hold only a ScrollingFrame, so it switched them off too: in Play all 4 boards read gui Active false, list Active false, although the server builds the list Active. Now a GUI with a ScrollingFrame counts as input (WorldGuiPass.hasInput), and BoardScroll.take sets the moved board and its lists Active. Play: all 4 boards gui true / list true, every other world GUI still inactive (0 active), 0 errors. The wheel and the finger drag stay an OWNER CHECK (the MCP's mouse does not reach the game view).
4. **1.8** T-rex and bear take the body in the mouth (PART).
   - **PC 28 Nov (6): DONE.** The bear was done earlier (archive 1.8, capture `bear_maul3`; DROPSPOT_STABLE).
   - **The T-rex, fixed here (`GRIP_CARRY`, CreatureGrip.grab):**
     - Staged: a body set in TRexGround, the gate opened through `ControlLever.Box.ControlPrompt` ("Open the gate"; the part named TRexLever carries no prompt).
     - Measured on the server: held still, the body hung 1 stud from the grip, the grip 3.8 from the mouth bone (MouthOffset). Mid-whip it flew 20-21 studs off the jaws. The cause: the head swings +-35 degrees in 0.17 s with the mouth 25 studs from the pivot (~90 studs/s), faster than the BallSocket to a teleported anchor can drag a body.
     - Now the held body gets the mouth's velocity while the mouth moves fast. Body to mouth over the whip: 3.6, 5.3, 4.7, 7.8, 4.6, 10.0 (max 11.2 at the toss; was 21.6).
     - Capture `rex_whip_carry` (PC): the body in the T-rex's jaws, purple blood flying.
   - Score 8.5: in the mouth, real bite wounds; the body sits a little in front of the teeth (MouthOffset).
5. **1.11** lag on a good PC (PART): with section 2 and V7_IDLE, measure again.
   - **PC 28 Nov (6), measured (V7_WELD/V7_IDLE on, 40 s into a Play, PC view):**
     - 18 bodies, all 18 simulated by the player's client, 0 asleep (LAGFREE_SLEEP only sleeps dead or knocked-out bodies lying still).
     - Client `RenderCPUFrameTime` averages 7.1 ms (max 9.8): room for well over 60 FPS.
     - Physics step 4.6 ms (max 5.3), heartbeat 1.3 ms, memory 2906 MB (Studio with the editor).
     - The earlier V7_WELD on/off comparison: CPU 5.7-7.4 against 6.5-7.6 ms.
   - **Phones:** Lab gives a phone 9 bodies (tablet 14, console 20, PC 18) and parks the far ones. 9 balancing bodies are about 2.3 ms of physics at PC speed, about 7-9 ms on a phone 3-4x slower: within a 30 FPS frame. Studio cannot measure a real phone, so FPS on a real phone is an OWNER CHECK.
   - The bigger lever stays V7-2: animated bodies, which need no balancing physics. See section 2's spike line.
6. **1.12** legs bug (LEFT): section 2.
7. **1.18** rocket pilot: prove the built pilot (steer, chase camera, the blast).
   - **PC 28 Nov (6): DONE (PC view).** The rocket prompt was fired from the client once its demo flight had ended (it waits while busy), and `PilotRocket` was set.
     - After 2.5 s of climb, 2 s of steering to the camera's right through the real `RocketSteer` remote moved the rocket 185 studs: 133 sideways, 129 up.
     - `RocketBoom` blew it up and the pilot was let go (`PilotRocket` nil).
     - Capture `rocket_boom2`: the blast in the sky, seen from the chase camera behind the rocket.
     - Steering with the real WASD keys or the stick is an OWNER CHECK (the MCP's keys do not reach the game).
8. **1.22, 2.1** owner checks: stage them (archive "HOW TO STAGE").
   - **1.22: works by data** (archive 1.22: the angry friend came to 2 studs, punched, health 100 -> 77).
   - **2.1, PC 28 Nov (6): "never behind a bench" TICKED by code and data; the hide itself LEFT after 2 staged tries.**
     - Personas `hide` (HIDE_TALL_COVER) takes cover only if it is taller than the body's head, at least 1.5 studs thick both ways, and never a part or model named bench.
     - Staged twice by the spawn: shots through HitRequest next to a free Scared body. The first try had no panic, because the 4 reactors a sound allows went to others. The second (8 shots 0.7 s apart) made it panic (`PanicUntil` set), but no Peek followed in 14 s.
     - Within 22 studs of each Scared body there were 0-1 parts that pass the new cover rule, so it stays in the open, never behind a bench.
     - Capture `scared_hide2`: the spawn after the panic, no ragdoll crouched behind a bench.
     - The bench SITTING (BenchService seat height on v6) is not checked.
9. **2.3** bones break by weapon and hits, seen in X-ray (PART).
10. **2.6** the remaining killers' own deaths (whale, slingshot, the animals); **2.7** the remaining plain-part models.
   - **2.6, PC 28 Nov (6): the shark DONE (`SHARK_REAL_BODY`, LabCreatures BUILD.Whale).**
     - Cause: the body was HIDDEN (`hideBody`) while the shark thrashed, so the bite showed nothing.
     - Now the real body is pinned round its chest in the shark's jaws (anchored, pose kept, pulled in 0.8) and carried with the shark each step of the thrash, then let go over the tank. The pins use SpiderPin, so the failure path frees them.
     - Staged twice: a client-simulated body held on the tank's trigger was taken (`InMachine = Whale`), pinned, never hidden.
     - Capture `shark_jaws2`: the shark bursting out of the water with the crash-test body in its jaws.
     - Score 8: it reads as a bite; the body sits half inside the snout (the jaw point is estimated from the shark's length).
   - The slingshot and the other animals already throw or grip the real body (the earlier 2.6 work: CHICKEN_GRIP, FROG_TONGUE_JOINT, MOLE_DRAG, PLANT_LIFT, WASHER, the bear and the T-rex).
11. **DOG3** the new German Shepherd into the game (last).
12. **The OWNER REQUEST LEDGER** (below): every line not yet ticked.

### 4.3 Clean-up rule (every run, after the items)
Pick the 10 oldest switches that are ON and proven: delete their OFF paths (keep the behaviour), so the code gets simpler every run. Log them in NOW.md.
- **PC 28 Nov (6): 5 done** (the ones with a plain `if not Config.X then return end` gate and one use): BRICK_WALL, DROP_SCORE, PERSONAS, PICK_OUT and NPC_COMMANDS lost their off paths.
  - Play: 0 errors; all 18 bodies got a Persona; the NpcCommand remote exists; the brick wall is built.
  - The next 5 need their client branches folded in too (GOLDEN_RUN in FirstTwo, BOWLING, BOO_MASK, CRUDE_HUMOR, MAP_ACTIVITIES); they are for the next run.
  - Studio's PickOut lacked only the file's last newline (8060 against 8061), so the content is the same.
- **PC 28 Nov (7): 5 more done:** GOLDEN_RUN (GoldenRun.start, FirstTwo's countdown block now `do`), BOWLING (Bowling.build), BOO_MASK (BooMask.start, BooButton.start), CRUDE_HUMOR (CrudeHumor.start, Toys' FartGun block now `do`), MAP_ACTIVITIES (MapActivities.wire/start, T93's off line). The Config lines stay (as last run). Play: 0 script errors; the Bowl prompt, the FartGun toy and the Boo remote all there.


## HOW TO PROVE THINGS THE MCP CANNOT CLICK (learned 28 Nov: the MCP's mouse does not reach the game view)
- **Drive it from code during Play** (the command bar or a temporary test script, removed after):
  - fire the REAL remote the button fires (for example the Session "Try" remote, `Net.event(...)`);
  - or call the module function the input calls (for example `TimeDial.quick(0.5)`, `FirstPerson.toggle()`);
  - then read the state (attributes, positions, CFrames) AND take the capture.
- **Phone:** if the MCP can switch Studio's device emulator, capture in it. If it cannot, say so once, and for touch-only items read the touch layout from code (`HudSlots.context(true, false)` with a 390 x 844 viewport) and put the item under "OWNER CHECK: phone" in the final list.
- **Feel items** (scrolling with a real wheel or finger, steering, pinch, how smooth it feels): build them, prove what code can prove, mark them `OWNER CHECK` and list them first in the final test list. Never write DONE for a feel item.

## HOW TO STAGE WHAT DOES NOT HAPPEN BY ITSELF (instead of "OWNER CHECK: could not be staged")
- **A bandage:** wounds make the wrap, from 2 wounds on one arm or leg of a LIVING body (DummySkins `showHurt`: `count >= 2`, and fewer than 3 shots on that piece). On the server: `VitalsService.wound(model, model.LeftLowerArm, model.LeftLowerArm.Position, nil, 0.3)` twice (low power so it lives); same for a shin and the head. Then capture.
- **A plaster:** `ActiveRagdoll.addPlaster(model.RightLowerLeg)` on the server (the screen draws PLASTER_SKIN on it), or break a bone with Bones.hit until BreakReq.
- **CPR / mourning by a bench:** spawn a body 2 studs from a bench, kill it, and put a friend 6 studs away; set the mourning chance to 1 for the test (read Mourning: its job start, or a temporary Config value), then set it back.
- **The angry friend:** `Mourning.provoke(model, player, near)` on a body by the player.
- **A ragdoll sitting on a bench:** BenchService's seat booking, called for a body next to a bench.
- **Anything with a random chance or a timer:** set the chance to 1 or the timer to 1 s for the test, then back. Write in the State what you set.

## SMOKE ROUND (after EACH batch: about 3 minutes, catches what one item broke in another)
One Play, then all 15, with a capture each and errors read from the output:
1. Spawn: no error in the output.
2. Shoot a ragdoll 5 times: holes and blood, and it falls.
3. Grab one and drop it into the nearest machine: the DROP HERE sign, and the machine takes it.
4. Drop a ragdoll on the gyro pad: it rides in the seat (no TRY any more: 0.4).
5. X-ray on and off.
6. Ride the bicycle 10 s.
7. First person in and out (V).
8. Stand 30 s at the spawn: count the ragdolls within 45 studs.
9. A standing ragdoll from the side (upright).
10. FPS at the spawn.
11. Punch a ragdoll and walk after it 10 s: it never moves away from you (0.2).
12. Read the output: every `[CALM_GUARD]` line is a bug with its cause named; fix it (0.1).
13. X-ray on: shoot an arm and a leg: the bones lie inside the limbs (0.7).
14. A bandaged forearm, a plaster, the newspaper carrier: all on the drawn body, standing and lying (0.11, 0.12).
15. Read the output for `[SWAY]` lines (0.13).

If any step fails, fix it before the next batch: it is a regression from this batch.

## OWNER REQUEST LEDGER (26-28 Nov): every request the owner made, so nothing is skipped
The owner said things were skipped. This is the full list from the chat since 26 Nov. For each line, during the run: find where it stands (item, switch) and VERIFY it with one capture. If it works: tick it with the capture's line. If it does not, or it was never built: build it (behind a switch, cause found first) and prove it. Lines marked **NEW** were in no plan before 28 Nov.
- Ragdolls and physics:
  - stand still without jitter; walk upright (no leaning back, no "bodybuilder" elbows); legs never flicker on turns; heads stay on the neck walking (1.3, 1.10, 1.12, V7-2);
  - fall realistically by shots, blood loss; get up, fail to get up (V7 doc 3.2);
  - never walk into things or each other; never stuck in hedges or walls (**NEW check**: a 60 s capture at a busy spot); **PART 28 Nov late, `WALK_GIVE_UP`:** measured 60 s, every walker: 5 of 12 stood still while Walking for 1-34 s (against a bench and a bin 34 s, a lamp post 24 s), the detour swapping sides for ever (ActiveRagdoll). Now no step closer for 6 s = it gives the goal up and stands. After: 3 of 11, 1-12 s. Left: the lab may send it to the same blocked goal again;
  - pick the bullets out after waking up (only the shots stay, no injuries);
  - bones break by weapon and number of hits, belly and back bones too, the bullet visible in the bone where it hit (2.3);
  - the angry friend shoves 1-3 times and punches the player (1.22);
  - at most 2-3 holes drip, the newest; a purple splash per hit; holes fade after 4 shots; **TICKED 28 Nov late:** 6 shots on one body left 4 holes, all 4 sharp (decal transparency 0), the older ones gone (HOLES_KEEP 4); the drips come only from the newest 3 holes (2 on phones) for 8 s by code (DRIPS_V2, BloodFx `dripHoles(model, 3, 8)`);
  - thicker bodies, real hands (fingers), no black or purple stripes, neck not too big;
  - no frozen bodies in the air when they die (1.23); **TICKED 28 Nov late:** 4 bodies shot dead, tracked 3 s: highest 0.9-2.2 studs over the ground, 0 frames still in the air (NO_DEATH_FREEZE);
  - ragdolls at every machine, 3 alive near you, a runner comes when there are 2 (SPAWN_V2);
  - nobody disappears in your view (0.2, SPAWN_V2). **TICKED 28 Nov late:** 30 s at the spawn, every body within 60 studs in view tracked: 0 vanished;
- Machines and creatures:
  - DROP HERE the right size, one machine at a time (1.19);
  - carried ragdolls never sent to the top of the tower or machines (1.19 CARRY_FLOOR_RAY);
  - T-rex and bear really take the ragdoll in the mouth; the bear's DROP HERE in front of its mouth (1.8);
  - every killer its own creative death (2.6) and good idle animations (Blender is on);
  - the stretcher stretches limbs long, lets go, the long limb shrinks back over 30 s (**verify**);
  - the cannon: the ragdoll goes INTO the cannon, the plate never launches the player; the cannonball spot where you lay a ragdoll works (**NEW check**);
  - bowling: the ragdoll curls up fast and flies into the pins (the hook);
  - the washer: in and out through the door (0.6);
  - boxing: drop one in, an opponent runs in, they fight to the death; 2 ragdolls start a fight within 15 s of joining (**verify** BOXING_V2); **PART 28 Nov late, `BOX_EARLY`:** measured the first punch 35.1 s after the character spawned. Causes: an 8-15 s wait, the first fighter's walk (~94 studs) and the opponent's walk; and at PlayerAdded the character did not exist yet, so a shorter wait found no root and gave up for good. Now: it waits for the character, then 2-4 s, retries every 2 s for 20 s if no body stands yet, and the first fighter starts in its corner. First punch 21.5 s, then 15.2 s after spawn (it varies with the opponent's run). Teleporting the opponent too broke the fight (no fight in 40 s), so that was taken out again;
  - the shark tank: the shark is in the water, not in the concrete; **shark-in-water TICKED 28 Nov late:** the shark's whole bounding box (6.4 x 7.8 x 16.8) lies inside the aquarium's part water AquaWaterV2 (39.4 x 12.5 x 25.4, AQUA_PARTS), its centre at mid-depth (-0.2 studs), bobbing 7.7-8.1 over 6 s; no solid part at its centre; a thrown ragdoll swims or drowns; the water is visible through the glass but not drawn through it (**NEW check**);
  - the cave: a real hill and entrance, no black flat wall, no puddle over the land (**verify** caveV2);
  - the chicken is not by the spawn; something that hooks people is (**NEW check**); **chicken TICKED 28 Nov late:** the only chicken is Lab1.CreatureYard.Chicken, 270 studs from the player; "something that hooks people" by the spawn not checked;
  - the slide ("rutsjebanen"): the problem in the owner's capture of 26 Nov (**NEW check**: ride it, fix what breaks);
  - the wall: brick by brick with gravity, a car breaks it, it resets after 10-15 s; concrete walls and crates too.
- Map:
  - no building inside a hill (0.8); paths connect to things; nothing on the paths (lamps, props); the aquarium not half in a wall or the spawn;
  - trees: you can walk through them; none in front of the weapon range's door (**NEW check**); **walk-through TICKED 28 Nov late:** 111 tree, palm and leaf parts in the Playground, 0 with CanCollide; the range door not checked;
  - the stairs work indoors too; the path wall has an opening;
  - the water button removed, the water always on (**verify**); **TICKED 28 Nov late:** no prompt or sign with "water" in the world, 12 water parts present;
  - the flower beds are real beds, not flickering circles (**NEW check**);
  - the parking lot: each vehicle straight over its plaque (1.19); **TICKED 28 Nov late:** capture `ledger_parking` from above: bicycle, Silvia, truck, tank, go-kart, police, monster truck, bulldozer and fire truck in a row, each straight in its bay over its plaque, all upright (1.00);
  - no orange boxes; banners clear of the arch; the plant faces the path (1.14-1.16).
- Vehicles:
  - you are never kicked out of a car while driving (**NEW check**); launch pads launch cars (`PAD_CARS`); vehicles never poke through things (wheelchairs through the ground);
  - the bicycle: you face forward, never fly over it, no car sound; riders sit right (1.6); the motorbike never stuck (1.24);
  - the 5 vehicle passes prompt the right ids (1.19).
- UI and phone:
  - phone first; the hotbar small until tapped; no keybind letters on the phone (J on the gift); no "Multipla"; REVIVE centred over Shop and Weapon; icons centred, no overlap; no 3D turning icons (1.20);
  - notices centred and clean (1.21); no floating words anywhere (1.24);
  - first person on a weapon pick and a shot; V leaves it even holding a weapon; the eye button on the phone (1.2);
  - the time dial chips work (not stuck on 2x); build mode has a DONE button on every device (1.19);
  - leaderboards: scroll to top 20, face the right way, no text over them, the owner kept off them;
  - X-ray: the key on PC, the button on the phone only; a limb glows only after 3 shots in a row on it, fades after 2 s over 1 s; toggled on it stays (2.4, 0.7).
- Other: funnels follow the new map; every event fits the new map (nobody feels scammed).
- **Ledger checks, PC 28 Nov (8):**
  - "bones break by weapon and number of hits ... the bullet visible in the bone": TICKED on PC (XRAY_SHATTER + XRAY_CRACK_FX, captures `xray_shatter_leg3`, `xray_crack_fx` (phone emulator)); whole bones are now Blender meshes (`xray_mesh_bones`).
  - "X-ray: a limb glows only after 3 shots in a row on it": TICKED (3 thigh hits from the side: glow and bones at the 3rd; shots from behind count as the kidney, by the server's zone ray).
  - "leaderboards: scroll": the cause FIXED (WorldGuiPass made them inactive; BOARD_SCROLL_ACTIVE); the wheel and finger: OWNER CHECK.
  - "no Multipla": TICKED again (capture `busy_spot_60s` in the emulator as a pure touch phone: "Online").
  - "no frozen bodies in the air when they die" / flying bodies: LIFT_LEASH + LIMP_GUARD (2 boots 0 flings; a stray force caught at 1.1 s).
  - "never walk into things or each other; never stuck": TICKED again (60 s, 9 bodies, 0 walked in place 5+ s; capture `busy_spot_60s`).
  - "the chicken is not by the spawn": TICKED again (293 studs).
- **Ledger checks, PC 28 Nov (Play, phone emulator):**
  - **"the chicken is not by the spawn": TICKED.** Trigger distances from the player's spawn point:
    - the chicken is 293 studs away;
    - nearest are the shark/whale pool (83, 84), the mole (113), the plant (121) and the bear (152).
  - **"no trees in front of the weapon range's door": TICKED.**
    - 0 trees within 12 studs of any of the range's 4 faces.
    - Capture `range_door_trees`: the WEAPON TESTING front from 45 studs, the doorway and sign free, open grass.
  - **"the shark is in the water, not in the concrete": TICKED by data.**
    - The PoolWhale's centre is inside `PoolWaterVolume`.
    - Capture `shark_tank`: the pool full of water inside its concrete rim. The whale is under the surface, not seen from this angle.
    - It is an open pool, not a glass tank, so the "water through the glass" line does not apply.
  - **"the flower beds are real beds, not flickering circles": FIXED (`JUNCTION_ONCE`, LabOwnerMap `ground`).**
    - There are no flower beds left on the owner map; the only round shapes on the ground are the paved road junction discs.
    - Cause: roads share end points, and each road laid its own disc at every point, so 8 of the 16 discs lay on another disc at exactly the same height and flickered (z-fighting).
    - Now there is one disc a point (the widest): 12 discs, 0 on another.
    - Capture `junction_once`: a junction by the spawn, clean and even.
  - **"never walk into things or each other; never stuck in hedges or walls": TICKED (a 60 s check).**
    - Every walking body was sampled every 6 s for 60 s; stuck means moving under 1 stud while its Home was over 5 studs away.
    - Result: 1 stuck once, by the spawn plaza's edge, and the next sample had it standing 2.7 studs from its Home.
    - Capture `busy_spot`: the spawn plaza and the bowling lane from above, the bodies apart, none in a wall.
  - **"the cannon: the ragdoll goes INTO the cannon, the plate never launches the player": TICKED.**
    - Launch plate: `CANNON_MUZZLE_LOAD` leaves no plate; the old pad is invisible and has no touch.
    - Loading (`CANNON_HOPPER`): a body the player let go over the funnel slid down it, was hidden in the barrel, and fired at 173 studs/s, flying 157 studs. The player stayed put.
    - Capture `cannon_hopper`: the cannon with its striped funnel.
    - **Staging lesson:** do NOT call `DummyControl.setOwner` from execute_luau (it is a copy). The live module still thinks the client owns the body, so the cannon's push went to the client while the server owned the physics, and the body stuck in the barrel. Move a client-simulated body from the CLIENT instead, with `Held` set on the server.
  - **"the slide: ride it, fix what breaks": TICKED, nothing broke.** SLIDE_V2 is one chute of 23 SlideBed pieces from the tower roof (y 52) to the ground (y 1).
    - The player, set at the top and walked piece to piece at walking speed, reached the bottom (piece 23) in 3.7 s, with no stop longer than 0 s and no fall off.
    - Capture `slide_top`: the chute leaving the roof edge by the SLIDE sign.
    - Capture `slide_ride`: the player half way down the green chute.
    - Note for proofs: `Humanoid:Move` from execute_luau does nothing (the game's control code resets it each frame); drive the root's velocity instead.
  - **"you are never kicked out of a car while driving": TICKED.**
    - Under CAR_STAY a driven car counts as "off" only when it falls out of the world or is over 700 studs from its home. The farthest map corner from any vehicle's home is 565 studs (FireTruck), so the map never reaches that edge.
    - Test: the player sat in LabCar, which was moved 484 studs to the farthest corner, and after 4 s was still its driver.
    - Capture `car_far_corner`: the driver HUD (speedometer, gear N, INSIDE) at the map's far corner.
  - **"no Multipla": a Studio artifact, not a phone bug.** The caption reads "Online" when the player's `Device` is phone or tablet.
    - After the MCP sent key presses, Studio's emulator reported a keyboard too (`TouchEnabled` and `KeyboardEnabled`), so `Device` became "pc" and the caption "Multiplayer", cut to "Multipla" in the narrow phone layout.
    - A real phone has no keyboard: "phone", "Online" (as in this run's earlier captures).
  - **"the water button removed, the water always on": TICKED.** There is no part named like a water button or switch and no ProximityPrompt about water on the whole map. The pool shows its water at once (capture `shark_tank`, earlier in this list).
  - **"the cave: a real hill and entrance, no black flat wall, no puddle over the land": TICKED.** CAVE_V2 is on (CaveDark, CaveRoot x5, CaveLog, CaveStump, CaveEye x2).
    - Capture `bear_cave2`, from the bear's yard: a grassy rock hill with a dark arched opening, rocks and a log in front, the bear before it, no flat black wall, no puddle.
  - **"boxing: 2 ragdolls start a fight" (BOXING_V2): SEEN running.** At the start 2 bodies were already boxing; capture `boxing_v2` shows the two in guard, close, in the middle of the ring.
    - A third body dropped in did not join: one fight at a time, by design. So the "drop ONE in, an opponent runs in" path was not staged separately this run.
  - **"the stretcher ...": FIXED by the cloud's STRETCH_HOLD_DOWN, PROVEN PC 28 Nov (4).**
    - Staged the same way: the body locked, kept lying (Ragdoll); after "Pull all four" its limbs were at K 2.05 within 9 s. Capture `stretch_long2`: the body lying in the machine, its limbs pulled out.
    - After Release, K per 4 s: 2.10 held until 28 s, then 1.68, 1.19 and 1.00 at 40 s. That is the 30 s hold and the 10 s shrink back.
  - **"the stretcher stretches limbs long, lets go, the long limb shrinks back": (earlier state)**
    - The code path reads right: after the release a limb holds 30 s (`HOLD_LONG`), then shrinks over 10 s (`SHRINK`, eased); the owner asked for 30 s.
    - Staged in Play: a client-simulated body let go on DropSpot_Stretch (`Held` set on the server) was locked (`InMachine = Stretch`, 4 springs on), then "Pull all four" was fired from the client next to it.
    - After 10 s every limb's `StretchK` was still 1.00. Capture `stretch_long`: the body STANDING upright in the middle of the machine, its cables on, saying "Just stretching my legs".
    - Likely cause: the trunk is not held down and lifted (HOLD/LIFT) while the standing balance keeps the body upright, so the body walks with the claws and the joint-to-claw distance never grows. Or `may(player)` / phase refused the press; there is no log line to tell which.
    - NEXT (cloud): a `[Stretch]` debug line for phase, pulling and K each second, and make sure a locked body is put in `Ragdoll` state (lying, held at LIFT) before the arms pull.
    - Try 1 was spoiled by me: I fired every prompt, Release included.
  - **"the wall: brick by brick with gravity, it resets after 10-15 s": FIXED (`WALL_FAST_RESET`, BrickWall).**
    - Cause: the wall rebuilt 45 s after the last hit (`REBUILD = 45`), and its loose bricks faded after 30 s.
    - Now: rebuild at 12 s, fade at 10 s.
    - In Play a body thrown into it at 90 studs/s 3 times broke it from 4 panels into 60 parts.
      - Capture `wall_broken`: bricks out, a stepped hole.
      - It was whole again (4 panels) about 13 s after the last hit; capture `wall_rebuilt`: the wall smooth again from the same spot.
    - Not checked: concrete walls and crates.
  - **"bowling: the ragdoll curls up fast and flies into the pins": TICKED.**
    - Staged: a client-simulated body set on DropSpot_Bowling, then the "Bowl!" lever pulled from the client.
    - It curled at once (`Curl`) and rolled down the lane. Capture `bowling_roll2`: the curled body on the lane right before the pins.
    - 4 s later 5 of the 10 pins lay down. Capture `bowling_pins`: the pins scattered at the lane's end.
  - **"the time dial chips work (not stuck on 2x)": OWNER CHECK.** The MCP cannot press the chips (clicks and keys do not reach the game view in the emulator), and `require(TimeDial)` from execute_luau is a copy.

## FINAL RELEASE CHECK (the LAST thing in every /klar run, after every batch and the ledger; the phase E publish waits until it passes)
The owner releases after this. It checks what matters on EVERY device, and anything it finds is FIXED in the same run (then the check is run again), not listed for later.

**0. Before it: cloud items from 28 Nov to prove first** (pushed, need a Play):
- `MOURN_RETRY` + `CPR_CLEAR` ground fix (0.9): stage with `MournTest = true` on the body to be killed, friends 6 studs off: a friend comes, kneels on the free side of a bench, CPR. Cause found: the pass looked once, at the death, while the friends were still FirstAid helpers; and the kneel box counted the ground slab as an obstacle.
- `WRAP_ON_SKIN` (WRAP_AXIS, 0.11): stage 2 low wounds on a living forearm (see How to stage): the ring goes ROUND the drawn forearm, its axis along the arm; the head wrap round the round head.
- `STRETCH_HOLD_DOWN` (stretcher): stage it again; read the `[Stretch]` lines (phase, state, owner, each arm's K): the body lies, K grows to 1.5+ while pulling, then shrinks after 30 s.
- `WALK_SMOOTH` (0.13): 5 min Play, the `[SWAY]` lines for Walking must be gone or rare (amp under 2). The bike rider (`mood=Ride`): if it still sways, weld the rider's pelvis to the saddle for the ride (one assembly, RAGDOLL_V7.md 3.5) behind `BIKE_RIDER_WELD`.
  - **PC 28 Nov (4), 5 min Play with WALK_SMOOTH: NOT met, the numbers for the cloud.**
    - 0 errors, 0 `[CALM_GUARD]` flings, 0 Ride lines.
    - 2 Standing SWAY lines: amp 2.3-2.6, one of them a boxer.
    - About 26 Walking SWAY lines in 5 min: amp 1.3-5.9 (most 1.6-3.2), headTurn 8-133, drive 2.6-12.6. Before WALK_SMOOTH: amp 2.4-3.9, headTurn 50-151. So the turns are smaller, but the side speed is about the same.
    - The probe counts any side-speed sign flip over 0.6 studs/s. A walking body shifts its weight left and right on every step (2+ a second), so a normal gait alone reaches flips >= 3 in 1 s.
    - NEXT (cloud): measure Walking against the step rhythm (e.g. only side speed over 2.5 studs/s, or flips faster than the step rate), or find why the side speed reaches 2-3 studs/s (the hip swing of the balancing walk).

**1. Clean start (each device: PC, phone emulator, tablet emulator, console emulator if the MCP has it):**
- one Play: 0 errors and 0 warnings from our scripts in the output (read it all; fix every one);
- time from join to playable, and FPS at the spawn (phone at least 30, PC at least 60);
- the first 60 s as a new player: what shows, nothing overlaps, nothing cut off, no keyboard letters on touch.

**2. The core loop, every device (one capture each):**
- shoot a ragdoll: holes on the skin (arm, leg, chest, head), purple blood, it reacts and falls;
- X-ray: limb glow after 3 shots, the toggle, bones inside the limbs;
- grab and carry, drop into 5 different machines (DROP HERE, each takes it, no old block ragdoll anywhere, no floating text);
- first person in and out, weapons switch, the hotbar on the phone;
- a vehicle: get in, drive 20 s, a launch pad, get out;
- the gyro, the press, the spider, the washer, the bowling;
- ragdolls near you: at most the cap, none walking off in view, none flying, none swaying (read `[CALM_GUARD]`/`[SWAY]`: 0 lines in 5 minutes).

**3. Money (no real purchase; Studio test purchases only):**
- every pass and product shown prompts the right id (Shop.luau, Events.luau, the 5 vehicle passes, GOD MODE 2093692966);
- PassLint clean; no id 0 visible; the shop opens on phone and PC.

**4. Saving:** join, earn something, leave, join again (Studio with API access): it is kept. Never write to live DataStores beyond the game's own saving.

**5. Release switches:** `SWAY_PROBE = false`, `STRETCH_LOG = false`, `PHYSICS_PROBE` false, no test hooks or test bodies left in Workspace, `RunSelfTest`/`SessionStudio`/`StudioFresh` off, `Config.Version` bumped and `Shop.WHATS_NEW[1]` matching (RELEASE.md section 1). `CALM_GUARD` stays ON (it is a safety net).

**6. Then:** commit, push, save the place, the phase E PUBLISH GATE and publish (both places, never restart servers), and in the final message the maturity questionnaire if not done.

**If anything in 1-5 fails: fix it now (cause first), and run the failed part again. The run does not end with a failing check.**

**PC 28 Nov (7), FINAL RELEASE CHECK on PC:** 1. clean start: 0.80.0, 0 errors; 1 warning `[ClientBoot] EventShop is slow` (Studio only: client and server boot together, so `EventBuy` comes late; on a live server it exists before a player joins); PC 60 FPS. 3. money: PassLint clean, 0 id 0 in Shop, Purchases ready. 4. saving: the KOs carried over every Play (10416 -> 10573). 5. release switches: SWAY_PROBE, STRETCH_LOG, PHYSICS_PROBE, XRAY_TEST_HOOK, LEG_JITTER_LOG, NAV_BUMP_LOG, REMOVAL_LOG all false; RunSelfTest false; no test bodies in Workspace; Version 0.80.0 = WHATS_NEW[1]. 2. core loop: this run's captures (holes on skin, X-ray shatter, the dog, the wiggle); machines/vehicles not re-run. Phone/tablet emulator: NOT run (the MCP cannot switch the emulator here): OWNER CHECK on a real phone.

**PC 28 Nov (7), phone emulator round (Studio switched to a 750x381 phone):** the emulator reports touch AND keyboard, so every `TouchEnabled and not KeyboardEnabled` branch takes the PC path there (BodyCardArrow shown over RAGDOLL, the launcher reads "Multiplayer"): on a real phone PhoneClean hides the arrow and MP_SHORT_LABEL reads "Online". A REAL cut found and fixed: the sandbox buttons "1ST PERSON", "SLOW-MO", "REVIVE ALL" read TextFits false (26 px of the 69 px went to the key chip): `HUD_WRAP_LABELS` (HudPlus) lets the word wrap and gives touch the chip's room; with the touch padding all 4 fit (capture `hud_wrap_phone`).

**PC 28 Nov (7), COUNCIL (standard: Player Advocate, Systems Engineer, Skeptic, blind, same pack): all three SHIP AFTER FIXES.** Scores (kids on phones / stability / phone perf / hygiene): 5/7/4/9, 5/6/3/8, 4/5/3/8. Shared fixes: (1) a real phone/tablet session: FPS, the X-ray toggle spike, the board finger scroll, every button tappable (OWNER); (2) re-test vehicles and machines after LIFT_LEASH: DONE here: the dirt-bike rider stayed 1.7 studs from the bike while it drove 78 studs; the bowling lever curled and rolled a body (14 studs/s), a pin fell, no leash on it; (3) a safety net for a body that still flies off (a speed/distance guard for limp bodies) and freezing cloud pushes before the release build. (3) the safety net DONE: `LIMP_GUARD` (ActiveRagdoll.limpGuard): a limp body that keeps rising over 1 s with no hit/push gets every mover on it switched off and stops, and prints `[LIMP_GUARD]` naming the mover. Staged: a KO body given a stray VectorForce (1.6x its weight) rose 68 studs, was caught at 1.1 s, fell back and lay still; the log named `VectorForce:StrayLift@LowerTorso`. 80 s of normal play: 0 other LIMP_GUARD lines, 0 CALM_GUARD, 0 errors. Not done: (1) the real phone (owner) and freezing cloud pushes before the release build (owner's call).

**PC 28 Nov (6), COUNCIL (standard tier: Player Advocate, Systems Engineer, Skeptic, blind, same evidence pack):** all three said **ship AFTER fixes** (not now, no hold). Confidence medium.

| | Ship now | After fixes | Hold |
|---|---|---|---|
| Kids on phones | 3-5 | 7-8 | 3-5 |
| Stability | 3-6 | 7-8 | 5-6 |
| Phone performance | 3-4 | 6-7 | 4-5 |
| Hygiene | 7-8 | 8-9 | 6-8 |

The same 3 fixes from all seats:
1. **Real-phone FPS** with 9 bodies and V7 off; if it is under about 30, lower the phone cap to 5-6.
2. **A hand test of the paths automation cannot press:** grab and carry, the shop and a purchase prompt, the time dial, swimming, steering, first person on a weapon pick; plus a save, leave and rejoin.
3. **The pool-rim fling** (one CALM_GUARD line, a walker at PoolRim/Bench by the RagdollBowling watch spot) and the sway log noise (SWAY_PROBE is now off).

The Skeptic's point was taken: the proofs from the V7-on day are stale. With V7 off, the walk, CPR, the held paper, heads, bandages and holes are re-captured (`paper_v7_off`, `walk_v7_off`, `cpr_v7_off`, `wrap_v7_off`, `holes_v7_off`: a hole on the upper arm's skin, purple blood, "Chest (Rib): BROKEN"). Items 1 and 2 need the owner's phone and hands. Item 3's fling cause is not yet found, so it stays open for the next run.

**PC 28 Nov (4), FINAL RELEASE CHECK run (v1467):**
- **0. The cloud items:** MOURN_RETRY, WRAP_AXIS and STRETCH_HOLD_DOWN are PROVEN (see 0.9, 0.11 and the ledger). WALK_SMOOTH is NOT met: about 26 Walking SWAY lines in 5 min. The numbers are in its line above, and it is LEFT for the cloud.
- **1. Clean start (phone emulator; the MCP cannot switch to tablet or console, and the PC view is the same Studio):**
  - **Found and fixed:**
    - `rbxassetid://6876906063` failed in every Play (not found, type mismatch): the aquarium surface caustic is not an image asset, so it never showed. Now skipped (`AQUA_TEX_SKIP`).
    - `[LegJitter]` warnings: `LEG_JITTER_LOG = false`.
  - **After the fixes:** 60 s Play with 0 errors, 0 warnings and 0 `[CALM_GUARD]`, character ready at once, 60 FPS at the spawn.
  - **Capture `release_clean_start`:** the phone HUD at the spawn, "Online" (Device phone), the boards, nothing overlapping.
- **2. The core loop:** proven in this run in the phone emulator, each with its capture in its item:
  - shots, holes and purple blood (0.7, 2.3); X-ray (2.3);
  - the washer, spider, chick, bear, cannon, bowling, wall and stretcher;
  - CPR, bandages, the car, the slide and the stairs;
  - flings: 0 in the last runs.

  Not met: walking sway (0 above). Grab-and-carry and the hotbar or first person are OWNER CHECK (no MCP input for them).
- **3. Money:** no `id = 0` in Shop or Events, and PassLint reads "every pass on sale reaches a live feature".
  - GOD MODE 2093692966, the 5 vehicle passes and the Ford 2092632252 are as the owner sent them.
  - Opening the shop is an OWNER CHECK (a tap).
- **4. Saving:** the player's KOs rose across every separate Play today (10153, then 10187, then 10216; ProgressService "progress ready (DataStore)"), so they are kept between joins. Only the game's own saving was used.
- **5. Release switches:**
  - off: `SWAY_PROBE`, `STRETCH_LOG`, `XRAY_TEST_HOOK`, `LEG_JITTER_LOG` (`PHYSICS_PROBE` was already off);
  - `CALM_GUARD` stays on;
  - the version is 0.79.0 and `Shop.WHATS_NEW[1]` is 0.79.0 (it was 0.57.0 against 0.78.0);
  - Workspace: my 3 loose test imports (`mannequin`, `shepherd`, `Scene`, floating 120 studs over the old plaza) were moved, not deleted, to `ServerStorage.OwnerBackup.TestImports`;
  - `RunSelfTest`, `SessionStudio` and `StudioFresh` are not set.
- **6.** Committed, pushed, place saved. The run publishes after each phase through the PUBLISH GATE (owner 29 Nov; this replaced "only after the map is done").
