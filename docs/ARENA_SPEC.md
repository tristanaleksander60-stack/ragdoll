# ARENA_SPEC: every button, every move, every physics number (RAGDOLL FIGHTS v1)

The build session works ONLY from this file plus `ARENA_PLAN.md` (order, rules, cut list). No design thinking is needed: every value is here. Change a number only in `Shared/Arena/ArenaTuning.luau`, never inline.

**Own identity, never a copy.** We use the genre's conventions (an HP bar bottom-left, a big punch button bottom-middle, levels next to names, streaks, a belt, a schoolyard court) but our own:
- characters: COACH BONES and the bot crew below;
- theme: X-ray and bones; colours: bone white #F2EEE3, X-ray cyan #4FE3FF, hit red #FF3B3B, gold #FFC83D, ink #14161C;
- icons: drawn in our DrawnIcons style;
- font: our UI kit;
- map: our existing City map from `OutdoorMaps`.

No names, characters, layouts or art from another game.

---

## 1. HUD (one layout; phone first; positions in scale of the screen)

| Element | Where | What |
|---|---|---|
| **HP bar** | bottom-left, x 0.04..0.32, y 0.90..0.94 | 10 segments, red, a white flash on a hit; drains with a 0.3 s lag ghost |
| **STAMINA bar** | under HP, y 0.945..0.96 | 10 segments, cyan; dodge costs 3, run drains 1/s, a held block 0.5/s; refills 2/s after 1 s of rest; empty = no dodge or run |
| **Move hints** | above HP, y 0.86 | PC: three chips "Q SLAM · R ELBOW · E KICK" with the key in a bone-white square; pad: the pad glyphs; phone: none (buttons instead) |
| **FISTS button** | bottom-middle, 0.5, y 0.92, 88 px (phone 110) | A round button with a fist icon; key chip "1". Tap = fists up/down (a toggle). With fists up on PC, LMB punches |
| **VIEW chip** | right of FISTS | "V": first/third person |
| **Rank pill** | above HP, x 0.10 | "ROOKIE 1:30" (gold text, black outline): the rookie shield's countdown (see 5.4); after it, the level and rank ("LV 3 · BRAWLER") |
| **Cash** | top-middle, y 0.03 | a cash icon + "$0" (big, white, black stroke); +$ pops float up |
| **Daily spin bar** | top-middle under cash, only on the block | "SPIN IN 4:59" fills; claim = a wheel (phase B) |
| **Left menu** (phone and PC) | left edge, x 0.02, y 0.30..0.80, 76 px squares, labels under | SHOP, BAG, GIFT (with a timer badge), PARTY (key P), THE PIT (a NEW tag) |
| **Settings** | bottom-left corner | a gear |
| **People board** | top-right, can be collapsed | Roblox's player list with leaderstats **Level** and **Cash** |
| **Over every fighter's head** | | `[LV] NAME` with the level in a small gold box, then a 5-segment green HP bar; "OUT" in red when down; a flame icon and the streak number when ON FIRE; a gold "BELT" tag; a "BOUNTY $X" tag |

**Phone fight buttons** (only with fists up), bottom-right arc, 1.15x the thumb's reach:
- PUNCH (big, 120 px)
- KICK
- ELBOW
- SLAM
- BLOCK (hold)
- DODGE

A RUN toggle sits over the thumbstick, at its top right. Every button 84 px+ with a 12 px gap. Pressed = shrinks to 0.92 with the pressed colour.

---

## 2. Inputs

| Action | PC | Pad | Phone |
|---|---|---|---|
| Fists up/down | 1 | DPad Right | FISTS |
| Punch | LMB | R2 | PUNCH |
| Block (hold) | RMB | L2 | BLOCK |
| Dodge | Space | A | DODGE |
| Kick | E | B | KICK |
| Elbow | R | X | ELBOW |
| Slam (grab) | Q | Y | SLAM |
| Run (hold) | Shift | L3 | RUN toggle |
| View | V | R3 | VIEW |
| Party | P | | PARTY |
| Jump | none: there is no jump with fists up (Space is dodge); fists down = normal Roblox jump | | |

The client sends only `ArenaIntent(kind, aimDir)` through `Net`. The validator: kind in the move list, aimDir a unit Vector3, at most 15 per second per player.

---

## 3. Every move (the server decides hit, damage and state; the client animates at once and is corrected)

Common rules:
- **Reach:** a cone in front of the attacker's root: a range per move, a half-angle of 40 degrees, the target's root within. Height within 4 studs.
- **Auto-face:** when a move starts, the attacker turns (0.08 s) to the nearest valid target within 12 studs in a 120-degree front arc.
- **A valid target:** fists up, not OUT, not in i-frames, not your party member, and not shielded (a rookie shield vs a non-rookie).
- **Hitstun:** the victim cannot act; their walk speed is 4.
- **Knockback:** server-side, `ApplyImpulse` on the victim's HumanoidRootPart toward the hit direction, mass x speed (Δv below). A player avatar is client-owned, so knockback is sent to that client too (`ArenaKnock(dv)`), and the client applies it the same frame.

| Move | Startup | Active | Recovery | Range | Damage | Stamina | Hitstun | Knockback Δv | Notes |
|---|---|---|---|---|---|---|---|---|---|
| **Punch 1** (jab L) | 0.10 | 0.08 | 0.12 | 5.5 | 6 | 0 | 0.20 | 4 | combo window 0.55 s |
| **Punch 2** (cross R) | 0.10 | 0.08 | 0.14 | 5.5 | 7 | 0 | 0.22 | 5 | |
| **Punch 3** (hook) | 0.16 | 0.10 | 0.30 | 6 | 11 | 0 | 0.35 | 14, plus 6 up | combo ender; a hook knocks the head aside (procedural head turn 35 degrees) |
| **Elbow** | 0.14 | 0.08 | 0.35 | 4 | 14 | 1 | 0.40 | 10 | short range; ignores 50 % of block |
| **Kick** | 0.30 | 0.10 | 0.40 | 7 | 16 | 2 | 0.45 | 22, plus 4 up | **breaks a block** (a blocker takes the full hit and is stunned 0.6 s) |
| **Slam** (grab) | 0.20 | 0.15 | 0.55 | 4.5 | 22 | 3 | none: the victim is ragdolled | see 4.3 | fails on a dodging or blocking target ("WHIFF", 0.5 s recovery) |
| **Stomp** (punch on an OUT body within 4.5 studs) | 0.25 | 0.10 | 0.35 | 4.5 | finishes | 0 | | 0 | the FINISH (4.4) |

**BLOCK:**
- Held: incoming damage x0.2, except an elbow x0.5 and a kick that breaks it.
- You move at 60 % speed and cannot attack.
- Hitstun on you x0.5.
- **Parry:** a block started within 0.18 s before a punch or elbow lands stuns the attacker 0.7 s; a white flash and a "PARRY!" pop.

**DODGE:**
- A 12-stud dash in the stick or WASD direction (backwards if none) over 0.28 s.
- I-frames for 0.25 s; stamina 3; cooldown 1.0 s.
- A dodge into a slam makes the slam whiff.

**RUN:** walk speed 16 becomes 24; stamina 1/s; it stops at 0 and when you attack.

**Fists down:** normal Roblox walking (speed 16) and jumping; you cannot hit or be hit (valid-target rule).

### HP and the get-up
- 100 HP.
- **Regen:** 4 HP/s after 5 s without damage, up to 100.
- At 0 HP: **OUT** (4.1).

---

## 4. Physics (the reason people pick us over the genre leaders)

### 4.1 OUT: the knockout ragdoll
- At 0 HP the victim goes to a real ragdoll: players through `PlayerRagdoll`/`PlayerBody` (their client goes limp, the server mirrors it); bots through `ActiveRagdoll` Out.
- **Launch:** on top of the last hit's knockback, in the hit direction:

| Last hit | Out speed (studs/s) | Up | Spin |
|---|---|---|---|
| Punch 1/2 | 16 | 6 | 0 |
| Hook | 26 | 10 | 4 rad/s round the vertical |
| Elbow | 22 | 8 | 2 |
| Kick | 34 | 12 | 3 |
| Slam | the slam's own path (4.3) | | |

- The physics extras on in ARENA: `LAND_TUMBLE`, `LIMB_DRAG`, `JOINT_RANGE`, `SURFACE_GRIP` (it rolls on landing and the limbs trail). All other lab-only extras stay off.
- **OUT lasts 5 s.** "OUT" over the head and stars circling it (3 star billboards rotating).
- **Get-up:** the body stands up (`PlayerBody` get-up) with **40 HP**, 1.5 s of i-frames and a white blink.

### 4.2 The KO card (X-ray): both the attacker and the victim
- At the KO instant: a 0.6 s slow-mo bubble around the victim (`SLOWMO_V2`, scale 0.25) on both screens. The camera holds still (no cut).
- The victim's body turns to **X-ray**: the skin goes 85 % transparent, the bone parts show (the Body Scan X-ray, reused); the broken bones glow red (#FF3B3B) and pulse twice.
- **Bones broken (virtual, server-picked):**

| Last hit | Bones |
|---|---|
| Punch | 1-2: jaw / nose / cheekbone |
| Hook | 2-3, from the head set |
| Elbow | 2-3: ribs / sternum / jaw |
| Kick | 3-5: ribs / femur / tibia |
| Slam | 4-7: spine / pelvis / skull / ribs |

  Plus 0-2 from where the body lands (`Anatomy` names).
- **The strip (bottom-middle, 2.4 s, then it slides away):** on the attacker's screen "KNOCKOUT · 6 BONES · HOOK +$25"; on the victim's "KNOCKED OUT BY NAME · 6 BONES". An X-ray skeleton icon on the left, the bone count big in cyan.

### 4.3 SLAM (the signature move)
1. Grab: the attacker's hands to the victim's chest; the victim is set limp (ragdoll) and welded to the attacker's chest by an AlignPosition at +2 up, +2.5 forward, 0.25 s up.
2. Lift: the attacker leans back 15 degrees.
3. Throw down: the align is released; the victim gets Δv = forward 18, down 30, with a spin of 6 rad/s about its side axis. The ground hit makes the dust ring, a big shake (amplitude 0.6, 0.25 s) and "SLAM!" on screen.
4. 22 damage. If it brings HP to 0, OUT with the slam's bones. Otherwise the victim lies 1.2 s (ragdoll) and gets up with 0.8 s of i-frames.

### 4.4 STOMP / FINISH
- A punch input near an OUT body within 4.5 studs: the attacker's stomp (the leg lifts and comes down hard).
- The victim's body gets Δv down 20 (a bounce), "FINISHED" in gold, a +$ bonus, and the badge NO GETTING UP the first time.
- The victim respawns at the block's spawn after 1.5 s, at full HP, with fists down, and gets 3 s of a spawn shield.

### 4.5 Hit reactions (not a KO): procedural, on every screen
- Each hit sends `ArenaFx("hit", victimId, zone, dir, strength)`.
- The victim's screen: a red edge vignette (strength x0.6) and a shake of 0.15-0.4.
- Every screen: the victim's Neck/Waist/Shoulder Motor6D `Transform` snaps away from the hit (head 20-35 degrees, waist 10-20) and springs back over 0.25 s (a damped spring, k 140, damping 18).
- A stagger step: HumanoidRootPart Δv of the move's knockback, 1-2 frames of tilt.
- The attacker's screen: a hit-stop of 0.05 s (0.08 for a hook or kick) as both animations freeze, a small shake, and a white hit spark at the contact point.

### 4.6 Bodies and collisions
- Fighters collide with each other (no ghosting), but not with their own ragdolled parts.
- An OUT body is pushable: walking into it shoves it, and a kick on an OUT body is allowed (it moves it, no damage).
- **The physics budget:** at most 12 fighters in ragdoll at once on the server; a 13th KO's body freezes after 2 s at rest. The bots' ragdolls are server-owned; players' are client-owned (as now).

---

## 5. Systems

### 5.1 The lesson: COACH BONES (our character)
- A big bot (BODY_LEADER rig x1.25 scale, a grey hoodie, an X-ray-print shirt, a whistle).
- The tag "[60] COACH BONES" with a green HP bar.
- In the lesson yard, first person forced for the lesson (it puts the player's own fists in view: the genre's way to teach fighting).
- Each step is a huge white word at the top-middle ("PUNCH"), an icon left of it, and the input glyph under it (a mouse or key chip, the pad button, or the phone button pulsing). It ticks off with a "✓" pop and a sound.

| Step | Word | Done when | Coach does |
|---|---|---|---|
| 1 | FISTS UP | 1 / the FISTS button | raises his fists |
| 2 | PUNCH | 3 punches land on him | holds his pads up, does not hit back |
| 3 | BLOCK | block 2 of his slow punches | telegraphs (a 0.6 s wind-up) |
| 4 | DODGE | dodge his kick | a 0.8 s wind-up kick |
| 5 | KICK | land a kick | a lazy guard |
| 6 | ELBOW | land an elbow up close | stands still |
| 7 | SLAM | slam him | lets himself be grabbed |
| 8 | FINISH | stomp him while he is OUT | lies OUT 8 s |

- At the end: "CLASS OVER" in big gold (not their words), the badge SCHOOLED, +$50, and a gate opens to the block.
- A SKIP button top-right after step 3, for returning players.
- Every step skips itself after 25 s (GUIDE_FAST). The lesson state is saved (`arenaLesson`).

### 5.2 Bots (the crew)
- 6 on the block, each with a name, a look (an outfit via HumanoidDescription), and a level:

| Bot | Level |
|---|---|
| RICO | 1 |
| JUNE | 2 |
| BIG MO | 4 |
| PATCH | 6 |
| DEX | 9 |
| THE DOC | 15 (holds the belt if no player does) |

- **AI tick: 0.1 s.** States:
  - Idle: wander and chill with fists down.
  - Engage: fists up when a fists-up player is within 25 studs and aggro allows.
  - Approach.
  - Circle: strafe at 5-7 studs.
  - Attack: picks a combo from the level's list.
  - Defend: block when the target winds up; the chance by level.
  - Dodge: a backstep on a kick wind-up.
  - Retreat: below 25 HP, back off 2 s, then come again.
- **Per level:**
  - reaction 0.45 s (L1) down to 0.15 s (L15);
  - block chance 10 % up to 60 %;
  - combos: L1 jab-jab; L4 adds the hook and kick; L9 adds the elbow and slam; L15 parries.
- **Aggro rules:**
  - A bot attacks a player only with fists up.
  - Never 2 bots on one player.
  - A ROOKIE (shield) is only attacked by bots of level 1-2.
  - A bot that is hit always answers.
  - **FIGHT ME:** when a newcomer leaves the lesson, RICO walks to them with a "FIGHT ME" bubble.
- **Fill rule:** fewer than 3 fighters within 60 studs of a fists-up player for 8 s sends a bot their way.
- **Bot KO:** the same OUT, card and finish. They respawn after 10 s at a bot spawn.

### 5.3 Cash, level and rank (profile fields ADDED; nothing old removed)
- **Fields:** `arenaCash`, `arenaXP`, `arenaKOs`, `arenaFinishers`, `arenaBestStreak`, `arenaLesson`, `arenaBelts`.
- **Cash:**
  - a KO gives $15 + 10 % of the victim's cash (players; the victim loses that 10 %, at least $0); bots give $10 x their level;
  - a finish adds +$10; a bounty pays its amount;
  - cash drops as a bag that pops toward the attacker (a visual only; it is credited at once).
- **XP:** a KO 20, a finish 10, a landed hit 1. **Level** = floor(sqrt(XP / 25)) + 1. The leaderstats show Level and Cash.
- **Rank names by level:**

| Levels | Rank |
|---|---|
| 1-2 | ROOKIE |
| 3-5 | SCRAPPER |
| 6-9 | BRAWLER |
| 10-14 | BONEBREAKER |
| 15-19 | HEAVY |
| 20+ | LEGEND |

### 5.4 The rookie shield
- New accounts (level 1-2), for the first 3 minutes on the block: only bots L1-2 and other rookies can hit them; others' hits show "ROOKIE" and do nothing.
- The pill "ROOKIE 2:59" counts down.
- It keeps beginners from being farmed in their first minutes, the biggest early-quit cause in PvP games.

### 5.5 Streak, ON FIRE, bounty, belt
- **Streak** = KOs since your last OUT.
- **3+:** "BOUNTY $(25 x streak)" over the head; whoever KOs you collects it.
- **5+:** ON FIRE (a flame emitter at the head, an orange-gold name, a toast to the server "NAME IS ON FIRE").
- **THE BELT (one per server):**
  - The first player KO on the block with nobody holding it gives it to the KO-er; THE DOC holds it otherwise.
  - A KO of the holder passes it.
  - The holder wears a gold belt (welded to the LowerTorso) and gets a gold beam marker (BillboardGui, AlwaysOnTop, MaxDistance 600) and +20 % cash on KOs.
  - A toast "NAME TOOK THE BELT"; the badge BELT HOLDER the first time.

### 5.6 Menus (left side; phase A ships SHOP, BAG and GIFT; PARTY and THE PIT show "SOON" in v1)
- **SHOP:** cash cosmetics (glove colours $200-1500, KO effects $800-3000: confetti, bones burst, a gold X-ray) and Robux passes (VIP x1.5 cash, Extra Bag Slots). Reuse the `ShopV9` shell with new tabs.
- **BAG:** owned cosmetics, equip.
- **GIFT:** the gift timer (2, 5, 10, 15, 25 min of play): cash, a glove colour, a KO effect.

### 5.7 Badges (the owner creates them and sends the ids; until then id 0 = not awarded)
- SCHOOLED (finish COACH BONES' lesson)
- OUT COLD (first KO on the block)
- NO GETTING UP (finish someone)
- ON FIRE (5 in a row)
- BELT HOLDER (take the belt)

### 5.8 Sound and feel (reuse the existing banks; `SoundManifest`)
- Punch: a thud and a whoosh, its pitch varied 0.95-1.05.
- Kick: heavier.
- Slam: a big boom with a crunch.
- KO: a bell ding, then a bone crack per broken bone (0.08 s apart).
- Parry: a ting.
- The crowd "OOOH" on a slam KO or a belt change.

---

## 6. The map: our City block
- `OutdoorMaps` City (the crossroads, buildings, cars) as the base, wintered by `ChristmasService` (snow ground, lights).
- **Add (parts, our style):**
  - a **schoolyard court** (asphalt, coloured paint squares, a chain-link fence with 2 gaps) as the main fight spot;
  - the **lesson yard** (a fenced gym corner, a punching bag, COACH BONES);
  - **benches** (chill spots);
  - a **spawn** at the court edge facing it;
  - the **leaderboard** board (top 10 KOs).
- The bounds: the block only (invisible walls 2 studs outside the sidewalks).

---

## 7. Analytics (SessionStats/Funnels; read by `tools/live_kpis.luau`)
- **Stages:** 1 Joined, 2 Lesson started, 3 Lesson done, 4 First KO, 5 First finish, 6 Min3, 7 Min5, 8 Min10.
- **Per visit:** KOs, OUTs, finishers, best streak, belt, cash earned, the lesson step at the leave.

## 8. BONE CAM (our take on the genre's "film the fights for views" idea; phase B, cut item 2.5)
The key is J, the pad's DPad Up, or the phone's camera button left of FISTS (a round button with a camera icon and a "J" chip).

**Open:**
- Your fists go down. A camera frame overlays the screen (rounded dark border).
- At the top-middle a "● REC 0:00" pill counts up.
- At the bottom: zoom chips 1x / 2x / 3x (the camera FOV 70/45/30) and a "HIDE UI" button (K).
- You walk and aim the view while recording. Max 60 s.

**What counts:** the server scores the recording, not the video. Every second it checks the fights in your view (within 60 studs, in the camera frustum):
- a hit: +5 views;
- a KO: +60;
- a slam KO: +120;
- a finish: +80;
- a belt change: +300;
- an **X-ray KO card on screen: x1.5**.

**Stop (J again, or 60 s):** a big card in the middle, "POSTED · 1,240 VIEWS · +$12": a red upload-arrow tile on the left, the views in white, the cash in green (views / 100, rounded up).

**Rules:** one post per 90 s; nothing is saved but cash and an added `arenaViews` total. It is a safe way to earn while chilling, and it pulls spectators to the fights.

## 9. The court ring (the main fight spot, from the screenshots' genre look, our own paint)
- In the middle of the schoolyard court: a big circle, about 40 studs across, with a thick red band (#E23B3B), a white inner line, and yellow dashed lane marks pointing in.
- At the ring's edge: benches, a decorated Christmas tree, and a SANTA NPC (level 99) who gives the daily gift (GIFT menu).

---

## 10. SQUARED UP: the one state that runs the game (owner 1 Dec, from the genre's screenshots)
Every player is either **RELAXED** (fists down) or **SQUARED UP** (fists up). This replaces the "fists down = safe" rule in 1b and 3.

| | RELAXED | SQUARED UP |
|---|---|---|
| Enter | spawn, respawn, after the lesson; **1 / DPad Right / the FISTS button** while squared up; or auto-relax after 6 s with no attack given or taken and no input held | **1 / DPad Right / the FISTS button**, any attack input (punch, kick, elbow, slam), or **being hit by anyone (AUTO SQUARE UP)**: the hit lands in full, then you are squared up at once, so you can answer |
| Body | the normal Roblox walk and idle; jump on | the fighting stance (procedural: elbows in, fists at the chin, knees bent 15 degrees, a slight bounce of 0.08 studs at 1.6 Hz); jump off |
| Speed | walk 16, run 24 (Shift/L3) | walk 11, run 18; strafing (the body faces the camera's look direction, `AutoRotate` off, the root turned each frame toward the camera's flat look, 720 degrees/s) |
| Camera | third person, Roblox default | third person over the shoulder (`Humanoid.CameraOffset` 1.6 right, 0.4 up), or first person if V |
| Can hit | no (an attack input squares you up first; that same input then fires on the next frame) | yes |
| Can be hit | **yes, by a squared-up player** (FFA); bots only start on squared-up targets but answer any hit; never with a rookie shield or a spawn shield | yes |
| HUD | the left menu (SHOP, BAG, DAILY, PARTY, THE PIT) and the top spin bar are shown | **the left menu slides out left** (0.25 s, Quad Out) and the spin bar fades; only these stay: the HP and stamina bars, the move hints, the camera button (J), the FISTS button, the VIEW chip and the cash amount; on a phone the 6 fight buttons slide in from the right (0.2 s) |
| Name tag | `[LV] NAME` | `[LV] NAME` and a 5-segment HP bar (the HP bar shows only when squared up or hurt) |

- **Server truth:** the player attribute `Squared` (bool) is set only by the server (from an intent or a hit). The client predicts the stance at once on an input and corrects on the attribute.
- **Sounds:** squaring up = a short fabric whip; relaxing = a soft exhale.

## 11. The menus (RELAXED only; left edge, stacked, 84 px icons with a label under; a "<" tab hides them all)
| Icon | Opens | v1 |
|---|---|---|
| SHOP (a cash stack; a red count badge on a new item) | section 12 | yes |
| BAG (a backpack) | owned items, tap to equip | yes |
| DAILY (a gift box; a "READY" or "1:29" chip) | playtime gifts, the group reward, the advent calendar (`AdventService`, reskinned) | yes |
| PARTY (two faces, key P) | invite friends | v1.1 (shows SOON) |
| THE PIT (a ring, a NEW tag) | ranked queue | v1.1 (shows SOON) |

- **Top-middle:** `$459` (big, with a cash icon), and under it "NEXT GIFT 1:29" with a gold progress bar.
- **World marker:** floating gloves with "1V1" over THE PIT's entrance (SOON in v1).
- **Toasts, top-right:** "ZAY TOOK THE BELT" with a belt icon; "NAME IS ON FIRE".

## 12. The shop (cash cosmetics; our own look: a dark X-ray-film frame, bone-white edges, cyan glow lines)
Tabs down the left: **GLOVES · KO FX** (v1), then **SLAMS · EMOTES** (v1.1), and **PASSES** (Robux).

Each card:
- a rounded frame by rarity (common grey, rare blue, epic purple, legendary gold with a crown);
- the item picture;
- the NAME in big white;
- a one-line effect;
- a price button: gold with "$900", green "EQUIP" when owned, grey "EQUIPPED".

| Tab | v1 items (cash) | Effect |
|---|---|---|
| GLOVES | Tape (free), Red $500, Ice $1,500, Gold $8,000, X-Ray (glowing cyan bones) $20,000 | the hands' colour and material and a tape wrap (welded parts on the hands only) |
| KO FX | Stars (free), Bone Burst $900 (bone pieces fly out), Flatline $3,000 (a heart-monitor line over the body), Bell $20,000 (a bell rings, a ring of light) | plays at the victim on your KOs |
| PASSES | VIP (existing pass: x1.5 cash, a VIP tag) | Robux, through `Purchases` |

The cash rate is about $100/min with KOs, so the first buy comes at about 5 min.

## 13. Rewards
- **JOIN THE GROUP:** a card in DAILY: "JOIN THE GROUP · FREE CANDY GLOVES" with a green JOIN button.
  - It opens `GroupService:PromptJoinAsync`.
  - The server checks `player:IsInGroupAsync(Config.GROUP_ID)` on join and every 60 s while the card is open.
  - The reward (the Candy Cane gloves and $500) is given once (a profile flag `arenaGroupReward`).
  - Roblox allows rewarding a group join. A like or favourite is never rewarded.
  - The owner sends `GROUP_ID`; while it is 0 the card is hidden.
- **CODES:** RAGDOLLFIGHTS ($500), BONES ($250), and GROUPFIGHT (for group members only, $1,000 + a tag). Use the existing codes system.
- **PLAYTIME GIFTS:** at 2, 5, 10, 15 and 25 min of play this visit: cash, then a glove, then a KO FX.
- **ADVENT:** reuse `AdventService`; milestones at 10, 20 and 30 doors (gloves, a KO FX, the X-Ray gloves).

## 14. What is guaranteed, and what is not (the owner asked for a 10/10 guarantee)
**Guaranteed by this spec and plan:**
- every button, state, number and screen is decided (no design guessing in the build);
- the v1 scope below fits about 5 hours;
- server-authoritative;
- saves only added to;
- phone first;
- no compile errors.

**Not guaranteeable by Claude:**
- **"Feels 10/10"** needs play: the owner's 2 tests and Config tuning after them.
- **"Looks 10/10" at the genre leaders' level** needs hand-made art: textured frames, rendered item pictures and hand-keyed animations.

v1 uses:
- the UI kit and drawn icons;
- `generate_texture` for 2-3 frame textures;
- procedural animations;
- Creator Store props.

The look is clean and consistent, not their art level.

**The fastest path to their level after v1:**
1. An animation pack for the 7 moves (the biggest single upgrade).
2. Rendered shop pictures.
3. 3 frame textures by a UI artist.

**v1 (the 5 hours):**
- the lesson;
- RELAXED/SQUARED UP with auto square-up;
- the 7 moves;
- OUT, the X-ray KO card, finish, respawn;
- bots;
- the rookie shield;
- streak, bounty and the belt;
- cash, level and rank;
- the HUD with menus that hide;
- SHOP (GLOVES, KO FX, PASSES);
- DAILY (playtime gifts, the group reward, advent reuse);
- badges;
- codes;
- Christmas on the block;
- the store text.

**v1.1 (the next run):**
- THE PIT ranked (1v1 with bot fill);
- PARTY;
- BONE CAM;
- the SLAMS and EMOTES tabs;
- a spin wheel;
- quests.

---

## 15. NETCODE: how a hit feels instant on every device and is still fair
The players' avatars are client-owned (Roblox default). The server decides every hit; the attacker's screen predicts.

**The loop of one punch (the timeline in ms, a 120 ms round trip as the example):**
1. **t=0 (attacker's client):**
   - Input read on `ContextActionService` (one binding per action and device; section 17).
   - The client checks its local cooldown and stamina; if OK it plays the move's animation at once (`ArenaAnim`) and plays the whoosh sound.
   - It sends `ArenaIntent(kind, seq, clientTime, aimDir)`; `seq` is a counter per player.
2. **t = startup (100 ms, still on the client):** the client runs its own hit cone against the other characters as it sees them.
   - On a local hit: the impact sound, the spark and the hit-stop on its own screen at once (**prediction**).
   - It marks `seq` as "predicted hit".
3. **t≈60 (server receives the intent):**
   - Checks the state, cooldown and stamina (server copies).
   - **Lag compensation:** the server keeps the last 400 ms of every fighter root's CFrame (a ring buffer at 20 Hz, `ArenaHistory`). It rewinds the victims to `serverNow - min(ping/2 + 50, 200)` ms and tests the cone (range +0.75 stud of slack) against those positions.
   - Hit: damage, state and `ArenaHit(seq, victimId, dmg, kind, dir)` to **all** clients.
   - Miss: `ArenaMiss(seq)` to the attacker only.
4. **t≈120 (attacker gets the answer):**
   - A confirmed predicted hit: nothing more (it already played).
   - A predicted hit that missed: no rollback of the visuals (it is under 0.2 s and reads as a near miss), but no damage number. The HP bars only move on server truth.
   - A server hit the client did not predict (a lagged target): play the impact now.
5. **Victim's client:** on `ArenaHit` the hit reaction, the knockback (4.5) and the screen effects.

**Fairness rules:**
- **Trades:** two hits in the same server frame both land.
- **Dodge vs hit:** decided on the server at the rewound time. If the victim's dodge started (server time) before the hit's active frame, it misses.
- **Block:** the victim's `Block` state on the server at the hit's server time (no rewind for the victim's own defence: block is a commitment).
- **Parry window** (0.18 s) measured on the server, plus 60 ms of slack for the victim's ping/2 at most.
- **A moving target's reach:** the server's rewound cone, never the client's claim. A client claim of "I hit X" is a hint only and is never trusted.

**Rate and validation:**
- `ArenaIntent` at most 15/s.
- `seq` must increase.
- `clientTime` is only used to cap the rewind, never to grant a hit.
- A cooldown hit early by under 40 ms is buffered to its exact time (input buffer); earlier, it is dropped.
- The input buffer on the client is 150 ms: a punch pressed during the last 150 ms of recovery fires the moment recovery ends (this is what makes combos feel smooth on phones).

## 16. Body physics of a fighter (not OUT)

**Moving:**
- `Humanoid.WalkSpeed` set by the server from the state (section 10) and also on the client (prediction).
- Acceleration feel: the client lerps its own move vector 0 to 1 over 0.08 s when squared up (a weighted step).

**Knockback on a client-owned avatar:**
- The server sends `ArenaKnock(dv, stunTime)` to the victim's client.
- That client sets `Root.AssemblyLinearVelocity += dv` the same frame, puts the Humanoid in `PlatformStand = false`, and for the stun time **zeroes the move input** (the player cannot walk out of a hit).
- A wall within the knockback path: the body stops at the wall (physics), with a wall-thud sound if the speed is over 12.
- **Air knockback:** dv.Y over 6 lifts the body. In the air there is no control until landing (the stun lasts at least until grounded, a max of 1 s).

**Hit-stop:**
- On a landed hit both the attacker's and the victim's animations freeze for 50 ms (hooks and kicks 80 ms) on every screen that sees it. The physics does not freeze, only the animation player and the procedural rig.
- The camera shake starts after the freeze.

**Hit reaction spring** (on every screen, procedural, about 0.25 s):
- The victim's `Neck.Transform` rotates away from the hit direction by `20 + 15*heavy` degrees; `Waist` by `8 + 10*heavy`; the shoulders flinch 10 degrees.
- A damped spring back: stiffness 140, damping 18.
- A hit from behind tips the head forward.

**Collisions:**
- Fighters collide with each other (a CollisionGroup "Fighters" with Fighters on).
- Their own limbs do not (the default).
- The OUT ragdoll is in the group "Down": it collides with the world and Fighters, but a Fighter walking into it pushes it (the body weighs `PHYSICS.MASS` x1; a player is not stopped by it).

**Edges and falling:**
- The block has no drops.
- Any fighter under `y < floor - 30` respawns at once with no KO credit (a safety net, `ArenaMain` checks it every 0.5 s).

## 17. Every device, in detail

### PC (keyboard and mouse)
- **Bindings (ContextActionService, priority high while squared up):**
  - LMB punch, RMB block (held), Space dodge, E kick, R elbow, Q slam;
  - 1 square up/relax, Shift run (held), V view, J camera, P party, K hide UI (in the camera);
  - WASD move.
- **Squared up, third person:**
  - The mouse turns the camera (the default); the body strafes to face the camera's look.
  - The cursor is hidden and locked to the middle (`MouseBehavior.LockCenter`), with a small white dot crosshair (4 px).
  - Relaxed: the default free mouse.
- **First person (V):** `CameraMode` Classic with `CameraMinZoomDistance = CameraMaxZoomDistance = 0.5`; the local arms and fists are drawn (the arms' `LocalTransparencyModifier` = 0, the head hidden).
- **Aim:** there is no aim assist on PC. The hit cone is the aim (40 degrees half angle). Auto-face only snaps within 12 studs to targets inside 60 degrees of the camera look (so the camera, not the auto-face, decides on PC).

### Console (gamepad)
- **Bindings:** R2 punch, L2 block (held, analog over 0.3), A dodge, B kick, X elbow, Y slam, DPad Right square up, L3 run (a toggle), R3 view, DPad Up camera, Start menu.
- **Sticks:** left move, right camera; the right stick sensitivity is 1.2x the default while squared up.
- **Soft lock-on:** while squared up the nearest fighter within 18 studs and 45 degrees of the camera look is the target.
  - The camera drifts toward them at 25 degrees/s when there is no right-stick input for 0.4 s.
  - The auto-face snaps to them.
  - A small white chevron is over their head.
  - Flick the right stick over 0.8 to switch targets.
- **Haptics:** `HapticService` on the attacker: punch 0.25 for 60 ms, kick/slam 0.6 for 120 ms, KO 1.0 for 200 ms. On the victim: a hit 0.4 for 80 ms.
- **UI navigation:** the menus are selectable (`GuiService.SelectedObject`); B closes a window.

### Phone (touch, landscape)
- **Layout:**
  - The Roblox thumbstick on the left (the dynamic thumbstick).
  - The right thumb: the fight button arc, the PUNCH center 140 px from the right edge and 150 px from the bottom, 120 px diameter; KICK above-left, ELBOW above, SLAM above-right, BLOCK left (hold), DODGE right.
  - The others 84 px with a 12 px gap.
  - The FISTS (1) button and J and V on the bottom middle as in section 1.
  - The camera: drag anywhere not on a button (the default touch camera).
- **Assist** (phones need it; a finger cannot aim and turn at once):
  - **Auto-face** within 12 studs and 90 degrees of the body's facing (a wider cone than PC).
  - **Lunge:** a punch on a target 5.5-8 studs away dashes the attacker 2.5 studs toward it during startup (a step-in).
  - **Target lock:** the last fighter you hit or who hit you stays the target for 3 s (the auto-face prefers them).
- **Holds:** BLOCK is held. A tap of 0.1 s gives a 0.3 s block (enough to parry with a tap: phones parry by tap). A tap on DODGE uses the thumbstick direction, or back.
- **Haptics:** `HapticService` if supported, the same values as the pad, halved.
- **Readability:** the HP bars over heads are 1.3x larger on phones; the move hint chips are hidden.

### Tablet
Like the phone, with the buttons at 1.15x and the PUNCH at 130 px (bigger screen, same thumbs). Portrait is not supported: `ScreenOrientation` LandscapeSensor (already set).

### Performance budget (all devices; the FULL_SERVER_FX rules stay on)
- 12 players + 6 bots on the block.
- Phone target 40 fps with this.
- Others' hit sparks are capped by the existing quality level.
- Ragdolls at once: 12. The 13th freezes after 2 s at rest (4.6).
- The KO X-ray card hides the X-ray bone parts beyond 80 studs from the camera (the card shows only for your own KOs, the ones you suffer, or within 40 studs).
- The history ring buffer: 18 fighters x 8 samples, about 2 KB.

## 18. Move frame data on every device (the same server numbers; only the input differs)
Section 3's table is the truth for all devices. The only device differences:
- the phone's lunge and wider auto-face (17);
- the pad's soft lock (17);
- the tap block on touch (17);
- the input buffer of 150 ms everywhere (15).

No device does more damage or reaches further on the server.

## 19. Edge cases (each must be handled by the build; the owner's tests check the first five)
1. **Hit while relaxed:** the hit lands in full, then auto square up (10). The victim's next input works at once.
2. **Two attackers on one victim:** both hits land. Hitstun does not stack beyond 0.6 s. After 3 hits in 1 s the victim gets 0.4 s of i-frames ("breaker"), so you can never be juggled forever.
3. **Slam vs slam at the same time:** the server's first intent wins; the second whiffs.
4. **A KO during the victim's own attack:** the victim's move is cancelled; no damage from it.
5. **Leaving during a fight:** a KO is credited to the last hitter within 5 s (cash 50 %, no streak).
6. **An attack on a teammate (PARTY, v1.1) or a shielded rookie:** no damage, a grey "SHIELD" pop, no auto square up.
7. **Stomp on a body that got up this frame:** it misses (the server state).
8. **A belt holder who leaves:** the belt goes to THE DOC until the next player KO.
9. **A knockback into a car or a wall:** the physics stops it, and a speed over 12 gives a wall-thud plus 4 extra damage (a wall combo).
10. **The network owner of an OUT player body** stays the player. If the player leaves, the server takes the body and it is removed after 2 s.
11. **Lag over 400 ms:** the rewind caps at 200 ms. A very laggy attacker misses more; the victim is never punished for the attacker's lag.
12. **Exploits:**
    - speed: the server checks the root's distance per 0.5 s, max (run speed + dash) x 1.3; over it, the player is moved back;
    - teleporting into reach: the hit cone uses the server's position history, not the client's;
    - spamming intents: the rate limit and cooldowns;
    - god mode: HP lives only on the server.
