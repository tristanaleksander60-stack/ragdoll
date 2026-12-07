--!strict
-- RAGDOLL FIGHTS' moves on every screen (ARENA_SPEC 4.5, 10, 16): procedural R15 poses written to the Motor6Ds'
-- Transform after the Animator each frame (RunService.Stepped), for every fighter near the camera. A move is a list of
-- keyframes (angles in degrees, eased); the stance (squared up: elbows in, fists at the chin, knees bent, a small
-- bounce), the guard (block), a wind-up and the hit reaction (a damped spring on the neck and waist, k 140, d 18).
-- Hit-stop freezes a fighter's move clock for 50-80 ms. ArenaAnim.KEYS is also the source for the KeyframeSequences
-- the owner can save to Roblox (ARENA_PLAN v3 point 2); this procedural path is the fallback that always works.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Tn = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local RunService = game:GetService("RunService")

local ArenaAnim = {}

type Pose = { [string]: { number } } -- joint -> { x, y, z } degrees (Root: { x, y, z, dy })
type Key = { t: number, p: Pose }

-- (2 Dec, owner's reference: fists up = both fists high at the face, elbows in, a low crouch) was shoulders 48/62,
-- elbows 112/104, knees 16/-30/14 (only when still)
local STANCE: Pose = {
	RightShoulder = { 78, 0, -22 }, RightElbow = { 132, 0, 0 },
	LeftShoulder = { 86, 0, 22 }, LeftElbow = { 128, 0, 0 },
	Neck = { -14, 0, 0 }, Waist = { 8, -8, 0 },
}
local KNEES: Pose = {
	RightHip = { 30, 0, 0 }, RightKnee = { -54, 0, 0 }, RightAnkle = { 24, 0, 0 },
	LeftHip = { 30, 0, 0 }, LeftKnee = { -54, 0, 0 }, LeftAnkle = { 24, 0, 0 },
	Root = { 0, 0, 0, -0.35 },
}
-- moving with the fists up: the same arms, a lighter bend so the walk still reads
local KNEES_MOVING: Pose = {
	RightHip = { 14, 0, 0 }, RightKnee = { -24, 0, 0 }, LeftHip = { 14, 0, 0 }, LeftKnee = { -24, 0, 0 },
}
-- (2 Dec, owner: clearer moves) BLOCK: both forearms straight up in front of the face, elbows tight, chin tucked,
-- a slight crouch; nobody can mistake it for the stance
-- (7 Dec, owner: "when you block the hands must be in front, not only the legs change") measured on the rig: the old
-- angles put the fists 1.45 studs out beside the ears. Now they stand 0.3 studs from the middle, 1.1 in front of the face.
-- (7 Dec, owner: "blocking must not look like praying in third person") the two gloves met in one blob in front of
-- the face. Now a boxer's high guard, solved on the rig: each glove 0.71 studs off the middle at brow height, 1.0 in
-- front (the eyes peek between them), elbows tucked 0.41 off the middle in front of the ribs, the wrists turned so
-- the glove's back faces the foe (was shoulders 76/±26/∓44, elbows 98, no wrist).
local GUARD: Pose = {
	RightShoulder = { 82, 20, -68 }, RightElbow = { 108, 0, 0 }, RightWrist = { 0, -60, 0 },
	LeftShoulder = { 82, -20, 68 }, LeftElbow = { 108, 0, 0 }, LeftWrist = { 0, 60, 0 },
	Neck = { -10, 0, 0 }, Waist = { -8, 0, 0 },
}
local WINDUP: Pose = {
	RightShoulder = { 30, 0, 45 }, RightElbow = { 95, 0, 0 },
	LeftShoulder = { 62, 0, 18 }, LeftElbow = { 104, 0, 0 },
	Waist = { 8, -32, 0 }, Neck = { -10, 20, 0 },
}

local function merge(a: Pose, b: Pose): Pose
	local out = table.clone(a)
	for k, v in b do
		out[k] = v
	end
	return out
end

-- The moves (times in s from the press; ArenaTuning's startup is where the strike lands).
ArenaAnim.KEYS = {
	-- (2 Dec, owner: "make every animation clearer about what you do") READABLE MOVES: each strike has a clear load
	-- the other way, a FULL extension with the shoulder and waist turned into it and the body dropping into the step, a
	-- short HOLD at full reach so the eye catches the shape, then the retract. The contact stays at ArenaTuning's startup.
	-- JAB (left, straight, quick)
	Punch1 = { { t = 0, p = STANCE }, { t = 0.04, p = merge(STANCE, { LeftShoulder = { 50, 0, 22 }, LeftElbow = { 122, 0, 0 }, Waist = { 2, 8, 0 } }) }, { t = 0.10, p = merge(STANCE, { LeftShoulder = { 98, 0, 2 }, LeftElbow = { 0, 0, 0 }, Waist = { 10, -30, 0 }, Neck = { -12, 12, 0 }, Root = { 0, 0, 0, -0.2 } }) }, { t = 0.17, p = merge(STANCE, { LeftShoulder = { 96, 0, 4 }, LeftElbow = { 4, 0, 0 }, Waist = { 8, -28, 0 }, Neck = { -12, 10, 0 }, Root = { 0, 0, 0, -0.2 } }) }, { t = 0.24, p = merge(STANCE, { LeftShoulder = { 78, 0, 12 }, LeftElbow = { 64, 0, 0 }, Waist = { 2, -10, 0 } }) }, { t = 0.32, p = STANCE } },
	-- CROSS (right, straight, the whole body turns: rear hip and knee drive it, the front knee takes the weight)
	Punch2 = { { t = 0, p = STANCE }, { t = 0.045, p = merge(STANCE, { RightShoulder = { 38, 0, -26 }, RightElbow = { 126, 0, 0 }, Waist = { 2, -20, 0 } }) }, { t = 0.10, p = merge(STANCE, { RightShoulder = { 98, 0, -2 }, RightElbow = { 0, 0, 0 }, Waist = { 12, 44, 0 }, Neck = { -12, -14, 0 }, RightHip = { 6, 0, 0 }, RightKnee = { -12, 0, 0 }, LeftHip = { 28, 0, 0 }, LeftKnee = { -36, 0, 0 }, Root = { 0, 0, 0, -0.25 } }) }, { t = 0.18, p = merge(STANCE, { RightShoulder = { 96, 0, -4 }, RightElbow = { 4, 0, 0 }, Waist = { 10, 42, 0 }, Neck = { -12, -12, 0 }, LeftHip = { 26, 0, 0 }, LeftKnee = { -34, 0, 0 }, Root = { 0, 0, 0, -0.25 } }) }, { t = 0.26, p = merge(STANCE, { RightShoulder = { 78, 0, -12 }, RightElbow = { 66, 0, 0 }, Waist = { 4, 16, 0 } }) }, { t = 0.34, p = STANCE } },
	-- (2 Dec, owner: every punch swaps hands) the third is a LEFT hook: the arm swings OUT wide first (elbow up, bent at
	-- 90), then sweeps across with the whole waist, the front knee turning in; held across the body a beat
	Punch3 = { { t = 0, p = STANCE }, { t = 0.09, p = merge(STANCE, { LeftShoulder = { 78, 0, -78 }, LeftElbow = { 82, 0, 0 }, Waist = { 4, 42, 0 }, Neck = { -10, -10, 0 }, Root = { 0, 0, 0, -0.2 } }) }, { t = 0.16, p = merge(STANCE, { LeftShoulder = { 94, 0, -8 }, LeftElbow = { 86, 0, 0 }, Waist = { 12, -58, 0 }, Neck = { -10, 16, 0 }, LeftHip = { 26, 0, 0 }, LeftKnee = { -40, 0, 0 }, Root = { 0, 0, 0, -0.3 } }) }, { t = 0.27, p = merge(STANCE, { LeftShoulder = { 92, 0, -4 }, LeftElbow = { 88, 0, 0 }, Waist = { 10, -55, 0 }, Neck = { -10, 14, 0 }, LeftHip = { 24, 0, 0 }, LeftKnee = { -38, 0, 0 }, Root = { 0, 0, 0, -0.3 } }) }, { t = 0.40, p = merge(STANCE, { LeftShoulder = { 76, 0, 6 }, LeftElbow = { 96, 0, 0 }, Waist = { 4, -20, 0 } }) }, { t = 0.56, p = STANCE } },
	-- ELBOW (right): the elbow cocked up high and back, then whipped across at head height
	Elbow = { { t = 0, p = STANCE }, { t = 0.07, p = merge(STANCE, { RightShoulder = { 72, 0, 82 }, RightElbow = { 150, 0, 0 }, Waist = { 2, -32, 0 }, Neck = { -10, 12, 0 } }) }, { t = 0.14, p = merge(STANCE, { RightShoulder = { 94, 0, 62 }, RightElbow = { 156, 0, 0 }, Waist = { 12, 50, 0 }, Neck = { -10, -16, 0 }, LeftHip = { 24, 0, 0 }, LeftKnee = { -34, 0, 0 }, Root = { 0, 0, 0, -0.25 } }) }, { t = 0.26, p = merge(STANCE, { RightShoulder = { 92, 0, 58 }, RightElbow = { 156, 0, 0 }, Waist = { 10, 48, 0 }, Neck = { -10, -14, 0 }, Root = { 0, 0, 0, -0.25 } }) }, { t = 0.42, p = merge(STANCE, { RightShoulder = { 70, 0, 20 }, RightElbow = { 130, 0, 0 }, Waist = { 4, 18, 0 } }) }, { t = 0.57, p = STANCE } },
	-- KICK: the knee comes up HIGH first (a clear chamber, arms out for balance), then the leg snaps straight out with
	-- the body leaning back away from it, held, re-chambered, down
	Kick = { { t = 0, p = merge(STANCE, KNEES) }, { t = 0.18, p = merge(STANCE, { RightHip = { 100, 0, 0 }, RightKnee = { -118, 0, 0 }, RightAnkle = { 10, 0, 0 }, Waist = { -6, 0, 0 }, LeftHip = { 12, 0, 0 }, LeftKnee = { -22, 0, 0 }, LeftShoulder = { 50, 0, 50 }, RightShoulder = { 40, 0, -50 }, RightElbow = { 80, 0, 0 } }) }, { t = 0.30, p = merge(STANCE, { RightHip = { 104, 0, 0 }, RightKnee = { 0, 0, 0 }, RightAnkle = { -28, 0, 0 }, Waist = { -16, 0, 0 }, Neck = { -18, 0, 0 }, LeftHip = { 8, 0, 0 }, LeftKnee = { -16, 0, 0 }, LeftShoulder = { 36, 0, 62 }, RightShoulder = { 24, 0, -64 }, RightElbow = { 60, 0, 0 } }) }, { t = 0.44, p = merge(STANCE, { RightHip = { 100, 0, 0 }, RightKnee = { -4, 0, 0 }, RightAnkle = { -24, 0, 0 }, Waist = { -14, 0, 0 }, LeftShoulder = { 40, 0, 56 }, RightShoulder = { 28, 0, -58 } }) }, { t = 0.60, p = merge(STANCE, { RightHip = { 80, 0, 0 }, RightKnee = { -100, 0, 0 }, Waist = { -4, 0, 0 } }) }, { t = 0.80, p = merge(STANCE, KNEES) } },
	-- (2 Dec, owner: "take hold of the hips and smash them down") a dip with both hands low and forward onto the
	-- other's hips, the lift (knees drive, arms up to head height, leaning back under the weight), then the smash: arms
	-- driven down, the body folding over, deep knees. The held body follows the hands (ArenaCombat SLAM_GRIP_*).
	SlamOld = { { t = 0, p = STANCE }, { t = 0.18, p = { RightShoulder = { 58, 0, -18 }, RightElbow = { 24, 0, 0 }, LeftShoulder = { 58, 0, 18 }, LeftElbow = { 24, 0, 0 }, Waist = { 24, 0, 0 }, Neck = { -10, 0, 0 }, RightHip = { 40, 0, 0 }, RightKnee = { -64, 0, 0 }, LeftHip = { 38, 0, 0 }, LeftKnee = { -62, 0, 0 }, Root = { 0, 0, 0, -0.7 } } }, { t = 0.42, p = { RightShoulder = { 118, 0, -16 }, RightElbow = { 30, 0, 0 }, LeftShoulder = { 118, 0, 16 }, LeftElbow = { 30, 0, 0 }, Waist = { -14, 0, 0 }, Neck = { -12, 0, 0 } } }, { t = 0.56, p = { RightShoulder = { 30, 0, -12 }, RightElbow = { 12, 0, 0 }, LeftShoulder = { 30, 0, 12 }, LeftElbow = { 12, 0, 0 }, Waist = { 36, 0, 0 }, Neck = { 18, 0, 0 }, RightHip = { 60, 0, 0 }, RightKnee = { -90, 0, 0 }, LeftHip = { 56, 0, 0 }, LeftKnee = { -86, 0, 0 }, Root = { 0, 0, 0, -1 } } }, { t = 0.70, p = merge(STANCE, { Waist = { -12, 0, 0 }, RightHip = { 30, 0, 0 }, RightKnee = { -48, 0, 0 }, LeftHip = { 28, 0, 0 }, LeftKnee = { -46, 0, 0 }, Root = { 0, 0, 0, -0.55 } }) }, { t = 0.92, p = STANCE } },
	-- SLAM2 (7 Dec): the press is only the REACH (both hands out low, held until it catches or misses); SlamLift starts for
	-- everyone when the server says it caught: under the hips, up over the head (SLAM_RISE), then down with the whole
	-- body onto one knee (SLAM_DROP), held a beat. (Waist: minus = forward.)
	Slam = { { t = 0, p = STANCE }, { t = 0.12, p = { RightShoulder = { 62, 0, -16 }, RightElbow = { 18, 0, 0 }, LeftShoulder = { 62, 0, 16 }, LeftElbow = { 18, 0, 0 }, Waist = { -20, 0, 0 }, Neck = { 14, 0, 0 }, RightHip = { 46, 0, 0 }, RightKnee = { -58, 0, 0 }, LeftHip = { 42, 0, 0 }, LeftKnee = { -56, 0, 0 }, Root = { 0, 0, 0, -0.5 } } }, { t = 0.5, p = { RightShoulder = { 66, 0, -14 }, RightElbow = { 14, 0, 0 }, LeftShoulder = { 66, 0, 14 }, LeftElbow = { 14, 0, 0 }, Waist = { -22, 0, 0 }, Neck = { 14, 0, 0 }, RightHip = { 46, 0, 0 }, RightKnee = { -58, 0, 0 }, LeftHip = { 42, 0, 0 }, LeftKnee = { -56, 0, 0 }, Root = { 0, 0, 0, -0.5 } } }, { t = 0.8, p = STANCE } },
	SlamLift = {
		{ t = 0, p = { RightShoulder = { 60, 0, -14 }, RightElbow = { 14, 0, 0 }, LeftShoulder = { 60, 0, 14 }, LeftElbow = { 14, 0, 0 }, Waist = { -22, 0, 0 }, Neck = { 14, 0, 0 }, RightHip = { 50, 0, 0 }, RightKnee = { -66, 0, 0 }, LeftHip = { 46, 0, 0 }, LeftKnee = { -62, 0, 0 }, Root = { 0, 0, 0, -0.6 } } },
		{ t = 0.28, p = { RightShoulder = { 108, 0, -14 }, RightElbow = { 34, 0, 0 }, LeftShoulder = { 108, 0, 14 }, LeftElbow = { 34, 0, 0 }, Waist = { 6, 0, 0 }, Neck = { 12, 0, 0 }, RightHip = { 18, 0, 0 }, RightKnee = { -28, 0, 0 }, LeftHip = { 16, 0, 0 }, LeftKnee = { -26, 0, 0 }, Root = { 0, 0, 0, 0 } } },
		{ t = 0.58, p = { RightShoulder = { 168, 0, -10 }, RightElbow = { 14, 0, 0 }, LeftShoulder = { 168, 0, 10 }, LeftElbow = { 14, 0, 0 }, Waist = { 12, 0, 0 }, Neck = { 16, 0, 0 }, RightHip = { -6, 0, 0 }, RightKnee = { -6, 0, 0 }, LeftHip = { 8, 0, 0 }, LeftKnee = { -10, 0, 0 }, Root = { 0, 0, 0, 0 } } },
		{ t = 0.82, p = { RightShoulder = { 58, 0, -12 }, RightElbow = { 8, 0, 0 }, LeftShoulder = { 58, 0, 12 }, LeftElbow = { 8, 0, 0 }, Waist = { -38, 0, 0 }, Neck = { 10, 0, 0 }, RightHip = { -4, 0, 0 }, RightKnee = { -92, 0, 0 }, RightAnkle = { -30, 0, 0 }, LeftHip = { 88, 0, 0 }, LeftKnee = { -90, 0, 0 }, Root = { 0, 0, 0, -1.3 } } },
		{ t = 1.14, p = { RightShoulder = { 50, 0, -14 }, RightElbow = { 16, 0, 0 }, LeftShoulder = { 50, 0, 14 }, LeftElbow = { 16, 0, 0 }, Waist = { -30, 0, 0 }, Neck = { 8, 0, 0 }, RightHip = { -2, 0, 0 }, RightKnee = { -90, 0, 0 }, RightAnkle = { -28, 0, 0 }, LeftHip = { 86, 0, 0 }, LeftKnee = { -88, 0, 0 }, Root = { 0, 0, 0, -1.3 } } },
		{ t = 1.4, p = STANCE },
	},
	-- STOMP (the finisher): the knee lifted as high as it goes, arms up, then driven straight down with the whole body
	-- dropping onto it and the head down at the body
	Stomp = { { t = 0, p = STANCE }, { t = 0.16, p = merge(STANCE, { RightHip = { 112, 0, 0 }, RightKnee = { -112, 0, 0 }, Waist = { -8, 0, 0 }, Neck = { 10, 0, 0 }, RightShoulder = { 70, 0, -40 }, LeftShoulder = { 70, 0, 40 } }) }, { t = 0.25, p = merge(STANCE, { RightHip = { 8, 0, 0 }, RightKnee = { -6, 0, 0 }, LeftHip = { 30, 0, 0 }, LeftKnee = { -44, 0, 0 }, Waist = { 24, 0, 0 }, Neck = { 28, 0, 0 }, Root = { 0, 0, 0, -0.5 } }) }, { t = 0.40, p = merge(STANCE, { RightHip = { 10, 0, 0 }, RightKnee = { -10, 0, 0 }, LeftHip = { 28, 0, 0 }, LeftKnee = { -40, 0, 0 }, Waist = { 20, 0, 0 }, Neck = { 24, 0, 0 }, Root = { 0, 0, 0, -0.45 } }) }, { t = 0.70, p = STANCE } },
	-- DODGE = a DUCK (owner 1 Dec late): knees deep, the body folds forward under the strike, the guard stays up, then
	-- back up into the stance (DODGE_TIME 0.45). (7 Dec, owner: "you go half under the ground") a deeper squat, and the
	-- body never sinks further than the bent legs allow (legRoom). Waist: minus = forward.
	Dodge = { { t = 0, p = STANCE }, { t = 0.07, p = merge(GUARD, { RightHip = { 102, 0, 0 }, RightKnee = { -138, 0, 0 }, LeftHip = { 102, 0, 0 }, LeftKnee = { -138, 0, 0 }, RightAnkle = { 36, 0, 0 }, LeftAnkle = { 36, 0, 0 }, Waist = { -30, 0, 0 }, Neck = { 18, 0, 0 }, Root = { 0, 0, 0, -1.5 } }) }, { t = 0.32, p = merge(GUARD, { RightHip = { 96, 0, 0 }, RightKnee = { -130, 0, 0 }, LeftHip = { 96, 0, 0 }, LeftKnee = { -130, 0, 0 }, RightAnkle = { 34, 0, 0 }, LeftAnkle = { 34, 0, 0 }, Waist = { -26, 0, 0 }, Neck = { 16, 0, 0 }, Root = { 0, 0, 0, -1.4 } }) }, { t = 0.40, p = merge(GUARD, { RightHip = { 50, 0, 0 }, RightKnee = { -76, 0, 0 }, LeftHip = { 50, 0, 0 }, LeftKnee = { -76, 0, 0 }, RightAnkle = { 26, 0, 0 }, LeftAnkle = { 26, 0, 0 }, Waist = { -12, 0, 0 }, Root = { 0, 0, 0, -0.6 } }) }, { t = 0.52, p = STANCE } },
	-- (2 Dec, owner) FLINCH: a landed punch or kick doubles the body over (waist folds forward, head down, the arms
	-- pulled in to the gut, knees give), held a beat and back up, so you SEE the hit land, not only the HP
	Flinch = { { t = 0, p = STANCE }, { t = 0.07, p = merge(STANCE, { Waist = { 42, 0, 0 }, Neck = { 22, 0, 0 }, RightShoulder = { 26, 0, -24 }, RightElbow = { 112, 0, 0 }, LeftShoulder = { 30, 0, 24 }, LeftElbow = { 108, 0, 0 }, RightHip = { 34, 0, 0 }, RightKnee = { -48, 0, 0 }, LeftHip = { 30, 0, 0 }, LeftKnee = { -44, 0, 0 }, Root = { 0, 0, 0, -0.45 } }) }, { t = 0.3, p = merge(STANCE, { Waist = { 36, 0, 0 }, Neck = { 18, 0, 0 }, RightShoulder = { 30, 0, -22 }, RightElbow = { 108, 0, 0 }, LeftShoulder = { 34, 0, 22 }, LeftElbow = { 104, 0, 0 }, RightHip = { 28, 0, 0 }, RightKnee = { -40, 0, 0 }, LeftHip = { 26, 0, 0 }, LeftKnee = { -38, 0, 0 }, Root = { 0, 0, 0, -0.35 } }) }, { t = 0.58, p = STANCE } },
	-- HIT2 (7 Dec): a hit to the HEAD turns the body with it, the guard opens and the knees give (the head itself is the
	-- spring, ArenaAnim.hit); L = turned to their own left, R = right. A hit to the BODY folds it forward over the foot.
	FlinchL = { { t = 0, p = STANCE }, { t = 0.06, p = merge(STANCE, { Waist = { 12, 20, 6 }, RightShoulder = { 46, 0, -34 }, RightElbow = { 92, 0, 0 }, LeftShoulder = { 40, 0, 40 }, LeftElbow = { 84, 0, 0 }, RightHip = { 10, 0, 0 }, RightKnee = { -30, 0, 0 }, LeftHip = { 22, 0, 0 }, LeftKnee = { -34, 0, 0 } }) }, { t = 0.2, p = merge(STANCE, { Waist = { 9, 15, 4 }, RightShoulder = { 52, 0, -30 }, RightElbow = { 100, 0, 0 }, LeftShoulder = { 48, 0, 34 }, LeftElbow = { 94, 0, 0 }, RightHip = { 10, 0, 0 }, RightKnee = { -26, 0, 0 }, LeftHip = { 20, 0, 0 }, LeftKnee = { -30, 0, 0 } }) }, { t = 0.44, p = STANCE } },
	FlinchR = { { t = 0, p = STANCE }, { t = 0.06, p = merge(STANCE, { Waist = { 12, -24, -6 }, RightShoulder = { 40, 0, -40 }, RightElbow = { 84, 0, 0 }, LeftShoulder = { 46, 0, 34 }, LeftElbow = { 92, 0, 0 }, RightHip = { 22, 0, 0 }, RightKnee = { -34, 0, 0 }, LeftHip = { 10, 0, 0 }, LeftKnee = { -30, 0, 0 } }) }, { t = 0.2, p = merge(STANCE, { Waist = { 9, -18, -4 }, RightShoulder = { 48, 0, -34 }, RightElbow = { 94, 0, 0 }, LeftShoulder = { 52, 0, 30 }, LeftElbow = { 100, 0, 0 }, RightHip = { 20, 0, 0 }, RightKnee = { -30, 0, 0 }, LeftHip = { 10, 0, 0 }, LeftKnee = { -26, 0, 0 } }) }, { t = 0.44, p = STANCE } },
	FlinchBody = { { t = 0, p = STANCE }, { t = 0.07, p = merge(STANCE, { Waist = { -40, 0, 0 }, Neck = { -18, 0, 0 }, RightShoulder = { 26, 0, -24 }, RightElbow = { 112, 0, 0 }, LeftShoulder = { 30, 0, 24 }, LeftElbow = { 108, 0, 0 }, RightHip = { 44, 0, 0 }, RightKnee = { -50, 0, 0 }, LeftHip = { 40, 0, 0 }, LeftKnee = { -46, 0, 0 }, Root = { 0, 0, 0, -0.35 } }) }, { t = 0.3, p = merge(STANCE, { Waist = { -32, 0, 0 }, Neck = { -14, 0, 0 }, RightShoulder = { 30, 0, -22 }, RightElbow = { 108, 0, 0 }, LeftShoulder = { 34, 0, 22 }, LeftElbow = { 104, 0, 0 }, RightHip = { 36, 0, 0 }, RightKnee = { -42, 0, 0 }, LeftHip = { 32, 0, 0 }, LeftKnee = { -38, 0, 0 }, Root = { 0, 0, 0, -0.3 } }) }, { t = 0.58, p = STANCE } },
	-- the get-up after OUT (V2 spec 1): from a low crouch, a hand on the knee, up into the stance
	GetUp = { { t = 0, p = merge(STANCE, { Waist = { 45, 0, 0 }, Neck = { 10, 0, 0 }, RightHip = { 95, 0, 0 }, RightKnee = { -120, 0, 0 }, LeftHip = { 60, 0, 0 }, LeftKnee = { -110, 0, 0 }, RightShoulder = { 20, 0, -15 }, RightElbow = { 40, 0, 0 }, LeftShoulder = { 25, 0, 15 }, LeftElbow = { 30, 0, 0 }, Root = { 0, 0, 0, -1.3 } }) }, { t = 0.3, p = merge(STANCE, { Waist = { 25, 0, 0 }, RightHip = { 55, 0, 0 }, RightKnee = { -75, 0, 0 }, LeftHip = { 40, 0, 0 }, LeftKnee = { -70, 0, 0 }, Root = { 0, 0, 0, -0.6 } }) }, { t = 0.65, p = STANCE } },
	Parry = { { t = 0, p = GUARD }, { t = 0.08, p = merge(GUARD, { RightShoulder = { 110, 0, -10 }, LeftShoulder = { 110, 0, 10 }, RightElbow = { 60, 0, 0 }, LeftElbow = { 60, 0, 0 } }) }, { t = 0.3, p = STANCE } },
	-- phase 2 moves (the strike lands at ArenaTuning's startup: Heavy 0.34, DropKick 0.30, Grab 0.18)
	-- HEAVY (G): an unmistakable wind-up: the right fist drawn far back past the head, the body coiled away and sunk on
	-- the back leg, then a full-body overhand that turns through and lands with the body lunging into it; held
	Heavy = { { t = 0, p = STANCE }, { t = 0.24, p = merge(STANCE, { RightShoulder = { 30, 0, 100 }, RightElbow = { 118, 0, 0 }, LeftShoulder = { 74, 0, 34 }, Waist = { -6, -58, 0 }, Neck = { -10, 32, 0 }, RightHip = { 30, 0, 0 }, RightKnee = { -48, 0, 0 }, Root = { 0, 0, 0, -0.35 } }) }, { t = 0.34, p = merge(STANCE, { RightShoulder = { 104, 0, 8 }, RightElbow = { 10, 0, 0 }, LeftShoulder = { 40, 0, 30 }, Waist = { 22, 64, 0 }, Neck = { -14, -12, 0 }, LeftHip = { 38, 0, 0 }, LeftKnee = { -50, 0, 0 }, Root = { 0, 0, 0, -0.45 } }) }, { t = 0.52, p = merge(STANCE, { RightShoulder = { 100, 0, 6 }, RightElbow = { 16, 0, 0 }, LeftShoulder = { 42, 0, 30 }, Waist = { 20, 60, 0 }, Neck = { -14, -10, 0 }, LeftHip = { 34, 0, 0 }, LeftKnee = { -46, 0, 0 }, Root = { 0, 0, 0, -0.4 } }) }, { t = 0.72, p = merge(STANCE, { RightShoulder = { 70, 0, -6 }, RightElbow = { 80, 0, 0 }, Waist = { 6, 20, 0 } }) }, { t = 0.89, p = STANCE } },
	-- DROP KICK (F): a hop, both feet forward, the body leans back
	DropKick = { { t = 0, p = merge(STANCE, KNEES) }, { t = 0.16, p = merge(STANCE, { RightHip = { 60, 0, 0 }, RightKnee = { -100, 0, 0 }, LeftHip = { 60, 0, 0 }, LeftKnee = { -100, 0, 0 }, Waist = { -10, 0, 0 } }) }, { t = 0.30, p = merge(STANCE, { RightHip = { 95, 0, 0 }, RightKnee = { 0, 0, 0 }, LeftHip = { 90, 0, 0 }, LeftKnee = { -5, 0, 0 }, Waist = { -30, 0, 0 }, Neck = { 20, 0, 0 }, RightShoulder = { 20, 0, -60 }, LeftShoulder = { 20, 0, 60 } }) }, { t = 0.50, p = merge(STANCE, { RightHip = { 80, 0, 0 }, LeftHip = { 80, 0, 0 }, Waist = { -24, 0, 0 } }) }, { t = 1.17, p = merge(STANCE, KNEES) } },
	-- GRAB (X): both hands reach, clutch, and heave to the side
	Grab = { { t = 0, p = STANCE }, { t = 0.18, p = { RightShoulder = { 95, 0, -20 }, RightElbow = { 15, 0, 0 }, LeftShoulder = { 95, 0, 20 }, LeftElbow = { 15, 0, 0 }, Waist = { 16, 0, 0 }, RightHip = { 26, 0, 0 }, RightKnee = { -40, 0, 0 }, LeftHip = { 26, 0, 0 }, LeftKnee = { -40, 0, 0 }, Root = { 0, 0, 0, -0.5 } } }, { t = 0.40, p = { RightShoulder = { 110, 0, -10 }, RightElbow = { 50, 0, 0 }, LeftShoulder = { 110, 0, 10 }, LeftElbow = { 50, 0, 0 }, Waist = { -8, 40, 0 }, RightHip = { 36, 0, 0 }, RightKnee = { -56, 0, 0 }, LeftHip = { 30, 0, 0 }, LeftKnee = { -50, 0, 0 }, Root = { 0, 0, 0, -0.7 } } }, { t = 0.55, p = { RightShoulder = { 70, 0, -40 }, RightElbow = { 20, 0, 0 }, LeftShoulder = { 70, 0, 40 }, LeftElbow = { 20, 0, 0 }, Waist = { 10, -35, 0 } } }, { t = 0.80, p = STANCE } },
	-- TAUNT (T): fists wide, chest out, a nod
	Taunt = { { t = 0, p = STANCE }, { t = 0.2, p = { RightShoulder = { 30, 0, -80 }, RightElbow = { 90, 0, 0 }, LeftShoulder = { 30, 0, 80 }, LeftElbow = { 90, 0, 0 }, Waist = { -12, 0, 0 }, Neck = { 15, 0, 0 } } }, { t = 0.45, p = { RightShoulder = { 35, 0, -85 }, RightElbow = { 95, 0, 0 }, LeftShoulder = { 35, 0, 85 }, LeftElbow = { 95, 0, 0 }, Waist = { -14, 0, 0 }, Neck = { -15, 0, 0 } } }, { t = 0.7, p = { RightShoulder = { 30, 0, -80 }, RightElbow = { 90, 0, 0 }, LeftShoulder = { 30, 0, 80 }, LeftElbow = { 90, 0, 0 }, Waist = { -12, 0, 0 }, Neck = { 15, 0, 0 } } }, { t = 1.1, p = STANCE } },
} :: { [string]: { Key } }
-- (7 Dec, T.CHARGE) the CHARGED PUNCH: while the PUNCH is held the right fist draws back towards HEAVY's wind-up (the
-- body's "ChargeAt"), shaking when full; let go, it is thrown from there with HEAVY's overhand
local HW = ArenaAnim.KEYS.Heavy
ArenaAnim.KEYS.Charge = { { t = 0, p = HW[2].p }, { t = 0.08, p = HW[3].p }, { t = 0.26, p = HW[4].p }, { t = 0.43, p = HW[5].p }, { t = 0.6, p = STANCE } }
local CHARGE_KEYS: { Key } = { { t = 0, p = STANCE }, { t = 1, p = HW[2].p } }

-- BONE CAM (2 Dec): the phone held up in front of the face (right arm forward, elbow bent up, the left hand low),
-- drawn from the pocket in PhoneDraw (0.4 s) when the body's "PhoneOut" attribute turns on, on every screen
local PHONE: Pose = {
	RightShoulder = { 78, 0, -28 }, RightElbow = { 75, 0, 0 }, RightWrist = { -10, 0, 0 },
	LeftShoulder = { 10, 0, 8 }, LeftElbow = { 20, 0, 0 }, Neck = { -6, 0, 0 },
}
ArenaAnim.KEYS.PhoneDraw = {
	{ t = 0, p = { RightShoulder = { -10, 0, -8 }, RightElbow = { 30, 0, 0 } } },
	{ t = 0.18, p = { RightShoulder = { 30, 0, -20 }, RightElbow = { 110, 0, 0 } } },
	{ t = 0.4, p = PHONE },
}

-- FIGHTING STYLES (phase 8): each style's squared-up stance, laid over STANCE (Street = the plain STANCE)
-- (3 Dec, owner: "the fighting stance with fists up must differ with what you have equipped, and with the fists down
-- too") each style now reads from across the street:
--   STREET   the plain guard (STANCE)
--   BOXER    a tight peek-a-boo: both gloves glued to the cheeks, elbows in, chin buried, bent low and forward
--   KICKER   side-on, hands low and loose, the lead knee up and the weight on the back leg, ready to snap a kick
--   BRUISER  a wide brawler: arms out like a wrestler, chest forward, head down, heavy and low
--   GHOST    open hands, one reaching forward and one back by the chin, turned side-on, swaying (STYLE_BOB)
ArenaAnim.STYLE_STANCE = {
	Boxer = { RightShoulder = { 92, 0, -30 }, RightElbow = { 150, 0, 0 }, LeftShoulder = { 96, 0, 30 }, LeftElbow = { 150, 0, 0 }, Neck = { -28, 0, 0 }, Waist = { 22, -6, 0 } },
	Kicker = { RightShoulder = { 30, 0, -34 }, RightElbow = { 70, 0, 0 }, LeftShoulder = { 52, 0, 34 }, LeftElbow = { 80, 0, 0 }, Waist = { -8, -38, 0 }, Neck = { -8, 30, 0 }, RightHip = { 48, 0, 0 }, RightKnee = { -70, 0, 0 } },
	Bruiser = { RightShoulder = { 52, 0, -62 }, RightElbow = { 88, 0, 0 }, LeftShoulder = { 56, 0, 62 }, LeftElbow = { 88, 0, 0 }, Neck = { 14, 0, 0 }, Waist = { 18, 0, 0 } },
	Ghost = { RightShoulder = { 84, 0, -8 }, RightElbow = { 22, 0, 0 }, LeftShoulder = { 70, 0, 26 }, LeftElbow = { 132, 0, 0 }, Neck = { -6, 22, 0 }, Waist = { 0, -42, 0 } },
} :: { [string]: Pose }
-- the bounce in the stance: { beats a second, studs } (Street 1.6 / 0.08)
ArenaAnim.STYLE_BOB = {
	Boxer = { 2.3, 0.1 },
	Kicker = { 2.8, 0.16 },
	Bruiser = { 1.0, 0.05 },
	Ghost = { 0.8, 0.12 },
} :: { [string]: { number } }
-- FISTS DOWN (3 Dec, owner): how each style walks and stands when relaxed (only the arms, chest and head; the legs keep
-- Roblox's own walk). STREET keeps Roblox's own idle and walk.
--   BOXER    hands half up at the chest, still ready, shoulders rolled forward
--   KICKER   loose arms swinging out a little, chin up, light on the feet
--   BRUISER  arms held wide off the body, chest out, leaning back, head up
--   GHOST    hands clasped behind the back, calm, head tilted
ArenaAnim.STYLE_RELAX = {
	Boxer = { RightShoulder = { 34, 0, -14 }, RightElbow = { 96, 0, 0 }, LeftShoulder = { 38, 0, 14 }, LeftElbow = { 92, 0, 0 }, Neck = { -8, 0, 0 }, Waist = { 8, 0, 0 } },
	Kicker = { RightShoulder = { 6, 0, -22 }, RightElbow = { 18, 0, 0 }, LeftShoulder = { 6, 0, 22 }, LeftElbow = { 18, 0, 0 }, Neck = { 8, 0, 0 } },
	Bruiser = { RightShoulder = { 8, 0, -38 }, RightElbow = { 34, 0, 0 }, LeftShoulder = { 8, 0, 38 }, LeftElbow = { 34, 0, 0 }, Neck = { 10, 0, 0 }, Waist = { -10, 0, 0 } },
	Ghost = { RightShoulder = { -38, 0, -12 }, RightElbow = { 70, 0, 0 }, LeftShoulder = { -38, 0, 12 }, LeftElbow = { 70, 0, 0 }, Neck = { -4, 0, 10 }, Waist = { -4, 0, 0 } },
} :: { [string]: Pose }

local HIT_STOP = { Punch3 = 0.08, Kick = 0.08, Slam = 0.08, Heavy = 0.1, DropKick = 0.1, Grab = 0.06 }
local K, D = 140, 18

type Rig = {
	model: Model,
	motors: { [string]: any },
	move: string?,
	moveAt: number,
	frozen: number,
	freezeUntil: number,
	windupUntil: number,
	spring: { neck: Vector3, neckV: Vector3, waist: Vector3, waistV: Vector3 },
	touched: { [string]: boolean },
}

local rigs: { [Model]: Rig } = {}
local localPlayer = Players.LocalPlayer
ArenaAnim.localSquared = nil :: boolean?
ArenaAnim.localBlocking = false

local function rigOf(model: Model): Rig?
	local r = rigs[model]
	if r and r.model.Parent and r.motors.RightShoulder and r.motors.RightShoulder.Parent then
		return r
	end
	if not model.Parent then
		return nil
	end
	local motors = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") or d:IsA("AnimationConstraint") then -- (Avatar Joint Upgrade rigs use AnimationConstraints)
			motors[d.Name] = d
		end
	end
	if not motors.RightShoulder then
		return nil -- (R6 or not built yet: no procedural poses)
	end
	r = {
		model = model, motors = motors, move = nil, moveAt = 0, frozen = 0, freezeUntil = 0, windupUntil = 0,
		spring = { neck = Vector3.zero, neckV = Vector3.zero, waist = Vector3.zero, waistV = Vector3.zero },
		touched = {},
	}
	rigs[model] = r :: Rig
	model.Destroying:Connect(function()
		rigs[model] = nil
	end)
	return r
end

function ArenaAnim.play(model: Model?, move: string)
	if not model then
		return
	end
	if move == "Slam" and not (Tn :: any).SLAM2 then
		move = "SlamOld"
	end
	local r = rigOf(model)
	if r and ArenaAnim.KEYS[move] then
		r.move = move
		r.moveAt = os.clock()
		r.frozen = 0
	end
end

function ArenaAnim.windup(model: Model?, seconds: number)
	local r = model and rigOf(model)
	if r then
		r.windupUntil = os.clock() + seconds
	end
end

-- A fighter frozen for `seconds` (the PERFECT DUCK's stagger: the whiffed striker hangs in the air)
function ArenaAnim.freeze(model: Model?, seconds: number)
	local r = model and rigOf(model)
	if r then
		r.freezeUntil = math.max(r.freezeUntil, os.clock() + seconds)
	end
end

function ArenaAnim.hitStop(model: Model?, move: string)
	local r = model and rigOf(model)
	if r then
		r.freezeUntil = os.clock() + ((HIT_STOP :: any)[move] or 0.05)
	end
end

-- The hit reaction: the head and waist snap away from `dir` (world, the hit's travel) and spring back.
-- HIT2: to the head, `move` says which side the fist came from (+ = the head turns to their own left) and how far (deg).
local HEAD_TURN = { Punch1 = 14, Punch2 = -32, Punch3 = 58, Elbow = -54, Heavy = -48 } :: { [string]: number }
function ArenaAnim.hit(model: Model?, dir: Vector3, heavy: number, move: string?)
	local r = model and rigOf(model)
	if not r then
		return
	end
	local root = r.model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local l = root.CFrame:VectorToObjectSpace(dir)
	-- l.Z > 0: pushed backward (hit from the front): the head tips back (+X); from behind it tips forward
	local headAmt = 20 + 15 * heavy
	local waistAmt = 8 + 10 * heavy
	local pitch = math.clamp(l.Z, -1, 1)
	local side = math.clamp(l.X, -1, 1)
	r.spring.neck = Vector3.new(pitch * headAmt, -side * headAmt, -side * headAmt * 0.5)
	r.spring.neckV = Vector3.zero
	r.spring.waist = Vector3.new(pitch * waistAmt, -side * waistAmt, 0)
	r.spring.waistV = Vector3.zero
	r.windupUntil = 0
	-- (2 Dec, owner) and the body doubles over (FLINCH)
	r.move = "Flinch"
	if (Tn :: any).HIT2 then
		local head = if move then HEAD_TURN[move] else nil
		if head then
			-- (seen from the front; a hit from behind turns the head the other way)
			local s = if l.Z >= 0 then head else -head
			r.spring.neck = Vector3.new(pitch * (26 + 14 * heavy), s, s * 0.45)
			r.spring.waist = Vector3.new(pitch * 6, s * 0.2, 0)
			r.move = if s >= 0 then "FlinchL" else "FlinchR"
		else
			r.move = "FlinchBody"
		end
	end
	r.moveAt = os.clock()
	r.frozen = 0
end

local function ease(a: number): number
	return 1 - (1 - a) * (1 - a)
end

local function sample(keys: { Key }, t: number): Pose
	if t <= keys[1].t then
		return keys[1].p
	end
	for i = 2, #keys do
		local k = keys[i]
		if t <= k.t then
			local prev = keys[i - 1]
			local a = ease((t - prev.t) / math.max(1e-3, k.t - prev.t))
			local out: Pose = {}
			for j, v in k.p do
				local p0 = prev.p[j] or { 0, 0, 0, 0 }
				out[j] = { p0[1] + (v[1] - p0[1]) * a, p0[2] + (v[2] - p0[2]) * a, p0[3] + (v[3] - p0[3]) * a, (p0[4] or 0) + ((v[4] or 0) - (p0[4] or 0)) * a }
			end
			for j, v in prev.p do
				if not out[j] then
					out[j] = { v[1] * (1 - a), v[2] * (1 - a), v[3] * (1 - a), (v[4] or 0) * (1 - a) }
				end
			end
			return out
		end
	end
	return keys[#keys].p
end

local function cf(v: { number }): CFrame
	return CFrame.new(0, v[4] or 0, 0) * CFrame.Angles(math.rad(v[1]), math.rad(v[2]), math.rad(v[3]))
end

-- FEET ON THE FLOOR (2 Dec): a physical rig's Root only turns (see the apply loop), so a deep knee bend (the duck,
-- the get-up crouch) used to fold the legs up under a body that stayed put: the feet hung in the air. For your own
-- body (your screen owns its physics) the drop goes into the Humanoid's HipHeight instead, so the whole body really
-- goes down onto bent legs and comes back up; small bobs (above -0.4) are left out so the camera never bobs with them.
local baseHip: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local function hipDrop(model: Model, drop: number)
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	local base = baseHip[model]
	if drop >= -0.4 then
		if base then
			hum.HipHeight = base
			baseHip[model] = nil
		end
		return
	end
	if not base then
		base = hum.HipHeight
		baseHip[model] = base
	end
	hum.HipHeight = math.max(0.5, base + math.max(drop, -1.6))
end

-- NEVER UNDER THE FLOOR (7 Dec, owner: "when you dodge you go half under the ground"): a pose's drop was a number typed
-- beside the knee angles (the duck went down 1.5 studs on legs that had only shortened 0.9). Now the drop stops at what the
-- bent legs really give: the standing height less the lowest foot (or knee) of the two in this pose.
local function legLengths(r: Rig): (number, number)
	local a: any = r
	if not a.l1 then
		local up, low = r.model:FindFirstChild("RightUpperLeg"), r.model:FindFirstChild("RightLowerLeg")
		local function span(p: Instance?, from: string, to: string): number
			local x, y = p and p:FindFirstChild(from), p and p:FindFirstChild(to)
			if x and y and x:IsA("Attachment") and y:IsA("Attachment") then
				return math.abs(x.Position.Y - y.Position.Y)
			end
			return if p and p:IsA("BasePart") then p.Size.Y * 0.75 else 0.9
		end
		a.l1 = span(up, "RightHipRigAttachment", "RightKneeRigAttachment")
		a.l2 = span(low, "RightKneeRigAttachment", "RightAnkleRigAttachment")
	end
	return a.l1, a.l2
end
local FOOT, KNEE, TOE = 0.3, 0.4, 0.45 -- studs: the sole under the ankle, the knee's own thickness, the toes of a tilted foot
local function legRoom(r: Rig, pose: Pose): number
	local l1, l2 = legLengths(r)
	local deepest = 0
	for _, s in { "Right", "Left" } do
		local hip, knee, ankle = pose[s .. "Hip"], pose[s .. "Knee"], pose[s .. "Ankle"]
		local a = math.rad(if hip then hip[1] else 0)
		local b = a + math.rad(if knee then knee[1] else 0)
		local c = b + math.rad(if ankle then ankle[1] else 0)
		local toKnee = l1 * math.cos(a)
		deepest = math.max(deepest, toKnee + KNEE, toKnee + l2 * math.cos(b) + FOOT + TOE * math.abs(math.sin(c)))
	end
	return math.max(0, l1 + l2 + FOOT - deepest)
end

-- (3 Dec, LAG-FREE AT 20) how far fight poses reach, and the bodies behind the camera skipped
local TOUCH = game:GetService("UserInputService").TouchEnabled and not game:GetService("UserInputService").MouseEnabled
local RANGE = (if TOUCH then (Tn :: any).ANIM_RANGE_TOUCH else (Tn :: any).ANIM_RANGE) or 160
local function step(dt: number)
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	local camLook = if cam then cam.CFrame.LookVector else Vector3.zero
	local cull = (Tn :: any).ANIM_CULL_BEHIND == true
	local t = os.clock()
	local models: { Model } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(models, p.Character)
		end
	end
	local bots = workspace:FindFirstChild("ArenaBots")
	if bots then
		for _, b in bots:GetChildren() do
			if b:IsA("Model") then
				table.insert(models, b)
			end
		end
	end
	for _, model in models do
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		local off = if root then root.Position - camPos else Vector3.zero
		if not root or off.Magnitude > RANGE or model:GetAttribute("Out") == true or (cull and localPlayer.Character ~= model and off.Magnitude > 8 and off:Dot(camLook) < -4) then
			if localPlayer.Character == model then
				hipDrop(model, 0)
			end
			continue
		end
		local r = rigOf(model)
		if not r then
			continue
		end
		local mine = localPlayer.Character == model
		local squared = if mine and ArenaAnim.localSquared ~= nil then ArenaAnim.localSquared else model:GetAttribute("Squared") == true
		local blocking = if mine then (ArenaAnim.localBlocking or model:GetAttribute("Blocking") == true) else model:GetAttribute("Blocking") == true
		-- the move clock (frozen during hit-stop)
		if r.freezeUntil > t then
			r.frozen += dt
		end
		local pose: Pose? = nil
		-- the phone comes out: play the draw once, then hold it (below) while it is out and the fists are down
		local phoneOut = model:GetAttribute("PhoneOut") == true and not squared
		if phoneOut and not (r :: any).phone then
			r.move = "PhoneDraw"
			r.moveAt = t
			r.frozen = 0
		end
		(r :: any).phone = phoneOut
		if r.move then
			local keys = ArenaAnim.KEYS[r.move :: string]
			local mt = t - r.moveAt - r.frozen
			if keys and mt <= keys[#keys].t then
				pose = sample(keys, mt)
			else
				r.move = nil
			end
		end
		if not pose then
			if phoneOut then
				pose = PHONE
			elseif blocking then
				pose = GUARD
			elseif type(model:GetAttribute("ChargeAt")) == "number" then
				local k = math.clamp((workspace:GetServerTimeNow() - (model:GetAttribute("ChargeAt") :: number)) / ((Tn :: any).CHARGE_TIME or 1), 0, 1)
				pose = sample(CHARGE_KEYS, k)
				if k >= 1 then
					-- full: the cocked arm trembles
					local s = math.sin(t * 55) * 4
					pose = merge(pose :: Pose, { RightShoulder = { 30 + s, 0, 100 - s }, RightElbow = { 118 + s, 0, 0 } })
				end
			elseif r.windupUntil > t then
				pose = WINDUP
			elseif squared then
				local v = root.AssemblyLinearVelocity
				local still = Vector3.new(v.X, 0, v.Z).Magnitude < 2
				pose = if still then merge(STANCE, KNEES) else merge(STANCE, KNEES_MOVING)
				-- the fighting style's own stance (phase 8; the body's "Style" attribute, set by the server)
				local styleName = model:GetAttribute("Style")
				local sp = type(styleName) == "string" and (ArenaAnim.STYLE_STANCE :: any)[styleName] or nil
				if sp then
					pose = merge(pose :: Pose, sp)
				end
				local sb = type(styleName) == "string" and (ArenaAnim.STYLE_BOB :: any)[styleName] or nil
				local bob = math.sin(t * math.pi * 2 * (if sb then sb[1] else 1.6)) * (if sb then sb[2] else 0.08)
				pose = merge(pose :: Pose, { Root = { 0, 0, 0, (if still then -0.28 else 0) + bob } })
				-- ROCKED (low life): the guard sags, the head lolls, the body sways round its hips like it is on its
				-- last legs, so both sides can see the KO coming
				local hpv = tonumber(model:GetAttribute("HP"))
				if hpv and model:GetAttribute("Out") ~= true then
					local k = math.clamp((Tn.ROCKED_AT - hpv / Tn.HP) / (Tn.ROCKED_AT - Tn.ROCKED_FULL), 0, 1)
					if k > 0 then
						local p0 = pose :: Pose
						local sw = math.sin(t * 2.4)
						local sw2 = math.sin(t * 1.7 + 0.8)
						local function add(name: string, d: { number })
							local v = p0[name] or { 0, 0, 0 }
							p0[name] = { v[1] + d[1] * k, v[2] + d[2] * k, v[3] + d[3] * k, v[4] }
						end
						pose = table.clone(p0)
						p0 = pose :: Pose
						add("RightShoulder", { -26, 0, 6 })
						add("LeftShoulder", { -26, 0, -6 })
						add("RightElbow", { -30, 0, 0 })
						add("LeftElbow", { -30, 0, 0 })
						add("Waist", { 6 + 4 * sw2, 10 * sw, 9 * sw })
						add("Neck", { 14 + 6 * sw2, 8 * sw, -12 * sw })
						add("RightKnee", { -10 * (0.5 + 0.5 * sw), 0, 0 })
						add("LeftKnee", { -10 * (0.5 - 0.5 * sw), 0, 0 })
					end
				end
			else
				-- FISTS DOWN: the style's own way of standing and walking (the arms, chest and head; a slow breath)
				local styleName = model:GetAttribute("Style")
				local rp = type(styleName) == "string" and (ArenaAnim.STYLE_RELAX :: any)[styleName] or nil
				if rp and model:GetAttribute("Out") ~= true then
					local br = math.sin(t * 2.2)
					pose = merge(rp :: Pose, {
						Neck = { (rp.Neck or { 0, 0, 0 })[1] + 2 * br, (rp.Neck or { 0, 0, 0 })[2], (rp.Neck or { 0, 0, 0 })[3] },
						Waist = { (rp.Waist or { 0, 0, 0 })[1] - 1.5 * br, (rp.Waist or { 0, 0, 0 })[2], (rp.Waist or { 0, 0, 0 })[3] },
					})
				end
			end
		end
		-- the spring
		local s = r.spring
		local active = s.neck.Magnitude > 0.2 or s.neckV.Magnitude > 0.2 or s.waist.Magnitude > 0.2
		if active then
			local h = math.min(dt, 1 / 30)
			local an = -K * s.neck - D * s.neckV
			s.neckV += an * h
			s.neck += s.neckV * h
			local aw = -K * s.waist - D * s.waistV
			s.waistV += aw * h
			s.waist += s.waistV * h
		else
			s.neck = Vector3.zero
			s.waist = Vector3.zero
		end
		if not pose and not active then
			if mine then
				hipDrop(model, 0)
			end
			-- hand the joints back to the Animator
			for name in r.touched do
				local m = r.motors[name]
				if m then
					m.Transform = CFrame.identity
				end
			end
			r.touched = {}
			continue
		end
		local final: Pose = if pose then table.clone(pose) else {}
		if active then
			local n = final.Neck or { 0, 0, 0 }
			final.Neck = { n[1] + s.neck.X, n[2] + s.neck.Y, n[3] + s.neck.Z }
			local w = final.Waist or { 0, 0, 0 }
			final.Waist = { w[1] + s.waist.X, w[2] + s.waist.Y, w[3] + s.waist.Z }
		end
		local sink = final.Root
		if sink and (sink[4] or 0) < 0 then
			final.Root = { sink[1], sink[2], sink[3], math.max(sink[4], -legRoom(r, final)) }
		end
		for name in r.touched do
			if not final[name] then
				local m = r.motors[name]
				if m then
					m.Transform = CFrame.identity
				end
				r.touched[name] = nil
			end
		end
		for name, v in final do
			local m = r.motors[name]
			if m then
				-- (2 Dec, the first-person "flying" bug) On Avatar Joint Upgrade rigs the joints are physical
				-- AnimationConstraints: a Root drop (the duck's -1.5, the stance bob, the get-up crouch) pushed the
				-- torso into the floor and the floor threw the whole body (and the camera on it) up. A physical Root
				-- only turns; only a Motor6D rig (no physics) takes the drop.
				if name == "Root" and m:IsA("AnimationConstraint") then
					m.Transform = cf({ v[1], v[2], v[3] })
				else
					m.Transform = cf(v)
				end
				r.touched[name] = true
			end
		end
		if mine then
			local rootMotor = r.motors.Root
			local rv = final.Root
			hipDrop(model, if rootMotor and rootMotor:IsA("AnimationConstraint") and rv then (rv[4] or 0) else 0)
		end
	end
end

function ArenaAnim.start()
	RunService.Stepped:Connect(function(_t, dt)
		local ok, err = pcall(step, dt)
		if not ok then
			warn("[ArenaAnim] " .. tostring(err))
		end
	end)
end

return ArenaAnim
