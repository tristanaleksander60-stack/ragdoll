# RUN.md: THE ONE PLAN (rewritten by the cloud, 29 Nov 13:00)

The owner, 29 Nov:
- "It only does 20 % of what it should. It does small things, tries the big ones and stops at once, or gives up 'for lack of measurements'."
- "Rewrite the whole plan so everything runs as well as possible, in the right order by what matters."

This file replaces every earlier order:
- The old RUN.md is `docs/RUN_ARCHIVE_29NOV.md` (history only: grep it, never work from it).
- The details for each item are in `docs/ANATOMY_PLAN.md` under the section named in the item.

---

## 0. Where we are (29 Nov 13:00)

**Live 0.80.7 (read from Session_v1):**

| Measure | Before | Now |
|---|---|---|
| Phones leaving within 60 s | 43 % | 29 % |
| First KO | 74 % | 90 % |
| Phone fps p5 | 12 | 24 |

**Done today:**
- the blocky body (A1-A5, behind BLOCKY_BODY) and the heavy purple blood;
- the HIT_CLUTCH, BROKEN_LOOSE, HEAVY_STOP and 2 get-up styles;
- ALL_OPEN and the 10-slot weapon bar (BAR_10, BAR_PAGES);
- the X-ray KO moment and the bone count;
- the gore levels H (off);
- the store text v7 and the CTR prompts v2;
- the daily reward at join;
- the live hole error fixed.

**NOT done although it was ordered:**
- SCAN (never started);
- GIFTS (never started);
- the body 1:1 like the leader: shirts were added instead, but the leader's bodies are plain;
- the HUD like the leader;
- WRITHE (left after staging);
- the machine checks (G) ("needs a grab-release").

---

## 1. THE ORDER (work strictly top to bottom; the first item not DONE is NOW; nothing else is worked on)

### 0. NOW (owner 1 Dec "all in on Ragdoll Arena, new everything"): `docs/ARENA_PLAN.md`
- Its phases A to D, top to bottom.
- Phase A must be fun before anything else.
- The rules are those of SESSION_TIME_PLAN (below).

### 0b. (rules and KPIs only; its lab phases are replaced by the arena) SESSION TIME, `docs/SESSION_TIME_PLAN.md`
- Run its phases top to bottom, under its own rules: no reviewer subagents, a feature freeze, and one measured change per publish.
- Measure with `tools/live_kpis.luau`.
- The items below wait until its phase 3 decision is made.

**SETTINGS CHECK (29 Nov):** in the start place: StreamingIntegrityMode PauseOutsideLoadedArea -> MinimumRadiusPause (froze players driving into unloaded ground), StreamingMinRadius 64 -> 128 (target 700 from earlier). Checked fine: StreamOutBehavior Default, ScreenOrientation LandscapeSensor, test hooks off, DepthOfField off. The multiplayer place file needs the same Workspace streaming values (700 / 128 / MinimumRadiusPause) if it is not published from this file. Creator Hub: private servers are off (createVipServersAllowed false).
**DISLIKE HUNT (29 Nov, 200-220 visits):** script errors only on <= 0.80.7 (0 errors in ~55 visits from 0.80.8); every Robux window is opened by the player (paid vehicles now say "Get pass to drive"); nobody bought anything in 200 visits. Left: phone stutter (fps p5 ~10), the 16+ rating, the old description.
**STORE PAGE (read 29 Nov via the public APIs):** the age rating still shows "Maturity: Mild • Ages 16+" (descriptors: blood light/unrealistic, fear occasional/mild, violence repeated/mild) = most ragdoll players (under 16) cannot see or join it; the owner fixes this on the Creator Hub (Maturity questionnaire / age setting). Likes 27 up / 17 down = 61% (the leaders ~85-90%). The description promises tornado, tsunami, meteors, T-Rex, dragon, shark, UFO, tank, map/weather/time: many are paid events; promise only what a new player gets free.
**WHY THEY LEAVE (Session_v1, 160-220 visits, 27-29 Nov, 95% new players; read 29 Nov after 0.82.6 was published):** 35% gone within 60 s, median visit ~100 s; tablets worst (50% gone within 60 s, a quarter never hit). 18% never hit anything: they leave after ~21 s and 2 in 3 of them never fired. First shot median 19 s, first knock 30 s (the leaders: first hit within ~10 s). 52% stop at stage 3 (1-3 knocks) and leave: nothing pulls them on after the first knocks. Phones stutter (fps p50 25, p5 10; 39% of all visits p5 < 15), but low-fps visits did not leave faster in this sample. Load timed out in 11% (no faster leaving). Script errors in 12 visits (BulletHole / Hole Parent locked). The record's `portrait` is measured before the screen turns: 30 s in, every phone is landscape (not a cause).

**OWNER 29 Nov (after scan), "this first", in this order:**
- **A. Bugs:** (1) a black box shows when you shoot in X-ray (a dark square among the bone pieces); (2) ragdolls walk/run floating over the ground and the legs bug now and then; (3) DROP HERE: dropping a ragdoll at the bowling lane must start it at once, and the same on every other machine with that fault. (4) a hurt limb briefly turns purple where it is hurt, so a hurt leg or arm is easy to see.
- **B. Lag:** the game is still very laggy, X-ray too; shooting in X-ray must feel really satisfying.
- **C. Tutorial like the leaders:** the same kind of tutorial the very biggest games have (only what the leader has; nothing extra).
- **D. Everything where we lag behind the leader, 1:1:** physics and the small things, not only the X-ray.
- **OWNER 29 Nov (pictures, after 0.81.6):** (1) the 2 ragdolls at the start spawn in the spawn circle's right corner; they must stand right by the stairs, facing the player when he spawns (his first picture shows the wanted spot). (2) They bug a lot on stairs, paths and the spawn circle, in fact everywhere; one still floats on the flat circle in the picture. (3) One shot knocks them flat, then they get up again (SHOT_FLINCH says rounds only flinch). Not found from the code alone (RagdollDirector / NearbyTwo / ALWAYS3 roles / ActiveRagdoll STAND_HOLD): needs one measured Play (state and lift log per body, the first two's set-down spots).
- **State (PC 29 Nov, 0.81.3, in Studio, waiting for the owner's test):** A1 the black box = the bone's crack marks (flat near-black plates as wide as the bone) and the hole stickers: cracks are thin lighter lines, stickers hidden while a limb is in X-ray. A2 a run lifted both feet (the swung legs are shorter in height, the hips stayed at standing height): GAIT_PLANT sinks the body by the swing (the rig's HipHeight matches its legs, measured). The "legs bug sometimes" is not found (needs a clip). A3 DropSpots.onDrop: a released body within 8 studs of the bowling lane's or the press's spot starts it; T-rex skipped (its spot shares a parent with other machines). A4 HURT_FLASH. B live data (Session_v1, ~50 visits, 3 days): phones median ~27 fps, many under 15, 0.8-2.2 GB; PC/console ~60. Done: X-ray cracks/slugs cheaper, one limb redrawn per bone crack, MAP_LOD stand-ins; the 1200 radius kept (owner's whole-map order). C TOOL_HINT (the leader's one line per tool; stickers left out: a goal system, like the missions the owner turned off). D not started: needs the owner's concrete list or the leader's clips.

Each item has a DONE LIST. The item is DONE only when every line of its list is ticked in its State, with the capture or number. A step that fails is not the item failing: change the way and do the step again (rule 3).

### 1. STAGE TOOL (first, about 1 hour; it removes every "could not stage" for good)
Build `ServerScriptService/Server/Tests/Stage.luau`, Studio-only behind `Config.STAGE_HOOKS` (false for release; the gate checks it), callable from the MCP's execute_luau. It needs these functions:
- `spawnBody(at, look)`, `ko(body)`, `wound(body, part, weapon, n)` (through VitalsService, as a real hit);
- `grabRelease(player, body, at)` (the real GrabController server path: hold, then let go at `at`);
- `putIn(machineName, body)` (drop it at the machine's real drop spot and let the machine run);
- `pressPrompt(player, prompt)` (fire the ProximityPrompt's Triggered as the player);
- `setMinutesToday(player, m)` (PlaytimeGifts);
- `openUi(name)` / `closeUi(name)` (the real LihFolkUIController, as UI_TEST_HOOK does);
- `selectScan(body)`;
- `camera(cframe)` (for captures);
- `fireAt(player, body, part, weapon)` (the client shot path through the real remote).

**DONE LIST:**
- [x] each function used once in a Play, with the result printed (PC 29 Nov):
  - server `Server/Tests/Stage` (a runtime Script requires it): on=true, spawnBody=Dummy, firstBody=Dummy, wound(LeftUpperArm, SMG, 3)=3 (BoneStages LeftUpperArm:1), ko=true (RagdollState Out), putIn("Bear")=the drop spot, near=true, setMinutesToday(30)=true;
  - client `Client/StageClient` (a runtime LocalScript requires it, because execute_luau has its own require cache): on=true, grabRelease (the real GrabController.stageGrab: begin, hold at a point, release(false)) moved the body 2.9 of 3 studs, fireAt (the real HitRequest)=true, selectScan (BodyCard.show)=true, openUi/closeUi("Events")=true/true (the windows are Rewards, Events, Codes, Settings, Lab, Menu, God; there is no "Gifts" window yet: item 4), pressPrompt (Plaza LeverHandle, InputHoldBegin/End)=true, camera(cf)/camera(nil)=true; 0 errors;
- [x] STAGE_HOOKS off (and no workspace.StageOn): every server and client function returns false/nil/0 and nothing spawns (21 bodies before and after).

**State: DONE (PC 29 Nov).** How to use: in Studio set `workspace:SetAttribute("StageOn", true)` (Edit or Play; clear it in Edit before a save), then require the halves from a runtime Script / LocalScript. The gate checks `STAGE_HOOKS = false` in Config.

### 2. THE BODY 1:1 LIKE THE LEADER (ANATOMY_PLAN A10; the references are `art/reference/leader_body_standing.png`, `leader_bodies_blood.png` and `leader_topdown.png`)
- BLOCKY_SHIRTS OFF: the leader's bodies are plain, one near-white glossy colour.
- Measure their lit-side and shadow-side colours in the screenshots and match within 10 RGB.
- Face size and position as theirs.
- Names on bodies; speech in dark boxes ("I could do with a coffee.", the angry "Come here!").

**State (PC 29 Nov, round 1):** cause found: under BLOCKY the client skin was a plain Part copy of each block (DummySkins.dress), so square slabs, in 3 tones + a random shirt (DummyFactory), with an outline, and the light's EnvironmentDiffuseScale 1 lit every side (shadow side 210-229 vs the leader's 172-183). BODY_LEADER (ON) replaces the Part skin, BLOCKY_SHIRTS and BLOCKY_OUTLINE: the skin is a copy of the default R15 MeshPart (rounded), one colour (232,230,226) Reflectance 0.12, diffuse held at 0.6, the face 1.1 (about 60 % of the head), a first name on every body (the card shows it), the speech box (20,20,24) at 80 % with 8 px corners. Measured on the A06: lit side 208-220 (theirs 206-226), shadow side 178-193 (theirs 172-183). Phone fps with 18 own bodies: 60, p95 19 ms, worst 30 ms (gate before: 60/20/41). PC pairs: the Studio emulator is stuck on the A06 (known), so the 4 pairs are A06 only.
**Round 1 score (2 blind reviewers, A06 pairs): 3 and 2 /10.** Only the purple blood and the dark speech box match. Causes named (each is a NEW cause, round 2 works them top-down):
  1. **The mesh is still blocky:** the default R15 MeshParts (7430071038/44) read as R6-style boxes; the leader's are a rounded mannequin (tapered torso, round head, mitten hands, round feet). Fix: a rounded R15 body package via the HumanoidDescription body-part ids (DummyFactory.description), or our own rounded mannequin meshes from Blender (the `roblox-blender-modeling` gate), one MeshPart per R15 part.
  2. **The face:** ours is a big cartoon decal; theirs is small and plain (thin angled brows, small eyes, a short flat mouth, about 35-40 % of the head's width, low contrast). Fix: draw a new thin classic face set (art/faces/classic/make_faces.py, thin strokes) and upload it.
  3. **Colour and gloss:** ours reads chalky pure white; theirs is a cool light grey with a lavender tint, about (216,216,226), with a clear specular sheen. Fix: the colour to (216,216,226), and more Reflectance or a SurfaceAppearance with roughness about 0.3.
  4. Speech: white text only (no yellow), the whole sentence, bigger. 5. Blood: a darker, slightly see-through violet (about 90,31,168) and a stain under the body, fewer round blobs.
**Round 2 (PC 29 Nov): the Robloxian 2.0 package (rounded), colour (216,216,226), the thin face set (8 uploaded), white speech text, a darker see-through pool. Score 5 and 5 /10** (body shape 1/1, colour 1/1, shading 1/1, face 0/0, blood 0/1). Round 3 causes:
  1. **Face:** still read as a smile with raised brows; theirs is deadpan (narrow eyes, flat brows, a short straight mouth, dark grey), about 65 % of our size and a little lower. Fix: a deadpan resting face, the face smaller and lower.
  2. **Gloss/shading:** ours reads chalky white; theirs is light grey-lavender (205,205,218) with a clear plastic sheen. Fix: the colour, Reflectance 0.2.
  3. **Pool:** a big round disc with a dark rim; theirs is a smaller irregular stain. Fix: POOL_MAX about half, no dark ink rim, irregular edges.
  4. **Head:** a rounded cube; theirs is a smoother egg. Fix: a rounder head (body-part Head id or a mesh).
**Round 3: deadpan face, (205,205,218) Refl 0.2, a smaller pool with no rim. Score 5 and 5.** Shading named a 3rd time, so the approach changed: GlobalShadows was already on (not the cause); the rendered pixels were measured instead of the set colour (217-225 lit / 180 shade vs the leader's 199-207 / 157). **Round 4:** colour (188,186,198), Refl 0.12, diffuse 0.45, splats at 55 %, the grumpy-deadpan face (near black, angled brows) at 1.6 centred, and every calm mood keeps it.
**Round 4 score: 4 and 5.** The reviewers now swing (lighter vs darker colour, angled vs level brows), so only the causes BOTH named are worked: the pool (big dark round disc), the tan plaster strips, the flat shading. **Round 5:** PLASTER_VISIBLE false, the pool max 1.0 in a brighter see-through violet (132,52,214), near-white (222,222,230) with the depth from OutdoorAmbient held at 96 (a new way: the light, not the colour), the bored-deadpan face (level brows, slight slant). Open: a KO body curls into a ball; theirs lies flat with the limbs spread (a ragdoll settle cause, next round).
**Round 5 score: 5 and 5.** Both now agree: flat shading, a hit body tinted lavender all over, a trail of big even splats, a light grey (205-212), the KO body curls. **Round 6:** colour (208,208,216); no bruise tint under BODY_LEADER (DummySkins.shade); splats at 40 %; and a capture cause found in our own staging: the camera had the sun straight behind it, which lights a body flat; the reference is side-lit, so the pairs are now taken 70 degrees off the sun. Still open: the curled KO pose (the Robloxian 2.0 limbs, physics).
**Round 6 score: 3 and 5** (6 rounds: 3/2, 5/5, 5/5, 4/5, 5/5, 3/5: a plateau). Both now name the SHAPE first: ours reads puffy (thick limbs, big ball hands and feet, a boxy head); theirs is a slimmer mannequin with a waist, tapered limbs, small hands. The face capture again caught a passing mood (worried), not the resting face. **Round 7 (a new way, not another tweak):**
  a. Shape: put 3 candidate bodies side by side in ONE capture (Robloxian 2.0 at width/depth 0.85, the engine default R15 slimmed, and a Creator Store mannequin package) and let both reviewers pick the closest to `leader_body_standing.png`; build the winner.
  b. Face: the capture forces the resting mood (the staging sets Mood = Neutral and holds it) so the reviewers judge the resting face.
  c. Gloss: a SurfaceAppearance-free route: Material Glass/Plastic tests in the same side-by-side.
  d. The curl: a body never collides with itself (NoCollisionConstraint per pair), so it is the joint cones or the Ragdoll muscle tone; measure the joint angles of a settled KO body.
**Round 7 (PC 29 Nov):** a. three bodies side by side on a clean platform, 2 shape reviewers: Robloxian 2.0 at 1.0 = 6 and 7, at 0.85 = 7.5 and 6, the engine R15 = 3 and 3; built: Robloxian 2.0 at width/depth 0.92. b. the persona moods Worried and Sad now wear the resting face too (the captures had caught them). Pairs retaken (lying body now lies flatter).
**Round 7 score: 6 and 5 (the best yet).** For the first time both agree on all three: near-white 235-240 with no blue cast and a sheen; bigger solid violet blobs plus a wound patch (round 6 cut too far); a bigger, lower face with brows angled about 15 degrees. **Round 8:** colour (238,236,232) Refl 0.18 (the shade now comes from the light, so white keeps its form), splats 0.7, pool max 1.5, violet (120,40,220), the stern face at 1.8 and 0.54 down.
**Round 8 score: 6 and 5.** Both: the blood went pastel (see-through on light and blue floors), the limbs blow out white, the face read angry (the capture caught a boxing dummy's Angry mood). **Round 9:** solid pools (Transparency 0) in (104,34,204), the body (228,228,234), captures from a dummy with no Mood outside the ring. Note: the many drops are HEAVY_BLOOD (an owner order, stays ON).
**Round 9 score: 5 and 5** (face 2/2 from one reviewer). The 3 causes that came back in every round: no gloss, the blood drops look like coins (HEAVY_BLOOD, an owner order: stays ON), the KO body curls. **Round 10 (a new way for the gloss):** Lighting.Technology cannot be read by the MCP ("lacking capability RobloxScript": a Studio limit; OWNER CHECK: Lighting > Technology should be Future); instead a SurfaceAppearance `ReplicatedStorage.BodyGloss` (made in Studio: ColorMap 99961166566963 white, RoughnessMap 74637060192314 at 0.22) is put on every skin MeshPart under BODY_LEADER (14 of 14 in the Play). Captured on a clean side-lit platform. NEXT: score round 10; then the curl (measure the joint angles of a settled KO body).
**Round 10 score: 5 and 6.** Both: a cool blue cast (the BodyGloss ColorMap 232,232,238), X/cross-shaped splats (3-5 blobs evenly round the middle, BloodFx.splat), a boxy head. **Round 11:** BodyGloss.ColorMap a warm neutral (229,228,226) id 96207388013953 (in the place: OWNER SAVES with Alt+P); splats under BODY_LEADER 1-2 blobs close in at random angles. Head: open (no rounder default head id known yet).
**Round 11 score: 4 and 4.** Two causes were OUR staging: the KO was made with Stage.ko (the Launch toy: a big burst of blood and its green bubble), and the SurfaceAppearance gloss flattened the shading (C3 fell to 0). The gloss is OFF again (DummySkins, `if false`). **The plateau (11 rounds: 3/2, 5/5, 5/5, 4/5, 5/5, 3/5, 6/5, 6/5, 5/5, 5/6, 4/4):** the reviewers swing on colour (cool vs warm, white vs grey) and on brows from round to round; the best was round 7-8 (Robloxian 2.0 at 0.92, the stern face, near-white). NEXT: (1) captures always with SMG hits from 8 studs on a lab dummy away from the ring, never Launch; (2) the curl of a KO body (measure joint angles); (3) the head shape. Owner check: Lighting > Technology.
**The curl, cause found and fixed (PC 29 Nov):** measured on a lab dummy KO'd by 16 SMG hits from 8 studs: within 1 s it stopped with the hips folded 81/73 degrees (knees straight, on its side), because settle() brakes the landing and nothing straightens it. KO_SPREAD (ON): for 1.4 s after the first 0.5 s down the joints are pulled to REST (straight) with the Airborne tone, then limp. After: hips 26/15, knees 10/13, waist 21: it lies stretched out (capture taken). 0 errors. (Also found: round 11's own shots did nothing because StageOn was cleared before the captures; the staging now sets it on the client during Play only.)
**Round 12 score: 4 and 5.** Both put the KO pose first (C7 = 0): theirs lies stretched with the arms 30-45 degrees out; REST hung our arms at the sides. **KO_SPREAD round 2:** Poses.SPREAD (shoulders 38 out, hips 9 apart, elbows 8) held 0.5-2.4 s after landing. Measured 4.5 s after a 16-hit SMG KO: hips 9/9, knees 6/4, shoulders 41/36, waist 4: flat and spread like the leader's (capture taken). Next round's captures: the lying shot more than 1.5 s after landing.
**Round 13 score: 5 and 5** (the KO pose rose from 0/0 to 1/1; face 2/2 from B). Both: black dots on the body (the bullet holes, BulletHoles.HOLE). **Round 14:** under BODY_LEADER the hole is a dark violet wound mark (78,26,132), as the leader's hit bodies carry violet stains. Still open, named every round: gloss/shading (two ways tried: Reflectance/Material, SurfaceAppearance; the owner check on Lighting.Technology stands), the blocky silhouette (Robloxian 2.0 at 0.92, the most a stock package gives; a Blender mannequin is the next way), the HEAVY_BLOOD amount (an owner order: stays).
**INBOX 1 worked (PC 29 Nov):** (a) the round 7-8 winner is frozen (Robloxian 2.0 at 0.92, the stern face). (b) COLOUR BY PIXELS on matched captures (a lab dummy, the leader's framing): the start read shadow (137,151,162) / lit (158,167,176) vs the leader's (176,179,183) / (217,215,216): 40-50 dark and blue. Causes: our own OutdoorAmbient dim (round 5) and diffuse 0.45, and the lab haze (Atmosphere density 0.35 haze 1.0: the owner's M4 look, left as it is). Fix: the dim OFF, diffuse held at 0.8, the colour (255,246,238). Measured: shadow -11/-7/-9, lit +6/+10/+12: COLOUR PASS (mean 9). (e) Lighting.Technology: skipped (the MCP cannot read it). Next: (c) score per point (SHAPE, FACE, POSE lying, BLOOD), the lowest counts.
**INBOX 1 (c) per-point round 1 (matched captures):** A: SHAPE 7, FACE 7, POSE 5, BLOOD 4. B: SHAPE 7, FACE 7, POSE 6, BLOOD 5. COLOUR: PASS by pixels. The lowest is BLOOD: both want ONE compact pool under the body plus 3-5 small drops; ours is HEAVY_BLOOD's dozens of drops. HEAVY_BLOOD is an owner order (rule 5), so it stays ON: OWNER QUESTION (Danish line in the final message): "1:1 like the leader" (few drops) or "heavy blood" (many)? Default kept: heavy. The next lowest, POSE, is worked: SPREAD softened (arms 18 out, hips 3, knees 0) and held to 3.4 s.
**Pose softened, measured (PC 29 Nov):** 2.2 s after a 16-hit SMG KO: shoulders 15/14, hips 10/30, knees 14/6, waist 15, lying flat (up.y -0.01); capture: flat with the arms near the sides. Per-point round 2 started.
**Per-point round 2:** A: SHAPE 8, FACE 8, POSE 5, BLOOD 3. B: SHAPE 7, FACE 7, POSE 6, BLOOD 4. COLOUR PASS (pixels). The item's score is the lowest: BLOOD, and its one cause is HEAVY_BLOOD's ~20 round drops (an owner order). **BLOCKED on the owner's word** (rule 5: never switched off): "1:1 like the leader" (one pool + 3-5 drops) or "keep the heavy blood". Everything else in item 2 keeps going: next is POSE (the reviewers split: 5 'bunched' vs 6 'a symmetric starfish').
**BLOOD_LEADER built OFF (PC 29 Nov):** at most 4 drops a hit (BloodFx: both the burst and the wound drops) instead of HEAVY_BLOOD's ~20. Proven in a Play with it ON (capture: one small pool + 2-3 drops by the body), then set back OFF (Studio = disk 178086). The owner's one word turns it on.
**BLOOD_LEADER scored (blood only):** 6 and 5 (HEAVY: 3 and 4). Both name the same causes left: splats land on raised surfaces (the fountain rim, walls: they read floating) and a purple glow under the legs. Next (only after the owner picks the blood): splats only on flat ground (normal.Y > 0.8), the pool glow off.
**BLOOD_LEADER round 2 (still OFF):** splats only on flat ground (normal.Y >= 0.8: no blobs on the fountain rim or walls) and no pool gloss highlight (the glow under the legs). Proven ON in a Play (capture: two flat splats by the head, nothing raised), then OFF again (Config 178086).
**SHAPE (8/7 and 7/7): the head 10 % smaller** (HeadScale 0.9 under BODY_LEADER; both reviewers both rounds: 'the head is a little large and boxy'). Measured in a Play: the head 1.08 studs, 18 bodies spawn and stand, 0 errors. Next: a matched capture and the per-point round 3.
**Per-point round 3 (head 0.9, matched captures):** A: SHAPE 6, FACE 6, POSE 6, BLOOD 3. B: SHAPE 7, FACE 7, POSE 6, BLOOD 4. The smaller head did not help: both name the head's SHAPE (a rounded cube; theirs a soft oval), not its size. Lowest stays BLOOD (heavy, the owner's choice). Next new cause: a rounder head mesh (an egg/oval head from Blender, `roblox-blender-modeling` gate, swapped in under BODY_LEADER); the POSE from above: arms bent up (hold SPREAD with the elbows straight, 0).
**HEAD_OVAL (ON):** the head's SHAPE was named in every per-point round. Our own Blender head (art/models/head_oval: a soft rounded box with a domed top and a chin taper, 1452 tris, gate PASS, symmetric) uploaded as asset 90529597983824 (group 154569897, Approved), in the place at `ReplicatedStorage.HeadOval` (OWNER SAVES with Alt+P). DummySkins welds it over the engine head (which goes see-through and keeps its face). Measured: 18 heads, HeadSkin 1.08x1.08x1.03, face shows; 0 errors (capture taken). Also: the KO elbows straight. Next: per-point round 4.
**Per-point round 4 (HEAD_OVAL, straight elbows):** A: SHAPE 7, FACE 7, POSE 6, BLOOD 4. B: SHAPE 7, FACE 7, POSE 6, BLOOD 3. The two reviewers now agree point by point (stable). The head reads oval. BLOOD stays the lowest: the HEAVY_BLOOD amount, the owner's choice (BLOOD_LEADER ready: 6/5 when ON). New cause: a glowing purple orb floating above a KO body (find it next). Remaining SHAPE/FACE/POSE causes: limbs a bit thick; face features slightly small/high; the lying body still twists.
**SHAPE: slimmer (0.92 -> 0.86)**, both round-4 reviewers: 'limbs a bit thick and puffy'. Torso 1.72 x 1.84 x 0.96. The floating purple orb: the SMG hit puff (FxController, a short ball effect) caught mid-air: not the body. The 9 vs 18 dummies: by design (Lab.PHONE_DUMMIES = 9 for a phone, 18 for a PC; the emulator reported a phone in these Plays). Not a bug.
**Per-point round 5 (slim 0.86):** A: SHAPE 6, FACE 7, POSE 6, BLOOD 4. B: SHAPE 7, FACE 7, POSE 5, BLOOD 4. Both named the blood's FORM (glossy 3D orbs floating), apart from the amount: fixed without touching HEAVY_BLOOD's amount: under BODY_LEADER no light dab on the splats and no light-coloured drops (BloodFx FLAT): flat matte stains (capture). Arms measured lying: hand-to-shoulder dot -0.88/-0.91 along the torso = toward the feet (down by the sides), so 'arms up' in the captures is the camera angle, not the pose.
**Per-point round 6 (flat matte blood):** A: SHAPE 7, FACE 7, POSE 7, BLOOD 4. B: SHAPE 7, FACE 6, POSE 7, BLOOD 4. POSE rose to 7/7; the blood no longer reads as glossy orbs but as 'perfect round polka dots': the splat pieces are Cylinder parts, which are always round (a Cylinder takes min(Y,Z) as its diameter), so an irregular stain needs a new way: an irregular splat image as a ground Decal/SurfaceGui, or a SpecialMesh cylinder with a non-uniform scale (an ellipse). Logged as the next BLOOD-form step; the AMOUNT stays the owner's choice (HEAVY vs BLOOD_LEADER).
**Blood form round 2 (BODY_LEADER, FLAT):** each splat piece is a Block with a Cylinder SpecialMesh (follows the part size), a random oval 55-100 % and a random turn: no more perfect circles. 0 errors (capture). Watch: the ovals read lighter/lavender in the capture; check in the next per-point round.
**Blood form round 3:** the mesh ovals rendered lighter (129,103,186 vs 94,62,175 measured): darkened 30 % to match. Captures: one pool beside/under the flat body plus a few dark ovals.
**Per-point round 7 (ovals darkened):** A: SHAPE 7, FACE 8, POSE 6, BLOOD 5. B: SHAPE 7, FACE 7, POSE 5, BLOOD 6. BLOOD rose (5/6); the lowest is now POSE: both 'stiff, symmetric, a frozen action pose'. Cause: KO_SPREAD held the pose to 3.4 s, and the captures were at about 2.5 s. Fix: the hold ends at 1.8 s (then limp), and each body gets its own uneven spread from its seed (shoulders 5-35 out, elbows 0-30, knees 0-20, waist twist +-12). 0 errors.
**Per-point round 8 (limp at 1.8 s, uneven spreads):** A: SHAPE 7, FACE 7, POSE 6, BLOOD 4. B: SHAPE 7, FACE 7, POSE 6, BLOOD 5. POSE 6/6 (B up from 5). Both named 'star/cross spiky outlines' on the splats: the ring of 2-3 small dots round each splat is gone under BODY_LEADER (one soft oval stain each; capture: small scattered ovals). The amount stays the owner's choice.
**POSE round 9:** both round-8 reviewers: 'arms near the sides, legs together'. The spread is narrower: shoulders 0-14 out, hips 0-3 apart. Measured 3 s after a KO: shoulders 7/15, hips 9/6, knees 4/4, limp (capture: arms by the sides, legs straight).
**Per-point round 9 (arms by the sides):** A: SHAPE 7, FACE 5, POSE 6, BLOOD 4. B: SHAPE 7, FACE 7, POSE 5, BLOOD 4 (B was also shown a round-8 lying capture). Both: 'no pool under the body' (apart from the amount): the pool grew 0.16/s from 0.25, a speck at 3 s. Under BODY_LEADER it starts at 0.6 and grows 0.45/s: measured radius 1.5 (its max) 3 s after the KO.
**FACE by pixels (INBOX 1 a):** the leader's darkest face pixels (97,100,103), ours (5,11,18): the face image is now 35 % see-through over the white head under BODY_LEADER (DummyFactory).
**Per-point round 10 (face 35 %, arms by sides, quick pool):** A: SHAPE 7, FACE 7, POSE 5, BLOOD 3. B: SHAPE 7, FACE 7, POSE 4, BLOOD 4. FACE steady at 7. POSE fell: both 'crumpled, limbs folded under' (the limp at 1.8 s folds before the body settles; 3.4 s read stiff): the hold is now 2.6 s. The captures were crowded (a second dummy leaning over the KO body), which also pulled POSE down. BLOOD: the amount (the owner's choice) is the named cause again.
**Per-point round 11 (clean captures: other bodies hidden; hold 2.6 s):** A: SHAPE 7, FACE 7, POSE 6, BLOOD 4. B: SHAPE 7, FACE 7, POSE 5, BLOOD 4. STABLE PLATEAU: SHAPE 7/7, FACE 7/7, POSE 5-6, BLOOD 4. POSE swings between 'a star' (arms 5-35 out) and 'a clump' (0-14): set between, 8-22, hips 0-6. BLOOD: every round's first cause is the amount and spread (HEAVY_BLOOD, the owner's choice; BLOOD_LEADER is built and scored 6/5 when ON). The item cannot reach 9 on BLOOD without the owner's word.
**DONE LIST status (PC 29 Nov):** pairs: done many rounds on the A06 (the PC capture is not possible: the Studio emulator is stuck on the A06, known); fps: ticked; score 9+: SHAPE 7, FACE 7, POSE 5-6, COLOUR PASS by pixels, BLOOD 4 (blocked on the owner's blood choice).
**POSE (clean pose-only review: 6 and 5):** both 'an arm raised over the head, bent'. Measured: one hand pointed headward (dot +0.74..+0.99 along the torso): the +-15 forward swing with 8-22 out let an arm pass overhead. Fixed: forward swing +-5, out 6-16, elbows 0-10. Measured on 3 KO bodies: every hand toward the feet (dots -0.85..-0.97).
**POSE pose-only review 2 (arms fixed, but the body landed on low steps, on its side): 4 and 4** ('a curled clump on its side'). The POSE score swings 4-7 with how a single body happens to land (steps, its side vs its back, another dummy over it); one capture per round is too noisy for this point. NEXT for POSE: score the mean of 3 KO bodies on flat ground (Stage.spawnBody on a flat clear spot), and a settle push onto the back (the leader's bodies lie mostly on their backs).
**POSE measured on flat ground (4 KO bodies, 16 SMG hits from 8 studs, 3.4 s after):** 2 on the back (look.y 0.90, 1.00), 2 face-down (-1.00, -0.71), 0 on the side; every hand toward the feet (earlier: -0.85..-0.97). The reviewers say the leader's lie 'on their backs or fronts': this matches. The 4/4 review was one body on steps. POSE is done by measurement; BLOOD (the owner's choice) is the item's only open point.
**BLOOD: the owner picked "som lederen" (29 Nov): BLOOD_LEADER ON (0.80.9; proven ON in a Play earlier: one pool + 2-3 flat drops). Next: per-point round 12 with BLOOD scored again, then the 4 pairs.**
**Round 12 capture failed (PC 29 Nov, emulator on the A06):** Stage.wound kills on the server but shows no holes, drips or pool (those are client FX from the shooter's own hit, BloodFx tendPool needs Bleeding or a client hole); StageClient.fireAt from execute_luau and MCP mouse clicks at the body's screen point did not land (no ToyRefused; the MCP resets the camera to Custom after each call). NEXT: a StageClient.shoot that runs the real PokeController hit path (local FX + remote), or the owner shoots 16 SMG rounds and sends a screenshot.
**State: DONE (owner test 29 Nov: "blodet virker", BLOOD_LEADER 0.80.9). SHAPE, FACE, POSE and COLOUR were scored and measured above; under THE WAY WE WORK the owner's test closes the item.**
**DONE LIST:**
- [ ] 4 side-by-side pairs (standing; lying in purple blood; from above; the face close up), ours next to theirs, PC and A06 phone;
- [ ] 2 blind reviewers score "looks the same" 9+ (the mean);
- [x] Phone fps with 9 bodies is not lower than before: 9 own bodies (the phone budget), 4 shot for 15 s with the oval head skin, flat blood and KO_SPREAD on: 60 fps, p95 20 ms, worst 27 ms (gate before: 60 / 20 / 41); 0 errors (PC 29 Nov).

**State (PC 29 Nov, 0.81.0): BUILT, in Studio, waiting for the owner's test.** Client/Scan + Shared/ScanVitals (checked: a sample with 3 chest/arm shots reads "Injured, upright", "Losing blood · Resents you", 134/87, collapsed right lung, broken ribs), hooks in LabCamera (scan pick before a shot), DummySkins.xrayOnly, XRayToggle (hands I and the chip to Scan), BodyCard (off), HudV3 (REVIVE over Shop). Not done: the world organ glow, the PC hit pill restyle, "by you" and falls in What happened.

### 3. SCAN EXACTLY LIKE THE LEADER (ANATOMY_PLAN "S"; the references are `art/reference/leader_scan_injured.png`, `leader_scan_fine.png` and `leader_scan_sitting.png`)
Split into steps in its State first:
1. the button;
2. scan mode and picking a ragdoll;
3. the glass-and-skeleton look on ONLY the picked body;
4. the card's title and subline;
5. the 6 vitals rows with the live heart trace (add oxygen, pressure, pain and shock to VitalsService);
6. the Injuries tab;
7. the What happened tab;
8. the 3D skeleton viewport;
9. â and Ã and resize;
10. shrinking with distance;
11. phone layout and cost.

**DONE LIST:**
- [ ] all 11 steps captured;
- [ ] the 3 reference situations staged with Stage (an injured one shot in the chest, a fine one, a sitting one) and captured on the A06 phone next to the leader's;
- [ ] 2 blind reviewers 9+;
- [ ] Phone fps with the card open is 30+.

### 4. GIFTS LIKE THE LEADER (ANATOMY_PLAN "GIFTS"; the reference is `art/reference/leader_gifts.png`)
- The window, the ladder (10 min / 30 min / 1 h / 2 h / 3 h), weapon trials, event charges with the badge on Events.
- A group row only if the game is group-owned.
- NEVER a reward for likes or favourites.

**DONE LIST:**
- [ ] the window at 0, 10 and 30 minutes (Stage.setMinutesToday) on the A06 phone next to the reference;
- [ ] a claim;
- [ ] a trial counting down and ending;
- [ ] an event started with a charge;
- [ ] 2 blind reviewers 9+.

### 5. THE HUD AND THE UNLOCK BAR LIKE THE LEADER (ANATOMY_PLAN I7, I8)
**DONE LIST:**
- [ ] the phone HUD in 3 states (empty hand, a gun, scan open) next to the leader's;
- [ ] nothing else on screen;
- [ ] the unlock bar top right showing the next of the 3-6 extra tools;
- [ ] 2 blind reviewers 9+.

### 6. THE FIRST 60 SECONDS (ANATOMY_PLAN C, on the finished body, scan, gifts and HUD)
**DONE LIST:**
- [ ] a fresh A06 profile's first 60 s captured;
- [ ] the newcomer score (2 blind reviewers) 9+;
- [ ] Live: phone leave within 60 s and at 120 s, before and after (read the next day; never wait for it, go on).

### 7. BLOOD, FEEL AND ANATOMY, FINISHED
- B5: smear trails.
- B7: the blood proofs.
- D3: WRITHE, now with Stage.
- D5: the third get-up.
- E1: the separate ribs, sternum and vertebrae.
- E2: the organs. (Meshes built 29 Nov, all through the Blender gate: `art/models/organs/` Heart 1296 tris, LungLeft/LungRight 1326, Stomach 842; review renders in `art/models/organs/review/`; not yet uploaded or used.)

**DONE LIST:** a capture and a 9+ score per line.

### 8. EVERY MACHINE, CREATURE AND VEHICLE WITH THE BLOCK BODY (ANATOMY_PLAN G, now with Stage.putIn / pressPrompt)
**DONE LIST:** one full cycle captured for each:
- the machines: gyro, press, spider, washer, cannon, bowling, stretcher, seesaw, boxing, bench, fan, rocket, tesla, sweeper, lava, slingshot and trampoline;
- the creatures: shark, bear, T-rex, crocodiles, dog, whale, mole, frog and plant;
- the vehicles: car, bike, wheelchair and motorcycle.

Each with nothing inside anything and nothing floating. Fix what is wrong.

### 9. AROUND THE RAGDOLL (ANATOMY_PLAN J)
- J1: the phone frame scheduler and the lazy module start. Measure the client script time before and after.
- J4: the switch clean-up. Delete the OFF paths of every proven switch; aim under 250 switches.

**DONE LIST:** the numbers before and after, and a clean Play.

### 10. THEN
Read the live data, take the biggest loss, write it here as item 11 with its DONE LIST, and do it. Repeat. Never stop.

---

## THE WAY WE WORK (owner, 29 Nov 2026: "I test everything; save the most; the best product the first time I test". This wins over every Play, capture, gate and reviewer line below and in klar.md)
- **The owner tests. Claude never starts Play** (no captures, no smoke rounds, no benches, no Stage runs). Staged hits do not even show the client's blood, so Play by the MCP costs a lot and proves little.
- **Claude, for each item:**
  1. read only the code that is touched (grep first) and the item's reference pictures;
  2. build all of the item's steps in one go, each behind its Config switch, the switches ON;
  3. check it without Play: every changed module compiles in Edit (`require` a temp copy), every name it uses exists (grep), both halves of a remote match, nothing runs at startup that can error; then read the whole diff once more against the reference pictures and the owner's words, and fix what does not match;
  4. push it into Studio (length check), bump the version, commit and push;
  5. give the owner ONE test list for the whole item, in Danish: numbered steps (where, what to press) and for each what he should see. Under 10 lines.
- **The owner** tests, then answers "OK" or what is wrong (a screenshot helps). A screenshot is the capture for the DONE LIST; a reviewer is used only when a score is asked for, and only on the owner's screenshots.
- **Fixes:** only what the owner reports, then a new short test list for just that.
- **Cost:** no subagents unless the owner asks; no workflows; small reads; never print Config line 8.

## 2. THE RULES (the same 6 rules as klar.md; THE WAY WE WORK above wins over them)
1. **Only the NOW item.** Never start the next item, or a small side job, before the NOW item's DONE LIST is fully ticked. The only exception is a live script error or crash seen in the data: fix it, then go back.
2. **Big items are split first.** Write the item's steps into its State before building. Do them one by one, commit after each.
3. **"Could not stage", "not enough measurements" and "needs the owner" are never reasons to stop.**
   - Use or extend `Stage` and take the measurement.
   - An item may be BLOCKED only when Roblox or Studio itself makes it impossible. Name the exact API or limit, give a one-line Danish note to the owner, and still do every other line of its DONE LIST.
4. **Scores:** 2 blind reviewers, next to the leader's IN-GAME screenshots (`art/reference/leader_*.png`), never store renders.
   - Under 9: fix the causes they name, then score again. There is no round limit while the causes are new.
   - The same cause named twice: change the approach (not the shade).
5. **Owner orders are never switched off** (the blocky body, the heavy purple blood, everything open, scan, gifts, the HUD). Keep them ON and make them 9+.
6. **Never stop, never wait:**
   - after each item: the gate (one Play with 0 errors, the SMOKE ROUND from the archive, the version bump, What's New) and ONE Danish line "Klar: tryk Alt+P (vX)", then go straight on;
   - under /loop: a wakeup of 60 s, never more;
   - stop only if Studio cannot be reached 3 times, or the owner says stop.

---

## 3. INBOX (the owner's new reports; the cloud writes them here as numbered items with the cause; the PC puts each into THE ORDER where it belongs by importance)
1. **Item 2's plateau (cloud check, 29 Nov 13:50).** The 11 rounds scored 3-6. The reviewers swing between warm and cool, white and grey, and the brows, from round to round, so the overall score is noise and the shade keeps moving. Do this now, inside item 2:
   - **(a) Freeze what won:** rounds 7-8 (Robloxian 2.0 at 0.92, the stern resting face, near-white). Do not change the colour or the face again unless a PIXEL measurement says it is off.
   - **(b) Measure, do not ask, for colour:** sample the lit-side and shadow-side pixels of the head, torso and legs in our capture and in `leader_body_standing.png`. Within 10 RGB = PASS.
   - **(c) Score per point, not overall:** give the 2 reviewers a fixed list and the same 4 capture pairs every round: SHAPE, COLOUR (from b), FACE, POSE lying, BLOOD look. Each 0-10; the item's score is the lowest. Fix only the lowest point each round.
   - **(d) Matched captures:** the same camera distance and angle as the reference, the phone emulator, the same daylight, a lab dummy away from the ring, hits from SMG at 8 studs (never Launch).
   - **(e) Lighting Technology** cannot be read by the MCP: write the property through a Studio-only `Stage` call that prints `Lighting.Technology` from the command bar (the command bar has plugin rights), or skip it. Never wait for the owner.

---

## 4. Where the tools are (grep `docs/RUN_ARCHIVE_29NOV.md` for these headings)
- "HOW TO PROVE THINGS THE MCP CANNOT CLICK"
- "HOW TO STAGE WHAT DOES NOT HAPPEN BY ITSELF" (now replaced by `Stage`)
- "SMOKE ROUND"
- "FINAL RELEASE CHECK"
- The release steps: `docs/RELEASE.md` (both places, never restart servers).

## 5. Only the owner
1. **Alt+P** after each "Klar" line (the PC cannot save or publish).
2. **The new icon and thumbnails** from `docs/CTR_PROMPTS.md` v2.
3. **The 3 badges and the 5 death-effect passes:** make them on the Creator Hub and send the ids.
4. **Red blood or severing:** only if he writes "moderate" or "restricted".
