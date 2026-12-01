# ARENA_PLAN (owner 1 Dec 2026: "all in on Ragdoll Arena, match the vibe of Square Up, the best name, new everything")

This replaces the lab as the game. It is NOW item 0 in `docs/RUN.md`, ahead of SESSION_TIME_PLAN; that plan's own rules (feature freeze, one measured change per publish, `tools/live_kpis.luau`, no reviewer subagents, cheapest) apply here too.

## 1. What we are making
**A street fighting game with real ragdoll physics.**
- Square up against anyone on the block, punch, block, grab and throw.
- A knockout sends the body flying as a real ragdoll.
- Every KO ends in an **X-ray replay** that shows the bones you broke.

Nobody else has that last part: Square Up has faces and bruises, we have the skeleton.

**The reference: Square Up (Hilarix Studios).** What to match:
- **The vibe:** a sunny city block with a basketball court, brick buildings and snow for Christmas; Roblox characters with big expressive faces and bruises; a chunky, readable UI.
- **The loop:** walk up to someone and SQUARE UP (a 1v1 duel in the open); THE PIT for ranked 1v1, 2v2 and 3v3.
- **Live ops:** an "update" event card each week, a Christmas update, and a "???" teaser event (Sunday 20:00).
- **Store page:** one hit frozen at the moment of impact (fist on face, cap flying off, snow).

**Name (recommended, and the owner can change it on the Creator Hub):**
- **RAGDOLL FIGHTS 🦴 [🎄 XMAS]**
- Why: "ragdoll" is the word the ragdoll players search; "fights" says the action in one word; 🦴 is our angle.
- Other options: "Ragdoll Brawl", "Break Bones", "Knockout Ragdolls".
- Before the title goes live: search Roblox for the name and pick the one with no big game already on it.

**Keep:**
- kid-friendly (Mild): no blood; bruises, stars and X-ray bones only;
- toy-like hits;
- cosmetics only for Robux.

## 2. The hard truths the build must answer
1. **5-10 players online means no matchmaking.**
   - There must always be someone to fight: **bot fighters** (our active-ragdoll NPCs with the NPC_COMMANDS attack, now as real opponents with punch and block timing). A bot fills any duel or pit slot in 5 s.
   - Real players are matched first.
2. **Phones are 80 % of the players.**
   - Four big buttons: PUNCH, HEAVY (hold), BLOCK, GRAB.
   - Auto-face the nearest opponent.
   - Nothing else on screen in a fight.
3. **The first 15 seconds:**
   - You spawn on the block, and a bot walks up: "SQUARE UP?"
   - One tap and you are fighting. No menu, no guide wall.
4. **The physics must never look broken.**
   - Fights use the player avatars (PlayerRagdoll: the player's own body goes limp on a KO) and the bots.
   - The KO launch is tuned to look great every time.
   - Any physics trick that can float or jitter stays off here.

## 3. What we reuse (grep before building anything)
- **Players hitting and throwing each other:** `PlayerGrab`, `PlayerRagdoll`, the hit path in `HitService`, the Glove toy's feel.
- **Damage, bones and KO:** `VitalsService`, `Anatomy`, the X-ray of the Body Scan, and the sled build's autopsy card and slow-mo X-ray replay (`Sled/*`, `SLOWMO_V2`).
- **Rounds, lobby, countdown and podium:** `Sled/SledRounds`.
- **Mode switch:** the SLED_CRASH pattern in `Server/Main` and `Client/Main` (start only the mode's systems). Add `Config.ARENA`, and the lab code stays behind it untouched.
- **Saves:** `ProgressService` and its profile. Add fields only; old players keep everything.
- **Shop and passes:** `Shop`, `Purchases`, `ShopV9`.
- **Christmas:** `ChristmasService` and `ChristmasFx` (snow, hats).
- **Analytics:** `Funnels` and `SessionStats`, which `tools/live_kpis.luau` reads.

## 4. The build, in phases (each ends: compile in Edit, length check, commit, Danish test list, "Klar: tryk Alt+P (vX)")

### A. The block and the fight (the whole core; do not go on until it is fun)
- [ ] `Config.ARENA`: Main starts the arena mode only (the SLED_CRASH pattern).
- [ ] **The block:**
  - one compact city court map: basketball court, brick walls, a few props, snow;
  - Creator Store models through the malware pass, then saved by the owner;
  - spawn at the court's edge.
- [ ] **Combat, all on the server:**
  - punch combo (3 hits), heavy (hold, guard break), block (less damage, a stagger window), grab and throw;
  - "Balance" damage; at 0 a KO: a real ragdoll launch, and the X-ray replay of the bones broken (2-3 s) on both screens;
  - getting up after 3 s.
- [ ] **SQUARE UP:**
  - walk up to anyone (player or bot), tap SQUARE UP;
  - they accept, or a bot accepts at once;
  - a chalk ring is drawn round you, and the first to 2 KOs wins;
  - others watch from outside the ring.
- [ ] **Bots:** 4 on the block, each with a name and a level. They fight back, block and dodge, and get harder as you win.
- [ ] **Phone controls:** 4 big buttons and auto-face; the pad and the keyboard too.
- [ ] **The card after a duel:** WIN or LOSS, bones broken, "worst hit", and a share-friendly look.

### B. THE PIT (ranked) and progression
- [ ] **THE PIT:** queue 1v1 (2v2 and 3v3 later); bots fill after 5 s; a rank ladder from Rookie to Legend by wins.
- [ ] **Rewards:**
  - a gift timer (2, 5, 10, 15 and 25 min);
  - a win streak;
  - cosmetics by rank: gloves, hats, KO effects.
- [ ] **Saves:** wins, rank and cosmetics as added profile fields.

### C. Store page and live ops
- [ ] **Thumbnail and icon:** one impact frame in the Square Up style (fist, flying cap, snow, an X-ray bone glow). Claude stages the shot in Studio; the owner exports and uploads it.
- [ ] **Description:** short and honest.
- [ ] **Events on Roblox:** "NEW UPDATE", "THE PIT + CHRISTMAS", and a "???" teaser for a Sunday.
- [ ] **Shop:** gloves, KO effects, emotes, a VIP and an Arena pass; nothing pay-to-win.

### D. Measure (SESSION_TIME_PLAN's KPIs)
After each publish: `tools/live_kpis.luau`. The target before ads: median 6+ min, and 15 %+ returning.

## 5. Owner-only steps
- Save the place after Creator Store models are inserted.
- Set the title and description, and upload the thumbnail and icon.
- Create the new passes and products, and send their ids.
- Set the server size: 12 is recommended for the block.
- Publish after each phase.
