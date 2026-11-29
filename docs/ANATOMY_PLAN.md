# ANATOMY PLAN v2: Ragdoll Anatomy up to the level of the big games (owner 29 Nov)

**The owner, 29 Nov:**
- "We get dislike after dislike. Our ragdoll looks like the Michelin man; it must look like the very big games."
- "Gore on again, the 4 limbs."
- "Go much deeper: a real plan, all the way down, so I only type /klar."

**How the PC works this plan:**
- Batches A-H in order, each item in order. Each item names the files and functions, the switch, the numbers, the proof and what gets deleted.
- The klar.md rules apply:
  - no stopping and no circles;
  - captures on PC AND in the phone emulator (A06 profile, landscape);
  - quality-score 9+ on the captures (else the item's switch goes OFF and it is LEFT with its score);
  - after each batch: the gate, then the line "Klar: tryk Alt+P", then go on.

**The reference:** `art/reference/superpower_ragdoll_store_29nov.png`, the owner's screenshot of **Superpower Ragdoll Physics** (79 %, 10.2K active, **Maturity: Mild**). Its body: the CLASSIC Roblox blocky grey body with a simple smirking face, glossy on the store art. Every "looks like the big games" score is made side by side with this picture.

---

## 0. Decisions already made (do not ask the owner again)

### 0.1 Gore level: one switch, default `mild_heavy`
Roblox's maturity rules (Creator Hub "Content maturity"; check the current page once with `lihfolk-lookup`, then build):

| Level | What | Label | Who can play |
|---|---|---|---|
| `mild_heavy` **(default)** | heavy UNREALISTIC blood (purple), holes, bruises, broken limbs that dangle; NO severing, NO meat | Mild | everyone 9+ (our players now) |
| `moderate` | LIGHT realistic red blood, the rest as above | Moderate | 13+ |
| `restricted` | the 4 limbs and the head come off, heavy red blood | Restricted | ONLY age-verified 18+ |

- **Why the default:** "the 4 limbs off" = Restricted = 18+ with ID only. That would cut off almost every one of our players (kids on phones) and the ads.
- `moderate` and `restricted` are built in batch H but stay OFF until the owner writes "moderate" or "restricted".

### 0.2 The body
The classic Roblox R15 blocky body replaces the v6 SmoothBody. R15, not R6: we need elbows and knees for the breaks.

### 0.3 Faces
Our OWN faces drawn in the classic flat Roblox style: black oval eyes, a simple mouth. No copied catalogue face art.

### 0.4 Blood colour
The current purple, `Anatomy.BLOOD` (150, 62, 225) and `BLOOD_DARK` (78, 22, 128). It reads as unrealistic, so heavy amounts stay Mild.

---

## A. THE BLOCKY BODY (`BLOCKY_BODY`; replaces SMOOTH_BODY, SMOOTH_BODY_V6, BODY_FIT and the DummySkins sculpted skins)

**Why this first:**
- **The look.** Today a dummy is drawn THREE times over:
  1. the server makes an engine R15 block rig (`DummyFactory.spawn` -> `Players:CreateHumanoidModelFromDescription`);
  2. the client hides those blocks and puts a sculpted mesh over each limb (`DummySkins`, "Mannequin");
  3. on the nearest bodies the whole v6 skinned mesh goes over that (`SmoothBody`, SMOOTH_BODY_V6), driven every frame by `drive()`.

  The v6 mesh is round and fat (`DummyFactory` V6_SIZE: torso 1.6 deep, thighs 0.92): the Michelin man.
- **The bugs.** The drawn skin sits 0.4-0.5 studs off the physics parts. That one fact made a family of bugs that came back for days: holes off the skin, plasters through the body, bandages in the air, the phone and newspaper out of the hand, X-ray bones off, the head off the neck while walking. Every fix was a mapping layer (WRAP_ON_SKIN, V7_ON_AXIS, PLASTER_ON_HOLE, HAND_PROPS gripOff, HOLE_V6_GRAZE). On the blocky body the drawn body IS the physics body: the whole family is gone at the root.
- **The phones.** No skinned mesh, no `drive()` each frame, no PHONE_SKIN_TRIM or FAR_RATE. That is the biggest client CPU cost per body.

### A1. Server: the classic proportions (`ServerScriptService/Server/Systems/DummyFactory.luau`)
1. Under `Config.BLOCKY_BODY`:
   - `SCALE = { width = 1, depth = 1, height = 1, head = 1, bodyType = 0, proportion = 0 }` (the classic R15 block sizes);
   - `DummyFactory.HEAD = 1`;
   - do not call `fitV6` (it only runs with BODY_FIT and SMOOTH_BODY_V6; set both false).
2. **Colours (the reference):**
   - body light grey `Color3.fromRGB(196, 198, 204)`;
   - hands and feet the same (no dark ends);
   - Material SmoothPlastic, Reflectance 0.05.
   - `DUMMY_TONE` and `LOOK_V3` colours become unused: delete them in A7.
3. **Keep:** giveExpressiveFace (the SurfaceGui face), ModelStreamingMode Atomic, `ActiveRagdoll.prepare`. Masses come from `Config.PHYSICS.MASS` (prepareParts), not from the sizes, so the physics weight is unchanged.
4. **No marks:** LOOK_V3 already skips the crash-test marks; keep that.

### A2. Client: show the blocks (`Client/DummySkins.luau`, `Client/SmoothBody.luau`)
1. Under BLOCKY_BODY:
   - SmoothBody never attaches (SMOOTH_BODY false);
   - DummySkins does NOT put sculpted skins on and does NOT set LocalTransparencyModifier on the blocks.
   - Server: do not set the "Mannequin" attribute (`DummyFactory.segment`).
2. **DummySkins keeps:**
   - the bruise colouring (now on the block part's own Color, lerped);
   - the X-ray (A5);
   - the bandage wraps (A4).
3. **Check:** a Play, 9 bodies, every body shows grey blocks with a face, no hidden part, no second skin. Count each body's descendants before and after (aim: fewer).

### A3. Faces in the classic style (`ReplicatedStorage/Shared/Assets.luau` Faces, `art/faces/classic/`)
1. Draw 8 faces, 256x256 PNG, transparent background, flat black, in the classic Roblox style (thick, simple):
   - Smirk (the default, like the reference), Smile, Worried, Scared, Angry, Hurt (one eye shut, a wavy mouth), KO (X eyes), Dizzy (spirals).
   - Make them with a small Python script (Pillow) like `art/faces/v2/make_faces.py`.
2. Upload them (as the earlier faces were) and map the existing moods onto them in `Assets.Faces`: Neutral -> Smirk, Pain -> Hurt, Out -> KO, Fear -> Scared and so on.
3. FACE_LIFE pupils and talking mouths: drop them under BLOCKY_BODY (the classic face has no pupils). Keep only the face swap by mood.

### A4. Everything on the parts (holes, plasters, bandages, props, bruises)
- **Holes** (`Client/BulletHoles.luau`): with BLOCKY_BODY, a hole goes on the struck part's real surface at the hit point (the part is a box: the face nearest the hit), sunk 0.02. Delete the `skinOf` / SKIN_FIT / BodyV6 branches.
- **Plasters** (`SmoothBody.plasterOn`, PLASTER_ON_HOLE): move the plaster code into `BulletHoles` or `DummySkins`. Two crossed strips, each 0.5 x 0.16, ON the box face at the hole, welded to the part.
- **Bandages** (DummySkins wraps): a wrap = a box 0.06 bigger than the limb on X and Z, 0.35 long, white gauze, at the wound's height on that part, welded. On the head: a band round the head box.
- **Props in the hand** (SmoothBody HAND_PROPS: phone, newspaper, coffee): weld to the hand part's grip point (the hand's RightGripAttachment / LeftGripAttachment). Delete `gripOff`.
- **Bruises:** the part's Color toward BRUISE (142, 112, 206) by stage: 1 = 25 %, 2 = 50 %, 3 = 75 %.
- **Proof (captures at 3 m):**
  - 3 holes on a forearm, a shin, the chest, the back and the head;
  - a plaster on each;
  - a bandage on a forearm and a shin;
  - a phone in the hand while walking;
  - a newspaper in both hands;
  - CPR with a plaster on the chest.
  - Every item ON the part, nothing in the air, nothing through. PC and phone.

### A5. X-ray on the blocks (`Client/DummySkins.luau` X-ray code, `limbGlow`)
1. The glass shell = each block part copied 4 % bigger: Transparency 0.75, Material Glass, light blue, plus the blue outline (Highlight, as now).
2. The chalk bones (XLongBone, XRibcage, XPelvis, the skull, the glass pieces) centred in each part. The `rec.xray` drawn-axis mapping (V7_ON_AXIS) is no longer needed: delete it.
3. **Proof:** an arm, a leg, the ribs and the skull in X-ray, the bone centred in the glass, from the first crack to SHATTERED (XRAY_SHATTER, TORSO_CHALK). PC and phone.

### A6. Re-tune what the bigger arms and body change (ActiveRagdoll and Poses)
The arms are now R15 length (V6_ARM shortened them to 0.77 / 0.78), and the torso is narrower than v6. Re-check with captures:
- standing (STAND_STIFF, 0 sway);
- walking and running (ClipGait: feet planted);
- CPR (CPR_KNEEL_FWD: hands 0.9-1.1 studs from the chest; adjust the kneel distance by the new arm length);
- the bench sit;
- the newspaper and phone poses;
- the get-up;
- the gyro, press and spider holds.

Fix only what a capture shows wrong. Numbers in the State.

### A7. Delete (RUN.md 4.3, once A1-A6 are DONE)
- Delete:
  - SmoothBody's v6 path (`drive()`, the bone maps, PHONE_SKIN_TRIM, FAR_RATE, LAGFREE_SKIN);
  - DummyFactory V6_SIZE, V6_ARM and `fitV6`;
  - DummySkins' sculpted skin code;
  - BodyShape's v6 radii, wherever only the v6 path used them;
  - the switches SMOOTH_BODY, SMOOTH_BODY_V6, BODY_FIT, WRAP_ON_SKIN, V7_ON_AXIS, HOLE_V6_GRAZE and PLASTER_SKIN.
- Keep the v6 asset ids in one line in `docs/HISTORY.md`. Delete the `SmoothBodyV6` / `DummySkin` models from ReplicatedStorage only after the owner's place backup.

### A8. Measure and score
1. **Phone (A06 profile, the lab with 9 bodies, then 18), 60 s:** fps p5 / p50, frame time p95, client script time, the client memory. Before (v6) and after (blocky). Target: phone 30+ fps steady, p95 under 33 ms, and a clear drop in client script time.
2. **quality-score**, side by side with the reference picture, on:
   - a hero shot (a body mid-air after a hit, the reference's angle);
   - the lab with 9 bodies;
   - a close-up face.

   9+ on "looks like the big Roblox ragdoll games".
3. **The gate:** the SMOKE ROUND, version bump, What's New ("New look: classic ragdolls!"), "Klar: tryk Alt+P".

---

### A9. THE CAUSES THE REVIEWERS NAMED (written 29 Nov after the 4 rounds 6.0 / 5.0 / 6.7 / 6.7; do these NOW, before B)
The 4 rounds changed only the body colour. All 4 reviews named the same 3 causes, and none of them is the body's colour:

1. **The floors are almost white**, so a grey or lavender body melts into them. (The leader's floors are light too, see `art/reference/leader_*.png`, and its white bodies read fine through light and shading. Do A10 and A9.2 FIRST; change the floors only if a side-by-side with the leader still differs.)
   - Make the lab and plaza floors mid-tone: concrete or stone about (120-140, 120-140, 125-145), the paths a shade darker; the grass stays.
   - Find the colours in `LabOwnerMap` (ground and plaza) and `Lab.dressPlot`, and `Config.GREEN_TILES` for the lawn.
   - Proof: a capture where a standing body reads clearly against the floor at 20 studs on the A06 phone.
2. **The body looks flat and unlit:**
   - `Lighting`: keep the technology, set OutdoorAmbient lower (about 70, 70, 80), EnvironmentDiffuseScale 1, EnvironmentSpecularScale 0.5, ShadowSoftness about 0.2, so every block has a light side and a shadow side;
   - the bodies SmoothPlastic with Reflectance 0.08;
   - check the lab still looks bright and friendly (one capture of the whole lab).
3. **The faces are too small on a phone:** the face fills 90 % of the head's front, with lines twice as thick. Proof: the mood reads at 20 studs on the A06 phone.
4. **Then turn the owner's order back ON:** `BLOCKY_BODY = true`, SMOOTH_BODY / SMOOTH_BODY_V6 / BODY_FIT / V6_EVERYONE false, PLASTER_VISIBLE true, `GORE_LEVEL = "mild_heavy"`.
5. **Score both the same way:** 2 blind reviewers, the same 4 captures (a body standing, a body mid-air after a hit, the lab with 9 bodies, the face close up), for the OLD v6 body AND the blocky body. Compare both with in-game screenshots of the leading games (not the store render).
   - The blocky body stays ON if it scores at least as well as v6 (klar.md "OWNER ORDERS STAY ON").
   - Any new cause the reviewers name goes in here as A9.6, A9.7 and so on, and gets fixed; up to 9+.
6. Then go on with B-J on the blocky body.

### A10. THE BODY 1:1 LIKE THE LEADER (owner 29 Nov: "our ragdolls must look 1:1 like the ones in the screenshots, not what we have now")
**The references:** `art/reference/leader_body_standing.png`, `leader_bodies_blood.png`, `leader_topdown.png` and `leader_scan_*.png`: the leading ragdoll game, in-game on a phone.

Match it part by part. Put our capture next to theirs from the same angle; every difference is a fix:
1. **The body:**
   - Roblox's DEFAULT R15 body (the engine rig `DummyFactory.spawn` already makes; no v6, no sculpted skins);
   - normal proportions: scales 1/1/1, head 1, bodyType 0, proportion 0;
   - its soft rounded block limbs as Roblox draws them.
2. **Colour and material:**
   - ONE colour all over: near-white light grey, about (226, 226, 232), the same for the head, torso, arms, legs, hands and feet. No 3 tones, no lavender, no dark ends.
   - SmoothPlastic with Reflectance about 0.12: they are glossy, with a soft highlight on the shoulders and head.
   - Measure their pixel colours on the lit and shadow side in the screenshots and match within 10 RGB.
3. **The face:** a simple classic Roblox face, black, centred on the head front and filling about 60 % of it, the size in `leader_body_standing.png` (a smirk or neutral; angry for "Come here!"). Our own drawing in that style (A3), resized to match.
4. **No marks, no belts, no rings, no plates:** plain bodies.
5. **The name:** each ragdoll has a first name (the leader's says "Anton") on the hit pill and the scan card. Use our DummyLines/Personas names; add a name list if there is none.
6. **Speech:** the dark rounded box with white text over the head ("I could do with a coffee.") and the angry one with an emoji ("Come here!"). Our DummyLife lines in that exact look: dark (20, 20, 24) at 80 %, white bold text, rounded 8 px, no tail.
7. **Blood on the ground:** purple pools and splats, as theirs (they are purple too). B's numbers apply.
8. **Proof:** 4 side-by-side pairs (standing, lying in blood, from above, the face close up), ours next to theirs, PC and phone. quality-score 9+ on "looks the same". The blocky body stays ON (klar.md "OWNER ORDERS STAY ON").

### S. SCAN EXACTLY LIKE THE LEADER (owner 29 Nov: "press Scan, pick a ragdoll, see its bones; the menu gets smaller when you get close; every detail like the biggest games")
**The references:** `art/reference/leader_scan_injured.png`, `leader_scan_fine.png`, `leader_scan_sitting.png`. This replaces our X-ray button's behaviour (the X-ray on the nearest bodies). The bones, glass, chalk and torso code stays, used by the scan.

1. **The SCAN button:**
   - on the left side under REVIVE, a round button with a stethoscope icon and "Scan" under it, the same size as Revive;
   - on PC also a key (V);
   - tap it: scan mode, the button lit (gold ring).
2. **Picking a ragdoll:**
   - in scan mode, tap a ragdoll (phone) or aim and click (PC);
   - the first one in the crosshair or under the finger within 60 studs is selected;
   - tap another to switch; tap Scan again or the card's × to end.
3. **The selected ragdoll in the world** (only that one, the others stay normal):
   - its body turns to light-blue glass: about 70 % transparent, a soft light-blue outline (Highlight, one at a time);
   - its white skeleton and the skull show inside, with the bones' stages (chalk cracks, gaps, chips);
   - an injured organ glows orange (the collapsed right lung in `leader_scan_injured.png`);
   - it follows the body while it walks, sits, falls or lies.
4. **The scan card** (a dark panel left of centre, rounded 10 px, 85 % opaque):
   - **Title** in the state's colour: "Fine" green, "Sitting" green, "Injured, upright" orange, "Down" red, "Knocked out" red.
   - **A grey line under it:** "Losing blood · Resents you" (from Vitals and Mood).
   - **Six rows**, each an icon, a name, a bar and a value:
     - Blood % (a purple bar);
     - Heart bpm (a LIVE green heart-trace line, beating at that bpm);
     - Oxygen % (yellow when low, blue when fine);
     - Pressure (e.g. 132/87);
     - Pain % (orange);
     - Shock (None / Mild / Severe).
     - From VitalsService: blood and pulse exist; add oxygen, pressure, pain and shock as simple numbers derived from the wounds, the blood and the bones.
   - **Two tabs:**
     - "Injuries": a list with small coloured icons, e.g. "2 bullet wounds, right lung hit hardest", "Collapsed right lung", "Broken left collarbone"; "No injuries" when fine.
     - "What happened": a short log, e.g. "Shot 2x in the chest by you", "Fell 14 studs".
   - **The 3D figure on the right:** a ViewportFrame of the skeleton in the glass body: the hurt parts tinted orange, the broken bones marked; it turns slowly.
   - **Top right:** "–" minimises it to the title bar, "×" closes it. A resize handle at the bottom right corner.
5. **It gets SMALLER when you come close:** the card's scale goes from 1.0 at 25+ studs to 0.75 at 6 studs or less, so the ragdoll stays visible. It also shrinks to its content (compact when "No injuries").
   - **Phones:** it never covers the right-hand buttons or the hotbar. It sits left of centre as in the references.
6. **The hit pill** at the bottom centre ("Left shoulder joint, left collarbone, ribs, right lung" / "Anton · Injured, upright · 85% blood") is the leader's. **On phones it stays OFF** (the owner asked 3 times: PHONE_HIT_CARD). On PC it shows, in this exact look.
7. **Phones:** one scan at a time, the ViewportFrame at most 15 fps, no per-frame work when the card is minimised or closed.
8. **Proof:** the same 3 situations as the references (an injured upright body shot in the chest, a fine one, a sitting one), captured on a phone (A06, landscape) next to the leader's. quality-score 9+ on "the same flow and look".

### GIFTS. THE GIFT WINDOW LIKE THE LEADER (owner 29 Nov: "make this what happens when you press the gift; this system is much better"; right after S)
**The reference:** `art/reference/leader_gifts.png`.

**Why:** our biggest loss is minute 2 (72 % gone by 120 s). Ours hides the gifts behind one countdown (`PlaytimeGifts.AT` 1/3/5/8/12/16/20 min, Bolts only). The leader shows the WHOLE ladder at once with real rewards, so you can see what you get if you stay.

1. **The window** (`Client/RewardsUI.luau`, opened by the gift button):
   - **The header:** a blue bar with the gift icon, "Gifts", "N MIN PLAYED TODAY" and a ×.
   - **Rows**, each: an icon, the time in bold ("10 minutes"), the reward under it, and a button on the right:
     - "IN 4 MIN" dark grey (not pressable);
     - "CLAIM" green when ready;
     - "CLAIMED" dim.
   - It scrolls on a phone and fits 667x375 (A06).
2. **The ladder** (per day, UTC, as PlaytimeGifts keeps today's minutes now):

   | Time | Reward |
   |---|---|
   | 10 min | 5 KOs |
   | 30 min | the Shotgun for 5 min + 5 KOs |
   | 1 hour | 1 event charge + 10 KOs |
   | 2 hours | our best paid weapon for 10 min (a trial) |
   | 3 hours | 25 KOs |
   | Last row, only if the game is owned by a Roblox group | "Join the group: 2 event charges" (check `IsInGroupAsync`) |

   - **NEVER a reward for liking or favouriting.** Roblox's rules forbid it, and so does the owner's rule in CLAUDE.md, even if the leader does it.
   - KOs given here count toward the "Unlock: X n/m" bar (batch I).
3. **The server** (`Server/Systems/PlaytimeGifts.luau`): replace AT and the rewards with the ladder; a claim is server-checked (time played today, not claimed), written before it is given (as now).
4. **Weapon trials** (new, small): the server gives the tool with an expiry (the attribute TrialUntil) and takes it back at the end. A chip "Shotgun 4:59" counts down. It survives a respawn, not a rejoin.
5. **Event charges:** EventService keeps a per-player count of charges (saved). The Events button shows the count as a badge ("4"), and a charge starts any event without Robux. Robux still buys charges as now.
6. **The gift button** keeps the clock to the next gift (GiftClock, COUNTDOWN_SEEN), and a green dot when one is ready.
7. **Proof:** phone captures of the window at 0, 10 and 30 minutes (staged by setting today's minutes), a claim, a trial running out, an event started with a charge. Measure: the share of new phone players still there at 120 s, before and after.

## B. HEAVY BLOOD (`GORE_LEVEL = "mild_heavy"`)

### B1. The switch (`ReplicatedStorage/Shared/Config.luau`)
Add `GORE_LEVEL = "mild_heavy"` and derive the old flags from it in one place at the end of Config:

| GORE_LEVEL | BLOOD | SEVERING | GORE (words and meat) | HEAVY_BLOOD |
|---|---|---|---|---|
| mild_heavy | "purple" | false | false | true |
| moderate | "red" | false | false | false (light) |
| restricted | "red" | true | true | true |

Every system keeps reading BLOOD, SEVERING and GORE as now. Test T57_MildContent must check that mild_heavy gives SEVERING false and no red.

### B2. More blood per hit (`Client/BloodFx.luau`; Bones.CLASS gives the weapon class)
1. **`BloodFx.wound`, the spray by class** (count, speed, spread):
   - light pistol 10 / 22 / 12°;
   - heavy pistol 16 / 28 / 14°;
   - auto 8 / 20 / 15° (each round);
   - rifle 20 / 34 / 8°;
   - shotgun 28 / 24 / 35°;
   - sniper 40 / 45 / 6° plus a jet (a stream of 12 drops along the round for 0.25 s);
   - melee 12-30 by the charge.

   Phones: half the count.
2. **The exit spray:** when the round goes through the part (the shot path from `FxController.predictHit` comes out the other side), a second spray from the exit, 60 % of the entry's.
3. **Splat behind:** from the exit point, raycast 14 studs along the round; on a hit (a wall, the floor, a car) a splat with a radius by class (0.6-1.8). `SPLAT_HOLD` 4 -> 20 s (phones 10 s); the phone cap (LAGFREE_POOLS) stays 40.

### B3. Drips that follow gravity (`BulletHoles` + `BloodFx.drip`, DRIPS_V2)
- The newest holes drip: 3 -> 6 (phones 3), for 8 -> 20 s.
- Each drip starts at the hole and runs DOWN the part along the world's down, as a thin strip that grows 0.6 studs over 2 s, welded to the part. Then a drop falls to the ground and makes a small splat.

### B4. Pools that grow and stay (`BloodFx` pools)
- POOL_GROW 0.07 -> 0.16; POOL_MAX 2.2 -> 3.6; POOL_STAY 20 -> 60 s; MAX_POOLS 12 (phones 6).
- A KO'd body with 4+ holes always gets a pool.

### B5. Smear trails (new, in `BloodFx`)
- A bleeding body that is dragged, carried or sliding (speed over 3 studs/s, touching the ground) leaves a smear decal every 0.7 studs, 1.2 wide, along its path.
- At most 40 per body (phones 15). Fade after 40 s.

### B6. Wet limbs (`DummySkins`, on the block part)
- A part with 3+ holes: its Color lerps 35 % toward BLOOD_DARK and its Reflectance goes to 0.18 (wet).
- At 6+ holes: 55 %.
- A heal brings it back.

### B7. Proof
- Captures, PC and phone:
  - a shotgun shot at 4 m (the spray plus the exit plus a wall splat);
  - a sniper shot (the jet);
  - a body KO'd for 10 s (the pool);
  - a body dragged 10 studs (the trail);
  - an arm shot 6 times (wet, drips running down).
- Phone FPS with 4 bodies bleeding at once: 30+.
- quality-score 9+ on "satisfying, juicy, like the big ragdoll games, still clearly not real blood".

---

## C. THE FIRST 60 SECONDS ON A PHONE (RUN.md NEXT WORK 1b, measured: 42 % never shot, 48 % left 8-26 s after the first KO)

### C1. The first shot within 10 s (`Client/FirstVisit.luau`, `Client/FirstShotFP.luau`, the guide)
1. **On join for a new player:** the nearest free body walks to 6 studs in front of the camera (as FIRST_TWO's "a ragdoll runs to you") and stands facing you.
2. **The SHOOT button pulses** (scale 1 -> 1.15, 0.6 s) with a finger icon over it, until the first shot.
3. **The first 3 shots get aim help:** the round goes to the nearest body within 12° of the crosshair.
4. **The guide's objective at step 0 on a phone:** ONE line, "Tap SHOOT", never over a button.
5. **Measure:** the share of new phone visits with a first shot inside 15 s (Session_v1, the FirstHit time), on the live builds before and after.

### C2. The next thing to do after the first KO (`Client/HudV3.luau` Next pill, `FirstVisit`; no unlocks: see batch I)
1. **Within 1.5 s of the first KO:** the X-ray flash (0.4 s slow motion with the skeleton showing, the broken bone flashing white).
2. **Then ONE short prompt** at the top middle for 3 s, never over a button. In turn:
   - "GRAB it and THROW it!" (the grab button pulses);
   - "Try the SHOTGUN" (the weapon bar pulses on it);
   - "Launch it from the CANNON" (a glow on the cannon).
3. **Measure:** the share leaving within 30 s after the first KO, before and after.

### C3. Proof
- A capture series of the first 60 s on a fresh phone profile.
- A blind newcomer score (2 reviewers, the mean) 9+, or higher than live with the next cause named.

---

## D. FEEL (`Shared/Ragdoll/ActiveRagdoll.luau`, `Poses.luau`)

1. **Stagger on light hits** (`gunReaction`): one step back on the side hit, a hand to the spot (WrapHigh / WrapMid / WrapLow by region) for 1.2 s, then back to what it was doing.
2. **Protective arms on a fall:** when the state goes to falling and the pelvis drops faster than 8 studs/s, the arms go forward and down (a pose) until the ground contact. Euphoria's trademark.
3. **Writhing:** hurt but not KO (blood under 50 % or a BROKEN limb) and lying: a slow roll and the knees pulled up, every 2-4 s, for 8 s, then a get-up try.
4. **Broken limbs** (`breakLimb`): at BROKEN the joint's limits open (BallSocket UpperAngle 150, TwistLower and Upper ±120), so it hangs wrong.
   - A broken arm: the other hand holds it (Mood WrapMid on that side).
   - A broken leg: it limps (the stride halved on that side) or crawls if both are broken.
5. **Get-ups, 3 ways** (`getUp`):
   - the push-up from the front;
   - the roll from the back;
   - with a wall: a hand on a wall within 3 studs.

   A broken leg = it fails once, then makes it on the second try.
6. **The hit-stop:** OWN_SLAM's 40 ms also on a sniper or a shotgun hit within 15 studs, plus the camera kick 0.15.
7. **Proof:** side captures of each, PC and phone; quality-score 9+ on "it feels like the big games".

---

## E. ANATOMY (the name of the game)

1. **TORSO_CHALK step 2** (`Server/Systems/Bones.luau` + `Client/DummySkins.luau`):
   - **Server:** an integrity per trunk bone: R1-R12 left and right, the sternum, the 2 collarbones, the 2 shoulder blades, C (neck), T (upper spine), L (lower spine), the 2 pelvis halves. A round damages the bone under its entry point (VitalsService HIT_BONE_NAME already picks the region; split it to the rib by height). Shared as `TrunkStages` "R3L:2,ST:1".
   - **Client:** in X-ray the ribcage drawn as separate thin curved bones (MeshParts or thin cylinders), the sternum, the collarbones, the shoulder blades and 12 vertebrae; only the hit bone chips, cracks, snaps and shatters (the limb rules).
   - **Effects:** broken ribs = it holds its chest; a broken spine or pelvis = it cannot get up (it crawls with its arms); a broken collarbone = that arm hangs.
2. **Organs in X-ray** (cartoon, Mild): a heart, 2 lungs and a stomach as simple soft shapes inside the chest glass, glowing.
   - A hit there: the heart = an instant KO with a flat-line beep; the lungs = coughing and slow for 10 s; the stomach = doubled over 3 s.
3. **The bone counter:** on PC the body card says "BONES BROKEN 7". On the phone there is NO hit card (the owner asked 3 times): only the KO pop says "7 BONES!". A record per player: "MOST BONES IN ONE RAGDOLL" on the leaderboard.
4. **The X-ray KO moment:** 0.4 s of slow motion on every KO you cause (at most 1 per 6 s), the skeleton showing with the broken bones flashing. This is the store-page moment.
5. **Proof:** a capture series on one chest from the first hairline to shattered, the organs' reactions, the counter, the KO moment. PC and phone; quality-score 9+ on "satisfying, like breaking chalk".

---

## F. STORE PAGE (the first thing a player sees; the owner makes the images)

1. **`docs/CTR_PROMPTS.md` v2:** rewrite every prompt to the blocky body and the mild_heavy look, with the reference picture's style:
   - the glossy 3D render, a thick outline, a big readable face;
   - X-ray bones breaking;
   - purple blood spraying (unrealistic);
   - a flying body.

   One icon prompt and 3 thumbnails (X-RAY, SPLAT, LAUNCH).
2. **`STORE_TEXT.md` v7:**
   - the title "Ragdoll Anatomy 🩸" (or 💥);
   - line 1: "Break EVERY bone. Watch it in X-ray.";
   - then 4 short lines, only what is live.
3. **The owner tests the icons** with Roblox's thumbnail experiments (one line in the final message).

---

## G. CHECK THE WHOLE GAME AGAINST THE NEW BODY (the old features)

- Every machine, creature and vehicle that holds a body was tuned on the v6 sizes:
  - the gyro, the press, the spider and the washer;
  - the shark, the bear, the T-rex and the dog;
  - the cannon, bowling, the stretcher, the boxing ring, the bench and the seesaw;
  - the cars, the bike and the wheelchair.
- One staged capture each (the SMOKE ROUND's stagings). Fix only what looks wrong (a body inside a jaw, a seat too high).

---

## H. THE OTHER GORE LEVELS (built, OFF; only on the owner's word)

1. **`moderate`:** BLOOD "red" (`Anatomy.BLOOD` (150, 14, 20)), sprays and pools at 40 % of mild_heavy (light), no meat.
2. **`restricted`:** SEVERING on at the 4 limbs and the head.
   - The old `VitalsService.sever` moved to the block parts: the joint lets go, a stump cap on both sides, a spray.
   - It needs damage over 100 on that joint's bone (SHATTERED first).
   - Heavy red.
3. Each level: a capture set. The questionnaire answers for it go in `docs/MATURITY.md` (the owner sends them).

---

## I. DO IT LIKE THE BIG ONES (owner 29 Nov: "nothing locked per machine; do exactly as the biggest Roblox ragdoll games do right now")

**What the leaders do (web research, 29 Nov 2026):**
- **Hyper Realistic Ragdoll** (on Roblox's Top Playing Now in Nov 2026; the most popular and most complete ragdoll game):
  - dummy NPCs spread over the whole map;
  - MOST WEAPONS FREE FROM THE START, no real progression; a few extra by in-game cash or a kill milestone (the grenade at 50); premium ones for Robux;
  - grab with the mouse, the scroll wheel sets the distance, then throw;
  - a hotbar of about 10 weapons on 1-0;
  - a BODY SCAN that shows the dummy in X-ray with its broken bones;
  - players chase KOs.
- **Ragdoll Playground:** grab and fling; slow motion on G; black holes, tornadoes, meteors and time stop.
- **Admin Ragdoll Engine:** fling OTHER PLAYERS, run NPCs over with a car, F to ragdoll yourself.
- **New hits on the November chart:** Ragdoll Soccer and Realistic Ragdoll MMA, both multiplayer, playing against each other.

**What we change:**
1. **Everything open from the start (`ALL_OPEN`).** (The leader's screenshots show a top bar "Unlock: Handcuffs 115/120": a few EXTRA tools come at KO milestones with a progress bar. Do the same: every machine and the normal weapons open, and 3-6 extra tools on a top bar "Unlock: X n/m"; never a machine.)
   - Every machine is always open. Every weapon that is unlocked by KOs today (`Shared/Toys.luau` unlockAt, 72 steps up to 1,600 KOs) is free from the first second.
   - Weapons sold for Robux stay paid (WeaponShop, MapShopService), as the leaders do.
   - KOs stay as the SCORE: the counter, the leaderboard, the badges, and cosmetic rewards (weapon skins and death-effect colours at KO milestones). Never a lock.
   - Remove the "Next: x / y KOs" lock text (NEXT_TOTALS becomes "KOs: 37 · best 120"), and the WEAPONS wiggle on unlocks (WEAPON_WIGGLE has nothing to show).
   - Check the economy: what Bolts are still for (cosmetics, GOD MODE patterns).
2. **The weapon bar like theirs:** up to 10 favourite weapons on 1-0 (PC) and a scrollable bar on the phone. The full list opens from WEAPONS.
3. **Grab, hold at a distance, throw:** the scroll wheel (PC) or a slider (phone) sets the hold distance, as Hyper Realistic Ragdoll does (GrabController).
4. **BODY SCAN:** aim at a body and press the scan key (PC) or the X-ray button (phone). A card shows that body's bones (the E-batch counter and the broken-bone list) on PC; on the phone only the X-ray view, no card.
5. **Ragdoll yourself:** check our own key works on every device (the RAGDOLL button exists on phones).
6. **Multiplayer like Ragdoll Engine and the MMA and soccer hits:** an obvious PLAY WITH OTHERS button on the HUD (the multiplayer place: fling each other, shared machines), and later a short PvP mode (ragdoll MMA, ragdoll soccer) as an event. Solo stays the default; the button is never hidden.

7. **The unlock bar like the leader's:** top right, a trophy, "Unlock: Handcuffs" and "119 / 120", with a thin green progress bar under it. It replaces our Next pill (NEXT_TOTALS). It shows the next of the 3-6 extra tools; it is never about a machine.
8. **The HUD side by side with the leader's** (`art/reference/leader_scan_*.png`, `leader_bodies_blood.png`, `leader_body_standing.png`):
   - **Left column:** Revive, Scan, then Shop and Multiplayer, then Lab and Tools (square tiles with an icon and a label, a green "!" for news).
   - **Right side:** round buttons with icons and labels: Drop, Aim, Fall, Fire, View, Run, the big Jump. With the hand or empty hand: Push, Fall, View, Run, Jump.
   - **Bottom:** a hotbar of 8 square slots with < > arrows (hand, gun, fist, talk, carry, kick, club, shovel), the selected slot with a white border.
   - **Top right:** Maps and Events (with the charges badge).
   - Nothing else on a phone. Capture each state next to the leader's; quality-score 9+.

**Proof:** a capture of a fresh account with every weapon in the bar at second 0; the scan on PC and phone; a grab at 3 distances; the multiplayer button. Then measure the like ratio and the median minutes for 2 live days.

---

## J. AROUND THE RAGDOLL (the cloud's review, 29 Nov; after batch I)
1. **Phone FPS beyond the skin.**
   - Today: 89 per-frame hooks on the client (FxController 4, BloodFx 4, HudV3, HospitalCharts, Speedometer, RocketPilot, BowClient, StuntHud, HitWords, EventShop and more), 117 modules started at join, 72 ScreenGuis made in code.
   - Fix: one frame scheduler where each system runs only while it is needed; start rare modules on first use; merge the ScreenGuis.
   - Measure: client script time on the A06 profile, before and after.
2. **The script errors:** 12-27 % of visits had errors (it was 3-7 %). Each live build: read the top 10 error signatures from Session_v1 and fix them.
3. **A reason to come back on phones:** PHONE_QUIET hides the daily gift on phones (D1 is about 1 %). Add a quiet daily gift chip on phones: no pop-up, a small number on the chip.
4. **The switch clean-up:** 575 Config switches (510 on). After batch A, delete the OFF paths of every switch that is proven ON, and the switches with them (RUN.md 4.3). Aim: under 250.
5. **The walker flings at boot** (about 1 a boot, caught by the guards): stage a walker heading for Aquarium#2 from the spawn, log on the client, find the cause.
6. **Studio saves must never go live again:** check the live place version numbers do not move without a gate (CAUSE 0 in RUN.md).

## Measuring after each live build (always, from `tools/SessionReport`, per build and device)
- The like ratio (the owner pastes it), the share of phone visits that leave within 60 s, the median minutes, and the phone fps p5.
- Write them in RUN.md under the batch. If a build is WORSE than the one before on any of them, the next item is finding why, before anything new.

## What the owner does (only this, in the final message)
1. Alt+P after each "Klar" line.
2. The new icon and thumbnails from the CTR_PROMPTS v2 (ChatGPT), and the thumbnail experiment.
3. The questionnaire stays Mild (heavy unrealistic blood). Change nothing unless the gore level changes.
4. Write "moderate" or "restricted" ONLY if he wants red blood (13+) or the limbs off (18+ ID only).
