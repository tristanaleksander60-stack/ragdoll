# ARENA_PLAN v3 decisions (owner 1 Dec: "find the weakest parts and raise the bottom line"; these WIN over section 6 below)

## The 8 weak points found in v2, and the fix for each
1. **The budget did not fit.** The blocks added up to 5 h 40 min before any reading or tuning, and over 5 h nothing would ship.
   **Fix:** a hard **SHIP LINE** at about 3 h 30 min (below). Everything after it is a bonus in a fixed order. Every block is timeboxed: a block over its time by 15 min is cut to its must-lines, then committed.
2. **The animations are the biggest quality risk.** Fighting games live on them, and procedural Motor6D poses do not replicate (every screen has to redo them) and look stiff.
   **Fix (v1):** Claude builds each move as a real `KeyframeSequence` in Studio through the MCP (ServerStorage.ArenaAnims): stance, jab L, cross R, hook, elbow, kick, slam lift and throw, stomp, block, dodge, hit-react front and back, get-up.
   - Each is 4-6 keyframes with easing, from the angles in ARENA_SPEC 4.5 and 16.
   - **Owner step (10 min):** right-click each, then "Save to Roblox", and send the ids (or one Animation pack id list).
   - Until the ids come, the same poses play procedurally (the fallback), so nothing waits.
   - Real Animator animations replicate to everyone by themselves and blend.
3. **The lag compensation is the riskiest code.**
   **Fix:** v1 does without rewind:
   - the server uses the hit cone with 1.5 studs of slack for a moving target (`AssemblyLinearVelocity` x ping/2 x 0.5);
   - the client predicts the effects (as written).

   The rewind ring buffer is v1.1, done only if the owner's test shows "my hits do not land".
4. **The reuse is not proven.** The sled's X-ray replay and the City map were never played. If they break, it costs hours.
   **Fix:** the first 15 min of the run is a **reuse check** in Edit, before any building:
   - require `OutdoorMaps` City and build it into a test folder;
   - screen_capture it;
   - list what the sled's autopsy and X-ray code needs (its function names, its inputs).

   If the City does not build cleanly: build **the court plot only** (a 160 x 120 stud schoolyard from parts plus 6-8 Creator Store props: a fence, benches, a hoop, a tree, 2 brownstone facades) and skip the City. If the X-ray replay does not fit: the KO card is a 2D X-ray skeleton picture (drawn icon) with the broken bones tinted red. That is still our signature, and cheaper.
5. **A run that long overflows the context** and is compacted: it can forget where it is.
   **Fix:** after every block, a `## State` line is written in this file (what is done, what is next, the commit), then a commit and push. A resumed or new session reads State first and goes on from it. No block lives only in the conversation.
6. **The owner's tests come late.** One test at block 2 and one at block 5 left the core's feel unchecked during the whole bot and lesson build.
   **Fix:** **3 short owner tests** of 5 min each:
   - **T1** after block 1 (punch, block, dodge and kick vs a standing bot);
   - **T2** after block 3 (KO, finish, bots, the X-ray card);
   - **T3** at the ship line.

   Between them Claude keeps building the next block. The owner's notes are tuned in `ArenaTuning` in at most 10 min per test.
7. **The thumbnail and icon decide whether ads convert.** Leaving them to the last 30 min risked a weak one.
   **Fix:** a **10-minute thumbnail block right after T2** (the KO and X-ray exist then):
   - stage the money shot in Edit: a fighter mid-hook, the victim's head snapping, the X-ray skull glowing cyan with a red crack, snow, the court behind;
   - screen_capture at 1920x1080, 3 angles;
   - the owner picks one, then adds the title text in any editor.

   The icon: a fist with a cyan X-ray bone glow on red (DrawnIcons style), 512 px.
8. **The quality bar was not measurable.** "10/10" had no check.
   **Fix:** **the ship gate** (all yes, the owner's T3 decides):
   - the first KO within 2 min for a new account;
   - no stuck states in 5 min of play (always able to move or get up);
   - phone buttons all reachable and 40+ fps;
   - no console errors;
   - the lesson completes in under 90 s;
   - every hit has a sound, a spark and a stagger.

## The new build order (each block: compile, length check, commit, State line)

| # | Block | Timebox | Must-lines (never cut) |
|---|---|---|---|
| 0 | Reuse check (City map, the sled X-ray, Main gating), the assets in `art/arena/assets.md` (insert, malware pass, then save reminder) and the art PNGs in `art/arena/`, `Config.ARENA`, `Shared/Arena/ArenaTuning.luau` with every number from ARENA_SPEC | 15 min | the ARENA mode starts clean, the lab off |
| 1 | The map (the City or the court plot), spawns, the SQUARED UP state (10), the HUD (HP, stamina, FISTS, the phone buttons, menus hiding), ArenaCombat for punch combo, block/parry, dodge, kick and elbow, server hits with slack, KeyframeSequences plus the procedural fallback, hit-stop and the hit spring, sounds | 80 min | every move lands on a standing bot on the phone and the PC; **T1** |
| 2 | OUT (launch table), get-up, slam (4.3), stomp/finish, respawn, the KO card (the X-ray replay or the 2D fallback), cash/XP/level/rank fields, leaderstats | 55 min | a KO always works and always ends |
| 3 | Bots (6, levels 1-15, aggro rules, fill rule), the rookie shield, FIGHT ME | 45 min | there is always someone to fight; **T2**, then the **thumbnail block (10 min)** |
| 4 | The lesson with COACH BONES (8 steps, skips, SKIP for returning players), the badges (ids or 0), the analytics stages | 35 min | a new player gets from the lesson to the block alone |
| **SHIP LINE (about 3 h 30)** | Streak, bounty and the belt (5.5), toasts | 20 min | **T3**, the ship gate, "Klar: tryk Alt+P"; the owner can start ads here |
| 5 | SHOP (GLOVES, KO FX, PASSES), BAG | 30 min | (bonus) |
| 6 | DAILY: playtime gifts, the group reward, codes, advent reuse | 25 min | (bonus) |
| 7 | Christmas on the block, the store text, the final compile | 15 min | (bonus) |

The total with the ship line is about 4 h 20 min including the tests, so it fits 5 h with room. Blocks 5-7 can slip to the next run without hurting the ads.

## Owner inputs (1 Dec 20:00)
**Badge ids** (4 of 5 sent; the order is assumed to be SCHOOLED, OUT COLD, NO GETTING UP, ON FIRE):
- 3630238195801798
- 4431527816956136
- 1892245901473956
- 3538261895714115

Block 0 checks each one's name with `BadgeService:GetBadgeInfoAsync(id)` in Edit and maps it by name. BELT HOLDER has no id yet (0 = not awarded), so ask the owner for it in the block-0 message.

**Still missing:**
- the group id (the group card stays hidden while it is 0);
- the art PNGs cut out in `art/arena/`;
- the name check.

## Owner's final checklist (Claude reminds the owner of all of these at the SHIP LINE, in Danish, one list)
1. Run ads with the new thumbnails (art/arena thumb_a/b/c).
2. Change the game icon (art/arena/icon.png) on the experience page.
3. Upload the badge icons to the 5 badges (art/arena/badge_*.png).
4. Update the experience page:
   - the title "RAGDOLL FIGHTS 🦴 [🎄 XMAS]" (after the name check);
   - the description from `STORE_TEXT.md`;
   - the genre Fighting;
   - the maturity Mild / all ages;
   - Roblox Events (the event titles in art/arena/assets.md).
5. Set the server size to 12 on the start place.
6. Save the place after the Creator Store models are inserted, then publish (Alt+P).

## State
(One line per block: done, the commit, what is next.)
- 1 Dec: the plan v3 is written; the build has not started.
- 1 Dec, blocks 0-4 (code): `Config.ARENA = true`. Server `Systems/Arena/` (ArenaMain, ArenaWorld, ArenaData, ArenaCombat, ArenaBots, ArenaLesson), client `Client/Arena/` (ArenaClient, ArenaHud, ArenaAnim, ArenaFx), `Shared/Arena/ArenaTuning`. All pushed to Studio by ScriptEditorService, every file compiled (loadstring) and its length equal to the disk. Script Sync was OFF.
  - Reuse check: the City builds clean in Edit (3744 parts, 0.25 s); Studio's screen_capture returns white frames, so no picture. The court, ring, fence (V3Assets Fence), benches, hoop, pine tree with lights, snow piles and the lesson yard are parts plus the already-vetted V3Assets roles: **no new Creator Store inserts were needed** (no save needed for models).
  - Badges checked by name: SCHOOLED 3538261895714115, NO GETTING UP 1892245901473956, ON FIRE 4431527816956136, BELT HOLDER 3630238195801798. **OUT COLD has no id yet** (the plan assumed the missing one was BELT HOLDER).
  - The 14 sound ids in `art/arena/assets.md` all exist and are public audio.
  - Own DataStore `RagdollFights_v1` (Studio memory only); the lab profile is never touched.
  - ReplicatedFirst/FirstCover: title RAGDOLL FIGHTS, lifts when ArenaHud is up (it waited up to 30 s for the lab's StartMenu).
  - v1 cuts: no rewind (slack instead), procedural animations (KeyframeSequences not made yet), no first person forced in the lesson (`LESSON_FIRST_PERSON = false`), no leaderboard board, the 12-ragdoll cap not coded, run stamina is client-side.
  - Next: owner test T1+T2 together (the whole loop exists), then the thumbnail staging, KeyframeSequences, block 5 (shop).
- 1 Dec, blocks 5-7 + fixes (1.0.0): `ArenaShop` (server: GLOVES Tape/Red/Ice/Gold/X-Ray, KO FX Stars/Bone Burst/Flatline/Bell, VIP pass 2075632736 = x1.5 cash, playtime gifts 2/5/10/15/25 min, the group card hidden while GROUP_ID = 0, codes RAGDOLLFIGHTS/BONES/GROUPFIGHT) and `Client/Arena/ArenaMenus` (SHOP, BAG, DAILY windows, the DAILY chip, KO FX). The store text is at the top of `STORE_TEXT.md`. Christmas on the block = the snow fall, the lit pine, snow piles, the winter light (no ChristmasService reuse).
  - **Found and fixed:** the place's rigs are Avatar Joint Upgrade (AnimationConstraints, 0 Motor6Ds). The ragdoll now loosens the AnimationConstraints and the poses write their Transform. Proved in Edit with two real rigs: a jab (94 HP), a kick KO (14 joints loose), a stomp finish, a slam (78 HP, lies, gets up), a parry (attacker stunned 0.55 s), a get-up at 40 HP with the joints tight again.
  - Every Arena module requires clean from a fresh clone in Edit; every pushed file's length equals the disk.
  - Not done: KeyframeSequences (the procedural moves are the only animations), the thumbnail shots (screen_capture is white), the advent reuse, the leaderboard board, BONE CAM, THE PIT, PARTY.
  - The ship gate is the owner's T3 (Claude never plays). Next: the owner's notes from the test, tuned in ArenaTuning.
- 1 Dec late, MASTER CONTINUATION (phases 2-12, from `Ragdoll_Fights_Claude_Continuation_Master_Prompt.md`). Phase 2 had stopped with the server half of HEAVY/GRAB/DROP KICK/TAUNT, the style/perk mods and the data fields written but uncommitted and not in Studio, and no client side. Done now, all in Studio and checksum-equal to the disk (FNV as tools/stamp.pl), all 24 Arena scripts compile, all 12 server modules require clean in Edit. **Nothing was play-tested.**
  - P2 combat: G HEAVY / X GRAB (a throw) / F DROP KICK (lunge) / T TAUNT on PC, R1/L1/DPad Left/DPad Down on pad, a MORE panel on the phone (the six big buttons unchanged); own cooldowns (predicted + server), procedural keys, deeper sound/dust/shake for heavies, WALL BOUNCE (server raycast, "Wall" broadcast), H CONTROLS window, K hide HUD.
  - P3: the GRAB's throw uses the slam path small (no server-wide notice, THROW!/THROWN BY). KO, stars, finish, rewards unchanged.
  - P4: the rank beside the name on the tag; playtime clock; TOP FIGHTERS all-time KO board (OrderedDataStore `RagdollFights_KOs_v1`, not written in Studio) (`ArenaBoard`).
  - P5: PAYBACK was complete (banner text checked); a Pit KO never starts one.
  - P6: recording immunity both ways (`f.recording`, the "Recording" attribute, attack/block/dodge/fists refused), start only relaxed + on your feet + 3 s quiet + not in THE PIT, diminishing returns per kind, variety in the 1.0x-3.0x multiplier, wall events, cash cap 60, the event breakdown on the POSTED card.
  - P7 + P11 (`ArenaSocial`, server + client): FIGHTERS list top right (replaces the core player list), PLAYER CARD (avatar, level, rank, Pit tier, FRIEND tag), SQUARE UP invites (15 s, rate/cooldown, no self), accepted pair = preferred target + VS marker + rookie shield off between them only; PARTY of 4 (leader, invite, accept, leave, kick, disconnect, members cannot hit each other).
  - P8: STYLES (Street/Boxer/Kicker/Bruiser/Ghost: small damage mods, own stance pose, the HEAVY is the special) and PERKS (2 slots: power, crit, knockdown, guard, Last Stand, quick heal) in SHOP and BAG; tap a picture for the preview (your avatar in a ViewportFrame).
  - P9: daily login streak (7 days, day 7 = Bone Burst or $1000), advent doors (1-25 Dec), the DAILY chip READY for them; badges unchanged.
  - P10 THE PIT (`ArenaPit`, server + client): queue 1v1/2v2/3v3, RP-balanced teams, arena vote (CELLAR/CAGE/ROOF built 900 studs north), best of 3, round clock 90 s, Elo RP (K 32) with a repeat-opponent penalty, tiers STREET/GYM/CONTENDER/MASTER/LEGEND with one-time cash, peak, W/L, season (quarter) record + last-season reward, KING OF THE PIT top 10 (OrderedDataStore per season), forfeits on leave. No street cash/streak/belt in a ranked KO.
  - P12: SETTINGS (master, sfx, shake, sensitivity, UI scale, flashes; saved), left menu with the fightui icons; **24 fightui PNGs (07-30) uploaded** and in `ArenaTuning.ART` (cards, item pictures, HUD icons). **All 13 approved assets inserted** into `ServerStorage.ArenaAssets` and used (`ArenaWorld.asset`): hoop, Christmas tree, benches + trash cans, lamps, Christmas lights, bus stop, 3 parked vehicles from the car pack, snow piles, punching bag (lesson yard + CELLAR), chains (CELLAR), Brownstone under THE ROOF, the Boxing Ring's main ring in THE CAGE (the rest of that 2,000-part hall is not used). Clones are anchored and their scripts removed.
  - **The owner must save the place** (the ArenaAssets folder lives only in the place file).
  - Left / limits: no KeyframeSequences (procedural moves), fightui 01-06 (icon, badges) are for the experience page, music has no slider (no music by the owner's rule), Pit queue is solo (a party is not queued together), the PIT/TOP boards fill only on live servers, the pad has no CONTROLS key (Select is Roblox's menu navigation). Studio's lab `Config` differs from the disk in lines 111-530 (a lab-session change, not touched).

---

# ARENA_PLAN v2 (owner 1 Dec 2026): RAGDOLL FIGHTS, ready for ads in ONE ~5-hour run

The goal: one build session (the owner's 5-hour credit window) ends with a version good enough to put ads on at once.
- Everything not needed for that is cut (section 7).
- The SESSION_TIME_PLAN rules apply:
  - no reviewer subagents, no workflows;
  - grep first and read each file once;
  - few large edits;
  - compile in Edit with a length check;
  - commit only your own hunks;
  - never Play, never save.

- 1 Dec, patch 1 (lesson): first person locked for all 8 steps (own forearms and fists, FOV 80, VIEW/V/R3 off, aim at the coach); a strict per-step input gate on client and server (`LESSON_STEPS.allow`; menus, run, jump, walking off; FISTS only up); steps count only real results (clean hits on the coach, real blocks/dodge, a completed slam, the stomp); 25 s only repeats the prompt as a hint; the coach stands at each step's distance; the lesson HUD shows only COACH BONES n/8, the word, the device prompt and PUNCH 1/3 (the coach's nameplate hidden on that screen); the end leaves the student relaxed with the normal camera and HUD; RICO's FIGHT ME is a small client bubble on his head, he walks up relaxed and never hits first. Compiled in Edit, lengths equal to disk. Play test NOT run (start_stop_play blocked by the permission system): the owner tests.
- 1 Dec, V2 spec P0 (in Studio): the ragdoll keeps the real avatar (the X-ray is now a 0.45 s cyan scan; the bones only on the KO card), a GetUp pose; THE SLAM's impact for everyone (attacker white flash + SLAM!, victim red flash + 0.55 s slow-motion tint + SLAMMED BY, nearby distance-scaled shake, shockwave, dust, 3D thud and crowd gasp on a KO, "A SLAMMED B!" top right server-wide); PAYBACK · RUN IT BACK (server `ArenaPayback`, client `ArenaPayback`: one objective after you stand again, +$50 on finishing the one who KO'd you, pair cooldown 300 s, marker over their nameplate, auto-face prefers them); BONE CAM (server `ArenaBoneCam` scores only server events in the recorder's view with LOS, intensity multiplier, KO card x1.5; client `ArenaBoneCam`: J / DPad Up / phone button, REC, views, POST, 1x/2x/3x + wheel, HIDE UI K; record field `views`). In Studio since 1 Dec: all 12 modules compiled, lengths equal to disk. Not tested in Play.
- 1 Dec, MASTER spec PHASE 1 (in Studio, compiled, lengths equal; not tested): stamina cause = the run drained only on the client and the client took the server's number only when it changed, so the bar stayed low (also a rejected press stayed subtracted). Fix: one server number (the "Run" intent drains it in ArenaCombat.tick; a held block drains and drops at 0; refill 2/s after STAMINA_DELAY 1 s with no run/block/move/hitstun; block refused at 0), the HUD shows the server's number with a 0.4 s press preview. Max stays 10 (ARENA_SPEC's 10 segments; empty to full 6 s; the master spec's "100" does not match ARENA_SPEC). Tutorial: coach 0.5-1 stud farther per step, instruction higher and smaller, eye 0.6 back (smaller fists), crosshair with a dark ring. Get-up: the body stands on the raycast floor at HipHeight + half the root (no "lying + 3" pop). State rules checked: a relaxed player takes the full hit and squares up; RELAXED 16/24 jump on, SQUARED 11/18 no jump.
- Assets (inventoried 1 Dec, for later phases): `fightui/` = 30 transparent PNGs: game icon, 5 badges, 6 gloves, 4 KO effects, X-ray film frame, 4 rarity cards, round action button (512x512); HUD icons shop/bag/daily/party/the pit/fist/phone camera/settings (256x256). Owner-approved models: 13980331095 Chain Link, 5708639035 Park Bench, 10050968063 Basketball hoop, 67187806 Christmas Tree, 1278960416 NYC Brownstone, 11146095708 Street Lamp, 9732471425 Trash Can, 15752751234 Snow Pile, 5461597755 Low Poly Cars Pack, 8690810714 Bus Stop, 8298628067 christmas lights, 10180381437 Boxing Ring, 4501933551 Punching Bag (all Models; placing them is the world/UI phase).

## 1. What Square Up's badges tell us (their numbers, from the owner's screenshot)

| Their badge | What it is | Players | Lesson |
|---|---|---|---|
| CLASS DISMISSED | A named coach (BIG TANK) teaches every move: fists up, punch, block, dodge, kick, slam, stomp him out | 100 %, ~120k a day | A **forced, fun tutorial against a character** is the first minute, and everyone finishes it |
| LIGHTS OUT | First KO on the block | 100 % | Right after the lesson: an **open free-for-all street**, not a menu |
| FINISHER | Catch a man while he is OUT and finish him before he gets up | 100 % | **A down state plus a finish move**: the most satisfying beat |
| ON FIRE | 5 KOs in a row without going out; your name catches fire | 44 % | **A visible streak**: status everyone sees, a reason to play one more |
| TOOK THE BELT | Take the gold belt off the man wearing it; then everybody comes for you | (lower) | **King of the hill**: a target for the whole server, a story every session |

**The order we copy:** lesson, then the open block, first KO, finisher, streak, belt. The badges are goals on the Roblox page too, so they are part of the product.

## 1b. Their store text (owner 1 Dec) adds
- **FFA on the block:** "beef with whoever you want".
- **Take their CASH on a KO.**
- **Chill with friends:** fists down = not fighting.
- **Win streaks put a BOUNTY on your head.**
- **ONE gold belt per server.**
- **First person** with a view toggle.
- **The Pit:** ranked 1v1, 2v2 and 3v3, queued from the HUD.
- **An advent calendar.**
- **CODES**, plus a code for group members.
- "Like and favorite for more content": a plain ask, not a reward, so it is allowed.
- **Tags:** street fighting, boxing, battlegrounds, PVP, FFA, 1v1.

**Controls: the genre standard, so players already know them. We use the same layout:**

| | Punch | Block | Dodge | Kick | Slam (grab) | Fists up/down | Run | View |
|---|---|---|---|---|---|---|---|---|
| PC | LMB | RMB (hold) | Space | E | Q | 1 | Shift | V (first/third person) |
| Pad | R2 | L2 | A | B | Y | DPad Right | L3 | R3 |
| Phone | 5 big fight buttons + a FISTS toggle + RUN | | | | | | | |

**Into v1 from this:**
- **FISTS UP/DOWN:** with fists down you deal no damage and nobody (bot or player) can hit you; your name tag shows "chilling". Only fighters with fists up hit each other. A newcomer starts with fists up after the lesson.
- **CASH:** KOs drop the victim's cash bag, 10 % of their cash, at least 5. Show it on the HUD. In v1 it buys only cosmetics (gloves, colours) at a stand on the block. Profile field `arenaCash`.
- **BOUNTY:** a streak of 3+ puts "BOUNTY $50 × streak" over the head; whoever ends it collects it. (ON FIRE stays at 5 as the visual.)
- **VIEW:** V/R3 toggles first person (`LockFirstPerson` off, CameraMinZoomDistance) and third person. Third person is the default on phones.
- **CODES:** add RAGDOLLFIGHTS and BONES to the existing CODES system (`docs/CODES.md`), giving cash; a group-member code if the group id is set.

## 2. The game in one paragraph (store text)

**RAGDOLL FIGHTS 🦴 [🎄 XMAS]**
- Hit the block and square up.
- Punch, block, dodge, kick, grab and SLAM.
- Knock them OUT: their body flies like a real ragdoll, and the X-ray shows every bone you broke.
- Finish them before they get up, go ON FIRE, and take the BELT.

Search Roblox for the name before it goes live; if a big game owns it, use "Ragdoll Brawl 🦴". Kid-friendly: no blood, bruises, stars and X-ray bones only.

## 3. The first session, second by second (what the build must deliver)

| Time | What the player sees |
|---|---|
| 0-3 s | Spawns in the LESSON yard, a small gym corner of the block. COACH BONES, a big bot in a tank top, says "FISTS UP, ROOKIE." Only the 5 fight buttons are on screen. |
| 3-70 s | **The lesson**, one big line at a time. Each step is done by doing it; the coach reacts. |
| 70 s | Badge SCHOOLED, a big "CLASS DISMISSED" card. The gate opens to the block. |
| 70-90 s | On the block: 4-6 bots and the real players. The nearest bot is marked "FIGHT ME" and walks up. |
| ~2 min | First real KO: the X-ray KO card (2.5 s), badge OUT COLD, "+1 STREAK". |
| 2-10 min | Streak and finishers. ON FIRE at 5. The BELT holder is marked for everyone (a gold marker over their head, visible across the map). |
| Every 2-5 min | The gift timer (phase C) ticks to the next gift. |

**The lesson steps:**
1. PUNCH x3 on his pads.
2. BLOCK his slow punch.
3. DODGE his kick.
4. KICK him.
5. GRAB and SLAM him.
6. He is OUT: STOMP to finish.

## 4. Combat spec (server decides all; the client only sends intents)
**SUPERSEDED by `docs/ARENA_SPEC.md`** (owner 1 Dec, from the genre's tutorial and HUD screenshots: every button, move, physics number, HUD position, bot, lesson step). The build works from ARENA_SPEC; where it differs from this section, ARENA_SPEC wins.

**Health:**
- 100 HP per life, shown as a bar over each head (others) and a big bar on your own HUD.
- Regenerates 5 HP/s after 6 s without being hit.

**The moves:**

| Move | Input (phone / PC / pad) | Startup | Damage | Notes |
|---|---|---|---|---|
| PUNCH | tap / LMB / R2 | 0.12 s | 7, 7, then 11 on the 3rd hit of a combo | a combo within 0.6 s; the 3rd knocks back 8 studs/s |
| KICK | KICK button / E / Y | 0.35 s | 16 | breaks a block |
| GRAB + SLAM | GRAB button / F / X | 0.25 s | 22 | range 4; fails on a dodging target; throws the target into a ragdoll (a real slam) |
| BLOCK | hold / RMB / L2 | at once | takes 20 % | you move at 50 %; you cannot attack; a block right before a hit (0.2 s, a PARRY) stuns the attacker for 0.6 s |
| DODGE | DODGE button / Q / B | at once | none | a 10-stud dash, 0.3 s untouchable, cooldown 1.2 s |
| STOMP | PUNCH near a body that is OUT | 0.3 s | none | FINISH: the victim respawns, the attacker gets a FINISHER |

- **Reach:** 6 studs, a cone of 70 degrees in front.
- **Auto-face:** you turn to the nearest opponent within 12 studs while attacking.
- **Hitstun:** 0.25 s; heavy hits 0.5 s.

**OUT and get-up:**
- At 0 HP the body goes OUT: a real ragdoll (`PlayerRagdoll`, or the dummy's `ActiveRagdoll` for bots), launched by the last hit's direction (punch 25, kick 35, slam 45 studs/s).
- OUT lasts 4 s. A STOMP in that time = FINISH. Otherwise the victim gets up with 35 HP and 1.5 s of being untouchable.

**The KO card (X-ray):**
- On every KO, both screens show a 2.5 s slow-mo X-ray of the victim's body.
- The bones "broken" light up red: 1-3 for a punch KO, 3-6 for a kick, 5-9 for a slam, plus the hit zone's bones.
- Then a strip: "OUT COLD · 6 BONES · RIGHT HOOK".
- Reuse the sled build's autopsy and X-ray replay (`Sled/*`, the `SLOWMO_V2` bubble). The bones are virtual, picked by zone (`Anatomy`).

**Bodies:**
- Players fight with their own Roblox avatars.
- Bots are R15 rigs from `DummyFactory` (BODY_LEADER look) with outfits and names.
- Physics extras that can float, jitter or fight the animations are **off** in ARENA. Allowed: LAND_TUMBLE, LIMB_DRAG, JOINT_RANGE.

**Animations** (no uploaded assets needed):
- Procedural, on the client, from one replicated event `ArenaFx(kind, userId)`.
- Every screen drives that character's Motor6D `Transform` for the move: a punch snaps the shoulder and elbow 0.12 s out, 0.15 s back; the kick, block guard, dodge lean, slam lift and stomp likewise. Keyed in `Client/Arena/ArenaAnim.luau`, about 60 lines per move.
- If time allows: `generate_animation` (Studio MCP) for nicer ones later. Not in this run.

## 5. Systems and files (new code in its own folders; the lab stays behind `Config.ARENA = false`)

**Mode switch:**
- `Config.ARENA = true`.
- `Server/Main` and `Client/Main` start only the ARENA systems (copy the SLED_CRASH pattern at the top of both Mains).
- The lab's systems do not start.

**Server, `ServerScriptService/Server/Systems/Arena/`:**
- `ArenaMain.luau`: starts everything; the City map from `OutdoorMaps` (the Downtown crossroads already exists) as THE BLOCK, with the lesson yard and the belt spot added; spawn points.
- `ArenaCombat.luau`:
  - intents through `Net` (validator plus rate limit: 12/s);
  - cooldowns, the hit cone, damage, block and parry, dodge invulnerability, OUT, finish, respawn;
  - fires `ArenaFx` to every client;
  - one table per fighter: `{ hp, state = "Ready" | "Hit" | "Block" | "Dodge" | "Out", outUntil, streak, ... }`.
- `ArenaBots.luau`:
  - 4-6 bots on the block, each with a name and a level 1-5;
  - a state machine: Idle, Approach, Circle, Attack (a combo or a kick), Block (when the target winds up; the chance grows with the level), Dodge, Retreat at low HP;
  - each level's reaction time is 0.45 s down to 0.18 s;
  - bots attack only someone who has hit them or the marked "FIGHT ME" newcomer, never two bots on one newcomer;
  - a bot fills in when there are fewer than 3 opponents near a player.
- `ArenaLesson.luau`:
  - COACH BONES and the 6 steps (section 3);
  - per-step checks on the combat events;
  - a step skips after 20 s (GUIDE_FAST);
  - a returning player who finished it starts on the block, with a REPLAY LESSON sign.
- `ArenaProgress.luau`:
  - profile fields **added** to the `ProgressService` profile: `arenaKOs`, `arenaFinishers`, `arenaBestStreak`, `arenaLesson`, `arenaBelts`;
  - the leaderboard (an OrderedDataStore of KOs, global top 10 on a board at the spawn);
  - awarding badges through `Badges.luau` (new keys, id 0 until the owner sends them).
- `ArenaBelt.luau`:
  - the first KO when nobody has the belt gives it;
  - a KO of the holder moves it;
  - a gold belt on the waist, a gold marker over the head (BillboardGui, always on top, max distance 400);
  - a toast "X TOOK THE BELT".
- `ArenaStreak.luau`:
  - the streak counter;
  - at 5, ON FIRE: a fire emitter on the head and the name tag gold-orange for others; it ends at your OUT.

**Client, `StarterPlayerScripts/StarterPlayerScripts/Client/Arena/`:**
- `ArenaHud.luau`:
  - your HP bar;
  - the streak counter;
  - the 5 big buttons on touch (PUNCH big, KICK, GRAB, BLOCK hold, DODGE) in the bottom-right arc, the thumb's place;
  - the keyboard and pad bindings;
  - nothing else in a fight.
- `ArenaAnim.luau`: the procedural moves (section 4).
- `ArenaFxClient.luau`:
  - the hit spark and screen shake (reuse `FeelV2`/`FxController` bits);
  - the bruise decal stage on a face at 66/33 HP;
  - the stars over an OUT body;
  - the KO card and its X-ray replay.
- `ArenaLessonUi.luau`: the coach's big line and the step ticks.

**Badges (the owner makes 5 on the Creator Hub and sends the ids):**
- SCHOOLED (finish Coach Bones' lesson)
- OUT COLD (your first KO on the block)
- NO GETTING UP (finish someone before they get up)
- ON FIRE (5 KOs in a row)
- BELT HOLDER (take the belt)

**Analytics** (`Funnels` + `SessionStats`, read by `tools/live_kpis.luau`):
- the funnel: join, lesson start, lesson done, first KO, first finisher, 5-min, streak 5;
- `stage` reused for that.

## 6. The build order and the budget (about 5 hours; each block ends compiled, committed and pushed)

| # | Block | Est. | When it is done |
|---|---|---|---|
| 1 | Mode switch, the block map (City), spawns, ArenaHud with the 5 buttons, ArenaCombat (punch, kick, block, dodge, HP, regen), ArenaAnim for punch, kick and block | 75 min | The owner can fight a standing bot on a phone |
| 2 | OUT, get-up, STOMP and FINISH, grab and SLAM into a real ragdoll, respawn, the KO card with X-ray (reuse), hit fx | 60 min | **OWNER TEST 1** (5 min, 2 clients in Studio): punch, kick, slam, KO, card, finish |
| 3 | ArenaBots (levels, block, dodge, fill rule), the FIGHT ME marker for newcomers | 50 min | Alone on a server, there is always a fight |
| 4 | ArenaLesson with Coach Bones (6 steps, skips, returning players skip it) | 40 min | The first 70 s work with no help |
| 5 | Streak and ON FIRE, the belt, the leaderboard, badges, profile fields, the analytics funnel | 45 min | **OWNER TEST 2** (5 min): lesson, then block, then streak, then belt |
| 5b | RELAXED/SQUARED UP with auto square-up and the hiding menus (ARENA_SPEC 10, 11); SHOP with GLOVES, KO FX and PASSES (12); DAILY with playtime gifts, the group reward and advent reuse; codes (13) | 40 min | part of OWNER TEST 2 |
| 6 | Christmas on the block (`ChristmasService` snow and hats), Config clean-up, the store text in `STORE_TEXT.md`, the thumbnail shot staged in Studio (an impact frame at the camera: fist on face, cap flying, snow; the owner exports it), the final compile of every changed script | 30 min | "Klar: tryk Alt+P"; the owner sets the title, description and thumbnail, then runs ads |

**If a block runs over:** cut from the bottom of section 7, never skip owner tests 1 and 2.

## 7. Cut list (out of this run, in this order if time is short)

1. The 2v2 and 3v3 PIT queue (only the open block in v1).
2. The gift timer (v1.1).
3. Bruise decals (keep the stars and the X-ray).
4. The leaderboard board (keep the badges).
5. Bot levels 4-5 (keep 1-3).

**Never cut:**
- the lesson;
- the 5 moves;
- OUT, finish and the X-ray KO card;
- bots;
- streak fire;
- the belt;
- phone controls.

## 8. Ads-ready checklist (all yes before money is spent)

- [ ] **Phone:** every move is reachable with the right thumb; the HP and streak are readable; 40+ fps on a mid phone with 8 fighters (the FULL_SERVER_FX budgets stay on).
- [ ] **The first 70 s:** the lesson finishes without help (owner test 2).
- [ ] **Alone on a server:** bots give a fight within 10 s.
- [ ] **No script errors in the console** in owner tests 1 and 2.
- [ ] **Store:** title, icon, thumbnail, short honest description, maturity Mild (all ages), and server size 12.
- [ ] **Old players** keep their saves (fields only added).
- [ ] **KPIs after 3 h live** (`tools/live_kpis.luau`): gone < 30 s under 10 %, lesson done 70 %+, median 6+ min. Then scale the ads.

## 9. Honest risks
- **No Play by Claude:** the feel (timing, reach, the animations) is only right after the owner's two tests. Budget 15 minutes after each for tuning numbers in Config.
- **Procedural animations look simpler than Square Up's hand-made ones.** The ragdoll KO and the X-ray are where we beat them; v1.1 can add real animations.
- **Creator Store models (court, hoops):** the owner must save the place after they go in, or they are lost.
- 2 Dec, PRESENTATION OVERHAUL (from commit 833d9827; in Studio, every changed script checksum-equal to the disk, all 23 Arena scripts compile, ArenaWorld/ArenaBoneCam/ArenaMain require clean in Edit; **not play-tested**):
  - ArenaHud's aim assist + inline H CONTROLS (missed last time) are now in Studio.
  - CITY V2 (`T.CITY_V2`, ArenaWorld.buildCity): a street grid round the plaza (N/S streets, W/E avenues, the school street) with curbs, sidewalks, double yellow lines, edge lines, crosswalks, intersections, parking lines, traffic lights, street signs; the High School (asset 76558120171446) on the school street with our sign; 20 buildings from the CityKit prefabs and the Brownstone in the blocks (all checked clear of the streets and of each other); the park with a marked basketball court, two hoops, chain-link fence, benches, lamps, frosted trees and bushes; lamps, hydrants, mailboxes, news boxes, planters, barrels, benches, telephone poles, utility boxes, a kiosk, a bus stop, parked cars; snow on roofs, cars and along the sidewalks; 56 background towers in two rings; invisible city edges. ~11,500 parts (the old City was ~3,700): watch the phone FPS. The ring has a dark edge and a small quiet centre mark.
  - New in ServerStorage.ArenaAssets: CityKit 13168370735, School 76558120171446, RoadPack 6432233485, PropsPack 6370681139, ForestPack 6432306802 (their animals/billboards/boulders/redwoods removed from storage). 508001447 not used (the approved hoop is). **The owner must save the place.**
  - Light: Realistic style, ClockTime 13.3, Brightness 2, the spec's ambient/atmosphere/colour/bloom values, a Sky, Clouds; no blur/DoF/sun rays. Snow: three client particle layers (far/mid/near, wind drift, 40 % on phones).
  - First person: `Client/Arena/ArenaViewmodel` (new) draws your own arms, gloves, sleeves and legs in front of the camera and copies every joint's Transform from your posed body each frame (every move, hit-stop and hit reaction); the lesson no longer un-hides the real forearms.
  - BONE CAM: three states. J / the round button takes the phone out (server `Phone` intent: a smartphone welded to the right hand, `PhoneOut` attribute, the PhoneDraw/hold pose on every screen, camera locked to first person and restored after); REC (button, click or R2) records (REC on the phone's screen and over the nameplate for everyone); POST posts; J puts it away; a KO, fists up, THE PIT or a new body put it away. New phone UI: viewfinder brackets, top bar, REC pill with timer, live views and popups, big REC/POST button, 1x/2x/3x column, HIDE UI, PUT AWAY. Scoring, immunity, cooldown and caps unchanged.
  - Left: the phone's exact grip and the viewmodel offset need the owner's eyes (tuned without Play); no MaterialVariants (none in the place); the trees are summer models frosted pale.
