# GROWTH PLAN: why we never pass 200 CCU (3 Dec 2026)

## 1. The math
CCU = joins per minute x minutes per visit.
- Now: about 5,000 plays in ~15 h = ~5.5 joins/min, median visit 90 s -> **~8 CCU**.
- 200 CCU at today's 1.5 min per visit needs 133 joins/min (190,000 plays a day). Not reachable by traffic alone.
- 200 CCU at 8 min per visit needs 25 joins/min. **Visit length is the multiplier**, and it is also what makes
  Roblox send more traffic (below).

## 2. What Roblox ranks on (Recommended For You, Oct 2026; vault "Discovery and the Algorithm", "Discovery and
Monetization Changes 2025-2026")
Only players who joined from Recommended For You count; per-user averages, not totals; a 28-day window
(Day 1, Day 2-7, Day 8-28).

| Signal | Ours (RagdollFights_v1, 450 players, 2-3 Dec) | Verdict |
|---|---|---|
| Play-through rate (plays / Home impressions), "most important" | unknown: owner reads Creator Hub > Analytics > Acquisition | ? |
| First-play bounce < 60 s (negative) | **34 %** (total playtime under 60 s) | bad |
| First-play bounce 61-180 s (negative) | **41 %** more; only 26 % stay past 3 min | very bad |
| Play days, Day 1 / 2-7 / 8-28 | **1 of 78** came back after 12 h; 0 login streaks of 2 | very bad |
| Playtime per user (cap 60 min/day) | median 90 s, p90 6 min, 5 % reach 10 min | very bad |
| Intentional co-play days | servers of 1-3, nobody to fight | bad |
| Spend days, Robux per user | **0 Robux in 3 days** (Creator Hub), 0 % paid | very bad |

Every signal Roblox uses is bad, so Roblox tests the game, sees the numbers, and stops showing it.

## 3. Why (the causes, measured)
1. **No fight in the first minute.** Only 46 % ever land a KO. 38 % never fight at all after the lesson; 16 % are
   knocked out before their first KO. A KO is the hook: players with one stay 220 s, with a finisher 281 s.
2. **The lesson loses 17 %** before it ends (median 40 s), on top of the load and the loading screen.
3. **No reason to come back.** The login streak exists, but players leave before they see it. No notification
   opt-in, no "come back tomorrow" promise in the first session.
4. **Money.** All 11 products and passes are valid and on sale (checked 3 Dec, GetProductInfoAsync). Nobody gets
   far enough to want them: SHOP opens and prompts were never measured (now they are).
5. **The game changed three times in a week** (lab -> sled -> fights, 1 Dec). The 28-day window still holds the old
   games' players and numbers; returning lab players meet a different game and bounce.
6. **Phone performance:** never measured in Arena mode (Session_v1 was not written). Now measured (fps, memory, boot).

## 4. The fix list, in order (one at a time, measured with tools/ArenaVisitReport before the next)
| # | Fix | Who | Target (new players, ArenaVisits) | Status |
|---|---|---|---|---|
| 0 | Measure everything per visit: time, device, fps, memory, boot, lesson time, first-KO time, SHOP opens, prompts, buys | Claude | rows arriving | built 3 Dec, in Studio, publish |
| 1 | FIRST FIGHT bot (TOBY) right after the lesson, held block, bots face to face | Claude | any KO 46 % -> 80 %; never fought 38 % -> 10 % | built 3 Dec, publish |
| 2 | Lesson down to PUNCH + BLOCK + FINISH (KICK/DODGE taught in TOBY's fight: FIRST_FIGHT_TIPS) | Claude | lesson done 83 % -> 92 %; tLesson under 25 s | built 3 Dec, publish |
| 3 | Minutes 2-10 ladder: first gloves bought at ~2 min, a new goal every ~90 s, THE PIT offered after the 3rd KO | Claude | 5 min+ 15 % -> 35 %; median 90 s -> 4 min | built 3 Dec, publish |
| 4 | Come back tomorrow: show DAY 2 reward at the end of the first session; notification opt-in after the first KO | Claude + owner (notification string in Creator Hub) | Day 1 return 1 % -> 10 % | built 3 Dec (string id pending), publish + SAVE (OpenCloud package) |
| 5 | Shop seen at the right moment: STARTER PACK offered once after the first KO / first loss | Claude | shop opened 20 %+; prompts 5 %+; first sale | built 3 Dec, in Studio, publish |
| 6 | Store page: 3+ custom 16:9 thumbnails (1920x1080) showing a KO, icon with a face + fist, one name everywhere | owner | play-through rate up (owner reads it) | owner |
| 7 | Custom matchmaking: Occupancy weight high | owner | fewer 1-3 player servers | DONE 3 Dec 17:50: "Fill Servers" (Occupancy 12, Friends 15, Latency 2, Language 2, Age 1, Play History 1, Text Chat 1, Voice 0, Device 0) applied to Ragdoll Fights; ArenaMerge stays off |
| 8 | Roblox Shop: Creator Hub > Monetization > "Review items" (icons, categories) | owner | an extra place to buy | owner |
| 9 | Keep the game the same game: no more genre switches; the 28-day window must fill with RAGDOLL FIGHTS players | owner | - | decision |

## 5. How to read it (cheap, no polling)
Run `tools/ArenaVisitReport.luau` once in Studio Edit (execute_luau), then read `_G.ArenaVisitReport` once when
it says done. Compare "new_touch" first (phones are most players). Never tune on fewer than ~200 new visits.

## 6. Read of 7 Dec 2026 (591 visits, 4-7 Dec, all on live v1614; nothing newer was published)
- New players (357): median 109 s, KO 73 % (first at 42 s), 3 min+ 32 %, 5 min+ 18 %. **The biggest loss is after the
  first KO**, not before it. New on phones (228): median 132 s, KO 78 %, 3 min+ 36 %.
- The lesson is not finished by 7 % on phones, 19 % on a pad (84) and 33 % on a computer (only 40 players).
- Phones: lowest fps 37 in the middle, 22 % of new phone players under 30.
- SHOP opened 4-6 %, Robux prompts 1 %, 0 sales.
- Built for it, not published yet: T.NEXT_FOE_KOS (arrow + hand), T.BOT_FLAT and fewer phone shadows, signs not words.
  Read again after ~200 new visits on the next version.
