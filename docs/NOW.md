# RAGDOLL FIGHTS gloves + retention + slam (2 Dec night): GLOVES are real 3D boxing gloves (Shared/Arena/GloveBuilder: padded fist, knuckle roll, thumb, cuff, trim bands, side badge, knuckle bones, particle aura + light) on both hands, now VISIBLE in first person (the viewmodel used to hide them), 3D icons on every shop card, real gloves in the preview; 12-glove ladder (new: Street 100, Blue Pro 1000, Toxic 3000, Lava 5000, Galaxy 35000, Bone King 60000; old ids/prices kept). NEXT GLOVE bar under the cash (tap = SHOP). Lesson 7 -> 5 steps (ELBOW, SLAM out), first gifts at 1/3/6 min. GRAB ASSIST: SLAM/GRAB lock on (range+3.5, 70 deg), turn fully, lunge in; server grab reach +1.5, cone 70. Sessions avg 1.9 min: read the RagdollFights funnel in Creator Hub Analytics to see the drop step. In Studio, checksums equal, all compile, gloves checked on screen; NOT play-tested.
- 7 Dec THROW DOWN, the owner-approved 8 points. IN STUDIO, all 24 files compile and match by hash, not play-tested: 1 signs not words (T.NO_TEXT, T.OFFER_CARDS=false, Client/Arena/ArenaSigns), the goal bar never alternates, ring signs; 2 the name (T.GAME_NAME, Config; store names of saved data stay), code THROWDOWN; 4 SHOP/BAG/DAILY/SETTINGS/CONTROLS in signs (Robux cards keep one line); 6 T.BOT_FLAT, MobilePerf shadows; 7 numbers read (GROWTH_PLAN section 6), T.NEXT_FOE_KOS arrow + BAG hand.
- 7 Dec FIGHT FEEL LIKE SQUARE UP, part A (docs/SQUAREUP_PLAN.md): TESTED by the owner. T.RAG2 loose body that drops where it was hit and rolls onto its back; T.HIT2 smaller pushes, head snaps to the hit side, star sparks, warm red / dark edges, a clean DROP KICK = 1.6 s on the floor (can be stomped); T.SLAM2 over the head and down in 0.82 s, one knee, low side camera for both (Client/Arena/ArenaSlamCam). Left: delete A's old paths (SlamOld, slamCam for slams, the PivotTo snap).
- 7 Dec part B: IN STUDIO, compiles, hashes equal, NOT play-tested. T.KO2: impact frame, blink of colour, warm grey with brown-red edges (ArenaKoLook), camera over your body that sinks when a foot comes (ArenaSlamCam.knocked). T.FINISH2: 1 stomp finishes, OUT_TIME 3 / OUT_BOT 4 / MASH_MIN 1.8, BOT_FINISH_WAIT 1.8. Next: the owner tests B, then C (replay, sound, phones); then delete ArenaEyes, OutGrey, the blue KO tint and the stomp-count code.
- 7 Dec LEFT: (a) the owner tests; (b) ForgeGUI plugin mcp@forgegui is installed, connected; sample kick icon made (job 68a9455d-e0b3-41f7-8ef3-64c8d9c21dd3, style reference = art/ui/hud/icon_bag.png, upload 59a2f372-6478-4a18-97f7-b5ad37304378), waits for the owner's yes, then the buttons, icon and 3 thumbnails (STORE_TEXT.md top); (c) point 8: NOT pushed, the GitHub repo is PUBLIC (secret code, player numbers): owner decides private or not; local bundle in Documents/RagdollLab-backup; (d) fps after: before = 344 draw calls, 484k triangles, shadows 160 calls / 348k (client, phone size, plaza).
- 3 Dec PERF (analytics: client Networking the biggest CPU cost, P10 37 fps, 1.39 GB): Stamina attribute only on player bodies in 0.5 steps (was every body 4x/s), bot walk-anim AdjustSpeed only on a real change (was 10x/s per bot), bot facing sent only on a >4 deg turn, AutoRotate only on change, snow gust once per 2 s. In Studio, compiled. Open lever: 19 bots wear layered 3D clothing (costly on phones) - owner decision.
- 3 Dec: the visit goal (LAND 15 HITS ...) is off the next-goal bar (T.GOAL_BAR_VISIT false; ArenaGoals still pays it); the bar's next glove is the cheapest ABOVE your best glove (was the cheapest unowned, stuck on Street); no emoji in the bar. Checked in Studio.
- 3 Dec: bots ran into fences and jumped: measured the fence panel (0.27 studs) is invisible to the path planner; each fence part now gets an invisible queryable NavWall (PathfindingModifier, cost huge), roam paths never jump, no stuck jump. A bot you hit gives up sooner (BOT_AGGRO_TIME 4 s, BOT_CHASE_MAX 25 studs). In Studio, compiled.
- 3 Dec fix: punching was dead (the locked mouse sat on the crosshair Frame). Now a locked mouse always punches; unlocked, only an Active button/TextBox or an open menu stops it. Checked in Studio.
- 3 Dec: a mouse click on a menu, button or panel no longer punches (ArenaHud overGui). Checked in Studio.
- 3 Dec: TOBY removed: the NEAREST free street bot walks up, says "Hey, you new here?" at once, lets go if you run 40 studs, fights only when hit. Bots ROAM the whole city (T.BOT_ROAM: any street point, own pace, stops, unstuck jump, no straight walk into walls). In Studio, compiled.
- 3 Dec: SECRET code HOMERUN = THE BAT free for one life, once per account (T.CODES life, ArenaShop.giveLife). In Studio.
- 3 Dec: the KNOCKOUT! banner on your own KO removed (the KO card stays).
- 3 Dec: "STOMP 1/3" over a body only until you have finished someone once (T.STOMP_COUNT_LEARN, saved finishers). Checked in Studio.
- 3 Dec: TOBY after the lesson spawns behind, fists stay down, says "Hey, you new here?" in the Roblox bubble, fights only when hit (FIRST_FIGHT_SAY). In Studio, compiled.
- 3 Dec: STYLES - stronger per-style stances + STYLE_BOB, STYLE_RELAX fists-down poses (Street keeps Roblox idle). KO FX - showcase (pillar, rings, flash, big name) + BoneBurst 32 bones, Flatline 2x, Bell a swinging part bell. TRAITS on the body (ArenaShop.traitsDress): embers, glitter, foot puffs, steel bracers, red chest core, green motes. Applied in Studio.
- 3 Dec: THEMED NOTICES - toasts are menu-theme chips (dark panel, black outline, LuckiestGuy, colour bar; big = gold strip), no emoji, max 2, 3 s, wait while fists up / phone up / KO (newest 3, 10 s); big toasts no longer banner; banner, pops and cash in LuckiestGuy with black outline.
- 3 Dec: THE BOXING RING (ArenaRing, RING_ON) at the crossing (-92, 92): step in = challenger + server toast, next to step in fights, 2x KO money (ArenaCombat.koMult), outsiders kept out and unable to hit, exits 14 studs past the ropes, 45 s cooldown, 90 s draw; only by walking in. BONE CAM hides your own body while the phone is up. Applied in Studio.
- 3 Dec: KO bell removed (ArenaFx.ko); the shop KO effect "Bell" keeps its own.
- 3 Dec: GRAB_WARN 0.3 - a SLAM/GRAB aimed at a player lands 0.3 s later and sends "Incoming" (DODGE flashes, "DODGE! [SPACE]" pop, buzz). Applied in Studio.
- 3 Dec: belt crown centred over the name plate (over the fire while on fire), scaled with the plate by ArenaTagScale. Applied in Studio.
- 3 Dec: PC mouse locked again while the BONE CAM phone is up (free only with a menu open).
- 3 Dec: crowd sounds removed (KO clap, belt scream, slam KO gasp, big toasts, PIT, PAYBACK); crowd ids dropped from SOUNDS.
- 3 Dec: WASTED on the last down of a life (Downed sends last; ArenaGetUp shows a big WASTED that stays, stomps only jolt it). Applied in Studio.
- 3 Dec: GROWTH_PLAN #7 done by owner: custom matchmaking "Fill Servers" applied (Occupancy 12). Check small servers in Analytics on 4 Dec.
- 3 Dec: PODIUM live (saved top merged with this server players KOs now, paint 5 s, write 120 s + on leave, read 60 s, names cached); FIRE_AT 5 -> 3. Applied in Studio.
- 3 Dec: FIX - HUD lost after a KO during a stomp shot (GetUp now always brings it back); NEXT STEP cards (starter, gloves per pair, pit) once per OFFER_AGAIN 3 days, saved in record.offers; OFFER_GLOVES_MAX 1. Applied in Studio.
- 3 Dec: LAG-FREE AT 20 - fight effects only to players within NET_RANGE 200 (+ the two in it), ArenaAnim skips bodies behind the camera and reaches 110 studs on phones, slam ground fix caches limbs. Applied in Studio.
- 3 Dec: STARTER PACK CARD now in Studio (ArenaGoals + ArenaMain applied, hash + compile; ArenaMenus + Tuning synced). NOT played.
- 3 Dec: STARTER PACK CARD (GROWTH_PLAN #5, T.STARTER_OFFER): once a visit if not bought, 8 s after the visit first loss or at its 2nd KO, the card "STARTER PACK $1500 + BOXER + RED GLOVES" with GET IT R$49 (Roblox prompt). NOT in Studio yet (owner in Play): apply ArenaGoals + ArenaMain in Edit; client + Tuning sync in Edit.
- 3 Dec: COME BACK TOMORROW (GROWTH_PLAN #4): after the visit 2nd goal a card claims today login reward and shows tomorrow ("DAY n REWARD $x"); the button becomes PING ME (ExperienceNotificationService opt-in) where Roblox allows it. ArenaNotify (MemoryStore ArenaNotify_v1 + Roblox Open Cloud package inserted in ServerScriptService.OpenCloud, malware-checked: SAVE the place) pings once when tomorrow reward opens; OFF until T.NOTIFY_MESSAGE_ID is set (owner creates the string). In Studio, compiles; NOT played.
- 3 Dec: NEXT STEP card on PC: ENTER takes it, BACKSPACE closes it (key caps shown), the mouse is free while it shows (Modal + ArenaMenus.offerOpen); title no longer runs under the X. PC mouse is free whenever the fists are down (the squared LockCenter was never undone). Compiles in Studio; NOT played.
- 3 Dec: NEXT STEP (GROWTH_PLAN #3, T.NEXT_STEP): a card at the top middle offers the first gloves right after the first KO (BUY + WEAR, one tap), again when a goal pays for a new pair (max 3 a visit), and THE PIT 1v1 after the visit 3rd KO (never-PIT players). New glove Bubblegum $250 (gap 100->500). Goal "KO 5" -> "KO 4". In Studio, compiles; NOT played.
- 3 Dec: SHORTER LESSON (GROWTH_PLAN #2): PUNCH, BLOCK, FINISH (DODGE + KICK out; SKIP after step 1). FIRST FIGHT TIPS: 5 s into the fight with TOBY "KICK!" over him + the KICK button flashes, at 11 s "DUCK!" + DODGE (ArenaGuide, ArenaHud.nudge). Client + Tuning compile in Studio; NOT played.
- 3 Dec: GROWTH READ (docs/GROWTH_PLAN.md): every Roblox ranking signal is bad (bounce <60 s 34 %, 61-180 s 41 %, Day-1 return 1/78, median 90 s, 0 Robux in 3 days though all 11 products are on sale). Visit row now also has fps/mem/boot, SHOP opens, prompts/buys, tLesson/tFirstKo (new "Perf" intent). In Studio; publish.
- 3 Dec: HELD BLOCK: the phone BLOCK follows the finger that pressed it (no let-go on slide-off or a 2nd finger); the server remembers a held block (wantBlock) and raises it after a swing/stun/empty bar (BLOCK_RETRY_STAMINA 0.15). FACE OFF (T.BOT_FACE_OFF): bots against a player hold a spot in front of them (4-5 studs, 0.6 sway, still within 1.2) instead of circling behind. Applied in Studio Edit; NOT played.
- 3 Dec: SERVER MERGE now in Studio but OFF (T.SERVER_MERGE false): first the owner raises the Occupancy weight in Creator Hub > Configurations > Custom matchmaking; merge only if small servers stay (check with tools/ArenaVisitReport).
- 3 Dec: SERVER MERGE (T.SERVER_MERGE, Systems/Arena/ArenaMerge): a public server with <=3 players for 45 s moves its free players (warned 3 s, record saved first) to the fullest same-build server with 3+ more players (MemoryStore ArenaServers_v1). NOT in Studio yet (owner in Play): apply ArenaMain + ArenaMerge (new ModuleScript) in Edit before publishing.
- 3 Dec: FIRST FIGHT BOT (T.FIRST_FIGHT: TOBY, an easy bot made 9 studs in front right after CLASS OVER, fights only you, soft hits 0.3x, gone 6 s after your first KO / 120 s); SLAM STOMP (T.SLAM_STOMP: stomp a slammed body for 12 dmg, max 2 per slam, KO at 0 HP; SLAM_LIE 1.2->1.6); first-person KICK/DROP KICK/STOMP lean the copy back so the leg shows (T.FP_LEG_*); ArenaVisits_v1 one row per visit (tools/ArenaVisitReport). Server applied in Studio Edit (hash + compile); NOT played.
- 3 Dec: LEAVE READ (docs/FUNNELS.md top): median visit 89 s; only 45 % ever get a KO; 37 % never fight at all after the lesson. Session_v1 is not written in Arena mode.
- 2 Dec: HARDER TO KNOCK OUT (owner): a player takes PLAYER_TAKE 0.75 x every hit (not in the lesson); knockdowns KD_BASE 0.35->0.15, KD_MAX 0.3->0.12, curve 1.8. ArenaCombat applied; ALL pending client files (menu 2x3 + left, KO card left, punch reach, FIGHT HIM gone, phone hides cash/goal, fist size) now compile in Studio Edit.
- 2 Dec: phone fists-up: the fist button 0.165H (was 0.12) at x 0.627, 3RD 0.085H at x 0.555 (owner). Not compiled in Studio yet (Play on).
- 2 Dec: BONE CAM phone out hides the cash and the next-goal bar too (ArenaHud phoneUp; paintChip and lessonLook no longer bring them back). Not compiled in Studio yet (Play on).
- 2 Dec: phone menu grid at x 0.008 (was 0.09; the HUD is inside DeviceSafeInsets already), tiles 0.135H. Not compiled in Studio yet (Play on).
- 2 Dec: the FIGHT HIM marker over the guide bot is gone (owner); the FIRST FIGHT auto fists-up at 12 studs stays. Not compiled in Studio yet (Play was on).
- 2 Dec: phone menu 2x3 like PC with SETTINGS as the 6th tile (gear off); KO card (X-ray skeleton) slides in on the LEFT; first person PUNCH ON THE FACE (ArenaViewmodel: a punch/HEAVY with a fighter in front carries the copy arm via the shoulder joint to their face over the active frames). NOT compiled in Studio yet (owner was in Play): block balance checked; compile in Edit next session start.
- 2 Dec: the FIRST FIGHT auto fists-up no longer fires while BONE CAM is out or recording (owner screenshot: the fight controls popped up while filming).
- 2 Dec SHOP WORKS: STYLE SPECIALS were HAYMAKER under 5 names; now ArenaTuning.SPECIALS (UPPERCUT launch, SPIN KICK flying, HEADBUTT long daze, PALM STRIKE through block) applied in ArenaCombat.land, the G/HEAVY button and keys name your special. KO FX rebuilt (BONE BURST 16 bones + skull + dust, FLATLINE neon heart line that beats and goes flat + beeps, BELL 2 gold rings + flash). ONE LIFE props: gold knuckle bar + 4 rings + glow; bat knob/taped grip/barrel/end/band. Server applied; KO FX checked in Play (9 neon segs on screen); specials and props NOT seen in Play (need a purchase / 2500 cash).
- 2 Dec: THE PIT challenger starts at once (PIT_BOT_WAIT 0, no vote, 1.5 s first bell) and WORKS now (botIn was declared below place/placeBot: every challenger match died with "attempt to call a nil value"; rookie shield off inside a pit match). Slam much easier (startup 0.12, range 5.5, cd 4, GRAB_REACH 2.5, cone 90, seek 5, beats block). REMATCH sent a number (cleanArg drops numbers) -> now a string. TAB player list on PC (not touch). FIGHT! tip removed. StreamingTargetRadius 700 -> 320 (place file: owner saves). Played in Studio: pit bell 0.4 s, bot hits, 2/2 slams landed.
- 2 Dec: STOMP CAM (Client/Arena/ArenaStompCam): a stomp from first person cuts to a low side shot in third person, every HUD off, own body shown, FP arms off ("StompCam"); 0.7 s per stomp, 1.5 s on the finish. Played in Studio (lesson FINISH): camera out to 7.7 studs, no GUI, all back after.
- 2 Dec PLAYTEST: the lesson starts with fists up so new players never learned FISTS; now the FIRST FIGHT raises them at 12 studs from the marked bot (ArenaGuide -> ArenaHud.fistsUp) and the fists button pulses FIGHT! when a bot is within 14 studs; phone menu column 0.12 + 5x0.1H (was under the ROOKIE pill). Played in Studio: lesson ~10 s, no console errors. Left: StreamingTargetRadius 700 streams ~14.6k parts to phones.
- 2 Dec: BAG has a ROBUX tab (ONE LIFE on now, VIP, passes, starter pack); MINE shows them first; Diamond Gloves under HANDS once owned.
- 2 Dec: all 7 Robux product ids and 3 pass ids are in ArenaTuning (SOON gone).
- 2 Dec: SHOP restyled after the owner reference (gold frame, red cards, ribbons, green Robux buttons, cash shown); ONE LIFE tab: BRASS KNUCKLES 149 / THE BAT 75 (dev products, ids 0 = SOON). Server files applied in Studio.
- 2 Dec: ROBUX SHOP (ArenaTuning CASH_PACKS / STARTER / PASSES, all id = 0 = SOON until the owner sends ids; ArenaShop delivers products through Purchases, passes on join and on purchase; Diamond glove price -2; rec.starter). GTA intro hides your own body and the FP arms until the last cut ("IntroCam"). Applied + verified in Studio.
- 2 Dec: all files checked in Studio Edit (hash + compile); server ArenaCombat, ArenaPit, ArenaBots, ArenaData, ArenaWorld applied and verified.
- 2 Dec: menu windows on touch drawn at 0.72 (phone) / 0.8 (tablet), covering 0.6x0.74 / 0.56x0.62 of the screen (ArenaMenus winScale; the card grid measures in window units).
- 2 Dec: middle plaza light string (x 0, through the hoop and a lamp) removed (ArenaWorld, server); RUN IT BACK banner half size at y 0.14 (rematch button min 130x34). Server files still waiting for Edit mode: ArenaCombat, ArenaPit, ArenaBots, ArenaData, ArenaWorld.
- 2 Dec: foe bar off (T.FOE_BAR); phone fight cluster shoved right to the edge, HP/stamina bars at the left; GET BACKUP key cap hidden on touch; one (!) badge (ArenaMenus.alert) on THE PIT, DAILY (no READY) and BAG (first new gloves affordable). Server PIT/slam files still waiting for Edit mode.
- 2 Dec: THE PIT GRIND (1v1 CHALLENGER bots after PIT_BOT_WAIT, saved win streak rec.pit, daily x2 wins, result card with RP bar + PLAY AGAIN, mouse/pad on the vote via ArenaMenus.overlay); SLAM faces the slammer, hip grip + tip back (SLAM_GRIP_*, SLAM_TIP), no limbs in the floor (SLAM_GROUND_FIX). Server files NOT yet in Studio (Play was on).
- 2 Dec: LOADING SCREEN (ReplicatedFirst/FirstCover = the owner picture 104466527281269, bar, sets "Loaded"); GTA intro on every join; STOMP x3 (T.STOMPS_TO_FINISH, "Stomp" event, ArenaGetUp.stomped drama); first-person BLOCK fists (T.FP_GUARD_*); LONG ARMS (T.ARM_LENGTH 1.3, ArenaCombat.longArms). FirstCover lives in the place file: save it.
- 2 Dec: aim assist per device like the big shooters: mouse no camera help, pad slowdown + rotational only while moving, touch slowdown + rotational always (T.AIM.slow/slowArc/trackMoving). Not yet checked in Studio (Play was on).
- 2 Dec: PC/console fixes (lesson SKIP on BACKSPACE/SELECT; pad SELECT onto the menu tiles); GET UP: no HUD while down, spam the button to get up sooner (T.MASH_*, "Mash" intent, ArenaGetUp).
- 2 Dec: the owner's HUD pictures (art/ui/hud) uploaded and used: menu icons (T.ART) and key rows (ArenaHud KEY_ART).
- 2 Dec: big owner pass: small foe bar, toasts/banners minimal (none with fists up), red PAYBACK on top, first person only with fists up, finish cash by level, podium stats, KNOCKDOWNS (T.KD_*), GTA respawn cam, SHOP=Robux / BAG=cash shop, higher guard stance. Open: loading screen (needs the image), CASH_PACKS ids.
- 2 Dec: phone aim assist reaches 8 studs (arc 40, turn 30) and, with nobody in front, turns you fully to a fighter within 6 studs behind you (T.AIM.behind).
- 2 Dec: phones stay quiet while you are knocked out (no banners or toasts; RUN IT BACK waits until you are up): ArenaFx.quietKO.
- 2 Dec: a knocked-out player always gets back up (25% HP) unless stomped first (SECOND_WIND_CHANCE = 1).
- 2 Dec: fight polish 5 LESS SPAM: same strike repeated within 4 s does less (T.STALE_*), "MIX IT UP!" on the first stale hit.
- 2 Dec: one NEXT-GOAL bar under the cash (first fight, visit goal, next glove take turns); name plates shrink on small screens (ArenaTagScale).
- 2 Dec: FIRST FIGHT forces first person: while the profile says lesson done and no first KO, raised fists switch to first person every frame until the player picks a view (V/R3/VIEW). Not checked in Studio yet (Play running).
- 2 Dec (fight polish 4): ROCKED under 20% life (full at 5%): own screen gets pulsing red edges with a double heartbeat thump, colour drain and a camera sway (Client/Arena/ArenaRocked, no blur); everyone sees the guard sag and the body wobble (ArenaAnim). Looks only. In Studio, compiles.
- 2 Dec: REMATCH: a button under RUN IT BACK (Y / tap / pad SELECT, 8 s) invites the one who KOd you (ArenaSocial kind "rematch", same cooldown/rate checks, intents Rematch/RematchAnswer whitelisted); ACCEPT makes them rivals and teleports both, facing, 10 studs apart, to the spread spot with the fewest fighters within 35 studs. In Studio, compiles.
- 2 Dec (fight polish 3): heavy moves (Heavy, Kick, DropKick, Slam, Grab) glow orange through their startup (ArenaFx.telegraph); the slammed body flails its arms (server owns the limbs while limp); stomp reach 6.5 (a punch near a downed body stomps); a finish cracks the ground (ArenaFx.groundCrack: cracks, jumping chunks, a quake by distance). In Studio, compiles.
- 2 Dec (fight polish 2): PERFECT DUCK (T.PERFECT_*): a player duck started <= 0.22 s before a strike lands staggers the striker 0.45 s, "PERFECT!", grey slow-mo look + zoom on the ducker (ArenaFx.slowmo), the striker hangs frozen (ArenaAnim.freeze); next clean hit within 1.5 s x1.4 "PUNISHED!". Players only. In Studio, compiles.
- 2 Dec: clearer move animations (ArenaAnim: loads, full reach with body turn, a hold; new block guard), contact keys still at startup. Subtle like ask (a fading pill, once a visit, no reward) after the first BONE CAM post that filmed a fight.
- 2 Dec (fight polish 1): COUNTER! a clean hit on someone in their move startup (Fighter.windUntil) = x1.5 damage, x1.3 stun, cancels their move, "COUNTER!" pop, client: longer hitstop, gold spark, crack, shake/haptic. Not in Studio yet (Play running); ArenaCombat staged in Client/ZZXfer.
- 2 Dec: the first fists-up of a visit goes to first person whatever raised the fists (RMB block, a punch, a hit), not only the 1 key. Not in Studio yet (Play running).
- 2 Dec: SECOND WIND (T.SECOND_WIND_*): a KOd player on the street has 30% to get up where they lie with 25% HP + get-up i-frames instead of a respawn; "GETTING UP!" shows 1.6 s before so the finisher still works; the eyes blink again. NOT yet in Studio (Play was running): ArenaCombat waits in Client/ZZXfer.
- 2 Dec: KNOCKED OUT EYES (Client/Arena/ArenaEyes): on your own KO two curved eyelids snap shut, hold, crack open, droop, open (~2.3 s) with a camera blur fading out; tweens + one BlurEffect (14 on phones), off when open. World polish 6 + key fix now synced to Studio.
- 2 Dec (polish 6, world): steam from every other manhole near the plaza; three strings of festive bulbs over the plaza (Beam wire + neon bulbs). FIX: PC key caps fixed width (SPACE stretched from the cooldown veil). Needs sync after Play stops.
- 2 Dec: KO card in the menu window look (gold header, tape, black outline). PC keys: 6 main keys, H shows all, clock wipe on key caps. Pit vote/score, player card, invites shrink to fit small screens.
- 2 Dec: KO card shows damage on the bones (sore, cracked, snapped; slams smash the back), no hit counts. Podium faces the road at (-38,130), names on plaques, no billboards.
- 2 Dec (polish 4, min 3-10): the visit's GOALS (Server/Systems/Arena/ArenaGoals, T.GOALS): one goal at a time after the FIRST FIGHT (LAND 15 HITS $40, KO 2 $60, LAND A SLAM $60, FINISH 1 $80, KO 5 $120, 3 KO STREAK $150, then x2 ...), shown in the guide chip with a progress fill (under the foe bar while fighting), banner + cash when done; fed by ArenaCombat.onGoal. Also FIX: ArenaPit.queuedNow crashed the HUD build (no punches/keys on PC). In Studio (ArenaGoals made there: save the place), compiles.
- 2 Dec (polish 3, fight feel): FOE BAR at the top while you trade hits ([LV] NAME, HP from the "HP" attribute, white ghost chunk that drains after, flash per hit, KO!; fades 3.5 s after; hidden in the lesson) and HIT COUNTER ("3 HITS!", pops, warmer with the chain, 1.2 s gap) in Client/Arena/ArenaFoe. FIRST FIGHT chip moved to 0.15 scale (it sat on the cash on PC) and gives way to the foe bar. In Studio, compiles. Phone perf (polish 2) waits for the owner's phone stats.
- 2 Dec (polish 1, first 2 min): after the lesson a new player had no goal (FIGHT ME off, bots only engage fists-up). New FIRST FIGHT: gold chip at the top + "FIGHT HIM · Nm" marker over the nearest easy bot (Client/Arena/ArenaGuide, GUIDE_BOT_MAX 3) until the first real KO; that KO pays FIRST_KO_CASH 100 once (record `firstKo`, replaces the dead `greeted`) = the Street gloves with the lesson cash. In Studio, compiles. NEXT: polish 2 (phone performance).
- 2 Dec (community): GROUP_ID = 154569897. Join reward (existing): Candy gloves + $500 once, card in DAILY (JOIN opens Roblox join prompt, then the server checks). Membership now also read fresh (GroupService:GetGroupsAsync, IsInGroup can be cached), checked on every join (members from the website get it too), 3 s check cooldown, toast if not a member yet. In Studio, compiles.
- 2 Dec (funnels): the one RagdollFights funnel back-filled steps (Min3 also counted FirstKO). Now two honest funnels: RagdollFightsStart (new players only: Joined, LessonStart, LessonDone, FirstKO, FirstFinish) and RagdollFightsTime (every visit: Min1, Min3, Min5, Min10); a step logs only right after the one before. The old "Tutorial" funnel (Takedown..Maps) is the retired old game: ignore it. In Studio, compiles.
- 2 Dec (later 2): only the plaza crosswalks that lay along the street over the yellow lines are gone (owner: "only the white stripes over the yellow"). TOP FIGHTERS sign replaced by a 3-step PODIUM (ArenaBoard) at the old spot (-44,138) facing the court: top 3 by KOs as their own Roblox avatars (CreateHumanoidModelFromUserId; bots = body copy), idling, name + KOs over each. In Studio (checksum-equal, compiles); not play-tested.
- 2 Dec (later): BIG MO greeting ("Hey you new here?") removed for good (ArenaBots.greet, needsGreet, onCourtSpawn, GREET_* gone); every spawn incl. after the lesson is spread over the basketball court + plaza court (SPAWN_CLEAR 14). Bots take 1.6x damage from players (BOT_TAKE), block less, retreat at 15 HP. PAYBACK / VS / crown markers stacked in pixels over the name plate (no overlap at any distance). New KO card: 3D X-ray figure with bones, broken ones red, hit spots with xN (ArenaFx.noteHit; KO payload has ids). Aim assist range 5/5.5/6, weaker pull. Not play-tested.
- 2 Dec: PC mouse is free while any Arena menu is open (Modal button + no LockCenter); THE PIT button shows a pulsing (!) when someone else waits in a Pit queue (server sets ReplicatedStorage attribute PitWaiting).

# RAGDOLL FIGHTS owner pass (2 Dec night): Script Sync conflict fixed (Studio held newer work than the repo; Studio kept, nested duplicate folders moved to RagdollLab-backups/sync-fix-2026-12-02; Studio's ServerScriptService link points at a nested folder and must be relinked to Documents\RagdollLab\ServerScriptService). AIM ASSIST close-range only (phone 7.5 studs / 40 deg, light FP drift). SPREAD SPAWNS (grid on the four streets and plaza sidewalks, paving only, clear air, a spot with no fighter within SPAWN_CLEAR 30, never the same twice; a new account's first spawn stays by the court for THE DOC). MAP polish (lane dashes, granite curb band, asphalt patches, manholes, drains near the plaza; granite plaza frame with joints; court boundary lines; a little more contrast/colour). HIT SOUNDS (fist-into-body community thuds + body layer + punch swings, EQ shaped and tail cut, own hits 2D). FIRST-PERSON STRIKE CAMERA (per-move wind-up, lean, push, zoom; recoil and FOV pop on a landed hit; spark where your aim meets the body; ArenaTuning.FP_SWING_CAM). In Studio, checksums equal, all compile; NOT play-tested.

# RAGDOLL FIGHTS bot heads (2 Dec): every bot body package now carries a real Roblox face head (Man / Woman bundle heads with FaceControls); the old default head with a decal face is gone. All 6 rigs built in Edit: face head on each, no decal. In Studio, checksum equal; NOT play-tested.

# RAGDOLL FIGHTS bot bodies (2 Dec, owner screenshot: block body with box hands): every bot now wears a real Roblox body package (ArenaTuning.BODY_PKG: Man 238, Woman 239 with its face head, ROBLOX Boy 109, ROBLOX Girl 108; bundle ids read with AssetService:GetBundleDetailsAsync), avatar scales kept near normal; the golden belt thinner, matte, close to the waist. All 6 rigs built in Edit with the real makeRig (fresh module clones): real hand meshes, bodies 5.1-6.0 studs. In Studio, checksums equal; NOT play-tested.

# RAGDOLL FIGHTS slam fix (2 Dec): a slammed ragdoll (driven down at SLAM_DOWN 30 studs/s) passed through the 0.2-0.6 stud ground plates (plaza, sidewalks, curbs, park, streets) and lay on the snow floor below, half under the ground, until the get-up. Every walkable ground piece now reaches 4 studs down (ArenaWorld DEEP); the tops are unchanged (measured on a test build). In Studio, checksum equal, compiles; NOT play-tested.

# RAGDOLL FIGHTS mobile aim + NPC pass (2 Dec): first-person aim TRACKING (ArenaTuning.AIM track/trackMax/deadzone/boost, phone strongest; one sticky target, PvP opponent first, no target through walls), phone range 14/arc 85/turn 90; cooldown veils on every fight-pad button (move cd or startup+active+recovery, DODGE_COOLDOWN; started on the accepted press, half-ping shifted, dropped if the server never confirms); NPC builds from Roblox avatar scales per bot (ArenaTuning body), each bot its own patrol route across the city (no plaza ring), THE DOC (golden belt) patrols the basketball court and never leaves it to fight; GREET: a new account's first court spawn brings THE DOC over to say "Hey you new here?" in TextChatService bubble chat, once per account (ArenaData.greeted, old accounts past the lesson count as greeted). Also the camera impact no longer drifts (delta applied). In Studio, checksums equal, all compile; NOT play-tested.

# RAGDOLL FIGHTS flight + road fix (2 Dec): FIRST-PERSON FLIGHT root cause = the viewmodel copy (with its Humanoid, torso/head collidable) stood inside the real body in workspace.CurrentCamera and pushed it up every frame; the copy now lives in a ViewportFrame WorldModel (no physics contact, no wall clipping). ROADS: the snow Floor, every street and the place's Baseplate all had their top at y=0 (z-fighting); Floor now 0.12 under the asphalt, intersections 0.06 over, crosswalks 0.1, the Baseplate hidden and non-colliding while the city runs (not deleted). Also: own-body duck/get-up/grab/slam drop through HipHeight (feet stay on the floor), weight keys for dodge/grab/slam, per-strike hit pitch + thud/knock layers from the existing sound ids. In Studio, checksums equal, all compile, city builds; NOT play-tested.

# RAGDOLL FIGHTS combat pass (2 Dec): PvP FIRST (a move that reaches another real player marks both; every bot on either lets go at once: target, aggro and FIGHT ME cleared, queued combo punches cancelled by a generation token, a bot swing already in the air never lands on them; no bot picks them until BOT_PVP_HOLD 6 s after their last exchange + BOT_PVP_COOLDOWN 2 s), strikes with a load, overreach and retract (jab, cross, kick balance, heavy weight shift; contact times unchanged), first-person arm sway, breathing and step bob, a directional camera impact only on server-confirmed hits. In Studio, checksums equal, all compile; NOT play-tested (needs 2 real players for PvP).

# RAGDOLL FIGHTS UI repair (2 Dec): one shared window layout in ArenaMenus.frame (header with title and X inside the film border, a fixed NAV column for the SHOP, only the body scrolls, no second cash), the left menu as an even 2x3 grid with SETTINGS labelled and READY as a green badge above DAILY, settings rows in four columns (scroll kept on each step), THE PIT (tier first, tiers with RP, queue states, LEAVE only live when queued), the PARTY empty state with FIND FIGHTERS, DAILY claimed/today/locked, a responsive card grid (BAG, SHOP), the phone fight pad as one arc round PUNCH, spawns on the flat road beside the court (the place's default SpawnLocation switched off at run time). In Studio, checksums equal, all 23 arena scripts compile; NOT play-tested. Left: the owner saves, then tests on PC and phone.

# RAGDOLL FIGHTS targeted bug fixes (2 Dec): first-person "flying" (root cause: ArenaAnim dropped the Root joint on the physical AnimationConstraint rig, the torso hit the floor and the body and camera were thrown up; a physical Root now only turns), viewmodel without upper arms, basketball court = the only spawn (20 invisible markers, a free spot per spawn), phone HUD layout (safe insets, no overlaps), BONE CAM UI (no UIScale, POST in its own corner, HIDE UI top-left, PUT AWAY bottom-centre, thin border, the clock marked as the phone clock, HUD steps aside), map polish (no curbs across crossings, slush, uneven drifts, tinted repeat buildings, paler far towers, SPAWN PARK sign). In Studio, checksums equal, all compile, city builds; NOT play-tested. Left: the owner saves the place, then tests on PC and phone.

# RAGDOLL FIGHTS presentation overhaul (2 Dec): the city, the light, snow, first-person viewmodel, the BONE CAM phone (ARENA_PLAN "## State"). In Studio, checksums equal; NOT play-tested. Left: the owner saves the place, then tests.

# RAGDOLL FIGHTS master continuation (1 Dec late): phases 2-12 built and in Studio (checksums equal, all compile), NOT play-tested (ARENA_PLAN "## State"). Left: the owner saves the place (ServerStorage.ArenaAssets), then the owner's Play test.

# RAGDOLL FIGHTS patch 1 (1 Dec): first-person lesson, strict step gate, relaxed end state, small RICO bubble (ARENA_PLAN "## State"). Left: the owner's Play test of it.

# RAGDOLL FIGHTS 1.0.0 (1 Dec): built to the SHIP LINE plus blocks 5-7 (docs/ARENA_PLAN.md "## State"). Done: lesson, combat, OUT/X-ray KO card/finish, bots, streak/bounty/belt, shop/bag/daily/codes/VIP. Left: the owner's test T1-T3 and the ship gate, the OUT COLD badge id, the group id, the art PNGs, KeyframeSequences, the thumbnail (Studio screen_capture is white), the advent reuse.

# RUN WITHOUT STOPPING (owner, 28 Nov late): `/klar` does EVERY item in `docs/RUN.md` and stops only when all are DONE or LEFT (or Studio is unreachable). Every "STOPPED for the owner's test" note below is history: never stop for an owner test again; put it under OWNER CHECK in the final list and go on.

# READ `docs/RUN.md` FIRST: it is the ONE ordered to-do list (batch 1 now). The lines below are history; RUN.md overrides them.

# ⚠⚠⚠ CLOUD CODE ROUND 3: `FIXES_28NOV.md` "CLOUD CODE ROUND 3": NEARBY_CAP_V2 (fewer ragdolls by you, for real) and FACE_ON_SKIN (the face on the round head, not a flat card). Push first.
# ⚠⚠⚠ FIRST PERSON ARMS (owner's capture: a floating pistol and a white block): `FIXES_28NOV.md` "FIRST PERSON ARMS" is the TOP of batch A: real avatar arms with the shirt, two-bone IK onto the grip, the weapon smaller and lower. Never a plain Part arm again.
# ⚠⚠⚠ CLOUD CODE ROUND 2 (27 Nov late): `docs/FIXES_28NOV.md` "CLOUD CODE ROUND 2" FIRST: UPRIGHT_WALK (no more leaning back: the forward-only lean plus ChestBalance), FP_EXIT_FIX (V really leaves first person). Push, one Play, capture, then the test list.
# ⚠⚠⚠ NEWEST, FIRST: `docs/FIXES_28NOV.md` (cloud code 1-5 to push: the 5 passes, no world texts, carried bodies no longer fly onto roofs, DROP HERE at every machine via DropSpots, swim out of the aquarium; then batch A 6-14, STOP for the owner's test). Then `docs/RAGDOLL_V7.md`.
# ⚠⚠ FIRST OF ALL (27 Nov late): `docs/FIXES_27NOV_LATE.md` 0-12. Cloud code to push into Studio: Client/BodyCard.luau, Client/SmoothBody.luau, Client/LabGuideClient.luau (DROP_HERE_V2: a fixed on-screen size, the one nearest machine within 40 studs, no flicker), Systems/Lab.luau, Systems/RagdollDirector.luau, Systems/VehicleService.luau (no white sedan on the new kinds, SOON says "Coming soon", the bicycle turned round), Client/VehicleFeel.luau (no engine on the bike or wheelchairs), Systems/GroundGuard.luau + Systems/Unstick.luau (bodies no longer sent to the top of the tower), Shared/Config.luau (also: `ADVENT` is declared twice in Config, lines ~360 and ~574; keep one).
# LAG-FREE 2 (owner 27 Nov late: "Sørg for ALT er lagfri på telefon og tablet"): `PERF_MOBILE.md` §6 items 0-10 (OVERVIEW 11c), after FIXES_27NOV_LATE and MILD_EXTRAS. Start with 0 telemetry, 1 server knows the FPS level, 2 SLEEP (anchored still bodies, woken before any hit), 3 SKIN.
# ⚠ OWNER (27 Nov late): "næste gang jeg ser på min computer skal jeg have et færdig spil, ikke noget 5/10". Read OVERVIEW "THE FINISH LINE" and follow it for the rest of the run. First: `RAGDOLL_10.md` A2 (X-ray only on the shot limb, 2 s + a 1 s fade; the whole v6 mesh must never turn to glass from one limb).
 A2 DONE v1343 (the mesh is glass only with the toggle; a shot limb glows alone, 2 s + 1 s fade). Round-head accessories DONE v1344 (anything welded on above the old head's middle is lifted to the round head's top, on this screen; no hats were on at the check, December hats will show it). Head balance: no change needed (the round head is a massless look; the physics head and its mass are the same). Ride grips: one server sample showed a "Ride" body 398 studs from its saddle (likely a hidden other lab, gone a moment later): OWNER CHECK on the bike.
# PHYSICS_DEEP DONE (27 Nov late, v1328-v1334): every probe goal met or close (standing still 0.000-0.025 studs in 10 s, no self-contact, no state flapping, no bounce off kerbs, 87% of walks on a path, run form, gun back-off once). The owner tests it (PHYSICS_DEEP "Check"). Then go on with the next rows.
# OWNER'S v6 TEST (27 Nov late): A (X-ray 3 in a row / 3 s, the torso bug) DONE v1327; C (round grey head with the face) DONE v1327; D measured upright with the arms down (the old long arms were the cause), run tuning left; E slugs only in X-ray on the bones and only the 3 newest holes drip (already). B (the whole skeleton in every limb) is LEFT: check that the hand, foot and head bones show. See RAGDOLL_10 "the OWNER'S TEST". B: the kneecap (DummySkins) and a skull, eye holes and jaw in the round head (SmoothBody, shown in X-ray) are in the repo; PENDING into Studio (Studio was in Play when built: sync DummySkins + SmoothBody by length, then one quick Play).
# CLOUD CODE (27 Nov late, owner: "Fiks så der ikke er lilla striber"): the purple sticks were the welded Trickle parts under dripping holes; off now (`Config.DRIP_TRICKLE = false`, `Client/BloodFx.luau`). Push both files into Studio (length check), one quick Play. Holes still drip drops (the 3 newest).
# v6 FIT PASS (27 Nov run 6, v1319-v1325): DONE 0 hookup, 1 BodyShape, 2 physics sizes, 3 X-ray glass shell, 4 holes on the v6 surface, 5 CPR hands on the deeper chest, 6 arms shortened so props sit in the drawn hand, 8 bandages, 9 face (no change). LEFT (see RAGDOLL_10 "THE v6 FIT PASS"): 7 ride grips (owner check), 10 far bodies as a cheap v6 mesh, the head balance, accessories on the round head.
# The dog (A0) is APPROVED FOR NOW by the owner (27 Nov late: "hunden er godkendt for nu, men ... vi skal gøre den bedre, men først til sidst"). Use it as it is. Make it better only at the very END of the run (OVERVIEW PHASE 8 row DOG3, before END), and remind the owner in the final message. The cloud's review (4/10) for that pass: (1) real hind legs with a dog's hock bend, both standing, never a lifted sock shape; (2) real paws with toe pads, not round stumps; (3) a longer, crisp muzzle with a clear black nose and a mouth line; (4) a shorter, thicker neck (a dog, not a llama or deer); (5) a deep chest and a broad body from the front, not two tubes; (6) a crisp black saddle on the back with clean edges, not smudged; (7) a long, bushy tail.


(Old runs, probe numbers and done instructions: `docs/NOW_ARCHIVE.md`; grep it, never read it whole.)

- **28 Nov morning (cloud):** BATCH 0 in RUN.md: CALM_GUARD (fling stop + cause log), CAP_NEVER_YOURS (punched body sent away), GYRO_RIDE/GYRO_AUTO, TRY_OFF, PRESS_HOLD, SPIDER_REAL_BODY, V7_ON_AXIS (X-ray bones + holes on arms/legs), KEEP_CLEAR/TerrainClear (weapon range in the hill), CPR_CLEAR; plus the OWNER REQUEST LEDGER (every request since 26 Nov, to verify one by one).


## 30 Nov, 0.84.1: PAID_EIGHT weapon stand
- Done: Nuke, Plasma Blade, Golden Popper, Railgun, Gravity Gun, Black Hole, Rocket Tube, Laser Rifle locked (Toys.PAID_EIGHT, unlockAt 1e6, `pass`), sold as 9 game passes (Shop.OFFERS Weapon_<id> + AllEight, id 0 = "Coming soon") at a stand on the spawn plaza (MapShopService.buildWeaponStand, built by Playground after LabOwnerMap). ALL / Everything pass owners and old `owned` keep them.
- Left: the owner creates the 9 passes and sends the ids; check the stand's spot in a Play (STAND_AT (-27, 4, -133.5) from the lab origin).

## 29 Nov day, /klar loop (PC): ANATOMY_PLAN A-D
- Done: the blocky body ON (blind A/B 7.5 vs v6 4.2), classic faces, plasters, X-ray on the blocks, heavy purple blood (GORE_LEVEL mild_heavy), shirts and trousers, darker floors and a blue ring, phone shading, C2 one next goal after the first KO, FIRST_UNLOCK_2, D6 heavy hit-stop, D4 loose broken shoulders/hips.
- Gate: 0.80.7 passed the smoke round (60 fps, 0 errors); waiting for the owner's Alt+P.
- Left: the look's blind score is 5.8-7.5 (under 9): the causes are in RUN.md NEXT WORK 00 (a 3-reviewer panel next). D1-D3, D5 and E-J of ANATOMY_PLAN.

## 29 Nov night, /klar loop (PC): phases B-E
- READY to publish: 0.80.3 (Alt+P; never restart servers). Smoke PC/phone/tablet 60 fps, 0 errors; money ids verified; council 2 ship-with-caveats, 1 hold.
- Done: FTUE_LINE_NEW, first shot into first person, FRIEND_INVITE_MP on, GUIDE_NUDGE_HONEST, 9 ledger lines ticked.
- Held OFF by the 9/10 rule: GUIDE_GLOW_TARGET/ARROW (7.5 after 3 rounds), SHARK_JAW_LOW (6).
- Left: real low-end phone check of streaming radius 1200; friend invite with 2 accounts; 2.5, 1.12 (LEFT); the 39 % early phone leave.
## RULE FOR EVERYTHING IN THIS PLAN (owner, 26 Nov 2026): mobile first, simple enough for a 10-year-old on an iPad
- **Phone and iPad first:** every new thing is built and checked on the phone and iPad emulators before PC and console.
- **One tap per action:**
  - big buttons (at least 60 px);
  - icons rather than words; at most 2 words on any button;
  - no reading needed to understand it.
- **Hints:** a first-time hint is one short line plus a pointing hand, shown once.
- **Performance:** within the phone caps (ragdolls, particles, parts); light stand-ins far away.

## ANSWERS (cloud session for the owner, 27 Nov): use these, do not ask again
1. **X-RAY on I, REVIVE ALL on X:** yes, keep both.
2. **The angry dummy:** keep the harmless shove (1-3, a cooldown). Never in a NEW player's first 3 minutes (FTUE_10 fix 2).
3. **The dummy colour:** the light grey of F89 (about 163,162,165), as in the owner's reference shots; not the dark 92,95,102 and not yellow.
4. **Maturity:** gore OFF for all ages (decided 26 Nov). Purple cartoon only. Do not ask again.
5. **Death effects for sale:** NOT now. Keep them hidden; revisit after the owner's test and release.
6. **Script Sync:** do not wait for it and do not ask again; keep using the MCP with the length check. (The owner may turn it on later; nothing depends on it.)
7. **Places:** Studio is on the START place. Publish BOTH places only at the very end, after the owner has tested (the steps go in the final message).
8. **The German Shepherd:** no purchase. Blender is installed, so A0 builds a RIGGED shepherd in Blender (CREATURES_ANIM: the dog row), with real leg, tail, ear and jaw animation.
9. **The Ford:** the owner wants only the bicycle and the dirt bike free. Keep the code as it is (the pass is used once it is for sale). The owner puts pass 2092632252 on sale in the Creator Hub.
10. **The 5 new vehicles:** build them fully now (models, features, the touch button), each with SOON until the owner sends the pass ids. The suggested prices stand.
11. **The smooth body v2 (F89):** the owner imports `art/models/mannequin/mannequin_v2.fbx` once (Studio, Home or Avatar tab, Import 3D, as a rig, into ReplicatedStorage as SmoothBody, replacing v1). Until then keep v1 hidden if its arms are still up: show the slim grey block body rather than the bodybuilder pose. No Open Cloud key.
12. **3.18 boxing:** use the default: a free "PICK THE WINNER" (no BOLTS stake; a cheer, a streak and a small streak badge if right). No betting with currency in a kids' game. Now build the fight: 2 ragdolls, the bell, punches with the active ragdoll, knockdowns and the referee's count to 10.
13. **Row 14, a ragdoll in a wheelchair:** build the "ride welded" state in ActiveRagdoll (balance, lift and drive off; the pelvis welded to the seat; the client simulation stays with the chair's owner; a sitting pose; it falls out on a hard stop or a hit) and use it for the wheelchairs, the bicycle passenger and the rocket strap.
14. **F68, the water button:** closed. Real water is always on (F78/F87); nothing to find.

## ANSWERS 2 (cloud, for the owner, 27 Nov late): the open questions below are ANSWERED; do not ask them again
- **Body v3, v4, v5, v6 and the dog:** settled. v6 is APPROVED and imported; the dog is approved FOR NOW (row DOG3 at the very end).
- **Ragdolls per lab (40 on PC):** keep 40, but `DeviceTier` lowers it by itself when the frame rate drops under 50 for 5 s (to 30, then 24). Phones 9, tablets 14, console 20 stay.
- **The police siren (a community sound):** keep it.
- **The body voices (PSE "oof" and the grunt):** keep them, pitched per ragdoll.
- **The control kit (C10):** yes, build on: the Blender look for the button, lever, crank and dial, then move ALL the ~39 machine prompts onto it (CONTROLS_10).
- **Keys, the angry shove, the colour, maturity, death effects, Script Sync, publishing both places, REVIVE ALL on X, the German Shepherd, F68 water, the smooth body import:** all answered in "ANSWERS" (27 Nov) and since. Nothing is waiting on the owner but the PASSES below.
- **The passes the owner still has to make** (until then: SOON, never free by mistake): go-kart 49, police car 99, monster truck 149, bulldozer 149, fire truck 199 Robux; and the Ford's pass 2092632252 put on sale. The bicycle and the dirt bike are FREE (they must never show SOON).

## Funnels to look at (Creator Hub > Analytics > Funnels, live only, v1364)
- Onboarding: Joined, Loaded, BowlingTry, FirstStrike, FirstShot, FirstKO, FirstXray, SecondMachine, ThirdMachine, FirstCare (player CPR), FiveMinutes.
- Custom funnels: PlaytimeNew, PlaytimeAll, NewPhone/NewTablet/NewPC/NewConsole, ShopVisit, Vehicles (Pressed, SatFree, PassPrompt, Bought), Multiplayer. Retired: Tutorial, TakedownsNew.
- Custom events: FirstUse, XrayToggle, BodyCardHidden, CPRDone, BowlingScore (a frame scores at most 30, so the buckets are 0-9 / 10-19 / 20-30, not 0-50/51-100/101+).

## 28 Nov evening, /klar (v1470+): the new RUN.md
- **Proven and built, each with a capture in RUN.md:** GAIT_CENTER (the stoop), GRIP_CARRY (the T-rex jaws), SHARK_REAL_BODY, the rocket pilot, the bicycle (0.16), the V7_WELD head, the V7-2 spike (stopped: it is the current design), lag numbers and the 2.1 cover rule.
- **Clean-up (4.3):** the off paths are gone for BRICK_WALL, DROP_SCORE, PERSONAS, PICK_OUT and NPC_COMMANDS.
- **LEFT:** the newspaper arm (0.14: the drawn arm hangs while the hand bone is raised), the scared hide capture (2.1), the V7-2 switch-over (its own run).

## 28 Nov afternoon, /klar loop (v1465): STOPPED, every RUN item and ledger line DONE / LEFT / OWNER CHECK
- **New switches, all on, all in Studio (v1465 saved):**
  - `TELEPORT_LIFT_RESET` and `BOX_SOFT_PLACE`: 0 CALM_GUARD flings in the last runs (was 3 in 2.5 min);
  - `CALM_GUARD_CARS`;
  - `WASHER_REAL_BODY` and `WASHER_DOOR_FIT`: the washer drum sat on top of the machine;
  - `CHICK_REAL`: a new model, V3Assets.MChick, in the place file;
  - `DROPSPOT_STABLE`: the bear's DROP HERE had crept 53 studs off;
  - `XRAY_TEST_HOOK`;
  - `JUNCTION_ONCE`: the flickering circles;
  - `WALL_FAST_RESET`: the wall rebuilds at 12 s.
- **LEFT for the cloud, with findings in RUN.md:**
  - 0.9 CPR never starts in 3 staged tries;
  - 0.11 the bandage ring floats in front of the chest under V7;
  - the stretcher never stretches (the body stands in the machine);
  - 0.13 the rest (Ride and walking turns);
  - V7-2 (its own run);
  - 2.5 step 3.
- **Staging lessons (RUN.md):** `require` in execute_luau is a copy. Stage through HitRequest, client moves, `Held` on the server, and `XRayWant`.

## 28 Nov night, /klar loop (v1451): STOPPED, every RUN item DONE / LEFT / PART; DOG3 not started
- V7: step 1 (native skin) and step 2 slice 1 (rigid upright, legs off the floor) ON; V7-3 checked (holes, face, X-ray).
- 2.6: CHICKEN_GRIP, FROG_TONGUE_JOINT, MOLE_DRAG, WASHER_PULL, PLANT_LIFT ON (VACUUM_SUCK: no vacuum on this map).
- 2.5: SPAWN_ROOM in Lab/Greeter/NearbyTwo; the Slots module (SPAWN_SLOTS); step 3 LEFT. VisitorService never walks anyone in on the owner map (floorAt needs an old lab plot).
- 1.12 LEFT (3 tries; FEET_GLIDE off). DOG3 next run.

## 28 Nov late, /klar loop (v1450): STOPPED for the owner's test of V7 step 1
- RAGDOLL_V7 step 1 is ON: the engine draws the v6 skin from the physics parts (SmoothBody v7Attach). Owner tests: a fall, standing and walking bodies, holes, plasters, X-ray.
- STANDING_RUN_GAIT on; 1.12 LEFT (the knee events left are bodies falling onto another body).
- 2.7 DONE (13 kinds of plain parts replaced, the spider web last). The shredder pit stays closed (owner: "du bestemmer").
- NEXT after the owner's yes: V7-2 (animated walking until hit, the stagger, the get-up).

## 28 Nov, /klar run (v1448): batch 2.7 models + batch 3 checked
- Done: real models for the gyro, the press, the stretcher, the Tesla coil, the archery target, the sweeper, 63 lamps, 34 benches, 27 crates, 15 barrels, 30 bins, the shredder control box, and the FartGun weapon (all in the place file). LabProps split off LabOwnerMap (Studio's 200000-char cap).
- Left: the shredder's pit is closed, so its rollers cannot be seen; the range shell, the tower rails and the spider web are still plain (the generated web came out as a ball). V7-1 needs the Blender split (the v6 skin follows only bones under its own mesh: v7_bone_test3-6). PERF §6: a phone test. DOG3 last.

## 28 Nov, round 3 of FIXES_28NOV (v1429): STOPPED for the owner's test
15 part: the hill cut back round the weapon range (RANGE_CLEAR); 16: a real animated T-rex (REX_ANIM; old one in ServerStorage.OwnerBackup). SAVE THE PLACE: the new T-rex lives in the place file (V3Assets). 8 part (v1430, GYRO_STYLE): round painted gyro rings, bulbs, a seat with straps. Next: the gyro platform/fence/booth, 15 the range shell as a real model.

## 28 Nov, round 2 of FIXES_28NOV (v1427): STOPPED for the owner's test
13 the crowd in v6 + 20 v6 bodies on phones (V6_EVERYONE), 14 bike riders welded (BIKE_WELD), 10 head holes on the round head (HOLES_EVERYWHERE; BRUISE_PATCH off), 11 gauze at the v6 size. A SmoothBody load error from v1425 was found and fixed in v1426. Next round: 15/16/8 the real models (weapon testing building, T-rex, gyro).

## 28 Nov, round 1 of FIXES_28NOV (v1423): STOPPED for the owner's test
Done and SEEN where a capture can show it: DROP HERE spots at 18 machines, the aquarium stair opening, the straight parking lot, the calm X-ray, the crowding cap; the cloud code of 27 Nov evening and FP_AUTO are in Studio. Next round after the owner's OK: FIXES_28NOV 10-11, 13, 14, then 15/16/8.

## Run end (27 Nov late, v1417)
Built this run (v1349-1417): FIXES_27NOV_LATE, MILD EXTRAS A+C3, LAG-FREE 2 items 0-10, the v6 FIT PASS rest (skull, run arms), PHASE 2-7 rests (bruises heal/patches, hurt rest, bowling turkey/BOLTS/bumpers/cheers, F82 paths, rider pedal, scared hide, persona faces, wheelchair funnel), AUDIT 5/7/17. PARKED (reasons in OVERVIEW): uploads the MCP refuses (Blender models, X-ray glass, LITE mesh, pictures), looks that need a working Play capture (Play captures render white this session: sling, hero drag, bowling show, big ball, bike seat, AUDIT 9-21 UI), owner ids (badges, passes). DOG3 not done.

## Questions for the owner (ALL ANSWERED 28 Nov late: see RUN.md INBOX "ANSWERS 3"; do not ask them again)
- **Boxing bets (row 3):** the plan has betting BOLTS on a boxer. It reads as gambling in a kid-friendly game (and Roblox is strict on it). DEFAULT: not built. Say if you want it as a free "pick the winner" guess with a small prize instead.
- **Bowling badges:** make 2 badges on the Creator Hub, "First Strike" and "Turkey!", and send the ids; they go in Shared/Badges.luau. DEFAULT until then: no badge (the strike and the turkey still pay BOLTS).
- **Drowning (F78 rest):** the plan asks for a drown animation, but SwimService's rule is kid-friendly "a knocked-out ragdoll just floats" and the rating is Mild. DEFAULT: no drowning; tired swimmers keep treading water. Say if you want a mild cartoon version (bubbles, then floating on its back).
- **X-ray glass and hit hull (FIXES_27NOV_LATE 1 and 5):** the 15 limb-shaped pieces are built (`art/models/mannequin/mannequin_v6_xray.glb`, from `build_v6_xray_pieces.py`). The upload was refused: the folder is not approved. ONE owner step, either (a) Studio > Assistant Settings > MCP Permissions: add `C:\Users\tristan\Documents\RagdollLab\art\models\mannequin` as an approved upload folder (the next run then uploads, imports and hooks it up), or (b) Studio > File > Import 3D > that .glb, then save. Default until then: no glass at all, only the bones through the skin (never a cylinder).
- **New badges (AUDIT 15):** make 8 badges on the Creator Hub and send the ids: 7-day streak, all weapons, all hats, every machine tried, every animal fed, Legend, first gold mastery star, advent finished. Also change the "Bullseye" badge text to "Fire a ragdoll onto a cannon target." Default: none added until the ids come (a 0 id is never awarded).
- **BODY V6 APPROVED (27 Nov late)**: do THE v6 FIT PASS. (Old:) (27 Nov, run 6) **BODY V6 is ready for your OK:** `art/models/mannequin/review_v6/` (as v5, plus closeup_neck, closeup_shoulder, closeup_hand_thigh). A short thin neck, no dark bands (one clean light grey), the marks on the upper arms and thighs away from the joints, no specks, slivers or holes (checked: one closed shell). 14.5k tris, 44 bones. Say "BODY V6 APPROVED" or what to change. Default: wait.
- **BODY V5: the owner asked for changes (27 Nov late)**: build v6 with `RAGDOLL_10.md` "v6 FIXES". (Old:) (27 Nov, run 6) **BODY V5 is ready for your OK:** `art/models/mannequin/review_v5/` (front, side, three_quarter, back, knocked_down, next_to_player with a real blocky avatar, closeup_hand, closeup_hand_side, closeup_hand_back, closeup_marking, closeup_head). One round SDF body (1.67 deep), 4 separate curled fingers and a short thumb along the index (no hook), clean black bands as mesh loops (one per joint), the head with the face on. 19.1k tris, 44 bones. Say "BODY V5 APPROVED" or what to change. Default: wait.
- (27 Nov, run 6) **The dog, rebuilt:** look at `art/models/dog/review/` (side, three_quarter, front, closeup_head). Say "DOG APPROVED" or what to change. Default: wait.
- **BODY V4: NOT APPROVED by the owner (27 Nov late, "nej")**; build v5 with `RAGDOLL_10.md` "v5 FIXES". (Old:) (27 Nov, run 6) **BODY V4 is ready for your OK:** `art/models/mannequin/review_v4/` (front, side, three_quarter, back, knocked_down, next_to_player, closeup_hand, closeup_marking). One smooth mesh; crisp vector markings and a chest plate in a 2048 map; the rings are flush bands in the surface; big round toy hands; round boots. Say "BODY V4 APPROVED" or what to change. Default: wait (nothing in the game changes before the OK and the import).
- (27 Nov, run 6) **The German Shepherd (A0):** look at `art/models/dog/review/` (side, three-quarter, front). Say OK or what to change; then import `art/models/dog/shepherd.fbx` and I animate it in code. Default: wait.
- (27 Nov, run 5) **Ragdolls per lab (WATCH_EVERY):** a real watcher at every machine needs more bodies: your lab now holds 40 on PC, 20 console, 14 tablet, 9 phone (`LAB_DUMMIES_PC`). If a PC drops frames, say a lower number. Default: 40.
- (27 Nov, run 5) **Body v3:** look at `art/models/mannequin/review_v3/` (front, side, posed, knocked down, next to a player). Say "BODY V3 APPROVED" or what to change. Default: wait (nothing in the game changes until you import it).
- (27 Nov, run 5) **Police siren:** a community upload ("main hi lo", 103787335792735), no PSE siren found. Default: keep it.
- (27 Nov, run 5) **Body voices:** PSE "Video Game Effects 15" (oof) and "Seahorse Whine 10" (get-up grunt), pitched per ragdoll. Default: keep; tell me if they sound wrong.
- (27 Nov, run 5) **The control kit (C10)** is built from parts in code now; the Blender look and moving the ~39 old machine prompts onto it come next. Default: build on.
- X-RAY key: B is already Build mode, so X-RAY is on I now (default). OK, or another key?
- Angry dummy: a harmless shove (now) or scolding only? (`ANGRY_SHOVE`)
- Dummy colour: darker grey (92,95,102, now) or the old (112,114,118)?
- Maturity: keep the gore (13+/17+) or switch it off for all ages? See docs/MATURITY.md.
- Death effects to sell (fireworks, confetti, ghost, gold sparkle, cartoon blast, R$ 49-99 each): create them as passes and send the ids?
- Script Sync is off in Studio: turn it on again, or allow localhost in MCP HTTP allow list (faster, cheaper sessions).
- (26 Nov, F12) Studio now saves to the Multiplayer place. Publish BOTH: File > Publish to Roblox As > the start place (126037745825106) > Overwrite, and the multiplayer place. OK?
- (27 Nov) Script Sync: after turning it on, a change to a file on disk still did not reach Studio. Check the 3 folders show the sync icon and point at DocumentsRagdollLab (ServerScriptServiceServer, ReplicatedStorageReplicatedStorageShared, StarterPlayerScriptsStarterPlayerScriptsClient).
- (26 Nov, F13) REVIVE ALL kept its key X (R and Z are taken). OK?
- (26 Nov, F10) The German Shepherd is one rigid mesh (no free rigged one found), moved by code (trot bob, wiggle, bite shake). For real leg animations: buy or send a rigged German Shepherd (Creator Store id), or keep this?
- (27 Nov, F76) The Ford: its pass 2092632252 is used only if Roblox says it is for sale; otherwise the Ford stays FREE. Put it on sale (or tell me to keep it free). The 5 new vehicles + the bicycle show SOON until you send their pass ids (suggested: go-kart 49, police 99, monster truck 149, bulldozer 149, fire truck 199).
- (27 Nov, S2) The smooth body is built in Blender: art/models/mannequin/mannequin.fbx. Import it ONCE: Studio > File > Import 3D > that file (as a rig), or allow me to upload it as a Model asset on your account (Open Cloud asset:write + an approved folder). Default: waiting; the real hands from parts are on now.

## Phone button map (checked 26 Nov 2026, 0.63.0, iPhone landscape 750x381 in the emulator with DevTouch)
- **Left:** Shop and Menu in row 1, then Multiplayer (`HudMenu.PHONE_KEEP`, `PortalUI` launcher). The move stick is under them.
- **Top centre:** goal pill and gift (no red ! under `PHONE_QUIET`).
- **Top right:** first-person eye, with the body-card arrow just left of it. The arrow moves left of LAB VIEW when that shows.
- **Right column:** X-RAY (60 px, y 62), RELOAD, JUMP.
- **Right bottom:** SHOOT, with TRY right over it (FirstTwo places TRY from SHOOT's real spot).
- **Bottom centre:** the hotbar, 62x56 slots.
- **Studio note:** without DevTouch the emulator reads as a touch laptop and shows the PC sandbox column (1ST/SLOW-MO/REVIVE/RESET), which overlaps JUMP. Real phones never show it.
- Picture: `art/store/phone_hud_0.63.jpg`.
- **F68 water button:** I found no button that turns water on in the start place (0 prompts, click detectors or scripts near water). Which place is it in, and where (a screenshot)? Default: parked until you say.
- **S2 smooth body:** built in Blender (27 Nov), see the question above (one import).
- **M4 smaller map:** Python is installed now; the compact plan is ready (cloud). Built in M4.
- ~~Row 6 new faces~~: done 27 Nov (Pillow installed by the owner; FACES_V2, v1241).


## 28 Nov: DOG3 done
- The v3 German Shepherd is in the game (asset 111266360651397, V3Assets ShepherdV3, `Config.DOG_V3`). Place saved v1473. Left from RUN: the pool-rim CALM_GUARD fling, 4.3 for 5 old switches, V7-2.

## 28 Nov late, /klar (PC)
- DONE: DOG3 (v3 shepherd live, capture dog_v3_ingame2). Cloud code pushed into Studio by length (SmoothBody, Config, FirstShotFP, HudV3); Play clean.
- PART: X-ray lag (XRAY_LITE: 4,176 Parts/916 ms -> 1,554/50 ms), bones smashed (XRAY_SHATTER built, capture owed: Studio's viewport went white in Play), general lag (measured on PC: not CPU-bound; phone needs a real device).
- LEFT: flying KO body (not reproduced in 3 stagings; owner check: was an event on?), mesh bones chalk spec (Blender run), V7-2 Animator switch-over, pool-rim/grass CALM_GUARD fling (seen again on OwnerGrass), 4.3 for 5 switches.

## 28 Nov, /klar continued (PC), v0.80.0
- DONE: LIFT_LEASH (the stale-lift drag, 247-311 studs at 42 studs/s; 0 CALM_GUARD after), X-ray shatter on PC, BOARD_SCROLL_ACTIVE (WorldGuiPass had made the boards inactive), 4.3 five more switches, 0.80.0, release check on PC, council (ship after fixes).
- LEFT: real-phone check (owner), a limp-body speed guard, V7-2, mesh bones.

## 1 Dec 2026: Ragdoll Sled Crash [XMAS] (0.90.0, Config.SLED_CRASH = true)
- Done: sled mode built (mountain, rounds, crash/bones, autopsy X-ray replay + card, podium, Today's Hill board, album, coins/tiers, advent, passes/products, funnel + events).
- Left: compile/Play check in Studio (place was not open), owner creates 3 passes + 2 products and sends ids (Shared/Sled/SledItems), owner picks a licensed Christmas track (SledConfig.MUSIC_ID), store title/description/icon.
