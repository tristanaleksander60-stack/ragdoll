--!strict
-- RAGDOLL FIGHTS (Config.ARENA): every number of the fighting game, from docs/ARENA_SPEC.md. Tune ONLY here, never
-- inline. Server and client both read it; the server's copy decides every hit, damage and state.

local T = {}

T.VERSION = "RF-1"

-- Colours (spec: own identity)
T.BONE = Color3.fromHex("F2EEE3")
T.CYAN = Color3.fromHex("4FE3FF")
T.RED = Color3.fromHex("FF3B3B")
T.GOLD = Color3.fromHex("FFC83D")
T.INK = Color3.fromHex("14161C")

-- Moves (spec 3). startup/active/recovery in s, range in studs, kb = knockback speed forward, up = upward.
export type Move = {
	startup: number, active: number, recovery: number, range: number, damage: number, stamina: number,
	hitstun: number, kb: number, up: number, out: number, outUp: number, spin: number, bones: { number }, label: string,
}
-- (2 Dec, owner: "the delays follow how OP a move is, so you can really get good") every strong move has its own
-- cooldown (`cd`, s) by its power: jab and cross none (spam them, but they are weak), the hook (only as the 3rd hit of
-- a fast L-R-L combo) 0.8, elbow 1.5, kick 2.5, heavy 4, grab 5, slam 6, drop kick 8. Good players save the big
-- ones for the opening (after a parry, a whiff, a guard break) instead of throwing them on cooldown.
-- (7 Dec, HIT2: SQUARE UP, a hit staggers and a KO drops, nobody flies) the pushes are smaller. Before: kb hook 14,
-- elbow 10, kick 22, heavy 26; KO speed out/outUp jab 16/6, hook 26/10, elbow 22/8, kick 34/12, heavy 30/10, drop kick 40/14.
T.MOVES = table.freeze({
	Punch1 = { startup = 0.10, active = 0.08, recovery = 0.12, range = 5.5, damage = 6, stamina = 0, hitstun = 0.20, kb = 4, up = 0, out = 10, outUp = 3, spin = 0, bones = { 1, 2 }, label = "JAB" },
	Punch2 = { startup = 0.10, active = 0.08, recovery = 0.14, range = 5.5, damage = 7, stamina = 0, hitstun = 0.22, kb = 4, up = 0, out = 10, outUp = 3, spin = 0, bones = { 1, 2 }, label = "CROSS" },
	Punch3 = { startup = 0.16, active = 0.10, recovery = 0.30, range = 6, damage = 11, stamina = 0, hitstun = 0.35, kb = 9, up = 3, out = 15, outUp = 5, spin = 4, bones = { 2, 3 }, label = "HOOK", cd = 0.8 },
	Elbow = { startup = 0.14, active = 0.08, recovery = 0.35, range = 4, damage = 14, stamina = 1, hitstun = 0.40, kb = 6, up = 0, out = 13, outUp = 4, spin = 2, bones = { 2, 3 }, label = "ELBOW", cd = 1.5 },
	Kick = { startup = 0.30, active = 0.10, recovery = 0.40, range = 7, damage = 16, stamina = 2, hitstun = 0.45, kb = 14, up = 2, out = 20, outUp = 6, spin = 3, bones = { 3, 5 }, label = "KICK", cd = 2.5 },
	Slam = { startup = 0.12, active = 0.2, recovery = 0.55, range = 5.5, damage = 22, stamina = 3, hitstun = 0, kb = 0, up = 0, out = 0, outUp = 0, spin = 0, bones = { 4, 7 }, label = "SLAM", cd = 4 }, -- (2 Dec, owner: "make slams much easier": was startup 0.2, active 0.15, range 4.5, cd 6)
	Stomp = { startup = 0.25, active = 0.10, recovery = 0.35, range = 6.5, damage = 0, stamina = 0, hitstun = 0, kb = 0, up = 0, out = 0, outUp = 0, spin = 0, bones = { 0, 0 }, label = "FINISH" },
	-- phase 2 moves (`cd` = own cooldown in s; `lunge` = the attacker flies forward at this speed)
	-- (7 Dec) CHARGE: the held PUNCH let go (T.CHARGE); damage and knock grow with the charge (CHARGE_DMG_MULT, CHARGE_KB_MULT)
	Charge = { startup = 0.08, active = 0.10, recovery = 0.40, range = 6, damage = 9, stamina = 1, hitstun = 0.45, kb = 10, up = 3, out = 16, outUp = 5, spin = 2, bones = { 2, 4 }, label = "CHARGED" },
	Heavy = { startup = 0.34, active = 0.10, recovery = 0.45, range = 6, damage = 18, stamina = 2, hitstun = 0.5, kb = 16, up = 4, out = 18, outUp = 6, spin = 3, bones = { 3, 5 }, label = "HEAVY", cd = 4 },
	DropKick = { startup = 0.30, active = 0.12, recovery = 0.75, range = 7.5, damage = 20, stamina = 3, hitstun = 0.5, kb = 34, up = 10, out = 24, outUp = 8, spin = 4, bones = { 3, 6 }, label = "DROP KICK", cd = 8, lunge = 26 },
	Grab = { startup = 0.18, active = 0.12, recovery = 0.5, range = 4, damage = 10, stamina = 2, hitstun = 0, kb = 0, up = 0, out = 18, outUp = 8, spin = 2, bones = { 2, 4 }, label = "THROW", cd = 5 },
	Taunt = { startup = 0.2, active = 0, recovery = 0.9, range = 0, damage = 0, stamina = 0, hitstun = 0, kb = 0, up = 0, out = 0, outUp = 0, spin = 0, bones = { 0, 0 }, label = "TAUNT", cd = 4 },
} :: { [string]: Move })
-- STYLE SPECIALS (2 Dec, owner: "everything in the shop must really work"): the style's HEAVY (G) is its special, each
-- one its own hit (it used to be HAYMAKER under five names). x on the Heavy's damage, knockback, lift and stun;
-- guardBreak = goes through a block; word/color = the big word over the hit for everyone.
T.SPECIALS = table.freeze({
	HAYMAKER = { dmg = 1, kb = 1, up = 1, stun = 1, word = "HAYMAKER!", color = "FFC83D" },
	UPPERCUT = { dmg = 1.1, kb = 0.45, up = 4.5, stun = 1.2, word = "UPPERCUT!", color = "FF5A3C" }, -- (Boxer: a launch straight up)
	["SPIN KICK"] = { dmg = 1.05, kb = 1.7, up = 1.4, stun = 1, word = "SPIN KICK!", color = "4FE3FF" }, -- (Kicker: sent flying)
	HEADBUTT = { dmg = 1.2, kb = 0.6, up = 0.5, stun = 2.4, word = "HEADBUTT!", color = "FF3B3B" }, -- (Bruiser: a long daze)
	["PALM STRIKE"] = { dmg = 0.95, kb = 2.1, up = 1.2, stun = 1, word = "PALM STRIKE!", color = "C9B8FF", guardBreak = true }, -- (Ghost)
})
-- The bones a KO breaks by the last hit (spec 4.2), parts of Shared/Sled/SledBones.
T.BONE_PARTS = table.freeze({
	Punch1 = { "Head" }, Punch2 = { "Head" }, Punch3 = { "Head" },
	Elbow = { "UpperTorso", "Head" },
	Kick = { "UpperTorso", "LeftUpperLeg", "RightLowerLeg", "LowerTorso" },
	Slam = { "LowerTorso", "UpperTorso", "Head" },
	Heavy = { "Head", "UpperTorso" }, Charge = { "Head", "UpperTorso" }, DropKick = { "UpperTorso", "LowerTorso", "Head" }, Grab = { "LowerTorso", "UpperTorso" },
} :: { [string]: { string } })

T.COMBO_WINDOW = 0.55
T.HALF_ANGLE = 40 -- degrees of the hit cone
-- GRAB ASSIST (owner 2 Dec night: "a slam is really hard to land on a phone"): SLAM and GRAB lock on to the nearest
-- fighter in front within the move's range + GRAB_SEEK studs and GRAB_ARC degrees each side, turn you fully to them
-- and, when they stand past the move's own reach, lunge you in (GRAB_LUNGE studs/s for GRAB_LUNGE_TIME s). The server
-- gives grabs GRAB_REACH more studs and a GRAB_HALF_ANGLE cone. Strikes keep the plain close-range AIM above.
-- (2 Dec, owner: "make slams much easier") was SEEK 3.5, ARC 70, LUNGE_TIME 0.12, REACH 1.5, HALF_ANGLE 70; and a SLAM
-- now goes through a block (a grab beats a block; GRAB_BEATS_BLOCK, ArenaCombat.slam)
T.GRAB_SEEK = 5
T.GRAB_ARC = 90
T.GRAB_LUNGE = 30
T.GRAB_LUNGE_TIME = 0.18
T.GRAB_REACH = 2.5
T.GRAB_HALF_ANGLE = 90
T.GRAB_BEATS_BLOCK = true
T.HEIGHT = 4 -- studs of height difference allowed
T.SLACK = 1.5 -- studs added to the range for a moving target (v1: no rewind)
T.AUTO_FACE = 12 -- studs
-- AIM ASSIST (owner 1 Dec late; client ArenaHud.autoTarget/assistedAim, server findTarget's line check): per device
-- the reach (studs) and the arc (degrees each side of where you look) a target must be in, the most an attack turns
-- toward it (degrees, so never a snap or a 180), how long the turn takes (s), and how long the last opponent you
-- traded with stays first (s). A phone gets the most help.
-- FIRST-PERSON TRACKING (2 Dec, phones first): while squared up in first person the view itself drifts onto the
-- target: `track` = how fast it closes the gap (per s), `trackMax` = the most it turns (rad/s, so your own thumb always
-- wins), `deadzone` = degrees left alone (no jitter on a centred target), x`boost` for `boostTime` s after a press;
-- `pvpSticky` = s the last real player you traded with stays first.
-- (owner 2 Dec night: "too much, only when close") the reach is now just past a punch/kick's own range, the arc and
-- turn are narrow, and the first-person drift is a light nudge, so it only helps a fighter right in front of you.
-- (2 Dec, owner again: "closer before it works, and not as strong") range was 6.5/7/7.5, arc 25/32/40, turn
-- 15/22/30, track 1.5/2.5/3.5, trackMax 1/1.6/2.2, boost 1.6
-- (2 Dec, owner: "aim assist on mobile a bit further, and especially behind you") phone range 6 -> 8 (the phone's
-- punch lunge closes 5.5-8 studs), arc 32 -> 40, turn 20 -> 30; and `behind`: with nobody in front, a fighter within
-- this many studs ANYWHERE around you (behind too) is the target and the strike turns you fully to them (0 = off).
T.AIM = table.freeze({
	range = table.freeze({ pc = 5, pad = 5.5, phone = 8 }),
	arc = table.freeze({ pc = 20, pad = 26, phone = 40 }),
	turn = table.freeze({ pc = 10, pad = 15, phone = 30 }),
	behind = table.freeze({ pc = 0, pad = 0, phone = 6 }),
	smooth = 0.08,
	sticky = 2,
	-- (2 Dec, owner: "do aim assist like the big games, per device") the shooters' model (Halo, CoD, Apex, Fortnite):
	-- a MOUSE gets no camera help (pc track 0; only the small per-strike correction above), a PAD gets SLOWDOWN
	-- (`slow`: that share of your own turning is held back while the target is within `slowArc` degrees of the
	-- middle, so the view does not slide off it) and ROTATIONAL assist only while you or the target move
	-- (`trackMoving`), and TOUCH gets the most: slowdown plus rotational assist all the time. Was pc track 1 / max 0.6.
	track = table.freeze({ pc = 0, pad = 1.6, phone = 2.2 }),
	trackMax = table.freeze({ pc = 0, pad = 1, phone = 1.4 }),
	slow = table.freeze({ pc = 0, pad = 0.4, phone = 0.3 }),
	slowArc = 9,
	trackMoving = table.freeze({ pc = true, pad = true, phone = false }),
	deadzone = 3,
	boost = 1.3,
	boostTime = 0.2,
	pvpSticky = 3,
	-- (7 Dec, owner: "the same aim assist as SQUARE UP, also out of first person") T.AIM_3P: in THIRD person a target
	-- is picked in the wider `arc3p`, each strike turns you up to `turn3p` degrees to it (not `turn`), and with the
	-- fists up the camera follows it softly (`track3p` / `trackMax3p`, a mouse never). First person is unchanged.
	arc3p = table.freeze({ pc = 25, pad = 45, phone = 50 }),
	turn3p = table.freeze({ pc = 20, pad = 45, phone = 45 }),
	track3p = table.freeze({ pc = 0, pad = 1.0, phone = 1.4 }),
	trackMax3p = table.freeze({ pc = 0, pad = 0.7, phone = 0.9 }),
})
-- true REPLACES the third-person "per-press turn only" path (ArenaHud aimTrack's first-person-only gate)
T.AIM_3P = true
-- (7 Dec, OPTIMISE 5) aim assist's list of fighters and its ray skip list are rebuilt at most every AIM_LIST_EVERY s (were
-- rebuilt for every ray, several times a frame). 0 = every call, as before.
T.AIM_LIST_EVERY = 0.25
T.INTENT_RATE = 15 -- per second
T.INPUT_BUFFER = 0.15 -- s (client)
T.EARLY_OK = 0.2 -- s a server cooldown may be early and still be buffered (8 Dec: was 0.04; a press that came a
-- little early through net jitter was dropped, the button felt dead. It is held and run on time, never faster)
-- LAG_COMP (8 Dec, owner: "the buttons lag, players blame us when they lose"): a player's strike already started on
-- their screen half a round trip before the server heard it, so the server's wait before the hit check is that much
-- shorter (GetNetworkPing / 2, at most maxOneWay s). Not SLAM / GRAB (their warning stays) and not bots. nil = old way.
T.LAG_COMP = table.freeze({ maxOneWay = 0.1 })

-- Block, parry, dodge, run (spec 3)
T.BLOCK_TAKE = 0.2
T.BLOCK_ELBOW = 0.5
T.BLOCK_SPEED = 0.6
T.GUARD_BREAK_STUN = 0.6
T.PARRY_WINDOW = 0.18
T.PARRY_SLACK = 0.06
T.PARRY_STUN = 0.7
T.TAP_BLOCK = 0.3 -- a phone tap blocks this long
-- DODGE is a DUCK (owner 1 Dec late: "it must not launch you back, you dodge by ducking"): the body drops in place
-- for DODGE_TIME with i-frames; DODGE_DIST is only a small shuffle in the stick's direction (0 = none)
T.DODGE_DIST = 0 -- (2 Dec, owner: a duck goes DOWN, never back: no shuffle at all)
T.DUCK_CAM_DROP = 1.7 -- studs the camera sinks while ducking (first person too: you see the punch pass over)
T.DUCK_CAM_TIME = 0.38 -- s the camera stays down
T.DODGE_TIME = 0.45
T.DODGE_IFRAMES = 0.4
-- THE BOXING RING (3 Dec, owner; ArenaRing): in the crossing at RING_AT (the avenue x -92 and the street z 92),
-- RING_HALF studs from the middle to the ropes, the floor RING_H up. Step in = the challenger, the next to step in
-- fights them, the KO between them pays RING_MULT x; RING_TIME s without one = a draw; afterwards both go RING_EXIT
-- studs past the ropes and wait RING_COOLDOWN s before they may step in again. false = no ring.
T.RING_ON = false -- (7 Dec, owner: "remove the boxing ring")
T.RING_AT = Vector3.new(-92, 0, 92)
T.RING_HALF = 11
T.RING_H = 3
T.RING_MULT = 2
T.RING_TIME = 90
T.RING_EXIT = 14
T.RING_COOLDOWN = 45
T.RING_OUT_WAIT = 12
-- (3 Dec, owner) a SLAM or GRAB aimed at a player lands GRAB_WARN s later than its startup, and that player's DODGE
-- flashes the moment it starts: time to dodge it (ArenaCombat "Incoming", ArenaClient). 0 = the old instant grab.
T.GRAB_WARN = 0.3
-- (3 Dec, owner) "STOMP 1/3" over a downed body shows only until you have finished someone once; false = always
T.STOMP_COUNT_LEARN = true
T.DODGE_COST = 3
T.DODGE_COOLDOWN = 1.2
T.WHIFF_RECOVERY = 0.5
-- COUNTER! (2 Dec, fight polish 1): a clean hit on someone in the wind-up of their own move (its startup, before it
-- lands) does COUNTER_MULT damage and COUNTER_STUN times the hitstun, cancels their move, and shows "COUNTER!" with
-- a bigger hit; rewards timing over spam. Works both ways (bots can counter you too). Not on a block or a dodge.
T.COUNTER_MULT = 1.5
T.COUNTER_STUN = 1.3
-- PERFECT DUCK (2 Dec, fight polish 2): a duck started at most PERFECT_WINDOW s before a strike reaches you makes it
-- whiff PERFECT: the striker is staggered PERFECT_STUN s (their move cancelled), "PERFECT!" shows, the ducker's
-- screen drops into a short slow-motion look (grey, a zoom), and their next clean hit within PERFECT_BUFF s does
-- PERFECT_MULT damage. Only real ducks count (not get-up, combo-breaker or spawn i-frames), and only players earn it.
T.PERFECT_WINDOW = 0.22
T.PERFECT_STUN = 0.45
T.PERFECT_BUFF = 1.5
T.PERFECT_MULT = 1.4
-- LESS SPAM (2 Dec, fight polish 5): the same strike landed again and again does less. Over the striker's last
-- STALE_TIME s, each earlier landing of the same kind (the three jabs are one kind, "Punch") past its free ones
-- (STALE_FREE: a full 1-2-3 jab combo is free, every other move gets one) takes STALE_STEP off, down to STALE_MIN.
-- Mixing moves keeps full damage. The first stale hit tells the striker "MIX IT UP!" (only on their screen).
-- STALE_ON = false turns it off. Works for bots too.
T.STALE_ON = true
T.STALE_TIME = 4
T.STALE_STEP = 0.15
T.STALE_MIN = 0.4
T.STALE_FREE = table.freeze({ Punch = 3 })
-- ROCKED (2 Dec, fight polish 4): under ROCKED_AT of the life a fighter is rocked (fully at ROCKED_FULL): their own
-- screen pulses red at the edges with a heartbeat, loses colour and sways (Client/Arena/ArenaRocked); everyone sees
-- their guard sag and their body wobble (ArenaAnim). Looks only: no change to damage or speed.
T.ROCKED_AT = 0.2
T.ROCKED_FULL = 0.05
T.MAX_STUN = 0.6 -- hitstun never stacks beyond this
T.BREAKER_HITS = 3 -- this many hits in 1 s gives i-frames
T.BREAKER_IFRAMES = 0.4

-- Speeds (spec 10)
T.WALK_RELAXED = 16
T.RUN_RELAXED = 24
T.WALK_SQUARED = 11
T.RUN_SQUARED = 18
T.WALK_STUNNED = 4
T.AUTO_RELAX = 6 -- s with no attack given or taken
T.CAMERA_OFFSET = Vector3.new(1.6, 0.4, 0)
-- (7 Dec, owner: "PlayStation is zoomed all the way in"; a pad has no zoom wheel) studs the camera stays back on a
-- controller with the fists down (ArenaHud; mouse and touch keep 6, they can zoom out themselves)
T.PAD_CAM_MIN = 12
-- CHARGED PUNCH (7 Dec, owner: "hold the punch button and the arm pulls back further and further"): a press shorter
-- than CHARGE_TAP s is the normal punch (sent on release); held longer, the fist draws back (ArenaAnim, the body's
-- "ChargeAt") for up to CHARGE_TIME s and shakes when full; let go = the CHARGE move with damage x1..CHARGE_DMG_MULT and
-- knock x1..CHARGE_KB_MULT. The server times the charge itself. Not in the lesson. false = every press punches at once.
T.CHARGE = true
T.CHARGE_TAP = 0.18
T.CHARGE_TIME = 1.0
T.CHARGE_DMG_MULT = 2.2
T.CHARGE_KB_MULT = 2

-- Stamina (spec 1)
T.STAMINA = 10
T.STAMINA_REFILL = 2 -- per s once STAMINA_DELAY s pass with nothing spending it (empty to full: 5 s + 1 s)
T.STAMINA_DELAY = 1 -- s after the last spend
T.RUN_DRAIN = 1
T.BLOCK_DRAIN = 0.5
T.BLOCK_RETRY_STAMINA = 0.15 -- (3 Dec) a held block the server dropped goes back up once the bar is this full
-- (8 Dec, owner: "the same system as the picture: the bottom bar is the run, the middle the fight, the top HP")
-- RUN_STAMINA: running has its own bar (the thin green one) and no longer drains the fight stamina (the yellow one:
-- moves, block, dodge). `max` s of running at `drain` 1/s, refilled at `refill` per s once `delay` s pass with no
-- running. Replaces RUN_DRAIN on the fight stamina. nil = one stamina for both, as before.
-- (8 Dec, owner: "the green stamina must run out when your HP gets low") below `lowHp` (a share of T.HP) the run bar
-- drains `lowDrain` per s even standing and does not refill, so a hurt fighter cannot run away.
T.RUN_STAMINA = table.freeze({ max = 10, drain = 1.4, refill = 2.5, delay = 0.8, lowHp = 0.35, lowDrain = 2.5 })
-- (8 Dec, owner's picture) VITALS_LOOK: HP, fight stamina and run in one dark framed panel bottom-left (ArenaHud):
-- the colours and how many segments each bar has. Replaces the loose HP bar over the thin cyan stamina.
-- (8 Dec, owner's picture: "PAYBACK must show like this and not 2 times") PAYBACK_LOOK: the PAYBACK word over the
-- target and on the respawn flight's sign is red letters with a black outline, no red box; the marker waits while
-- the flight's sign is up. Replaces the white word in a red pill. nil = the pill.
T.PAYBACK_LOOK = table.freeze({ color = Color3.fromRGB(238, 40, 46), outline = 3 })
-- (8 Dec, owner's picture) CONTROLS_LOOK: closed, the key list shows only H CONTROLS and under it Q SLAM, R ELBOW,
-- E KICK `gap` px apart (ArenaHud.renderControls). Replaces the six main keys. nil = the six.
T.CONTROLS_LOOK = table.freeze({ gap = 34, scale = 1.25 }) -- (`scale`: the move row against the H line)
-- (8 Dec, owner's picture) MENU_FOLD: a dark tab with < / > beside the side menu folds it away and back (ArenaHud):
-- `w` x `h` px, chevron `text` px, `gap` px right of the menu, `at` = how far down the menu (0..1). nil = no tab.
T.MENU_FOLD = table.freeze({ w = 34, h = 62, text = 30, gap = 6, at = 0.3 })
-- (8 Dec, owner: "claim your gift at the Christmas tree") TREE_GIFT: a pile of presents under the court's tree with
-- a prompt (`prompt`, held `hold` s, within `reach` studs) opens today's advent door, the same as DAILY. Over it each
-- player sees DEC <day> and CLAIM! or NEXT IN <time to the next UTC day>. nil = no pile.
T.TREE_GIFT = table.freeze({ prompt = "CLAIM GIFT", hold = 0.3, reach = 10 })
T.VITALS_LOOK = table.freeze({
	hp = Color3.fromRGB(226, 52, 38), hpSegs = 8,
	fight = Color3.fromRGB(238, 196, 34), fightSegs = 9,
	run = Color3.fromRGB(120, 196, 30),
})

-- HP (spec 3)
T.HP = 100
T.REGEN = 4
T.REGEN_AFTER = 5

-- OUT and get-up (spec 4.1)
-- FINISH2 (7 Dec, the owner's GO on docs/SQUAREUP_PLAN.md part B): ONE stomp finishes (was 3) and a body nobody finishes
-- is up again soon: a player who mashes GET UP after MASH_MIN s (about 2 s with the rise), one who does not after
-- OUT_TIME s (was 5), a bot after OUT_BOT s (a little longer, so a new player has time to walk in and stomp). A bot
-- waits BOT_FINISH_WAIT s before it stomps a player, so mashing still saves you from bots. false = 3 stomps, as before.
T.FINISH2 = true
T.OUT_TIME = if T.FINISH2 then 3 else 5
T.OUT_BOT = if T.FINISH2 then 4 else 5
T.BOT_FINISH_WAIT = if T.FINISH2 then 1.8 else 0
T.GETUP_HP = 40
-- (8 Dec, owner: "remove the stars and lightning emoji round your head") NO_HEAD_SIGNS: no spinning stars over a
-- knocked-out body (ArenaFx.stars) and no star / lightning over the head for PERFECT / COUNTER (ArenaSigns).
-- Replaces those. nil = shown.
T.NO_HEAD_SIGNS = true
-- (8 Dec, owner: "a small thank you for joining gift with a quiet notice where you get the first tape free after the
-- tutorial") WELCOME_GIFT: `after` s after the yard is left the `glove` goes on (T.GLOVE_LADDER's first step, early)
-- and `text` shows in the corner news in `color`, not the big gold NEW GLOVES. nil = no gift.
T.WELCOME_GIFT = table.freeze({ glove = "Tape", after = 1.5, text = "THANK YOU FOR JOINING \u{2764}\u{FE0F}  FREE TAPE ON YOUR HANDS", color = "FF7AB8" })
-- (8 Dec, owner: "make it so you get bruises etc. in the face, a black eye etc.") FACE_MARKS: clean hits to the head
-- add up on that body (of T.HP 100) and at each mark's `at` its picture fades in (`fade` s) on the head's front
-- (ServerScriptService/.../ArenaFace; pictures drawn in art/face). New body = clean face. nil = no marks.
T.FACE_MARKS = table.freeze({
	fade = 0.4,
	marks = {
		{ at = 12, image = 93172989202684, alpha = 0.05 }, -- a bruise on the cheek
		{ at = 30, image = 124414292935287, alpha = 0 }, -- a black eye
		{ at = 50, image = 119438231505370, alpha = 0.1 }, -- a scrape over the brow
		{ at = 70, image = 127162839573858, alpha = 0 }, -- the other black eye
	},
})
T.GETUP_IFRAMES = 1.5
-- SECOND WIND (2 Dec, owner: "30 % chance you wake up again with a quarter of your life"): a knocked-out PLAYER
-- (street only, not THE PIT or the lesson) gets up where they lie with SECOND_WIND_HP of their life and the get-up
-- i-frames, instead of a respawn. Fair to the one who knocked them out: SECOND_WIND_WARN s before, everyone sees
-- "GETTING UP!" over the body, so the finisher (a stomp while OUT) is still the sure way to end it.
-- (2 Dec, owner: "you wake up if you are not stomped") now EVERY knocked-out player gets back up where they lie
-- unless they are finished (stomped) first; replaces the 30 % chance. Only the stomp sends you to a respawn.
T.SECOND_WIND_CHANCE = 1
-- KNOCKDOWNS (2 Dec, owner: "someone gets knocked down at random, a bigger chance the lower your life; then you can
-- be stomped if you do not get up before they stomp you and finish you; knocked out again and you are done"). Every
-- clean hit may drop the one hit while they still have life: chance = KD_BASE * (1 - life share)^KD_CURVE, at most
-- KD_MAX (about 3 % at 80 % life, 12 % at 50 %, 25 % at 20 %). Down is the same OUT as a KO (stomp it to FINISH)
-- and you get up with the life you had; a KO at 0 life gets you up with SECOND_WIND_HP. The SECOND time you go down
-- in one life you stay down and respawn (KD_LIVES = downs a life survives). Not in THE PIT or the lesson.
T.KD_ON = true
-- (2 Dec, owner: "it must be harder to get knocked out") was KD_BASE 0.35, KD_MAX 0.3
T.KD_BASE = 0.15
T.KD_CURVE = 1.8
T.KD_MAX = 0.12
T.KD_LIVES = 1
-- GET UP (2 Dec, owner: "knocked out: no HUD on your screen, only a GET UP button you spam to get up before you are
-- stomped"). Each press (at most one per MASH_GAP s) takes MASH_STEP s off the time down, never below MASH_MIN s
-- after the KO. Only a player who can still get up gets the button (not the last down of a life).
T.MASH_STEP = 0.18
T.MASH_GAP = 0.06
T.MASH_MIN = if T.FINISH2 then 1.8 else 1.6
-- (8 Dec, owner: "remove space / tap to get up, you should just get up by yourself") AUTO_GETUP: a player who can get
-- up does so `after` s (the time the fastest masher had), with no button and no key; a stomp still adds its hold.
-- Replaces the GET UP button and "Mash". nil = the button.
T.AUTO_GETUP = table.freeze({ after = T.MASH_MIN })
T.SECOND_WIND_HP = 0.25
T.SECOND_WIND_WARN = 1.6
T.MAX_RAGDOLLS = 12

-- THE BODY, THE HITS AND THE SLAM LIKE SQUARE UP (7 Dec, the owner's GO on docs/SQUAREUP_PLAN.md part A; the times are
-- read frame by frame from a video). Each part has its switch; false = as before.
-- RAG2: a body that is down is loose (the joints' strength RAG_TONE, was 3000 = a stiff doll). The struck part takes
-- RAG_STRUCK x the push, it tips over with the hit (RAG_TIP rad/s) and rolls onto its back (RAG_SETTLE_*: s before it
-- starts, s it may take, rad/s). RAG_JOLT = studs/s the limbs jump when the body is stomped or slammed.
T.RAG2 = true
T.RAG_TONE = 0
T.RAG_STRUCK = 1.6
T.RAG_TIP = 5
T.RAG_SETTLE_AFTER = 0.45
T.RAG_SETTLE_TIME = 1.6
T.RAG_SETTLE_SPIN = 5
T.RAG_JOLT = 12
-- (7 Dec, owner: "they fall a little through the ground") a lying body's torso or head more than RAG_SUNK studs under the
-- floor is lifted back onto it, a hand or foot is pushed up (ArenaCombat.keepUp)
T.RAG_SUNK = 0.2 -- (8 Dec: was 0.3)
-- (8 Dec, owner: "half under the ground when KO'd") RAG_SUNK_FIX: keepUp also lifts a body at REST (anchored parts
-- were skipped) and finds the floor from 4 studs over the chest (was 1.5: a deep chest missed its floor). false = old way.
T.RAG_SUNK_FIX = true
-- (7 Dec, OPTIMISE 3) a loose body that has lain still RAG_REST s (no part faster than RAG_REST_SPEED studs/s) is anchored
-- until something moves it again (ArenaCombat wake/restCheck): its limbs stop being sent to every screen. 0 = off.
T.RAG_REST = 0.6
T.RAG_REST_SPEED = 0.6
-- (7 Dec, owner: "NPCs must not fight each other while they fight a real player") a street bot cannot hit a street bot:
-- a swing meant for a player used to land on the bot beside it, which then hit back. true = as before.
T.BOTS_HIT_BOTS = false
-- THE OG TAG (7 Dec, owner): a gold stand beside the TOP FIGHTERS podium; hold the button there and OG stands under your name
-- for everyone, for good (saved). false = no stand, nobody new gets it; those who have it keep it.
T.OG_STAND = true
-- HIT2: the head snaps to the side the fist came from, orange star sparks, warm red edges when you are hit, dark edges
-- on a DROP KICK; a clean DROP KICK puts them on the floor for DROP_LIE s
T.HIT2 = true
T.DROP_LIE = 1.6
-- SLAM2: SLAM_RISE s up over the head (SLAM_OVER studs over the slammer's root, SLAM_OVER_OUT in front), SLAM_DROP s down
-- to the floor SLAM_LAND_OUT in front, then SLAM_KNEEL s on one knee. A low side camera for both, then over the body.
T.SLAM2 = true
T.SLAM_RISE = 0.62
T.SLAM_DROP = 0.2
T.SLAM_OVER = 4.1
T.SLAM_OVER_OUT = 0.9
T.SLAM_LAND_OUT = 3.2
T.SLAM_KNEEL = 0.4
-- (7 Dec, owner: "take hold of the hips when you slam, the other must not just fly") SLAM_HIP: the slammer's hands hold
-- the slammed one's hips (ArenaSlamGrip, IK on the arms: `side` studs out from the middle of the hips, in over `reach` s,
-- let go over `release` s), and the hips are carried where the hands can reach: `out` studs in front at the start
-- (replaces SLAM_GRIP_OUT 2.6 there), `over` studs up over the head (replaces SLAM_OVER 4.1), `land` in front on the
-- floor (replaces SLAM_LAND_OUT 3.2). nil = the old SLAM2 path, no hands on the hips
T.SLAM_HIP = table.freeze({ side = 0.75, reach = 0.1, release = 0.2, out = 1.8, over = 3.7, land = 2.6 })
-- KO2 (7 Dec, part B): your own KO is a picture (ArenaKoLook): KO_IMPACT s of hard black and white with film grain, a blink
-- of colour, KO_DRAIN s down to a warm grey with brown-red edges, and the camera straight over your body
-- (ArenaSlamCam.knocked) until you stand or get a new one. A finish on you = FINISH_IMPACT s of black and white again; the
-- one who did it gets KO_IMPACT_ATT s. Replaces the black eyelids (ArenaEyes), OutGrey and the blue KO tint (false = those).
T.KO2 = true
T.KO_IMPACT = 0.28
T.KO_DRAIN = 0.2
T.KO_IMPACT_ATT = 0.12
T.FINISH_IMPACT = 0.15

-- Slam (spec 4.3)
T.SLAM_HOLD = 0.25
-- (2 Dec, owner) the hold: the hips in the slammer's hands, GRIP_OUT studs in front, rising from GRIP_LOW to GRIP_HIGH over
-- the slammer's root while the body tips back SLAM_TIP degrees, facing the slammer; GROUND_FIX s of no limbs in the floor
T.SLAM_GRIP_OUT = 2.6
T.SLAM_GRIP_LOW = 0.4
T.SLAM_GRIP_HIGH = 3.2
T.SLAM_TIP = 70
T.SLAM_GROUND_FIX = 1.2
T.SLAM_LIFT = 0.2
T.SLAM_FORWARD = 18
T.SLAM_DOWN = 30
T.SLAM_SPIN = 6
-- (7 Dec, owner) PAYBACK and its REMATCH open only on a new body (you were finished), never when you get up from a KO
T.PAYBACK_ON_DEATH = true
-- (7 Dec, owner: "low HP: a little blurred and a little slower") under `at` of full HP: walk and run x `speed`, a blur up
-- to `blur` (0 at `at`, full near 0 HP), and a hit while low now and then (`pulseChance`, at most every `pulseGap` s)
-- adds `pulse` more for `pulseTime` s. nil = off
-- (7 Dec, owner: "nothing may overlap on the screen") cards and notices take turns in their screen zone (ArenaLayout):
-- one word banner at a time, PAYBACK / offer cards / GET BACKUP wait for each other. false = the old way
T.NO_OVERLAP = true
T.LOW_HP = table.freeze({ at = 0.3, speed = 0.85, blur = 5, pulse = 10, pulseChance = 0.4, pulseGap = 4, pulseTime = 0.5 })
-- (7 Dec, owner: "far too many particles when you hit someone") HIT_SPARK replaces the fixed hit burst (12 / 22 sparks,
-- 5-12 stars, a flash of 3): how many sparks and stars a light / heavy hit throws, their size (x) and the flash.
-- nil = as before
-- (7 Dec, owner: "the glove is absurd") GLOVE_FIT replaces the glove's 1.6 size top (tall avatar hands got balloons)
-- and the white side badge (a button-like dot): `maxScale` = the most a glove grows with the hand, `badge` = keep the
-- dot; `wrap` = the cuff wraps the real forearm's end (`wide` x its width, `over` studs up over the sleeve) instead of
-- a thin can on the hand. nil = as before
T.GLOVE_FIT = table.freeze({ maxScale = 1.15, badge = false, wrap = true, wide = 1.08, over = 0.4 })
-- (7 Dec, owner: "the glove is absurd ... do it properly") GLOVE_MESH replaces the glove built from balls and
-- cylinders with a real pair of boxing-glove meshes (ReplicatedStorage.GloveMesh.Left / .Right, saved in the place) in
-- the glove's colour; the hand inside is hidden. `height` = the glove's height on a standard hand (studs), `up` = the
-- glove's centre up the hand when it has no forearm (x hand height, toward the wrist), `follow` = how far it moves onto the forearm's line,
-- `cuff` = where the meshes' cuff sits off their middle (x the glove's size; X toward the back of the hand, Z back).
-- `over` = how far the glove's top goes in under the sleeve (x the glove's height; only the narrow cuff ring).
-- nil (or no templates in the place) = the old build
T.GLOVE_MESH = table.freeze({ height = 1.65, up = 0.3, over = 0.18, follow = 1, cuff = Vector3.new(0.2, 0, 0.16) })
-- (7 Dec, owner: "only the one being slammed sees it in third person, except in the tutorial") SLAM_CAM_VICTIM replaces
-- the SLAM2 side shot on both screens: only the slammed one's screen cuts to it (and the slammer's in the lesson).
-- nil = both, as before
T.SLAM_CAM_VICTIM = true
-- (7 Dec, owner: "2-3 seconds after the tutorial before you are teleported") seconds from the lesson's end to the
-- block (replaces the fixed 2.6). nil = 2.6
T.LESSON_LEAVE = 0.3
T.HIT_SPARK = table.freeze({ sparks = 4, sparksBig = 7, stars = 1, starsBig = 3, size = 0.6, flash = 1.2 })
-- HIT FEEL (7 Dec, owner: "the punch felt unreal; you must feel every punch and kick as if you did it for real"): in
-- first person the fist pulls back a touch (wind = share of the way out, windBack) then SNAPS out, and on a landed hit
-- holds at full reach (hold / holdHeavy s) with a small bounce back off them (recoil studs) before it comes home;
-- the view kicks kick x harder. Your own clean hit shakes on the same frame as its sound (shake, light hits) with a
-- short rumble (haptic). Replaces the even smoothstep strike and the 0.05-0.08 s late 0.12 shake. false = the old way.
T.HIT_FEEL = table.freeze({ wind = 0.3, windBack = 0.12, hold = 0.07, holdHeavy = 0.12, recoil = 0.3, kick = 1.4, shake = 0.2, haptic = 0.35 })
T.SLAM_LIE = 2.6 -- (7 Dec, owner: "longer before you get up after a slam"; 3 Dec: 1.6, before that 1.2)
-- SLAM STOMP (3 Dec, owner: "you can stomp people who were slammed"): a stomp on a body lying from a slam (not OUT)
-- does SLAM_STOMP_DAMAGE (x PLAYER_TAKE / BOT_TAKE as any hit), holds them down STOMP_HOLD s more (at most
-- SLAM_STOMP_MAX stomps per slam), and at 0 HP it is a KO (then the usual STOMP x3 finishes them)
T.SLAM_STOMP = true
T.SLAM_STOMP_DAMAGE = 12
T.SLAM_STOMP_MAX = 2
T.SLAM_IFRAMES = 0.8

-- Finish (spec 4.4)
T.FINISH_BOUNCE = 20
T.FINISH_RESPAWN = 1.5
-- REPLAY (7 Dec, docs/SQUAREUP_PLAN.md part C): a finished PLAYER sees what happened (ArenaReplay, about 3.3 s) before the new
-- body; REPLAY_RESPAWN s from the finish to it, never sooner (7 Dec, owner: no skip). false = no replay, FINISH_RESPAWN
-- for everyone.
T.REPLAY = true
T.REPLAY_RESPAWN = 3.7
-- STOMP x3 (2 Dec, owner): stomps on one down before it is a FINISH; each earlier stomp holds the body down this much more
T.STOMPS_TO_FINISH = if T.FINISH2 then 1 else 3
T.STOMP_HOLD = 0.5
-- first-person BLOCK (2 Dec): how far the arm copy slides down and forward while blocking, so the raised fists show
-- the FOE BAR at the top while trading hits (ArenaFoe): off (2 Dec, owner); the hit counter stays
T.FOE_BAR = false
T.FP_GUARD_DROP = 0.6
-- first-person LEG MOVES (3 Dec, owner: "you must clearly see it when you kick etc. in first person"): the kicking leg
-- sat under the bottom of the view. For KICK / DROP KICK / STOMP the arm-and-leg copy leans back FP_LEG_TILT degrees
-- (about the point under the eye, so a leg out in front rises into the picture), slides FP_LEG_FWD studs forward and
-- FP_LEG_UP up, peaking on the active frames and easing back with the recovery. 0 = as before.
T.FP_LEG_TILT = 30
T.FP_LEG_FWD = 0.5
T.FP_LEG_UP = 0.35
T.FP_GUARD_FWD = 0.5
-- (7 Dec, owner: "the gloves and arms like SQUARE UP") first person: the arms turn `spread` degrees out from the shoulders
-- (the fists apart, in the lower corners) and the copy sits `down` studs lower and `fwd` studs nearer the lens (bigger
-- fists); not while blocking (FP_GUARD keeps the block in the middle). nil = as before
T.FP_SQUAREUP = table.freeze({ spread = 12, down = 0.12, fwd = 0.1 })
-- (7 Dec playtest, owner: "you cannot see your fists") FIRST-PERSON FIT, replaces trusting the viewmodel's fixed BACK
-- alone: on avatars whose guard puts the fists beside the ears (behind the lens), the arm copy slides forward along
-- the look until the nearest hand is `depth` studs in front of the lens and `edge` studs inside the picture's side
-- (at most `max` studs), and sinks up to `drop` studs so the fists sit low like SQUARE UP. `out` / `back` = how fast
-- it slides out / home again (per second); `guard` studs more depth while blocking (the two gloves meet in the
-- middle and would cover half the screen). nil = as before
T.FP_FIT = table.freeze({ depth = 1.6, guard = 0.7, edge = 0.35, max = 3.5, drop = 0.45, out = 14, back = 2.5 })
-- (7 Dec, owner: "1:1 like the SQUARE UP picture, get a grip") FIRST-PERSON GUARD, replaces T.FP_FIT and
-- T.FP_SQUAREUP's spread for the arms (both stay only as the fallback with this nil). Each forearm is placed by the
-- screen, the same on every avatar: `left` / `right` = where each fist sits (fractions of the screen's width u and
-- height v, measured off the SQUARE UP picture), `depth` studs in front of the lens; `elbow` = from the fist toward
-- the elbow (camera space, studs, left arm; the right is mirrored): the forearm comes in from the lower corner.
-- `strike` = where a punch goes (u from the middle, v, depth, the straight arm's elbow), `block` = both fists in the
-- middle (`gap` = studs each stays off the middle), `roll` = degrees the fist turns about the forearm, `toReal` / `toPose` = how fast an arm blends to the real
-- body for ELBOW / SLAM / GRAB / TAUNT and back (per second), `sleeve` = how many times longer the copy's forearms are
-- (so the sleeve runs out of the picture, never a cut arm in the air). nil = as before
T.FP_GUARD_POSE = table.freeze({
	-- (8 Dec, T.FP_FISTS: big fists low in the corners like the owner's screenshots; was 0.24/0.68, 0.77/0.75, 3.0)
	-- (8 Dec, T.FP_FISTS second reference: the left hand further off and smaller, the right one near and big)
	left = { u = 0.24, v = 0.66, depth = 3.0 },
	right = { u = 0.82, v = 0.5, depth = 2.1 },
	depth = 2.2,
	elbow = Vector3.new(-0.45, -0.7, 1.2),
	strike = { u = 0.06, v = 0.52, depth = 4.2, elbow = Vector3.new(-0.35, -0.45, 1.2) },
	-- (7 Dec, owner: "blocking must be clearer in first person") the gloves come up big in front of the face, you
	-- peek between them (was u 0.16, v 0.6, depth 3.2, gap 1.25: two small gloves low on the screen), and the screen
	-- edges go a soft blue (tint = edge opacity at full block)
	block = { u = 0.12, v = 0.5, depth = 2.4, gap = 0.8, elbow = Vector3.new(-0.15, -0.8, 1.1), tint = 0.45 },
	roll = 45,
	sleeve = 2.6,
	toReal = 30,
	toPose = 8,
})
-- (8 Dec, owner: "the hands and the forearm must not show: only our own fists, so gloves go on top easily; exactly
-- as on the screenshots") FP_FISTS: in first person the hands and forearms are invisible and each hand carries a big
-- blocky fist built by ArenaViewmodel (palm, four curled fingers, knuckles, thumb, a short wrist out of the picture),
-- skin-coloured; a glove is scaled up round it. `size` = studs per fist unit (the palm is about 1 x 1), `wrist` = the
-- wrist's length (fist units), `glove` = how big a glove is against the fist. Replaces FP_GLOVE_SLEEVE (forearm in
-- the glove's colour) and FP_GLOVES_ONLY (floating glove). nil = the avatar's own hands and forearms.
-- (8 Dec, owner's second reference: "the hands must look like this and squeeze and move around") the fists became
-- HANDS: a thin palm, four fingers of three joints and a thumb of two, nails on the backs, posed every frame.
-- `palm` = where the right hand's palm faces (camera space; the left is mirrored): to the lens and a little to the
-- middle, so the curled fingers' nails face you as on the reference; `back` = from the hand to its wrist (camera
-- space, the right hand's): down to the lower corner, the fingers pointing in and up. `glove` / `wrap` = a boxing
-- glove's / hand tape's size against the hand. `squeeze` = the finger curl in radians: `open` relaxed, `shut` a
-- tight fist (punch, block), `pulse` how much of that the guard squeeze uses, `rate` rad/s, `speed` how fast.
T.FP_FISTS = table.freeze({
	size = 1.0,
	wrist = 0.5,
	glove = 0.62,
	wrap = 1.25,
	palm = Vector3.new(-0.35, 0.1, 0.93),
	back = Vector3.new(0.75, -0.6, 0.3),
	sleeve = { len = 3, color = Color3.fromRGB(26, 26, 30) }, -- (the reference's dark cuff out of the corner)
	squeeze = { open = 0.9, shut = 1.3, pulse = 0.5, rate = 2.6, speed = 12 },
	-- (8 Dec, owner: "you must not see your arms before you punch with that arm; only the hands. When you punch you
	-- see the arm stretch out and hit the other one in the face") `arm`: in the guard the sleeve is hidden; while a
	-- punch is out (its reach past `show`) the sleeve runs from the shoulder (`shoulder`, camera space, the right one;
	-- mirrored for the left, below and just behind the lens) to the wrist, `width` studs thick. Replaces the sleeve
	-- that always ran `sleeve.len` out of the corner (sleeve keeps its colour).
	arm = { shoulder = Vector3.new(1.0, -1.3, 0.3), width = 0.55, show = 0.05 },
	-- (8 Dec, owner's screenshot: "there is still a clear gap between the screen and the gloves; no wrist must show")
	-- `edge`: in the guard each hand slides toward its own corner (along its wrist's line on the screen, at most `max`
	-- studs) until the glove's cuff end (bare / tape: the wrist's end) is `margin` past the picture's edge, so the glove
	-- runs out of the picture; under a boxing glove the wrist piece is hidden. Off while punching and blocking.
	edge = { margin = 0.04, max = 2.5 },
})
-- (8 Dec, owner: "hit them physically in the face, not 5 cm off, right in the face") FP_REACH_FACE: a punch with a
-- face in reach ends with the knuckles ON the face: the hand stops `knuckle` studs (the knuckles' depth in front of
-- the hand) plus half the head short of the head's centre, `down` studs below it. Replaces the old aim (0.5 studs
-- short, 0.25 low, 0.2 to the side). nil = the old aim.
T.FP_REACH_FACE = table.freeze({ knuckle = 0.45, down = -0.1 })
-- (8 Dec, owner) FP_GUARD_BOB: in first person the gloves pump forward and back in turn: `fwd` / `up` studs, `rate` rad/s
-- (less while blocking). nil = still.
T.FP_GUARD_BOB = table.freeze({ fwd = 0.28, up = 0.06, rate = 4.2, around = 0.07 }) -- (`around`: studs of a slow drift loop, 8 Dec)
-- (7 Dec, owner: "the gloves must be on the hands") gloves go on again when a hand part is swapped (the avatar's look
-- loading late) or lost its glove, and the first-person copy is made again when the real gloves' pieces change
T.GLOVE_GUARD = true
-- LONG ARMS (2 Dec, owner): every fighter's upper and lower arms are this many times their length (1 = off)
T.ARM_LENGTH = 1.3
T.SPAWN_SHIELD = 4.7 -- (7 Dec: was 3; the respawn camera is PAYBACK_AIM s longer)
-- SPREAD SPAWNS (owner 2 Dec: "spawn on the basketball court and the other court, spread over them"): every spawn
-- and respawn uses spots spread over the basketball court and the plaza court; a spot with no fighter within
-- SPAWN_CLEAR studs wins (random among those), else the emptiest; never the same spot twice in a row for one player.
-- (The old first-spawn greeting, "Hey you new here?", is gone: owner 2 Dec.)
T.SPAWN_CLEAR = 14
T.BOT_RESPAWN = 10

-- Cash, XP, level (spec 5.3)
T.KO_CASH = 15
T.KO_STEAL = 0.10
-- (8 Dec, dislike hunt) a KO takes at most KO_STEAL_CAP cash from the one knocked out (it took 10 % of everything,
-- Robux cash too), and nothing when the attacker is KO_STEAL_GAP+ levels higher. nil = the old way.
T.KO_STEAL_CAP = 50 :: number?
T.KO_STEAL_GAP = 5 :: number?
T.BOT_CASH_PER_LEVEL = 10
T.FINISH_CASH = 10
-- (2 Dec, owner: "cash for a finish, more the higher the level") + this per level of the one finished (level 20 = +$40)
T.FINISH_PER_LEVEL = 2
T.BOUNTY_PER = 25
T.BOUNTY_AT = 3
T.FIRE_AT = 3 -- (3 Dec, owner: "make the fire streak easier to start") was 5
T.BELT_BONUS = 1.2
T.XP_KO = 20
T.XP_FINISH = 10
T.XP_HIT = 1
T.LESSON_CASH = 50
-- (2 Dec, first two minutes) after the lesson a new player gets one clear goal, FIRST FIGHT: knock out a fighter (a
-- marker shows the nearest easy bot, ArenaGuide); the first KO pays FIRST_KO_CASH (lesson 50 + this = Street gloves)
T.FIRST_KO_CASH = 100
-- (7 Dec, economy #1) the first real KO also GIVES these gloves (owned, put on, a big NEW GLOVES! notice); the cash is
-- still paid, so the shop's next glove is closer. nil = the old way (the toast only points at the shop)
-- (8 Dec, owner: "make it so you do not unlock the Street gloves after the first KO") off under T.GLOVE_LADDER: boxing
-- gloves wait for level 6; the first KO pays its cash and says nothing about gloves
T.FIRST_KO_GLOVES = nil :: string?
-- (7 Dec, economy #5) each visit row (ArenaVisits) also keeps the cash earned in play and spent in the shop
T.VISIT_CASH = true
-- FIRST FIGHT GREETER (3 Dec, leave read: only 45 % of new players ever got a KO, 37 % never fought at all and left
-- ~40 s after the lesson; owner: the nearest bot comes up and says hi, fights only if you hit him). Right after CLASS
-- OVER, for a player without `firstKo`, the nearest free street bot within FIRST_FIGHT_REACH studs walks up calm and
-- says hi (FIRST_FIGHT_SAY, ArenaBots.firstFight). His hits do FIRST_FIGHT_TAKE x damage while he is theirs. He lets go
-- when they run FIRST_FIGHT_LEAVE studs away, FIRST_FIGHT_AFTER s after their first KO, after FIRST_FIGHT_TIME s, or
-- when they leave. false = no one walks up.
-- SERVER MERGE (3 Dec, owner: "no 2-3 players alone in a server"; Systems/Arena/ArenaMerge): a public server with
-- MERGE_SMALL players or fewer for MERGE_AFTER s moves its free players (warned MERGE_WARN s first) to the fullest
-- server of the same build that has at least MERGE_GAIN more players and keeps MERGE_ROOM slots free after the move.
-- Busy players (lesson, THE PIT, down, hit within MERGE_CALM s) wait for the next check. false = off.
T.SERVER_MERGE = false -- (3 Dec: off until Custom Matchmaking (Occupancy weight) is tried first; on only if small servers stay)
T.MERGE_SMALL = 3
T.MERGE_AFTER = 45
T.MERGE_GAIN = 3
T.MERGE_ROOM = 4
T.MERGE_WARN = 3
T.MERGE_CALM = 8
T.MERGE_TTL = 60
T.FIRST_FIGHT = true
T.FIRST_FIGHT_DELAY = 3 -- s after CLASS OVER (the fresh body is on the block by then)
T.FIRST_FIGHT_REACH = 150
T.FIRST_FIGHT_LEAVE = 40
T.FIRST_FIGHT_TAKE = 0.3
T.FIRST_FIGHT_AFTER = 6
T.FIRST_FIGHT_TIME = 120
-- the greeter walks up to FIRST_FIGHT_NEAR studs; the first line at once in Roblox's chat bubble, the next ones
-- FIRST_FIGHT_SAY_AGAIN s apart while he stands by you, ignored. Empty list = no greeter.
T.FIRST_FIGHT_SAY = table.freeze({ "Hey, you new here?", "Go on, throw a punch!" })
T.FIRST_FIGHT_SAY_AGAIN = 12
T.FIRST_FIGHT_NEAR = 8 -- (7 Dec: was 5; so close his chat bubble sat behind the goal bar at the top of a phone)
-- GOALS (2 Dec, polish 4, minutes 3-10): after the FIRST FIGHT, one short goal at a time for this visit, always on
-- screen with its reward ("LAND 15 HITS 7/15 · $40"); done pays and the next one starts. After the last one the
-- list starts again with each `need` and `cash` doubled (then tripled ...). kind: hits (clean hits landed), kos,
-- slams (slams landed), finish (finishers), streak (KOs in a row this life). Not saved: every visit starts at 1.
-- (7 Dec, economy #4) the first goal needs FIRST_GOAL_HITS hits (was 15: done sooner). nil = 15
T.FIRST_GOAL_HITS = 10 :: number?
T.GOALS = table.freeze({
	{ kind = "hits", need = T.FIRST_GOAL_HITS or 15, cash = 40, text = "LAND %d HITS" },
	{ kind = "kos", need = 2, cash = 60, text = "KO %d FIGHTERS" },
	{ kind = "slams", need = 1, cash = 60, text = "LAND %d SLAM" },
	{ kind = "finish", need = 1, cash = 80, text = "FINISH %d FIGHTER" },
	{ kind = "kos", need = 4, cash = 120, text = "KO %d FIGHTERS" }, -- (3 Dec: 5 -> 4, a goal about every 90 s)
	{ kind = "streak", need = 3, cash = 150, text = "GET A %d KO STREAK" },
})
-- NEXT STEP (3 Dec, GROWTH_PLAN #3: minutes 2-10; ArenaGoals + the card in ArenaMenus.offer): the first gloves are
-- offered right after the first KO, again when a goal pays for a new pair (at most OFFER_GLOVES_MAX a visit), and
-- THE PIT after the visit's PIT_OFFER_KOS-th KO (only to someone who never fought there). The card goes after
-- OFFER_TIME s. false = no cards.
T.NEXT_STEP = true
-- (7 Dec, owner) the cards themselves (new gloves, STARTER PACK, THE PIT, COME BACK TOMORROW) are off
T.OFFER_CARDS = false
-- (7 Dec, owner approved after "nobody opens the shop") the one card that still comes: right after the FIRST KO, once
-- per player ever, "NEW GLOVES UNLOCKED" with OPEN SHOP (it opens the SHOP on GLOVES, buys nothing). false = none.
T.FIRST_KO_SHOP_CARD = false -- (8 Dec, owner: "remove the bubblegum notice": this card named the Bubblegum gloves)
-- (8 Dec, owner: "remove the bubblegum and starter pack notices") SHOP_CARDS_OFF: the client never shows a STARTER
-- PACK, NEW GLOVES or OPEN SHOP card, whatever the server sends (ArenaClient h.Offer). false = they can show again.
T.SHOP_CARDS_OFF = true
-- (7 Dec, owner) the STARTER PACK, NEW GLOVES and OPEN SHOP cards wait until you have been out of a fight (no swing,
-- no hit on you, on your feet) for OFFER_CALM s (ArenaClient). 0 = at once, as before.
T.OFFER_CALM = 3
-- SIGNS, NOT WORDS (7 Dec, owner: "everything must be understood without text"; Client/Arena/ArenaSigns): pictures,
-- numbers and movement instead of every word that comes up on the fight screen. false = the words again.
T.NO_TEXT = true
-- THE MENUS AND THE NEWS LIKE SQUARE UP (7 Dec, owner: "all menus much nicer, like SQUARE UP 1:1" and "notices like TOOK
-- THE BELT visible, exactly like SQUARE UP"). MENU2 = the stone window (Client/Arena/ArenaMenuKit + ArenaMenuPages), with
-- words in it as theirs has; replaces the gold-banner window and the picture menus. FEED = the news at the top right in
-- words (Client/Arena/ArenaFeed); replaces the notice boxes. The fight screen itself stays without text (NO_TEXT).
T.MENU2 = true
T.FEED = true
-- THE GAME'S NAME (7 Dec, owner: "THROW DOWN is the new name"), where players see it. The saved data keeps its old
-- names (RagdollFights_v1 ...): a new store name would wipe every player.
T.GAME_NAME = "THROW DOWN"
-- FLAT CLOTHES ON THE BOTS (7 Dec, owner approved, for phone fps): no layered 3D jackets and trousers (each is a mesh
-- bent round the body every frame); a classic shirt and pants instead. Hats, hair, chains and shades stay. A bot
-- without its own shirt takes one of these pairs (they are the other bots' own). false = the 3D clothes again.
T.BOT_FLAT = true
T.BOT_FLAT_SETS = table.freeze({
	{ 398633584, 398633812 }, { 398634295, 398634487 }, { 382538059, 382537806 }, { 4047884046, 398635338 },
	{ 144076358, 382538503 }, { 144076436, 144076760 }, { 607785314, 382537569 },
})
T.OFFER_GLOVES_MAX = 1 -- (3 Dec, owner: the gloves card came again and again) was 3
-- the same card (the STARTER PACK, THE PIT, one pair of gloves) again only after OFFER_AGAIN s, across visits
T.OFFER_AGAIN = 3 * 86400
T.PIT_OFFER_KOS = 3
T.OFFER_TIME = 12
-- COME BACK TOMORROW (3 Dec, GROWTH_PLAN #4): after the visit's TOMORROW_AFTER_GOALS-th goal the card claims today's
-- login reward and shows tomorrow's (the button asks for notifications where Roblox allows it). ArenaNotify sends
-- one ping NOTIFY_AFTER s after the visit (never before the next UTC day) with the Creator Hub string
-- NOTIFY_MESSAGE_ID ("Your DAY {day} reward (${cash}) is ready! Keep your streak going."); "" = no pings.
T.TOMORROW_AFTER_GOALS = 2
-- STARTER PACK CARD (3 Dec, GROWTH_PLAN #5): once a visit, if not bought: STARTER_OFFER_DELAY s after the visit's
-- first loss, or after its STARTER_OFFER_KOS-th KO, whichever comes first (ArenaGoals). false = never.
T.STARTER_OFFER = true
T.STARTER_OFFER_KOS = 2
T.STARTER_OFFER_DELAY = 8
T.NOTIFY_MESSAGE_ID = ""
T.NOTIFY_AFTER = 20 * 3600
-- WHAT NOW? (7 Dec, 591 visits 4-7 Dec: 73 % of new players get a KO, at 42 s, but only 32 % are there after 3 min): after
-- the first KO a gold arrow hangs over the next easy fighter until you have NEXT_FOE_KOS KOs, and a hand taps BAG while
-- you can afford your first gloves (ArenaGuide, ArenaHud). 0 = neither.
T.NEXT_FOE_KOS = 5
-- (7 Dec, owner: "remove the arrow over the ragdolls") false = no gold arrow over the next fighter (the BAG hand stays)
T.NEXT_FOE_ARROW = false
T.GUIDE_BOT_MAX = 3 -- the marker picks bots up to this level
T.ROOKIE_TIME = 3600 -- (2 Dec, owner) a cap only: the shield really ends on the rookie's first hit on a real player
T.ROOKIE_MAX_LEVEL = 2
T.LEAVE_CREDIT = 5 -- s: a leaver's last hitter within this gets the KO (cash x0.5, no streak)

function T.level(xp: number): number
	return math.floor(math.sqrt(math.max(0, xp) / 25)) + 1
end

-- (7 Dec, economy #2) a level-up pays LEVEL_CASH x the new level, a rank level (RANKS min: 3, 6, 10, 15, 20) pays
-- RANK_CASH_MULT x that, with a gold flash in the middle of the screen. nil = the old way (only a toast, no cash)
T.LEVEL_CASH = 20 :: number?
T.RANK_CASH_MULT = 5

T.RANKS = table.freeze({
	{ min = 20, name = "LEGEND" },
	{ min = 15, name = "HEAVY" },
	{ min = 10, name = "BONEBREAKER" },
	{ min = 6, name = "BRAWLER" },
	{ min = 3, name = "SCRAPPER" },
	{ min = 1, name = "ROOKIE" },
})
function T.rank(level: number): string
	for _, r in T.RANKS do
		if level >= r.min then
			return r.name
		end
	end
	return "ROOKIE"
end

-- Bots (spec 5.2). top/legs/skin = body colours; hat = a cap colour or nil (the old block look, used only if `look`
-- is missing). `look` (owner 1 Dec late: "bots must look like real Roblox players"): a HumanoidDescription from
-- Roblox's own free catalog items (ids checked on the catalog API 1 Dec: hats/hair = AssetType 8, face 18, shirt 11,
-- pants 12, glasses 42, necklace 43): `hats` and `glasses` may list several ids. `faceTex` is the face's image (from
-- assetdelivery): the default head is a dynamic head that ignores classic faces, so the face goes on as a decal.
T.BOTS = table.freeze({
	{ name = "RICO", tag = "rico_2k9", level = 1, skin = "C68E68", top = "E23B3B", legs = "2B2F3A", hat = "F2EEE3",
		look = { hats = "1772336109", face = 209995366, faceTex = 209713384, shirt = 398633584, pants = 398633812,
			wear = { { 12805077075, "Hat" }, { 95506310961281, "Jacket" }, { 14690563564, "Pants" }, { 12555145356, "Neck" } } },
		body = { h = 0.95, w = 0.92, d = 0.92, head = 1, type = 0, prop = 0 }, pkg = "boy",
		patrol = { { -40, -45 }, { 40, -45 }, { 44, 20 }, { -44, 20 } } },
	{ name = "JUNE", tag = "juneeyy", level = 2, skin = "8D5A3B", top = "4FE3FF", legs = "1E2430", hat = nil,
		look = { hats = "139589487", face = 7074764, faceTex = 7074749, shirt = 398634295, pants = 398634487, neck = "376527115",
			wear = { { 16827436709, "Hair" }, { 139508069797711, "Jacket" }, { 134045459865163, "Pants" }, { 136457733167605, "Face" } } },
		body = { h = 0.93, w = 0.9, d = 0.92, head = 1, type = 0, prop = 0 }, pkg = "woman",
		patrol = { { 63, -60 }, { 63, 0 }, { 63, 52 }, { 60, 170 } } },
	{ name = "BIG MO", tag = "bigmoo", level = 4, skin = "5C3A24", top = "3A7D44", legs = "3B3B3B", hat = "14161C", scale = 1.15,
		look = { hats = "607702162", face = 20418658, faceTex = 20418518, shirt = 382538059, pants = 382537806, glasses = "376526673",
			wear = { { 12894428975, "Hat" }, { 12444036554, "Sweater" }, { 132593147932829, "Pants" }, { 100390764800210, "Neck" } } },
		body = { h = 1.02, w = 1.15, d = 1.1, head = 1, type = 0, prop = 0 }, pkg = "man",
		patrol = { { -63, -60 }, { -63, 0 }, { -63, 50 }, { -60, 170 } } },
	{ name = "PATCH", tag = "patchyx", level = 6, skin = "E8B892", top = "8A4FFF", legs = "222222", hat = "FFC83D",
		look = { hats = "262391075", face = 15432080, faceTex = 15431991, shirt = 4047884046, pants = 398635338,
			wear = { { 136263149107612, "Hair" }, { 12444042879, "Sweater" }, { 86484672342979, "Pants" }, { 124442197389942, "Neck" } } },
		body = { h = 0.97, w = 0.95, d = 0.95, head = 1, type = 0, prop = 0 }, pkg = "girl",
		patrol = { { -54, -63 }, { -20, -63 }, { 20, -63 }, { 54, -63 } } },
	{ name = "DEX", tag = "dexx", level = 9, skin = "B97A57", top = "FF8A1F", legs = "1A1A1A", hat = nil,
		look = { hats = "319642066", face = 398675764, faceTex = 398670843, shirt = 144076358, pants = 382538503, glasses = "376527500",
			wear = { { 90001040249317, "Hat" }, { 73065424020937, "Shirt" }, { 12486798570, "Pants" } } },
		body = { h = 1.05, w = 1, d = 1, head = 1, type = 0, prop = 0 }, pkg = "manHead",
		patrol = { { -62, 92 }, { -24, 86 }, { 28, 98 }, { 62, 90 } } },
	{ name = "THE DOC", tag = "doc_ontop", level = 15, skin = "F0C8A0", top = "F2EEE3", legs = "14161C", hat = "4FE3FF", scale = 1.1,
		look = { hats = "3409612660", face = 7699174, faceTex = 7699086, shirt = 144076436, pants = 144076760, glasses = "376526673",
			wear = { { 16094950806, "Jacket" }, { 90879440784337, "Pants" }, { 136457733167605, "Face" }, { 16629996884, "Neck" } } },
		body = { h = 1.04, w = 1.08, d = 1.05, head = 1, type = 0, prop = 0 }, pkg = "man",
		-- (owner 2 Dec) THE DOC holds the GOLDEN BELT and patrols the basketball court where players spawn; he never
		-- leaves it to fight (zone = x0, z0, x1, z1), never leaves it
		patrol = { { -18, 160 }, { 18, 168 }, { 18, 214 }, { -18, 220 }, { 0, 190 } }, zone = { -28, 148, 28, 232 } },
	-- (2 Dec, owner: "wherever you run there is one to smash") the street crowd: more bots spread over every road
	{ name = "S1", tag = "kaii.x", level = 3, skin = "8D5A3B", top = "222222", legs = "222222", pkg = "man",
		look = { faceTex = 0, wear = { { 16150927739, "Hat" }, { 139508069797711, "Jacket" }, { 132593147932829, "Pants" }, { 16629996884, "Neck" } } },
		body = { h = 1, w = 1, d = 1, head = 1, type = 0, prop = 0 },
		patrol = { { -50, 118 }, { -15, 118 }, { 20, 118 }, { 50, 118 } } }, -- (2 Dec: the road by the spawn)
	{ name = "S2", tag = "ItsTayy", level = 4, skin = "C68E68", top = "222222", legs = "222222", pkg = "woman",
		look = { faceTex = 0, wear = { { 136263149107612, "Hair" }, { 12444036554, "Sweater" }, { 86484672342979, "Pants" }, { 136457733167605, "Face" } } },
		body = { h = 0.95, w = 0.9, d = 0.92, head = 1, type = 0, prop = 0 },
		patrol = { { 62, -40 }, { 63, 30 }, { 62, 118 } } },
	{ name = "S3", tag = "zay_opp", level = 5, skin = "5C3A24", top = "222222", legs = "222222", pkg = "man",
		look = { faceTex = 0, wear = { { 12805077075, "Hat" }, { 12444042879, "Sweater" }, { 12486798570, "Pants" }, { 12555145356, "Neck" } } },
		body = { h = 1.03, w = 1.05, d = 1, head = 1, type = 0, prop = 0 },
		patrol = { { -10, 138 }, { 10, 138 }, { 0, 126 }, { -22, 132 }, { 22, 132 } } }, -- (2 Dec: at the spawn gate)
	{ name = "S4", tag = "nxvaa", level = 2, skin = "E8B892", top = "222222", legs = "222222", pkg = "woman",
		look = { faceTex = 0, wear = { { 16827436709, "Hair" }, { 16094950806, "Jacket" }, { 134045459865163, "Pants" }, { 124442197389942, "Neck" } } },
		body = { h = 0.93, w = 0.9, d = 0.9, head = 1, type = 0, prop = 0 },
		-- (2 Dec, owner: more life on the basketball court and in the middle, not only along the sides)
		patrol = { { -16, 158 }, { 16, 166 }, { 0, 190 }, { 16, 214 }, { -16, 222 } } },
	{ name = "S5", tag = "bloxkid23", level = 1, skin = "B97A57", top = "222222", legs = "222222", pkg = "man",
		look = { faceTex = 0, wear = { { 90001040249317, "Hat" }, { 95506310961281, "Jacket" }, { 14690563564, "Pants" } } },
		body = { h = 0.95, w = 0.95, d = 0.95, head = 1, type = 0, prop = 0 },
		patrol = { { -40, -45 }, { 40, -45 }, { 44, 20 }, { -44, 20 } } },
	{ name = "S6", tag = "dreww", level = 7, skin = "F0C8A0", top = "222222", legs = "222222", pkg = "man",
		look = { faceTex = 0, wear = { { 136263149107612, "Hair" }, { 73065424020937, "Shirt" }, { 90879440784337, "Pants" }, { 100390764800210, "Neck" } } },
		body = { h = 1.04, w = 1, d = 1, head = 1, type = 0, prop = 0 },
		patrol = { { -42, 150 }, { -42, 222 }, { 42, 222 }, { 42, 150 } } }, -- (2 Dec: round the spawn court)
	{ name = "S7", tag = "lilsosa", level = 3, skin = "8D5A3B", top = "222222", legs = "222222", pkg = "man",
		look = { faceTex = 0, wear = { { 12894428975, "Hat" }, { 138103576309875, "Jacket" }, { 6984740059, "Pants" }, { 136457733167605, "Face" } } },
		body = { h = 1, w = 1.05, d = 1.02, head = 1, type = 0, prop = 0 },
		patrol = { { -40, 70 }, { 0, 70 }, { 40, 70 }, { 0, 116 } } }, -- (2 Dec: the road between the plaza and the spawn)
	{ name = "S8", tag = "mikeyy2x", level = 2, skin = "C68E68", top = "222222", legs = "222222", pkg = "man",
		look = { faceTex = 0, wear = { { 16827436709, "Hair" }, { 12444036554, "Sweater" }, { 134045459865163, "Pants" }, { 12555145356, "Neck" } } },
		body = { h = 0.97, w = 0.95, d = 0.95, head = 1, type = 0, prop = 0 },
		patrol = { { -30, -30 }, { 30, -30 }, { 0, 8 }, { 30, 30 }, { -30, 30 } } },
	-- (2 Dec, owner) the crowd in the middle: two more on the basketball court, two more on the plaza
	{ name = "S9", tag = "jxyden", level = 2, skin = "5C3A24", top = "222222", legs = "222222", pkg = "man",
		look = { faceTex = 0, wear = { { 12894428975, "Hat" }, { 95506310961281, "Jacket" }, { 132593147932829, "Pants" }, { 12555145356, "Neck" } } },
		body = { h = 0.98, w = 0.97, d = 0.97, head = 1, type = 0, prop = 0 },
		patrol = { { 14, 156 }, { -14, 172 }, { 6, 196 }, { -14, 210 }, { 14, 224 } } },
	{ name = "S10", tag = "tre.v", level = 3, skin = "C68E68", top = "222222", legs = "222222", pkg = "man",
		look = { faceTex = 0, wear = { { 136263149107612, "Hair" }, { 16094950806, "Jacket" }, { 12486798570, "Pants" }, { 136457733167605, "Face" } } },
		body = { h = 1.02, w = 1, d = 1, head = 1, type = 0, prop = 0 },
		patrol = { { -22, 180 }, { 22, 184 }, { 0, 168 }, { 0, 212 } } },
	{ name = "S11", tag = "zaybanz", level = 4, skin = "8D5A3B", top = "222222", legs = "222222", pkg = "man",
		look = { faceTex = 0, wear = { { 90001040249317, "Hat" }, { 12444036554, "Sweater" }, { 86484672342979, "Pants" }, { 16629996884, "Neck" } } },
		body = { h = 1, w = 1.04, d = 1, head = 1, type = 0, prop = 0 },
		patrol = { { 0, -36 }, { 36, 0 }, { 0, 36 }, { -36, 0 }, { 10, -8 } } },
	{ name = "S12", tag = "lexii", level = 2, skin = "E8B892", top = "222222", legs = "222222", pkg = "woman",
		look = { faceTex = 0, wear = { { 16827436709, "Hair" }, { 139508069797711, "Jacket" }, { 134045459865163, "Pants" }, { 124442197389942, "Neck" } } },
		body = { h = 0.94, w = 0.9, d = 0.9, head = 1, type = 0, prop = 0 },
		patrol = { { 20, 20 }, { -20, 20 }, { -20, -20 }, { 20, -20 }, { 0, 0 } } },
})
-- Bot personality (human-like, imperfect): each bot rolls an aggression in AGGRO (x on its attack rate), sometimes
-- hesitates before a swing (HESITATE chance, HESITATE_TIME s), aims a little off at low levels (AIM_ERR degrees at
-- L1, none at L15) and steps out after a combo (BACKOFF chance).
-- (2 Dec, owner: "too many ragdolls") these street bots are switched off: 10 stay (the first six, one on the
-- basketball court, one at the spawn gate, two on the plaza)
-- (7 Dec, owner: "fewer ragdolls") S3 (spawn gate), S4 (basketball court), S5 (RICO's street twin) and S11 (plaza)
-- off too: 6 stay (RICO, JUNE, BIG MO, PATCH, DEX, THE DOC)
T.BOTS_OFF = table.freeze({ S1 = true, S2 = true, S3 = true, S4 = true, S5 = true, S6 = true, S7 = true, S8 = true, S9 = true, S10 = true, S11 = true, S12 = true })
T.BOT_AGGRO = { 0.75, 1.3 }
-- (2 Dec, owner) `tag` = the name shown on the plate, kill feed and Humanoid: a player-style display name, so a bot
-- reads as a real player; `name` stays the internal id (RICO's FIGHT ME, THE DOC's belt)
T.BOT_HESITATE = 0.15
-- (2 Dec, owner: "you must not be able to tell a bot from a real player") `pkg` = a real Roblox body package (the free
-- Man / Woman / ROBLOX Boy / ROBLOX Girl bundles, ids read with AssetService:GetBundleDetailsAsync on 2 Dec): torso,
-- arms, legs, and for some the bundle's own head with its face; no more default block body with box hands.
T.BODY_PKG = table.freeze({
	-- (2 Dec: every package has a real Roblox head with its own face (the bundles' Man / Woman face heads); the old
	-- default head with a face decal stuck on did not read as a real player)
	man = { torso = 86500008, la = 86500054, ra = 86500036, ll = 86500064, rl = 86500078, head = 10725826963, hair = "62234425" },
	manHead = { torso = 86500008, la = 86500054, ra = 86500036, ll = 86500064, rl = 86500078, head = 10725826963, hair = "62234425" },
	woman = { torso = 86499666, la = 86499716, ra = 86499698, ll = 86499753, rl = 86499793, head = 10725626210, hair = "62724852" },
	boy = { torso = 376532000, la = 376530220, ra = 376531012, ll = 376531300, rl = 376531703, head = 10725826963, hair = "62234425" },
	girl = { torso = 376547767, la = 376547633, ra = 376547341, ll = 376546668, rl = 376547092, head = 10725626210, hair = "62724852" },
})
-- (2 Dec) bodies: each bot's `body` sets the HumanoidDescription's height, width, depth, head, body-type and proportion
-- scales (Roblox's own avatar scales), so the crew no longer shares one build; `patrol` = its own route across the
-- city (x, z on sidewalks and the plaza; CITY V2), visited in a random order with pauses, so they spread out.
T.BACKUP_CASH = 500 -- (2 Dec) GET BACKUP: cash to the inviter per friend who joins from the invite
-- PvP FIRST (2 Dec): once a real player's move reaches another real player, every bot leaves both alone while they
-- fight (until BOT_PVP_HOLD s after their last exchange) and for BOT_PVP_COOLDOWN s more
T.BOT_PVP_HOLD = 6
T.BOT_PVP_COOLDOWN = 2
T.BOT_HESITATE_TIME = { 0.25, 0.8 }
T.BOT_AIM_ERR = 18
T.BOT_BACKOFF = 0.3
-- FACE OFF (3 Dec, owner): against a player a bot holds a spot in front of them instead of circling (ArenaBots):
-- BOT_FACE_DIST { strike, wait } studs out along the player's look, BOT_FACE_SWAY studs of side sway, and it stands
-- still within BOT_FACE_SLACK of the spot. false = the old 5-7 stud circling.
T.BOT_FACE_OFF = true
T.BOT_FACE_DIST = { 4, 5 }
T.BOT_FACE_SWAY = 0.6
T.BOT_FACE_SLACK = 1.2
T.BOT_TICK = 0.1
-- LAG-FREE AT 20 PLAYERS (3 Dec, owner: server size 20, "everyone must run completely lag-free"):
-- NET_RANGE: the fight effects (swings, hits, dodges, stomps, pops...) go only to players whose body is within
-- NET_RANGE studs of them, plus the two in it (ArenaMain's broadcast); KO, SLAMMED, toasts stay server-wide.
-- 20 players fighting meant every hit went to all 20 screens. false = to everyone (the old way).
T.NET_RANGE = 200
-- ArenaAnim: fight poses for bodies within ANIM_RANGE studs of the camera (ANIM_RANGE_TOUCH on phones and
-- tablets), and none for bodies behind the camera (ANIM_CULL_BEHIND). Further away Roblox's own walk shows.
T.ANIM_RANGE = 160
T.ANIM_RANGE_TOUCH = 110
T.ANIM_CULL_BEHIND = true
T.BOT_ENGAGE = 25
T.BOT_CIRCLE = { 5, 7 }
T.BOT_RETREAT_HP = 15 -- (2 Dec, owner: bots easier to kill) was 25: a hurt bot runs off later
-- (2 Dec, owner: "much easier to kill without looking bad") a street bot takes this x damage from real players; its
-- fighting is unchanged (ArenaCombat botTake)
T.BOT_TAKE = 1.6
-- (2 Dec, owner: "it must be harder to get knocked out") a player takes this x every hit (from bots and players)
T.PLAYER_TAKE = 0.75
T.FILL_RADIUS = 60
T.FILL_AFTER = 8
T.FILL_MIN = 3
T.ROOKIE_BOT_MAX = 2
function T.botReaction(level: number): number
	return 0.45 - (math.clamp(level, 1, 15) - 1) / 14 * 0.30
end
function T.botBlock(level: number): number
	-- (2 Dec, owner: bots easier to kill) was 0.10..0.60
	return 0.08 + (math.clamp(level, 1, 15) - 1) / 14 * 0.32
end
function T.botMoves(level: number): { string }
	if level >= 9 then
		return { "Punch", "Punch", "Kick", "Elbow", "Slam", "Heavy", "Grab" }
	elseif level >= 6 then
		return { "Punch", "Punch", "Kick", "Heavy", "Elbow" }
	elseif level >= 4 then
		return { "Punch", "Punch", "Kick" }
	end
	return { "Punch" }
end
T.BOT_COMBO_L1 = 2 -- L1-3 only jab-jab

-- Lesson (spec 5.1)
-- (COACH BONES is our BIG TANK: the same player look as the bots)
T.COACH = table.freeze({ name = "COACH BONES", level = 60, skin = "D9B38C", top = "6E6E78", legs = "2B2F3A", hat = nil, scale = 1.25,
	look = { hats = "236398436", face = 8329679, faceTex = 8329438, shirt = 607785314, pants = 382537569,
		wear = { { 138103576309875, "Jacket" }, { 6984740059, "Pants" }, { 16150927739, "Hat" } } } })
-- (2 Dec, owner: "stylish, hood") `wear` = the bot's whole outfit as catalog items { id, AccessoryType }: 3D layered
-- clothes (Jacket/Sweater/Shirt/Pants) over the classic shirt/pants, plus hat/hair/neck/face; it replaces hats/glasses/neck.
-- `allow` is the one intent the step accepts (client and server; BlockOff is always fine), `btn` the phone button
-- that stays on screen, `dist` how far in front of the student COACH BONES stands for it (root to root).
-- (owner 1 Dec late: the fists are up from the start (no FISTS step), one punch and one block are enough, and the
-- DODGE step passes on any duck while COACH BONES winds up or kicks, not only on a frame-perfect one)
-- (3 Dec, GROWTH_PLAN #2: the lesson lost 17 % before it ended) three steps: PUNCH, BLOCK, FINISH. DODGE and KICK
-- are taught in the FIRST FIGHT with the greeter instead (T.FIRST_FIGHT_TIPS: a word over him and the button flashing)
-- (7 Dec, owner: "instead of punching at the end of the tutorial, you slam him, so you know how") T.LESSON_SLAM_END
-- true REPLACES the FINISH step (he drops OUT, you punch him on the ground) with SLAM: he stands in front of you on
-- 1 HP and your SLAM (Q / Y / the SLAM button) lifts him and drives him down for the KO
T.LESSON_SLAM_END = true
T.LESSON_STEPS = table.freeze({
	{ id = "Punch", word = "PUNCH", allow = "Punch", btn = "PUNCH", dist = 4.6, pc = "[ LMB ]", pad = "[ R2 ]", phone = "TAP PUNCH", need = 1 },
	{ id = "Block", word = "BLOCK", allow = "BlockOn", btn = "BLOCK", dist = 4.6, pc = "[ HOLD RMB ]", pad = "[ HOLD L2 ]", phone = "HOLD BLOCK", need = 1 },
	if T.LESSON_SLAM_END
		then { id = "Slam", word = "SLAM", allow = "Slam", btn = "SLAM", dist = 3.5, pc = "[ Q ]", pad = "[ Y ]", phone = "TAP SLAM" }
		else { id = "Finish", word = "FINISH", allow = "Punch", btn = "PUNCH", dist = 3.5, pc = "[ LMB ON TARGET ]", pad = "[ R2 ON TARGET ]", phone = "TAP PUNCH ON TARGET" },
})
-- FIRST FIGHT TIPS (3 Dec): s after the fight with the FIRST FIGHT bot starts, one word over it and the button (phone)
-- flashing gold, once each. Gone with the first KO.
T.FIRST_FIGHT_TIPS = table.freeze({
	{ at = 5, kind = "KICK", word = "KICK!", pc = "[ E ]", pad = "[ B ]" },
	{ at = 11, kind = "DODGE", word = "DUCK!", pc = "[ SPACE ]", pad = "[ A ]" },
})
-- FINISH: when the OUT coach is out of stomp reach, walking is allowed and this shows first
T.LESSON_MOVE = table.freeze({ word = "WALK TO HIM", pc = "[ W A S D ]", pad = "[ LEFT STICK ]", phone = "USE THE JOYSTICK" })
T.LESSON_STEP_SKIP = 25 -- s (GUIDE_FAST): only repeats the instruction as a hint; a step is done only by doing it
-- (7 Dec, owner: "you look at him by yourself in the tutorial and cannot look away") the view turns to COACH BONES and
-- stays on him through the whole lesson. false = only the first half second.
T.LESSON_LOOK_LOCK = true
T.LESSON_FOV = 80 -- the lesson's first-person field of view (so the fists show)
T.LESSON_CAMERA_OFFSET = Vector3.new(0, 0.15, 0.6) -- the lesson's eye sits a little back, so the fists look smaller (Phase 1)
T.FIGHT_ME_TIME = 20 -- s RICO walks up to a new player (relaxed, never hitting first)
T.LESSON_SKIP_AFTER = 1 -- the SKIP button shows after this step (3 Dec: 1, the lesson is 3 steps)
T.LESSON_DUCK_SLACK = 0.6 -- s after the kick's strike a duck still counts in the DODGE step
-- (7 Dec, owner: "he hits at once when you press, so you do not have to do it several times") in BLOCK and DODGE the
-- coach waits for your press and answers it at once; one tap is enough. false = he swings on his own, with a wind-up.
T.LESSON_ANSWER = true
T.LESSON_WINDUP_PUNCH = 0.6
T.LESSON_WINDUP_KICK = 0.8
T.LESSON_OUT = 8
T.LESSON_FIRST_PERSON = true -- the whole lesson in locked first person, own forearms and fists showing (patch 1)
-- (7 Dec, owner: "nobody opens the shop", 4 of 241 visits) false = after the lesson the camera stays behind you (third
-- person, you see your own fighter and gloves); first person only when the player picks it (V / R3 / the VIEW button).
-- REPLACES the FIRST FIGHT's forced first person and the first fists-up's auto first person (ArenaHud). true = old way.
T.FIRST_PERSON_AUTO = false
-- (7 Dec, owner: "no first person the first time you fight; the eye vibrates until you press it the first time")
-- the VIEW button (the eye) blinks gold and buzzes from the first FISTS UP of a visit until it is pressed; the view
-- never goes to first person by itself. VIEW_HINT_BLINK = 0: until pressed (replaces 8 s of blinking, after which the
-- first calm fists-up also switched to first person). The eye only shows with the fists up (ArenaHud).
T.VIEW_HINT_BLINK = 0
-- FIRST_PERSON_REMEMBER: raising the fists never brings first person back by itself; true = the fists remember
-- first person (the old way).
T.FIRST_PERSON_REMEMBER = false

-- Badges (owner's ids, checked by name with BadgeService on 1 Dec; 0 = not awarded yet)
T.BADGES = table.freeze({
	SCHOOLED = 3538261895714115,
	OUT_COLD = 3346146436067116, -- (7 Dec, owner)
	NO_GETTING_UP = 1892245901473956,
	ON_FIRE = 4431527816956136,
	BELT_HOLDER = 3630238195801798,
})
T.GROUP_ID = 154569897 -- (2 Dec, owner) the community; joining it gives the Candy gloves + $500 once (0 hides the card)

-- Sounds (art/arena/assets.md; 0 = silent)
T.SOUNDS = table.freeze({
	-- (owner 2 Dec night: "hits sound like shots"; community uploads OK if better) real fist-into-body thuds from the
	-- Creator Store, picked 2 Dec 2026: Hollywoodedge Punch_Body_Hit_2_Thud 136898766169823, "victim impact punch hit"
	-- 96359585058783, "Punch Hit 2" 75771399170221, "doc_CC_Punch_Torso_Soft1_2" 100836459621915; heavy: "heavy Punch"
	-- 127429272097426, "sfx_hit_body_lrg04" 119562056043000. (old: 110024396934410, 132504023010884, 83401611475510 /
	-- 137499859855978)
	punch = { 136898766169823, 96359585058783, 75771399170221, 100836459621915 },
	heavy = { 127429272097426, 119562056043000 },
	slam = { 9119060148 },
	-- punch swings, 3 takes ("Punch Swing 2/3/4", Creator Store); old: 137081214744553
	whoosh = { 106465952871873, 93854325647161, 70999983727267 },
	crack = { 91341802902079 },
	bell = { 6810760581 },
	-- (3 Dec, owner: "remove the clapping after a KO and the screams when someone takes the belt") crowd sounds gone
	parry = { 74202692221570 },
	cash = { 6787582810 },
	click = { 113397864512278, 6042053626 },
	-- a low body layer under every clean hit ("sfx_hit_body_lrg01/02", Creator Store); HIT_BODY_LAYER = false drops it
	body = { 95388408952667, 113561307768083 },
})
-- HIT SOUND SHAPE (owner 2 Dec night): a punch must thud, not crack like a gun. Each kind listed here is played
-- through an EqualizerEffect (dB: low/mid/high) and faded out after `cut` s so no long bright tail rings on. Your own
-- hits and hits on you play 2D (crisp, close); everyone else's are 3D with a short melee roll-off (min/max studs).
T.HIT_BODY_LAYER = true
T.SOUND_SHAPE = table.freeze({
	punch = table.freeze({ low = 3, mid = 0, high = -5, cut = 0.35 }),
	heavy = table.freeze({ low = 4, mid = 0, high = -4, cut = 0.5 }),
	body = table.freeze({ low = 2, mid = 0, high = -6, cut = 0.4 }),
	slam = table.freeze({ low = 4, mid = 0, high = -6, cut = 0.7 }),
	whoosh = table.freeze({ low = 0, mid = 0, high = -4, cut = 0.35 }),
})
T.SOUND_ROLLOFF = table.freeze({ min = 8, max = 100 })
-- FIRST-PERSON STRIKE CAMERA (owner 2 Dec night, SQUARE UP-level intensity "without too much"): scales the per-move
-- view throw in ArenaViewmodel.MOVE_CAM (wind-up, lean, push forward, short zoom) and the recoil on a landed hit.
-- 0 = off; the player's own SHAKE setting scales it too.
T.FP_SWING_CAM = 1

-- Animations: Roblox's own R15 walk/idle/run (allowed in any experience) for the bots.
T.ANIM_IDLE = "rbxassetid://507766388"
T.ANIM_WALK = "rbxassetid://507777826"
T.ANIM_RUN = "rbxassetid://507767714"

-- The intents a client may send (spec 2). Anything else is dropped.
T.INTENTS = table.freeze({
	Punch = true, Kick = true, Elbow = true, Slam = true, BlockOn = true, BlockOff = true, Dodge = true,
	Fists = true, Hello = true, Perf = true, Skip = true, Run = true,
	Buy = true, Equip = true, Claim = true, Code = true, Group = true, Advent = true,
	CamStart = true, CamStop = true, CamView = true, CamZoom = true,
	Heavy = true, Grab = true, DropKick = true, Taunt = true,
	Invite = true, Answer = true, Party = true, PartyAnswer = true, PartyLeave = true, PartyKick = true,
	Charge = true, ChargeOn = true, -- (7 Dec: the held PUNCH, T.CHARGE)
	Rematch = true, RematchAnswer = true, -- (2 Dec: REMATCH from the RUN IT BACK banner)
	Mash = true, -- (2 Dec: GET UP, spammed while knocked out)
	PitQueue = true, PitLeave = true, PitVote = true, Login = true, Setting = true, Who = true, Board = true, Phone = true,
	Intro = true, -- (7 Dec: the GTA intro is flying, arg true/false; ArenaMain INTRO_SHIELD)
})

-- SLAM spectacle (V2 spec 2): the local emphasis and who sees/hears it
T.SLAM_FX_RANGE = 70 -- studs: nearer players get the shake (scaled by distance), the shockwave and the 3D sound
T.SLAM_FX_TIME = 0.55 -- s of local emphasis (hit-stop, flash, the victim's slow-motion tint)
T.SLAM_SHAKE_ATTACKER = 0.6
T.SLAM_SHAKE_VICTIM = 0.9
T.SLAM_SHAKE_NEAR = 0.45 -- at 0 studs, falling to 0 at SLAM_FX_RANGE

-- PAYBACK · RUN IT BACK (V2 spec 3)
-- (7 Dec, owner: "bigger, so you really want to do it, by the level you are"): PAYBACK_CASH + PAYBACK_PER_LEVEL x your own
-- level (at most PAYBACK_MAX_LEVEL counts): level 1 = $230, level 14 = $620 on a player; $110 and $240 on a street bot
T.PAYBACK_CASH = 200
T.PAYBACK_PER_LEVEL = 30
T.PAYBACK_MAX_LEVEL = 50
T.PAYBACK_TIME = 120 -- s the objective lasts once you are back on your feet
T.PAYBACK_WAIT = 20 -- s after the KO to wait for the victim to stand again (get-up or respawn)
-- (7 Dec, owner: "PAYBACK on the NPCs too") a street bot that knocks you out is a target like a player, for
-- PAYBACK_BOT_CASH (+ PAYBACK_BOT_PER_LEVEL x your level); the same bot pays again after PAYBACK_BOT_COOLDOWN s, so
-- letting one bot knock you out over and over is no way to earn
T.PAYBACK_BOTS = true
T.PAYBACK_BOT_CASH = 100
T.PAYBACK_BOT_PER_LEVEL = 10
T.PAYBACK_BOT_COOLDOWN = 120
function T.payback(level: number, bot: boolean): number
	local lv = math.clamp(math.floor(level), 1, T.PAYBACK_MAX_LEVEL)
	return if bot then T.PAYBACK_BOT_CASH + T.PAYBACK_BOT_PER_LEVEL * lv else T.PAYBACK_CASH + T.PAYBACK_PER_LEVEL * lv
end
-- (7 Dec, owner: "when you respawn you first see where PAYBACK is from above, then the normal GTA intro") s over the target
T.PAYBACK_AIM = 1.7
T.PAYBACK_PAIR_COOLDOWN = 300 -- s before the same victim gets an objective on the same attacker again

-- BONE CAM (ARENA_SPEC 8 + V2 spec 4): the server scores what is in the recorder's view
T.CAM_MAX = 60 -- s per recording
T.CAM_COOLDOWN = 2 -- s between posts (2 Dec, owner: short; the phone button is locked and shows the clock wipe)
T.CAM_RANGE = 60 -- studs from the recorder's head
T.CAM_FOV = table.freeze({ ["1"] = 70, ["2"] = 45, ["3"] = 30 })
-- (7 Dec, owner: "less zoom on the phone while recording, so you can see clearly") the same 1x/2x/3x on a phone, wider
T.CAM_FOV_TOUCH = table.freeze({ ["1"] = 90, ["2"] = 62, ["3"] = 42 })
T.CAM_ASPECT = 1.78 -- the view's width / height for the frustum check
T.CAM_POINTS = table.freeze({
	hit = 5, heavy = 15, parry = 20, dodge = 15, combo = 20, wall = 30, brawl = 35,
	ko = 60, slamko = 120, finish = 80, belt = 300, payback = 100,
})
T.CAM_LABELS = table.freeze({
	hit = "HIT", heavy = "HEAVY HIT", parry = "PARRY", dodge = "CLOSE DODGE", combo = "3-HIT COMBO", wall = "WALL BOUNCE",
	brawl = "BRAWL", ko = "KNOCKOUT", slamko = "SLAM KO", finish = "FINISH", belt = "BELT CHANGE", payback = "PAYBACK",
})
T.CAM_CARD = 1.5 -- a KO (with its KO card) in view
T.CAM_KO_KINDS = table.freeze({ ko = true, slamko = true })
-- fight intensity: each scored event in the last CAM_INTENSITY_WINDOW s adds STEP to the multiplier (up to 1 + MAX)
T.CAM_INTENSITY_WINDOW = 6
T.CAM_INTENSITY_STEP = 0.15
T.CAM_INTENSITY_MAX = 2 -- (the multiplier runs 1.0x to 3.0x)
T.CAM_BRAWL_FIGHTERS = 3 -- distinct fighters trading within CAM_BRAWL_RADIUS in CAM_BRAWL_WINDOW s
T.CAM_BRAWL_RADIUS = 20
T.CAM_BRAWL_WINDOW = 5
T.CAM_VIEWS_PER_CASH = 100 -- cash = views / 100, rounded up

-- SHOP (spec 12): cash looks. kind "glove" colours the hands; kind "fx" plays at the victim on your KOs.
T.SHOP = table.freeze({
	-- GLOVES (owner 2 Dec night: "make every glove much nicer, something to grind for"): real 3D boxing gloves built
	-- by Shared/Arena/GloveBuilder on both hands (seen by everyone and in your own first-person view). `color` = the
	-- padded leather, `cuff` = the wrist cuff, `trim` = the bands and the side badge (`trimMat` Neon glows), `style`
	-- "wrap" = hand tape instead of a glove, `bones` = glowing knuckle bones, `fx` = a light particle aura (sparkle,
	-- snow, fire, drip, stars, gold), `glow` = a small light. A short ladder at the bottom so the first buy comes within
	-- a few minutes, then a long climb. (Existing ids and prices kept: owners keep what they have.)
	-- (8 Dec, owner: "make it take time to get boxing gloves; first you upgrade from fist, to tape, to better tape",
	-- T.GLOVE_LADDER) a new player starts with bare FISTS; TAPE and PRO TAPE come by themselves at their `level`
	-- (put on, with the NEW GLOVES notice); the boxing gloves can be bought from T.GLOVE_LADDER.gloves.
	{ id = "Fists", kind = "glove", name = "Fists", price = 0, rarity = "common", style = "bare", color = Color3.fromHex("E8C4A0"), line = "Bare knuckles" },
	{ id = "Tape", kind = "glove", name = "Tape", price = 0, level = 2, rarity = "common", style = "wrap", color = Color3.fromHex("F2EEE3"), cuff = Color3.fromHex("E4DDCC"), trim = Color3.fromHex("C9BFA8"), material = Enum.Material.Fabric, line = "Wrapped and ready" },
	{ id = "ProTape", kind = "glove", name = "Pro Tape", price = 0, level = 4, rarity = "common", style = "wrap", color = Color3.fromHex("2A2C33"), cuff = Color3.fromHex("D92B2B"), trim = Color3.fromHex("D92B2B"), material = Enum.Material.Fabric, line = "Tight black wraps" },
	{ id = "Street", kind = "glove", name = "Street", price = 100, rarity = "common", color = Color3.fromHex("2A2C33"), cuff = Color3.fromHex("F2EEE3"), trim = Color3.fromHex("F2EEE3"), material = Enum.Material.SmoothPlastic, line = "Black leather, white cuff" },
	-- (3 Dec, GROWTH_PLAN #3) a second pair within reach after a few goals: the jump from 100 to 500 was too far
	{ id = "Bubblegum", kind = "glove", name = "Bubblegum", price = 250, rarity = "common", color = Color3.fromHex("FF7AB8"), cuff = Color3.fromHex("FFFFFF"), trim = Color3.fromHex("FFD1E6"), material = Enum.Material.SmoothPlastic, line = "Pink, shiny, hits hard" },
	{ id = "Red", kind = "glove", name = "Red", price = 500, rarity = "rare", color = Color3.fromHex("D92B2B"), cuff = Color3.fromHex("F5F1E8"), trim = Color3.fromHex("FFC83D"), material = Enum.Material.SmoothPlastic, line = "Classic red leather" },
	{ id = "Blue", kind = "glove", name = "Blue Pro", price = 1000, rarity = "rare", color = Color3.fromHex("2456D6"), cuff = Color3.fromHex("10204F"), trim = Color3.fromHex("FFC83D"), material = Enum.Material.SmoothPlastic, line = "Pro fight night blue" },
	{ id = "Ice", kind = "glove", name = "Ice", price = 1500, rarity = "epic", color = Color3.fromHex("9FEFFF"), cuff = Color3.fromHex("E8FBFF"), trim = Color3.fromHex("4FE3FF"), trimMat = Enum.Material.Neon, material = Enum.Material.Glass, glow = true, fx = "snow", line = "Cold, clear, mean" },
	{ id = "Toxic", kind = "glove", name = "Toxic", price = 3000, rarity = "epic", color = Color3.fromHex("3B4A1E"), cuff = Color3.fromHex("1B2210"), trim = Color3.fromHex("9CFF2E"), trimMat = Enum.Material.Neon, material = Enum.Material.SmoothPlastic, glow = true, fx = "drip", line = "Glows. Drips. Do not lick" },
	{ id = "Lava", kind = "glove", name = "Lava", price = 5000, rarity = "epic", color = Color3.fromHex("2B1A16"), cuff = Color3.fromHex("1A100D"), trim = Color3.fromHex("FF6A1A"), trimMat = Enum.Material.Neon, material = Enum.Material.Basalt, glow = true, fx = "fire", line = "Fists of molten rock" },
	{ id = "Gold", kind = "glove", name = "Gold", price = 8000, rarity = "legendary", color = Color3.fromHex("FFC83D"), cuff = Color3.fromHex("2A2C33"), trim = Color3.fromHex("FFF3C4"), material = Enum.Material.Metal, fx = "gold", line = "Champion shine" },
	{ id = "XRay", kind = "glove", name = "X-Ray", price = 20000, rarity = "legendary", color = Color3.fromHex("10303A"), cuff = Color3.fromHex("0A1A20"), trim = Color3.fromHex("4FE3FF"), trimMat = Enum.Material.Neon, material = Enum.Material.Glass, glow = true, bones = true, fx = "sparkle", line = "Glowing cyan bones" },
	{ id = "Galaxy", kind = "glove", name = "Galaxy", price = 35000, rarity = "legendary", color = Color3.fromHex("2A145C"), cuff = Color3.fromHex("120A2E"), trim = Color3.fromHex("C08BFF"), trimMat = Enum.Material.Neon, material = Enum.Material.Glass, glow = true, fx = "stars", line = "A night sky in each fist" },
	{ id = "BoneKing", kind = "glove", name = "Bone King", price = 60000, rarity = "legendary", color = Color3.fromHex("F2EEE3"), cuff = Color3.fromHex("FFC83D"), trim = Color3.fromHex("FFC83D"), material = Enum.Material.Marble, trimMat = Enum.Material.Metal, bones = true, glow = true, fx = "gold", line = "Rule the street. Top glove" },
	-- (2 Dec, ROBUX SHOP) price -2 = only with its game pass (T.PASSES Diamond); never sold for cash
	{ id = "Diamond", kind = "glove", name = "Diamond", price = -2, rarity = "legendary", color = Color3.fromHex("BFF4FF"), cuff = Color3.fromHex("FFFFFF"), trim = Color3.fromHex("6FE7FF"), material = Enum.Material.Glass, fx = "sparkle", line = "Robux exclusive. Pure shine" },
	{ id = "Candy", kind = "glove", name = "Candy Cane", price = -1, rarity = "epic", color = Color3.fromHex("FF5C7A"), cuff = Color3.fromHex("FFFFFF"), trim = Color3.fromHex("FFFFFF"), material = Enum.Material.SmoothPlastic, fx = "sparkle", line = "Group reward" },
	{ id = "Stars", kind = "fx", name = "Stars", price = 0, rarity = "common", line = "Seeing stars" },
	{ id = "BoneBurst", kind = "fx", name = "Bone Burst", price = 900, rarity = "rare", line = "Bones fly out" },
	{ id = "Flatline", kind = "fx", name = "Flatline", price = 3000, rarity = "epic", line = "A heart-monitor line" },
	{ id = "Bell", kind = "fx", name = "Bell", price = 20000, rarity = "legendary", line = "DING. Ring of light" },
	-- FIGHTING STYLES (phase 8): one equipped. `mods` multiply damage per move group (punch / kick / heavy) and the
	-- stance pose; `special` is what the HEAVY (G) is called in that style. Small edges, no pay-to-win (cash only).
	{ id = "Street", kind = "style", name = "Street", price = 0, rarity = "common", line = "Balanced. Special: HAYMAKER", special = "HAYMAKER", mods = {} },
	{ id = "Boxer", kind = "style", name = "Boxer", price = 2500, rarity = "rare", line = "+8% punches. Special: UPPERCUT", special = "UPPERCUT", mods = { punch = 1.08, kick = 0.92 } },
	{ id = "Kicker", kind = "style", name = "Kicker", price = 2500, rarity = "rare", line = "+10% kicks. Special: SPIN KICK", special = "SPIN KICK", mods = { kick = 1.1, punch = 0.95 } },
	{ id = "Bruiser", kind = "style", name = "Bruiser", price = 6000, rarity = "epic", line = "+10% heavies, slower guard drain. Special: HEADBUTT", special = "HEADBUTT", mods = { heavy = 1.1, guard = 0.85, punch = 0.95 } },
	{ id = "Ghost", kind = "style", name = "Ghost", price = 12000, rarity = "legendary", line = "Cheaper dodges and moves. Special: PALM STRIKE", special = "PALM STRIKE", mods = { stam = 0.8, heavy = 0.95 } },
	-- PERKS (phase 8, the pass categories as cash perks): up to PERK_SLOTS on at once; each effect is small
	{ id = "PerkPower", kind = "perk", name = "Heavy Hands", price = 4000, rarity = "rare", line = "+5% punch damage", perk = { punch = 1.05 } },
	{ id = "PerkCrit", kind = "perk", name = "Lucky Shot", price = 5000, rarity = "rare", line = "6% chance of a x1.5 CRIT", perk = { crit = 0.06 } },
	{ id = "PerkKnock", kind = "perk", name = "Knockdown", price = 5000, rarity = "rare", line = "8% chance of x1.5 knockback", perk = { knock = 0.08 } },
	{ id = "PerkGuard", kind = "perk", name = "Iron Guard", price = 6000, rarity = "epic", line = "Blocks drain 25% less", perk = { guard = 0.75 } },
	{ id = "PerkSurvive", kind = "perk", name = "Last Stand", price = 9000, rarity = "epic", line = "Once per life: survive a KO on 1 HP", perk = { survive = true } },
	{ id = "PerkRecover", kind = "perk", name = "Quick Heal", price = 7000, rarity = "epic", line = "HP refill starts after 3.5 s", perk = { regenAfter = 3.5 } },
})
T.PERK_SLOTS = 2
T.SHOP_BY_ID = {} :: { [string]: any }
T.GLOVE_BY_ID = {} :: { [string]: any }
-- (7 Dec: the Street GLOVES could not be bought, "Street" is also the free STYLE and SHOP_BY_ID kept only one) the
-- menus send "<kind>_<id>" (glove_Street, style_Street); T.shopItem reads that, or a bare id as before
T.SHOP_BY_KIND = {} :: { [string]: { [string]: any } }
-- (8 Dec, owner: "make it take time to get boxing gloves") GLOVE_LADDER: `start` = the gloves a new player has,
-- `steps` = the hand wraps given (and put on) at their item's `level`, `gloves` = the level from which the boxing
-- gloves can be bought (Robux and group gloves are not held back). Replaces "Tape from the start, every glove for
-- cash at once". nil = the old way.
T.GLOVE_LADDER = table.freeze({ start = "Fists", steps = { "Tape", "ProTape" }, gloves = 6 })
-- the level a glove needs (nil = none)
function T.gloveLevel(item: any): number?
	local gl = T.GLOVE_LADDER
	if not gl or type(item) ~= "table" or item.kind ~= "glove" then
		return nil
	end
	if item.level then
		return item.level
	end
	if item.style == "bare" or item.style == "wrap" or (item.price or 0) < 0 then
		return nil
	end
	return gl.gloves
end
function T.shopKey(item: any): string
	return item.kind .. "_" .. item.id
end
function T.shopItem(key: any): any
	if type(key) ~= "string" then
		return nil
	end
	local kind, id = string.match(key, "^(%l+)_(.+)$")
	local byKind = kind and T.SHOP_BY_KIND[kind]
	if byKind and byKind[id] then
		return byKind[id]
	end
	return T.SHOP_BY_ID[key]
end
-- (7 Dec, economy #3) PRICE_LADDER2: a smoother glove ladder, each step about 1.6-1.8x the last (was 1000, 3000,
-- 5000, 8000, 20000, 35000, 60000 from Blue up: the jump after Ice took an hour). Owned gloves stay owned. nil = old
T.PRICE_LADDER2 = table.freeze({
	Street = 100, Bubblegum = 250, Red = 500, Blue = 900, Ice = 1500, Toxic = 2500, Lava = 4000, Gold = 6500,
	XRay = 11000, Galaxy = 20000, BoneKing = 40000,
}) :: { [string]: number }?
for _, item in T.SHOP do
	if T.PRICE_LADDER2 and item.kind == "glove" and (T.PRICE_LADDER2 :: any)[item.id] then
		item.price = (T.PRICE_LADDER2 :: any)[item.id]
	end
	T.SHOP_BY_KIND[item.kind] = T.SHOP_BY_KIND[item.kind] or {}
	T.SHOP_BY_KIND[item.kind][item.id] = item
	T.SHOP_BY_ID[item.id] = item
	if item.kind == "glove" then
		T.GLOVE_BY_ID[item.id] = item
	end
end
T.RARITY = table.freeze({ common = Color3.fromRGB(150, 155, 165), rare = Color3.fromRGB(70, 140, 255), epic = Color3.fromRGB(170, 90, 255), legendary = Color3.fromHex("FFC83D") })
T.VIP_PASS = 2075632736 -- the existing VIP game pass (Shared/Shop)
-- THE ROBUX SHOP (2 Dec, owner: "add the best products, judge what sells best and at what price"). Each `id` is 0
-- until the owner makes it on the Creator Hub and sends the id: a card with id 0 shows SOON and cannot be bought.
-- CASH PACKS (developer products, any number of times; the cash is never multiplied by VIP or 2x CASH)
T.CASH_PACKS = table.freeze({
	{ key = "Cash1", id = 3738717037, robux = 39, cash = 1500, tag = nil },
	{ key = "Cash2", id = 3738717491, robux = 99, cash = 5000, tag = "POPULAR" },
	{ key = "Cash3", id = 3738717593, robux = 249, cash = 15000, tag = "BEST VALUE" },
	{ key = "Cash4", id = 3738717661, robux = 599, cash = 40000, tag = "+33% CASH" },
})
-- STARTER PACK (a developer product, offered once: the card goes once it is bought): cash, the Boxer style and the
-- Red gloves, about 4x the value of the 39 pack
T.STARTER = table.freeze({ key = "Starter", id = 3738716895, robux = 49, cash = 1500, style = "Boxer", glove = "Red" })
-- GAME PASSES (VIP is the existing T.VIP_PASS)
T.PASSES = table.freeze({
	{ key = "DoubleCash", id = 2104817810, robux = 199, name = "2x CASH", line = "Double cash from every fight, for good (x3 with VIP)", icon = "\u{1F4B0}" },
	{ key = "Diamond", id = 2108938458, robux = 149, name = "DIAMOND GLOVES", line = "Robux-only gloves that sparkle", icon = "\u{1F48E}", glove = "Diamond" },
	{ key = "ExtraTrait", id = 2107205734, robux = 99, name = "+1 TRAIT SLOT", line = "3 traits on at once instead of 2", icon = "\u{2728}" },
})
T.DOUBLE_CASH = 2
-- ONE LIFE ITEMS (2 Dec, owner's reference shop: "we grow on people using Robux"): developer products that last until
-- your next death (a KO you wake from keeps them). STREET ONLY: THE PIT ignores them (ranked stays fair). `punch` x
-- the punch damage, `reach` studs more for every strike.
T.ONE_LIFE = table.freeze({
	{ key = "Knuckles", id = 3738717745, robux = 149, name = "BRASS KNUCKLES", line = "+60% punch. Street only.", icon = "\u{1F94A}", punch = 1.6, reach = 0 },
	{ key = "Bat", id = 3738717807, robux = 75, name = "THE BAT", line = "+1.5 reach, +25% punch.", icon = "\u{1F3CF}", punch = 1.25, reach = 1.5 },
})
T.VIP_CASH = 1.5

-- DAILY (spec 13): playtime gifts this visit (minutes), codes
T.GIFTS = table.freeze({
	-- (2 Dec night) the first gift comes sooner (was 2 and 5 min), so the first minutes pay out
	{ at = 1, cash = 50, label = "$50" },
	{ at = 3, cash = 100, label = "$100" },
	{ at = 6, cash = 150, label = "$150" },
	{ at = 10, cash = 200, item = "Red", label = "RED GLOVES" },
	{ at = 15, cash = 250, label = "$250" },
	{ at = 25, cash = 400, item = "BoneBurst", label = "BONE BURST KO FX" },
})
T.CODES = table.freeze({
	THROWDOWN = { cash = 500 }, -- (7 Dec: the new name; the old code below still works)
	RAGDOLLFIGHTS = { cash = 500 },
	BONES = { cash = 250 },
	GROUPFIGHT = { cash = 1000, group = true },
	-- (3 Dec, owner) SECRET: THE BAT for one life, free, once per account (never posted with the others)
	HOMERUN = { cash = 0, life = "Bat" },
} :: { [string]: { cash: number, group: boolean?, life: string? } })

-- THROW (the GRAB, X): a short lift and a toss forward, smaller than THE SLAM
T.THROW_HOLD = 0.35
T.THROW_FORWARD = 40
T.THROW_UP = 18
-- WALL BOUNCE: a hard hit that sends the body into a wall within this many studs
T.WALL_CHECK = 6
T.WALL_MIN_KB = 9 -- (7 Dec: 14 with the old, bigger pushes; the same strikes reach it)

-- BONE CAM (phase 6 additions)
T.CAM_QUIET = 2 -- s without dealing or taking damage before a recording can start (and only relaxed)
T.CAM_DIMINISH = 0.8 -- each repeat of the same event kind scores x0.8 of the last (floor CAM_DIMINISH_MIN)
T.CAM_DIMINISH_MIN = 0.25
T.CAM_VARIETY_STEP = 0.1 -- each different kind in the recording adds this to the intensity multiplier
T.CAM_CASH_MAX = 60 -- cash per post at most

-- PROFILE / BOARDS (phase 4)
T.BOARD_STORE = "RagdollFights_KOs_v1" -- OrderedDataStore of all-time KOs
-- (7 Dec, owner) TOP FIGHTERS ranks by LEVEL (XP in its own store) instead of the KOs above; false = by KOs again
T.BOARD_BY_LEVEL = true
T.BOARD_LEVEL_STORE = "RagdollFights_XP_v1"
-- (7 Dec, owner) the HP bar's red ends in a straight lit edge and slides down (ArenaHud cleanFill); false = old sizing
T.HP_BAR_CLEAN = true
-- (7 Dec, owner) a left / right click with the fists down shakes the FISTS button instead of raising the fists
-- (replaces the click's auto FISTS UP; keys, pad and phone buttons still raise them). false = the old way
T.CLICK_NO_FISTS = true
-- (7 Dec, owner) the STOMP CAM's third-person cut-away when you stomp (ArenaStompCam) is off: you stay in your own view
T.STOMP_CAM = false
T.BOARD_REFRESH = 60 -- (3 Dec) was 120
T.BOARD_WRITE = 120 -- (3 Dec) was 300; and on leaving (ArenaBoard)

-- SQUARE UP invites (phase 7) and PARTY (phase 11)
T.INVITE_TIME = 15
T.INVITE_COOLDOWN = 8 -- s between invites to the same player
T.INVITE_RATE = 4 -- invites per 30 s at most
T.PARTY_MAX = 4
T.PARTY_PROTECT = true -- party members cannot hit each other

-- DAILY (phase 9): the login streak (resets after a missed day; day 7 is the milestone) and the advent calendar
T.LOGIN_REWARDS = table.freeze({ 100, 150, 200, 250, 300, 400, 1000 })
T.LOGIN_MILESTONE_ITEM = "BoneBurst" -- day 7 also gives this KO FX (cash instead if owned)
T.ADVENT_MONTH = 12
T.ADVENT_LAST = 25
T.ADVENT_CASH = 100 -- door n pays ADVENT_CASH + 20 * n; door 25 pays 2,500
T.ADVENT_BIG = 2500

-- THE PIT (phase 10): ranked fights in their own arenas, best of 3 rounds; RP is separate from XP and levels
T.PIT_MODES = table.freeze({ ["1"] = 1, ["2"] = 2, ["3"] = 3 }) -- 1v1, 2v2, 3v3
T.PIT_ARENAS = table.freeze({ "THE CELLAR", "THE CAGE", "THE ROOF" })
T.PIT_VOTE = 6 -- s to vote for the arena
T.PIT_ROUNDS = 3 -- best of
T.PIT_ROUND_TIME = 90 -- s; then the side with more HP left wins the round
T.PIT_START_RP = 1000
T.PIT_K = 32 -- the rating step (Elo-like)
T.PIT_REPEAT_WINDOW = 600 -- s: the same opponents again in this window give less RP
T.PIT_REPEAT_FACTOR = 0.5 -- x per repeat (anti-boosting)
T.PIT_TIERS = table.freeze({
	{ min = 1600, name = "LEGEND", cash = 5000 },
	{ min = 1400, name = "MASTER", cash = 2500 },
	{ min = 1200, name = "CONTENDER", cash = 1200 },
	{ min = 1050, name = "GYM", cash = 500 },
	{ min = 0, name = "STREET", cash = 0 },
})
function T.tier(rp: number): string
	for _, t in T.PIT_TIERS do
		if rp >= t.min then
			return t.name
		end
	end
	return "STREET"
end
T.PIT_WIN_CASH = 150
-- THE PIT GRIND (2 Dec, owner: "make THE PIT much better in every way, something people grind")
-- CHALLENGERS: nobody else in the 1v1 queue after PIT_BOT_WAIT s = a challenger bot near your RP (its level follows
-- the RP); a win or loss against it moves PIT_BOT_RP x the RP and pays PIT_BOT_CASH
T.PIT_BOT_WAIT = 0 -- (2 Dec, owner: "the fight starts at once with a bot"; 0 = a CHALLENGER the moment you queue 1v1 alone, no vote)
T.PIT_BOT_RP = 0.5
T.PIT_BOT_CASH = 60
T.PIT_BOT_SPREAD = 40 -- the challenger's RP = yours +- this
-- WIN STREAK (saved): every win in a row adds PIT_STREAK_CASH x the streak (up to PIT_STREAK_CAP) and PIT_STREAK_RP RP
T.PIT_STREAK_CASH = 20
T.PIT_STREAK_CAP = 10
T.PIT_STREAK_RP = 1
-- DAILY: the first PIT_DAILY_WINS wins of each day pay PIT_DAILY_MULT x the cash
T.PIT_DAILY_WINS = 3
T.PIT_DAILY_MULT = 2
T.PIT_STORE = "RagdollFights_Pit_" -- .. season id; KING OF THE PIT = its top 10
function T.season(): string
	local d = os.date("!*t")
	return string.format("%04dQ%d", d.year, math.floor((d.month - 1) / 3) + 1)
end

-- SETTINGS (phase 12): saved per account; "music" is left out on purpose (the owner's rule: no background music)
T.SETTINGS = table.freeze({
	master = { default = 100, min = 0, max = 100 },
	sfx = { default = 100, min = 0, max = 100 },
	shake = { default = 100, min = 0, max = 100 },
	sens = { default = 100, min = 30, max = 200 }, -- mouse sensitivity (UserInputService.MouseDeltaSensitivity)
	uiscale = { default = 100, min = 70, max = 130 },
	flashes = { default = 100, min = 0, max = 100 }, -- 0 = no full-screen flashes (accessibility)
})

-- ART (phase 12): the owner's fightui PNGs uploaded to Roblox (0 = not uploaded: the text/emoji fallback shows)
-- (uploaded 1 Dec from fightui/07-30 by the Studio MCP; 01-06, the icon and badges, are for the experience page)
T.ART = {
	-- (2 Dec, the owner's new icons: art/ui/hud; old shop 76079707594224 bag 126144313982199 daily 106749717461200
	-- party 111894012465688 pit 123018887942594)
	shop = 84872937463035, bag = 89759440922384, daily = 104766138833360, party = 119318753298651,
	pit = 131628955603637, fist = 78688485461677, camera = 114866499756519, settings = 133470750314265,
	button = 107552391088550, film = 85948218004936,
	card_common = 131368065794633, card_rare = 115160140930823, card_epic = 78082661818163, card_legendary = 121421020629280,
	Tape = 107417234152934, Red = 128046439269921, Ice = 123978076478575, Gold = 137404874559995, XRay = 106610167440924,
	Candy = 114483014669667, Stars = 73324361727517, BoneBurst = 87773681212732, Flatline = 114388273979921, Bell = 91450790228290,
} :: { [string]: number }

-- the menus' pictures (7 Dec; art/ui/menu2: window, brick and rope frames and the blue plate from ForgeGUI, the other
-- colours of them and every icon made in Blender; uploaded by the Studio MCP)
T.MENU_ART = {
	window = 88042257827741, btn_x = 110553674578221,
	card_common = 113392886105470, card_rare = 88561800537150, card_epic = 97659787276026, card_legendary = 76126783779505, card_steel = 111297208892334,
	card_wide_common = 97846295526945, card_wide_gold = 77706711194116, card_wide_steel = 138505514660690,
	btn_blue = 103395072198818, btn_bright = 96754226405690, btn_gold = 124288015400692, btn_green = 95208007996544, btn_grey = 99266608914329, btn_red = 107471229648711,
	Street = 104123419126277, Boxer = 115335852217321, Kicker = 79363219795452, Bruiser = 70657737284055, Ghost = 94178440102867,
	PerkPower = 93413741391812, PerkCrit = 97910431149016, PerkKnock = 132501975626021, PerkGuard = 99062687900847, PerkSurvive = 131353263545064, PerkRecover = 140211937003041,
	Knuckles = 125785438068948, Bat = 139022962436458, crown = 120348964103845, dice = 116988724704899, belt = 91410692145924, fire = 71599133570066,
	cash1 = 75352502621589, cash2 = 134184418927971, cash3 = 125480619723967, cash4 = 131686764341953,
	calendar = 96997640912313, ticket = 121582810675700, trophy = 106964294706729, gift = 81420455342913,
} :: { [string]: number }

-- CITY V2 (owner 2 Dec: the Brooklyn neighbourhood round the plaza, ArenaWorld.buildCity; false = the old lab City)
T.CITY_V2 = true
-- THE SMALL CITY (7 Dec, owner: "the buildings right up to the sidewalk on both sides, so the map is a square and the road
-- between the basketball court and the other platform is the only road"; ArenaWorld). false = the big one.
T.CITY_SMALL = true
-- THE WHOLE CITY STAYS LOADED (7 Dec, owner: "when you join the second time you see buildings everywhere until you walk
-- round a little"): 1,600 of the bought houses' pieces asked Roblox for a rough far-away copy, shown until the real
-- piece has streamed in. Now no copies, and the small city is sent whole behind the loading screen.
T.CITY_PERSIST = true
-- PHONE LAG (7 Dec, owner: "it lags EXTREMELY, mostly on phones"; measured: 8,903 city parts all Persistent, 23 lights
-- with shadows, 4,032 shadow-casting parts). true REPLACES CITY_PERSIST's whole-city Persistent: each house streams as one
-- piece (Atomic: never half a house, no rough copies since LevelOfDetail is off in the sources), so a phone low on memory
-- may give far houses back. Lights cast no shadows, and only big shapes (any side >= CITY_SHADOW_MIN) cast one.
T.CITY_PHONE_LITE = true
T.CITY_SHADOW_MIN = 10
-- shops along the ground floors (closed: nobody can walk in), filling every arcade, doorway and gap in the rows
T.CITY_SHOPS = true
-- ROAM (3 Dec, owner): street bots walk the whole city, each its own way and pace, round things (ArenaBots pickRoam):
-- the next place BOT_ROAM_MIN..BOT_ROAM_MAX studs away on any bot's street. false = each keeps its own patrol street.
T.BOT_ROAM = true
T.BOT_ROAM_MIN = 25
T.BOT_ROAM_MAX = 170
-- (7 Dec, owner: "bots walk mostly where they are not in the way") no roam goal inside these boxes (x0, z0, x1, z1):
-- the spawn basketball court and its gate road, and the middle of the plaza. THE DOC keeps his court (`zone`); a bot
-- that picks a fight still follows it there. nil = roam everywhere as before
T.BOT_KEEP_CLEAR = table.freeze({
	{ -46, 108, 46, 236 }, -- the spawn court and the road at its gate
	{ -26, -26, 26, 26 }, -- the middle of the plaza
}) :: { { number } }?
-- (7 Dec, phone lag) a roaming bot with no player within BOT_IDLE_FAR studs picks no new walk: it finishes the one it is
-- on and stands. 0 = always roam.
T.BOT_IDLE_FAR = 180
-- (7 Dec, OPTIMISE 4) a calm bot with no player within BOT_SLEEP_FAR studs does not think at all until one comes near
-- (ArenaBots' tick); past the streaming radius (200), so no screen sees it stop. 0 = off.
T.BOT_SLEEP_FAR = 230
-- THE INTRO (7 Dec, owner: "no drop from the sky in the tutorial, you are just there; only after it the GTA spawn as
-- normal, and nobody can hit you while you are on your way down to your body"): the lesson spawns with no intro
-- (player attribute "InLesson"), the intro plays once on the body after it, and while it flies the body has i-frames
-- (ArenaMain "Intro"), at most INTRO_SHIELD_MAX s, once per body. false = the old way.
T.INTRO_SHIELD = true
T.INTRO_SHIELD_MAX = 10
-- (7 Dec, owner: "no buttons and no walking while you are in the air spawning") while the GTA intro flies: no walking, no
-- keys, pad buttons, clicks or taps (ArenaRespawnCam), and the server drops your intents (ArenaMain). false = free.
T.INTRO_LOCK = true
-- CALM SCREEN (7 Dec, owner: "when you are finished there must be no UI on your screen; the HUD only with fists up or
-- down"): while you are down, finished or the respawn flight runs, every screen but that moment's own goes off, and the
-- small PAYBACK marker too (the flight shows its big PAYBACK sign: one, not two). Replaces ArenaGetUp turning only the
-- HUD off while down (ArenaCalm). CALM_NO_FLIGHT = s into a new body with no flight before the screen comes back.
-- false = the old way.
T.CALM_UI = true
T.CALM_NO_FLIGHT = 3
-- ASK FOR A LIKE (7 Dec, owner: "ask for a like when the player is happy; many dislikes and no likes because we never
-- ask"): once a visit, on a happy moment (you FINISHED someone, PAYBACK DONE, a posted clip) at least minPlay s after
-- joining, delay s later, a pill with a bobbing thumb for show s (ArenaLikeAsk). No reward. Replaces the BONE CAM's own
-- ask (only after a posted clip, hidden by NO_TEXT). false = no ask.
T.LIKE_ASK = table.freeze({ minPlay = 90, delay = 1.8, show = 7, text = "Having fun? Give THROW DOWN a LIKE!" })
-- (7 Dec, owner: "you may only SLAM someone with your fists up, not just by the key; you could cheat because the other
-- one cannot hit you") a SLAM or GRAB pressed with the fists down does nothing (client and server); raise the fists
-- first. Replaces the old way, where any move raised the fists by itself in the same press. The lesson is exempt;
-- a press near someone lying OUT is still a STOMP. Bots are not checked. false = the old way.
T.SLAM_NEEDS_FISTS = table.freeze({ Slam = true, Grab = true })
-- (7 Dec, owner: "remove the check mark that comes up after the tutorial") the CLASS OVER banner (a big check mark with
-- the no-text signs) does not show; the bell still rings (ArenaHud.lessonDone). true = the banner again.
T.CLASS_OVER_BANNER = false
-- (8 Dec, owner: "remove it") the KO card (X-ray skeleton, +$ and bone count, ArenaFx.koCard) does not show, for the
-- one who KOs or the one KO'd. true = the card again.
T.KO_CARD = false
-- (8 Dec, owner) SPAWN_HOLD: no ground view before the GTA spawn flight (ArenaRespawnCam.holdHigh). false = old way.
T.SPAWN_HOLD = true
-- (8 Dec, owner) KEY_WORDS: the computer's key list shows the move's word (the feed's font), not an emoji. false = emoji.
T.KEY_WORDS = true
-- (8 Dec, owner) STOMP_HEAD: a stomp turns you to the KO'd body's head and steps you to within `near` studs of it
-- (a dash of `time` s, at most `speed`); the thud and dust show at the head. nil = the old way.
T.STOMP_HEAD = table.freeze({ near = 2.2, time = 0.14, speed = 22 })
-- (8 Dec, owner) STOMP_UNTIL_GONE: a FINISHED body can still be stomped (bounce, thud, dust; no damage, cash or XP)
-- until it respawns. false = the old way (nothing to stomp once finished).
T.STOMP_UNTIL_GONE = true
-- (8 Dec, owner) STOMP_CASH_FX: green "$" bills jump out of the head at every stomp (a look only, it pays nothing):
-- n bills (phone: phone), up / out = launch speed, life = s until gone. nil = none.
T.STOMP_CASH_FX = table.freeze({ n = 7, phone = 5, up = 22, out = 9, life = 1.6 })
-- (8 Dec, owner) SAY_STOP_ON_HIT: an NPC's speech bubble goes the moment he is hit, slammed or KO'd, and he says
-- nothing more until a new body (ArenaClient hush). false = the old way.
T.SAY_STOP_ON_HIT = true
-- (8 Dec, owner) FEED_HOLD: the notices at the top right wait while you fight (your swing, stomp or dodge, a hit, slam,
-- stomp or KO given or taken) and show `calm` s after it; any older than `keep` s are dropped. nil = always at once.
T.FEED_HOLD = table.freeze({ calm = 3, keep = 30 })
-- (8 Dec, owner) FILMED_VIEW: finished while someone films you with BONE CAM, you see their footage (from their head,
-- on your body) for `time` s with REC and FILMED BY <name>, no HUD; then the respawn and PAYBACK as always. It replaces
-- the REPLAY for that finish; keep `time` under REPLAY_RESPAWN. nil = the replay as before.
T.FILMED_VIEW = table.freeze({ time = 3.3, fov = 62 })
-- (8 Dec, owner's picture) REMATCH_LOOK: a rematch invite shows as RUN IT BACK / <NAME> WANTS A REMATCH / [glove] Y
-- ACCEPT over the street, top middle (Y, pad Y or a tap). false = the old card with ACCEPT / DECLINE.
T.REMATCH_LOOK = true
-- (3 Dec, owner) every bot path treats each fence as a wall NAV_WALL studs thick (ArenaBots navWalls)
T.NAV_WALL = 3
-- (3 Dec, owner: "if you hit an NPC it stops following you so long") a bot you hit answers for BOT_AGGRO_TIME s (was
-- 10), and lets you go once you are BOT_CHASE_MAX studs away (was 60)
T.BOT_AGGRO_TIME = 4
T.BOT_CHASE_MAX = 25
-- (3 Dec, owner) the visit's goal (LAND 15 HITS ...) in the next-goal bar under the cash; false = only the first
-- fight and the next glove there (the goal still pays with its banner)
T.GOAL_BAR_VISIT = false
-- (2 Dec: also in ServerStorage.ArenaAssets: CityKit 13168370735, School 76558120171446, RoadPack 6432233485,
-- PropsPack 6370681139, ForestPack 6432306802; their unused animals/billboards/boulders were removed from storage)
-- WORLD (phase 12): the owner-approved Creator Store models, kept in ServerStorage.ArenaAssets (named by key)
T.WORLD_ASSETS = table.freeze({
	ChainLink = 13980331095, Bench = 5708639035, Hoop = 10050968063, XmasTree = 67187806, Brownstone = 1278960416,
	Lamp = 11146095708, TrashCan = 9732471425, SnowPile = 15752751234, Cars = 5461597755, BusStop = 8690810714,
	Lights = 8298628067, Ring = 10180381437, Bag = 4501933551,
})

return T
