--!strict
-- RAGDOLL SLED CRASH [XMAS] (owner spec, 1 Dec 2026): every tuning number of the sled game. The game runs this mode while
-- Config.SLED_CRASH is on (Server/Main and Client/Main branch at their top); off = the old lab game, untouched.

local SledConfig = {
	TITLE = "Ragdoll Sled Crash [\u{1F384} XMAS]",
	VERSION = "0.90.1",

	-- Switches (each piece can be turned off alone)
	XMAS = true, -- the Christmas layer: advent doors, decorations, music, the Christmas skeleton skin in the advent
	DAILY_HILL = true, -- "Today's Hill": the course changes with the UTC day, and its own daily board
	ALBUM = true, -- the skeleton album
	SHOP = true, -- sled tiers for coins, passes and products
	ANALYTICS = true, -- the SledCrash funnel and custom events (never in Studio)
	MOVE_OLD_WORLD = true, -- at boot the old place's workspace models go to ServerStorage.OldWorld (runtime only, never saved)

	-- Rounds
	ROUND_TIME = 150, -- s riding (2.5 min)
	LOBBY_TIME = 8, -- s countdown on the start line
	FIRST_LOBBY = 4, -- s when the first rider joins an empty server
	PODIUM_TIME = 6, -- s the top-3 podium shows
	RESPAWN_MIN = 6, -- s after a crash before RIDE AGAIN works (the autopsy plays meanwhile)
	RESPAWN_MAX = 20, -- s after a crash: back on a sled even without a press (the replay ~5 s and the card come first)
	RECORD_TIME = 4.0, -- s of ragdoll after a crash in which bones still break (the replay length)
	MAX_RAGDOLLS = 20, -- crashed bodies at once; the oldest goes back on a sled first

	-- Sled physics (the rider's own screen simulates; the server measures)
	MAX_SPEED = 95, -- studs/s, the wooden sled (tiers add their own)
	GRIP = 5.0, -- 1/s: how fast sideways slide is taken away on the snow
	ICE_GRIP = 1.6,
	STEER_RATE = 2.2, -- rad/s yaw at full stick
	BRAKE = 55, -- studs/s^2
	AIR_SPIN = 4.2, -- rad/s: steer spins, brake flips backwards while airborne
	PUSH = 10, -- studs/s^2 forward help on flat bits

	-- Crashes and bones (the server decides)
	CRASH_DV = 58, -- studs/s change of velocity within one step: thrown off
	HARD_LAND_DV = 34, -- a bump the sled survives (no points, a shake)
	UPSIDE_DOWN_TIME = 0.6, -- s on its back near the ground: crash
	STUCK_TIME = 6, -- s slower than 4 studs/s while riding: BAIL is offered, 10 s: bailed
	LIMB_BREAK_DV = 42, -- a limb's own hit after the crash that breaks a bone
	BONES_PER_DV = 26, -- one more bone per this much over the threshold
	LIMB_GAP = 0.3, -- s between two breaks of one limb
	IMPACT_CAP = 260, -- studs/s: anything above is a lie or a glitch

	-- Points and coins
	POINTS_PER_BONE = 10,
	FLIP_POINTS = 250,
	SPIN_POINTS = 150, -- a full 360 yaw in the air
	AIR_POINTS_PER_S = 60, -- from 0.6 s of airtime, on a clean landing
	MIN_AIR = 0.6,
	CHAIN_POINTS = 75, -- x the chain number: every new break after the crash
	FINISH_POINTS = 500,
	COINS_PER_BONE = 1,
	COINS_PER_FINISH = 10,
	ROUND_COIN_CAP = 400, -- coins one rider can earn in one round

	-- The map
	ORIGIN = Vector3.new(6000, 900, 0), -- the start platform; the course runs to +Z and down
	WIDTH = 150,
	SEGMENT = 60,
	SEGMENTS = 30,

	-- Music (Christmas layer): a licensed track from the Creator Store; 0 = no music until the owner picks one
	MUSIC_ID = 0,
	MUSIC_VOLUME = 0.35,
}

return table.freeze(SledConfig)
