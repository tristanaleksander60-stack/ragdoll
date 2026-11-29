--!strict
-- Makes every dummy feel alive on this screen: a face that reacts to what happens to it, blinking,
-- breathing, a relaxed stance, looking at the nearest person, and dizzy stars after a tumble.
-- Getting about (walking home, running away, limping on a broken leg, crawling on two) is animated
-- here too, from how fast the body moves; a broken arm hangs and the other hand clutches it.
--
-- Purely cosmetic and local. Every client runs it for every dummy it can see, driven by the
-- replicated RagdollState / Held / Frozen / Broken attributes, so all screens agree on the mood.
-- Idle motion writes Transform on the kinematic joints of a Standing dummy: Transform never
-- replicates and kinematic joints follow it exactly, so it costs no network and never fights the
-- physics. It lets go of the joints the moment the dummy leaves Standing.
--
-- People in the crowd (CrowdService) talk: two who are Chatting face each other and take turns, the
-- speaker's hands going and a speech bubble ("..." or a laugh) over its head; one in a panic shows a
-- red "!" as it runs. Far away and off screen, dummies are animated less often (a phone draws a lab
-- and a plaza full of people).
--
-- Round 2 (N1): nobody just stands there. Now and then each one does something small (stretches,
-- scratches its head, checks its watch, looks around, folds its arms). Every one of them turns to
-- look at a bang it hears (a shot, a blast, a hard hit: FxController tells this module about every
-- moment it plays), the nearer and louder the sooner, with a little start. One greeting a player
-- (GreetUntil, set by the server's Lab) waves and says "HI!".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ContentProvider = game:GetService("ContentProvider")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("Assets"))
local GunThreat = require(Shared:WaitForChild("GunThreat"))
local Config = require(Shared:WaitForChild("Config"))
local UPRIGHT_POSES = (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")) :: any).UPRIGHT_POSES == true -- (standing poses never bend backwards by mistake)
local SIDES = { "Right", "Left" } -- (LAG-FREE 2 item 7: one table, not a new one each call)
local TOUCH_IK = game:GetService("UserInputService").TouchEnabled and (Config :: any).LAGFREE_SMALL == true
local ClipGait = require(script.Parent:WaitForChild("ClipGait")) -- (S1: real walk and run clips)
local DummyLines = require(Shared:WaitForChild("DummyLines"))
local TalkLines = require(Shared:WaitForChild("TalkLines"))
local Poses = require(Shared:WaitForChild("Ragdoll"):WaitForChild("Poses")) :: any
local Anatomy = require(Shared:WaitForChild("Anatomy"))

local Faces = Assets.Faces
local rad, deg, sin, cos = math.rad, math.deg, math.sin, math.cos
local TAU = 2 * math.pi

local LOOK_RANGE = 45 -- studs
local NOISE_LOOK = 2.6 -- s a dummy keeps looking at a bang it heard
local NOISE_START = 0.3 -- s of the little start it gives
local SOUND_SPEED = 300 -- studs/s: further off, it hears it a beat later
-- How far a moment is heard (studs), by what it was (FxController passes the tool's fx kind).
local HEARD = { Boom = 90, Zap = 30, Big = 35, Clang = 30, Smack = 22, Light = 14, Dart = 16, Pop = 18, Ice = 14, Suck = 26 }
local HANDS_UP = false -- (23 Nov 2026, owner: they must not put their hands up all the time)
local HANDS_EASE = 0.18 -- s the hands take to go up or down
local THREAT_GRACE = 2 -- s a gun can leave the aim before it counts as gone (getting used to it carries on)
local SHOT_HEARD = 120 -- the guns: a shot is heard across the lab and the plaza (round 3, M3: everyone looks)
local ROW_HEARD = 40 -- any hit is heard at least this far (a lab's row of six is 25 wide)
local GESTURE_GAP_MIN, GESTURE_GAP_MAX = 5, 13 -- s between two idle gestures
local GESTURES = { "Stretch", "Scratch", "Watch", "LookAround", "Arms", "Shrug" }
if (Config :: any).IDLE_LIFE then
	-- (11 IDLE LIFE, docs/LIFE_IDLE.md 1: more small human actions; 8-20 s apart, never the same twice in a row)
	for _, g in { "Hips", "NeckRoll", "RubEyes", "Nails", "Sneeze", "Wave", "Knuckles" } do
		table.insert(GESTURES, g)
	end
	GESTURE_GAP_MIN, GESTURE_GAP_MAX = 8, 20
end
if (Config :: any).IDLE_LIFE2 then
	-- (11 part 2: a foot tap and a kick at a pebble; a hurt body holds its side: picked more often while it has wounds)
	for _, g in { "FootTap", "Pebble" } do
		table.insert(GESTURES, g)
	end
end
if (Config :: any).TIE_SHOE then
	-- (row 11 rest: it bends down and ties a shoe: the right foot forward, the knee bent, both hands fiddling at it)
	table.insert(GESTURES, "TieShoe")
end
-- R5 PERSONA_IDLE (docs/RAGDOLL_10.md): almost half the idle gestures come from the ragdoll's persona, so each one reads
-- at a glance: HERO flexes, stretches and folds its arms; CURIOUS points at things and looks round; SCARED taps a foot
-- and looks back over its shoulder; CHILL yawns and stands hands on hips.
local PERSONA_GESTURES: { [string]: { string } } = {
	Hero = { "Flex", "Stretch", "Arms" },
	Curious = { "PointAt", "LookAround", "Watch" },
	Scared = { "LookBack", "FootTap", "Nails" },
	Chill = { "Yawn", "Hips", "Shrug" },
}
-- R3 PERSONA_WALK (docs/RAGDOLL_10.md): each persona walks its own way on top of the walk clip (eased in with the speed):
-- HERO upright, chest out; SCARED hunched, head low, arms in, glancing round; CHILL loose, a lazy sway, arms hanging
-- wider; CURIOUS head forward, looking about. (The speeds are in ActiveRagdoll: Hero and Scared quicker, Chill slower.)
local function personaWalk(life: any, now: number)
	if not (Config :: any).PERSONA_WALK or life.model:GetAttribute("Mood") ~= nil then
		return
	end
	local persona = life.model:GetAttribute("Persona")
	if type(persona) ~= "string" then
		return
	end
	local j = life.joints
	local w = math.clamp((life.groundSpeed - 1) / 3, 0, 1)
	if w <= 0 then
		return
	end
	local t = now + life.seed
	local function add(name: string, cf: CFrame)
		local joint = j[name]
		if joint and not life.loose[name] then
			joint.Transform = joint.Transform * CFrame.identity:Lerp(cf, w)
		end
	end
	local rad = math.rad
	if persona == "Hero" then
		add("Waist", CFrame.Angles(rad(-5), 0, 0))
		add("Neck", CFrame.Angles(rad(4), 0, 0))
		add("RightShoulder", CFrame.Angles(0, 0, rad(4)))
		add("LeftShoulder", CFrame.Angles(0, 0, rad(-4)))
	elseif persona == "Scared" then
		local glance = math.sin(t * 1.3) ^ 9 * 35
		-- (UPRIGHT_POSES: a positive Waist X bends BACK (CPR leans forward with -43); the "hunched" scared ones leaned back 14
		-- degrees whenever they stood still. Now a real hunch: forward.)
		add("Waist", CFrame.Angles(rad(if UPRIGHT_POSES then -9 else 14), 0, 0))
		add("Neck", CFrame.Angles(rad(-10), rad(glance), 0))
		add("RightShoulder", CFrame.Angles(rad(10), 0, rad(-6)))
		add("LeftShoulder", CFrame.Angles(rad(10), 0, rad(6)))
	elseif persona == "Chill" then
		local sway = math.sin(t * 2.1) * 4
		add("Waist", CFrame.Angles(rad(-3), rad(sway), rad(sway * 0.5)))
		add("Neck", CFrame.Angles(rad(-4), 0, rad(-sway * 0.6)))
		add("RightShoulder", CFrame.Angles(0, 0, rad(-7)))
		add("LeftShoulder", CFrame.Angles(0, 0, rad(7)))
	elseif persona == "Curious" then
		local look = math.sin(t * 0.7) * 22
		add("Neck", CFrame.Angles(rad(-6), rad(look), 0))
		add("Waist", CFrame.Angles(rad(if UPRIGHT_POSES then -2 else 4), 0, 0))
	end
end

local MAX_YAW, MAX_PITCH_UP, MAX_PITCH_DOWN = 70, 30, 25
local LOOK_SMOOTH = 5 -- 1/s
local AIR_CLEARANCE = require(Shared:WaitForChild("Ragdoll"):WaitForChild("Config")).AIR_CLEARANCE
local LAND_OUCH = 0.45 -- seconds of "ouch" after hitting the ground
local STARS = false -- (23 Nov 2026, owner: no stars over the head)
local STARS_AFTER = 2.6 -- seconds the stars stay after the dizzy face ends
local STARS_DELAY = 0.45 -- dizzy this long before stars appear
local GRUMPY_AFTER_GETUP = 1.4
local TALK_TURN = 2.4 -- s each speaker talks before the other answers
-- Round 4, M11 (the owner: the bubbles were far too big and distracting): small (a third of the old
-- area, the same on every screen so a phone can still read it), quiet when it is only chatter,
-- only near, and above any hat (a Santa hat or a chef's hat reaches 2.6 studs over the head).
local BUBBLES = false -- the speech bubbles (off: the owner wants faces and bodies, no text)
local BUBBLE_DISTANCE = 45 -- studs: bubbles further away are not drawn
local BUBBLE_SIZE = Vector2.new(42, 26) -- px (was 64 x 40)
local BUBBLE_OFFSET = 1.25 -- (23 Nov 2026, owner: lower; was 3) studs above the head's middle
-- Level of detail (distance from the camera): every frame up close, then less often, then not at all.
local TOUCH = game:GetService("UserInputService").TouchEnabled and not game:GetService("UserInputService").KeyboardEnabled
local LOD_NEAR, LOD_FAR = if TOUCH then 24 else 50, if TOUCH then 70 else 130 -- (23 Nov 2026, fps: was 70, 170)
local LOD_MID_RATE = if TOUCH then 1 / 12 else 1 / 15 -- s between updates beyond LOD_NEAR
local IDLE_JOINTS = { "Neck", "Waist", "RightShoulder", "LeftShoulder", "RightElbow", "LeftElbow", "RightHip", "LeftHip", "RightKnee", "LeftKnee" }
local GAIT_JOINTS = {
	"Neck", "Waist", "RightShoulder", "LeftShoulder", "RightElbow", "LeftElbow",
	"RightHip", "LeftHip", "RightKnee", "LeftKnee",
	-- (S1: the walk clips also pose the ankles and wrists; without these the feet stayed tilted after a walk)
	"RightAnkle", "LeftAnkle", "RightWrist", "LeftWrist",
}
local MOVING = { Walking = true, Fleeing = true, Crawling = true }
local LEG_LIMBS = { "RightUpperLeg", "RightLowerLeg", "LeftUpperLeg", "LeftLowerLeg" }
local ARM_LIMBS = { "RightUpperArm", "RightLowerArm", "LeftUpperArm", "LeftLowerArm" }
-- The joints a broken limb hangs from: loose, so no pose may drive them.
local LOOSE_LEG = { [1] = { "RightHip", "RightKnee" }, [-1] = { "LeftHip", "LeftKnee" } }
local LOOSE_ARM = { [1] = { "RightShoulder", "RightElbow" }, [-1] = { "LeftShoulder", "LeftElbow" } }
-- Studs travelled per full step cycle.
local STRIDE = { Walking = 4.2, Fleeing = 6.5, Limp = 3, Crawling = 2.6 }

type Life = {
	model: Model,
	head: BasePart,
	chest: BasePart,
	pelvis: BasePart,
	face: ImageLabel?,
	joints: { [string]: AnimationConstraint },
	seed: number,
	shown: string?,
	blinkAt: number,
	blinkUntil: number,
	yaw: number,
	pitch: number,
	idle: boolean,
	state: string,
	stateSince: number,
	previous: string,
	airborne: boolean,
	ouchUntil: number,
	dizzySince: number?,
	starsUntil: number,
	stars: BillboardGui?,
	starImages: { ImageLabel },
	rayParams: RaycastParams,
	lookTarget: Vector3?,
	lookPickAt: number,
	threat: Vector3?, -- a gun held out close by (GunThreat), re-picked with the look target
	threatRaised: boolean, -- that gun fired a moment ago
	handsW: number, -- how far the hands are up (0-1, eased)
	threatSince: number?, -- since when a gun is pointed at it (it gets used to one that never fires)
	threatAt: number, -- when a gun was last pointed at it (a coward running from it shows "!")
	gunFlee: boolean, -- this run is from a gun ("!")
	gunFleeFor: number, -- the run (its stateSince) gunFlee was looked at for
	handsUp: boolean,
	gait: boolean, -- gait joints are being animated
	phase: number, -- step cycle, 0..1 per stride
	lastPosition: Vector3,
	groundSpeed: number, -- smoothed
	brokenAt: number, -- when the plasters were last looked at
	brokenLeg: number, -- 0 none, +1 right, -1 left, 2 both
	brokenArm: number, -- 0 none, +1 right, -1 left, 2 both
	loose: { [string]: boolean }, -- joints of broken limbs: never posed here
	bubble: BillboardGui?, -- speech or panic bubble (made when first needed)
	bubbleText: TextLabel?,
	bubbleKind: string?,
	line: BillboardGui?, -- LOOK_V3: the black line box (made when first needed)
	lineText: TextLabel?,
	lineKind: string?, -- "Fear", "Ouch" or "Idle" while one is up
	lineUntil: number,
	lineTurn: number,
	woundsRaw: string, -- 0.36.7: the Wounds list last seen (a longer one = a new hit to answer)
	idleAt: number, -- next idle line (os.clock)
	wasHandsUp: boolean,
	ouchFor: number, -- the stateSince of the last get-up already answered
	lodWait: number, -- s gathered since the last update (far away)
	noiseAt: number, -- when it heard the last bang (os.clock, after the sound's delay)
	noisePos: Vector3?,
	gesture: string?, -- the idle gesture it is doing
	gestureAt: number,
	gestureLength: number,
	nextGestureAt: number,
}

local DummyLife = {}

local lives: { [Model]: Life } = {}
local pendingModels: { [Model]: boolean } = {}
local rng = Random.new()

local function ang(x: number, y: number, z: number): CFrame
	return CFrame.Angles(rad(x), rad(y), rad(z))
end

local function build(model: Model): Life?
	local head = model:FindFirstChild("Head")
	local chest = model:FindFirstChild("UpperTorso")
	local pelvis = model:FindFirstChild("LowerTorso")
	if not (head and head:IsA("BasePart") and chest and chest:IsA("BasePart") and pelvis and pelvis:IsA("BasePart")) then
		return nil
	end
	local joints: { [string]: AnimationConstraint } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("AnimationConstraint") then
			joints[d.Name] = d
		end
	end
	if not joints.Neck then
		return nil
	end
	local gui = head:FindFirstChild("Face")
	local face = gui and gui:FindFirstChild("Image")
	if not (face and face:IsA("ImageLabel")) then
		return nil -- the face arrives with the head; wait for it
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	local now = os.clock()
	return {
		model = model,
		head = head,
		chest = chest,
		pelvis = pelvis,
		face = face,
		joints = joints,
		seed = rng:NextNumber(0, 100),
		shown = nil,
		blinkAt = now + rng:NextNumber(0.5, 3),
		blinkUntil = 0,
		yaw = 0,
		pitch = 0,
		idle = false,
		state = "Standing",
		stateSince = now,
		previous = "Standing",
		airborne = false,
		ouchUntil = 0,
		dizzySince = nil,
		starsUntil = 0,
		stars = nil,
		starImages = {},
		rayParams = params,
		lookTarget = nil,
		lookPickAt = 0,
		threat = nil,
		threatRaised = false,
		handsW = 0,
		threatSince = nil,
		threatAt = -math.huge,
		gunFlee = false,
		gunFleeFor = -1,
		handsUp = false,
		gait = false,
		phase = 0,
		lastPosition = pelvis.Position,
		groundSpeed = 0,
		brokenAt = 0,
		brokenLeg = 0,
		brokenArm = 0,
		loose = {},
		bubble = nil,
		bubbleText = nil,
		bubbleKind = nil,
		line = nil,
		lineText = nil,
		lineKind = nil,
		lineUntil = 0,
		lineTurn = 0,
		woundsRaw = "",
		idleAt = os.clock() + rng:NextNumber(4, 30),
		wasHandsUp = false,
		ouchFor = -1,
		lodWait = math.random() * LOD_MID_RATE, -- (0.50.3, fps: the far ones never all in one frame)
		noiseAt = -math.huge,
		noisePos = nil,
		gesture = nil,
		gestureAt = 0,
		gestureLength = 0,
		nextGestureAt = now + rng:NextNumber(2, GESTURE_GAP_MAX),
	}
end

-- Row 6 (BODY_V2 4b faces; Config.FACE_TEARS): a crying face: the hurt face with two light-blue cartoon tears that run
-- down from the eyes (drawn in code on the face, no new image), while mourning or in despair.
local function tears(face: ImageLabel, on: boolean)
	local box = face:FindFirstChild("Tears")
	if not on then
		if box then
			box:Destroy()
		end
		return
	end
	if box then
		return
	end
	local f = Instance.new("Frame")
	f.Name = "Tears"
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 1)
	f.Parent = face
	for _, x in { 0.29, 0.71 } do
		local t = Instance.new("Frame")
		t.BackgroundColor3 = Color3.fromRGB(120, 190, 255)
		t.BorderSizePixel = 0
		t.AnchorPoint = Vector2.new(0.5, 0)
		t.Size = UDim2.fromScale(0.045, 0.09)
		t.Position = UDim2.fromScale(x, 0.5)
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = t
		t.Parent = f
		game:GetService("TweenService"):Create(t, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In, -1), { Position = UDim2.fromScale(x, 0.72), BackgroundTransparency = 0.7 }):Play()
	end
end

local function setFace(life: Life, name: string)
	if life.shown == name then
		return
	end
	life.shown = name
	local face = life.face
	if face and face.Parent then
		local key = name
		if (Config :: any).FACES_V2 then
			key = if name == "Scared" then "Scared2" elseif name == "Cry" then "Sad" else name -- (v2: real wide eyes; tears on the sad face)
		end
		face.Image = (Faces :: any)[key] or (Faces :: any).Ouch
		tears(face, name == "Cry")
	end
end

-- R2 FACE_LIFE (docs/RAGDOLL_10.md; Config.FACE_LIFE): the calm face lives. Within FACE_NEAR studs of the camera:
-- while its talk bubble is up the mouth flaps between closed, open and wide at a syllable rhythm (from the line's
-- length); otherwise the pupils look toward what it looks at (life.lookTarget, else the camera when it faces it):
-- left, right, up, down or straight, with a small dead zone so they never flicker. Decal swaps only.
local FACE_NEAR = 40

-- R6 BODY_SOUND (docs/RAGDOLL_10.md; Config.BODY_SOUND): the sound of a body, only within SOUND_NEAR studs of the camera.
-- Footsteps on the gait's footfalls (soft plastic taps: the PSE body-fall thuds, short, quiet and pitched up; louder
-- when it runs); a cartoon "oof" when it is knocked over and a grunt when it gets up, PSE voices pitched per ragdoll
-- (0.9-1.1) and per persona (Scared higher, Hero lower). At most 4 sounds a second a body, a voice at most every 1.5 s.
-- The thud of a landing stays FxController's. One Sound per kind per body, made when first needed.
local SOUND_NEAR = 40
local VOICES = {
	ouch = "rbxassetid://9120416707", -- Video Game Effects 15 (SFX), Pro Sound Effects: fight vocals, getting hit
	getup = "rbxassetid://9118873681", -- Seahorse Whine 10 (SFX), Pro Sound Effects: a cartoon struggling groan
}
local STEP_IDS: { string } = (function()
	local ok, ids = pcall(function()
		return (require(Shared:WaitForChild("SoundManifest")) :: any).assetIds("land")
	end)
	return if ok and type(ids) == "table" and #ids > 0 then ids else { "rbxassetid://9113480917" }
end)()
local PERSONA_PITCH: { [string]: number } = { Scared = 1.12, Hero = 0.9, Chill = 0.95, Curious = 1.04 }
local function bodySound(life: Life, kind: string, volume: number)
	local cam = Workspace.CurrentCamera
	local pelvis = life.pelvis
	if not cam or not pelvis or (cam.CFrame.Position - pelvis.Position).Magnitude > SOUND_NEAR then
		return
	end
	local now = os.clock()
	local b: any = life
	local count = b.sndCount or 0
	if now - (b.sndWindow or 0) >= 1 then
		b.sndWindow = now
		count = 0
	end
	if count >= 4 then
		return
	end
	if kind ~= "step" then
		if now - (b.voiceAt or -math.huge) < 1.5 then
			return
		end
		b.voiceAt = now
	end
	b.sndCount = count + 1
	b.sounds = b.sounds or {}
	local snd: Sound? = b.sounds[kind]
	if not snd or not snd.Parent then
		local new = Instance.new("Sound")
		new.Name = "Body_" .. kind
		new.RollOffMode = Enum.RollOffMode.InverseTapered
		new.RollOffMinDistance = 6
		new.RollOffMaxDistance = SOUND_NEAR + 10
		new.SoundId = if kind == "step" then STEP_IDS[(math.floor(life.seed * 7) % #STEP_IDS) + 1] else VOICES[kind]
		new.Parent = if kind == "step" then pelvis else life.head
		b.sounds[kind] = new
		snd = new
	end
	local s = snd :: Sound
	local persona = life.model:GetAttribute("Persona")
	local voicePitch = (0.9 + (life.seed % 1) * 0.2) * (if type(persona) == "string" then PERSONA_PITCH[persona] or 1 else 1)
	s.Volume = volume
	s.PlaybackSpeed = if kind == "step" then 1.7 + math.random() * 0.25 else voicePitch
	s.TimePosition = 0
	s:Play()
end
local function faceLife(life: Life, now: number): string
	local head = life.head
	local cam = Workspace.CurrentCamera
	if not head or not cam or (cam.CFrame.Position - head.Position).Magnitude > FACE_NEAR then
		return "Neutral"
	end
	local line = life.line
	if line and line.Enabled and now < life.lineUntil then
		local text = life.lineText
		local n = if text then math.max(4, #text.Text) else 12
		local beat = math.floor((now + life.seed % 1) * (5 + (n % 4)))
		local k = beat % 4
		return if k == 0 then "LookC" elseif k == 2 then "TalkB" else "TalkA"
	end
	local target = life.lookTarget or cam.CFrame.Position
	local rel = head.CFrame:PointToObjectSpace(target)
	if rel.Magnitude < 0.5 or rel.Z > 0 then
		return "LookC" -- (behind it: it never looks back with its eyes)
	end
	local dir = rel.Unit
	if dir.X < -0.35 then
		return "LookL"
	elseif dir.X > 0.35 then
		return "LookR"
	elseif dir.Y > 0.3 then
		return "LookU"
	elseif dir.Y < -0.3 then
		return "LookD"
	end
	return "LookC"
end

local function releaseIdle(life: Life)
	if not life.idle then
		return
	end
	life.idle = false
	for _, name in IDLE_JOINTS do
		local joint = life.joints[name]
		if joint then
			joint.Transform = CFrame.identity
		end
	end
end

local function releaseGait(life: Life)
	if not life.gait then
		return
	end
	life.gait = false
	for _, name in GAIT_JOINTS do
		local joint = life.joints[name]
		if joint then
			joint.Transform = CFrame.identity
		end
	end
end

-- Which limbs carry a plaster (the server puts one on every broken limb).
local function readBroken(life: Life, now: number)
	if now - life.brokenAt < 0.3 then
		return
	end
	life.brokenAt = now
	local legs, arms = 0, 0
	local function side(name: string): number
		return if string.sub(name, 1, 5) == "Right" then 1 else -1
	end
	for _, name in LEG_LIMBS do
		local limb = life.model:FindFirstChild(name)
		if limb and limb:FindFirstChild("Plaster") then
			legs = if legs ~= 0 and legs ~= side(name) then 2 else (if legs == 2 then 2 else side(name))
		end
	end
	for _, name in ARM_LIMBS do
		local limb = life.model:FindFirstChild(name)
		if limb and limb:FindFirstChild("Plaster") then
			arms = if arms ~= 0 and arms ~= side(name) then 2 else (if arms == 2 then 2 else side(name))
		end
	end
	-- (V9-0ac fix round 2: a leg round a while ago limps it on too, on every screen: the server notes it
	-- on the body, LegShotLeft / LegShotRight.)
	if legs == 0 then
		local ok, shot = pcall(function()
			return (require(game:GetService("ReplicatedStorage").Shared.Ragdoll.ActiveRagdoll) :: any).legShotSide(life.model)
		end)
		if ok and type(shot) == "number" and shot ~= 0 then
			legs = shot
		end
	end
	life.brokenLeg = legs
	life.brokenArm = arms
	table.clear(life.loose)
	for side, names in LOOSE_LEG do
		if legs == side or legs == 2 then
			for _, name in names do
				life.loose[name] = true
			end
		end
	end
	for side, names in LOOSE_ARM do
		if arms == side or arms == 2 then
			for _, name in names do
				life.loose[name] = true
			end
		end
	end
end

-- Whatever the poses wrote, a broken limb's joints get no target: it hangs.
local function freeLoose(life: Life)
	for name in life.loose do
		local joint = life.joints[name]
		if joint and joint.Transform ~= CFrame.identity then
			joint.Transform = CFrame.identity
		end
	end
end

-- One arm broken: it hangs (its joint is loose), the other hand holds it.
local function clutch(life: Life, strength: number)
	local broken = life.brokenArm
	if broken ~= 1 and broken ~= -1 then
		return
	end
	local j = life.joints
	-- The healthy arm reaches across the chest to the broken one.
	local shoulder = if broken == 1 then j.LeftShoulder else j.RightShoulder
	local elbow = if broken == 1 then j.LeftElbow else j.RightElbow
	local across = if broken == 1 then 32 else -32 -- towards the other side (left arm: +Z is inward)
	if shoulder then
		shoulder.Transform = shoulder.Transform:Lerp(ang(48, 0, across), strength)
	end
	if elbow then
		elbow.Transform = elbow.Transform:Lerp(ang(100, 0, 0), strength)
	end
end

local function setJoint(life: Life, name: string, cf: CFrame)
	local joint = life.joints[name]
	if joint then
		joint.Transform = cf
	end
end

-- Walking, running away, limping and crawling, timed by how fast the body really moves.
-- F85 (owner: "fiks så ansigterne ikke drejer rundt når de løber"; Config.NO_HEAD_WHIP): the fleeing glance over the shoulder
-- used to SNAP between 0 and 55 degrees; now it eases toward its target and turns at most 230 degrees a second.
local function glanceBack(life: Life, now: number, dt: number): number
	local L = life :: any
	local want = if sin((now + life.seed) * 1.4) > 0.55 then 55 else 0
	if not (Config :: any).NO_HEAD_WHIP then
		return want
	end
	local cur = L.glance or 0
	local step = math.clamp(want - cur, -230 * dt, 230 * dt)
	cur += step
	cur = math.clamp(cur, 0, 55)
	L.glance = cur
	return cur
end

local function gaitPose(life: Life, state: string, now: number, dt: number)
	local position = life.pelvis.Position
	local moved = Vector3.new(position.X - life.lastPosition.X, 0, position.Z - life.lastPosition.Z).Magnitude
	life.lastPosition = position
	local speed = if dt > 0 then math.min(moved / dt, 30) else 0
	life.groundSpeed += (speed - life.groundSpeed) * (1 - math.exp(-8 * dt))
	local limp = state ~= "Crawling" and (life.brokenLeg == 1 or life.brokenLeg == -1)
	local stride = if state == "Crawling" then STRIDE.Crawling elseif limp then STRIDE.Limp else STRIDE[state] or STRIDE.Walking
	local phase0 = life.phase
	life.phase = (life.phase + life.groundSpeed * dt / stride) % 1
	if (Config :: any).BODY_SOUND and life.groundSpeed > 1 and (life.phase < phase0 or (phase0 < 0.5 and life.phase >= 0.5)) then
		bodySound(life, "step", 0.05 + math.min(life.groundSpeed, 16) * 0.006)
	end
	local p = life.phase * TAU
	local s, c = sin(p), cos(p)
	-- Barely moving (setting off, turning on the spot): the cycle fades in.
	local amount = math.clamp(life.groundSpeed / 2.5, 0, 1)
	life.gait = true

	if state == "Crawling" then
		-- Face down, arms reaching forward and pulling in turn, head up, legs trailing.
		setJoint(life, "RightShoulder", ang(125 + 45 * s * amount, 0, 14))
		setJoint(life, "LeftShoulder", ang(125 - 45 * s * amount, 0, -14))
		setJoint(life, "RightElbow", ang(20 + 35 * math.max(0, c) * amount, 0, 0))
		setJoint(life, "LeftElbow", ang(20 + 35 * math.max(0, -c) * amount, 0, 0))
		setJoint(life, "Neck", ang(38, 6 * s * amount, 0))
		setJoint(life, "Waist", ang(4, 0, 0))
		clutch(life, 1)
		return
	end

	local fleeing = state == "Fleeing"
	if limp then
		-- Hop on the good leg, swing the broken one along (it is loose), lean onto the good side,
		-- and keep a hand on the hurt leg.
		local bad = life.brokenLeg
		local good = -bad
		local goodHip = if good == 1 then "RightHip" else "LeftHip"
		local goodKnee = if good == 1 then "RightKnee" else "LeftKnee"
		setJoint(life, goodHip, ang(14 * s * amount, 0, 0))
		setJoint(life, goodKnee, ang(-(12 + 34 * math.max(0, -s)) * amount, 0, 0))
		local lean = 9 * good
		setJoint(life, "Waist", ang(-6 - 5 * math.max(0, s) * amount, 0, lean))
		setJoint(life, "Neck", ang(4, 0, -lean * 0.5))
		local badShoulder = if bad == 1 then "RightShoulder" else "LeftShoulder"
		local badElbow = if bad == 1 then "RightElbow" else "LeftElbow"
		local goodShoulder = if good == 1 then "RightShoulder" else "LeftShoulder"
		setJoint(life, badShoulder, ang(22, 0, if bad == 1 then -6 else 6)) -- hand on the hurt thigh
		setJoint(life, badElbow, ang(28, 0, 0))
		setJoint(life, goodShoulder, ang(10 + 10 * s * amount, 0, if good == 1 then 38 else -38)) -- out for balance
		clutch(life, 1)
		return
	end

	-- S1 SMOOTH MOTION (Config.SMOOTH_MOTION, Client/ClipGait): Roblox's real R15 walk and run clips, blended by the ground
	-- speed with the phase tied to the distance walked (no foot sliding), eased into the joints (never a snap). The limp,
	-- the crawl and the panic arms keep their own poses.
	if (Config :: any).SMOOTH_MOTION and ClipGait.ready() then
		local pu = life.model:GetAttribute("PanicUntil")
		local panicking = fleeing and type(pu) == "number" and pu > Workspace:GetServerTimeNow()
		if not (panicking and HANDS_UP) then
			local L = life :: any
			-- (F73: turning on the spot steps the feet round: the cycle also runs on the turn rate)
			local look = life.pelvis.CFrame.LookVector
			local yaw = math.atan2(look.X, look.Z)
			local dy = (yaw - (L.lastYaw or yaw) + math.pi) % (2 * math.pi) - math.pi
			L.lastYaw = yaw
			L.turnRate = (L.turnRate or 0) + ((if dt > 0 then math.abs(dy) / dt else 0) - (L.turnRate or 0)) * (1 - math.exp(-8 * dt))
			local turnSpeed = math.min(L.turnRate * 1.6, 5)
			amount = math.max(amount, math.clamp(turnSpeed / 2.5, 0, 1))
			if (Config :: any).TURN_STEP then
				-- (F73 step 2: hysteresis: the step cycle fades in above a drive of 0.6 and out only below 0.3 held 0.2 s,
				-- so it never flickers between walking and standing; eased, never a snap)
				local drive = life.groundSpeed + 1.4 * L.turnRate
				if drive > 0.6 then
					L.cycleOn = true
					L.cycleLow = nil
				elseif drive < 0.3 then
					L.cycleLow = L.cycleLow or now
					if now - L.cycleLow > 0.2 then
						L.cycleOn = false
					end
				end
				L.cycleW = (L.cycleW or 0) + ((if L.cycleOn then 1 else 0) - (L.cycleW or 0)) * (1 - math.exp(-10 * dt))
				amount = math.max(amount, math.clamp(drive / 2.5, 0, 1)) * L.cycleW
				if dy ~= 0 then
					L.turnSign = if dy > 0 then 1 else -1
				end
			end
			local speed = math.max(life.groundSpeed, turnSpeed, if fleeing then 12 * amount else 0)
			L.clipPhase = ClipGait.advance(L.clipPhase or 0, speed, dt)
			local pose = ClipGait.blend(speed, L.clipPhase)
			if pose then
				local ease = math.min(1, dt * 14)
				for jn, cf in pose do
					local joint = life.joints[jn]
					if joint and not life.loose[jn] then
						joint.Transform = joint.Transform:Lerp(CFrame.identity:Lerp(cf, amount), ease)
					end
				end
				if (Config :: any).TURN_STEP then
					-- (F73 step 1: a TURN pose while it turns with little ground speed: short steps, the knee lifting about
					-- 25 degrees, the stepping hip turned about 15 degrees into the turn, little swing; blended over 0.15 s)
					local turning = L.turnRate > 0.8 and life.groundSpeed < 1.5
					L.turnW = (L.turnW or 0) + ((if turning then 1 else 0) - (L.turnW or 0)) * math.min(1, dt / 0.15)
					local tw = L.turnW * amount
					if tw > 0.01 then
						local sp = sin(L.clipPhase * TAU)
						local sign = L.turnSign or 1
						for _, side in SIDES do
							local lift = math.max(0, if side == "Right" then sp else -sp)
							local hip, knee = life.joints[side .. "Hip"], life.joints[side .. "Knee"]
							if hip and not life.loose[side .. "Hip"] then
								hip.Transform = hip.Transform:Lerp(ang(12 * lift, 15 * sign * lift, 0), tw)
							end
							if knee and not life.loose[side .. "Knee"] then
								knee.Transform = knee.Transform:Lerp(ang(-25 * lift, 0, 0), tw)
							end
						end
					end
				end
				if fleeing then
					local back = glanceBack(life, now, dt) -- (F85: eased and rate-capped, never a 0/55 snap)
					local neck = life.joints.Neck
					if neck and not life.loose.Neck then
						neck.Transform = neck.Transform * ang(0, back * amount, 0)
					end
				end
				clutch(life, 1)
				return
			end
		end
	end
	-- (PHYSICS_DEEP step 3, Config.RUN_FORM: the probe found fast walkers (12-14 studs/s) running in the walk form,
	-- upright with straight arms (lean 1 deg, elbows 17); from 9 studs/s on it runs: a bouncy jog, arms bent and pumping,
	-- a forward lean and a higher knee lift. Fleeing keeps its glance back and its panic arms.)
	local runs = fleeing or ((Config :: any).RUN_FORM and life.groundSpeed > 9)
	local swing = (if runs then 42 else 22) * amount
	local knee = if runs then 62 else 34
	setJoint(life, "RightHip", ang(swing * s, 0, 0))
	setJoint(life, "LeftHip", ang(-swing * s, 0, 0))
	setJoint(life, "RightKnee", ang(-(6 + knee * math.max(0, c)) * amount, 0, 0))
	setJoint(life, "LeftKnee", ang(-(6 + knee * math.max(0, -c)) * amount, 0, 0))
	-- (A2, owner 29 Nov "they run over the ground": a swung leg is shorter in height, so with the hips held at the standing
	-- height both feet left the ground on a run; the body now sinks by what the swing takes off (applied in step, GAIT_PLANT).)
	;(life :: any).dropWant = 1 - math.cos(math.rad(math.abs(swing * s)))
	local panicUntil = life.model:GetAttribute("PanicUntil")
	local panic = fleeing and type(panicUntil) == "number" and panicUntil > Workspace:GetServerTimeNow()
	if panic and HANDS_UP then
		-- A headless chicken (10 Nov 2026): both arms up over the head, flailing out of step.
		local f = (now + life.seed) * 11
		setJoint(life, "RightShoulder", ang(150 + 30 * sin(f), 0, 25 + 20 * cos(f * 1.3)))
		setJoint(life, "LeftShoulder", ang(150 + 30 * sin(f + 2.1), 0, -25 - 20 * cos(f * 1.1)))
		setJoint(life, "RightElbow", ang(30 + 25 * sin(f * 1.7), 0, 0))
		setJoint(life, "LeftElbow", ang(30 + 25 * cos(f * 1.5), 0, 0))
	else
		setJoint(life, "RightShoulder", ang(-swing * 0.9 * s, 0, 7))
		setJoint(life, "LeftShoulder", ang(swing * 0.9 * s, 0, -7))
		local elbow = if runs then 85 else 14
		setJoint(life, "RightElbow", ang(elbow + 8 * c * amount, 0, 0))
		setJoint(life, "LeftElbow", ang(elbow - 8 * c * amount, 0, 0))
	end
	local lean = if runs then -12 else -3
	setJoint(life, "Waist", ang(lean * amount, 0, 0))
	if fleeing then
		-- Glances back over its shoulder at whoever it runs from.
		local back = glanceBack(life, now, dt) -- (F85: eased and rate-capped, never a 0/55 snap)
		setJoint(life, "Neck", ang(-lean * 0.6, back, 0))
	else
		setJoint(life, "Neck", ang(-lean * 0.5, 0, 0))
	end
	clutch(life, 1)
end

-- On the move it turns its head to a bang too (as far as a head turns; the legs keep going).
local function updateGait(life: Life, state: string, now: number, dt: number)
	gaitPose(life, state, now, dt)
	local since = now - life.noiseAt
	local at = life.noisePos
	if since >= 0 and since < NOISE_LOOK and at and not life.loose.Neck then
		local offset = at - life.head.Position
		if offset.Magnitude > 0.5 then
			local dir = life.chest.CFrame:VectorToObjectSpace(offset.Unit)
			local raw = deg(math.atan2(-dir.X, -dir.Z))
			local yaw = math.clamp(deg(math.atan2(-dir.X, -dir.Z)), -75, 75)
			local pitch = math.clamp(deg(math.asin(math.clamp(dir.Y, -1, 1))), -MAX_PITCH_DOWN, MAX_PITCH_UP)
			-- (Eased in and out over the look, so it does not snap.)
			local k = math.clamp(math.min(since, NOISE_LOOK - since) / 0.25, 0, 1)
			-- (F85: no look behind (the atan2 flips sign there and the clamp whipped the head across), none while running)
			local skip = (Config :: any).NO_HEAD_WHIP and (math.abs(raw) > 100 or life.groundSpeed > 9)
			if not skip then
				setJoint(life, "Neck", ang(pitch * k, yaw * k, 0))
			end
		end
	end
end

local function makeStars(life: Life): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "DizzyStars"
	gui.Adornee = life.head
	gui.Size = UDim2.new(3.4, 0, 1.7, 0)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 1.1, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 140
	gui.ResetOnSpawn = false
	gui.Enabled = false
	for i = 1, 3 do
		local img = Instance.new("ImageLabel")
		img.Name = "Star" .. i
		img.BackgroundTransparency = 1
		img.Image = Assets.Star
		img.AnchorPoint = Vector2.new(0.5, 0.5)
		img.Size = UDim2.fromScale(0.28, 0.56)
		img.Parent = gui
		table.insert(life.starImages, img)
	end
	gui.Parent = life.head
	life.stars = gui
	return gui
end

local function updateStars(life: Life, now: number)
	local visible = STARS and now < life.starsUntil and life.model:GetAttribute("MachineHidden") ~= true -- (0.37.7: not over the pancake in the press)
	local gui = life.stars
	if not visible then
		if gui then
			gui.Enabled = false
		end
		return
	end
	gui = gui or makeStars(life)
	assert(gui)
	gui.Enabled = true
	-- Fade in over the first moment and out over the last 0.4 s.
	local fade = math.clamp((life.starsUntil - now) / 0.4, 0, 1)
	local spin = (now + life.seed) * 3.6
	for i, img in life.starImages do
		local a = spin + (i - 1) * TAU / 3
		local front = sin(a) -- +1 nearest the camera side of the orbit
		local scale = 0.78 + 0.22 * front
		img.Position = UDim2.fromScale(0.5 + 0.36 * cos(a), 0.55 + 0.2 * front)
		img.Size = UDim2.fromScale(0.28 * scale, 0.56 * scale)
		img.ZIndex = if front > 0 then 2 else 1
		img.Rotation = (now * 160 + i * 40) % 360
		img.ImageTransparency = 1 - fade
	end
end

local function pickLookTarget(life: Life): Vector3?
	local best: Vector3? = nil
	local bestDistance = LOOK_RANGE
	local from = life.head.Position
	for _, p in Players:GetPlayers() do
		local character = p.Character
		local head = character and character:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			local d = (head.Position - from).Magnitude
			if d < bestDistance then
				best, bestDistance = head.Position, d
			end
		end
	end
	return best
end

-- A timed mood the server set on a person (LaughUntil, AngryUntil): still on?
local function moodOn(model: Model, attribute: string): boolean
	local untilTime = model:GetAttribute(attribute)
	return type(untilTime) == "number" and untilTime > Workspace:GetServerTimeNow()
end

local function updateIdle(life: Life, now: number, dt: number)
	local t = now + life.seed
	-- Who to look at: the nearest person, re-picked a few times a second; else a slow glance around.
	if now >= life.lookPickAt then
		life.lookPickAt = now + 0.25
		life.lookTarget = pickLookTarget(life)
		-- A gun held out close by (round 3, M3): eyes on it; all but the brave put their hands up.
		local seen, _, _, raised = GunThreat.near(life.head.Position, GunThreat.SCARE_REACH)
		if seen then
			life.threat = seen
			life.threatRaised = raised
			life.threatAt = now
			-- (A gun that fires starts the fright over.)
			if raised or not life.threatSince then
				life.threatSince = now
			end
		elseif life.threat and now - life.threatAt <= THREAT_GRACE then
			-- (Out of the aim for a moment -- the holder's facing jitters at the edge: still there,
			-- no snapping, and getting used to it carries on.)
		else
			life.threat = nil
			life.threatRaised = false
			life.threatSince = nil
		end
	end
	local wantYaw, wantPitch = 22 * sin(t * 0.21), 4 * sin(t * 0.17)
	local target = life.lookTarget
	local chatting = life.model:GetAttribute("Chatting")
	local greeting = moodOn(life.model, "GreetUntil")
	-- A bang it heard a moment ago: it looks there, whatever else (even right behind it).
	local sinceNoise = now - life.noiseAt
	local hearing = sinceNoise >= 0 and sinceNoise < NOISE_LOOK and life.noisePos ~= nil
	-- An idle gesture now and then (not while talking, greeting or looking at a bang).
	local busy = type(chatting) == "number" or greeting or hearing or life.threat ~= nil or moodOn(life.model, "LaughUntil")
		or moodOn(life.model, "AngryUntil") or life.model:GetAttribute("Dozing") == true
	if life.gesture and (busy or now >= life.gestureAt + life.gestureLength) then
		life.gesture = nil
		life.nextGestureAt = now + rng:NextNumber(GESTURE_GAP_MIN, GESTURE_GAP_MAX)
	elseif not life.gesture and not busy and now >= life.nextGestureAt then
		local pick = GESTURES[rng:NextInteger(1, #GESTURES)]
		local persona = life.model:GetAttribute("Persona")
		local own = if (Config :: any).PERSONA_IDLE and type(persona) == "string" then PERSONA_GESTURES[persona] else nil
		if own and rng:NextNumber() < 0.45 then
			pick = own[rng:NextInteger(1, #own)]
		end
		if (Config :: any).IDLE_LIFE2 and rng:NextNumber() < 0.5 then
			local w = life.model:GetAttribute("Wounds")
			if (type(w) == "string" and w ~= "") or life.model:GetAttribute("BoneStages") ~= nil then
				pick = "HoldSide"
			end
		end
		if pick == (life :: any).lastGesture then
			pick = GESTURES[(table.find(GESTURES, pick) or 0) % #GESTURES + 1] -- (never the same twice in a row; HoldSide is not in the list)
		end
		(life :: any).lastGesture = pick
		life.gesture = pick
		life.gestureAt = now
		life.gestureLength = if pick == "TieShoe" then rng:NextNumber(4.2, 5.4) else rng:NextNumber(2.2, 3.4)
	end
	-- How far into its gesture (eased in and out, 0..1..0).
	local g = 0
	if life.gesture then
		local u = math.clamp((now - life.gestureAt) / life.gestureLength, 0, 1)
		g = math.clamp(math.min(u, 1 - u) * 4, 0, 1)
		g = g * g * (3 - 2 * g)
		if life.gesture == "LookAround" then
			wantYaw = 65 * sin(u * TAU)
			wantPitch = 3
			target = nil
		elseif life.gesture == "Watch" then
			target = nil
		end
	end
	if type(chatting) == "number" or greeting then
		-- Talking to someone (or saying hi): look at them (they stand where this one faces), not at
		-- passers-by.
		local partner = life.model:GetAttribute("HomeLook")
		if typeof(partner) == "Vector3" then
			target = Vector3.new(partner.X, life.head.Position.Y, partner.Z)
		end
	end
	local wide = false
	local threat = life.threat
	-- Hands up: all but the brave, while the gun is new to it or has just fired; one saying hi
	-- keeps waving unless the gun just fired (M3 fix 1).
	local handsUp = HANDS_UP and threat ~= nil and life.model:GetAttribute("Personality") ~= "Brave"
		and (life.threatRaised or now - (life.threatSince or now) < GunThreat.CALM_AFTER)
		and not (greeting and not life.threatRaised)
	-- (F76: a police siren close by: hands up for 2 s at a time, VehicleService sets HandsUpUntil)
	local sirenUntil = life.model:GetAttribute("HandsUpUntil")
	if type(sirenUntil) == "number" and Workspace:GetServerTimeNow() < sirenUntil then
		handsUp = true
	end
	if threat then
		target = threat
		wide = true
	end
	if hearing then
		target = life.noisePos
		wide = true
	end
	if target then
		local offset = target - life.head.Position
		if offset.Magnitude > 0.5 then
			local dir = life.chest.CFrame:VectorToObjectSpace(offset.Unit)
			local yaw = deg(math.atan2(-dir.X, -dir.Z))
			if wide then
				-- A bang: it turns as far as it can, the chest taking half of it.
				wantYaw = math.clamp(yaw, -150, 150)
				wantPitch = math.clamp(deg(math.asin(math.clamp(dir.Y, -1, 1))), -MAX_PITCH_DOWN, MAX_PITCH_UP)
			elseif math.abs(yaw) <= 115 then -- not behind: turn to look; behind: keep glancing around
				wantYaw = math.clamp(yaw, -MAX_YAW, MAX_YAW)
				wantPitch = math.clamp(deg(math.asin(math.clamp(dir.Y, -1, 1))), -MAX_PITCH_DOWN, MAX_PITCH_UP)
			end
		end
	end
	local k = 1 - math.exp(-(if hearing then LOOK_SMOOTH * 2.2 else LOOK_SMOOTH) * dt)
	life.yaw += (wantYaw - life.yaw) * k
	life.pitch += (wantPitch - life.pitch) * k

	local breathe = sin(t * TAU * 0.27)
	local j = life.joints
	life.idle = true
	-- The chest takes a quarter of the turn so it reads as the whole body paying attention (half of
	-- a big one); the head the rest, never more than it can.
	local waistYaw = life.yaw * (if math.abs(life.yaw) > MAX_YAW then 0.5 else 0.25)
	local neckYaw = math.clamp(life.yaw - waistYaw, -75, 75)
	-- The start it gives at a bang: shoulders up, a jolt back.
	local jolt = if hearing and sinceNoise < NOISE_START then sin(sinceNoise / NOISE_START * math.pi) else 0
	if j.Waist then
		j.Waist.Transform = ang(1.3 * breathe - 5 * jolt, 0, 0) -- (23 Nov 2026, owner: the upper body never turns apart from the legs)
	end
	if j.Neck then
		j.Neck.Transform = ang(life.pitch - 1 * breathe + 4 * jolt, neckYaw, 0)
	end
	-- (PHYSICS_DEEP 2e: the v6 mesh hangs its arms about 14 degrees out already; its idle brings them 5 in, for the
	-- relaxed 8-10 degrees of a real standing person, just clear of the thick thighs. Other bodies keep 5 out.)
	local armZ = if life.model:GetAttribute("BodyV6") == true then -5 else 5
	if j.RightShoulder then
		j.RightShoulder.Transform = ang(3 + 1.5 * breathe, 0, armZ + 1.2 * breathe)
	end
	if j.LeftShoulder then
		j.LeftShoulder.Transform = ang(3 + 1.5 * breathe, 0, -armZ - 1.2 * breathe)
	end
	if j.RightElbow then
		j.RightElbow.Transform = ang(10 + 3 * sin(t * 0.6), 0, 0)
	end
	if type(chatting) == "number" and DummyLife.speaking(chatting) then
		-- Its turn: the hands go as it talks, the head nods along.
		local g = sin(t * 5.3)
		if j.RightShoulder and not life.loose.RightShoulder then
			j.RightShoulder.Transform = ang(35 + 18 * g, 0, 12 + 6 * sin(t * 3.1))
		end
		if j.RightElbow and not life.loose.RightElbow then
			j.RightElbow.Transform = ang(55 + 20 * sin(t * 4.1), 0, 0)
		end
		if j.LeftShoulder and not life.loose.LeftShoulder then
			j.LeftShoulder.Transform = ang(22 + 14 * sin(t * 4.4 + 1.7), 0, -10)
		end
		if j.Neck then
			j.Neck.Transform = j.Neck.Transform * ang(5 * sin(t * 6.2), 0, 0)
		end
	end
	if j.LeftElbow then
		j.LeftElbow.Transform = ang(10 + 3 * sin(t * 0.6 + 1.3), 0, 0)
	end
	-- S1 idle weight shift (Config.IDLE_WEIGHT_SHIFT): a real person never stands on both legs evenly. Every few seconds
	-- the weight drifts onto one leg (that hip rolls out a little, the other knee unlocks), the waist leans back over it.
	-- A slow smooth wave (period 7-11 s per body), never a snap.
	if (Config :: any).IDLE_WEIGHT_SHIFT ~= false and not life.loose.RightHip and not life.loose.LeftHip then
		local wave = sin(t * TAU / (7 + (life.seed % 4)))
		local shift = wave * wave * wave -- (lingers on each leg, crosses quickly)
		local onRight = math.max(0, shift)
		local onLeft = math.max(0, -shift)
		if j.RightHip then
			j.RightHip.Transform = ang(2 * onLeft, 0, -3 * onRight)
		end
		if j.LeftHip then
			j.LeftHip.Transform = ang(2 * onRight, 0, 3 * onLeft)
		end
		if j.RightKnee and not life.loose.RightKnee then
			j.RightKnee.Transform = ang(-7 * onLeft, 0, 0)
		end
		if j.LeftKnee and not life.loose.LeftKnee then
			j.LeftKnee.Transform = ang(-7 * onRight, 0, 0)
		end
		if j.Waist then
			j.Waist.Transform = j.Waist.Transform * ang(0, 0, 2.5 * shift)
		end
	end
	-- Hands up at a gun: both arms raised, elbows bent, a nervous tremble.
	life.handsUp = handsUp
	-- (Eased up and down over about HANDS_EASE: never a snap.)
	life.handsW = math.clamp(life.handsW + (if handsUp then dt else -dt) / HANDS_EASE, 0, 1)
	if life.handsW > 0 then
		local w = life.handsW * life.handsW * (3 - 2 * life.handsW)
		local shake = 2 * sin(t * 17)
		for _, side in SIDES do
			local sign = if side == "Right" then 1 else -1
			local shoulder, elbow = j[side .. "Shoulder"], j[side .. "Elbow"]
			if shoulder and not life.loose[side .. "Shoulder"] then
				shoulder.Transform = shoulder.Transform:Lerp(ang(160 + shake, 0, 28 * sign), w)
			end
			if elbow and not life.loose[side .. "Elbow"] then
				elbow.Transform = elbow.Transform:Lerp(ang(55 + shake, 0, 0), w)
			end
		end
	end
	local model = life.model
	local free = function(name: string): boolean
		return j[name] ~= nil and not life.loose[name]
	end
	if jolt > 0 and not handsUp then -- (hands up stay up at a bang)
		if free("RightShoulder") then
			j.RightShoulder.Transform = ang(8 * jolt, 0, 5 + 14 * jolt)
		end
		if free("LeftShoulder") then
			j.LeftShoulder.Transform = ang(8 * jolt, 0, -5 - 14 * jolt)
		end
	end
	-- Saying hi: a big wave, the arm over its head.
	if greeting and not handsUp then
		if free("RightShoulder") then
			j.RightShoulder.Transform = ang(20, 0, 150 + 22 * sin(t * 9))
		end
		if free("RightElbow") then
			j.RightElbow.Transform = ang(25 + 20 * sin(t * 9 + 0.6), 0, 0)
		end
	end
	-- The idle gestures (blended in and out by g).
	local gesture = life.gesture
	local function blend(name: string, cf: CFrame)
		local joint = j[name]
		if joint and not life.loose[name] then
			joint.Transform = joint.Transform:Lerp(cf, g)
		end
	end
	if gesture == "Stretch" then
		blend("RightShoulder", ang(170, 0, 12))
		blend("LeftShoulder", ang(170, 0, -12))
		blend("RightElbow", ang(15, 0, 0))
		blend("LeftElbow", ang(15, 0, 0))
		blend("Waist", ang(-8, 0, 0))
		blend("Neck", ang(14, neckYaw, 0))
	elseif gesture == "Scratch" then
		-- A hand behind the head, scratching; the head tilts.
		local s = 6 * sin(t * 16)
		blend("RightShoulder", ang(130, 0, 40 + s))
		blend("RightElbow", ang(120, 0, 0))
		blend("Neck", ang(-6, neckYaw * 0.5, 12))
	elseif gesture == "Watch" then
		-- The left wrist up in front, a look down at it.
		blend("LeftShoulder", ang(55, 0, -22))
		blend("LeftElbow", ang(100, 0, 0))
		blend("Neck", ang(-26, 18, 0))
	elseif gesture == "Arms" then
		-- Arms folded across the chest.
		blend("RightShoulder", ang(45, 0, -30))
		blend("LeftShoulder", ang(45, 0, 30))
		blend("RightElbow", ang(105, 0, 0))
		blend("LeftElbow", ang(105, 0, 0))
	elseif gesture == "Shrug" then
		local s = math.max(0, sin((now - life.gestureAt) * 5))
		blend("RightShoulder", ang(25, 0, 12 + 18 * s))
		blend("LeftShoulder", ang(25, 0, -12 - 18 * s))
		blend("RightElbow", ang(70, 0, 0))
		blend("LeftElbow", ang(70, 0, 0))
		blend("Neck", ang(4, neckYaw, 8 * s))
	elseif gesture == "Hips" then
		-- (11 IDLE LIFE) hands on the hips
		blend("RightShoulder", ang(-12, 0, 42))
		blend("LeftShoulder", ang(-12, 0, -42))
		blend("RightElbow", ang(95, 0, 0))
		blend("LeftElbow", ang(95, 0, 0))
	elseif gesture == "NeckRoll" then
		-- rolls its neck round and lifts the shoulders
		local u = (now - life.gestureAt) * 2.2
		blend("Neck", ang(14 * math.sin(u), 0, 22 * math.cos(u)))
		blend("RightShoulder", ang(4, 0, 8 + 6 * math.max(0, math.sin(u * 2))))
		blend("LeftShoulder", ang(4, 0, -8 - 6 * math.max(0, math.sin(u * 2))))
	elseif gesture == "RubEyes" then
		-- rubs its eyes with one hand
		local r = 5 * sin(t * 12)
		blend("RightShoulder", ang(118 + r, 0, -18))
		blend("RightElbow", ang(128, 0, 0))
		blend("Neck", ang(-10, 0, 0))
	elseif gesture == "Nails" then
		-- looks at its fingernails
		blend("LeftShoulder", ang(62, 0, -12))
		blend("LeftElbow", ang(112, 0, 0))
		blend("Neck", ang(-24, 14, 0))
	elseif gesture == "Sneeze" then
		-- a sneeze: the build-up, then a sharp jerk forward at the middle
		local u = math.clamp((now - life.gestureAt) / life.gestureLength, 0, 1)
		local jerk = if u > 0.45 and u < 0.6 then math.sin((u - 0.45) / 0.15 * math.pi) else 0
		local build = if u <= 0.45 then u / 0.45 else 0
		blend("Waist", ang(-4 * build + 14 * jerk, 0, 0))
		blend("Neck", ang(10 * build - 22 * jerk, 0, 0))
		blend("RightShoulder", ang(70, 0, -20))
		blend("RightElbow", ang(115, 0, 0))
	elseif gesture == "Wave" then
		-- waves at whoever is near (the look target) or just waves
		blend("RightShoulder", ang(20, 0, 145 + 20 * sin(t * 9)))
		blend("RightElbow", ang(25 + 20 * sin(t * 9 + 0.6), 0, 0))
	elseif gesture == "FootTap" then
		-- (11 part 2) taps its right foot, impatient
		local tap = math.max(0, sin(t * 11))
		blend("RightHip", ang(-6 * tap, 0, 0)) -- (hip and knee only: the idle joints, reset when it walks)
		blend("RightKnee", ang(-12 * tap, 0, 0))
	elseif gesture == "Pebble" then
		-- (11 part 2) one kick at a pebble in the middle, a look down after it
		local u = math.clamp((now - life.gestureAt) / life.gestureLength, 0, 1)
		local kick = if u > 0.35 and u < 0.6 then math.sin((u - 0.35) / 0.25 * math.pi) else 0
		blend("RightHip", ang(-38 * kick, 0, 0))
		blend("RightKnee", ang(-20 * kick, 0, 0))
		blend("Neck", ang(-26, neckYaw * 0.2, 0))
	elseif gesture == "HoldSide" then
		-- (11 part 2) hurt: a hand pressed to its side, leaning a little, a wince now and then
		local wince = math.max(0, sin(t * 1.7)) ^ 6
		blend("RightShoulder", ang(28, 0, -8))
		blend("RightElbow", ang(95, 0, 0))
		blend("Waist", if UPRIGHT_POSES then ang(-6 - 6 * wince, 0, -6) else ang(8 + 6 * wince, 0, -6))
		blend("Neck", ang(-8 - 8 * wince, neckYaw * 0.3, 0))
	elseif gesture == "TieShoe" then
		local f = 9 * sin(t * 9)
		blend("Waist", ang(-52, 0, 0))
		blend("Neck", ang(-18, 0, 0))
		blend("RightHip", ang(24, 0, 0))
		blend("RightKnee", ang(-38, 0, 0))
		blend("LeftKnee", ang(-12, 0, 0))
		blend("RightShoulder", ang(62 + f * 0.4, 0, -8))
		blend("LeftShoulder", ang(58 - f * 0.4, 0, 10))
		blend("RightElbow", ang(28 + f, 0, 0))
		blend("LeftElbow", ang(30 - f, 0, 0))
	elseif gesture == "Knuckles" then
		-- cracks its knuckles: hands together in front, a little push
		local push = 6 * math.max(0, sin(t * 7))
		blend("RightShoulder", ang(55 + push, 0, -26))
		blend("LeftShoulder", ang(55 + push, 0, 26))
		blend("RightElbow", ang(100, 0, 0))
		blend("LeftElbow", ang(100, 0, 0))
		blend("Neck", ang(-12, neckYaw * 0.3, 0))
	elseif gesture == "Flex" then
		-- R5 HERO: both arms up, elbows bent, a proud little pump
		local pump = 8 * math.max(0, sin(t * 6))
		blend("RightShoulder", ang(20, 0, 95 + pump))
		blend("LeftShoulder", ang(20, 0, -95 - pump))
		blend("RightElbow", ang(100 + pump, 0, 0))
		blend("LeftElbow", ang(100 + pump, 0, 0))
		blend("Waist", ang(-6, 0, 0))
		blend("Neck", ang(8, neckYaw * 0.4, 0))
	elseif gesture == "PointAt" then
		-- R5 CURIOUS: points at something off to the side and looks along the arm
		local side = if life.seed % 2 < 1 then 1 else -1
		blend(if side > 0 then "RightShoulder" else "LeftShoulder", ang(80, 0, side * 35))
		blend(if side > 0 then "RightElbow" else "LeftElbow", ang(8, 0, 0))
		blend("Waist", ang(0, side * -12, 0))
		blend("Neck", ang(4, side * -32, 0))
	elseif gesture == "LookBack" then
		-- R5 SCARED: a quick nervous look back over the shoulder, hunched
		local twitch = 4 * sin(t * 13)
		blend("Waist", ang(if UPRIGHT_POSES then -6 else 10, 38 + twitch, 0))
		blend("Neck", ang(-4, 46 + twitch, 0))
		blend("RightShoulder", ang(25, 0, -12))
		blend("LeftShoulder", ang(25, 0, 12))
		blend("RightElbow", ang(70, 0, 0))
		blend("LeftElbow", ang(70, 0, 0))
	elseif gesture == "Yawn" then
		-- R5 CHILL: a big slow yawn, arms wide and up, the head back
		local wave = sin(t * 2.2) * 6
		blend("RightShoulder", ang(150, 0, 35 + wave))
		blend("LeftShoulder", ang(150, 0, -35 - wave))
		blend("RightElbow", ang(35, 0, 0))
		blend("LeftElbow", ang(35, 0, 0))
		blend("Waist", ang(-10, 0, 0))
		blend("Neck", ang(26, 0, 0))
	end
	-- Personalities (CrowdService): a laugh, a shaken fist, a doze, a clown's little dance.
	if moodOn(model, "LaughUntil") then
		-- Bent over laughing, a hand on the belly, shaking.
		local shake = sin(t * 22)
		if j.Waist then
			j.Waist.Transform = ang(14 + 4 * shake, 0, 0)
		end
		if j.Neck then
			j.Neck.Transform = ang(-18 + 6 * shake, life.yaw * 0.5, 0)
		end
		if free("RightShoulder") then
			j.RightShoulder.Transform = ang(30, 0, 25)
		end
		if free("RightElbow") then
			j.RightElbow.Transform = ang(80, 0, 0)
		end
	elseif moodOn(model, "AngryUntil") then
		-- A fist up, shaking at whatever it was.
		if free("RightShoulder") then
			j.RightShoulder.Transform = ang(150 + 12 * sin(t * 14), 0, 10)
		end
		if free("RightElbow") then
			j.RightElbow.Transform = ang(40 + 10 * sin(t * 14), 0, 0)
		end
		if j.Neck then
			j.Neck.Transform = j.Neck.Transform * ang(6 * sin(t * 7), 0, 0)
		end
	elseif model:GetAttribute("Dozing") == true then
		-- Nodding off: the head drops and sways, the arms hang.
		if j.Neck then
			j.Neck.Transform = ang(-28 + 4 * sin(t * 0.9), 6 * sin(t * 0.4), 0)
		end
		if j.Waist then
			j.Waist.Transform = ang(4 + 2 * sin(t * 0.9), 0, 3 * sin(t * 0.45))
		end
	elseif model:GetAttribute("Personality") == "Clown" and type(chatting) ~= "number" then
		-- A clown never just stands there.
		local beat = sin(t * TAU * 1.1)
		if j.Waist then
			j.Waist.Transform = ang(0, 14 * beat, 6 * beat)
		end
		if free("RightShoulder") then
			j.RightShoulder.Transform = ang(120 + 30 * beat, 0, 30)
		end
		if free("LeftShoulder") then
			j.LeftShoulder.Transform = ang(120 - 30 * beat, 0, -30)
		end
	end
end

local function expressionFor(life: Life, now: number): string
	local model = life.model
	local state = life.state
	-- Row 6 (Config.FACES_V2): the new v2 faces (art/faces/v2/make_faces.py): X eyes when dead, pain when crawling or
	-- walking on a broken leg, angry when angry, worried getting up and walking back, sad with a broken bone, relieved
	-- when cheering, hugging or relieved, scared with real wide eyes.
	local v2 = (Config :: any).FACES_V2 == true
	-- Dead (round 3, M2 fix 2): eyes shut, no stars (out cold has the stars).
	if model:GetAttribute("Vital") == "Dead" then
		return if v2 then "Dead" else "Blink"
	end
	if model:GetAttribute("Frozen") == true or state == "Frozen" then
		return "Scared"
	end
	if state == "Out" then
		return "Dizzy" -- out cold
	elseif state == "Fleeing" then
		return "Scared"
	elseif state == "Crawling" then
		return if v2 then "Pain" else "Ouch"
	elseif state == "Walking" then
		if life.brokenLeg ~= 0 then
			return if v2 then "Pain" else "Ouch"
		end
		-- On its way to say hi or to chat: friendly; walking home after a knock: grumpy.
		return if model:GetAttribute("Paper") == true or moodOn(model, "GreetUntil") or type(model:GetAttribute("Chatting")) == "number" then "Neutral" elseif v2 then "Worried" else "Grumpy"
	end
	if state == "Ragdoll" then
		if model:GetAttribute("Held") == true or life.airborne then
			return "Scared"
		end
		if now < life.ouchUntil then
			return "Ouch"
		end
		return "Dizzy"
	elseif state == "Flinch" or state == "Stumble" or state == "Recovering" then
		return "Ouch"
	elseif state == "GettingUp" then
		return if v2 then "Worried" else "Grumpy"
	end
	-- Standing
	local temper = model:GetAttribute("Mood")
	if temper == "Angry" or temper == "Box" then
		return if v2 then "Angry" else "Grumpy"
	elseif temper == "Rage" then
		return if v2 then "Angry" else "Grumpy"
	elseif temper == "Mourn" or temper == "Despair" or temper == "Sky" or temper == "CPRSlam" then
		return if (Config :: any).FACE_TEARS and temper ~= "CPRSlam" then "Cry" else "Ouch"
	elseif v2 and (temper == "Cheer" or temper == "Relief" or temper == "Hug") then
		return "Relieved"
	elseif temper == "Sit" or temper == "Cheer" or temper == "Relief" or temper == "Hug" then
		return "Neutral"
	elseif type(temper) == "string" then
		return "Scared"
	end
	if life.handsUp then
		return "Scared"
	elseif life.threat and model:GetAttribute("Personality") == "Brave" then
		return "Grumpy"
	end
	if moodOn(model, "AngryUntil") then
		return if v2 then "Angry" else "Grumpy"
	elseif model:GetAttribute("Dozing") == true then
		return "Blink" -- eyes shut
	end
	if life.previous == "GettingUp" and now - life.stateSince < GRUMPY_AFTER_GETUP then
		return "Grumpy"
	end
	local broken = model:GetAttribute("Broken")
	if type(broken) == "number" and broken > 0 then
		return if v2 then "Sad" else "Grumpy"
	end
	return "Neutral"
end

-- Whose turn it is in a chat: the two take turns (1 and 2) on the server's clock, so both screens
-- and both people agree.
function DummyLife.speaking(turn: number): boolean
	return math.floor(Workspace:GetServerTimeNow() / TALK_TURN) % 2 == turn - 1
end

-- The bubble over the head: "..." while talking (now and then a laugh), a red "!" in a panic.
local function updateBubble(life: Life, now: number, near: boolean)
	local model = life.model
	local kind: string? = nil
	if near then
		local chatting = model:GetAttribute("Chatting")
		local panicUntil = model:GetAttribute("PanicUntil")
		local upright = life.state == "Standing" or life.state == "Walking"
		-- A coward running from a gun (looked at once as it sets off, standing or walking).
		if life.state == "Fleeing" and life.gunFleeFor ~= life.stateSince then
			life.gunFleeFor = life.stateSince
			life.gunFlee = now - life.threatAt < 3 or GunThreat.cowardRunsFrom(life.head.Position) ~= nil
		end
		local fromGun = life.state == "Fleeing" and life.gunFlee
		if fromGun or type(panicUntil) == "number" and panicUntil > Workspace:GetServerTimeNow() and (life.state == "Fleeing" or upright) then
			-- A grumpy one shouts instead of shrieking.
			kind = if model:GetAttribute("Personality") == "Grumpy" then "Angry" else "Panic"
		elseif life.state == "Standing" and moodOn(model, "GreetUntil") and not life.handsUp then
			kind = "Hi"
		elseif upright and moodOn(model, "AngryUntil") then
			kind = "Angry"
		elseif upright and moodOn(model, "LaughUntil") then
			kind = "Laugh"
		elseif life.state == "Standing" and model:GetAttribute("Dozing") == true then
			kind = "Doze"
		elseif upright and model:GetAttribute("Chicken") == true and math.floor(now + life.seed) % 3 == 0 then
			kind = "Bawk" -- a chicken (the Chicken Spell) clucks now and then
		elseif type(chatting) == "number" and life.state == "Standing" and DummyLife.speaking(chatting) then
			-- Every third turn is a laugh.
			local turnIndex = math.floor(Workspace:GetServerTimeNow() / TALK_TURN)
			kind = if (turnIndex + math.floor(life.seed)) % 3 == 0 then "Laugh" else "Talk"
		end
	end
	local gui = life.bubble
	if not kind then
		if gui and gui.Enabled then
			gui.Enabled = false
		end
		life.bubbleKind = nil
		return
	end
	if not gui then
		local g = Instance.new("BillboardGui")
		g.Name = "Bubble"
		g.Adornee = life.head
		g.Size = UDim2.fromOffset(BUBBLE_SIZE.X, BUBBLE_SIZE.Y)
		g.StudsOffsetWorldSpace = Vector3.new(0, BUBBLE_OFFSET, 0)
		g.LightInfluence = 0
		g.MaxDistance = BUBBLE_DISTANCE
		g.ResetOnSpawn = false
		local back = Instance.new("Frame")
		back.Name = "Back"
		back.Size = UDim2.fromScale(1, 1)
		back.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		back.Parent = g
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.45, 0)
		corner.Parent = back
		local stroke = Instance.new("UIStroke")
		stroke.Name = "Stroke"
		stroke.Thickness = 1.5
		stroke.Color = Color3.fromRGB(40, 34, 70)
		stroke.Parent = back
		local text = Instance.new("TextLabel")
		text.Name = "Text"
		text.BackgroundTransparency = 1
		text.Size = UDim2.fromScale(1, 1)
		text.Font = Enum.Font.FredokaOne
		text.TextScaled = true
		text.TextColor3 = Color3.fromRGB(40, 34, 70)
		text.Parent = back
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0.05, 0)
		pad.PaddingRight = UDim.new(0.05, 0)
		pad.PaddingTop = UDim.new(0.08, 0)
		pad.PaddingBottom = UDim.new(0.08, 0)
		pad.Parent = text
		g.Parent = life.head
		gui = g
		life.bubble = g
		life.bubbleText = text
	end
	assert(gui)
	-- Only redrawn when it changes (the dots step three times a second).
	local dots = if kind == "Talk" then 1 + math.floor(now * 3 + life.seed) % 3 else 0
	local key = kind .. dots
	if life.bubbleKind == key and gui.Enabled then
		return
	end
	gui.Enabled = true
	local text = life.bubbleText :: TextLabel
	local back = text.Parent :: Frame
	if kind == "Panic" then
		text.Text = "!"
		back.BackgroundColor3 = Color3.fromRGB(235, 60, 60)
		text.TextColor3 = Color3.fromRGB(255, 255, 255)
	elseif kind == "Laugh" then
		text.Text = "HA!" -- (short words: big enough to read in a small bubble)
		back.BackgroundColor3 = Color3.fromRGB(255, 225, 90)
		text.TextColor3 = Color3.fromRGB(40, 34, 70)
	elseif kind == "Angry" then
		text.Text = "HEY"
		back.BackgroundColor3 = Color3.fromRGB(255, 130, 40)
		text.TextColor3 = Color3.fromRGB(255, 255, 255)
	elseif kind == "Bawk" then
		text.Text = "BAWK"
		back.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		text.TextColor3 = Color3.fromRGB(230, 110, 30)
	elseif kind == "Hi" then
		text.Text = "HI!"
		back.BackgroundColor3 = Color3.fromRGB(130, 220, 120)
		text.TextColor3 = Color3.fromRGB(30, 50, 30)
	elseif kind == "Doze" then
		text.Text = "Zzz"
		back.BackgroundColor3 = Color3.fromRGB(170, 200, 255)
		text.TextColor3 = Color3.fromRGB(40, 34, 70)
	else
		-- Always three dots (one alone reads as an empty bubble), lit one after another.
		local lit = { "<font transparency=\"0\">.</font><font transparency=\"0.7\">..</font>", "<font transparency=\"0.7\">.</font><font transparency=\"0\">.</font><font transparency=\"0.7\">.</font>", "<font transparency=\"0.7\">..</font><font transparency=\"0\">.</font>" }
		text.RichText = true
		text.Text = lit[dots]
		back.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		text.TextColor3 = Color3.fromRGB(40, 34, 70)
	end
	if kind ~= "Talk" then
		text.RichText = false
	end
	-- Chatter and dozing are background: a little see-through, no outline. What matters (a panic, a
	-- hello, a shout) stays solid.
	local quietKind = kind == "Talk" or kind == "Doze" or kind == "Laugh"
	back.BackgroundTransparency = if quietKind then 0.3 else 0
	local stroke = back:FindFirstChild("Stroke")
	if stroke and stroke:IsA("UIStroke") then
		stroke.Transparency = if quietKind then 1 else 0
	end
	life.bubbleKind = key
end

-- LOOK_V3 (19 Nov 2026, like the big ragdoll games): a short line in a small black box over the
-- head. Yellow when a gun points at it or it just got up from a fall, white for idle chatter (at
-- most DummyLines.IDLE_MAX idle lines on this screen at once). Lines: Shared\DummyLines.
local idleShown = 0

local function hideLine(life: Life)
	if life.lineKind == "Idle" then
		idleShown = math.max(0, idleShown - 1)
	end
	life.lineKind = nil
	if life.line then
		life.line.Enabled = false
	end
end

local function showLine(life: Life, kind: string, now: number, given: { string }?)
	if life.model:GetAttribute("MachineHidden") == true then
		return -- (PRESS_HOLD: a body hidden in a machine says nothing; its bubble floated in the empty press)
	end
	if life.lineKind == "Idle" then
		idleShown = math.max(0, idleShown - 1)
	end
	local list = if given then given elseif kind == "Fear" then DummyLines.FEAR elseif kind == "Ouch" then DummyLines.OUCH else DummyLines.idleFor(life.model:GetAttribute("Zone")) -- (v4 B2: what they say fits the place)
	life.lineTurn += 1
	if not life.line then
		local g = Instance.new("BillboardGui")
		g.Name = "Line"
		g.Adornee = life.head
		g.Size = UDim2.fromOffset(300, 34)
		g.StudsOffsetWorldSpace = Vector3.new(0, BUBBLE_OFFSET, 0)
		g.LightInfluence = 0
		g.MaxDistance = DummyLines.DISTANCE
		g.AlwaysOnTop = false
		g.ResetOnSpawn = false
		local box = Instance.new("Frame")
		box.Name = "Box"
		box.AnchorPoint = Vector2.new(0.5, 1)
		box.Position = UDim2.fromScale(0.5, 1)
		box.Size = UDim2.fromOffset(0, 26)
		box.AutomaticSize = Enum.AutomaticSize.X
		box.BackgroundColor3 = DummyLines.BOX_COLOR
		box.BackgroundTransparency = DummyLines.BOX_ALPHA
		box.BorderSizePixel = 0
		box.Parent = g
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, (DummyLines :: any).BOX_CORNER or 4)
		corner.Parent = box
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 9)
		pad.PaddingRight = UDim.new(0, 9)
		pad.Parent = box
		local text = Instance.new("TextLabel")
		text.Name = "Text"
		text.BackgroundTransparency = 1
		text.Size = UDim2.fromScale(0, 1)
		text.AutomaticSize = Enum.AutomaticSize.X
		text.Font = Enum.Font.BuilderSansBold
		text.TextSize = DummyLines.TEXT_SIZE
		text.Parent = box
		g.Parent = life.head
		life.line = g
		life.lineText = text
	end
	local text = life.lineText :: TextLabel
	local said = DummyLines.pick(list, life.seed, life.lineTurn)
	local lost = life.model:GetAttribute("MournedName")
	local friend = if type(lost) == "string" then lost else "buddy"
	local spoken = string.gsub(said, "%%s", function()
		return friend
	end)
	text.Text = spoken
	-- (0.36.7, owner: text again, like the big ragdoll games: short, small, one at a time. The faces of
	-- Config.ICON_SIGNS are gone from here.)
	text.TextColor3 = if kind == "Idle" or kind == "Act" then DummyLines.IDLE_COLOR else DummyLines.FEAR_COLOR
	;(life.line :: BillboardGui).Enabled = true
	life.lineKind = kind
	life.lineUntil = now + DummyLines.HOLD
	if kind == "Idle" then
		idleShown += 1
	end
end

local lastHitLine = -math.huge
local lastActLine = -math.huge
-- (F8: what is near a body, for the context lines. The machine parts of the lab nearest the camera are looked up again
-- every 8 s.)
local lastCtxLine, lastCtxText = -99, ""
local machineSpots: { { at: Vector3, group: string } } = {}
local machinesAt = -99
local function refreshMachines(now: number)
	if now - machinesAt < 8 then
		return
	end
	machinesAt = now
	table.clear(machineSpots)
	local root = workspace:FindFirstChild("Playground")
	local camera = workspace.CurrentCamera
	if not root or not camera then
		return
	end
	local best, bestD = nil :: Instance?, math.huge
	for _, lab in root:GetChildren() do
		local pad = lab:FindFirstChild("CannonPad")
		if pad and pad:IsA("BasePart") then
			local d = (pad.Position - camera.CFrame.Position).Magnitude
			if d < bestD then
				best, bestD = lab, d
			end
		end
	end
	if not best then
		return
	end
	for _, d in best:GetDescendants() do
		local group = TalkLines.MACHINE_PARTS[d.Name]
		if group and (d:IsA("BasePart") or d:IsA("Model")) then
			local at = if d:IsA("BasePart") then d.Position else (d :: Model):GetPivot().Position
			table.insert(machineSpots, { at = at, group = group })
		end
	end
end
local function contextLines(at: Vector3): { string }?
	local now = os.clock()
	refreshMachines(now)
	local options: { { string } } = {}
	local dog = workspace:FindFirstChild("GuardDog")
	if dog and dog:IsA("Model") and (dog:GetPivot().Position - at).Magnitude <= TalkLines.THING_NEAR then
		table.insert(options, TalkLines.DOG)
	end
	for _, g in workspace:GetChildren() do
		if g.Name == "Grave" and g:IsA("Model") and (g:GetPivot().Position - at).Magnitude <= TalkLines.THING_NEAR then
			table.insert(options, TalkLines.GRAVE)
			break
		end
	end
	local me = game:GetService("Players").LocalPlayer.Character
	local root = me and me:FindFirstChild("HumanoidRootPart")
	if me and root and root:IsA("BasePart") and (root.Position - at).Magnitude <= TalkLines.PLAYER_NEAR then
		for _, m in me:GetChildren() do
			local group = TalkLines.weaponGroup(m:GetAttribute("Tool") :: string?)
			if group then
				table.insert(options, TalkLines.WEAPON[group])
				break
			end
		end
	end
	for _, s in machineSpots do
		if (s.at - at).Magnitude <= TalkLines.MACHINE_NEAR then
			table.insert(options, TalkLines.MACHINE[s.group])
			break
		end
	end
	if #options == 0 then
		return nil
	end
	return options[rng:NextInteger(1, #options)]
end

local function updateLine(life: Life, now: number)
	-- (22 Nov 2026, owner: "no ragdoll talks when it is dead"): a dead body says nothing, and a line it had goes.
	if life.model:GetAttribute("Vital") == "Dead" then
		if life.lineKind then
			hideLine(life)
		end
		return
	end
	-- (V11 item 13: a mourner says what fits its Mood the moment it changes.)
	do
		local moodLife: any = life
		local mood = life.model:GetAttribute("Mood") or life.model:GetAttribute("MoodSay")
		local furious = mood == "Angry" or mood == "Box"
		local sinceSaid = now - (moodLife.moodAt or 0)
		if if furious then sinceSaid > 4.5 or (mood ~= moodLife.moodSaid and sinceSaid > 2.5) else mood ~= moodLife.moodSaid then
			moodLife.moodSaid = mood
			moodLife.moodAt = if furious then now else 0
			local lines = if type(mood) == "string" then (DummyLines :: any).MOURN[if life.model:GetAttribute("Provoked") == true and mood == "Angry" then "Mad" elseif life.model:GetAttribute("Provoked") == true and mood == "Box" then "MadBox" else mood] else nil
			if lines then
				showLine(life, "Mood", now, lines)
				return
			end
		end
	end
	-- 0.36.7: a new wound = a line for where it landed (one hit line on this screen per HIT_GAP; a dead
	-- body says nothing).
	local raw = life.model:GetAttribute("Wounds")
	local rawText = if type(raw) == "string" then raw else ""
	if rawText ~= life.woundsRaw then
		local grew = #rawText > #life.woundsRaw
		life.woundsRaw = rawText
		if grew and now - lastHitLine >= DummyLines.HIT_GAP and life.model:GetAttribute("Vital") ~= "Dead" then
			local wounds = Anatomy.parseWounds(rawText)
			local newest = wounds[#wounds]
			if newest then
				lastHitLine = now
				local group = if newest.blunt and rng:NextNumber() < 0.5 then "Blunt" else DummyLines.hitGroup(newest.zone.id)
				showLine(life, "Hit", now, DummyLines.HIT[group] or DummyLines.OUCH)
				return
			end
		end
	end
	local raised = life.handsUp and not life.wasHandsUp
	life.wasHandsUp = life.handsUp
	-- (0.36.7: not every raised pair of hands talks: fewer words on the screen.)
	if raised and rng:NextNumber() < 0.4 and now - lastHitLine >= DummyLines.HIT_GAP then
		showLine(life, "Fear", now)
		return
	end
	if life.lineKind == "Fear" and life.handsUp then
		life.lineUntil = math.max(life.lineUntil, now + 0.6) -- (stays up while the gun points)
	end
	-- Just got up from a fall.
	if life.state == "Standing" and (life.previous == "GettingUp" or life.previous == "Recovering")
		and now - life.stateSince < DummyLines.OUCH_WINDOW and life.ouchFor ~= life.stateSince then
		life.ouchFor = life.stateSince
		if rng:NextNumber() < DummyLines.OUCH_CHANCE then
			showLine(life, "Ouch", now)
			return
		end
	end
	if life.lineKind and now >= life.lineUntil then
		hideLine(life)
	end
	-- (F8, owner 26 Nov 2026: "ragdolls snakker om præcis det de kigger på"): now and then a line about what is right in
	-- front of it: the guard dog, a grave, the weapon the player holds, a machine close by (Shared/TalkLines). One such
	-- line every TalkLines.GAP s on this screen, never the same line twice in a row.
	if (Config :: any).TALK_CONTEXT and not life.lineKind and (life.state == "Standing" or life.state == "Walking") then
		local own: any = life
		if now >= (own.ctxAt or 0) then
			own.ctxAt = now + rng:NextNumber(2, 5)
			local pelvis = life.model:FindFirstChild("LowerTorso")
			if pelvis and pelvis:IsA("BasePart") and now - lastCtxLine >= TalkLines.GAP and time() >= ((game:GetService("Players").LocalPlayer:GetAttribute("NewcomerUntil") :: number?) or 0) then
				local list = contextLines(pelvis.Position)
				if list then
					local pick = list[rng:NextInteger(1, #list)]
					if pick == lastCtxText then
						pick = list[(table.find(list, pick) or 0) % #list + 1]
					end
					lastCtxLine, lastCtxText = now, pick
					showLine(life, "Context", now, { pick })
					return
				end
			end
		end
	end
	-- (24 Nov 2026: what it does right now, DummyLines.ACT.)
	do
		local own: any = life
		local model = life.model
		local mood = model:GetAttribute("Mood")
		local pace = model:GetAttribute("Pace")
		local act: string? = if model:GetAttribute("Held") == true then "Held"
			elseif life.state == "Ragdoll" and life.airborne then "Air"
			elseif life.state == "Fleeing" then "Flee"
			elseif life.state == "Crawling" then "Crawl"
			elseif mood == "Ride" then "Ride"
			elseif mood == "Sit" then "Sit"
			elseif mood ~= nil then nil
			elseif model:GetAttribute("Paper") == true and (life.state == "Walking" or life.state == "Standing") then "Paper"
			elseif life.state == "Walking" then (if type(pace) == "number" and pace >= 1.5 then "Run" else "Walk")
			elseif life.state == "Standing" and rawText ~= "" then "Hurt"
			else nil
		if act ~= own.actNow then
			own.actNow = act
			local quick = act == "Flee" or act == "Air" or act == "Held"
			local wait = if quick then rng:NextNumber(0.1, 0.6) else rng:NextNumber(1.5, 6)
			own.actAt = math.max(now + wait, if quick then (own.actSaid or 0) + 2.5 else (own.actSaid or 0) + 5)
			own.cheerAt = now + rng:NextNumber(0.4, 2)
		end
		local quietUntil = (game:GetService("Players").LocalPlayer:GetAttribute("NewcomerUntil") :: number?) or 0
		if not life.lineKind and time() >= quietUntil and now - lastActLine >= DummyLines.ACT_GAP then
			local say = act
			if act == nil or act == "Walk" or act == "Sit" then
				-- (One near by runs or rides: a shout at it, now and then.)
				if now >= (own.cheerAt or 0) then
					own.cheerAt = now + rng:NextNumber(1.2, 2.5)
					if (own.cheered or 0) < now and (life.state == "Standing" or life.state == "Walking") and mood ~= "Mourn" then
						for other, l in lives do
							local oa = (l :: any).actNow
							if l ~= life and other.Parent and (oa == "Flee" or oa == "Run" or oa == "Ride") and (l.pelvis.Position - life.pelvis.Position).Magnitude < 32 then
								if rng:NextNumber() < 0.5 then
									own.cheered = now + rng:NextNumber(8, 18)
									say = "Cheer"
								end
								break
							end
						end
					end
				end
			end
			if say and (say == "Cheer" or now >= (own.actAt or 0)) then
				own.actSaid = now
				own.actAt = now + rng:NextNumber(DummyLines.ACT_AGAIN.X, DummyLines.ACT_AGAIN.Y)
				lastActLine = now
				showLine(life, "Act", now, DummyLines.ACT[say])
				return
			end
		end
	end
	if not life.lineKind and life.state == "Standing" and now >= life.idleAt then
		life.idleAt = now + rng:NextNumber(DummyLines.IDLE_GAP.X, DummyLines.IDLE_GAP.Y)
		-- (Audit area 1: no chatter in a newcomer's first 90 s; FirstVisit sets NewcomerUntil.)
		local quietUntil = (game:GetService("Players").LocalPlayer:GetAttribute("NewcomerUntil") :: number?) or 0
		if idleShown < DummyLines.IDLE_MAX and time() >= quietUntil then
			showLine(life, "Idle", now)
		end
	end
	-- A fallen or dead one stops talking idly.
	if life.lineKind == "Idle" and life.state ~= "Standing" and life.state ~= "Walking" then
		hideLine(life)
	end
end

-- (23 Nov 2026, owner: "one must see it give CPR, not just kneel, and see it punch".) A Mood (Server/Mourning) owns the
-- upper body: the arms, waist and neck are drawn on every screen, so the idle breathing must not run over them. The
-- legs are ActiveRagdoll's. Punch counts up on the server a moment before each hit lands: right and left in turn.
local PUNCH_TIME = 0.42 -- s
local LEG_JOINT = { LeftHip = true, RightHip = true, LeftKnee = true, RightKnee = true, LeftAnkle = true, RightAnkle = true }
local function moodPose(life: Life, now: number, dt: number, moving: boolean): boolean
	local model = life.model
	local mood = model:GetAttribute("Mood")
	local pose = if type(mood) == "string" then Poses.MOODS[mood] else nil
	local rideArms = model:GetAttribute("RideArms")
	if mood == "Ride" and typeof(rideArms) == "Vector2" then
		pose = function(t: number, b: number?)
			return Poses.ride(t, b, rideArms)
		end
	end
	local own: any = life
	if not pose then
		own.moodAt2 = nil
		if own.satDown then
			own.satDown = nil
			for name, joint in life.joints do
				if string.find(name, "Hip", 1, true) or string.find(name, "Knee", 1, true) or string.find(name, "Ankle", 1, true) then
					joint.Transform = CFrame.identity
				end
			end
		end
		own.moodJoints = nil
		return false
	end
	if moving and mood ~= "Angry" and mood ~= "Box" then
		return false
	end
	local kept = own.moodJoints
	if not kept then
		kept = {}
		own.moodJoints = kept
		own.punchSeen = model:GetAttribute("Punch")
	end
	local want: any
	local quick = 14
	if mood == "Angry" or mood == "Box" then
		local n = model:GetAttribute("Punch")
		if n ~= own.punchSeen then
			own.punchSeen = n
			own.punchAt = now
		end
		local since = now - (own.punchAt or -10)
		if since < PUNCH_TIME then
			quick = 40
			want = Poses.punch(since / PUNCH_TIME, if type(n) == "number" and n % 2 == 0 then -1 else 1)
		else
			want = Poses.fists(now)
		end
	else
		want = pose(now)
	end
	-- (Sitting: the standing joints are welded on each screen by itself, so every screen bends the legs too.)
	local sits = (mood == "Sit" or mood == "Ride") and (model:FindFirstChild("SeatOn") ~= nil or typeof(model:GetAttribute("Seat")) == "CFrame")
	if sits then
		quick = 5
		own.satDown = true
	end
	local k = 1 - math.exp(-quick * dt)
	for name, joint in life.joints do
		if sits or not LEG_JOINT[name] then
			local to = want[name] or CFrame.identity
			local from = kept[name] or joint.Transform
			local at = from:Lerp(to, k)
			kept[name] = at
			joint.Transform = at
		end
	end
	life.idle = true
	life.handsUp = false
	return true
end

-- OVERVIEW 0.9 (owner, 26 Nov 2026: "Gør så ragdolls kigger på en når de snakker til dig"; docs/ALWAYS3.md "LOOK AT YOU";
-- Config.LOOK_AT_TALK): while a dummy has a line up (and 1 s after), its head turns to whoever it talks to, smoothly, and
-- the waist takes what the neck cannot (no owl heads). A chatter (Role3 "Chat") looks at the other chatter next to it;
-- everyone else looks at you. Only within LOOK_RANGE studs, and never when it is down, loose or in a machine.
local LOOK_RANGE = 40
local function lookWhileTalking(life: Life, state: string, now: number)
	if not Config.LOOK_AT_TALK or not (state == "Standing" or state == "Walking") or life.loose.Neck then
		return
	end
	local lf: any = life
	if life.lineKind ~= nil then
		lf.talkSeen = now
	end
	local smooth = (Config :: any).SMOOTH_MOTION == true
	if now - (lf.talkSeen or -10) > 1 then
		if smooth and (lf.lookK or 0) > 0.01 and lf.lookYaw then
			-- (F65: eased OUT over about 0.3 s, never a snap back)
			lf.lookK = math.max(0, lf.lookK - 0.06)
			local neck = life.joints.Neck
			if neck then
				neck.Transform = neck.Transform:Lerp(ang(lf.lookPitch, lf.lookYaw, 0), lf.lookK)
			end
			return
		end
		lf.lookK = 0
		return
	end
	local model = life.model
	local target: Vector3? = nil
	if model:GetAttribute("Role3") == "Chat" then
		-- (LAG-FREE 2 item 7: the chat partner is looked up every 0.5 s and kept, not searched for every frame)
		if now - (lf.chatAt or -10) > 0.5 or not (lf.chatHead and lf.chatHead.Parent) then
			lf.chatAt = now
			lf.chatHead = nil
			local dummies = model.Parent
			local best = 16
			for _, d in if dummies then dummies:GetChildren() else {} do
				local h = d ~= model and d:GetAttribute("Role3") == "Chat" and d:FindFirstChild("Head")
				if h and h:IsA("BasePart") then
					local dist = (h.Position - life.head.Position).Magnitude
					if dist < best then
						best, lf.chatHead = dist, h
					end
				end
			end
		end
		if lf.chatHead then
			target = (lf.chatHead :: BasePart).Position
		end
	end
	if not target then
		local me = Players.LocalPlayer.Character
		local myHead = me and me:FindFirstChild("Head")
		if myHead and myHead:IsA("BasePart") and (myHead.Position - life.head.Position).Magnitude < LOOK_RANGE then
			target = myHead.Position
		end
	end
	if not target then
		return
	end
	-- eased in over about 0.2 s
	lf.lookK = math.min(1, (lf.lookK or 0) + 0.12)
	local k = lf.lookK
	local offset = target - life.head.Position
	if offset.Magnitude < 0.5 then
		return
	end
	local pelvis = model:FindFirstChild("LowerTorso")
	local basis = if pelvis and pelvis:IsA("BasePart") then pelvis.CFrame else life.chest.CFrame
	local dir = basis:VectorToObjectSpace(offset.Unit)
	local yaw = deg(math.atan2(-dir.X, -dir.Z))
	local pitch = math.clamp(deg(math.asin(math.clamp(dir.Y, -1, 1))), -MAX_PITCH_DOWN, MAX_PITCH_UP)
	local neckYaw = math.clamp(yaw, -70, 70)
	local waistYaw = math.clamp(yaw - neckYaw, -35, 35)
	if smooth then
		-- (F65: walking, only the head turns (the waist twisting against the stepping legs made them jitter); the look
		-- is laid OVER the walk or idle pose, not instead of it)
		lf.lookYaw, lf.lookPitch = neckYaw, pitch
		if state ~= "Walking" and not life.loose.Waist then
			local waist = life.joints.Waist
			if waist then
				waist.Transform = waist.Transform:Lerp(ang(0, waistYaw, 0), k)
			end
		end
		local neck = life.joints.Neck
		if neck then
			neck.Transform = neck.Transform:Lerp(ang(pitch, if state == "Walking" then math.clamp(neckYaw, -50, 50) else neckYaw, 0), k)
		end
		return
	end
	if not life.loose.Waist then
		setJoint(life, "Waist", ang(0, waistYaw * k, 0))
	end
	setJoint(life, "Neck", ang(pitch * k, neckYaw * k, 0))
end

-- (F5, owner 26 Nov 2026: "talebobler står inde i hovedet"): a bubble or line sits above the HIGHEST point of the body
-- in world space (lying, upside down or in a machine), its bottom edge on that point (SizeOffset), so it never sinks
-- into the head however far the camera is.
local TALK_PARTS = { "Head", "UpperTorso", "LowerTorso", "LeftFoot", "RightFoot", "LeftHand", "RightHand" }
local function liftTalk(life: Life)
	local head = life.head
	if not head then
		return
	end
	local shown = (life.bubble and life.bubble.Enabled) or (life.line and life.line.Enabled)
	if not shown then
		return
	end
	local top = head.Position.Y + head.Size.Y / 2
	for _, name in TALK_PARTS do
		local p = life.model:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			top = math.max(top, p.Position.Y + p.Size.Y / 2)
		end
	end
	local off = Vector3.new(0, top - head.Position.Y + 0.6, 0)
	if life.bubble then
		life.bubble.StudsOffsetWorldSpace = off
		life.bubble.SizeOffset = Vector2.new(0, 0.5)
	end
	if life.line then
		life.line.StudsOffsetWorldSpace = off
		life.line.SizeOffset = Vector2.new(0, 0.5)
	end
end

-- S1 GESTURE LAYERS + FOOT IK (Config.GESTURE_LAYERS; RAGDOLL_FEEL "SMOOTH AND REAL"):
--   * walking at a stroll, every 8-16 s a body does one upper-body gesture ON TOP of the walk clip (the legs keep
--     walking): a look at the phone in its hand, a wipe of the brow, a scratch of the head, a check of the watch, a
--     shoulder roll. Faded in and out over 0.3 s, dropped (faded) the moment it speeds up, stops or gets a mood;
--   * standing within 40 studs of this screen, each foot tilts to the ground under it (a slope, a step's edge, a kerb),
--     at most 25 degrees, eased: no foot hovers on its toe or digs its heel into a ramp.
local WALK_GESTURES = { "Phone", "Brow", "Scratch", "Watch", "Roll" }
local FOOT_IK_REACH = 40
local function layers(life: Life, state: string, now: number, dt: number)
	if not (Config :: any).GESTURE_LAYERS then
		return
	end
	local L = life :: any
	local model = life.model
	local j: any = life.joints
	local walking = state == "Walking" and life.groundSpeed > 2 and life.groundSpeed < 9 and model:GetAttribute("Mood") == nil
		and model:GetAttribute("Paper") ~= true and not life.handsUp
	if walking then
		if not L.wgAt then
			L.wgAt = now + 4 + (life.seed % 7)
		end
		if not L.wg and now >= L.wgAt then
			L.wg = WALK_GESTURES[rng:NextInteger(1, #WALK_GESTURES)]
			L.wgStart = now
			L.wgLen = rng:NextNumber(2.5, 4)
		end
	end
	if L.wg then
		local e = now - L.wgStart
		if not walking then
			L.wgLen = math.min(L.wgLen, e + 0.3) -- (fade out now)
		end
		if e >= L.wgLen then
			L.wg = nil
			L.wgAt = now + rng:NextNumber(8, 16)
		else
			local w = math.clamp(math.min(e, L.wgLen - e) / 0.3, 0, 1)
			w = w * w * (3 - 2 * w)
			local function put(name: string, cf: CFrame)
				local joint = j[name]
				if joint and not life.loose[name] then
					joint.Transform = joint.Transform:Lerp(cf, w)
				end
			end
			local t = now + life.seed
			local g = L.wg
			if g == "Phone" then
				put("RightShoulder", ang(38, 0, 6))
				put("RightElbow", ang(98 + 3 * sin(t * 2), 0, 0))
				put("Neck", ang(-22, 0, 0))
			elseif g == "Brow" then
				put("RightShoulder", ang(125, 0, 22 + 10 * sin(t * 5)))
				put("RightElbow", ang(118, 0, 0))
				put("Neck", ang(-4, 0, 0))
			elseif g == "Scratch" then
				put("RightShoulder", ang(130, 0, 40 + 6 * sin(t * 16)))
				put("RightElbow", ang(120, 0, 0))
				put("Neck", ang(-6, 0, 12))
			elseif g == "Watch" then
				put("LeftShoulder", ang(55, 0, -22))
				put("LeftElbow", ang(100, 0, 0))
				put("Neck", ang(-26, 18, 0))
			elseif g == "Roll" then
				local r = sin(t * 4)
				put("RightShoulder", ang(-8 + 10 * r, 0, 10 + 6 * r))
				put("LeftShoulder", ang(-8 - 10 * r, 0, -10 - 6 * r))
				put("Neck", ang(4, 0, 14 * r))
			end
		end
	end
	-- Foot IK while standing, near this screen only.
	if state == "Standing" and model:GetAttribute("Frozen") ~= true and not ((Config :: any).CPR_STILL and model:GetAttribute("Mood") ~= nil) then -- (F93: a mood owns the legs)
		local cam = Workspace.CurrentCamera
		local near = cam ~= nil and (life.pelvis.Position - cam.CFrame.Position).Magnitude <= FOOT_IK_REACH
		local k = 1 - math.exp(-8 * dt)
		for _, side in SIDES do
			local ankle = j[side .. "Ankle"]
			local foot = model:FindFirstChild(side .. "Foot")
			if ankle and foot and foot:IsA("BasePart") and not life.loose[side .. "Ankle"] then
				local want = Vector2.zero
				local ikKey = "ikWant" .. side
				-- (LAG-FREE 2 item 7: on touch devices the foot rays run at 20 Hz; between them the last answer is kept)
				local reuse = TOUCH_IK and near and L[ikKey] ~= nil and os.clock() - (L["ikAt" .. side] or 0) < 0.05
				if reuse then
					want = L[ikKey]
				elseif near then
					L["ikAt" .. side] = os.clock()
					local hit = Workspace:Raycast(foot.Position + Vector3.new(0, 0.6, 0), Vector3.new(0, -1.8, 0), life.rayParams)
					if hit then
						-- the ground's normal in the shin's frame: the tilt that turns the foot's sole onto it
						local shin = model:FindFirstChild(side .. "LowerLeg")
						local ref = if shin and shin:IsA("BasePart") then shin.CFrame else foot.CFrame
						local n = ref:VectorToObjectSpace(hit.Normal)
						want = Vector2.new(math.clamp(deg(math.atan2(n.Z, n.Y)), -25, 25), math.clamp(deg(math.atan2(-n.X, n.Y)), -25, 25))
					end
					L[ikKey] = want
				end
				local key = "ik" .. side
				local cur: Vector2 = L[key] or Vector2.zero
				cur += (want - cur) * k
				L[key] = cur
				if cur.Magnitude > 0.2 or want.Magnitude > 0 then
					ankle.Transform = ang(cur.X, 0, cur.Y)
				end
			end
		end
	end
end

-- F78 step 4 (Config.SWIM_POSE): a ragdoll awake in the water SWIMS: the first second panicky splashing (both arms
-- flailing over the head), then a front crawl (the arms turning over half a stroke apart) and a flutter kick while it
-- moves, treading water (slow arm sweeps, a lazy kick) while still; the head up, the chest tilted forward. Blended in
-- and out over 0.3 s; a limp or knocked-out body just floats (SwimService).
local function swimLayer(life: Life, state: string, now: number, dt: number)
	if not (Config :: any).SWIM_POSE then
		return
	end
	local L = life :: any
	local model = life.model
	local vital = model:GetAttribute("Vital")
	local wet = model:GetAttribute("InWater") == true and vital ~= "Dead" and vital ~= "Unconscious"
		and state ~= "Ragdoll" and state ~= "Out" and model:GetAttribute("Held") ~= true
	if wet and not L.waterSince then
		L.waterSince = now
	elseif not wet then
		L.waterSince = nil
	end
	L.swimW = math.clamp((L.swimW or 0) + (if wet then dt else -dt) / 0.3, 0, 1)
	local w = L.swimW
	if w <= 0 then
		return
	end
	w = w * w * (3 - 2 * w)
	local j: any = life.joints
	local function put(name: string, cf: CFrame)
		local joint = j[name]
		if joint and not life.loose[name] then
			joint.Transform = joint.Transform:Lerp(cf, w)
		end
	end
	local t = now + life.seed
	local panic = L.waterSince and now - L.waterSince < 1.2
	local moving = life.groundSpeed > 1.2
	if panic then
		local f = t * 14
		put("RightShoulder", ang(150 + 25 * sin(f), 0, 30 + 15 * cos(f * 1.3)))
		put("LeftShoulder", ang(150 + 25 * sin(f + 2), 0, -30 - 15 * cos(f * 1.1)))
		put("RightElbow", ang(40 + 20 * sin(f * 1.6), 0, 0))
		put("LeftElbow", ang(40 + 20 * cos(f * 1.4), 0, 0))
		put("Neck", ang(20, 0, 10 * sin(f * 0.7)))
	elseif moving then
		local a = t * 5.5
		-- front crawl: each arm sweeps a full circle, half a stroke apart
		put("RightShoulder", ang(90 + 100 * sin(a), 0, 12))
		put("LeftShoulder", ang(90 + 100 * sin(a + math.pi), 0, -12))
		put("RightElbow", ang(25 + 25 * math.max(0, cos(a)), 0, 0))
		put("LeftElbow", ang(25 + 25 * math.max(0, cos(a + math.pi)), 0, 0))
		put("Neck", ang(28, 18 * sin(a), 0))
		put("Waist", ang(-12, 6 * sin(a), 0))
	else
		local a = t * 2.2
		-- treading water: slow sweeps out and in
		put("RightShoulder", ang(40, 0, 50 + 25 * sin(a)))
		put("LeftShoulder", ang(40, 0, -50 - 25 * sin(a)))
		put("RightElbow", ang(30, 0, 0))
		put("LeftElbow", ang(30, 0, 0))
		put("Neck", ang(12, 0, 0))
	end
	-- the kick: quick small strokes moving, a lazy one treading
	local k = t * (if moving then 11 else 4)
	local amp = if moving then 18 else 10
	put("RightHip", ang(amp * sin(k), 0, 0))
	put("LeftHip", ang(-amp * sin(k), 0, 0))
	put("RightKnee", ang(-10 - 8 * math.max(0, sin(k)), 0, 0))
	put("LeftKnee", ang(-10 - 8 * math.max(0, -sin(k)), 0, 0))
end

-- P1 rest (Config.FILM_PHONE): a curious ragdoll that got its phone out (Filming, Systems/Personas) holds it up in its
-- right hand at face height, screen lit, pointed at what happened; the phone (a small client-only part) goes away with
-- the attribute. Eased in and out.
local function filmLayer(life: Life, state: string, now: number, dt: number)
	if not (Config :: any).FILM_PHONE then
		return
	end
	local L = life :: any
	local model = life.model
	local on = model:GetAttribute("Filming") == true and (state == "Standing" or state == "Walking")
	L.filmW = math.clamp((L.filmW or 0) + (if on then dt else -dt) / 0.35, 0, 1)
	local hand = model:FindFirstChild("RightHand")
	if L.filmW > 0.5 and not L.phone and hand and hand:IsA("BasePart") then
		local phone = Instance.new("Part")
		phone.Name = "FilmPhone"
		phone.Size = Vector3.new(0.1, 0.62, 0.34)
		phone.Color = Color3.fromRGB(28, 28, 32)
		phone.Material = Enum.Material.SmoothPlastic
		phone.CanCollide, phone.CanQuery, phone.CanTouch, phone.Massless, phone.CastShadow = false, false, false, true, false
		local screen = Instance.new("Part")
		screen.Name = "FilmScreen"
		screen.Size = Vector3.new(0.02, 0.54, 0.28)
		screen.Color = Color3.fromRGB(150, 200, 255)
		screen.Material = Enum.Material.Neon
		screen.CanCollide, screen.CanQuery, screen.CanTouch, screen.Massless, screen.CastShadow = false, false, false, true, false
		phone.CFrame = hand.CFrame * CFrame.new(0, -0.45, -0.1) * CFrame.Angles(0, math.rad(90), 0)
		screen.CFrame = phone.CFrame * CFrame.new(0.06, 0, 0)
		local w1 = Instance.new("WeldConstraint")
		w1.Part0, w1.Part1 = hand, phone
		w1.Parent = phone
		local w2 = Instance.new("WeldConstraint")
		w2.Part0, w2.Part1 = phone, screen
		w2.Parent = screen
		screen.Parent = phone
		phone.Parent = model
		L.phone = phone
	elseif L.filmW <= 0.5 and L.phone then
		L.phone:Destroy()
		L.phone = nil
	end
	local w = L.filmW
	if w <= 0 then
		return
	end
	w = w * w * (3 - 2 * w)
	local j: any = life.joints
	local wobble = 2 * sin((now + life.seed) * 3)
	for name, cf in { RightShoulder = ang(92 + wobble, 0, -14), RightElbow = ang(58, 0, 0), Neck = ang(-4, 0, 0) } do
		local joint = j[name]
		if joint and not life.loose[name] then
			joint.Transform = joint.Transform:Lerp(cf, w)
		end
	end
end

local function step(life: Life, now: number, dt: number)
	local model = life.model
	local state = (model:GetAttribute("RagdollState") :: string?) or "Standing"
	if state ~= life.state then
		if (Config :: any).BODY_SOUND then
			if (state == "Ragdoll" or state == "Flinch" or state == "Stumble") and life.state ~= "Ragdoll" and life.state ~= "Out" then
				bodySound(life, "ouch", 0.45)
			elseif state == "GettingUp" then
				bodySound(life, "getup", 0.35)
			end
		end
		life.previous = life.state
		life.state = state
		life.stateSince = now
		if state ~= "Standing" then
			releaseIdle(life)
		end
		if not MOVING[state] then
			releaseGait(life)
		end
	end
	readBroken(life, now)

	-- Flying or dangling vs lying: checked here so every screen gets it, not just the simulator's.
	if state == "Ragdoll" or state == "Out" then
		local probe: any = life -- (0.50.3, fps: ten looks a second under a fallen body, not one a frame)
		local flying = life.airborne
		if now >= (probe.probeAt or 0) then
			probe.probeAt = now + 0.1
			flying = Workspace:Raycast(life.pelvis.Position, Vector3.new(0, -AIR_CLEARANCE, 0), life.rayParams) == nil
		end
		if life.airborne and not flying and model:GetAttribute("Held") ~= true then
			life.ouchUntil = now + LAND_OUCH
		end
		life.airborne = flying
	else
		life.airborne = false
	end

	local expression = expressionFor(life, now)

	-- Dizzy stars: after being dizzy a moment, and lingering through getting up. Out cold: at once.
	if state == "Out" then
		life.dizzySince = life.dizzySince or (now - STARS_DELAY)
	end
	if expression == "Dizzy" then
		life.dizzySince = life.dizzySince or now
		if now - (life.dizzySince :: number) >= STARS_DELAY then
			life.starsUntil = now + STARS_AFTER
		end
	else
		life.dizzySince = nil
	end
	updateStars(life, now)

	-- (P1 rest, Config.PERSONA_FACE: at rest each persona has its own face now and then: a SCARED one looks worried
	-- about 3 s of every 8, a HERO wears a determined frown about 3 s of every 10; the curious and the chill keep the
	-- living calm eyes. Each body has its own phase, so a crowd never changes face together.)
	if expression == "Neutral" and (Config :: any).PERSONA_FACE then
		local persona = model:GetAttribute("Persona")
		local phase = now + life.seed * 7
		if persona == "Scared" and phase % 8 < 3 then
			expression = "Worried"
		elseif persona == "Hero" and phase % 10 < 3 then
			expression = "Grumpy"
		end
	end
	-- Blinking, only when the eyes are open and relaxed.
	if expression == "Neutral" or expression == "Grumpy" then
		local calm = string.sub(life.shown or "", 1, 4) == "Look" or string.sub(life.shown or "", 1, 4) == "Talk" -- (R2: the living calm faces count as open eyes)
		if life.shown ~= "Neutral" and life.shown ~= "Grumpy" and life.shown ~= "Blink" and not calm then
			-- Eyes just opened from another expression: don't blink straight away.
			life.blinkAt = math.max(life.blinkAt, now + rng:NextNumber(0.8, 2))
		end
		if now >= life.blinkAt then
			life.blinkUntil = now + 0.11
			life.blinkAt = now + (if rng:NextNumber() < 0.15 then 0.28 else rng:NextNumber(2.2, 5.5))
		end
		if now < life.blinkUntil then
			expression = "Blink"
		end
	end
	if expression == "Neutral" and (Config :: any).FACE_LIFE then
		expression = faceLife(life, now)
	end
	setFace(life, expression)

	-- (STANDING_RUN_GAIT, RUN 1.12 (a): a watcher running to its spot is "Standing" on the server while it moves at up to
	-- 13 studs/s, so the idle stance was drawn on running legs and the knees flipped 13-30 times a second. A Standing
	-- body that really moves now runs the walk cycle, like a Walking one.)
	;(life :: any).dropWant = 0
	local standRun = false
	if state == "Standing" and (Config :: any).STANDING_RUN_GAIT and model:GetAttribute("Frozen") ~= true and model:GetAttribute("Mood") == nil then
		local v = life.pelvis.AssemblyLinearVelocity
		standRun = Vector3.new(v.X, 0, v.Z).Magnitude > 2.5
	end
	if standRun then
		updateGait(life, "Walking", now, dt)
	elseif state == "Standing" and model:GetAttribute("Frozen") ~= true then
		if not moodPose(life, now, dt, false) then
			updateIdle(life, now, dt)
			clutch(life, 1)
		end
	elseif MOVING[state] then
		-- (F86, Config.MOOD_LEGS: a kneeling mood (CPR, mourning) owns the body: the ground-speed noise of the pumping arms
		-- must not start and stop a walk cycle on the legs; only a real walk (over 2 studs/s) runs the gait)
		local mood = model:GetAttribute("Mood")
		local kneeling = (Config :: any).MOOD_LEGS and state == "Walking" and type(mood) == "string"
			and (mood == "CPR" or mood == "CPRFast" or mood == "CPRSlam" or mood == "CPROne" or mood == "Mourn" or mood == "Check" or mood == "Breath")
			and life.groundSpeed < (if (Config :: any).CPR_STILL then (if (life :: any).kneelLegs then 5 else 3) else 2) -- (F93: the pumps' ground-speed noise never starts a walk on the legs)
		;(life :: any).kneelLegs = kneeling or nil
		if kneeling then
			moodPose(life, now, dt, false)
		else
			updateGait(life, state, now, dt)
			if state == "Walking" then
				moodPose(life, now, dt, true)
				personaWalk(life, now)
			end
		end
	end
	if (Config :: any).GAIT_PLANT then
		local L = life :: any
		if L.hum == nil then
			L.hum = model:FindFirstChildOfClass("Humanoid") or false
		end
		local hum = L.hum
		if hum and hum.Parent then
			L.hipBase = L.hipBase or hum.HipHeight
			L.drop = (L.drop or 0) + ((L.dropWant or 0) * L.hipBase * 0.9 - (L.drop or 0)) * math.min(1, dt * 20)
			local want = L.hipBase - L.drop
			if math.abs(hum.HipHeight - want) > 0.01 then
				hum.HipHeight = want
			end
		end
	end
	layers(life, state, now, dt)
	swimLayer(life, state, now, dt)
	filmLayer(life, state, now, dt)
	freeLoose(life)
	if not MOVING[state] and not standRun then
		life.lastPosition = life.pelvis.Position
		life.groundSpeed = 0
	end
	-- (10 Nov 2026, the owner: no text bubbles; the faces and the bodies show what they feel.)
	if Config.LOOK_V3 then
		-- (24 Nov 2026: the newspaper's arm: bent, the paper beside it, a little bounce.)
		if model:GetAttribute("Paper") == true and (state == "Walking" or state == "Standing") and model:GetAttribute("Mood") == nil and not life.loose.RightShoulder then
			local j: any = life.joints
			local sway = sin((now + life.seed) * 4) * 3
			if j.RightShoulder then
				j.RightShoulder.Transform = ang(26 + sway, 0, 4)
			end
			if j.RightElbow then
				j.RightElbow.Transform = ang(62 - sway, 0, 0)
			end
			if j.Neck then
				j.Neck.Transform *= ang(4, 0, sin((now + life.seed) * 2.6) * 7)
			end
		end
		updateLine(life, now)
	else
		updateBubble(life, now, BUBBLES)
	end
	lookWhileTalking(life, state, now)
	liftTalk(life)
end

-- Something went bang (FxController plays every moment through here too): every dummy and person in
-- earshot turns to look, the nearest first.
function DummyLife.heard(kind: string, position: Vector3, speed: number, fx: string?, gun: boolean?)
	local reach = 0
	if kind == "Hit" then
		if gun then
			reach = SHOT_HEARD
		elseif fx and HEARD[fx] then
			reach = HEARD[fx]
		elseif speed >= 60 then
			reach = 30
		elseif speed >= 6 then
			reach = 14
		end
	elseif kind == "Break" or (kind == "Land" and speed >= 40) or kind == "Shatter" then
		reach = 16
	elseif kind == "Shot" then
		reach = SHOT_HEARD -- (a shot that hit nothing still makes its bang)
	end
	if reach <= 0 then
		return
	end
	-- (Even a slap is heard along a whole lab's row: everyone there looks.)
	if kind == "Hit" then
		reach = math.max(reach, ROW_HEARD)
	end
	local now = os.clock()
	local count = 0
	for _, life in lives do
		local distance = (life.head.Position - position).Magnitude
		if distance <= reach and distance > 3 then
			-- (One it is already looking at stays; a new bang takes over.)
			life.noiseAt = now + distance / SOUND_SPEED + rng:NextNumber(0.02, 0.12)
			life.noisePos = position
			count += 1
		end
	end
	-- (This screen's own note, for checking by hand: how many heard the last bang.)
	Workspace:SetAttribute("HeardBy", count)
end

-- Tests and LayoutCheck: how many are looking at a bang right now.
function DummyLife.lookingAtNoise(): number
	local now = os.clock()
	local n = 0
	for _, life in lives do
		if now - life.noiseAt >= 0 and now - life.noiseAt < NOISE_LOOK then
			n += 1
		end
	end
	return n
end

local function track(model: Instance)
	if not model:IsA("Model") or lives[model] or pendingModels[model] then
		return
	end
	pendingModels[model] = true
end

local function onRender(dt: number)
	local now = os.clock()
	for model in pendingModels do
		if not model.Parent then
			pendingModels[model] = nil
		else
			local life = build(model)
			if life then
				pendingModels[model] = nil
				lives[model] = life
			end
		end
	end
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	local look = if camera then camera.CFrame.LookVector else Vector3.zAxis
	for model, life in lives do
		if not model.Parent or not life.head.Parent then
			lives[model] = nil
			if life.stars then
				life.stars:Destroy()
			end
			if life.bubble then
				life.bubble:Destroy()
			end
			if life.lineKind == "Idle" then
				idleShown = math.max(0, idleShown - 1)
			end
			if life.line then
				life.line:Destroy()
			end
		elseif (Config :: any).LAGFREE_SLEEP and model:GetAttribute("Asleep") == true and not life.stars then
			continue -- (LAG-FREE 2 item 2: a sleeping body lies still; its face and pose wait where they were)
		else
			-- Up close every frame; further off a few times a second; far away and off screen not
			-- at all (its face and pose wait where they were).
			local offset = life.pelvis.Position - eye
			local distance = offset.Magnitude
			-- (0.50.3, fps: one near but beside or behind the view is stepped as a far one.)
			if distance <= LOD_NEAR and (distance < 8 or offset:Dot(look) > distance * 0.3) then
				life.lodWait = 0
				step(life, now, dt)
			else
				life.lodWait += dt
				local onScreen = true
				if camera and distance > LOD_FAR then
					local _, visible = camera:WorldToViewportPoint(life.pelvis.Position)
					onScreen = visible
				end
				if onScreen and life.lodWait >= LOD_MID_RATE then
					local waited = life.lodWait
					life.lodWait = 0
					step(life, now, waited)
				elseif not onScreen and life.bubble then
					updateBubble(life, now, false)
				elseif not onScreen and life.lineKind then
					hideLine(life)
				end
			end
		end
	end
end

function DummyLife.start()
	if (Config :: any).SMOOTH_MOTION then
		ClipGait.load()
	end
	-- Load every face up front so a swap never shows a blank head.
	local list = {}
	for _, id in Faces :: any do
		table.insert(list, id)
	end
	table.insert(list, Assets.Star)
	task.spawn(function()
		ContentProvider:PreloadAsync(list)
	end)

	local folder = Workspace:WaitForChild("Dummies")
	folder.ChildAdded:Connect(track)
	folder.ChildRemoved:Connect(function(child)
		pendingModels[child :: any] = nil
	end)
	for _, child in folder:GetChildren() do
		track(child)
	end
	RunService:BindToRenderStep("RagdollLabDummyLife", Enum.RenderPriority.Character.Value + 1, onRender)
end

return DummyLife
