--!strict
-- ActiveRagdoll drives an R15 rig built with Avatar Joint Upgrade joints
-- (AnimationConstraint + BallSocketConstraint) through these states:
--
--   Standing -> Flinch    (small hit: guard pose, springs back)
--   Standing -> Stumble   (medium hit: brace pose, weak balance, may recover or fall)
--   any      -> Ragdoll   (big hit, tipped over or grabbed: limp; windmills while flying)
--   Ragdoll  -> GettingUp (body at rest: kneels or sits up, then stands)
--   Flinch/Stumble -> Recovering -> Standing
--   any      -> Frozen    (freeze ray: rigid ice statue)
--   Ragdoll  -> Out       (a hard knock to the head, or a huge hit: out cold for a few seconds)
--
-- A lab dummy (it has a Home) also gets about on its own (see the brain below):
--   Standing -> Walking   (away from home: walks back, limping on one broken leg)
--   Standing -> Fleeing   (hurt a moment ago and someone comes close: runs away from them)
--   Ragdoll  -> Crawling  (both legs broken: drags itself along on its arms)
-- The simulator only moves the body (pelvis height, heading, speed); every screen animates the
-- legs and arms itself (DummyLife), because Transform does not replicate.
--
-- Limbs can break (noodle limbs): the joint stays floppy until healed.
--
-- It runs on the machine that simulates the rig: the owning player's client, or the server for
-- unowned dummies. Joint Transform does not replicate, so poses only exist on the simulator.
-- Which joints are kinematic changes the body's assemblies; the simulator reports every change
-- through onTransition so the server can mirror it (see Topology) and replication stays exact.

local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Tone = require(script.Parent.Tone)
local Config = require(script.Parent.Config)
local Poses = require(script.Parent.Poses)
local Anatomy = require(script.Parent.Parent.Anatomy)
local GunThreat = require(script.Parent.Parent.GunThreat)
local GameConfig = require(script.Parent.Parent.Config)

export type State = "Standing" | "Walking" | "Fleeing" | "Crawling" | "Flinch" | "Stumble" | "Ragdoll" | "Out" | "GettingUp" | "Recovering" | "Frozen"

type Ramp = { [AnimationConstraint]: { strength: number, damping: number } }

type Rig = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	pelvis: BasePart,
	chest: BasePart,
	joints: { [string]: AnimationConstraint },
	parts: { BasePart },
	mass: number,
	standOffset: number,
	balance: AlignOrientation,
	lift: AlignPosition,
	drive: LinearVelocity, -- moves the body along the ground while walking, fleeing or crawling
	created: { Instance },
	connections: { RBXScriptConnection },
	state: State,
	stateTime: number,
	calmTime: number,
	ramp: Ramp,
	rampBalanceFrom: number,
	rampDuration: number,
	hitSide: number,
	hitRegion: Poses.Region,
	hitLimbSide: number, -- +1 right limb, -1 left limb (arm and leg hits)
	hitSpot: string?, -- F2: Poses.spotOf
	hitVariant: number?, -- F2: 1 to 3, never the same twice in a row
	hitStrength: number?, -- F2: 0.6 (light) to 3 (heavy)
	airborne: boolean,
	groundY: number,
	sinkCheckAt: number, -- stateTime of the last sunk-legs check (Standing)
	faceDown: boolean,
	rayParams: RaycastParams,
	broken: { [string]: boolean },
	frozenWelds: { WeldConstraint }?, -- only when this machine made the welds
	frozenLooks: { [BasePart]: { color: Color3, material: Enum.Material } }?,
	held: number, -- grab handles currently holding the rig
	limpProfile: string, -- "Ragdoll" | "Airborne" | "Held" while in the Ragdoll state
	speedCap: number, -- after a hit: the body may not go faster than the hit sent it...
	speedCapUntil: number, -- ...until this time (os.clock)
	speedCapHard: boolean, -- a physical hit (prop, machine): also in the air, no carry-over
	stayDown: boolean, -- lies limp until told to get up (a player who ragdolled on purpose)
	lastHitAt: number, -- os.clock of the last hit that hurt (a hurt dummy runs from people)
	koUntil: number, -- out cold until (os.clock)
	lastImpulseAt: number, -- os.clock of the last hit or push (impacts are measured after it)
	lastImpactAt: number, -- os.clock of the last impact that hurt
	impactSpeeds: { [BasePart]: Vector3 }, -- last step's velocities of the parts impacts are read on
	impactCheckedAt: number,
	pendingLimb: BasePart?, -- struck hard while being launched: breaks at the impact
	pendingKO: boolean, -- knocked hard while being launched: out cold at the impact
	pendingUntil: number,
	fleeFrom: Vector3?, -- where the danger is while fleeing
	fleeUntil: number,
	fledAt: number, -- when it last stopped fleeing (it does not flee again straight away)
	gunFledAt: number, -- when it last ran from a gun (it keeps its distance a while)
	gunLookAt: number, -- next look for a gun (a few times a second)
	gunWary: boolean, -- keeping away from a gun pointed at its home (till the next look)
	panicking: boolean, -- running from something it saw or heard (PanicFrom), not from a person
	speed: number, -- current ground speed while getting about (studs/s), eased
	heading: Vector3, -- flat direction it faces while getting about
	stuckTime: number, -- s without progress towards the goal (steers round obstacles)
	bestDistance: number,
	steer: number, -- detour angle (radians) around something in the way
	steerUntil: number, -- keeps to the detour until this time
	arriveTime: number, -- s at home turning to face the lab
	-- (V9-P fix round 1.)
	limpUntil: number?, -- a leg round: it limps on until then (SHOT_FLINCH)
	lastShotDir: Vector3?, -- the last round's push (flat), carried into the death fall
	lastShotAt: number?,
	bracing: boolean?, -- falling, about to land: arms out (Poses.catch)
	catchUntil: number?, -- landed from a brace: the arms keep their tone until then
	pushedAt: number?, -- the last ActiveRagdoll.push (a fan, a conveyor): no settle assist just after
	swaySeed: number?, -- a hurt body's own sway phase (swayUp)
}

-- V9-0ac fix round 1 (SHOT_FLINCH):
local LEG_LIMP_TIME = 4 -- s a leg round makes it limp on
local GUN_LOCAL_MAX = 28 -- studs/s a round's own jerk may give the struck part (a hand weighs 1/50 of the trunk)
local DEATH_PUSH = 9 -- studs/s the killing round's push carries into the fall (it falls away from the shot)
local DEATH_PUSH_WINDOW = 0.8 -- s after a round that a death still counts as that round's

-- Hit thresholds as change in body speed (studs/s) that the impulse would give the whole body.
local FLINCH_MAX = 10
local STUMBLE_MAX = 30
local MAX_LINEAR_SPEED = Config.MAX_LINEAR_SPEED
local MAX_ANGULAR_SPEED = 40
local TIP_TO_RAGDOLL_DEG = 55
local CALM_SPEED = 1.5
local CALM_TIME = 0.6
local MIN_RAGDOLL_TIME = 1.2
local AIR_CLEARANCE = Config.AIR_CLEARANCE
local GETUP_TIME = 1.15
local GETUP_FIRST_STAGE = 0.55 -- kneel (face down) or sit up (face up), then rise
local MUSCLE_TORQUE = 3000
-- Share of a hit that moves the whole body; the rest hits the struck part.
local BODY_SHARE: { [string]: number } = { Flinch = 0.1, Stumble = 0.55, Ragdoll = 0.75 }
-- Noodle limbs: a hard enough hit straight on a limb breaks the joint above it.
local BREAK_LOCAL_SPEED = 250 -- studs/s the struck limb alone would get (Launch yes, Shove no)
local MAX_BROKEN = 2
-- Hurt by the landing, not the launch: a hit that sends the body flying (the whole body gets at least
-- LAUNCH_SPEED studs/s, after the floor has taken any push into it) does no damage itself; the damage
-- comes when the body hits something hard, measured as the speed a part loses in one step (a floor,
-- a wall, a ceiling, a fall from a tower). A blow that cannot send it anywhere (a hammer on a body
-- lying on the floor) hurts at once.
local LAUNCH_SPEED = 30
local IMPACT_MIN_SPEED = 18 -- studs/s a part must have had for its stop to count as an impact
local BREAK_IMPACT = 52 -- a limb that loses this much speed at once breaks
local HEAD_KO_IMPACT = 46 -- the head stopping this hard: out cold
local KO_IMPACT = 68 -- the whole body (pelvis) stopping this hard: out cold
local IMPACT_GAP = 0.4 -- s between two impacts that hurt (one landing is one impact)
local IMPACT_AFTER_HIT = 0.25 -- s after a hit before stops count (the hit itself, and the body yanking the struck part back, change speeds)
-- What the launching hit did is not lost: the limb it struck hard breaks, and a knock to the head
-- (or a huge hit) knocks it out, when the flight ends: the trunk's (pelvis or head) velocity changing
-- by this much in one step, or the body coming to rest (a limb flailing in the air does not count).
local PENDING_IMPACT = 22
local PUSH_IMPULSE_MIN = 15 -- studs/s: a push smaller than this (wind, a magnet) is not a hit
local PENDING_TIME = 5 -- s a pending injury waits for its impact
local BREAKABLE: { [string]: string } = { -- struck part -> joint that breaks
	LeftUpperArm = "LeftShoulder",
	RightUpperArm = "RightShoulder",
	LeftLowerArm = "LeftElbow",
	RightLowerArm = "RightElbow",
	LeftHand = "LeftElbow",
	RightHand = "RightElbow",
	LeftUpperLeg = "LeftHip",
	RightUpperLeg = "RightHip",
	LeftLowerLeg = "LeftKnee",
	RightLowerLeg = "RightKnee",
	LeftFoot = "LeftKnee",
	RightFoot = "RightKnee",
}
local NOODLE_STRENGTH = 0.012
local GROUND_PUSH_MAX = 10 -- studs/s a hit may push a grounded body down into the floor
local BODY_FRICTION = 0.75
-- (SURFACE_GRIP, owner 1 Dec "better physics, the number 1 thing players look for": at weight 3 the body's own grip won
-- on every floor, so ice, wood, grass and plastic all stopped a body the same way. At 1 the floor counts as much as the
-- body: a body skids on ice, slides further on plastic and grips grass; the settle assist still calms it at rest.)
local BODY_FRICTION_WEIGHT = if (GameConfig :: any).SURFACE_GRIP then 1 else 3 -- the body's friction against the floor's
-- (Physics pass, owner 1 Dec: four more things the leading ragdoll games do, each behind its Config switch.)
local GAME_LAND_TUMBLE = (GameConfig :: any).LAND_TUMBLE == true -- a fast landing rolls the body on instead of a flat stop
local GAME_LIMB_DRAG = (GameConfig :: any).LIMB_DRAG == true -- hands, forearms, feet and shins trail in the air
local GAME_BODY_KNOCK = (GameConfig :: any).BODY_KNOCK == true -- a flying body knocks over a standing one it hits
local GAME_JOINT_RANGE = (GameConfig :: any).JOINT_RANGE == true -- hips, ankles and waist bend as far as a person's
local TUMBLE_MIN = 14 -- studs/s along the ground at landing before it rolls on
local TUMBLE_SPIN = 0.32 -- rad/s of roll per stud/s along the ground
local TUMBLE_MAX = 9 -- rad/s at most
local DRAG_PARTS = { LeftHand = 0.9, RightHand = 0.9, LeftLowerArm = 0.6, RightLowerArm = 0.6, LeftFoot = 0.7, RightFoot = 0.7, LeftLowerLeg = 0.4, RightLowerLeg = 0.4 }
local DRAG_MIN = 18 -- studs/s before the air pulls the ends back
local KNOCK_MIN = 24 -- studs/s a flying body must have to knock another over
local KNOCK_REACH = 3.2 -- studs from its pelvis to the other's
local KNOCK_SHARE = 0.45 -- of its speed passed on
local FROZEN_TIME = Config.FROZEN_TIME
local ICE_COLOR = Config.ICE_COLOR
-- Getting about: tuning in Config.GetAbout.
local GetAbout = Config.GetAbout
local WALK_SPEED = GetAbout.WALK_SPEED
local GAME_PERSONA_WALK = (GameConfig :: any).PERSONA_WALK == true -- R3
local GAME_CPR_STILL = (GameConfig :: any).CPR_STILL == true -- F93
local GAME_BOWL_BALL = (GameConfig :: any).BOWL_BALL == true -- F91
local LIMP_SPEED = GetAbout.LIMP_SPEED
local CRAWL_SPEED = GetAbout.CRAWL_SPEED
local FLEE_SPEED = GetAbout.FLEE_SPEED
local LIMP_FLEE_SPEED = GetAbout.LIMP_FLEE_SPEED
local CRAWL_FLEE_SPEED = GetAbout.CRAWL_FLEE_SPEED
local SPEED_EASE = GetAbout.SPEED_EASE
local HOME_LEAVE = GetAbout.HOME_LEAVE
local HOME_ARRIVE = GetAbout.HOME_ARRIVE
local STAND_MIN = 1.5 -- (PHYSICS_DEEP 2b: the least time in Standing before it walks off again)
local ARRIVE_TURN_MAX = GetAbout.ARRIVE_TURN_MAX
local LOOK_AROUND_TIME = GetAbout.LOOK_AROUND_TIME
local FLEE_RADIUS = GetAbout.FLEE_RADIUS
local FLEE_MEMORY = GetAbout.FLEE_MEMORY
local FLEE_TIME = GetAbout.FLEE_TIME
local FLEE_REST = GetAbout.FLEE_REST
local GUN_FLEE = 2.5 -- s a coward runs from a gun held out close by (round 3, M3)
local GUN_WARY = 20 -- s after running from a gun that a coward keeps away from one pointed at its home
local CRAWL_HEIGHT = GetAbout.CRAWL_HEIGHT
local WALK_HOVER = GetAbout.WALK_HOVER
local LEDGE_DROP = GetAbout.LEDGE_DROP
local STUCK_DETOUR = GetAbout.STUCK_DETOUR
local DETOUR_ANGLE = GetAbout.DETOUR_ANGLE
local DETOUR_TIME = GetAbout.DETOUR_TIME
local CRAWL_PITCH = GetAbout.CRAWL_PITCH
local TRIP_DEG = GetAbout.TRIP_DEG
local KO_HEAD_SPEED = GetAbout.KO_HEAD_SPEED
local KO_SPEED = GetAbout.KO_SPEED
local KO_MIN = GetAbout.KO_MIN
local KO_MAX = GetAbout.KO_MAX
local LEG_JOINTS = { Left = { "LeftHip", "LeftKnee" }, Right = { "RightHip", "RightKnee" } }

local ActiveRagdoll = {}

-- Effects listener: ("Land" | "Break" | "Shatter", model, position, speed).
ActiveRagdoll.onEvent = nil :: ((kind: string, model: Model, position: Vector3, speed: number) -> ())?
-- V8-0.2: hits left that knock a dummy flat whatever they are (the client sets it for a newcomer).
ActiveRagdoll.firstHitsLeft = 0
-- True only around the player's own hit (PokeController): hazards, the mace, visitors and server
-- hits never use up the first hits (blind review, 21 Nov).
ActiveRagdoll.ownHit = false
ActiveRagdoll.FIRST_HIT_PUSH = 20 -- studs/s (Config.FIRST_HIT_PUSH; the client copies it)
-- Topology listener: called on every state change and every break/heal with the new state and
-- the list of broken joints. The owning client forwards this to the server.
ActiveRagdoll.onTransition = nil :: ((model: Model, state: State, broken: { string }, held: boolean) -> ())?

-- More topology listeners (a player's own body); each gets the same calls as onTransition.
local transitionListeners: { (model: Model, state: State, broken: { string }, held: boolean) -> () } = {}

function ActiveRagdoll.addTransitionListener(listener: (model: Model, state: State, broken: { string }, held: boolean) -> ()): () -> ()
	table.insert(transitionListeners, listener)
	return function()
		local i = table.find(transitionListeners, listener)
		if i then
			table.remove(transitionListeners, i)
		end
	end
end

local rigs: { [Model]: Rig } = {}
local connection: RBXScriptConnection? = nil

local function gravityTorque(rig: Rig, factor: number): number
	return factor * rig.mass * Config.NORMAL_GRAVITY * 3
end

local function tiltDegrees(rig: Rig): number
	local up = rig.pelvis.CFrame.UpVector.Y
	return math.deg(math.acos(math.clamp(up, -1, 1)))
end

local function torsoSpeed(rig: Rig): number
	return math.max(rig.pelvis.AssemblyLinearVelocity.Magnitude, rig.chest.AssemblyLinearVelocity.Magnitude)
end

-- V9-P2: a limp body lying on the ground and only slowly moving loses its energy the way a soft
-- body does (no long rolling and rocking after a big fall): every assembly's speed and spin ease
-- off by SETTLE_DAMP per second below SETTLE_SPEED. Flying, held or fast bodies are never touched.
-- Limp bodies this machine simulates that are still moving (Ragdoll/Out): their pelvis positions, gathered
-- every frame by update (fix round 2: the heap bound is per heap, not per machine).
local limpMoving: { Vector3 } = {}
local function heapAround(at: Vector3, radius: number): number
	local n = 0
	local r2 = radius * radius
	for _, p in limpMoving do
		local d = p - at
		if d:Dot(d) < r2 then
			n += 1
		end
	end
	return n
end
-- Whether the settle assist may act (pure; T185 checks every rule): not in a time bubble, not in low
-- gravity, not just after a push, not on a body that bounces by its kind, not in a big moving heap, only on
-- a flat floor that is not bouncy.
function ActiveRagdoll.settleAllowed(timeScale: number, gravity: number, sincePush: number, ownBounce: number, heap: number, floorNormalY: number, floorBounce: number): boolean
	local P = (GameConfig :: any).PHYSICS
	if not ((GameConfig :: any).PHYSICS_V9 and P and P.SETTLE_DAMP) then
		return false
	end
	return timeScale == 1 and gravity >= (P.SETTLE_MIN_GRAVITY or 150) and sincePush >= 0.4 and ownBounce <= 0.5
		and heap <= (P.SETTLE_MAX_BODIES or math.huge) and floorNormalY >= (P.SETTLE_FLAT or 0.9) and floorBounce <= 0.5
end

local function settle(rig: Rig, dt: number)
	local P = (GameConfig :: any).PHYSICS
	if not ((GameConfig :: any).PHYSICS_V9 and P and P.SETTLE_DAMP) then
		return
	end
	local pelvisV = rig.pelvis.AssemblyLinearVelocity
	local pelvisW = rig.pelvis.AssemblyAngularVelocity
	local rest = P.SETTLE_REST or 0.15
	-- (Fix round 2: a body already at rest, asleep or nearly, costs nothing here: no ray, no table.)
	if pelvisV.Magnitude < rest and pelvisW.Magnitude < rest then
		return
	end
	if pelvisV.Magnitude > P.SETTLE_SPEED * 3 then
		return -- (cheap early out: far too fast either way)
	end
	-- (Fix round 1: never where slow motion or a float is the point: a time bubble keeps its own clock,
	-- Zero-G and the owner's low gravity float bodies on purpose; nor while something keeps pushing it:
	-- a fan, a conveyor, a magnet, the gravity hole. Fix round 2: nor a body that bounces by its kind,
	-- GOD MODE's BOUNCY.)
	-- (A big heap is left to the solver, bodies in it stop each other: fix round 1 measured an assisted
	-- 20-body heap at a third more solver time. Fix round 2: counted round this body, not machine-wide.)
	local tsAttr = rig.model:GetAttribute("TimeScale")
	local ts = if type(tsAttr) == "number" then tsAttr else 1
	local sincePush = os.clock() - (rig.pushedAt or 0)
	local ownBounce = rig.pelvis.CurrentPhysicalProperties.Elasticity
	local heap = heapAround(rig.pelvis.Position, P.SETTLE_HEAP_RADIUS or 12)
	if not ActiveRagdoll.settleAllowed(ts, Workspace.Gravity, sincePush, ownBounce, heap, 1, 0) then
		return
	end
	-- What it lies on: only a flat, not bouncy floor; braked against the floor's own motion at the
	-- contact (a truck bed, a turning platform, an anchored conveyor belt with its set speed), so a body
	-- riding it rides along instead of sliding off.
	local hit = Workspace:Raycast(rig.pelvis.Position, Vector3.new(0, -(P.SETTLE_PROBE or 4), 0), rig.rayParams)
	if not hit then
		return
	end
	local support = hit.Instance
	local base = Vector3.zero
	local baseW = Vector3.zero
	local floorBounce = 0
	if support:IsA("BasePart") then
		floorBounce = support.CurrentPhysicalProperties.Elasticity -- (the Bouncy Floor: its bounces are the point)
		base = support:GetVelocityAtPosition(hit.Position)
		baseW = support.AssemblyAngularVelocity
	end
	if not ActiveRagdoll.settleAllowed(ts, Workspace.Gravity, sincePush, ownBounce, heap, hit.Normal.Y, floorBounce) then
		return
	end
	if (pelvisV - base).Magnitude > P.SETTLE_SPEED then
		return
	end
	local k = math.exp(-P.SETTLE_DAMP * dt)
	for _, part in rig.parts do
		local root = part.AssemblyRootPart
		if root == part and not root.Anchored then
			-- (Fix round 1: a part already all but still is left alone, so the body can fall asleep.)
			local v = root.AssemblyLinearVelocity - base
			local w = root.AssemblyAngularVelocity - baseW
			if v.Magnitude > rest or w.Magnitude > rest then
				root.AssemblyLinearVelocity = base + v * k
				root.AssemblyAngularVelocity = baseW + w * k
			end
		end
	end
end

local function brokenList(rig: Rig): { string }
	local list = {}
	for name in rig.broken do
		table.insert(list, name)
	end
	table.sort(list)
	return list
end

local function emit(kind: string, rig: Rig, position: Vector3, speed: number)
	local listener = ActiveRagdoll.onEvent
	if listener then
		task.spawn(listener, kind, rig.model, position, speed)
	end
end

local function reportTransition(rig: Rig)
	rig.model:SetAttribute("RagdollState", rig.state)
	rig.model:SetAttribute("Held", rig.held > 0)
	local listener = ActiveRagdoll.onTransition
	local broken = brokenList(rig)
	if listener then
		task.spawn(listener, rig.model, rig.state, broken, rig.held > 0)
	end
	for _, extra in transitionListeners do
		task.spawn(extra, rig.model, rig.state, broken, rig.held > 0)
	end
end

-- (LEG_ONE_WRITER: a pose that does not name a leg joint (a mood's upper body: Angry, Box, a gesture) reset the hips, knees
-- and ankles to straight every physics step, while DummyLife set the walk or stance on the same joints every frame, so
-- the legs flipped between the two: the "legs bug" in bursts. Now, while the body stands, walks or flees, a pose leaves
-- the leg joints it does not name to DummyLife.)
local LEG_ONE_WRITER = (require(script.Parent.Parent:WaitForChild("Config")) :: any).LEG_ONE_WRITER == true
local function legJoint(name: string): boolean
	return string.find(name, "Hip", 1, true) ~= nil or string.find(name, "Knee", 1, true) ~= nil or string.find(name, "Ankle", 1, true) ~= nil
end
local function applyPose(rig: Rig, pose: Poses.Pose)
	local upright = LEG_ONE_WRITER and (rig.state == "Standing" or rig.state == "Walking" or rig.state == "Fleeing")
	if upright and pose == Poses.REST then
		-- (LEGS_WHILE_MOVING, PC 28 Nov: the LegJitter detector caught knees flipping EVERY frame (20-30 reversals a second)
		-- on bodies in the Standing state running to their watch spot at Pace 1.8: their pose was REST, so this straightened
		-- the legs each physics step while DummyLife drew the run gait on the same joints. REST leaves the legs to DummyLife
		-- while the body moves; standing still, REST still straightens them.)
		local v = rig.pelvis.AssemblyLinearVelocity
		upright = (GameConfig :: any).LEGS_WHILE_MOVING == true and Vector3.new(v.X, 0, v.Z).Magnitude > 2
	end
	for name, joint in rig.joints do
		if upright and pose[name] == nil and not rig.broken[name] and legJoint(name) then
			continue
		end
		joint.Transform = if rig.broken[name] then CFrame.identity else (pose[name] or CFrame.identity)
	end
end

-- SERVER_GAIT (owner 28 Nov: "they have no walk animation, they are completely stiff"). The walk cycle (real R15 walk and
-- run clips) is drawn by Client/DummyLife on the screen that SIMULATES the body: only there do joint targets move the
-- physics legs. A body the SERVER simulates (visitors, the crowd, bodies in machines or sent off by the near cap, any
-- body whose player left) had nobody stepping its legs: it slid along stiff. Now, on the server only, a moving upright
-- body gets a plain walk cycle on its hips, knees and shoulders, timed by the distance it really covers (no sliding).
local GAME_SERVER_GAIT = (require(script.Parent.Parent:WaitForChild("Config")) :: any).SERVER_GAIT == true
local IS_SERVER = game:GetService("RunService"):IsServer()
local function serverGait(rig: Rig, dt: number)
	local R: any = rig
	local v = rig.pelvis.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	R.gaitSpeed = (R.gaitSpeed or 0) + (speed - (R.gaitSpeed or 0)) * (1 - math.exp(-8 * dt))
	local running = R.gaitSpeed > 9
	local stride = if running then 9.4 else 4.7
	R.gaitPhase = ((R.gaitPhase or 0) + R.gaitSpeed * dt / stride) % 1
	local amount = math.clamp(R.gaitSpeed / 2.5, 0, 1)
	local p = R.gaitPhase * math.pi * 2
	local s, c = math.sin(p), math.cos(p)
	local swing = (if running then 38 else 26) * amount
	local function set(name: string, x: number)
		local j = rig.joints[name]
		if j and not rig.broken[name] then
			j.Transform = CFrame.Angles(math.rad(x), 0, 0)
		end
	end
	set("RightHip", swing * s)
	set("LeftHip", -swing * s)
	set("RightKnee", -(8 + (if running then 50 else 32) * math.max(0, -s)) * amount)
	set("LeftKnee", -(8 + (if running then 50 else 32) * math.max(0, s)) * amount)
	set("RightAnkle", 6 * c * amount)
	set("LeftAnkle", -6 * c * amount)
	set("RightShoulder", -swing * 0.7 * s)
	set("LeftShoulder", swing * 0.7 * s)
	set("RightElbow", (12 + 10 * math.max(0, s)) * amount)
	set("LeftElbow", (12 + 10 * math.max(0, -s)) * amount)
end

local function isAirborne(rig: Rig): boolean
	local hit = Workspace:Raycast(rig.pelvis.Position, Vector3.new(0, -AIR_CLEARANCE, 0), rig.rayParams)
	return hit == nil
end

-- Broken joints always dangle, whatever the state wants.
local function applyBroken(rig: Rig)
	for name in rig.broken do
		local joint = rig.joints[name]
		if joint then
			joint.IsKinematic = false
			joint.AngularStrength = NOODLE_STRENGTH
			joint.AngularDamping = 0.25
			joint.LinearStrength = 0
			joint.MaxTorque = MUSCLE_TORQUE
		end
	end
end

local function setJoint(joint: AnimationConstraint, t: Tone.JointTone, hasSocket: boolean)
	joint.MaxTorque = t.maxTorque
	joint.AngularStrength = t.strength
	joint.AngularDamping = t.damping
	-- With a BallSocket holding the joint together, the muscle should only rotate.
	joint.LinearStrength = if hasSocket then 0 else t.strength
	joint.LinearDamping = t.damping
	if not hasSocket then
		-- The root joint must also hold position: a player's avatar comes with MaxForce 0 there,
		-- and its HumanoidRootPart (no collisions) would drop through the floor and be destroyed.
		joint.MaxForce = math.max(joint.MaxForce, 1e6)
	end
	joint.IsKinematic = t.kinematic
end

-- V9-2c: the time a body runs at on this screen (a time bubble: Client/SlowMotion sets the model's
-- TimeScale here, locally; 1 anywhere else).
local function timeScaleOf(rig: Rig): number
	local ts = rig.model:GetAttribute("TimeScale")
	return if type(ts) == "number" and ts > 0 then ts else 1
end

-- V9-P3: a hurt body's muscles give. 0 (whole) .. 1 (about to drop), from what VitalsService publishes:
-- Damage (the hits so far, of BODY_HP 100, wearing off) and Blood (bleeding). It sways on its feet and
-- walks slower (swayUp, updateMoving).
local function hurtOf(rig: Rig): number
	if not (GameConfig :: any).PHYSICS_V9 then
		return 0
	end
	local damage = rig.model:GetAttribute("Damage")
	local blood = rig.model:GetAttribute("Blood")
	local fromDamage = if type(damage) == "number" then math.clamp((damage - 10) / 60, 0, 1) else 0
	local fromBlood = if type(blood) == "number" then math.clamp((95 - blood) / 50, 0, 1) else 0
	return math.max(fromDamage, fromBlood)
end

-- The "up" a hurt body balances towards: a slow wander of up to ~12 degrees, each body in its own phase.
local function swayUp(rig: Rig, hurt: number, up: Vector3): Vector3
	if hurt <= 0 then
		return up
	end
	rig.swaySeed = rig.swaySeed or math.random() * 1000
	local seed = rig.swaySeed :: number
	local t = os.clock()
	local amp = 0.05 + 0.17 * hurt
	local side = rig.heading:Cross(up)
	if side.Magnitude < 1e-3 then
		return up
	end
	return (up + side.Unit * math.noise(t * 0.9, seed) * amp * 2 + rig.heading * math.noise(t * 0.7, seed + 50) * amp * 2).Unit
end

-- V9-0ac fix round 2: a leg round a while ago, as the server noted it on the body (LegShotLeft /
-- LegShotRight, server time; every screen sees it, whoever simulates the body): +1 right, -1 left, 0 none.
function ActiveRagdoll.legShotSide(model: Model): number
	local now = Workspace:GetServerTimeNow()
	local right = model:GetAttribute("LegShotRight")
	local left = model:GetAttribute("LegShotLeft")
	local r = type(right) == "number" and now - right < LEG_LIMP_TIME
	local l = type(left) == "number" and now - left < LEG_LIMP_TIME
	return if r and not l then 1 elseif l and not r then -1 elseif r and l then 1 else 0
end
local function legShotRecent(model: Model): number
	if not (GameConfig :: any).SHOT_FLINCH then
		return 0
	end
	return ActiveRagdoll.legShotSide(model)
end

-- An orientation from an up and a heading, made square (the up may lean towards the heading).
local function uprightFrame(up: Vector3, heading: Vector3): CFrame
	local back = -heading
	local y = back - up * back:Dot(up)
	if y.Magnitude < 1e-3 then
		return CFrame.fromMatrix(Vector3.zero, up, back)
	end
	return CFrame.fromMatrix(Vector3.zero, up, y.Unit)
end

local function applyProfile(rig: Rig, profile: string)
	for name, joint in rig.joints do
		local t = Tone.get(profile, name)
		if t then
			setJoint(joint, t, name ~= "Root")
		end
	end
	applyBroken(rig)
	local factor = Tone.balance(profile)
	rig.balance.MaxTorque = gravityTorque(rig, factor)
	rig.balance.Enabled = factor > 0
end

-- After a hit the body may not slide along faster than the hit sent it (plus some slack). Whatever
-- hit it (a heavy ball rolling on, a machine still pushing) can wedge a limb against the floor, and
-- the solver then fires the whole body along the ground far faster than any hit asked for. Only the
-- horizontal speed is governed: falling stays free.
local HIT_SPEED_SLACK = 1.2
local HIT_SPEED_EXTRA = 6
local HIT_SPEED_HOLD = 0.9 -- s
local HIT_SPEED_CARRY = 15 -- studs/s of earlier sliding a hit may add to

local function governSpeed(rig: Rig)
	-- After a toy hit only a body on the floor is governed (thrown and launched bodies fly freely).
	-- After a physical hit (a prop or a machine, which also shoves the body through the collision
	-- itself) the cap holds in the air too.
	if os.clock() > rig.speedCapUntil or (not rig.speedCapHard and isAirborne(rig)) then
		return
	end
	local momentum = Vector3.zero
	local mass = 0
	for _, part in rig.parts do
		local v = part.AssemblyLinearVelocity
		momentum += Vector3.new(v.X, 0, v.Z) * part.Mass
		mass += part.Mass
	end
	if mass <= 0 then
		return
	end
	local speed = (momentum / mass).Magnitude
	if speed > rig.speedCap then
		local k = rig.speedCap / speed
		for _, part in rig.parts do
			local v = part.AssemblyLinearVelocity
			part.AssemblyLinearVelocity = Vector3.new(v.X * k, v.Y, v.Z * k)
		end
	end
end

local function clampVelocities(rig: Rig, maxSpeed: number?)
	-- (V8-1.1: a push may allow more, for the human cannon's long arc on the player's own body.)
	local cap = math.max(MAX_LINEAR_SPEED, maxSpeed or 0)
	for _, part in rig.parts do
		local v = part.AssemblyLinearVelocity
		if v.Magnitude > cap then
			part.AssemblyLinearVelocity = v.Unit * cap
		end
		local w = part.AssemblyAngularVelocity
		if w.Magnitude > MAX_ANGULAR_SPEED then
			part.AssemblyAngularVelocity = w.Unit * MAX_ANGULAR_SPEED
		end
	end
end

-- World/Feel v2 (Config.FEEL_V2): the limb guard, every step on the machine that simulates the body.
-- The genre's top complaint is a ragdoll that "explodes" or flings a limb into the sky: one limb
-- (its own assembly, on its ball socket) gets a speed the rest of the body does not have, from a
-- deep overlap or a solver kick. A limb may move at most LIMB_REL_MAX studs/s against the pelvis and
-- spin at most LIMB_SPIN_MAX rad/s; the whole body keeps its own speed (a launch flies as before).
-- Not while held (a grab drags a limb on purpose) or frozen (welded ice). A body whose pelvis has
-- no sane velocity (NaN) is left alone (Lab brings lost bodies home), and so is one with a limb cut
-- off (Config.SEVERING).
local LIMB_GUARD = GameConfig.FEEL_V2 == true
local LIMB_REL_MAX = 110
local LIMB_SPIN_MAX = 32
ActiveRagdoll.LIMB_REL_MAX = LIMB_REL_MAX
local FLINCH_REL_MAX = 55 -- (V9-0ac fix round 2: a flinching limb's top speed against the pelvis)
local EXPLOSION_FACTOR = 1.5 -- a limb this far over LIMB_REL_MAX is a solver explosion, not a swing
ActiveRagdoll.FLINCH_REL_MAX = FLINCH_REL_MAX
ActiveRagdoll.explosions = 0 -- (counted by guardLimbs on this machine; the bench reads it)
ActiveRagdoll.LIMB_SPIN_MAX = LIMB_SPIN_MAX
-- Row 5 (RAGDOLL_FEEL "PERFECT physics"; Config.HARD_PHYS): two hard checks on the machine that simulates the body.
-- 1. The watchdog: a part with a NaN or runaway position or speed (a solver blow-up) gets its speed zeroed, and the
--    body goes back to its last good place.
-- 2. No tunnelling: a fast body (over 70 studs/s) is ray-checked from its last pelvis position to this one; if the step
--    crossed a wall or a floor, the body is put back just short of it and its speed into the surface is taken off (the
--    rest of its speed stays, so it slides along or bounces, never passes through).
local GAME_HARD_PHYS = (require(script.Parent.Parent:WaitForChild("Config")) :: any).HARD_PHYS == true
local TUNNEL_SPEED = 70
local function bad(v: Vector3): boolean
	return v.X ~= v.X or v.Y ~= v.Y or v.Z ~= v.Z or v.Magnitude > 1e5
end
local function hardChecks(rig: Rig)
	local r: any = rig
	local pelvis = rig.pelvis
	local pos = pelvis.Position
	local vel = pelvis.AssemblyLinearVelocity
	if bad(pos) or bad(vel) or bad(pelvis.AssemblyAngularVelocity) then
		for _, part in rig.parts do
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
		end
		local good = r.lastGoodAt
		if good then
			pcall(function()
				rig.model:PivotTo(CFrame.new(good + Vector3.new(0, 2, 0)))
			end)
		end
		return
	end
	local last = r.lastGoodAt
	r.lastGoodAt = pos
	if not last or rig.held > 0 or rig.state == "Frozen" or vel.Magnitude < TUNNEL_SPEED then
		return
	end
	local step = pos - last
	if step.Magnitude < 0.5 or step.Magnitude > 60 then
		return -- (still, or a teleport: not a tunnel)
	end
	local hit = Workspace:Raycast(last, step, rig.rayParams)
	local wall = hit and hit.Instance
	if wall and (hit :: RaycastResult).Material ~= Enum.Material.Water and (wall:IsA("Terrain") or (wall:IsA("BasePart") and wall.Anchored and wall.CanCollide)) then -- (only the world: walls, floors, the tower; never another body or a loose prop)
		local back = (hit :: RaycastResult).Position + (hit :: RaycastResult).Normal * 1.6 - pos
		for _, part in rig.parts do
			part.CFrame += back
			local v = part.AssemblyLinearVelocity
			local into = v:Dot((hit :: RaycastResult).Normal)
			if into < 0 then
				part.AssemblyLinearVelocity = v - (hit :: RaycastResult).Normal * into * 1.3 -- (a little bounce back off it)
			end
		end
		r.lastGoodAt = pelvis.Position
	end
end

-- CALM_GUARD (owner 28 Nov: "ragdolls bug around all over and fly around"). An UPRIGHT living body (Standing, Walking,
-- Fleeing) that nothing hit, shoved, held or rides moves at most at its flee speed (7.5 studs/s). If one suddenly goes
-- over CALM_FLING_SPEED sideways (or UP over CALM_FLING_VY), something in the world or another system threw it: a prop it
-- stands in, another body, a pose fighting a bench. It is stopped and put back where it last stood calmly, and the
-- cause is written on the body (attribute FlingWhy: its state, what it touched, which systems held it) and warned once,
-- so the exact cause can be read in Studio and fixed at its source.
local GAME_CALM_GUARD = (require(script.Parent.Parent:WaitForChild("Config")) :: any).CALM_GUARD == true
local GAME_TELEPORT_LIFT = (require(script.Parent.Parent:WaitForChild("Config")) :: any).TELEPORT_LIFT_RESET == true
-- (LIFT_LEASH, owner 28 Nov: "I shot one, and then it flies further and further away"; CALM_GUARD's boot fling. Measured on
-- the PC: a STANDING body's lift (AlignPosition) pointed 247-311 studs away and dragged it across the map at 42 studs/s.
-- The cause: a body the server parks (Parked) or a far body the phone LOD skips is not stepped, so when the server moves
-- it (a set-down, PathSwap, Unstick, a vehicle home move) nothing moves its lift along, and TELEPORT_LIFT_RESET only sees
-- jumps between two of ITS steps. Now every frame, before any skip, an upright unseated body whose lift is more than
-- LIFT_LEASH studs away (flat) gets it back under its pelvis and starts still. It replaces nothing: it catches what
-- TELEPORT_LIFT_RESET and STAND_HOLD cannot see.)
local GAME_LIFT_LEASH = (require(script.Parent.Parent:WaitForChild("Config")) :: any).LIFT_LEASH == true
local LIFT_LEASH = 12
local CALM_FLING_SPEED = 25
local CALM_FLING_VY = 16
ActiveRagdoll.calmFlings = 0
local CALM_SKIP = { "Ridden", "RideTemp", "RideNoCollide", "InMachine", "GyroRide", "MachineHidden", "Flat", "TryFor", "CommandedBy" }
-- (LIMP_GUARD, the council's safety net for "it flies further and further away", 28 Nov: a LIMP body (Ragdoll/Out) that
-- keeps RISING for over 1 s with no hit, push or impulse in that time cannot be falling or thrown: under Roblox gravity a
-- thrown body rises only v/196 s (0.2 s at 40 studs/s). Something holds a force on it. Then every mover left enabled on
-- it (AlignPosition, LinearVelocity, VectorForce, BodyMover) is switched off, it is stopped, and one line says what
-- it was, so the cause is in the log.)
local GAME_LIMP_GUARD = (require(script.Parent.Parent:WaitForChild("Config")) :: any).LIMP_GUARD == true
-- (STAND_STIFF, the cloud's ANSWERS 3 for the owner's #1 look complaint, the side-to-side sway: a body standing still with
-- no mood holds its spot and its uprightness harder: the lift reacts at 45 (was 20) and the balance at 85 (was 40), so
-- small pushes from the legs and the pose die out at once instead of rocking it. Any other state gets the old values.)
local GAME_STAND_STIFF = (require(script.Parent.Parent:WaitForChild("Config")) :: any).STAND_STIFF == true
local function standStiff(rig: Rig)
	local still = rig.state == "Standing" and rig.held == 0 and rig.model:GetAttribute("Mood") == nil and not (rig :: any).seatW
	local lr, br = if still then 45 else 20, if still then 85 else 40
	if rig.lift.Responsiveness ~= lr then
		rig.lift.Responsiveness = lr
	end
	if rig.balance.Responsiveness ~= br then
		rig.balance.Responsiveness = br
	end
end
ActiveRagdoll.limpGuards = 0
-- (LIMP_REASSEMBLE, the owner's flying KO staged 28 Nov: Buzz shots to the head and chest of a body on the plaza; it went
-- Out, then rose 405 studs at 1,687 studs/s with NO mover on it and its head 239 studs from its chest: the joints blew
-- apart (a solver explosion). LIMP_GUARD stopped it, but it hung torn apart in the sky. Now, when the guard trips, every
-- limb is put back on its joint (walked out from the pelvis along the BallSockets' attachments) and the whole body is
-- laid back where it began to rise.)
local GAME_LIMP_REASSEMBLE = (require(script.Parent.Parent:WaitForChild("Config")) :: any).LIMP_REASSEMBLE == true
local function reassemble(rig: Rig, at: Vector3?)
	local m = rig.model
	local socks: { BallSocketConstraint } = {}
	for _, c in m:GetDescendants() do
		if c:IsA("BallSocketConstraint") and c.Attachment0 and c.Attachment1 then
			table.insert(socks, c)
		end
	end
	local placed: { [BasePart]: boolean } = { [rig.pelvis] = true }
	local changed, rounds = true, 0
	while changed and rounds < 20 do
		changed = false
		rounds += 1
		for _, c in socks do
			local a0, a1 = c.Attachment0 :: Attachment, c.Attachment1 :: Attachment
			local p0, p1 = a0.Parent, a1.Parent
			if p0 and p1 and p0:IsA("BasePart") and p1:IsA("BasePart") and not p0.Anchored and not p1.Anchored then
				if placed[p0] and not placed[p1] then
					p1.CFrame = p0.CFrame * a0.CFrame * a1.CFrame:Inverse()
					placed[p1] = true
					changed = true
				elseif placed[p1] and not placed[p0] then
					p0.CFrame = p1.CFrame * a1.CFrame * a0.CFrame:Inverse()
					placed[p0] = true
					changed = true
				end
			end
		end
	end
	if at then
		local pv = m:GetPivot()
		local shift = (at + Vector3.new(0, 1.5, 0)) - rig.pelvis.Position
		m:PivotTo(pv + shift)
	end
	for _, part in rig.parts do
		if not part.Anchored then
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
		end
	end
end
local function limpGuard(rig: Rig)
	local r: any = rig
	local state = rig.state
	if rig.held > 0 or not (state == "Ragdoll" or state == "Out") then
		r.riseSince = nil
		return
	end
	local m = rig.model
	for _, a in CALM_SKIP do
		if m:GetAttribute(a) ~= nil and m:GetAttribute(a) ~= false then
			r.riseSince = nil
			return
		end
	end
	if m:GetAttribute("Held") == true or m:GetAttribute("Curl") == true or m:GetAttribute("InWater") == true then
		r.riseSince = nil -- (InWater: the water lifts it on purpose: buoyancy, DROWN_CARTOON's float up)
		return
	end
	local now = os.clock()
	local last = math.max(rig.lastImpulseAt or -math.huge, rig.lastHitAt or -math.huge, r.pushedAt or -math.huge)
	local vy = rig.pelvis.AssemblyLinearVelocity.Y
	if vy < 4 or now - last < 1 then
		r.riseSince = nil
		return
	end
	if not r.riseSince then
		r.riseSince = now
		r.riseFrom = rig.pelvis.Position
	end
	if now - r.riseSince < 1 then
		return
	end
	r.riseSince = nil
	local found = {}
	for _, d in m:GetDescendants() do
		if (d:IsA("AlignPosition") or d:IsA("LinearVelocity") or d:IsA("VectorForce") or d:IsA("BodyMover")) and (d :: any).Enabled ~= false then
			table.insert(found, d.ClassName .. ":" .. d.Name .. "@" .. (if d.Parent then d.Parent.Name else "?"))
			pcall(function()
				(d :: any).Enabled = false
			end)
		end
	end
	for _, part in rig.parts do
		if not part.Anchored then
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
		end
	end
	if GAME_LIMP_REASSEMBLE then
		pcall(reassemble, rig, r.riseFrom)
	end
	ActiveRagdoll.limpGuards += 1
	m:SetAttribute("LimpGuardAt", now)
	print(string.format("[LIMP_GUARD] %s rose %.0f studs/s for 1 s with no cause; movers off: %s", m.Name, vy, if #found > 0 then table.concat(found, ", ") else "none"))
end

local function calmGuard(rig: Rig)
	local r: any = rig
	local state = rig.state
	if rig.held > 0 or not (state == "Standing" or state == "Walking" or state == "Fleeing") then
		r.calmAt = nil
		return
	end
	local m = rig.model
	for _, a in CALM_SKIP do
		if m:GetAttribute(a) ~= nil and m:GetAttribute(a) ~= false then
			r.calmAt = nil
			return
		end
	end
	if m:GetAttribute("Watch") == "Demo" or m:GetAttribute("Held") == true then
		r.calmAt = nil
		return
	end
	local now = os.clock()
	local v = rig.pelvis.AssemblyLinearVelocity
	if v.Magnitude ~= v.Magnitude then
		return
	end
	local quiet = now - (rig.lastImpulseAt or -math.huge) > 1.5 and now - rig.lastHitAt > 1.5
	if not quiet then
		r.calmAt = nil
		return
	end
	if v.Magnitude < 8 and math.abs(v.Y) < 6 then
		r.calmAt = rig.pelvis.CFrame
		return
	end
	local across = Vector3.new(v.X, 0, v.Z).Magnitude
	if across < CALM_FLING_SPEED and v.Y < CALM_FLING_VY then
		return -- (falling is gravity, not a fling: only sideways or UP counts)
	end
	-- (CALM_GUARD_CARS: a vehicle right by it is a real hit (the PC saw one stopped with "touch=LabTruck.Bumper,Body"): a
	-- car's model holds a VehicleSeat; then this fling is the car's, and the body flies as it should.)
	if (GameConfig :: any).CALM_GUARD_CARS then
		local carHit = false
		pcall(function()
			local params = OverlapParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { m }
			for _, part in Workspace:GetPartBoundsInRadius(rig.pelvis.Position, 3.5, params) do
				local owner = part:FindFirstAncestorOfClass("Model")
				while owner and not carHit do
					if owner:FindFirstChildWhichIsA("VehicleSeat", true) then
						carHit = true
					end
					owner = owner.Parent and owner.Parent:FindFirstAncestorOfClass("Model")
				end
				if carHit then
					break
				end
			end
		end)
		if carHit then
			r.calmAt = nil
			return
		end
	end
	-- Flung with no cause of ours: note why, stop it, put it back.
	ActiveRagdoll.calmFlings += 1
	local touched = {}
	pcall(function()
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { m }
		for _, part in Workspace:GetPartBoundsInRadius(rig.pelvis.Position, 3.5, params) do
			if #touched >= 4 then
				break
			end
			local owner = part:FindFirstAncestorOfClass("Model")
			table.insert(touched, (if owner then owner.Name .. "." else "") .. part.Name)
		end
	end)
	local why = string.format(
		"%s v=%.0f vy=%.0f touch=%s watch=%s mood=%s pose=%s act=%s",
		state, v.Magnitude, v.Y, table.concat(touched, ","),
		tostring(m:GetAttribute("Watch")), tostring(m:GetAttribute("Mood")), tostring(m:GetAttribute("Pose")), tostring(m:GetAttribute("Activity"))
	)
	m:SetAttribute("FlingWhy", why)
	if now - (r.calmWarnAt or -math.huge) > 10 then
		r.calmWarnAt = now
		warn("[CALM_GUARD] " .. m.Name .. " flung with no hit: " .. why)
	end
	for _, part in rig.parts do
		if not part.Anchored then
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
		end
	end
	local back = r.calmAt
	if back then
		pcall(function()
			m:PivotTo(back * rig.pelvis.CFrame:ToObjectSpace(m:GetPivot())) -- (the pivot keeps its place against the pelvis)
		end)
	end
end

-- SWAY_PROBE (owner 28 Nov: "a ragdoll still bugs from side to side now and then", after many fixes that each guessed).
-- Six things move a standing body (the balance turn, the lift's spot, the drive, the pose, turning to a person, the
-- stand hold), and no fix found WHICH one swings it. This probe measures it: for an upright body it samples, every step,
-- its sideways speed (across its heading) and every writer's target; when the sideways speed flips sign 3+ times in 1 s
-- at over 0.6 studs/s, it warns once per 8 s per body with what changed in that second:
--   [SWAY] <name> flips=N amp=X state=<now> stateSwitches=N liftMoved=<studs> headTurn=<deg> drive=<max speed>
--   pose=<Pose> mood=<Mood> firm=<yes/no> chestBal=<on/off> feet=<what is under them>
-- The writer with the big number is the cause: fix it there.
local GAME_SWAY_PROBE = (require(script.Parent.Parent:WaitForChild("Config")) :: any).SWAY_PROBE == true
ActiveRagdoll.swayEvents = 0
local function swayProbe(rig: Rig)
	local r: any = rig
	local state = rig.state
	if rig.held > 0 or not (state == "Standing" or state == "Walking") then
		r.sw = nil
		return
	end
	local now = os.clock()
	local sw = r.sw
	if not sw then
		sw = { t0 = now, flips = 0, lastSign = 0, amp = 0, switches = 0, lastState = state, lift0 = rig.lift.Position,
			liftMax = 0, look0 = rig.balance.CFrame.LookVector, turnMax = 0, driveMax = 0, firm = false }
		r.sw = sw
	end
	local v = rig.pelvis.AssemblyLinearVelocity
	local right = Vector3.yAxis:Cross(rig.heading)
	local side = if right.Magnitude > 1e-3 then v:Dot(right.Unit) else 0
	if math.abs(side) > 0.6 then
		local sign = if side > 0 then 1 else -1
		if sw.lastSign ~= 0 and sign ~= sw.lastSign then
			sw.flips += 1
		end
		sw.lastSign = sign
		sw.amp = math.max(sw.amp, math.abs(side))
	end
	if state ~= sw.lastState then
		sw.switches += 1
		sw.lastState = state
	end
	sw.liftMax = math.max(sw.liftMax, (rig.lift.Position - sw.lift0).Magnitude)
	local look = rig.balance.CFrame.LookVector
	sw.turnMax = math.max(sw.turnMax, math.deg(math.acos(math.clamp(look:Dot(sw.look0), -1, 1))))
	sw.driveMax = math.max(sw.driveMax, rig.drive.VectorVelocity.Magnitude)
	sw.firm = sw.firm or (r.firmAt ~= nil)
	if now - sw.t0 < 1 then
		return
	end
	if sw.flips >= 3 and now - (r.swayWarnAt or -math.huge) > 8 then
		r.swayWarnAt = now
		ActiveRagdoll.swayEvents += 1
		local m = rig.model
		local under = "?"
		pcall(function()
			local hit = Workspace:Raycast(rig.pelvis.Position, Vector3.new(0, -6, 0), rig.rayParams)
			if hit then
				local owner = hit.Instance:FindFirstAncestorOfClass("Model")
				under = (if owner then owner.Name .. "." else "") .. hit.Instance.Name
			end
		end)
		local cb = rig.chest:FindFirstChild("ChestBalance")
		local text = string.format(
			"flips=%d amp=%.1f state=%s stateSwitches=%d liftMoved=%.2f headTurn=%.0f drive=%.1f pose=%s mood=%s firm=%s chestBal=%s feet=%s",
			sw.flips, sw.amp, state, sw.switches, sw.liftMax, sw.turnMax, sw.driveMax,
			tostring(m:GetAttribute("Pose")), tostring(m:GetAttribute("Mood")), if sw.firm then "yes" else "no",
			if cb and cb:IsA("AlignOrientation") and cb.Enabled then "on" else "off", under
		)
		m:SetAttribute("SwayWhy", text)
		warn("[SWAY] " .. m.Name .. " " .. text)
	end
	r.sw = nil -- (a fresh 1 s window)
end

local function guardLimbs(rig: Rig)
	if not LIMB_GUARD or rig.held > 0 or rig.state == "Frozen" then
		return
	end
	-- (A limb cut off flies on its own: a body with one is left as it is.)
	local severed = rig.model:GetAttribute("Severed")
	if type(severed) == "string" and severed ~= "" then
		return
	end
	local base = rig.pelvis.AssemblyLinearVelocity
	if base.Magnitude ~= base.Magnitude then
		return
	end
	-- (V9-0ac fix round 2: a standing body's flinch is a jolt with weight, never a puppet's snap: its limbs
	-- stay under FLINCH_REL_MAX against the pelvis.)
	local cap = if rig.state == "Flinch" or rig.state == "Recovering" then FLINCH_REL_MAX else LIMB_REL_MAX -- (and the swing back after it)
	for _, part in rig.parts do
		if part ~= rig.pelvis and part ~= rig.root and not part.Anchored then
			local rel = part.AssemblyLinearVelocity - base
			local speed = rel.Magnitude
			if speed > cap and speed == speed then
				-- (The bench counts the real explosions the guard catches: far over the cap, not a fast swing.)
				if speed > LIMB_REL_MAX * EXPLOSION_FACTOR then
					ActiveRagdoll.explosions += 1
				end
				part.AssemblyLinearVelocity = base + rel.Unit * cap
			end
			local w = part.AssemblyAngularVelocity
			local spin = w.Magnitude
			if spin > LIMB_SPIN_MAX and spin == spin then
				part.AssemblyAngularVelocity = w.Unit * LIMB_SPIN_MAX
			end
		end
	end
end

-- On the server, a body that splits into assemblies would get automatic ownership; keep the
-- server simulating the dummies it owns.
local function lockOwnership(rig: Rig)
	if not RunService:IsServer() then
		return
	end
	for _, part in rig.parts do
		if not part.Anchored then
			pcall(part.SetNetworkOwner, part, nil)
		end
	end
end

local function isMoving(state: State): boolean
	return state == "Walking" or state == "Fleeing" or state == "Crawling"
end

-- The movers go back to their resting setup (the get-up sets the lift up again itself).
local function stopMoving(rig: Rig)
	rig.drive.Enabled = false
	rig.drive.VectorVelocity = Vector3.zero
	rig.balance.AlignType = Enum.AlignType.PrimaryAxisParallel
	-- The heading (and the crawl's tilt) went into the balance CFrame, which carries the primary
	-- axis with it: put "upright" back to straight up, or every later get-up stands up slanted.
	rig.balance.PrimaryAxis = Vector3.yAxis
	rig.lift.ForceLimitMode = Enum.ForceLimitMode.Magnitude
end

local function flatLook(part: BasePart): Vector3
	local look = part.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	return if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
end

local footFriction: { [BasePart]: any } = setmetatable({}, { __mode = "k" }) :: any
local GAME_TURN_STEP_EARLY = (require(script.Parent.Parent:WaitForChild("Config")) :: any).TURN_STEP == true
-- (PHYSICS_DEEP, Config.LEGS_GHOST: the probe found walkers bouncing back off kerbs, steps, ramps, lamp feet and posts
-- (their feet hit the edge while the drive kept pushing). While it walks or flees, the lift carries the body over the
-- ground under its pelvis, so its shins and feet do not collide; in every other state they do (it lands on them).)
local GHOST_LEGS = { "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" }
local function ghostLegs(rig: Rig, on: boolean)
	if not (GameConfig :: any).LEGS_GHOST or rig.model:GetAttribute("IsDummy") ~= true then
		return
	end
	for _, name in GHOST_LEGS do
		local p = rig.model:FindFirstChild(name)
		if p and p:IsA("BasePart") and p.CanCollide == on then
			p.CanCollide = not on
		end
	end
end

local function enter(rig: Rig, state: State)
	local was = rig.state
	rig.state = state
	ghostLegs(rig, state == "Walking" or state == "Fleeing")
	rig.stateTime = 0
	rig.calmTime = 0
	if not isMoving(state) then
		stopMoving(rig)
	end
	if state == "Standing" and (GameConfig :: any).STAND_HOLD and rig.model:GetAttribute("IsDummy") == true then
		-- (PHYSICS_DEEP 2c, Config.STAND_HOLD: the probe saw a STANDING body rock back and forth on its feet (6 reversals
		-- in 8 s, no state change): with the lift off it balanced on its legs alone. Now the lift holds the pelvis still at
		-- standing height (the feet 0.02 over the floor, so the legs and the floor never fight); a push or a bump still
		-- moves it a little (horizontal force capped at 1.2 times its weight), a hit makes it flinch or fall as before.)
		applyProfile(rig, state)
		local lift = rig.lift
		lift.ForceLimitMode = Enum.ForceLimitMode.PerAxis
		local g = rig.mass * Config.NORMAL_GRAVITY
		lift.MaxAxesForce = Vector3.new(g * 3, g * 4, g * 3) -- (1.2 g let the idle legs push it 0.06-0.28 studs off its spot in 10 s)
		lift.Position = rig.pelvis.Position - Vector3.new(0, WALK_HOVER - 0.02, 0)
		-- (owner 29 Nov, pictures: "they still float a little over the ground at spawn". The hold took the pelvis where it
		-- happened to be: a body that stopped mid-step, at the top of a get-up or just after it was set down stood frozen in
		-- the air. Now it holds at the ground under it plus its leg length, the feet 0.02 over the floor; STAND_ON_GROUND.)
		if (GameConfig :: any).STAND_ON_GROUND then
			local p = rig.pelvis.Position
			local hit = Workspace:Raycast(p + Vector3.new(0, 1, 0), Vector3.new(0, -(rig.standOffset + 4), 0), rig.rayParams)
			if hit then
				rig.groundY = hit.Position.Y
				lift.Position = Vector3.new(p.X, hit.Position.Y + rig.standOffset + 0.02, p.Z)
			end
		end
		lift.Enabled = true
		-- (with the feet off the floor nothing stops it turning: the balance holds the way it faces too, or it spins)
		rig.heading = flatLook(rig.pelvis)
		rig.balance.AlignType = Enum.AlignType.AllAxes
		rig.balance.CFrame = CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, -rig.heading)
		rig.balance.MaxTorque = gravityTorque(rig, Tone.STANDING_BALANCE)
		rig.balance.Enabled = true
	elseif state == "Flinch" and (GameConfig :: any).FLINCH_HOLD and rig.model:GetAttribute("IsDummy") == true and rig.held == 0 and not isAirborne(rig) then
		-- (FLINCH_HOLD, owner 29 Nov "the legs bug for a second right after a shot": the flinch switched the lift off, the
		-- body dropped onto its legs while the hit pose bent them, and the lift snapped it back up on the way to standing.
		-- The flinch keeps it at standing height (up and down only: the round still pushes it).)
		applyProfile(rig, state)
		local lift = rig.lift
		lift.ForceLimitMode = Enum.ForceLimitMode.PerAxis
		lift.MaxAxesForce = Vector3.new(0, rig.mass * Config.NORMAL_GRAVITY * 4, 0)
		local p = rig.pelvis.Position
		local hit = Workspace:Raycast(p + Vector3.new(0, 1, 0), Vector3.new(0, -(rig.standOffset + 4), 0), rig.rayParams)
		lift.Position = if hit then Vector3.new(p.X, hit.Position.Y + rig.standOffset + 0.02, p.Z) else p
		lift.Enabled = true
	elseif state == "Standing" or state == "Flinch" or state == "Stumble" or state == "Ragdoll" then
		rig.lift.Enabled = false
		applyProfile(rig, state)
	elseif state == "Out" then
		rig.lift.Enabled = false
		applyProfile(rig, "Ragdoll")
	elseif isMoving(state) then
		applyProfile(rig, if state == "Crawling" then "Crawl" else "Standing")
		local lift = rig.lift
		lift.ForceLimitMode = Enum.ForceLimitMode.PerAxis
		lift.MaxAxesForce = Vector3.new(0, rig.mass * Config.NORMAL_GRAVITY * 4, 0)
		lift.Position = rig.pelvis.Position
		lift.Enabled = true
		-- Aim the balance before switching it to full orientation (no tug towards an old heading).
		if not isMoving(was) then
			rig.heading = flatLook(rig.pelvis)
		end
		rig.balance.CFrame = if state == "Crawling"
			then rig.balance.CFrame
			else CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, -rig.heading)
		rig.balance.AlignType = Enum.AlignType.AllAxes
		rig.balance.MaxTorque = gravityTorque(rig, Tone.STANDING_BALANCE)
		rig.balance.Enabled = true
		rig.drive.Enabled = true
		if not isMoving(was) then
			rig.speed = 0
			rig.heading = flatLook(rig.pelvis)
		end
		rig.stuckTime = 0
		rig.bestDistance = math.huge
		rig.steer = 0
		rig.steerUntil = 0
		rig.arriveTime = 0
	end
	if GAME_TURN_STEP_EARLY then
		-- (F73 step 5: no dragged feet: upright, the feet slide easily (friction 0.25; the lift holds the body, the feet
		-- only touch); fallen, the body's own friction again. Set once per state change, never per frame.)
		local upright = state == "Standing" or state == "Walking" or state == "Fleeing"
			or ((GameConfig :: any).FLINCH_HOLD and (state == "Flinch" or state == "Recovering")) -- (FLINCH_HOLD: the feet do not grip for a jerk)
		for _, n in { "LeftFoot", "RightFoot" } do
			local f = rig.model:FindFirstChild(n)
			if f and f:IsA("BasePart") then
				local saved = footFriction[f]
				if upright and saved == nil then
					footFriction[f] = f.CustomPhysicalProperties or false
					local cur = f.CurrentPhysicalProperties
					-- (FEET_GLIDE, RUN 1.12 TURN TWIST: at 0.25 the feet still gripped and slipped 5-6 times a second in every
					-- walking turn; the lift carries the body, so upright feet need no grip at all)
					local glide = (GameConfig :: any).FEET_GLIDE == true
					f.CustomPhysicalProperties = PhysicalProperties.new(cur.Density, if glide then 0 else 0.25, cur.Elasticity, if glide then 100 else 3, cur.ElasticityWeight)
				elseif not upright and saved ~= nil then
					f.CustomPhysicalProperties = if saved then saved else nil
					footFriction[f] = nil
				end
				-- (FEET_FLOAT, owner 29 Nov "standing, the legs sometimes shake wildly": since STAND_FROM_RIG the lift holds the pelvis at
				-- the true height, so the soles sit right on the floor and the floor and the lift fight. Upright and held, the feet do
				-- not collide (the lift carries the body, the ground ray finds the floor); fallen or crawling, they collide again.)
				if (GameConfig :: any).FEET_FLOAT and rig.model:GetAttribute("IsDummy") == true then
					f.CanCollide = not upright
				end
			end
		end
	end
	if state == "Standing" or isMoving(state) then
		applyPose(rig, Poses.REST)
	elseif state == "Ragdoll" or state == "Out" then
		rig.airborne = false
		rig.limpProfile = "Ragdoll"
		rig.model:SetAttribute("Airborne", false)
	end
	lockOwnership(rig)
	reportTransition(rig)
end

local function startRamp(rig: Rig, state: State, duration: number)
	-- Snapshot current tone, then blend to the standing tone in update().
	local ramp: Ramp = {}
	for _, joint in rig.joints do
		ramp[joint] = { strength = joint.AngularStrength, damping = joint.AngularDamping }
		joint.IsKinematic = false
	end
	rig.ramp = ramp
	rig.rampDuration = duration
	applyPose(rig, Poses.REST)
	rig.rampBalanceFrom = if rig.balance.Enabled then rig.balance.MaxTorque else 0
	rig.balance.Enabled = true

	if state == "GettingUp" then
		local origin = rig.pelvis.Position
		local hit = Workspace:Raycast(origin + Vector3.new(0, 2, 0), Vector3.new(0, -50, 0), rig.rayParams)
		rig.groundY = if hit then hit.Position.Y else origin.Y - rig.standOffset
		rig.faceDown = rig.chest.CFrame.LookVector.Y < 0
		rig.model:SetAttribute("GetUpStyle", if rig.faceDown then "Kneel" else "SitUp")
		rig.lift.Position = origin
		rig.lift.MaxForce = 0
		rig.lift.Enabled = true
		-- (FIXES 10.4, Config.GETUP_FAIL: a hurt body (low Blood, heavy damage, a broken leg) may fail to get up: the arms
		-- give while it pushes up and it slumps back, or it reaches one knee, sways and falls again. At most 3 tries in a
		-- row; then it rests longer. The chance grows with the hurt.)
		local R = rig :: any
		R.getUpFailAt = nil
		if (GameConfig :: any).GETUP_FAIL and rig.model:GetAttribute("IsDummy") == true then
			local hurt = hurtOf(rig)
			local legs = 0
			for _, joints in LEG_JOINTS do
				for _, j in joints do
					if rig.broken[j] then
						legs += 1
						break
					end
				end
			end
			if (hurt > 0.5 or legs >= 1) and (R.getUpTries or 0) < 3 and math.random() < 0.35 + 0.5 * hurt + 0.25 * legs then
				R.getUpTries = (R.getUpTries or 0) + 1
				R.getUpFailAt = if math.random() < 0.5 then GETUP_FIRST_STAGE * 0.75 else GETUP_FIRST_STAGE + (GETUP_TIME - GETUP_FIRST_STAGE) * 0.45
			end
		end
	end
	enter(rig, state)
end

-- Two stages: first kneel (face down) or sit up (face up) with the pelvis lifted part way,
-- then rise into the rest pose. Tone, balance and lift ramp up across both.
local function updateGetUp(rig: Rig)
	local t = rig.stateTime
	local R = rig :: any
	if R.getUpFailAt and t >= R.getUpFailAt then
		-- (FIXES 10.4: the try fails: the lift lets go and it slumps back down, limp; it tries again after its rest)
		R.getUpFailAt = nil
		rig.lift.Enabled = false
		enter(rig, "Ragdoll")
		if (R.getUpTries or 0) >= 3 then
			R.restUntil = os.clock() + 8
		end
		return
	end
	if R.getUpFailAt and t < GETUP_FIRST_STAGE then
		-- (the arms shake while they try to push it up)
		for _, joint in rig.joints do
			joint.AngularStrength = 0.15 + 0.35 * (t / GETUP_FIRST_STAGE) * (0.7 + 0.3 * math.sin(t * 40))
		end
	end
	local pelvisPos = rig.pelvis.Position
	local firstHeight = rig.standOffset * (if rig.faceDown then 0.6 else 0.38)
	local strength: number
	local height: number
	local balanceShare: number

	if t < GETUP_FIRST_STAGE then
		local a = t / GETUP_FIRST_STAGE
		applyPose(rig, if rig.faceDown then Poses.kneel(t) else Poses.sitUp(t))
		strength = 0.15 + 0.5 * a
		height = firstHeight
		balanceShare = 0.5 * a
		rig.lift.MaxForce = rig.mass * Config.NORMAL_GRAVITY * 3 * a * math.max(1, timeScaleOf(rig) ^ 2)
	else
		local a = math.clamp((t - GETUP_FIRST_STAGE) / (GETUP_TIME - GETUP_FIRST_STAGE), 0, 1)
		local eased = 1 - (1 - a) * (1 - a)
		applyPose(rig, Poses.REST)
		strength = 0.65 + 0.35 * eased
		height = firstHeight + (rig.standOffset - firstHeight) * eased
		balanceShare = 0.5 + 0.5 * eased
		rig.lift.MaxForce = rig.mass * Config.NORMAL_GRAVITY * 4 * math.max(1, timeScaleOf(rig) ^ 2)
		if a >= 1 then
			R.getUpTries = 0
			enter(rig, "Standing")
			-- (FIXES 10.3, Config.DIZZY_AFTER: a hurt body that just got up stands dizzy 1.6 s, a hand on its head)
			if (GameConfig :: any).DIZZY_AFTER and rig.model:GetAttribute("Mood") == nil and hurtOf(rig) > 0.15 then
				local model = rig.model
				model:SetAttribute("Mood", "Dizzy")
				task.delay(1.6, function()
					if model.Parent and model:GetAttribute("Mood") == "Dizzy" then
						model:SetAttribute("Mood", nil)
					end
				end)
			end
			return
		end
	end

	for _, joint in rig.joints do
		joint.AngularStrength = if R.getUpFailAt and t < GETUP_FIRST_STAGE then joint.AngularStrength else strength
		joint.AngularDamping = 1
		joint.MaxTorque = MUSCLE_TORQUE
	end
	applyBroken(rig)
	rig.balance.MaxTorque = gravityTorque(rig, Tone.STANDING_BALANCE) * balanceShare
	rig.lift.Position = Vector3.new(pelvisPos.X, rig.groundY + height, pelvisPos.Z)
end

local function updateRamp(rig: Rig)
	local alpha = math.clamp(rig.stateTime / rig.rampDuration, 0, 1)
	local eased = 1 - (1 - alpha) * (1 - alpha)
	for joint, from in rig.ramp do
		joint.AngularStrength = from.strength + (1 - from.strength) * eased
		joint.AngularDamping = from.damping + (1 - from.damping) * eased
		joint.MaxTorque = MUSCLE_TORQUE
	end
	applyBroken(rig)
	local target = gravityTorque(rig, Tone.STANDING_BALANCE)
	rig.balance.MaxTorque = rig.rampBalanceFrom + (target - rig.rampBalanceFrom) * eased
	if alpha >= 1 then
		enter(rig, "Standing")
	end
end

-- Plasters are visual and shared, so only the server makes them (it learns about breaks
-- from the simulator's transition reports).
function ActiveRagdoll.addPlaster(part: BasePart)
	if part:FindFirstChild("Plaster") then
		return
	end
	local function strip(angle: number)
		local p = Instance.new("Part")
		p.Name = "Plaster"
		p.Size = Vector3.new(0.9, 0.28, part.Size.Z + 0.06)
		-- (BLOCKY_BODY A4: a plaster beige that reads on the light grey block)
		p.Color = if (GameConfig :: any).BLOCKY_BODY then Color3.fromRGB(236, 206, 168) else Color3.fromRGB(250, 240, 225)
		p.Material = Enum.Material.Fabric
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		-- (V9-P fix round 2: on the sculpted skins the box-sized strips read as stray geometry: with
		-- Config.PLASTER_VISIBLE off they stay as the break's marker (DummyLife limps by them; the vitals
		-- monitor shows the break) but are not drawn.)
		if (GameConfig :: any).PLASTER_VISIBLE == false then
			p.Transparency = 1
			p.CastShadow = false
		end
		p.CFrame = part.CFrame * CFrame.Angles(0, 0, angle)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = part
		weld.Part1 = p
		weld.Parent = p
		p.Parent = part
	end
	strip(math.rad(40))
	strip(math.rad(-40))
end

-- Limb part a broken joint dangles (the joint's child side).
function ActiveRagdoll.limbOf(model: Model, jointName: string): BasePart?
	for _, d in model:GetDescendants() do
		if d:IsA("AnimationConstraint") and d.Name == jointName then
			local a1 = d.Attachment1
			local limb = a1 and a1.Parent
			return if limb and limb:IsA("BasePart") then limb else nil
		end
	end
	return nil
end

-- (D4 BROKEN_LOOSE, ANATOMY_PLAN D: a BROKEN shoulder or hip opens its ball joint (cone 150, twist +-120), so the limb
-- hangs wrong; heal and reset put the old limits back.)
local function loosen(model: Model, jointName: string?, on: boolean)
	for _, d in model:GetDescendants() do
		if d:IsA("BallSocketConstraint") and (jointName == nil or d.Name == jointName .. "BallSocket") then
			if on and (GameConfig :: any).BROKEN_LOOSE and d:GetAttribute("LooseWas") == nil then
				d:SetAttribute("LooseWas", Vector3.new(d.UpperAngle, d.TwistLowerAngle, d.TwistUpperAngle))
				d.UpperAngle = 150
				d.TwistLowerAngle = -120
				d.TwistUpperAngle = 120
			elseif not on then
				local was = d:GetAttribute("LooseWas")
				if typeof(was) == "Vector3" then
					d.UpperAngle, d.TwistLowerAngle, d.TwistUpperAngle = was.X, was.Y, was.Z
					d:SetAttribute("LooseWas", nil)
				end
			end
		end
	end
end

local function breakLimb(rig: Rig, part: BasePart): boolean
	local jointName = BREAKABLE[part.Name]
	if not jointName or rig.broken[jointName] then
		return false
	end
	local count = 0
	local chain = (rig :: any).chainBroken or {}
	for name in rig.broken do
		if not chain[name] then
			count += 1
		end
	end
	if count >= MAX_BROKEN then
		return false
	end
	rig.broken[jointName] = true
	chain[jointName] = nil
	-- (LIMP_ARM, owner 29 Nov: "a broken bone must show without X-ray: the arm goes completely limp if it is broken"): a
	-- broken shoulder or elbow takes the whole arm with it, the shoulder, the elbow and the wrist all loose, so it hangs and
	-- swings on physics alone (no animation, no cost). These extra joints do not count towards MAX_BROKEN.
	if (GameConfig :: any).LIMP_ARM then
		local side = string.match(jointName, "^Left") or string.match(jointName, "^Right")
		if side and (jointName == side .. "Shoulder" or jointName == side .. "Elbow") then
			for _, j in { side .. "Shoulder", side .. "Elbow", side .. "Wrist" } do
				if rig.joints[j] and not rig.broken[j] then
					rig.broken[j] = true
					chain[j] = true
					loosen(rig.model, j, true)
				end
			end
			;(rig :: any).chainBroken = chain
		end
	end
	applyBroken(rig)
	loosen(rig.model, jointName, true)
	if RunService:IsServer() then
		local limb = ActiveRagdoll.limbOf(rig.model, jointName)
		if limb then
			ActiveRagdoll.addPlaster(limb)
		end
	end
	rig.model:SetAttribute("Broken", count + 1)
	if RunService:IsServer() then
		rig.model:SetAttribute("BrokenJoints", table.concat(brokenList(rig), ",")) -- the hospital chart
	end
	emit("Break", rig, part.Position, 0)
	reportTransition(rig)
	return true
end

-- Freeze with welds made here (server-simulated dummies). Owned dummies are frozen by the
-- server and their simulator only switches state (setExternalFrozen).
local function freezeLocal(rig: Rig)
	if rig.frozenWelds then
		return
	end
	local welds: { WeldConstraint } = {}
	local looks: { [BasePart]: { color: Color3, material: Enum.Material } } = {}
	for _, part in rig.parts do
		if part ~= rig.pelvis then
			local weld = Instance.new("WeldConstraint")
			weld.Name = "FreezeWeld"
			weld.Part0 = rig.pelvis
			weld.Part1 = part
			weld.Parent = rig.pelvis
			table.insert(welds, weld)
		end
		if part ~= rig.root then
			looks[part] = { color = part.Color, material = part.Material }
			part.Color = ICE_COLOR
			part.Material = Enum.Material.Ice
		end
	end
	for _, joint in rig.joints do
		joint.Enabled = false
	end
	rig.frozenWelds = welds
	rig.frozenLooks = looks
	stopMoving(rig) -- an ice statue does not keep walking
	rig.balance.Enabled = false
	rig.lift.Enabled = false
	rig.state = "Frozen"
	rig.stateTime = 0
	rig.model:SetAttribute("Frozen", true)
	lockOwnership(rig)
	reportTransition(rig)
end

local function thawLocal(rig: Rig)
	local welds = rig.frozenWelds
	if welds then
		for _, weld in welds do
			weld:Destroy()
		end
		for part, look in rig.frozenLooks or {} do
			part.Color = look.color
			part.Material = look.material
		end
		for _, joint in rig.joints do
			joint.Enabled = true
		end
		rig.frozenWelds = nil
		rig.frozenLooks = nil
		rig.model:SetAttribute("Frozen", false)
	end
	enter(rig, "Ragdoll")
end

------------------------------------------------------------------------------------------------
-- Getting about: the brain of a lab dummy (one with a Home) and the movers that carry it out.

local Players = game:GetService("Players")

-- How many legs are broken (0, 1 or 2) and on which side the one broken leg is (+1 right, -1 left).
local function brokenLegs(rig: Rig): (number, number)
	local count, side = 0, 0
	for name, joints in LEG_JOINTS do
		for _, joint in joints do
			if rig.broken[joint] then
				count += 1
				side = if name == "Right" then 1 else -1
				break
			end
		end
	end
	return count, side
end

local GAME_NAV_SNAP = (require(script.Parent.Parent:WaitForChild("Config")) :: any).NAV_SNAP == true
local NavTarget = require(script.Parent:WaitForChild("NavTarget"))
local function homeOf(rig: Rig): Vector3?
	-- (F72, Config.NAV_ALWAYS: Systems/RagdollNav's next waypoint, when it is leading this walk, comes before Home)
	local nav = rig.model:GetAttribute("NavHome")
	if typeof(nav) == "Vector3" then
		return nav
	end
	local home = rig.model:GetAttribute("Home")
	if typeof(home) == "Vector3" and GAME_NAV_SNAP and rig.model:GetAttribute("Seat") == nil then
		-- (F72 step 4: never a goal inside or against something solid; cached per spot, see NavTarget)
		return NavTarget.snap(home)
	end
	return if typeof(home) == "Vector3" then home else nil
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Places a fleeing body never runs into (tag DummyAvoid: the lab's lava pit). Before, a coward shot
-- at from the front ran straight into the lava, was thrown, got up at its rim and was thrown again.
local AVOID_MARGIN = 3 -- studs round each place
local function inAvoid(p: Vector3): boolean
	for _, part in CollectionService:GetTagged("DummyAvoid") do
		if part:IsA("BasePart") then
			local rel = part.CFrame:PointToObjectSpace(p)
			if math.abs(rel.X) < part.Size.X / 2 + AVOID_MARGIN and math.abs(rel.Z) < part.Size.Z / 2 + AVOID_MARGIN then
				return true
			end
		end
	end
	return false
end

-- The run direction turned the least that keeps a body out of the places it avoids, a few studs ahead.
local function clearRun(here: Vector3, run: Vector3): Vector3
	if not inAvoid(here + run * 6) then
		return run
	end
	for _, turn in { 50, -50, 100, -100, 150, -150 } do
		local r = CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(run)
		if not inAvoid(here + r * 6) then
			return r
		end
	end
	return run
end

-- The nearest person within reach, if any.
local function nearestPerson(rig: Rig, reach: number): Vector3?
	local best: Vector3? = nil
	local bestDistance = reach
	local here = rig.pelvis.Position
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local d = flat(root.Position - here).Magnitude
			if d < bestDistance then
				best, bestDistance = root.Position, d
			end
		end
	end
	return best
end

-- (23 Nov 2026, owner: "only half the ragdolls run when you aim at or shoot them".) Each body keeps to its own nature:
-- Seed (0-10, DummyFactory) under RUNNER_SEED runs, the rest stand their ground (hands up at most). 6, as every sixth
-- one is Brave and never runs either: 0.6 x 5/6 = half. Same line in Lab.heard and CrowdService.panic.
local RUNNER_SEED = 6
local function mad(rig: Rig): boolean
	local mood = rig.model:GetAttribute("Mood")
	return mood == "Angry" or mood == "Box" or mood == "Rage"
end
local function runner(rig: Rig): boolean
	if mad(rig) then
		return false -- (24 Nov 2026, owner: an angry one is not afraid)
	end
	return ((rig.model:GetAttribute("Seed") :: number?) or 0) < RUNNER_SEED
end

-- Panic (people in the crowd, CrowdService): something they saw or heard, set on the model as
-- PanicFrom (where) and PanicUntil (server time). Seconds of it left, and where, or nil.
local function panicOf(rig: Rig): (Vector3?, number)
	if not runner(rig) then
		return nil, 0
	end
	local from = rig.model:GetAttribute("PanicFrom")
	local untilTime = rig.model:GetAttribute("PanicUntil")
	if typeof(from) ~= "Vector3" or type(untilTime) ~= "number" then
		return nil, 0
	end
	local left = untilTime - Workspace:GetServerTimeNow()
	if left <= 0 then
		return nil, 0
	end
	return from, left
end

-- Hurt in the last FLEE_MEMORY s, rested since the last run, and someone close: where they are.
local function scaredOf(rig: Rig, now: number): Vector3?
	if not runner(rig) or now - rig.lastHitAt >= FLEE_MEMORY or now - rig.fledAt <= FLEE_REST or now < rig.fleeUntil then
		return nil
	end
	return nearestPerson(rig, FLEE_RADIUS)
end

-- (23 Nov 2026, owner: "they all still run about with their backs to me; I want to stand and shoot a specific one where
-- I like".) The other half (and every Brave one) does not wander off or walk home while a gun points its way or it was
-- hurt a moment ago: it stays where it stands and turns to the one with the gun. Where that is, or nil when free to go.
local FIRM_REACH = 70 -- studs to the gun
local FIRM_HURT = 8 -- s after a hit
local function standsFirm(rig: Rig, now: number): Vector3?
	local own: any = rig
	if now < (own.firmLookAt or 0) then
		return own.firmAt
	end
	own.firmLookAt = now + 0.25
	own.firmAt = nil
	local m = rig.model
	if (runner(rig) and m:GetAttribute("Personality") ~= "Brave") or m:GetAttribute("Mood") ~= nil or m:GetAttribute("CommandedBy") ~= nil
		or m:GetAttribute("Chaser") ~= nil or m:GetAttribute("Horde") ~= nil or m:GetAttribute("Minigame") ~= nil or m:GetAttribute("Greeter") ~= nil then
		return nil
	end
	-- (CALLED_WALKS: a body CALLED somewhere (TRY, a machine button, the rocket, a demo: TryFor, Watch "Demo", or a Pace
	-- set by the caller) never "stands firm" facing a gun: the player pressing TRY holds a weapon, so the called ragdoll
	-- stood still looking at it and TRY gave up.)
	if (GameConfig :: any).CALLED_WALKS and (m:GetAttribute("TryFor") ~= nil or m:GetAttribute("Watch") == "Demo" or m:GetAttribute("Pace") ~= nil) then
		return nil
	end
	local gun = GunThreat.near(rig.chest.Position, FIRM_REACH)
	if not gun and now - rig.lastHitAt < FIRM_HURT then
		-- (FACE_SHOOTER: a body that is not scared turns to WHO shot it (the server stamps ServerHitBy), from as far as
		-- 160 studs; before it faced the nearest person within 70, often someone else, and never a far shooter)
		if (GameConfig :: any).FACE_SHOOTER then
			local by = m:GetAttribute("ServerHitBy")
			local shooter = if type(by) == "number" and by > 0 then Players:GetPlayerByUserId(by) else nil
			local root = shooter and shooter.Character and shooter.Character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and flat(root.Position - rig.pelvis.Position).Magnitude < 160 then
				gun = root.Position
			end
		end
		gun = gun or nearestPerson(rig, FIRM_REACH)
	end
	own.firmAt = gun
	return gun
end

local function startFleeing(rig: Rig, danger: Vector3, now: number, seconds: number?)
	rig.fleeFrom = danger
	rig.fleeUntil = now + (seconds or FLEE_TIME)
	rig.panicking = seconds ~= nil
	if rig.state ~= "Crawling" then
		enter(rig, "Fleeing") -- a crawler just crawls away faster (see updateMoving)
	end
end

-- Panicked and not running yet: off it goes, straight away (no getting its bearings first).
local function panicNow(rig: Rig, now: number): boolean
	if rig.panicking and now < rig.fleeUntil then
		return false
	end
	local from, left = panicOf(rig)
	if not from then
		return false
	end
	startFleeing(rig, from, now, left)
	return true
end

-- Standing with its legs in the floor (round 2: seen in the rooms' thick floors, a body sunk to the
-- hips and resting there, the solver unable to push the limbs out): lifted back onto the floor.
local SUNK_BY = 0.8 -- studs lower than it stands before it counts
local function unsink(rig: Rig): boolean
	local here = rig.pelvis.Position
	-- The world only (no bodies, no players: a body lying under it is no floor), from just above the
	-- pelvis (higher, a ray can land on a ledge or a prop beside the body it only overlaps).
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { rig.model }
	local dummies = Workspace:FindFirstChild("Dummies")
	if dummies then
		table.insert(ignore, dummies)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(here + Vector3.new(0, 1, 0), Vector3.new(0, -(rig.standOffset + 1.5), 0), params)
	if not hit then
		return false
	end
	local deficit = rig.standOffset - (here.Y - hit.Position.Y)
	-- (Never more than its own height: something it stands half inside, a counter, is not a floor
	-- to be lifted onto.)
	if deficit < SUNK_BY or deficit > rig.standOffset + 0.5 then
		return false
	end
	rig.model:PivotTo(rig.model:GetPivot() + Vector3.new(0, deficit + 0.05, 0))
	for _, part in rig.model:GetDescendants() do
		if part:IsA("BasePart") then
			part.AssemblyLinearVelocity = Vector3.zero
		end
	end
	return true
end
ActiveRagdoll.unsinkForTest = function(model: Model): boolean
	local rig = rigs[model]
	return rig ~= nil and unsink(rig)
end

-- Sitting on a bench (23 Nov 2026, Server/BenchService): Seat is a CFrame on the floor under the seat, facing out. It stays
-- in the Standing state: the lift holds the pelvis over the seat, the balance faces it out, hips and knees bend. A round
-- leaves it there; dead or out cold it slumps on the seat. A grab, a blast or a hard blow takes it off (seatLost).
ActiveRagdoll.SEAT_TOP = 1.7
ActiveRagdoll.SEAT_TIME = 0.9 -- s to sit down or rise
-- The seat: a bench's (the Seat attribute) or the bike's (SeatOn, BikeService: the floor point under its saddle).
function ActiveRagdoll.seatOf(rig: any): any
	local link = rig.model:FindFirstChild("SeatOn")
	local body = if link and link:IsA("ObjectValue") then link.Value else nil
	if body and body:IsA("BasePart") then
		rig.seatFixed = body
		local off = (link :: Instance):GetAttribute("Offset") -- (row 14: a wheelchair's own seat point)
		return body.CFrame * (if typeof(off) == "CFrame" then off else CFrame.new(0, -0.42, 0.6))
	end
	rig.seatFixed = nil
	return rig.model:GetAttribute("Seat")
end
function ActiveRagdoll.seated(rig: any): boolean
	local seat = ActiveRagdoll.seatOf(rig)
	if typeof(seat) ~= "CFrame" then
		rig.seatLost = nil
		return false
	end
	if rig.seatFixed then
		if rig.held > 0 or rig.state == "Frozen" or flat(rig.pelvis.Position - seat.Position).Magnitude > 9 then
			return false
		end
		return true
	end
	if rig.seatLost == seat then
		return false
	end
	if rig.held > 0 or rig.state == "Frozen" or flat(rig.pelvis.Position - seat.Position).Magnitude > 6 then
		rig.seatLost = seat
		return false
	end
	return true
end
-- How high over the floor the pelvis sits: the thighs on the seat, the feet not through the floor.
function ActiveRagdoll.seatHeight(rig: any): number
	if rig.seatY then
		return rig.seatY
	end
	local function size(name: string): Vector3
		local p = rig.model:FindFirstChild(name)
		return if p and p:IsA("BasePart") then p.Size else Vector3.new(1, 1, 1)
	end
	local hipAt = rig.pelvis:FindFirstChild("LeftHipRigAttachment")
	local hip = if hipAt and hipAt:IsA("Attachment") then hipAt.Position.Y else -rig.pelvis.Size.Y / 2
	local onSeat = math.max(size("LeftUpperLeg").Z / 2 - hip, rig.pelvis.Size.Y / 2) + ActiveRagdoll.SEAT_TOP
	local shin = size("LeftLowerLeg").Y + size("LeftFoot").Y
	rig.seatY = math.max(onSeat, shin * 0.9 - hip) + 0.06
	return rig.seatY
end
-- One step of it; limp: dead or out cold. Also the rising, once Seat is gone. True while it has the body.
function ActiveRagdoll.holdSeat(rig: any, dt: number, limp: boolean): boolean
	local seat = ActiveRagdoll.seatOf(rig)
	local on = ActiveRagdoll.seated(rig)
	if not on and (limp or not rig.seatW or rig.seatLost ~= nil or rig.held > 0) then
		if rig.seatW then
			rig.seatW = nil
			rig.lift.Enabled = false
			if rig.state == "Standing" then
				enter(rig, "Standing")
			end
		end
		return false
	end
	if on then
		if not rig.seatW then
			rig.seatW = if flat(rig.pelvis.Position - seat.Position).Magnitude < 0.9 then 1 else 0
			rig.seatFrom = rig.pelvis.Position
			if isMoving(rig.state) then
				enter(rig, "Standing")
			end
		end
		rig.seatCF = seat
		if rig.seatFixed then
			rig.seatW = 1 -- (on the moving bike: never a slow slide onto it)
		end
	end
	local cf: CFrame = rig.seatCF
	if not limp then
		rig.seatW = math.clamp(rig.seatW + (if on then dt else -dt) / ActiveRagdoll.SEAT_TIME, 0, 1)
	end
	if not on and rig.seatW <= 0 then
		rig.seatW = nil
		enter(rig, "Standing")
		return true
	end
	if rig.seatW >= 1 then
		rig.seatFrom = (cf * CFrame.new(0, 0, -2.6)).Position -- (where it rises to)
	end
	local w: number = rig.seatW
	local slide = math.clamp((w - 0.2) / 0.8, 0, 1)
	slide = slide * slide * (3 - 2 * slide)
	local bend = math.clamp(w / 0.75, 0, 1)
	bend = bend * bend * (3 - 2 * bend)
	local from: Vector3 = rig.seatFrom
	local x, z = from.X + (cf.X - from.X) * slide, from.Z + (cf.Z - from.Z) * slide
	local y = cf.Y + rig.standOffset + 0.05 + (ActiveRagdoll.seatHeight(rig) - rig.standOffset - 0.05) * slide
	local lift: AlignPosition = rig.lift
	lift.ForceLimitMode = Enum.ForceLimitMode.Magnitude
	lift.MaxForce = rig.mass * Config.NORMAL_GRAVITY * 6
	lift.Position = Vector3.new(x, y, z)
	if on and rig.seatFixed and rig.seatFixed.Parent then
		local v = rig.seatFixed.AssemblyLinearVelocity
		lift.Position += Vector3.new(v.X, 0, v.Z) * 0.18 -- (the lift trails by about this long)
		-- (The bike moves: the whole body takes its speed and is drawn onto the saddle, so it never trails behind.)
		local off = Vector3.new(x - rig.pelvis.Position.X, y - rig.pelvis.Position.Y, z - rig.pelvis.Position.Z)
		local want = rig.seatFixed.AssemblyLinearVelocity + off * 10
		local change = want - rig.pelvis.AssemblyLinearVelocity
		if change.Magnitude > 25 then
			change = change.Unit * 25
		end
		for _, p in rig.parts do
			if p ~= rig.root then
				p:ApplyImpulse(change * p.Mass * 0.6)
			end
		end
	end
	lift.Enabled = true
	rig.heading = flatLook(rig.pelvis)
	local look = flat(cf.LookVector).Unit
	rig.balance.AlignType = Enum.AlignType.AllAxes
	rig.balance.CFrame = uprightFrame(Vector3.yAxis, look)
	rig.balance.MaxTorque = gravityTorque(rig, Tone.STANDING_BALANCE)
	rig.balance.Enabled = true
	if not limp then
		applyPose(rig, if rig.seatFixed then Poses.ride(os.clock(), bend) else Poses.sit(os.clock(), bend))
	end
	return true
end

-- Standing still: decide whether to set off (run from someone, crawl, or walk home).
-- (PHYSICS_DEEP check 2, Config.GUN_ONCE: a coward backed off from a gun and then fled again every FLEE_REST s while the
-- gun was still held there: back and forth. Within GUN_WARY s of running from one, it only runs again when the gun
-- comes clearly closer (inside 60% of the distance it first ran at); otherwise it keeps its distance and stays.)
local function gunToFlee(rig: Rig, now: number): Vector3?
	local gun = GunThreat.cowardRunsFrom(rig.chest.Position)
	if not gun then
		return nil
	end
	local P = rig :: any
	local d = (gun - rig.chest.Position).Magnitude
	if (GameConfig :: any).GUN_ONCE and now - rig.gunFledAt < GUN_WARY and P.gunFledDist and d > P.gunFledDist * 0.6 then
		return nil
	end
	P.gunFledDist = d
	return gun
end

local function think(rig: Rig)
	-- (PHYSICS_DEEP 2c: the standing hold follows a body that was set down somewhere else or shoved hard, so the lift
	-- never drags it back to its old spot)
	if rig.state == "Standing" and rig.lift.Enabled and (GameConfig :: any).STAND_HOLD and rig.seatW == nil then
		local want = rig.pelvis.Position - Vector3.new(0, WALK_HOVER - 0.02, 0)
		if (rig.lift.Position - want).Magnitude > 1.5 then
			if (GameConfig :: any).STAND_ON_GROUND then -- (the new spot on the ground under it, not in the air)
				local p = rig.pelvis.Position
				local hit = Workspace:Raycast(p + Vector3.new(0, 1, 0), Vector3.new(0, -(rig.standOffset + 4), 0), rig.rayParams)
				if hit then
					rig.groundY = hit.Position.Y
					want = Vector3.new(p.X, hit.Position.Y + rig.standOffset + 0.02, p.Z)
				end
			end
			rig.lift.Position = want
		end
	end
	-- (Checked a few times a second, not every step.)
	if rig.held == 0 and rig.model:GetAttribute("IsDummy") == true and rig.model:GetAttribute("Mood") == nil and (rig.stateTime - rig.sinkCheckAt >= 0.5 or rig.stateTime < rig.sinkCheckAt) then
		rig.sinkCheckAt = rig.stateTime
		if unsink(rig) then
			emit("Unsink", rig, rig.pelvis.Position, 0)
		end
	end
	if rig.held > 0 or rig.stayDown then
		return
	end
	local home = homeOf(rig)
	if not home then
		return -- only lab dummies get about
	end
	local now = os.clock()
	if panicNow(rig, now) then
		return
	end
	if rig.stateTime < LOOK_AROUND_TIME then
		return
	end
	local danger = scaredOf(rig, now)
	if danger then
		startFleeing(rig, danger, now)
		return
	end
	-- A gun pointed at it (round 3, M3): a coward runs from a raised one (fired a moment ago) or one
	-- pushed right up to it; the others put their hands up where they stand (DummyLife).
	-- (Looked at 4 times a second, not every step: a crowd of standing bodies costs next to nothing.)
	local looking = now >= rig.gunLookAt
	if looking then
		rig.gunLookAt = now + 0.25
		rig.gunWary = false
	end
	-- (10 Nov 2026, the owner: they must be properly scared: every one but the brave runs from a gun.)
	local coward = looking and runner(rig) and rig.model:GetAttribute("Personality") ~= "Brave" and rig.model:GetAttribute("Greeter") == nil -- (the greeter walks up to a new player holding the G17: it never runs from it)
	if coward and now - rig.fledAt > FLEE_REST then
		local gun = gunToFlee(rig, now)
		if gun then
			rig.gunFledAt = now
			startFleeing(rig, gun, now, GUN_FLEE)
			return
		end
	end
	local firm = standsFirm(rig, now)
	if firm then
		local to = flat(firm - rig.pelvis.Position)
		if to.Magnitude > 1 and flatLook(rig.pelvis):Dot(to.Unit) < 0.5 and brokenLegs(rig) < 2 then
			enter(rig, "Walking") -- (only turns on the spot: updateMoving)
		end
		return
	end
	-- (F72: a path's waypoint (NavHome) is walked to even when it is close: the next one follows before it arrives)
	local leave = if rig.model:GetAttribute("NavHome") ~= nil then HOME_ARRIVE + 0.4 else HOME_LEAVE
	-- (PHYSICS_DEEP 2b, Config.STATE_CALM: the probe saw Walking > Standing > Walking 6-9 times in 10 s; every switch
	-- turns the lift off and on and jolts the body. A body that has just stood stays standing STAND_MIN s, and a path
	-- walker's leave distance has a real dead zone over the arrive distance, unless its spot is far off.)
	local away = flat(home - rig.pelvis.Position).Magnitude
	if (GameConfig :: any).STATE_CALM then
		if rig.model:GetAttribute("NavHome") ~= nil then
			leave = HOME_ARRIVE + 1.2
		end
		if rig.stateTime < STAND_MIN and away < HOME_LEAVE * 2 then
			return
		end
	end
	if away > leave then
		-- (Ran from a gun that is still pointed at its place: it keeps its distance, no running
		-- back and forth.)
		if coward and now - rig.gunFledAt < GUN_WARY and GunThreat.near(home, GunThreat.SCARE_REACH) then
			rig.gunWary = true
		end
		if rig.gunWary then
			return
		end
		local legs = brokenLegs(rig)
		enter(rig, if legs >= 2 then "Crawling" else "Walking")
	end
end

-- The other dummies' pelvises, looked up a few times a second (not per mover per frame).
local neighbours: { BasePart } = {}
local neighboursAt = 0
local function refreshNeighbours(folder: Instance)
	local now = os.clock()
	if now - neighboursAt < 0.5 then
		return
	end
	neighboursAt = now
	table.clear(neighbours)
	for _, other in folder:GetChildren() do
		local pelvis = other:FindFirstChild("LowerTorso")
		if pelvis and pelvis:IsA("BasePart") then
			table.insert(neighbours, pelvis)
		end
	end
end

-- Steers round the other dummies: one standing in the corridor ahead (within reach of the way it
-- goes) is passed on the side away from it with room to spare; one right next to it pushes it
-- off. Returns the new direction and whether it had to steer.
local PASS_CLEARANCE = 3.2 -- studs between the two pelvises when passing (arms swing wide)
local GAME_NO_OVERLAP = (require(script.Parent.Parent:WaitForChild("Config")) :: any).NO_OVERLAP == true
local PERSONAL_SPACE = if GAME_NO_OVERLAP then 2.6 else 2.4 -- (OVERVIEW 0.95: never inside each other)
local GAME_SMOOTH = (require(script.Parent.Parent:WaitForChild("Config")) :: any).SMOOTH_MOTION == true -- (S1: the pelvis bobs with the steps, leans with speed)
local GAME_TURN = (require(script.Parent.Parent:WaitForChild("Config")) :: any).TURN_EVEN == true -- (F73: an even, capped turn)
local GAME_TURN_STEP = (require(script.Parent.Parent:WaitForChild("Config")) :: any).TURN_STEP == true -- (F73 part 2: walk round corners, curved arrivals)
local function avoidDummies(rig: Rig, here: Vector3, direction: Vector3, goalDistance: number): (Vector3, boolean)
	local folder = rig.model.Parent
	if not folder then
		return direction, false
	end
	refreshNeighbours(folder)
	local side = Vector3.new(-direction.Z, 0, direction.X) -- to the left of the way it goes
	local steer = Vector3.zero
	for _, pelvis in neighbours do
		if pelvis ~= rig.pelvis and pelvis.Parent then
			local offset = flat(pelvis.Position - here)
			local d = offset.Magnitude
			local ahead = offset:Dot(direction)
			local lateral = offset:Dot(side)
			if ahead > -0.5 and ahead < math.min(goalDistance + 1, 7) and math.abs(lateral) < PASS_CLEARANCE then
				-- In the way: aim to pass it on the side it is not on (straight ahead: left).
				local away = if lateral > 0 then -side else side
				steer += away * (PASS_CLEARANCE - math.abs(lateral)) / PASS_CLEARANCE * 1.6
			end
			if d > 0.05 and d < PERSONAL_SPACE then
				steer += -offset.Unit * (PERSONAL_SPACE - d) * (if GAME_NO_OVERLAP then 1.6 else 1) -- too close already: step off
			end
		end
	end
	if steer.Magnitude < 0.01 then
		return direction, false
	end
	local adjusted = flat(direction + steer)
	return (if adjusted.Magnitude > 0.05 then adjusted.Unit else side), true
end

-- Something solid in the way a little ahead, at knee height (crawling: just off the floor)?
local GAME_BLOCKCAST = (require(script.Parent.Parent:WaitForChild("Config")) :: any).NAV_BLOCKCAST == true
local GAME_NO_FREEZE = (require(script.Parent.Parent:WaitForChild("Config")) :: any).NO_DEATH_FREEZE == true -- (F46)
local GAME_MOOD_LEGS = (require(script.Parent.Parent:WaitForChild("Config")) :: any).MOOD_LEGS == true -- (F86)
local KNEEL_MOODS: { [string]: boolean } = { Mourn = true, CPR = true, CPRFast = true, CPRSlam = true, CPROne = true, Check = true, Breath = true, WrapHigh = true, WrapMid = true, WrapLow = true }
local KNEEL_DROP = 1.3 -- studs the pelvis goes down for a kneel (the knee on the ground)
local KNEEL_FWD = 2.6 -- (CPR_KNEEL_FWD) studs the pelvis slides back as it kneels: the lift goes that far towards the chest
-- (KNEEL_GROUND, owner 1 Dec "when they kneel they are a little in the air": KNEEL_DROP is one fixed number, but the kneel
-- pose and the BODY_LEADER legs leave the knees and shins above the floor. While it kneels, the lowest point of its legs is
-- measured against the ground and the lift goes down by that gap (eased, at most KNEEL_EXTRA_MAX), and back up when it
-- presses into the floor: the knee rests on the ground whatever the legs' length.)
local GAME_KNEEL_GROUND = (GameConfig :: any).KNEEL_GROUND == true
local KNEEL_EXTRA_MAX = 1.6
local KNEEL_LEGS = { "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot", "LeftUpperLeg", "RightUpperLeg" }
local function kneelExtra(rig: any, groundY: number, dt: number, on: boolean): number
	if not GAME_KNEEL_GROUND then
		return 0
	end
	local extra = rig.kneelExtra or 0
	if not on then
		extra = math.max(0, extra - dt * 3)
		rig.kneelExtra = if extra > 0 then extra else nil
		return extra
	end
	local lowest = math.huge
	for _, name in KNEEL_LEGS do
		local p = rig.model:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			local cf, s = p.CFrame, p.Size
			local half = 0.5 * (math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z)
			lowest = math.min(lowest, p.Position.Y - half)
		end
	end
	if lowest < math.huge then
		local gap = lowest - groundY - 0.05
		extra = math.clamp(extra + gap * math.min(1, dt * 4), 0, KNEEL_EXTRA_MAX)
	end
	rig.kneelExtra = extra
	return extra
end
-- (F72: how far a body-sized box (2.2 wide, knee to chest) can go in this direction before it meets something solid
-- that is not a ragdoll; the look-ahead grows with the speed. math.huge = clear.)
local function clearAhead(rig: Rig, direction: Vector3, groundY: number, reach: number): number
	local height = if rig.state == "Crawling" then 0.5 else rig.standOffset * 0.6
	local from = Vector3.new(rig.pelvis.Position.X, groundY + height, rig.pelvis.Position.Z)
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 1e-3 then
		return math.huge
	end
	flat = flat.Unit
	local size = Vector3.new(2.2, if rig.state == "Crawling" then 0.6 else math.max(1, rig.standOffset * 0.7), 0.6)
	local start = CFrame.lookAt(from + flat * 0.4, from + flat * 2)
	local ok, hit = pcall(function()
		return Workspace:Blockcast(start, size, flat * reach, rig.rayParams)
	end)
	if not ok or not hit or not hit.Instance.CanCollide then
		return math.huge
	end
	local model = hit.Instance:FindFirstAncestorOfClass("Model")
	if model and model:GetAttribute("IsDummy") == true then
		return math.huge
	end
	local seen: any = rig
	seen.blockHit = hit.Instance -- (F72: what it saw, so a car is waited for, not walked round)
	return hit.Distance
end

-- F72 NAV_BUMP_LOG: a cheap always-on count of detours and give-ups, printed once a minute when there were any.
local NAV_BUMP_LOG = (require(script.Parent.Parent:WaitForChild("Config")) :: any).NAV_BUMP_LOG == true
local bumpCount, bumpGiveUps, bumpCars, bumpTouch, bumpSince = 0, 0, 0, 0, os.clock()
local function bumpLog(kind: string)
	if not NAV_BUMP_LOG then
		return
	end
	if kind == "detour" then
		bumpCount += 1
	elseif kind == "car" then
		bumpCars += 1
	elseif kind == "touch" then
		bumpTouch += 1
	else
		bumpGiveUps += 1
	end
	local now = os.clock()
	if now - bumpSince >= 60 then
		print(string.format("[NavBump] last %d s: %d detours, %d other side, %d waits for a car, %d touches", now - bumpSince, bumpCount, bumpGiveUps, bumpCars, bumpTouch))
		bumpCount, bumpGiveUps, bumpCars, bumpTouch, bumpSince = 0, 0, 0, 0, now
	end
end

-- (F72: a moving car in the way: wait for it to pass instead of walking round it)
local function carAhead(rig: Rig): boolean
	local part = (rig :: any).blockHit
	if not part or not part.Parent then
		return false
	end
	local model = part:FindFirstAncestorOfClass("Model")
	while model and model.Parent and model.Parent:IsA("Model") do
		model = model.Parent :: Model
	end
	if not model or not model:FindFirstChildWhichIsA("VehicleSeat", true) then
		return false
	end
	return part.AssemblyLinearVelocity.Magnitude > 3
end

local function blocked(rig: Rig, direction: Vector3, groundY: number): boolean
	if GAME_BLOCKCAST then
		local reach = math.clamp(2.5 + rig.speed * 0.35, 2.5, 7)
		return clearAhead(rig, direction, groundY, reach) < reach
	end
	local height = if rig.state == "Crawling" then 0.5 else rig.standOffset * 0.55
	local from = Vector3.new(rig.pelvis.Position.X, groundY + height, rig.pelvis.Position.Z)
	local hit = Workspace:Raycast(from, direction * (if rig.state == "Crawling" then 3 else 2.5), rig.rayParams)
	if not hit or not hit.Instance.CanCollide then
		return false
	end
	-- Other dummies are steered round separately (avoidDummies).
	local model = hit.Instance:FindFirstAncestorOfClass("Model")
	return not (model and model:GetAttribute("IsDummy") == true)
end

-- One step of walking, fleeing or crawling.
local function updateMoving(rig: Rig, dt: number)
	local state = rig.state
	local now = os.clock()
	if state == "Fleeing" and mad(rig) then
		rig.fleeUntil, rig.panicking = 0, false
	end
	local legs, _ = brokenLegs(rig)
	if state ~= "Crawling" and legs >= 2 then
		enter(rig, "Ragdoll") -- both legs gone while up: it collapses, then crawls
		return
	end
	if state ~= "Crawling" and tiltDegrees(rig) > TRIP_DEG then
		enter(rig, "Ragdoll")
		return
	end
	local here = rig.pelvis.Position

	-- The ground under it. None (walked off an edge) or a big drop ahead: it falls.
	local ground = Workspace:Raycast(here + Vector3.new(0, 1, 0), Vector3.new(0, -(rig.standOffset + LEDGE_DROP + 1), 0), rig.rayParams)
	if not ground then
		enter(rig, "Ragdoll")
		return
	end
	local groundY = ground.Position.Y

	-- Panic on the way (something seen or heard): it runs.
	if not (state == "Fleeing" and rig.panicking) and panicNow(rig, now) then
		if rig.state ~= state then
			return
		end
	end
	-- Someone walks up to a hurt dummy on its way home: it runs (or crawls faster) away.
	if state ~= "Fleeing" then
		local danger = scaredOf(rig, now)
		if danger then
			startFleeing(rig, danger, now)
			if rig.state ~= state then
				return
			end
		end
	end
	-- A coward walking about looks out for a gun too (a few times a second): it runs from one, and
	-- one that ran from a gun stops short of a home a gun is still pointed at.
	if state == "Walking" and now >= rig.gunLookAt then
		rig.gunLookAt = now + 0.25 -- (every walker: the personality is read 4 times a second, not every step)
		if runner(rig) and rig.model:GetAttribute("Personality") ~= "Brave" and rig.model:GetAttribute("Greeter") == nil then
			local gun = if now - rig.fledAt > FLEE_REST then gunToFlee(rig, now) else nil
			if gun then
				rig.gunFledAt = now
				startFleeing(rig, gun, now, GUN_FLEE)
				if rig.state ~= state then
					return
				end
			elseif now - rig.gunFledAt < GUN_WARY then
				local to = homeOf(rig)
				if to and GunThreat.near(to, GunThreat.SCARE_REACH) then
					enter(rig, "Standing")
					return
				end
			end
		end
	end

	local home = homeOf(rig)
	local firm = if state == "Walking" then standsFirm(rig, now) else nil
	if firm then
		home = here -- (stops where it is and faces the gun)
	end

	-- Where to.
	local goal: Vector3? = nil
	local fleeing = state == "Fleeing" or (state == "Crawling" and now < rig.fleeUntil)
	if fleeing then
		-- (Panic runs from what it saw or heard; a hurt dummy from the nearest person.)
		local danger = if rig.panicking then rig.fleeFrom else nearestPerson(rig, FLEE_RADIUS * 1.6) or rig.fleeFrom
		if danger then
			rig.fleeFrom = danger
			local away = flat(here - danger)
			local run = if away.Magnitude > 0.1 then away.Unit else rig.heading
			if rig.panicking then
				-- Like a headless chicken (10 Nov 2026): away, but zigzagging wildly, now and then
				-- darting off sideways.
				local seed = (rig.model:GetAttribute("Seed") :: number?) or 0
				local zig = math.sin(now * 5.2 + seed * 3) * 0.75 + math.sin(now * 1.7 + seed) * 0.45
				run = CFrame.Angles(0, zig, 0):VectorToWorldSpace(run)
			end
			run = clearRun(here, run)
			goal = here + run * 10
		end
	elseif home then
		goal = home
	end
	if state == "Fleeing" and now >= rig.fleeUntil then
		rig.fledAt = now
		rig.panicking = false
		enter(rig, "Standing") -- catches its breath, then heads home
		return
	elseif state == "Crawling" and rig.fleeUntil > 0 and now >= rig.fleeUntil then
		rig.fleeUntil = 0
		rig.fledAt = now
	end

	local wantSpeed = 0
	local wantHeading = rig.heading
	if goal then
		local offset = flat(goal - here)
		local distance = offset.Magnitude
		-- Something on its spot (a crate, a person): close enough and no closer for a while counts.
		local blockedHome = not fleeing and distance <= 4 and rig.stuckTime > 2
		if not fleeing and (distance <= HOME_ARRIVE or blockedHome) then
			-- Home: turn to face the way it stands (towards the lab), then stand.
			local lookAt: any = firm or rig.model:GetAttribute("HomeLook")
			local face = if typeof(lookAt) == "Vector3" then flat(lookAt - here) else Vector3.zero
			wantHeading = if face.Magnitude > 0.1 then face.Unit else rig.heading
			-- Stands once the body itself (not just where it wants to go) faces the lab, or after a
			-- moment anyway (a snagged limb must not keep it turning forever).
			rig.arriveTime += dt
			local faces = rig.heading:Dot(wantHeading) > 0.97 and flatLook(rig.pelvis):Dot(wantHeading) > 0.95
			if state == "Walking" and (faces or rig.arriveTime > ARRIVE_TURN_MAX) then
				enter(rig, "Standing")
				return
			end
		else
			-- Progress towards home; without it for a while, go round whatever is in the way.
			if not fleeing then
				if distance < rig.bestDistance - 0.5 then
					rig.bestDistance = distance
					rig.stuckTime = 0
					;(rig :: any).progAt = now
				else
					rig.stuckTime += dt
				end
				-- (WALK_GIVE_UP, owner ledger "never walk into things, never stuck", measured 28 Nov: 5 of 12 walkers stood
				-- 3-34 s against a bench, a bin or a lamp post, the detour swapping sides for ever. No step closer for 6 s:
				-- it gives that goal up and stands where it is, so the lab hands it a new one.)
				local R0 = rig :: any
				R0.progAt = R0.progAt or now
				if (GameConfig :: any).WALK_GIVE_UP and state == "Walking" and now - R0.progAt > 6 then
					R0.progAt = now
					bumpLog("giveup")
					enter(rig, "Standing")
					return
				end
			end
			local direction = offset.Unit
			if GAME_NAV_SNAP and not fleeing and state == "Walking" then
				-- (F72 step 5: touching = react at once: wanting to walk but moving under 30 % of its speed for 0.4 s
				-- (pressed against something) takes the more open side now, not after the long stuck timer)
				local R = rig :: any
				local v = flat(rig.pelvis.AssemblyLinearVelocity).Magnitude
				if rig.speed > 2 and v < 0.3 * rig.speed and ((rig :: any).waitCar or 0) <= now then
					R.slowFor = (R.slowFor or 0) + dt
				else
					R.slowFor = 0
				end
				if R.slowFor > 0.4 and rig.stuckTime <= STUCK_DETOUR and now >= rig.steerUntil then
					R.slowFor = 0
					rig.stuckTime = STUCK_DETOUR + 0.01
					bumpLog("touch")
				end
			end
			if now < rig.steerUntil then
				-- Keep to the detour it chose for a moment (or it walks straight back into it).
				direction = CFrame.Angles(0, rig.steer, 0):VectorToWorldSpace(direction)
			elseif blocked(rig, direction, groundY) or rig.stuckTime > STUCK_DETOUR then
				if GAME_BLOCKCAST and rig.stuckTime <= STUCK_DETOUR and carAhead(rig) then
					-- (F72: a car going by: it waits for it to pass, then walks on)
					local waiter: any = rig
					waiter.waitCar = now + 0.5
					bumpLog("car")
				end
				if rig.stuckTime > STUCK_DETOUR * 2 then
					rig.steer = -rig.steer -- that side did not work: try the other one
					bumpLog("other")
					rig.stuckTime = 0
					rig.bestDistance = distance
				elseif ((rig :: any).waitCar or 0) > now then
					-- (waiting: no detour)
				elseif rig.steer == 0 and GAME_BLOCKCAST then
					-- (F72: the side that is more open, not a coin toss)
					local l = clearAhead(rig, CFrame.Angles(0, DETOUR_ANGLE, 0):VectorToWorldSpace(direction), groundY, 8)
					local r = clearAhead(rig, CFrame.Angles(0, -DETOUR_ANGLE, 0):VectorToWorldSpace(direction), groundY, 8)
					rig.steer = if l > r then DETOUR_ANGLE elseif r > l then -DETOUR_ANGLE elseif math.random() < 0.5 then DETOUR_ANGLE else -DETOUR_ANGLE
				elseif rig.steer == 0 then
					rig.steer = if math.random() < 0.5 then DETOUR_ANGLE else -DETOUR_ANGLE
				end
				if ((rig :: any).waitCar or 0) <= now then
					bumpLog("detour")
					rig.steerUntil = now + DETOUR_TIME
					direction = CFrame.Angles(0, rig.steer, 0):VectorToWorldSpace(direction)
				end
			end
			-- Round the other dummies (they stand in a row; the way home often passes one). Going
			-- round one is slow progress on purpose, not being stuck.
			local steered
			direction, steered = avoidDummies(rig, here, direction, distance)
			if steered then
				rig.stuckTime = 0
			end
			if GAME_TURN_STEP and not fleeing and state == "Walking" and distance < HOME_ARRIVE + 2.5 then
				-- (F73 step 6: a curved arrival: when the way it will face at home is far round from its way in, it starts
				-- turning in the last 2.5 studs, so it seldom turns on the spot when it gets there)
				local lookAt: any = rig.model:GetAttribute("HomeLook")
				local face = if typeof(lookAt) == "Vector3" then flat(lookAt - here) else Vector3.zero
				if face.Magnitude > 0.1 and face.Unit:Dot(direction) < -0.17 then
					local w = math.clamp((HOME_ARRIVE + 2.5 - distance) / 2.5, 0, 1) * 0.6
					local mix = direction * (1 - w) + face.Unit * w
					if mix.Magnitude > 0.05 then
						direction = mix.Unit
					end
				end
			end
			wantHeading = direction
			local base = if state == "Crawling"
				then (if fleeing then CRAWL_FLEE_SPEED else CRAWL_SPEED)
				elseif legs == 1 or now < (rig.limpUntil or 0) or legShotRecent(rig.model) ~= 0 then (if fleeing then LIMP_FLEE_SPEED else LIMP_SPEED) -- (a broken leg, or a leg round a while ago: V9-0ac)
				elseif fleeing then FLEE_SPEED
				else WALK_SPEED
			-- A game can hurry its runners along (Pace: a multiplier, MinigameService).
			local pace = rig.model:GetAttribute("Pace")
			if type(pace) == "number" and pace > 0 and pace <= 2.5 then -- (2.5: the NEVER ZERO runner sprints)
				base *= pace
			end
			base *= 1 - 0.45 * hurtOf(rig) -- (V9-P3: hurt, it goes slower)
			if GAME_PERSONA_WALK and not fleeing then
				-- (R3 PERSONA_WALK: Hero strides out, Scared hurries, Chill strolls)
				local persona = rig.model:GetAttribute("Persona")
				base *= if persona == "Hero" then 1.12 elseif persona == "Scared" then 1.08 elseif persona == "Chill" then 0.85 else 1
			end
			wantSpeed = if fleeing then base else math.min(base, distance * 1.8 + 0.6)
			if not fleeing and ((rig :: any).waitCar or 0) > now then
				wantSpeed = 0 -- (F72: stands at the kerb while the car passes)
				rig.stuckTime = 0
			end
		end
	end

	-- Turn towards the way it goes (quicker when fleeing), ease the speed.
	if GAME_TURN then
		-- (F73: an even turn at a capped rate, never a lerp whip or a 180 degree snap: the heading ROTATES toward the
		-- goal at most 220 degrees a second walking, 360 fleeing, slower as it gets close, so the legs can step round)
		local cur = rig.heading
		-- (WALK_SMOOTH, the PC's SWAY_PROBE 28 Nov: walking bodies swayed side to side, headTurn 42-151 degrees within
		-- 1 s while Walking. The wanted way flips left and right as the dodges and path steps change it step by step,
		-- and the heading followed every flip at up to 220 degrees a second, so the drive swung the hips from side to
		-- side. Now the wanted way itself is smoothed (about 0.35 s) unless it changes a lot (a real new direction), and
		-- a walk turns at most 140 degrees a second.)
		local smooth = (GameConfig :: any).WALK_SMOOTH == true and not fleeing
		if smooth then
			local R: any = rig
			local prev: Vector3? = R.wantSmooth
			if prev and prev:Dot(wantHeading) > -0.2 then
				local blend = prev:Lerp(wantHeading, 1 - math.exp(-dt / 0.35))
				if blend.Magnitude > 0.05 then
					wantHeading = blend.Unit
				end
			end
			R.wantSmooth = wantHeading
		end
		local a0, a1 = math.atan2(cur.Z, cur.X), math.atan2(wantHeading.Z, wantHeading.X)
		local diff = (a1 - a0 + math.pi) % (2 * math.pi) - math.pi
		local cap = math.rad(if fleeing then 360 elseif smooth then 140 else 220) * dt
		local stepA = math.clamp(diff * (1 - math.exp(-(if fleeing then 9 else 5) * dt)) * 2, -cap, cap)
		if math.abs(diff) < math.rad(1) then
			stepA = diff
		end
		local a = a0 + stepA
		rig.heading = Vector3.new(math.cos(a), 0, math.sin(a))
		local anyRig: any = rig
		anyRig.yawRate = stepA / math.max(dt, 1e-3)
	else
	local turnRate = if fleeing then 9 else 5
	local k = 1 - math.exp(-turnRate * dt)
	local heading = rig.heading:Lerp(wantHeading, k)
	if heading.Magnitude < 0.05 then
		heading = wantHeading
	end
	rig.heading = heading.Unit
	end
	-- It walks where it faces, so it never moonwalks or slides sideways.
	local facing = math.max(0, rig.heading:Dot(wantHeading))
	if GAME_TURN_STEP and state ~= "Crawling" then
		-- (F73 step 4: it keeps walking through a turn of up to 120 degrees, in an arc, and slows to a third for a
		-- bigger one (the legs step it round): the ground speed no longer drops to 0 and back at every corner)
		local dot = rig.heading:Dot(wantHeading)
		facing = if dot >= -0.5 then 0.35 + 0.65 * math.max(0, dot) else 0.33
	end
	rig.speed += (wantSpeed * facing - rig.speed) * (1 - math.exp(-SPEED_EASE * dt))
	-- (V9-2c: inside a time bubble it walks at the bubble's time: TimeScale, set on this screen by
	-- Client/SlowMotion; its lift holds the bubble's gravity.)
	local ts = timeScaleOf(rig)
	ghostLegs(rig, state ~= "Crawling") -- (every step: a hand-off or a re-prepare can turn the legs solid again)
	if (GameConfig :: any).BLOCKED_EASE and rig.speed > 2 then
		-- (PHYSICS_DEEP: pushed back against its own way (it walked into something): stop pushing, so it does not
		-- bounce off it again and again; the stuck logic then takes it round)
		local v = rig.pelvis.AssemblyLinearVelocity
		local hv = Vector3.new(v.X, 0, v.Z)
		if hv.Magnitude > 0.5 and hv.Unit:Dot(rig.heading) < -0.3 then
			rig.speed = 2
			rig.stuckTime += 0.25
		end
	end
	rig.drive.VectorVelocity = rig.heading * rig.speed * ts
	if GAME_SERVER_GAIT and IS_SERVER and state ~= "Crawling" and rig.model:GetAttribute("Mood") == nil then
		serverGait(rig, dt) -- (SERVER_GAIT: a body the server simulates steps its legs too)
	end
	if (GameConfig :: any).PHYSICS_PROBE and rig.model:GetAttribute("IsDummy") == true then
		-- (PHYSICS_DEEP probe, off by default: the body moving AGAINST its own drive (pushed back), with why)
		local v = rig.pelvis.AssemblyLinearVelocity
		local hv = Vector3.new(v.X, 0, v.Z)
		local P = rig :: any
		if hv.Magnitude > 0.5 and rig.speed > 0.5 and hv.Unit:Dot(rig.heading) < -0.3 and os.clock() - (P.probeAt or 0) > 1 then
			P.probeAt = os.clock()
			local touching = {}
			for _, p in rig.parts do
				if p ~= rig.root then
					for _, q in p:GetTouchingParts() do
						if not q:IsDescendantOf(rig.model) then
							local owner = q:FindFirstAncestorOfClass("Model")
							touching[p.Name .. ">" .. (if owner then owner.Name .. "." else "") .. q.Name .. string.format("(%.1f)", q.Size.Y)] = true
						end
					end
				end
			end
			local list = {}
			for k in touching do
				table.insert(list, k)
			end
			print(("[PhysProbe] %s state=%s speed=%.1f v=%.1f back=%.2f fleeing=%s nav=%s touching=%s"):format(
				rig.model:GetAttribute("PersonName") or rig.model.Name, state, rig.speed, hv.Magnitude, hv.Unit:Dot(rig.heading),
				tostring(fleeing), tostring(rig.model:GetAttribute("NavHome") ~= nil), table.concat(list, ",", 1, math.min(#list, 5))))
		end
	end
	if ts > 1 and rig.lift.Enabled then
		rig.lift.MaxAxesForce = Vector3.new(0, rig.mass * Config.NORMAL_GRAVITY * 4 * ts * ts, 0)
	end

	-- Hold the pelvis at walking (or crawling) height over the ground below it.
	local height = if state == "Crawling" then CRAWL_HEIGHT else rig.standOffset + WALK_HOVER
	-- (V9-0z: a GOD MODE kind walks its own way: Gait "Hop" (BOUNCY) bobs up and down as it goes,
	-- "Wobble" (FLOPPY) rolls from side to side; set by DummySpawn.)
	local gait = rig.model:GetAttribute("Gait")
	if gait == "Hop" and state ~= "Crawling" and rig.speed > 1 then
		height += math.abs(math.sin(os.clock() * 7)) * 1.6
	end
	-- (S1 SMOOTH MOTION: the legs carry the body: the pelvis dips at each foot strike and rises mid-stride, 0.18 studs
	-- walking, 0.25 running; and it leans forward speeding up, back and settling when it stops)
	local R = rig :: any
	if GAME_SMOOTH and state ~= "Crawling" and gait == nil then
		local running = rig.speed > 11
		R.bobPhase = ((R.bobPhase or 0) + rig.speed * dt / (if running then 9.4 else 4.7)) % 1
		local amp = math.clamp(rig.speed / 8, 0, 1) * (if running then 0.25 else 0.18)
		height -= amp * (0.5 + 0.5 * math.cos(R.bobPhase * math.pi * 4))
		local accel = (rig.speed - (R.lastSpeed or rig.speed)) / math.max(dt, 1e-3)
		R.lastSpeed = rig.speed
		if (GameConfig :: any).LEAN_SMOOTH then
			-- (PHYSICS_DEEP 2d: the lean from a speed smoothed over ~0.3 s, with a dead zone: noisy per-frame speed made
			-- the body rock forward and back)
			local was = R.smoothSpeed or rig.speed
			R.smoothSpeed = was + (rig.speed - was) * (1 - math.exp(-dt / 0.3))
			accel = (R.smoothSpeed - was) / math.max(dt, 1e-3)
			if math.abs(accel) < 1.5 or rig.speed < 1 then
				accel = 0
			end
		end
		-- (owner 27 Nov late, 3rd time: "de læner sig virkelig mærkeligt bagud nogle gange og går". UPRIGHT_WALK: a slowing
		-- body leaned BACK up to 0.1 rad (accel < 0); a walking person never does. The lean is now only forward: a small one
		-- that grows with the speed (a walk ~2 deg, a run ~6 deg), plus a little more while speeding up.)
		-- (WALK_LEAN_SMALL, owner 28 Nov: "they lean forward" now. The forward lean grew to 0.1 rad (6 deg) at a run plus
		-- up to 0.05 more speeding up, and the chest followed it (ChestBalance): it read as a stoop. Now a walk is upright
		-- (under 1 deg) and a run leans at most 2 deg; no extra lean for speeding up.)
		local want = if (GameConfig :: any).WALK_LEAN_SMALL then math.clamp((rig.speed - 6) * 0.004, 0, 0.035)
			elseif (GameConfig :: any).UPRIGHT_WALK
			then math.clamp(rig.speed * 0.008, 0, 0.1) + math.clamp(accel * 0.008, 0, 0.05)
			else math.clamp(accel * 0.012, -0.1, 0.14)
		R.lean = (R.lean or 0) + (want - (R.lean or 0)) * (1 - math.exp(-6 * dt))
	end
	rig.lift.Position = Vector3.new(here.X, groundY + height, here.Z)

	-- Upright and facing the heading; crawling: face down, head first, chest a little up.
	local up = Vector3.yAxis
	if state == "Crawling" then
		local x = (rig.heading * math.cos(CRAWL_PITCH) + up * math.sin(CRAWL_PITCH)).Unit
		local y = (up * math.cos(CRAWL_PITCH) - rig.heading * math.sin(CRAWL_PITCH)).Unit
		rig.balance.CFrame = CFrame.fromMatrix(Vector3.zero, x, y)
	else
		local upright = swayUp(rig, hurtOf(rig), up)
		if GAME_SMOOTH and type(R.lean) == "number" then
			upright = (upright + rig.heading * R.lean).Unit
		end
		if gait == "Wobble" and rig.speed > 0.5 then
			local roll = math.sin(os.clock() * 5) * 0.18
			upright = (upright * math.cos(roll) + rig.heading:Cross(up).Unit * math.sin(roll)).Unit
		end
		rig.balance.CFrame = uprightFrame(upright, rig.heading)
	end
end

-- Hurt by what it hits: in the Ragdoll and Out states, a part that loses a lot of speed in one step
-- has hit something hard. The limb that stopped hardest may break; the head or the whole body
-- stopping hard knocks it out cold (lab dummies, as for head knocks). Dummies only (not avatars).
local function checkImpact(rig: Rig)
	if rig.model:GetAttribute("IsDummy") ~= true then
		return
	end
	local now = os.clock()
	-- Speeds from an earlier stretch on the floor or standing are not last step's: start over.
	if now - rig.impactCheckedAt > 0.1 then
		table.clear(rig.impactSpeeds)
	end
	rig.impactCheckedAt = now
	local fresh = now - rig.lastImpulseAt < IMPACT_AFTER_HIT
	local bestLimb: BasePart? = nil
	local bestLoss, headLoss, pelvisLoss = 0, 0, 0
	local trunkJolt = 0 -- the biggest change of the trunk's velocity (a landing at a slant loses
	-- little speed but turns hard: the fall is stopped while the slide goes on)
	local speeds = rig.impactSpeeds
	-- (V9-P3 fix round 1: arms that brace a fall take the ground by design: they never break doing it.)
	local catching = rig.bracing == true or (rig.catchUntil ~= nil and now < rig.catchUntil + 0.15)
	for _, p in rig.parts do
		if p ~= rig.root and (BREAKABLE[p.Name] or p == rig.pelvis or p.Name == "Head") then
			local v = p.AssemblyLinearVelocity
			local before = speeds[p]
			speeds[p] = v
			if before and not fresh and before.Magnitude >= IMPACT_MIN_SPEED then
				local loss = before.Magnitude - v.Magnitude
				if p == rig.pelvis or p.Name == "Head" then
					trunkJolt = math.max(trunkJolt, (before - v).Magnitude)
				end
				if p == rig.pelvis then
					pelvisLoss = loss
				elseif p.Name == "Head" then
					headLoss = loss
				elseif loss > bestLoss and not (catching and (string.find(p.Name, "Arm", 1, true) or string.find(p.Name, "Hand", 1, true))) then
					bestLoss, bestLimb = loss, p
				end
			end
		end
	end
	if fresh or now - rig.lastImpactAt < IMPACT_GAP then
		return
	end
	local hurt = false
	-- The injuries the launch carried, at the first real impact of the flight.
	-- A pending injury that found no impact in time is forgotten (not carried to a later flight).
	if now >= rig.pendingUntil and (rig.pendingLimb or rig.pendingKO) then
		rig.pendingLimb = nil
		rig.pendingKO = false
	end
	-- Landed: the trunk stopped hard, or the body has come to rest (a lob that rolls to a stop
	-- still lands); never while held.
	-- (Resting is on the floor, not hanging at the top of a flight; the ray only when it matters.)
	-- (A jolt only counts by the floor: in the air a struck head or limb is still being yanked about
	-- by the body for a moment after the hit.)
	local pending = now < rig.pendingUntil
		and rig.held == 0
		and (
			(trunkJolt >= PENDING_IMPACT and not isAirborne(rig))
			or (now - rig.lastImpulseAt > 0.3 and rig.pelvis.AssemblyLinearVelocity.Magnitude < 5 and not isAirborne(rig))
		)
	-- (A hard knock on the way, against a wall or another dummy, breaks the limb the launch struck,
	-- not some other one: what the player hit is what gets hurt.)
	local struck = rig.pendingLimb
	if struck and struck.Parent and now < rig.pendingUntil and (pending or bestLoss >= BREAK_IMPACT) then
		hurt = breakLimb(rig, struck) or hurt
		rig.pendingLimb = nil
	end
	-- One limb per impact: the one the launch struck, else the one that stopped hardest.
	local limb = bestLimb
	if not hurt and limb and bestLoss >= BREAK_IMPACT then
		hurt = breakLimb(rig, limb) or hurt
	end
	local knockedOut = (pending and rig.pendingKO) or headLoss >= HEAD_KO_IMPACT or pelvisLoss >= KO_IMPACT
	if pending then
		rig.pendingKO = false
		rig.pendingUntil = 0
	end
	if rig.state == "Ragdoll" and rig.held == 0 and homeOf(rig) and knockedOut then
		rig.koUntil = now + KO_MIN + math.random() * (KO_MAX - KO_MIN)
		enter(rig, "Out")
		hurt = true
	end
	if hurt then
		rig.lastImpactAt = now
		rig.lastHitAt = now -- hurt: it remembers (and runs from people for a while)
	end
end

-- Out cold or dead from its wounds (VitalsService's Vital, replicated): it goes limp and stays
-- down until it is patched up.
local function vitalDown(rig: Rig): boolean
	local vital = rig.model:GetAttribute("Vital")
	-- (V9-0z: a spent GOD MODE body, KO'd once, stays down until it goes: DummySpawn.)
	return vital == "Unconscious" or vital == "Dead" or rig.model:GetAttribute("Spent") == true
end

ActiveRagdoll.lodTurn = false
local LOD_PHONE = game:GetService("RunService"):IsClient() and not game:GetService("UserInputService").KeyboardEnabled -- (phones, tablets, consoles)
local function update(dt: number)
	-- (Limp bodies still moving: a heap coming down. Ones lying still, asleep, cost nothing and do not count.)
	table.clear(limpMoving)
	for _, r in rigs do
		if (r.state == "Ragdoll" or r.state == "Out") and r.pelvis.Parent and r.pelvis.AssemblyLinearVelocity.Magnitude > CALM_SPEED then
			table.insert(limpMoving, r.pelvis.Position)
		end
	end
	local eye = if workspace.CurrentCamera then workspace.CurrentCamera.CFrame.Position else Vector3.zero
	ActiveRagdoll.lodTurn = not ActiveRagdoll.lodTurn
	local nth = 0 -- (0.50.3, fps: the resting bodies take turns, half each step, never all in one)
	for model, rig in rigs do
		nth += 1
		local turn = ActiveRagdoll.lodTurn ~= (nth % 2 == 0)
		if GAME_LIFT_LEASH and rig.lift.Enabled and rig.pelvis.Parent and (rig.state == "Standing" or rig.state == "Walking")
			and not (rig :: any).seatW then
			local lp, pp = rig.lift.Position, rig.pelvis.Position
			if Vector3.new(lp.X - pp.X, 0, lp.Z - pp.Z).Magnitude > LIFT_LEASH then
				rig.lift.Position = pp - Vector3.new(0, WALK_HOVER - 0.02, 0)
				for _, part in rig.parts do
					if not part.Anchored then
						part.AssemblyLinearVelocity = Vector3.zero
						part.AssemblyAngularVelocity = Vector3.zero
					end
				end
				ActiveRagdoll.leashCatches = (ActiveRagdoll.leashCatches or 0) + 1
				rig.model:SetAttribute("LeashAt", os.clock()) -- (local only: the proof reads it)
			end
		end
		-- (23 Nov 2026, fps on phones: a body far off that just stands or lies takes every second step; what holds it up
		-- are constraints, they work on in between.)
		local far: any = rig
		if LOD_PHONE and (rig.state == "Standing" or rig.state == "Out") and rig.held == 0 and os.clock() - (rig.lastImpulseAt or 0) > 2
			and not far.seatW and (rig.pelvis.Position - eye).Magnitude > 28 and turn then
			rig.stateTime += dt
			continue
		end
		if not model.Parent or not rig.pelvis.Parent then
			rigs[model] = nil
			continue
		end
		rig.stateTime += dt
		-- (OVERVIEW 0.1 B, Systems/RagdollDirector: far from every player and not in use: no brain, no pose update; its
		-- held joints keep it as it is, at no cost. A touch or hit wakes it on the server at once.)
		if model:GetAttribute("Parked") == true and rig.held == 0 then
			continue
		end
		governSpeed(rig)
		-- (24 Nov 2026, fps: a body nothing has touched for 2 s has no limb to hold back; every second step is enough.)
		if not (LOD_PHONE and turn and os.clock() - (rig.lastImpulseAt or 0) > 2 and (rig.state == "Standing" or rig.state == "Walking")) then
			guardLimbs(rig)
		end
		if GAME_HARD_PHYS then
			hardChecks(rig)
		end
		if GAME_TELEPORT_LIFT then
			-- (TELEPORT_LIFT_RESET, RUN 0.1: after a set-down or any server teleport (DummyControl.move) the standing hold's
			-- lift still pointed at the OLD spot until think() looked again, and pulled the body back across at up to
			-- 30-47 studs/s: the "flung with no hit" CALM_GUARD saw. A pelvis that jumped over 6 studs in one step moves the
			-- lift with it at once, and the body starts still.)
			local R: any = rig
			local here = rig.pelvis.Position
			local last = R.lastPelvisAt
			R.lastPelvisAt = here
			if last and (here - last).Magnitude > 6 and rig.lift.Enabled and rig.state == "Standing" then
				rig.lift.Position = here - Vector3.new(0, WALK_HOVER - 0.02, 0)
				for _, part in rig.parts do
					if not part.Anchored then
						part.AssemblyLinearVelocity = Vector3.zero
					end
				end
			end
		end
		if GAME_CALM_GUARD then
			calmGuard(rig)
		end
		if GAME_LIMP_GUARD then
			limpGuard(rig)
		end
		if GAME_STAND_STIFF then
			standStiff(rig)
		end
		if GAME_SWAY_PROBE then
			swayProbe(rig)
		end
		local state = rig.state
		if state ~= "Ragdoll" and state ~= "Out" and state ~= "Frozen" and rig.held == 0 and vitalDown(rig) then
			enter(rig, "Ragdoll")
			state = rig.state
			-- (V9-0ac fix round 1: a body killed by a round falls away from it, not in a heap where it stood.)
			local dir = if ActiveRagdoll.seated(rig) then nil else rig.lastShotDir
			if dir and rig.lastShotAt and os.clock() - rig.lastShotAt < DEATH_PUSH_WINDOW then
				local push = dir * DEATH_PUSH + Vector3.new(0, -2, 0)
				for _, p in rig.parts do
					if p ~= rig.root then
						p:ApplyImpulse(push * p.Mass)
					end
				end
			end
			rig.lastShotDir = nil
		end

		local sat: any = rig
		-- (23 Nov 2026, owner: the upper body and the legs turn together: the chest takes the hips' turn, and what it is
		-- behind by.)
		if (state == "Standing" or state == "Walking" or state == "Fleeing") and rig.chest and rig.chest ~= rig.pelvis and not rig.chest.Anchored then
			local off = rig.pelvis.CFrame:VectorToObjectSpace(rig.chest.CFrame.LookVector)
			local yaw = math.atan2(-off.X, -off.Z)
			if math.abs(yaw) > 0.03 then
				local spin = rig.chest.AssemblyAngularVelocity
				local want = rig.pelvis.AssemblyAngularVelocity.Y - math.clamp(yaw, -1.2, 1.2) * 14
				rig.chest.AssemblyAngularVelocity = Vector3.new(spin.X, spin.Y + (want - spin.Y) * 0.7, spin.Z)
			end
		end
		if (state == "Walking" or state == "Fleeing" or state == "Flinch" or state == "Stumble" or state == "Crawling") and ActiveRagdoll.seated(rig) then
			enter(rig, "Standing")
			state = rig.state
		end
		if state == "Standing" and (sat.seatW or ActiveRagdoll.seated(rig)) and ActiveRagdoll.holdSeat(rig, dt, false) then
			-- (on the bench: it neither thinks of going anywhere nor loses its balance)
		elseif (state == "Ragdoll" or state == "Out") and sat.seatW and ActiveRagdoll.seated(rig) then
			if vitalDown(rig) or os.clock() < rig.koUntil then
				ActiveRagdoll.holdSeat(rig, dt, true)
			else
				startRamp(rig, "Recovering", 0.8) -- (awake: it sits up again)
			end
		elseif state == "Recovering" and sat.seatW and ActiveRagdoll.seated(rig) then
			updateRamp(rig)
			if rig.state == "Standing" or rig.state == "Recovering" then
				ActiveRagdoll.holdSeat(rig, dt, false)
			end
		elseif state == "Standing" then
			if tiltDegrees(rig) > 60 then
				enter(rig, "Ragdoll")
			else
				think(rig)
				-- (V11 item 13: a Mood from Server/Mourning holds its pose: shock, kneeling in grief, CPR.)
				local mood = rig.model:GetAttribute("Mood")
				local moodRig: any = rig
				local moodPose = if rig.state == "Standing" and type(mood) == "string" then Poses.MOODS[mood] else nil
				local rideArms = rig.model:GetAttribute("RideArms")
				if mood == "Ride" and moodPose and typeof(rideArms) == "Vector2" then
					moodPose = function(t: number, b: number?)
						return Poses.ride(t, b, rideArms)
					end
				end
				-- (FIXES_27NOV_LATE 2, owner: "De samler ikke hænderne når de laver cpr": the shoulder joint's cone (110 degrees)
				-- stopped the straight arms 1.97 studs apart; the stacked-hands pose needs about 146, so it opens for CPR only.)
				local cprNow = (mood == "CPR" or mood == "CPRFast") and moodPose ~= nil
				if cprNow ~= (moodRig.cprCone == true) then
					moodRig.cprCone = cprNow
					for _, side in { "Right", "Left" } do
						local arm = rig.model:FindFirstChild(side .. "UpperArm")
						local bs = arm and arm:FindFirstChild(side .. "ShoulderBallSocket")
						if bs and bs:IsA("BallSocketConstraint") then
							if cprNow then
								bs:SetAttribute("ConeWas", bs:GetAttribute("ConeWas") or bs.UpperAngle)
								bs.UpperAngle = 155
							else
								bs.UpperAngle = (bs:GetAttribute("ConeWas") :: number?) or bs.UpperAngle
							end
						end
					end
				end
				if moodPose then
					applyPose(rig, moodPose(rig.stateTime))
					moodRig.moodPosed = true
				elseif moodRig.moodPosed then
					moodRig.moodPosed = nil
					if rig.state == "Standing" then
						applyPose(rig, Poses.REST)
					end
				end
				-- F86 (owner: "Benene bugger STADIG når de giver cpr"; Config.MOOD_LEGS): a kneeling mood (CPR, mourning, checking,
				-- wrapping a wound) used to bend the legs into a kneel while the lift still held the pelvis at STANDING height, so
				-- the legs fought it. Now the lift's target drops to kneeling height (the knee on the ground) over 0.5 s and comes
				-- back up over 0.6 s when the mood ends; the drive stays zero (Standing).
				if GAME_MOOD_LEGS and rig.state == "Standing" then
					local want = if type(mood) == "string" and KNEEL_MOODS[mood] then 1 else 0
					local w = moodRig.kneelW or 0
					if w ~= want then
						local dt = 1 / 30
						w = math.clamp(w + (if want > w then dt / 0.5 else -dt / 0.6), 0, 1)
						moodRig.kneelW = w
					end
					if w > 0 or moodRig.kneelSet then
						if not moodRig.kneelGround then
							-- (the ground right under it now: the getup's groundY may be from somewhere else)
							local hit = Workspace:Raycast(rig.pelvis.Position + Vector3.new(0, 1, 0), Vector3.new(0, -(rig.standOffset + 4), 0), rig.rayParams)
							moodRig.kneelGround = if hit then hit.Position.Y else rig.pelvis.Position.Y - rig.standOffset
						end
						local e = w * w * (3 - 2 * w)
						local p = rig.lift.Position
						local x, z = p.X, p.Z
						-- (CPR_KNEEL_FWD, realism pass 28 Nov, measured: the helper reached 1.6 studs from the chest, but as it knelt
						-- the pelvis slid ~2.6 studs back, so the hands ended 3.7 studs short of the chest. While it kneels for CPR
						-- (a HomeLook = the chest), the lift's ground point moves towards the chest by that slide, from where it
						-- started to kneel, and goes back as it stands.)
						if (GameConfig :: any).CPR_KNEEL_FWD then
							local look = rig.model:GetAttribute("HomeLook")
							local cpr = type(mood) == "string" and string.sub(mood, 1, 3) == "CPR"
							if moodRig.kneelBase == nil and w > 0 then
								moodRig.kneelBase = Vector3.new(p.X, 0, p.Z)
							end
							local base = moodRig.kneelBase
							if base and typeof(look) == "Vector3" and (cpr or moodRig.kneelFwd) then
								local to = Vector3.new(look.X, 0, look.Z) - base
								local fwd = if to.Magnitude > 0.1 then to.Unit * math.min(KNEEL_FWD, math.max(0, to.Magnitude - 0.6)) else Vector3.zero
								moodRig.kneelFwd = cpr or nil
								x, z = base.X + fwd.X * e, base.Z + fwd.Z * e
							end
						end
						rig.lift.Position = Vector3.new(x, moodRig.kneelGround + rig.standOffset - KNEEL_DROP * e - kneelExtra(rig, moodRig.kneelGround, 1 / 30, w >= 1) * e, z)
						moodRig.kneelSet = w > 0 or nil
						if w <= 0 then
							moodRig.kneelGround = nil
							moodRig.kneelBase = nil
							moodRig.kneelFwd = nil
							(rig :: any).kneelExtra = nil -- (KNEEL_GROUND: measured again at the next kneel)
						end
					end
				end
				-- (V9-P3: hurt, it sways on its feet; whole, it stands still as before.)
				local hurt = if rig.state == "Standing" and rig.held == 0 then hurtOf(rig) else 0
				if hurt > 0 then
					rig.balance.CFrame = uprightFrame(swayUp(rig, hurt, Vector3.yAxis), rig.heading)
				elseif rig.swaySeed and rig.state == "Standing" then
					rig.balance.CFrame = uprightFrame(Vector3.yAxis, rig.heading) -- (patched up: straight again)
					rig.swaySeed = nil
				end
			end
		elseif state == "Walking" or state == "Fleeing" or state == "Crawling" then
			-- F93 (owner 27 Nov: "Benene lakker stadig naar der gives CPR"; Config.CPR_STILL): the CPR giver is in WALKING
			-- (its Home is by the patient), so the walk kept re-aiming the heading, driving and holding the pelvis at
			-- STANDING height while the mood pose bent the legs into a kneel: the legs fought every frame. Now, at its spot
			-- (within 3 studs of Home, out at 4.5), a kneeling mood HOLDS: no drive, the heading frozen, the mood pose on
			-- every joint, and the lift eased down to kneeling height (the knee on the ground). Only the arms and the waist
			-- move with the pumps (Poses.MOODS).
			local kmood = rig.model:GetAttribute("Mood")
			local kr: any = rig
			local khome = if GAME_CPR_STILL and state == "Walking" and type(kmood) == "string" and KNEEL_MOODS[kmood] then homeOf(rig) else nil
			local kpe = rig.pelvis.Position
			if khome and Vector3.new(khome.X - kpe.X, 0, khome.Z - kpe.Z).Magnitude < (if kr.kneelHold then 4.5 else 3) then
				kr.kneelHold = true
				rig.speed = 0
				rig.drive.VectorVelocity = Vector3.zero
				rig.balance.CFrame = uprightFrame(Vector3.yAxis, rig.heading)
				local kpose = Poses.MOODS[kmood]
				if kpose then
					applyPose(rig, kpose(rig.stateTime))
				end
				if not kr.kneelGround2 then
					local hit = Workspace:Raycast(kpe + Vector3.new(0, 1, 0), Vector3.new(0, -(rig.standOffset + 4), 0), rig.rayParams)
					kr.kneelGround2 = if hit then hit.Position.Y else kpe.Y - rig.standOffset
				end
				kr.kneelW2 = math.min(1, (kr.kneelW2 or 0) + dt / 0.5)
				local e = kr.kneelW2 * kr.kneelW2 * (3 - 2 * kr.kneelW2)
				local lp = rig.lift.Position
				rig.lift.Position = Vector3.new(lp.X, kr.kneelGround2 + rig.standOffset + WALK_HOVER * (1 - e) - KNEEL_DROP * e - kneelExtra(rig, kr.kneelGround2, dt, kr.kneelW2 >= 1) * e, lp.Z)
			else
				if kr.kneelHold then
					kr.kneelHold = nil
					kr.kneelGround2 = nil
					kr.kneelW2 = nil
					kr.kneelExtra = nil -- (KNEEL_GROUND)
				end
				updateMoving(rig, dt)
			end
		elseif state == "Flinch" then
			if (GameConfig :: any).HIT_REACT_V2 and rig.hitSpot then
				applyPose(rig, Poses.hitReact(rig.hitSpot, rig.hitVariant or 1, rig.hitSide, rig.hitLimbSide, rig.stateTime, rig.hitStrength))
			else
				applyPose(rig, Poses.flinch(rig.hitRegion, rig.hitSide, rig.hitLimbSide, rig.stateTime))
			end
			if rig.stateTime > 0.35 then
				startRamp(rig, "Recovering", 0.3)
			end
		elseif state == "Stumble" then
			applyPose(rig, Poses.brace(rig.stateTime))
			local tilt = tiltDegrees(rig)
			if tilt > TIP_TO_RAGDOLL_DEG or rig.stateTime > 2.5 then
				enter(rig, "Ragdoll")
			elseif rig.stateTime > 0.9 and tilt < 20 and torsoSpeed(rig) < 4 then
				startRamp(rig, "Recovering", 0.35)
			end
		elseif state == "Ragdoll" or state == "Out" then
			-- (FIXES 10.5, Config.LANDING_TWITCH: a hard landing (from over 25 to under 10 studs/s) is followed by 1-2 small
			-- twitches of a hand or a foot, 0.5-1.4 s later, then it lies still: a body, not a sack)
			if (GameConfig :: any).LANDING_TWITCH then
				local R = rig :: any
				local speed = rig.pelvis.AssemblyLinearVelocity.Magnitude
				if (R.lastSpeed or 0) > 25 and speed < 10 and rig.stateTime > 0.3 and os.clock() - (R.lastTwitch or 0) > 4 then
					R.lastTwitch = os.clock()
					local model = rig.model
					for k = 1, math.random(1, 2) do
						task.delay(0.5 + k * 0.45 + math.random() * 0.3, function()
							local names = { "LeftHand", "RightHand", "LeftFoot", "RightFoot", "LeftLowerArm", "RightLowerLeg" }
							local limb = model:FindFirstChild(names[math.random(#names)])
							if limb and limb:IsA("BasePart") and not limb.Anchored then
								limb.AssemblyLinearVelocity += Vector3.new(math.random() - 0.5, 0.8, math.random() - 0.5).Unit * (5 + math.random() * 3)
							end
						end)
					end
				end
				R.lastSpeed = speed
			end
			if GAME_NO_FREEZE then
				-- (F46: limp means limp: a late kinematic flag (a state report from before the fall) froze the body stiff,
				-- mid-pose or mid-air; on the simulating screen no joint of a limp body is ever kinematic)
				for name, joint in rig.joints do
					if joint.IsKinematic then
						joint.IsKinematic = false
					end
				end
			end
			-- F91 (Config.BOWL_BALL): rolled down the bowling lane, it holds a tight BALL (Poses.curl with standing tone on
			-- every joint, no balance) until Bowling clears Curl at the pins; then it is limp again and bursts into them.
			local cr: any = rig
			if GAME_BOWL_BALL and rig.model:GetAttribute("Curl") == true then
				if not cr.curled then
					cr.curled = true
					for name, joint in rig.joints do
						local t = Tone.get("Standing", name)
						if t and name ~= "Root" then
							setJoint(joint, t, true)
						end
					end
				end
				applyPose(rig, Poses.curl(rig.stateTime))
			elseif cr.curled then
				cr.curled = nil
				applyProfile(rig, rig.limpProfile or "Ragdoll")
			end
			checkImpact(rig)
			local flying = isAirborne(rig)
			local P = (GameConfig :: any).PHYSICS
			if flying ~= rig.airborne then
				if not flying and rig.held == 0 then
					emit("Land", rig, rig.pelvis.Position, rig.pelvis.AssemblyLinearVelocity.Magnitude)
					-- (V9-P3 fix round 1: braced as it came down: the arms keep their tone through the
					-- first contact, so they really catch it.)
					if rig.bracing and P and P.CATCH_TIME then
						rig.catchUntil = os.clock() + P.CATCH_TIME
					end
					-- (LAND_TUMBLE: a body that comes down fast along the ground rolls on over its head, as a real one does,
					-- instead of stopping flat on the spot: the chest and the pelvis get a spin about the axis across its path.)
					if GAME_LAND_TUMBLE then
						local v = rig.pelvis.AssemblyLinearVelocity
						local along = Vector3.new(v.X, 0, v.Z)
						if along.Magnitude >= TUMBLE_MIN then
							local axis = Vector3.yAxis:Cross(along.Unit)
							local spin = math.min(TUMBLE_MAX, along.Magnitude * TUMBLE_SPIN)
							for _, p in { rig.chest, rig.pelvis } do
								if p and p.Parent and not p.Anchored then
									p.AssemblyAngularVelocity += axis * spin
								end
							end
						end
					end
				end
				rig.bracing = false
				rig.airborne = flying
				rig.model:SetAttribute("Airborne", flying)
			end
			-- (LIMB_DRAG: in a fast flight the air holds back the light ends, hands and feet first, so the limbs trail behind
			-- the trunk and flutter instead of flying along stiff with it.)
			if GAME_LIMB_DRAG and flying and rig.held == 0 then
				for name, k in DRAG_PARTS do
					local p = rig.model:FindFirstChild(name)
					if p and p:IsA("BasePart") and not p.Anchored then
						local v = p.AssemblyLinearVelocity
						if v.Magnitude > DRAG_MIN then
							p.AssemblyLinearVelocity = v - v * math.min(0.5, k * dt)
						end
					end
				end
			end
			-- (BODY_KNOCK: a body flying fast into one that stands knocks it over, part of its speed passed on, as in the
			-- bowling of the big ragdoll games; once a second per body, only between bodies this machine simulates.)
			if GAME_BODY_KNOCK and rig.held == 0 then
				local pv = rig.pelvis.AssemblyLinearVelocity
				if pv.Magnitude >= KNOCK_MIN then
					local now = os.clock()
					for otherModel, other in rigs do
						if other ~= rig and other.held == 0 and (other.state == "Standing" or other.state == "Walking" or other.state == "Fleeing" or other.state == "Recovering")
							and now - ((other :: any).knockedAt or -math.huge) > 1 and other.pelvis.Parent
							and (other.pelvis.Position - rig.pelvis.Position).Magnitude < KNOCK_REACH then
							(other :: any).knockedAt = now
							ActiveRagdoll.push(otherModel, pv * KNOCK_SHARE)
						end
					end
				end
			end
			-- Held: dangle and kick. Flying free: windmill. Lying: limp.
			-- Out cold or dead: limp even in the air or in a grab (round 4, M10: no kicking).
			local down = vitalDown(rig)
			local catching = not flying and rig.catchUntil ~= nil and os.clock() < rig.catchUntil and rig.held == 0
			local profile = if state == "Out" or down then "Ragdoll" elseif rig.held > 0 then "Held" elseif flying or catching then "Airborne" else "Ragdoll"
			if profile ~= rig.limpProfile then
				rig.limpProfile = profile
				applyProfile(rig, profile)
				if profile == "Ragdoll" then
					applyPose(rig, Poses.REST)
				end
			end
			if profile == "Held" then
				applyPose(rig, Poses.dangle(rig.stateTime))
			elseif profile == "Airborne" then
				-- (V9-P3: falling towards the ground it braces: the arms reach out to catch it, the head
				-- tucks, the knees bend; high up it windmills. Fix round 1: on the time to impact (about
				-- a third of a second, at the body's own clock in a time bubble), not a fixed height.)
				local bracing = catching
				if not bracing and (GameConfig :: any).PHYSICS_V9 and P and P.BRACE_TTI then
					local ts = timeScaleOf(rig)
					local fall = -rig.pelvis.AssemblyLinearVelocity.Y / ts
					-- (Not in a fast bubble: the fall is over in a blink there, and the pose fought the
					-- bubble's own gravity forces (T157).)
					-- (Fix round 2: arms out ahead catch a fall only when the chest faces down or ahead; on its
					-- back the "ahead" is the sky, so a body falling backwards does not reach up.)
					if fall > P.BRACE_FALL and ts <= 1 and rig.chest.CFrame.LookVector.Y < 0.35 then
						local ground = Workspace:Raycast(rig.pelvis.Position, Vector3.new(0, -P.BRACE_PROBE, 0), rig.rayParams)
						if ground then
							local gap = math.max(0, rig.pelvis.Position.Y - ground.Position.Y - AIR_CLEARANCE)
							bracing = gap / fall < P.BRACE_TTI
						end
					end
				end
				if bracing ~= (rig.bracing == true) then
					rig.model:SetAttribute("Bracing", bracing or nil) -- (on a change only: the bench and the looks read it)
				end
				rig.bracing = bracing
				applyPose(rig, if bracing then Poses.catch(rig.stateTime) else Poses.flail(rig.stateTime))
			end
			-- (Fix round 2: out of the air and the catch, the brace is over: a stale flag kept arms unbreakable
			-- on later knock-downs.)
			if profile ~= "Airborne" and rig.bracing then
				rig.bracing = false
				rig.model:SetAttribute("Bracing", nil)
			end
			-- (D3 WRITHE, ANATOMY_PLAN D: hurt but awake (bleeding or a broken limb) and lying still: for its first 8 s down
			-- it pulls its knees up and curls for 1.2 s in every 3 s, then lies limp again, before it tries to get up.)
			if (GameConfig :: any).WRITHE then
				local wr: any = rig
				local hurtNow = state == "Ragdoll" and not down and profile == "Ragdoll" and rig.held == 0
					and (rig.model:GetAttribute("Bleeding") == true or next(rig.broken) ~= nil)
					and rig.stateTime > 1.5 and rig.stateTime < 9.5
				local want = hurtNow and (rig.stateTime % 3) < 1.2
				if want ~= (wr.writhing == true) then
					wr.writhing = want
					applyProfile(rig, if want then "Airborne" else "Ragdoll")
					if not want then
						applyPose(rig, Poses.REST)
					end
				end
				if want then
					applyPose(rig, Poses.curl(rig.stateTime))
				end
			end
			-- (KO_SPREAD, RUN item 2: measured 29 Nov: a KO body stopped within 0.5 s folded 73-81 degrees at the hips (settle()
			-- brakes it as it lands), so it lay like a pocket knife; the leader's lie stretched out. For 1.4 s after the first
			-- 0.5 s down a soft tone pulls the joints to REST (straight), then it goes limp again.)
			if (GameConfig :: any).KO_SPREAD and state == "Ragdoll" and rig.held == 0 and not flying then
				local sp: any = rig
				local want = rig.stateTime > 0.5 and rig.stateTime < 2.6 and sp.writhing ~= true -- (round 10, both: 'crumpled, limbs folded under': 1.8 s let it fold before it settled; 3.4 s read stiff; 2.6 s) -- (per-point round 7, both reviewers: 'stiff, symmetric, a frozen action pose': the hold ran to 3.4 s, so a body was still held when looked at; now 1.8 s, then limp) (round 1: held to 3.4 s)
				if want ~= (sp.spreading == true) then
					sp.spreading = want
					applyProfile(rig, if want then "Airborne" else "Ragdoll")
				end
				if want then
					-- (per-point round 7: every body lay the same; each now gets its own uneven spread from its seed)
					if not sp.spreadPose then
						local r = Random.new(sp.seed or math.random(1, 1e6))
						local function ang(x: number, y: number, z: number): CFrame
							return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
						end
						sp.spreadPose = {
							RightShoulder = ang(r:NextNumber(-5, 5), 0, r:NextNumber(6, 16)), -- (pose-only review, both: 'an arm raised over the head'; measured: the left hand pointed headward (dot +0.74..0.99): the +-15 forward swing let it pass overhead) -- (round 11: 0-14 read 'a clump', round 8's 5-35 'a star': between) -- (round 8: both: 'arms near the sides, legs together'; 5-35 read as a star)
							LeftShoulder = ang(r:NextNumber(-5, 5), 0, -r:NextNumber(6, 16)),
							RightElbow = ang(r:NextNumber(0, 10), 0, 0),
							LeftElbow = ang(r:NextNumber(0, 10), 0, 0),
							RightHip = ang(r:NextNumber(0, 15), 0, r:NextNumber(0, 6)),
							LeftHip = ang(r:NextNumber(0, 15), 0, -r:NextNumber(0, 6)),
							RightKnee = ang(-r:NextNumber(0, 20), 0, 0),
							LeftKnee = ang(-r:NextNumber(0, 20), 0, 0),
							Waist = ang(0, r:NextNumber(-12, 12), 0),
						}
					end
					applyPose(rig, sp.spreadPose)
				end
			end
			if not flying and rig.held == 0 then
				settle(rig, dt)
			end
			if not flying and torsoSpeed(rig) < CALM_SPEED and rig.held == 0 and not rig.stayDown then
				rig.calmTime += dt
			else
				rig.calmTime = 0
			end
			local awake = (state ~= "Out" or os.clock() >= rig.koUntil) and not down
			-- (V9-P fix round 1: the settle assist calms a body sooner; a dummy still lies MIN_DOWN s, as long
			-- as before, so the fall can be enjoyed. A player's own body gets up as before.)
			local minDown = if (GameConfig :: any).PHYSICS_V9 and P and P.MIN_DOWN and rig.model:GetAttribute("IsDummy") == true then P.MIN_DOWN else MIN_RAGDOLL_TIME
			if rig.stateTime > minDown and rig.calmTime > CALM_TIME and awake and os.clock() >= ((rig :: any).restUntil or 0) then
				-- Both legs broken: no getting up, it crawls.
				if homeOf(rig) and brokenLegs(rig) >= 2 then
					enter(rig, "Crawling")
				else
					startRamp(rig, "GettingUp", GETUP_TIME)
				end
			end
		elseif state == "Recovering" then
			updateRamp(rig)
		elseif state == "GettingUp" then
			updateGetUp(rig)
		elseif state == "Frozen" then
			if rig.frozenWelds and rig.stateTime > FROZEN_TIME then
				thawLocal(rig)
			end
		end
	end
end

local function ensureLoop()
	if connection then
		return
	end
	connection = RunService.PostSimulation:Connect(update)
end

-- Hats, hair and tools on a player's avatar ride along on the limb they are welded to; they must not
-- collide with the body (a hat knocking against the chest makes the whole body jitter) or count as
-- body parts.
-- Worn or carried, not part of the body: accessories, tools, and anything marked Worn (the tool
-- shown in an avatar's hand: it must never start colliding or weighing when the body goes limp).
-- Any model it sits in, at any depth below the body, may say so (a real weapon model keeps its
-- pieces in a nested "Body" model: the mark on the held tool covers them too).
local function isWorn(part: BasePart): boolean
	if part:FindFirstAncestorOfClass("Accessory") or part:FindFirstAncestorOfClass("Tool") then
		return true
	end
	local node = part.Parent
	while node and node ~= game do
		if node:IsA("Model") then
			if node:GetAttribute("Worn") == true then
				return true
			end
			if node:FindFirstChildOfClass("Humanoid") then
				return false -- (the body itself: as far up as it looks)
			end
		end
		node = node.Parent
	end
	return false
end
ActiveRagdoll.isWornForTest = isWorn

-- Collisions and mass of a body that may go limp. Everything here replicates when the server does
-- it, so every machine agrees on collisions and mass. Returns the body's mass.
function ActiveRagdoll.prepareParts(model: Model): number
	local root = model:FindFirstChild("HumanoidRootPart")
	local mass = 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and isWorn(part) then
			part.CanCollide = false
			part.Massless = true
		elseif part:IsA("BasePart") then
			if part == root then
				part.Massless = true
				part.CanCollide = false
				-- Once the joints come loose the root is its own assembly, where Massless does not
				-- count; it follows the pelvis, so it must weigh next to nothing or it drags the body.
				part.CustomPhysicalProperties = PhysicalProperties.new(0.01, 0, 0, 1, 1)
			else
				part.CanCollide = true
				-- Grippy skin: a knocked-down body tumbles and stops instead of skating across the
				-- floor (plastic's 0.3 friction let a hit dummy slide 200 studs). Same density, so
				-- the mass does not change.
				local current = part.CurrentPhysicalProperties
				local density = current.Density
				-- (V9-P1: a dummy's mass spread like a real body's (Config.PHYSICS.MASS), the same total.)
				local want = if GameConfig.PHYSICS_V9 and model:GetAttribute("IsDummy") == true then (GameConfig.PHYSICS :: any).MASS[part.Name] else nil
				if want and part.Mass > 0 then
					density = math.clamp(density * want / part.Mass, 0.01, 100)
				end
				part.CustomPhysicalProperties = PhysicalProperties.new(density, BODY_FRICTION, 0.05, BODY_FRICTION_WEIGHT, 1)
				mass += part.Mass
			end
		end
	end
	return mass
end

-- Static setup of a dummy, done once by the server right after the model is parented to the world
-- (a player's client also does it for its own avatar, before going limp).
function ActiveRagdoll.prepare(model: Model): (boolean, string?)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	local pelvis = model:FindFirstChild("LowerTorso")
	if not humanoid or not (root and root:IsA("BasePart")) or not (pelvis and pelvis:IsA("BasePart")) then
		return false, "not an R15 rig"
	end
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.EvaluateStateMachine = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None

	local lowestFoot = math.huge
	for _, name in { "LeftFoot", "RightFoot" } do
		local foot = model:FindFirstChild(name)
		if foot and foot:IsA("BasePart") then
			lowestFoot = math.min(lowestFoot, foot.Position.Y - foot.Size.Y / 2)
		end
	end
	local mass = ActiveRagdoll.prepareParts(model)
	-- PHYSICS_DEEP 2a (Config.SELF_NOCOLLIDE, owner 27 Nov: "de bugger frem og tilbage"): the probe found a walking v6
	-- body's own parts pressing into each other all the time (a hand and forearm in the deeper chest 150 of 178
	-- samples, the upper arms in the chest, the shins and feet against each other); only Roblox's 19 rig pairs were
	-- filtered. A body never collides with itself now: one NoCollisionConstraint per pair of its own parts, once. It
	-- still collides with the world, other bodies and props.
	if (GameConfig :: any).SELF_NOCOLLIDE and model:GetAttribute("IsDummy") == true and not model:GetAttribute("SelfNoCollide") then
		model:SetAttribute("SelfNoCollide", true)
		local parts: { BasePart } = {}
		for _, d in model:GetChildren() do
			if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
				table.insert(parts, d)
			end
		end
		local have: { [string]: boolean } = {}
		for _, d in model:GetDescendants() do
			if d:IsA("NoCollisionConstraint") and d.Part0 and d.Part1 then
				have[d.Part0.Name .. "|" .. d.Part1.Name] = true
				have[d.Part1.Name .. "|" .. d.Part0.Name] = true
			end
		end
		for i = 1, #parts do
			for j = i + 1, #parts do
				local a0, a1 = parts[i], parts[j]
				if not have[a0.Name .. "|" .. a1.Name] then
					local n = Instance.new("NoCollisionConstraint")
					n.Name = "SelfNoCollide"
					n.Part0 = a0
					n.Part1 = a1
					n.Parent = a0
				end
			end
		end
	end
	-- (V9-P1: a dummy's neck and spine swing with more weight: Config.PHYSICS.JOINT_FRICTION, once.)
	local P = (GameConfig :: any).PHYSICS
	if (GameConfig :: any).PHYSICS_V9 and P and P.JOINT_FRICTION and model:GetAttribute("IsDummy") == true and not model:GetAttribute("JointsTuned") then
		model:SetAttribute("JointsTuned", true)
		for _, d in model:GetDescendants() do
			if d:IsA("BallSocketConstraint") and d.Parent then
				local k = P.JOINT_FRICTION[d.Parent.Name]
				if k then
					d.MaxFrictionTorque *= k
				end
			end
		end
	end
	-- (JOINT_RANGE, physics pass 1 Dec: the engine's R15 sockets hold a limp body like an action figure: the hips open only
	-- 40 degrees, the ankles 10, the waist turns 20 one way. A person's hips open about 60, ankles 25, the waist turns 35 each
	-- way: a fallen body's legs splay and its feet lie flat. Widened once; a loose or broken joint still goes past (loosen).)
	if GAME_JOINT_RANGE and model:GetAttribute("IsDummy") == true and not model:GetAttribute("RangeTuned") then
		model:SetAttribute("RangeTuned", true)
		for _, d in model:GetDescendants() do
			if d:IsA("BallSocketConstraint") then
				if d.Name == "LeftHipBallSocket" or d.Name == "RightHipBallSocket" then
					d.UpperAngle = math.max(d.UpperAngle, 60)
				elseif d.Name == "LeftAnkleBallSocket" or d.Name == "RightAnkleBallSocket" then
					d.UpperAngle = math.max(d.UpperAngle, 25)
					d.TwistLowerAngle = math.min(d.TwistLowerAngle, -15)
					d.TwistUpperAngle = math.max(d.TwistUpperAngle, 15)
				elseif d.Name == "WaistBallSocket" then
					d.TwistLowerAngle = math.min(d.TwistLowerAngle, -45)
					d.TwistUpperAngle = math.max(d.TwistUpperAngle, 35)
				end
			end
		end
	end
	model:SetAttribute("Mass", mass)
	-- (STAND_FROM_RIG, measured 29 Nov in a Play: every standing body's feet hung 1.02 studs over the ground (the owner's
	-- "they float"): StandOffset read 3.25 from where the feet happened to be at set-up, the rig's own leg is 2.25. Now the
	-- pelvis-to-sole height comes from the rig attachments (hip, knee, ankle, the foot's half height), the longer leg.)
	local standOffset = pelvis.Position.Y - lowestFoot
	if (GameConfig :: any).STAND_FROM_RIG then
		local best = 0
		for _, side in { "Left", "Right" } do
			local function y(part: string, joint: string): number?
				local p = model:FindFirstChild(part)
				local a = p and p:FindFirstChild(side .. joint .. "RigAttachment")
				return if a and a:IsA("Attachment") then a.Position.Y else nil
			end
			local foot = model:FindFirstChild(side .. "Foot")
			local h0, h1, k1, k2, a2, a3 = y("LowerTorso", "Hip"), y(side .. "UpperLeg", "Hip"), y(side .. "UpperLeg", "Knee"), y(side .. "LowerLeg", "Knee"), y(side .. "LowerLeg", "Ankle"), y(side .. "Foot", "Ankle")
			if h0 and h1 and k1 and k2 and a2 and a3 and foot and foot:IsA("BasePart") then
				best = math.max(best, -h0 + (h1 - k1) + (k2 - a2) + a3 + foot.Size.Y / 2)
			end
		end
		if best > 0.5 then
			standOffset = best
		end
	end
	model:SetAttribute("StandOffset", standOffset)
	model:SetAttribute("RagdollState", "Standing")
	return true, nil
end

-- Runtime setup on the machine that simulates the rig. Returns false with a reason if the rig
-- is not a usable AJU R15 rig.
function ActiveRagdoll.setup(model: Model): (boolean, string?)
	if rigs[model] then
		return true, nil
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	local pelvis = model:FindFirstChild("LowerTorso")
	local chest = model:FindFirstChild("UpperTorso")
	if not humanoid or not (root and root:IsA("BasePart")) or not (pelvis and pelvis:IsA("BasePart")) or not (chest and chest:IsA("BasePart")) then
		return false, "not an R15 rig"
	end

	local joints: { [string]: AnimationConstraint } = {}
	local parts: { BasePart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("AnimationConstraint") and Tone.groupOf(d.Name) then
			joints[d.Name] = d
		elseif d:IsA("BasePart") and d.Name ~= "Plaster" and d.Name ~= "Rocket" and d.Name ~= "Stump" and not isWorn(d) then
			table.insert(parts, d)
		end
	end
	local count = 0
	for _ in joints do
		count += 1
	end
	if count < 15 then
		return false, string.format("expected 15 AnimationConstraints, found %d", count)
	end

	if model:GetAttribute("Mass") == nil then
		local ok, err = ActiveRagdoll.prepare(model)
		if not ok then
			return false, err
		end
	end
	local mass = model:GetAttribute("Mass") :: number
	local standOffset = model:GetAttribute("StandOffset") :: number

	-- A Humanoid turns limb collisions off on the machine that takes over a character-like model,
	-- so the simulator enforces them itself (otherwise the legs sink through the floor).
	local connections: { RBXScriptConnection } = {}
	for _, part in parts do
		if part == root then
			part.Massless = true
			part.CanCollide = false
		else
			part.CanCollide = true
			table.insert(connections, part:GetPropertyChangedSignal("CanCollide"):Connect(function()
				local r = rigs[model]
				if not part.CanCollide and r then
					-- (PHYSICS_DEEP LEGS_GHOST: a walking or fleeing body's own ghost legs stay off; any other part, or in any
					-- other state, is put back on at once)
					local ghost = (GameConfig :: any).LEGS_GHOST and (r.state == "Walking" or r.state == "Fleeing")
						and table.find(GHOST_LEGS, part.Name) ~= nil
					if not ghost then
						part.CanCollide = true
					end
				end
			end))
		end
	end

	local created: { Instance } = {}
	-- Upright balance: the attachment's primary (X) axis points along the pelvis' up axis.
	local balanceAttachment = Instance.new("Attachment")
	balanceAttachment.Name = "BalanceAttachment"
	balanceAttachment.CFrame = CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, Vector3.zAxis)
	balanceAttachment.Parent = pelvis
	table.insert(created, balanceAttachment)

	local balance = Instance.new("AlignOrientation")
	balance.Name = "Balance"
	balance.Mode = Enum.OrientationAlignmentMode.OneAttachment
	balance.AlignType = Enum.AlignType.PrimaryAxisParallel
	balance.PrimaryAxis = Vector3.yAxis
	balance.Attachment0 = balanceAttachment
	balance.Responsiveness = 40
	balance.Parent = pelvis
	table.insert(created, balance)

	-- (UPRIGHT_WALK, owner 27 Nov late: only the pelvis was held upright, so when the drive pushed the hips forward the
	-- chest was left behind on the waist joint alone and the body leaned far back. The chest is now held to the SAME
	-- upright as the pelvis, with half its torque, whenever the balance is on; limp states turn both off.)
	if (GameConfig :: any).UPRIGHT_WALK then
		local chestAttachment = Instance.new("Attachment")
		chestAttachment.Name = "ChestBalanceAttachment"
		chestAttachment.CFrame = CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, Vector3.zAxis)
		chestAttachment.Parent = chest
		table.insert(created, chestAttachment)
		local chestBalance = Instance.new("AlignOrientation")
		chestBalance.Name = "ChestBalance"
		chestBalance.Mode = Enum.OrientationAlignmentMode.OneAttachment
		chestBalance.AlignType = Enum.AlignType.PrimaryAxisParallel
		chestBalance.PrimaryAxis = Vector3.yAxis
		chestBalance.Attachment0 = chestAttachment
		chestBalance.Responsiveness = 30
		chestBalance.Enabled = false
		chestBalance.Parent = chest
		table.insert(created, chestBalance)
		local function follow()
			-- (only while it WALKS (the drive on): a pose that bends at the waist on purpose, CPR, a bench, the newspaper,
			-- the boxing crouch, keeps its bend; walking is where the chest hung back)
			local drv = pelvis:FindFirstChild("Drive")
			local walking = drv ~= nil and drv:IsA("LinearVelocity") and drv.Enabled
			chestBalance.Enabled = balance.Enabled and balance.MaxTorque > 0 and walking
			chestBalance.MaxTorque = balance.MaxTorque * 0.5
			chestBalance.CFrame = balance.CFrame
		end
		balance.Changed:Connect(function(prop: string)
			if prop == "Enabled" or prop == "MaxTorque" or prop == "CFrame" then
				follow()
			end
		end)
		follow()
		task.defer(function()
			local drv = pelvis:FindFirstChild("Drive")
			if drv then
				drv:GetPropertyChangedSignal("Enabled"):Connect(follow)
			end
			follow()
		end)
	end

	local liftAttachment = Instance.new("Attachment")
	liftAttachment.Name = "LiftAttachment"
	liftAttachment.Parent = pelvis
	table.insert(created, liftAttachment)

	local lift = Instance.new("AlignPosition")
	lift.Name = "Lift"
	lift.Mode = Enum.PositionAlignmentMode.OneAttachment
	lift.Attachment0 = liftAttachment
	lift.Responsiveness = 20
	lift.MaxVelocity = 30
	lift.Enabled = false
	lift.Parent = pelvis
	table.insert(created, lift)

	-- Moves the body along the ground while it walks, flees or crawls (only sideways forces; the
	-- lift holds the height).
	local drive = Instance.new("LinearVelocity")
	drive.Name = "Drive"
	drive.Attachment0 = liftAttachment
	drive.RelativeTo = Enum.ActuatorRelativeTo.World
	drive.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	drive.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	drive.MaxAxesForce = Vector3.new(1, 0, 1) * mass * Config.NORMAL_GRAVITY * 2
	drive.VectorVelocity = Vector3.zero
	drive.Enabled = false
	drive.Parent = pelvis
	table.insert(created, drive)

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { model }
	rayParams.RespectCanCollide = true -- triggers and decorations are neither ground nor walls

	local broken: { [string]: boolean } = {}
	for _, d in model:GetDescendants() do
		-- A rig handed over mid-life keeps its broken limbs (the server marks them with plasters).
		if d.Name == "Plaster" and d.Parent and d.Parent:IsA("BasePart") then
			for name, joint in joints do
				local a1 = joint.Attachment1
				if a1 and a1.Parent == d.Parent then
					broken[name] = true
				end
			end
		end
	end

	local rig: Rig = {
		model = model,
		humanoid = humanoid,
		root = root,
		pelvis = pelvis,
		chest = chest,
		joints = joints,
		parts = parts,
		mass = mass,
		standOffset = standOffset,
		balance = balance,
		lift = lift,
		drive = drive,
		created = created,
		connections = connections,
		state = "Standing",
		stateTime = 0,
		calmTime = 0,
		ramp = {},
		rampBalanceFrom = 0,
		rampDuration = 1,
		hitSide = 1,
		hitRegion = "torso",
		hitLimbSide = 1,
		airborne = false,
		groundY = 0,
		sinkCheckAt = 0,
		faceDown = true,
		rayParams = rayParams,
		broken = broken,
		frozenWelds = nil,
		frozenLooks = nil,
		held = 0,
		limpProfile = "Ragdoll",
		speedCap = 0,
		speedCapUntil = 0,
		speedCapHard = false,
		stayDown = false,
		lastHitAt = -math.huge,
		koUntil = 0,
		lastImpulseAt = -math.huge,
		lastImpactAt = -math.huge,
		impactSpeeds = {},
		impactCheckedAt = -math.huge,
		pendingKO = false,
		pendingUntil = 0,
		fleeFrom = nil,
		fleeUntil = 0,
		fledAt = -math.huge,
		gunFledAt = -math.huge,
		gunLookAt = 0,
		gunWary = false,
		panicking = false,
		speed = 0,
		heading = Vector3.new(0, 0, -1),
		stuckTime = 0,
		bestDistance = math.huge,
		steer = 0,
		steerUntil = 0,
		arriveTime = 0,
	}
	rigs[model] = rig
	-- (D12 BONES_V2: the server's bone model asks this screen to break a limb for real: BreakReq = "PartName@n")
	model:GetAttributeChangedSignal("BreakReq"):Connect(function()
		local v = model:GetAttribute("BreakReq")
		local r = rigs[model]
		local name = if type(v) == "string" then string.match(v, "^(%w+)@") else nil
		local part = name and model:FindFirstChild(name)
		if r and part and part:IsA("BasePart") then
			breakLimb(r, part)
		end
	end)
	if model:GetAttribute("Frozen") == true then
		rig.state = "Frozen"
		rig.balance.Enabled = false
		reportTransition(rig)
	else
		-- A rig handed over while lying down gets up from there (out cold stays out a little longer).
		if model:GetAttribute("RagdollState") == "Out" then
			rig.koUntil = os.clock() + KO_MIN
			enter(rig, "Out")
		else
			enter(rig, if tiltDegrees(rig) > 45 then "Ragdoll" else "Standing")
		end
	end
	ensureLoop()
	return true, nil
end

-- Stops simulating a rig here (ownership moved away). Leaves the model intact.
function ActiveRagdoll.teardown(model: Model)
	local rig = rigs[model]
	if not rig then
		return
	end
	rigs[model] = nil
	for _, instance in rig.created do
		instance:Destroy()
	end
	for _, c in rig.connections do
		c:Disconnect()
	end
end

function ActiveRagdoll.isSimulating(model: Model): boolean
	return rigs[model] ~= nil
end

function ActiveRagdoll.getState(model: Model): State?
	local rig = rigs[model]
	return if rig then rig.state else nil
end

-- Tests: how a limp rig hangs ("Ragdoll" | "Airborne" | "Held"; nil: not simulated here).
function ActiveRagdoll.limpProfileOf(model: Model): string?
	local rig = rigs[model]
	return if rig then rig.limpProfile else nil
end

function ActiveRagdoll.getMass(model: Model): number?
	local rig = rigs[model]
	if rig then
		return rig.mass
	end
	return model:GetAttribute("Mass") :: number?
end

-- Applies a hit. impulse is in mass-studs/s; the state is chosen from the speed it would give the
-- whole body. Returns the new state, or "Shatter" when a frozen dummy breaks (caller removes it).
-- maxBodySpeed: for physical hits (props, machines), the most the whole body may end up moving
-- sideways, collision included.
-- gun (round 3, M2): the round's wound power when a gun fired it (Toys: wound). A round does not
-- throw a body about, and where it lands decides what the body does, not how hard it pushed: an arm
-- or a hand flinches; one leg buckles at the knee (the other leg shot too within SHOT_MEMORY takes
-- it down); the body (the stomach, the chest, the back) and the head take it down, a nail (under
-- GUN_FELLS) only when SHOTS_TO_FELL of them hit the body in a row. A round in a limb moves only that
-- limb a little (LIMB_PUSH of the shove).
local SHOT_MEMORY = 8 -- s a leg or body shot is remembered
local GUN_FELLS = 0.9 -- wound power from which one round to the body takes it down
local SHOTS_TO_FELL = 3 -- weaker rounds (nails) to the body that take it down
local LIMB_PUSH = 0.3 -- share of a round's shove on an arm or a leg that it still falls from
-- side: +1 the right limb, -1 the left (a leg: both legs shot within SHOT_MEMORY take it down; the
-- same leg twice only buckles it again).
local LIMB_SHOTS_TO_FELL = 3 -- rounds to the arms and legs within SHOT_MEMORY that take it down (round 5)
function ActiveRagdoll.gunReaction(rig: any, region: string, gun: number, now: number, side: number?): string
	-- V9-0ac (GameConfig.SHOT_FLINCH): a round never knocks a living body down. An arm or the head
	-- flinches, a leg buckles (it limps on), the body staggers back from a strong round and flinches
	-- from a light one. It drops when the damage kills it (VitalsService), never from the push.
	if (GameConfig :: any).SHOT_FLINCH then
		if region == "leg" then
			local shot = rig.legShotAt or {}
			rig.legShotAt = shot
			shot[if side == 1 then "Right" else "Left"] = now
			rig.limpUntil = now + LEG_LIMP_TIME -- (it limps on a while)
		end
		-- (Fix round 1: never a Stumble either; that state's weak legs and low balance tipped a body
		-- under a fast Popper or an AK burst before the damage dropped it.)
		return "Flinch"
	end
	-- Round 5, phase 00: rounds add up. A third one in the arms or legs within SHOT_MEMORY takes it
	-- down too (a phone player's taps land on limbs as often as not; they kept shooting and nothing fell).
	if region == "arm" or region == "leg" then
		rig.limbShots = (if now - (rig.limbShotAt or -math.huge) < SHOT_MEMORY then rig.limbShots or 0 else 0) + 1
		rig.limbShotAt = now
		if rig.limbShots >= LIMB_SHOTS_TO_FELL then
			rig.limbShots = 0
			return "Ragdoll"
		end
	end
	if region == "arm" then
		return "Flinch"
	elseif region == "leg" then
		local shot = rig.legShotAt or {}
		rig.legShotAt = shot
		shot[if side == 1 then "Right" else "Left"] = now
		local otherSide = if side == 1 then "Left" else "Right"
		local other = shot[otherSide]
		if other and now - other < SHOT_MEMORY then
			return "Ragdoll"
		end
		-- (Also the server's note on the body: the other leg may have been hit while another machine
		-- simulated it.)
		local model = rig.model
		local noted = if typeof(model) == "Instance" then model:GetAttribute("LegShot" .. otherSide) else nil
		return if type(noted) == "number" and Workspace:GetServerTimeNow() - noted < SHOT_MEMORY then "Ragdoll" else "Flinch"
	end
	if gun >= GUN_FELLS then
		return "Ragdoll"
	end
	rig.bodyShots = (if now - (rig.bodyShotAt or -math.huge) < SHOT_MEMORY then rig.bodyShots or 0 else 0) + 1
	rig.bodyShotAt = now
	return if rig.bodyShots >= SHOTS_TO_FELL then "Ragdoll" else "Stumble"
end

-- The names of the parts of limbs torn off this body (VitalsService's "Severed"), or nil.
local function severedParts(model: Model): { [string]: boolean }?
	local raw = model:GetAttribute("Severed")
	if type(raw) ~= "string" or raw == "" then
		return nil
	end
	local out = {}
	for limb in string.gmatch(raw, "[^,]+") do
		local spec = Anatomy.cutOf(limb)
		if spec then
			for _, name in spec.parts do
				out[name] = true
			end
		end
	end
	return out
end

-- V9-NOW: the turn or step a round gives a body still on its feet (see ActiveRagdoll.hit).
ActiveRagdoll.SHOT_ARM_TURN = 5 -- rad/s of yaw an arm round gives the trunk (the struck shoulder goes back)
ActiveRagdoll.SHOT_TORSO_PUSH = 2.5 -- studs/s a trunk round pushes the body back
ActiveRagdoll.SHOT_HEAD_PUSH = 2.5 -- studs/s a head round pushes the head and chest back
local function shotReaction(rig: any, impulse: Vector3, deltaV: number?)
	-- (RAGDOLL_FEEL "weight is felt", owner 26 Nov 2026: a light pistol rocks the body, a sniper spins it: the turn and
	-- the push grow with the round's force, 0.6x to 3x of the old fixed amounts. Config.SHOT_WEIGHT false = fixed.)
	local k = if (GameConfig :: any).SHOT_WEIGHT ~= false and deltaV then math.clamp(deltaV / 6, 0.6, 3) else 1
	local flat = Vector3.new(impulse.X, 0, impulse.Z)
	local dir = if flat.Magnitude > 1e-3 then flat.Unit else -rig.chest.CFrame.LookVector
	-- (F2: a small random extra, a turn of the trunk, so no two hits look the same; a hit in the back sends it a step
	-- forward.)
	if (GameConfig :: any).HIT_REACT_V2 then
		local twist = (math.random() - 0.5) * 2.4 * k
		for _, p in { rig.pelvis, rig.chest } do
			if p and not p.Anchored then
				p.AssemblyAngularVelocity += Vector3.new(0, twist, 0)
			end
		end
		if rig.hitSpot == "back" then
			for _, p in rig.parts do
				if not p.Anchored then
					p:ApplyImpulse(dir * 2 * k * p.Mass)
				end
			end
		end
	end
	local region = rig.hitRegion
	if region == "arm" then
		-- (Every part is its own assembly (BallSocketConstraints): the trunk turns, the limbs follow on the joints.)
		local w = Vector3.new(0, -rig.hitLimbSide * ActiveRagdoll.SHOT_ARM_TURN * k, 0)
		for _, p in { rig.pelvis, rig.chest } do
			if p and not p.Anchored then
				p.AssemblyAngularVelocity += w * 0.4
			end
		end
	elseif region == "torso" then
		for _, p in rig.parts do
			if not p.Anchored then
				p:ApplyImpulse(dir * ActiveRagdoll.SHOT_TORSO_PUSH * k * p.Mass)
			end
		end
	elseif region == "head" then
		local head = rig.model:FindFirstChild("Head")
		for _, p in { rig.chest, head } do
			if p and p:IsA("BasePart") and not p.Anchored then
				p:ApplyImpulse(dir * ActiveRagdoll.SHOT_HEAD_PUSH * k * p.Mass)
			end
		end
	end
end

function ActiveRagdoll.hit(model: Model, part: BasePart, impulse: Vector3, position: Vector3, maxBodySpeed: number?, gun: number?): string?
	local rig = rigs[model]
	if not rig or not part:IsDescendantOf(model) then
		return nil
	end
	local deltaV = impulse.Magnitude / rig.mass
	-- Hits stack while the cap holds (a second hit may send the body further). A body that was
	-- already sliding keeps a little of that speed; not all of it, because by the time a (deferred)
	-- contact hit is applied the collision itself may already have shoved the body.
	local was = rig.pelvis.AssemblyLinearVelocity
	local cap = math.min(Vector3.new(was.X, 0, was.Z).Magnitude, HIT_SPEED_CARRY) + deltaV * HIT_SPEED_SLACK + HIT_SPEED_EXTRA
	local hard = maxBodySpeed ~= nil
	if maxBodySpeed then
		cap = maxBodySpeed
	end
	local now = os.clock()
	local open = now < rig.speedCapUntil
	rig.speedCap = if open then math.max(rig.speedCap, cap) else cap
	rig.speedCapHard = if open then rig.speedCapHard and hard else hard
	rig.speedCapUntil = now + HIT_SPEED_HOLD
	local current = rig.state
	if current == "Frozen" then
		if deltaV >= FLINCH_MAX * 0.5 then
			emit("Shatter", rig, rig.chest.Position, deltaV)
			return "Shatter"
		end
		part:ApplyImpulseAtPosition(impulse, position)
		return "Frozen"
	end
	-- Hit from the dummy's right pushes towards its left.
	rig.hitSide = if impulse:Dot(rig.chest.CFrame.RightVector) < 0 then 1 else -1
	rig.hitRegion = Poses.regionOf(part.Name)
	rig.hitLimbSide = if string.sub(part.Name, 1, 5) == "Right" then 1 else -1
	-- (F2: the exact spot, a fresh variant (never the same twice in a row) and the force, for Poses.hitReact.)
	if (GameConfig :: any).HIT_REACT_V2 then
		local look = rig.chest.CFrame.LookVector
		local flatI = Vector3.new(impulse.X, 0, impulse.Z)
		local u = if flatI.Magnitude > 1e-3 then flatI.Unit else -look
		local front = u:Dot(look) < 0
		local sideways = math.abs(u:Dot(rig.chest.CFrame.RightVector)) > 0.8
		rig.hitSpot = Poses.spotOf(part.Name, front, sideways)
		local pick = math.random(1, 3)
		if pick == rig.hitVariant then
			pick = pick % 3 + 1
		end
		rig.hitVariant = pick
		rig.hitStrength = math.clamp(deltaV / 6, 0.6, 3)
	end

	if deltaV >= FLINCH_MAX * 0.5 then
		rig.lastHitAt = now -- it remembers who hurts it (and runs from people for a while)
	end
	rig.lastImpulseAt = now
	if current ~= "Ragdoll" and current ~= "Out" and ActiveRagdoll.seated(rig) then
		if (gun and gun > 0) or deltaV < STUMBLE_MAX then
			-- (On a bench: the struck part jerks, it stays where it sits.)
			local jerk = impulse * 0.3
			local most = part.AssemblyMass * GUN_LOCAL_MAX * 0.5
			part:ApplyImpulseAtPosition(if jerk.Magnitude > most then jerk.Unit * most else jerk, position)
			return "Flinch"
		end
		local off: any = rig
		off.seatLost = model:GetAttribute("Seat") -- (blown or knocked off it)
	end
	-- V8-0.2 (the first hit lands): a newcomer's first few hits with any tool knock it flat with a
	-- big, readable flop: thrown back at FIRST_HIT_PUSH studs/s at the least, a little up. (The
	-- playtest needed 7 shots for the first knock-down; time played follows takedowns.) The client
	-- sets firstHitsLeft for a newcomer; it is 0 everywhere else.
	local firstHit = ActiveRagdoll.ownHit and ActiveRagdoll.firstHitsLeft > 0 and rig.held == 0
		and (current == "Standing" or current == "Walking" or current == "Fleeing" or current == "Flinch" or current == "Stumble" or current == "Recovering")
	if firstHit then
		ActiveRagdoll.firstHitsLeft -= 1
		local flat = Vector3.new(impulse.X, 0, impulse.Z)
		local dir = if flat.Magnitude > 1e-3 then flat.Unit else -rig.chest.CFrame.LookVector
		local speed = math.max(deltaV, ActiveRagdoll.FIRST_HIT_PUSH)
		impulse = (dir + Vector3.new(0, 0.3, 0)).Unit * speed * rig.mass
		deltaV = speed
		rig.speedCap = math.max(rig.speedCap, speed + HIT_SPEED_EXTRA) -- (the round's own small cap would hold it back)
		enter(rig, "Ragdoll")
		emit("FirstHit", rig, position, speed)
	elseif current == "Out" then
		enter(rig, "Out") -- still out cold, just moved
	elseif gun and gun > 0 and (GameConfig :: any).SHOT_FLINCH and (current == "GettingUp" or current == "Crawling" or current == "Stumble" or current == "Walking" or current == "Fleeing") and rig.held == 0 then
		-- (V9-0ac fix round 1: a round on a body getting up or crawling does not floor it again; the
		-- struck part jerks, it carries on. Fix round 3: nor one stumbling (its weak legs tipped it over),
		-- nor one walking or running away (it stopped dead): it keeps going, a leg round still limps it.)
		ActiveRagdoll.gunReaction(rig, rig.hitRegion, gun, now, rig.hitLimbSide)
		impulse *= LIMB_PUSH
	elseif gun and gun > 0 and current ~= "Ragdoll" and current ~= "GettingUp" and current ~= "Crawling" and rig.held == 0 then
		local reaction = ActiveRagdoll.gunReaction(rig, rig.hitRegion, gun, now, rig.hitLimbSide)
		if reaction ~= "Ragdoll" and (rig.hitRegion == "arm" or rig.hitRegion == "leg") then
			impulse *= LIMB_PUSH -- (it stays up: the limb jerks, the body hardly moves)
		end
		-- (A stagger on a stagger is still a stagger; a flinch never undoes one.)
		enter(rig, (if reaction == "Flinch" and current == "Stumble" then "Stumble" else reaction) :: any)
	elseif deltaV >= STUMBLE_MAX or current == "Ragdoll" or current == "GettingUp" or current == "Crawling" or rig.held > 0 then
		enter(rig, "Ragdoll")
	elseif deltaV >= FLINCH_MAX or current == "Stumble" then
		enter(rig, "Stumble")
	else
		enter(rig, "Flinch")
	end
	-- Part of the hit moves the whole body (so big hits really launch it), the rest lands on the
	-- part that was struck (so it reacts where it was hit). Small hits are mostly local and softened.
	local bodyShare = BODY_SHARE[if rig.state == "Out" then "Ragdoll" else rig.state] or 0.5
	local bodyVelocity = impulse * bodyShare / rig.mass
	-- A body on the floor cannot be pushed into it: the floor takes the downward part of a hit
	-- (anvils, stomps). Pushing it in anyway makes the solver fire the body into the air.
	local grounded = not isAirborne(rig)
	if grounded and bodyVelocity.Y < -GROUND_PUSH_MAX then
		bodyVelocity = Vector3.new(bodyVelocity.X, -GROUND_PUSH_MAX, bodyVelocity.Z)
	end
	-- Sent flying (by what the body really gets): no damage now; the impact that ends the flight
	-- decides (checkImpact).
	local launched = bodyVelocity.Magnitude >= LAUNCH_SPEED
	-- A hard knock to the head (or a huge hit anywhere) leaves it out cold for a few seconds.
	local knocked = not gun and ((rig.hitRegion == "head" and deltaV >= KO_HEAD_SPEED) or deltaV >= KO_SPEED) -- (a round: the wound decides, VitalsService)
	if rig.state == "Ragdoll" and rig.held == 0 and homeOf(rig) and knocked then
		if launched then
			rig.pendingKO = true -- out cold when it lands
			rig.pendingUntil = now + PENDING_TIME
		else
			rig.koUntil = now + KO_MIN + math.random() * (KO_MAX - KO_MIN)
			enter(rig, "Out")
		end
	end
	-- (A limb torn off lies on the floor apart from the body: the body's shove is not its.)
	local off = severedParts(rig.model)
	for _, p in rig.parts do
		if p ~= rig.root and not (off and off[p.Name]) then
			p:ApplyImpulse(bodyVelocity * p.Mass)
		end
	end
	-- V9-NOW (owner, 21 Nov 2026: "the reaction depends on where you hit"): on a body still up, a round reads by
	-- its part: an arm turns the trunk to that side (that shoulder goes back), the trunk is pushed back a step,
	-- the head snaps back (Poses.flinch), a leg limps it (gunReaction). Small: a round never floors it.
	if gun and gun > 0 and (GameConfig :: any).SHOT_FLINCH and rig.held == 0 and rig.state ~= "Ragdoll" and rig.state ~= "Out" then
		shotReaction(rig, impulse, deltaV)
	end
	local localScale = if rig.state == "Flinch" then 0.35 else 1
	local localImpulse = impulse * (1 - bodyShare) * localScale
	if gun and gun > 0 and (GameConfig :: any).SHOT_FLINCH then
		-- (Fix round 1: a light part is never flicked: the round's own jerk is capped by its real mass.)
		local cap = part.AssemblyMass * GUN_LOCAL_MAX
		if localImpulse.Magnitude > cap then
			localImpulse = localImpulse.Unit * cap
		end
		-- (SHOT_VARIETY, owner 29 Nov "every shot must react differently in the physics": a round on a standing body gave the
		-- struck part a fixed 35 % jerk, capped, and a limb was damped again, so the shots looked alike. Now each round: a
		-- random share (35-90 %), up to 25 degrees off its line, an arm or a hand 40 % more, and a random spin on the struck
		-- part that grows with the round. The limb speed guard (FLINCH_REL_MAX) still holds it to the body.)
		if (GameConfig :: any).SHOT_VARIETY and localImpulse.Magnitude > 1e-3 then
			local share = if rig.state == "Flinch" then (0.35 + 0.55 * math.random()) / 0.35 else 0.85 + 0.3 * math.random()
			local armish = string.find(part.Name, "Arm") ~= nil or string.find(part.Name, "Hand") ~= nil
			if armish then
				share *= 1.4
			end
			local axis = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
			axis = if axis.Magnitude > 1e-3 then axis.Unit else Vector3.yAxis
			local turned = CFrame.fromAxisAngle(axis, math.rad(math.random() * 25)):VectorToWorldSpace(localImpulse)
			localImpulse = turned * share
			local most = cap * (if armish then 1.6 else 1.3)
			if localImpulse.Magnitude > most then
				localImpulse = localImpulse.Unit * most
			end
			local k = math.clamp(deltaV / 6, 0.6, 3)
			local spinAxis = localImpulse.Unit:Cross(axis)
			if spinAxis.Magnitude > 1e-3 and not part.Anchored and not (string.find(part.Name, "Leg") or string.find(part.Name, "Foot")) then -- (FLINCH_HOLD: no spin on the legs that carry it)
				part.AssemblyAngularVelocity += spinAxis.Unit * (2 + 6 * math.random()) * k
			end
		end
		-- (Remembered: a death from this round falls away from it.)
		local flat = Vector3.new(impulse.X, 0, impulse.Z)
		if flat.Magnitude > 1e-3 then
			rig.lastShotDir = flat.Unit
			rig.lastShotAt = now
		end
	end
	local partMass = math.max(part.AssemblyMass, 0.5)
	local breaks = not gun and localImpulse.Magnitude / partMass >= BREAK_LOCAL_SPEED -- (a round goes through: no break)
	if grounded and localImpulse.Y / partMass < -GROUND_PUSH_MAX * 2 then
		localImpulse = Vector3.new(localImpulse.X, -GROUND_PUSH_MAX * 2 * partMass, localImpulse.Z)
	end
	part:ApplyImpulseAtPosition(localImpulse, position)
	if breaks and not launched then
		breakLimb(rig, part) -- a hard blow that does not send it flying (a hammer on a body lying down)
	elseif breaks and BREAKABLE[part.Name] then
		rig.pendingLimb = part -- breaks when it lands
		rig.pendingUntil = now + PENDING_TIME
	end
	clampVelocities(rig)
	return rig.state
end

-- Adds velocity to the whole body without choosing a new state (wind, conveyor, magnet).
-- A standing dummy treats a strong push as a hit to the chest.
-- maxSpeed (optional, V8-1.1): how fast this push may leave the body (above MAX_LINEAR_SPEED only for
-- the player's own body thrown by the human cannon's long arc).
function ActiveRagdoll.push(model: Model, deltaVelocity: Vector3, maxSpeed: number?)
	local rig = rigs[model]
	if not rig or rig.state == "Frozen" then
		return
	end
	rig.pushedAt = os.clock() -- (V9-P fix round 1: the settle assist leaves a pushed body alone)
	if deltaVelocity.Magnitude >= PUSH_IMPULSE_MIN then
		rig.lastImpulseAt = os.clock() -- a real shove changes speeds too: not an impact
	end
	if rig.state == "Standing" or rig.state == "Recovering" or rig.state == "Walking" or rig.state == "Fleeing" then
		if deltaVelocity.Magnitude >= FLINCH_MAX then
			ActiveRagdoll.hit(model, rig.chest, deltaVelocity * rig.mass, rig.chest.Position)
		end
		return
	end
	for _, p in rig.parts do
		-- (V8-1.1: a launch past MAX_LINEAR_SPEED, the cannon's long arc, moves the root too: left out,
		-- the joints ate about 15% of it and the arc fell short.)
		if p ~= rig.root or maxSpeed ~= nil then
			p:ApplyImpulse(deltaVelocity * p.Mass)
		end
	end
	clampVelocities(rig, maxSpeed)
end

-- Grabbing: the grabbed body goes limp and will not get up while held.
function ActiveRagdoll.setHeld(model: Model, held: boolean)
	local rig = rigs[model]
	if not rig or rig.state == "Frozen" then
		return
	end
	local wasHeld = rig.held > 0
	rig.held = math.max(0, rig.held + (if held then 1 else -1))
	if held and rig.state ~= "Ragdoll" and rig.state ~= "Out" then
		enter(rig, "Ragdoll") -- reports, including the held flag (out cold stays out cold)
	elseif wasHeld ~= (rig.held > 0) then
		reportTransition(rig) -- same state, but everyone should see it is (no longer) held
	end
	rig.calmTime = 0
end

-- A body that should stay limp until told otherwise (a player who ragdolled on purpose). Clearing it
-- lets the body get up as soon as it is lying still.
function ActiveRagdoll.setStayDown(model: Model, stay: boolean)
	local rig = rigs[model]
	if rig then
		rig.stayDown = stay
		rig.calmTime = 0
	end
end

-- Gets up now if lying on the ground (in the air it waits until it lands and is still).
function ActiveRagdoll.getUp(model: Model)
	local rig = rigs[model]
	if not rig or rig.state ~= "Ragdoll" then
		return
	end
	rig.stayDown = false
	if not isAirborne(rig) and rig.held == 0 then
		startRamp(rig, "GettingUp", GETUP_TIME)
	end
end

-- Freeze ray on a dummy this machine simulates and owns visually (server).
function ActiveRagdoll.freeze(model: Model)
	local rig = rigs[model]
	if rig then
		freezeLocal(rig)
	end
end

-- The server froze or thawed an owned dummy; the simulator only switches state.
function ActiveRagdoll.setExternalFrozen(model: Model, frozen: boolean)
	local rig = rigs[model]
	if not rig then
		return
	end
	if frozen and rig.state ~= "Frozen" then
		stopMoving(rig)
		rig.lift.Enabled = false
		rig.state = "Frozen"
		rig.stateTime = 0
		rig.balance.Enabled = false
		rig.lift.Enabled = false
		rig.held = 0
		reportTransition(rig)
	elseif not frozen and rig.state == "Frozen" then
		enter(rig, "Ragdoll")
	end
end

-- Mends broken limbs (plasters are removed by the server).
function ActiveRagdoll.heal(model: Model)
	local rig = rigs[model]
	if not rig then
		return
	end
	rig.broken = {}
	;(rig :: any).chainBroken = nil -- (LIMP_ARM: the whole arm mends with it)
	model:SetAttribute("Broken", 0)
	loosen(model, nil, false)
	if RunService:IsServer() then
		for _, d in model:GetDescendants() do
			if d.Name == "Plaster" then
				d:Destroy()
			end
		end
	end
	local state = rig.state
	if state == "Standing" or state == "Walking" or state == "Fleeing" then
		enter(rig, "Standing")
	elseif state == "Ragdoll" or state == "Crawling" then
		enter(rig, "Ragdoll") -- lying (or crawling on mended legs): gets up from there
	else
		-- Out cold, getting up, recovering, flinching or frozen: it carries on with that; only the
		-- limbs are whole again (out cold keeps its limp tone; the ramps set every joint themselves;
		-- the ice is the server's to thaw).
		if state == "Out" then
			applyProfile(rig, "Ragdoll")
		end
		reportTransition(rig)
	end
end

-- Puts a rig back to a clean standing state where it is (after a teleport home).
function ActiveRagdoll.reset(model: Model)
	local rig = rigs[model]
	if not rig then
		return
	end
	if rig.frozenWelds then
		thawLocal(rig)
	end
	rig.broken = {}
	;(rig :: any).chainBroken = nil -- (LIMP_ARM: the whole arm mends with it)
	loosen(model, nil, false)
	rig.held = 0
	-- A fresh start: no memory of being hurt, not out cold, not running from anyone.
	rig.lastHitAt = -math.huge
	rig.koUntil = 0
	rig.pendingLimb = nil
	rig.pendingKO = false
	rig.pendingUntil = 0
	rig.fleeUntil = 0
	rig.fleeFrom = nil
	rig.fledAt = -math.huge
	rig.gunFledAt = -math.huge
	rig.panicking = false
	model:SetAttribute("Broken", 0)
	if RunService:IsServer() then
		model:SetAttribute("BrokenJoints", "")
		for _, d in model:GetDescendants() do
			if d.Name == "Plaster" then
				d:Destroy()
			end
		end
	end
	for _, part in rig.parts do
		part.AssemblyLinearVelocity = Vector3.zero
		part.AssemblyAngularVelocity = Vector3.zero
	end
	-- (Round 4, M10: a body out cold or dead is never stood up, not even for a frame.)
	enter(rig, if vitalDown(rig) then "Ragdoll" else "Standing")
end

function ActiveRagdoll.isBroken(model: Model, jointName: string): boolean
	local rig = rigs[model]
	return rig ~= nil and rig.broken[jointName] == true
end

-- Forces a state (debug and tests).
function ActiveRagdoll.setState(model: Model, state: State)
	local rig = rigs[model]
	if not rig then
		return
	end
	if state == "GettingUp" or state == "Recovering" then
		startRamp(rig, state, if state == "GettingUp" then GETUP_TIME else 0.3)
	elseif state == "Frozen" then
		freezeLocal(rig)
	else
		enter(rig, state)
	end
end

-- V9-P fix round 2: a body whose weight changed after its rig was set up (GOD MODE's kinds: DummySpawn
-- writes Mass and StandOffset after spawning) gets the forces that hold it up sized again.
function ActiveRagdoll.refreshMass(model: Model)
	local rig = rigs[model]
	if not rig then
		return
	end
	local mass = model:GetAttribute("Mass")
	local offset = model:GetAttribute("StandOffset")
	if type(mass) == "number" and mass > 0 then
		rig.mass = mass
	end
	if type(offset) == "number" and offset > 0 then
		rig.standOffset = offset
	end
	rig.drive.MaxAxesForce = Vector3.new(1, 0, 1) * rig.mass * Config.NORMAL_GRAVITY * 2 -- (fix round 3: the walk too)
	enter(rig, rig.state) -- (the state's forces again, at the new weight)
end

return ActiveRagdoll
