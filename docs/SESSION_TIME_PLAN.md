# SESSION_TIME_PLAN (1 Dec 2026): from 1.8 to 10+ minutes

The owner's goal: a session time long enough for the game to have a real chance of going viral with ads. Run this plan top to bottom. It is NOW item 0 in `docs/RUN.md`.

## The facts (do not research them again)

**Our live data (401 visits, v0.84.1, 1 Dec):**
- Median 1.8 min. 22 % stay 5+ min. 13 % leave within 30 s and 31 % within 60 s.
- 44 % leave right after their first KOs, about 80 s in. Half of them leave with the guide line on screen.
- 17 % shoot 10-17 times and never hit anything.
- Only 10 % of the visits are returning players.
- Platforms: 58 % phone, 24 % tablet, 11 % console, 6 % PC.

**Roblox benchmarks (GameAnalytics 2025):**
- Games at 0-6 min sessions rarely survive: day-1 retention is under 10 %.
- Hits sit at 19+ min.
- The platform median is about 7 min.

**What wins in ragdoll games:**
- **A name that says the action:** Hyper Realistic Ragdoll, Ragdoll Soccer, Realistic Ragdoll MMA. The last two are new in Oct-Nov 2026.
- **A familiar format against other players:** the new hits put a ragdoll into soccer or MMA.
- **Physics that feels great and never fails.** The biggest one, Hyper Realistic Ragdoll, has almost no progression.
- **One verb and a clean screen.**

**Where we fail:**
- no clear identity (a feature soup);
- not social (dummies, often alone on the server);
- the core physics is unreliable (floating, bugging, never hitting);
- 12+ buttons on a phone;
- the direction changed several times a day, so no change was ever measured.

## The plan's own rules (owner 1 Dec: "the cheapest, the best output on every parameter")

These win over klar.md for this plan.

1. **The live data is the score.** No reviewer subagents, no workflows and no council. The owner tests; Claude never starts Play or saves.
2. **Feature freeze.** Nothing that is not in this plan. A new owner wish goes into the INBOX, and its cost to the plan is said in one line.
3. **One publish = one measured change.** After each phase: the gate, "Klar: tryk Alt+P (vX)", and the version noted here. After 3+ hours live, measure with `tools/live_kpis.luau`:
   - run it twice in execute_luau, never a poll loop;
   - set its `MIN_VERSION` to the new version;
   - write the table into this file under "Measured".
4. **Every change sits behind a Config switch.** If its numbers fall, it goes off; nothing is deleted.
5. **Cost:** grep first; read each file once; few large edits.
   - Push to Studio with ScriptEditorService: a literal replace, then loadstring, then a length check against `tr -d '\r' < file | wc -c`.
   - A `[==[` block must not start with a newline: Luau drops it.
   - Commit only your own hunks. Config often holds other sessions' changes: commit a HEAD copy with your lines through `git update-index --cacheinfo`.
6. **Safe data:**
   - never write live DataStores beyond the game's own saving;
   - profile fields are only added, never removed or renamed;
   - every reward is idempotent.

## The phases (biggest effect for the price first; each phase has a DONE LIST)

### Phase 1: the first 60 seconds work for everyone (tonight)
Goal: 100 % hit something within 30 s, and under 8 % leave within 30 s.

- [ ] **Measure first** with `tools/live_kpis.luau` on 0.91.1:
  - which guide line people leave on;
  - why shots are refused.

  Write it under "Measured". No 0.91.1 data: use the 401 above and say so.
- [ ] **No-hit fix.** From the refusal reasons:
  - "TooFar": a newcomer's first 60 s reach further.
  - No refusals: the shots hit nothing. Raise touch aim help (ASSIST_PHONE) for newcomers in the first 60 s, and make sure 2 ragdolls stand in view of the spawn (FRONT_WAIT exists; check why m0d0 happens).
- [ ] **Guide:**
  - Each step must be doable within 15 s of the spawn.
  - No "walk far" goals. Use OwnerMapPlan coordinates for what is near the spawn.
  - The step people leave on most is replaced or removed.
- [ ] **Phone HUD:**
  - the first 5 minutes show only: shoot, ragdoll/jump, the weapon bar, and one menu;
  - the rest slides in after 5 min (FIRST_VISIT has a reveal: tighten it);
  - one screenshot from the owner confirms it.
- [ ] Gate, publish, measure.

### Phase 2: something to reach for every minute (the glue)
Goal: median 4+ min, and 5m+ at 35 %+.

- [ ] **Gift timer.** First grep what exists and reuse it: the gift button, the daily chest, FREE_ULTRA_AFTER, and the 15-min Mechanical Arms.
  - A big countdown pill: "FREE GIFT 1:59".
  - Gifts at 2, 5, 10, 15 and 25 min of play: ULTRA for 3 min, a free event, a hat or trail, BOLTS, and the Mechanical Arms at 15 min.
  - The server counts the time.
- [ ] **KO rank.** Rookie, Bruiser, Wrecker, Legend and so on.
  - Each rank gives a visible hat, trail or colour.
  - "12/25 KOs to WRECKER" in the HUD.
  - Saved in the profile as an added field.
- [ ] **First lab surprise at 60 s** (LAB_SURPRISE_FIRST).
- [ ] Gate, publish, measure.

### Phase 3: DECISION GATE (owner, one question)
After phase 2 has been measured:
- **Median 6+ min and returning 15 %+:** buy ads and keep polishing the lab.
- **Below that:** the lab format cannot carry the game. Go to phase 4.

Put this to the owner as one question with the numbers.

### Phase 4: Ragdoll Arena (the format the market rewards)
Build it as its own place in the same universe: the lab stays as it is and can still be measured.

- **MVP:** 6-8 players, 2-minute rounds.
  - Hit, shoot and throw each other (reuse PlayerGrab, the hit and injury systems, the X-ray card, and SledRounds' round, lobby and podium).
  - Points for bones broken on others.
  - The X-ray "you broke 7 bones on Mads" kill cam is our unique angle.
- **Title test:** "Ragdoll Arena 🦴 [🎄 XMAS]".
- **Before the build:** a short design one-pager in this file for the owner's yes, since it is a new place.

## Measured
(Each measurement: version, date and time, the KPI table.)

- 0.84.1, 1 Dec, 401 visits: median 1.8 min; 5m+ 22 %; gone<30s 13 %; gone<60s 31 %; no hit 17 %; returning 10 %.
