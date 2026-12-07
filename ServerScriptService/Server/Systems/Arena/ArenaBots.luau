--!strict
-- RAGDOLL FIGHTS' bot crew (ARENA_SPEC 5.2): RICO 1, JUNE 2, BIG MO 4, PATCH 6, DEX 9, THE DOC 15 (holds the belt
-- when no player does). R15 rigs from a HumanoidDescription (our colours, a cap), Roblox's own walk/idle animations,
-- server-owned. A 0.1 s brain: Idle (wander, fists down), Engage (a squared-up player within 25 studs), Approach,
-- Circle (5-7 studs), Attack (the level's combos), Defend (block a wind-up, by level), Dodge (a backstep on a kick),
-- Retreat (under 25 HP for 2 s). Aggro: only squared-up players; never 2 bots on one player; a ROOKIE only by L1-2;
-- a bot that is hit always answers. FILL: a squared-up player with fewer than 3 fighters within 60 studs for 8 s
-- gets a bot. FIGHT ME: RICO walks to a player who just left the lesson.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaCombat = require(script.Parent:WaitForChild("ArenaCombat"))

local ArenaBots = {}

type Fighter = ArenaCombat.Fighter

local folder: Folder
local rng = Random.new()
local spawns: { CFrame } = {}
local lonelySince: { [Fighter]: number } = {}

local function now(): number
	return os.clock()
end

-- (2 Dec, owner: "ragdolls must not walk into things") the long walks (patrol, FIGHT ME) follow a
-- PathfindingService path round buildings, fences, cars and props; close-range fighting still steps straight.
local PathfindingService = game:GetService("PathfindingService")
local AGENT = { AgentRadius = 2, AgentHeight = 5.5, AgentCanJump = true, WaypointSpacing = 5 }
-- (3 Dec, owner: "the NPCs walk into the fence all the time and jump") a ROAM walk never plans a jump (a fence is a
-- wall, not a hurdle) and keeps a wider berth, so it goes round by the gate like a player
local ROAM_AGENT = { AgentRadius = 3, AgentHeight = 5.5, AgentCanJump = false, WaypointSpacing = 4, Costs = { NavWall = math.huge } }
AGENT.Costs = { NavWall = math.huge }
-- NAV WALLS (3 Dec, measured: a fence panel is 0.27 studs thin, so the path planner (4-stud grid) walked straight
-- through it and the bot then ran into the real fence and jumped). Each fence part gets an invisible, non-colliding
-- twin NAV_WALL studs thick labelled "NavWall", which every bot path treats as a wall.
local function navWalls()
	local world = workspace:FindFirstChild("ArenaWorld")
	if not world then
		return
	end
	local out = Instance.new("Folder")
	out.Name = "ArenaNavWalls"
	for _, d in world:GetDescendants() do
		if d:IsA("BasePart") and d.CanCollide and (string.find(string.lower(d.Name), "fence") or (d.Parent and string.find(string.lower(d.Parent.Name), "fence"))) then
			local s = d.Size
			local thick = (T :: any).NAV_WALL or 3
			local w = Instance.new("Part")
			w.Name = "NavWall"
			w.Anchored = true
			w.CanCollide = false
			w.CanQuery = true -- (measured 3 Dec: the planner ignores a modifier part that cannot be queried; it stands
			-- where the fence already blocks every ray anyway)
			w.CanTouch = false
			w.Transparency = 1
			w.CFrame = d.CFrame
			w.Size = Vector3.new(math.max(s.X, thick), math.max(s.Y, 6), math.max(s.Z, thick))
			local m = Instance.new("PathfindingModifier")
			m.Label = "NavWall"
			m.Parent = w
			w.Parent = out
		end
	end
	out.Parent = workspace
end

local function pathTo(f: any, goal: Vector3, noStraight: boolean?)
	local b = f.bot :: any
	local token = (b.pathToken or 0) + 1
	b.pathToken = token
	b.pathAt = now()
	b.pathGoal = goal
	task.spawn(function()
		local path = PathfindingService:CreatePath(if noStraight then ROAM_AGENT else AGENT)
		local ok = pcall(function()
			path:ComputeAsync(f.root.Position, goal)
		end)
		if b.pathToken ~= token or not f.root.Parent then
			return
		end
		if ok and path.Status == Enum.PathStatus.Success then
			b.path = { points = path:GetWaypoints(), i = 2, roam = noStraight == true }
		elseif noStraight then
			b.path = nil
			b.nextWander = now() + 1 -- (ROAM: no way there; another place in a second, never straight into a wall)
		else
			b.path = nil
			f.humanoid:MoveTo(goal) -- (no path found: the old straight walk)
		end
	end)
end

-- ROAM (3 Dec, owner: "more advanced routes, so it is not the same ones going the same place; they all walk round
-- and roam like real players without walking into things"). Every street bot walks the WHOLE city: the next place
-- is any spot on any bot's street (every T.BOTS patrol point except the DOC's court, never in THE BOXING RING),
-- BOT_ROAM_MIN..BOT_ROAM_MAX studs away, not where another bot is already heading, a little off the exact spot; a
-- PathfindingService path takes it round buildings, cars and props (no path = another place, no straight walk).
-- Each bot has its own pace, and at a stop it sometimes stands a while, as a player looking around does. A bot
-- that stops moving on its path picks another place; a roam path never jumps (ROAM_AGENT). false = each bot keeps its own street (patrol).
local roamPts: { Vector3 }? = nil
local function roamPoints(): { Vector3 }
	if roamPts then
		return roamPts
	end
	local pts: { Vector3 } = {}
	local ring = if (T :: any).RING_ON then (T :: any).RING_AT :: Vector3? else nil
	local clear = (T :: any).BOT_KEEP_CLEAR :: { { number } }?
	for _, d in T.BOTS do
		if d.patrol and not d.zone then
			for _, xz in d.patrol do
				local v = Vector3.new(xz[1], 0, xz[2])
				local dup = ring ~= nil and (Vector3.new(ring.X, 0, ring.Z) - v).Magnitude < ((T :: any).RING_HALF or 11) + 6
				-- (7 Dec, T.BOT_KEEP_CLEAR) never a walk goal where players spawn or gather
				for _, box in clear or {} do
					if v.X >= box[1] and v.X <= box[3] and v.Z >= box[2] and v.Z <= box[4] then
						dup = true
					end
				end
				for _, o in pts do
					if (o - v).Magnitude < 8 then
						dup = true
						break
					end
				end
				if not dup then
					table.insert(pts, v)
				end
			end
		end
	end
	roamPts = pts
	return pts
end

local function pickRoam(f: any): Vector3?
	local b = f.bot :: any
	local pts = roamPoints()
	local here = Vector3.new(f.root.Position.X, 0, f.root.Position.Z)
	local lo, hi = (T :: any).BOT_ROAM_MIN or 25, (T :: any).BOT_ROAM_MAX or 170
	local ok: { Vector3 } = {}
	for _, v in pts do
		local d = (v - here).Magnitude
		if d >= lo and d <= hi and not (b.roamGoal and (b.roamGoal - v).Magnitude < 8) then
			local taken = false
			for _, o in ArenaCombat.fighters do
				local ob = o.bot :: any
				if o ~= f and ob and ob.roamGoal and (ob.roamGoal - v).Magnitude < 8 then
					taken = true
					break
				end
			end
			if not taken then
				table.insert(ok, v)
			end
		end
	end
	if #ok == 0 then
		return nil
	end
	local v = ok[rng:NextInteger(1, #ok)]
	b.roamGoal = v
	return v + Vector3.new(rng:NextNumber(-5, 5), 0, rng:NextNumber(-5, 5))
end

-- one step along the current path; false when there is none (or it is done)
local function followPath(f: any): boolean
	local b = f.bot :: any
	local p = b.path
	if not p then
		return false
	end
	local wp = p.points[p.i]
	if not wp then
		b.path = nil
		return false
	end
	local pos = f.root.Position
	if (Vector3.new(wp.Position.X - pos.X, 0, wp.Position.Z - pos.Z)).Magnitude < 2.5 then
		p.i += 1
		wp = p.points[p.i]
		if not wp then
			b.path = nil
			return false
		end
	end
	if wp.Action == Enum.PathWaypointAction.Jump and not p.roam then
		f.humanoid.Jump = true
	end
	f.humanoid:MoveTo(wp.Position)
	return true
end

local function clearPath(f: any)
	local b = f.bot :: any
	b.path = nil
	b.pathToken = (b.pathToken or 0) + 1
end

-- walk to a moving goal: re-plan at most every `every` s or when the goal moved; true while a path is followed
local function chase(f: any, goal: Vector3, every: number): boolean
	local b = f.bot :: any
	if not b.pathAt or now() - b.pathAt > every or (b.pathGoal and (b.pathGoal - goal).Magnitude > 8) then
		pathTo(f, goal)
	end
	return followPath(f)
end

-- layered clothing order (inner to outer)
local LAYER_ORDER: { [string]: number } = { Pants = 2, Shorts = 2, TShirt = 3, Shirt = 4, Sweater = 5, Jacket = 6 }

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

-- An R15 rig. def: { name, skin, top, legs, hat?, scale?, look? }. With `look` (owner 1 Dec late) it is a real
-- Roblox avatar from a HumanoidDescription (face, hair/hats, shirt, pants, glasses, necklace, skin on every limb), so
-- a bot or COACH BONES looks like a player; without it, the old block colours and a part cap.
function ArenaBots.makeRig(def: any, at: CFrame): Model
	local desc = Instance.new("HumanoidDescription")
	local skin = hex(def.skin)
	local look = def.look
	desc.HeadColor = skin
	desc.LeftArmColor = skin
	desc.RightArmColor = skin
	desc.TorsoColor = if look then skin else hex(def.top)
	desc.LeftLegColor = if look then skin else hex(def.legs)
	desc.RightLegColor = if look then skin else hex(def.legs)
	-- (2 Dec) each bot its own build: Roblox's avatar scales from ArenaTuning (body)
	local body = def.body
	if body then
		desc.HeightScale = body.h or 1
		desc.WidthScale = body.w or 1
		desc.DepthScale = body.d or 1
		desc.HeadScale = body.head or 1
		desc.BodyTypeScale = body.type or 0
		desc.ProportionScale = body.prop or 0
	end
	if look then
		desc.Face = look.face or 0
		desc.Shirt = look.shirt or 0
		desc.Pants = look.pants or 0
		desc.HatAccessory = look.hats or ""
		desc.FaceAccessory = look.glasses or ""
		desc.NeckAccessory = look.neck or ""
	end
	-- a real Roblox body package (ArenaTuning.BODY_PKG): the parts every real player's avatar is made of
	local pkg = def.pkg and (T.BODY_PKG :: any)[def.pkg]
	if pkg then
		desc.Torso = pkg.torso
		desc.LeftArm = pkg.la
		desc.RightArm = pkg.ra
		desc.LeftLeg = pkg.ll
		desc.RightLeg = pkg.rl
		if pkg.head then
			desc.Head = pkg.head -- (the bundle's own head paints its face: no decal face then)
			desc.Face = 0
		end
		if pkg.hair and not (look and look.hats and look.hats ~= "") then
			desc.HairAccessory = pkg.hair
		end
	end
	-- (2 Dec) the street outfit: layered 3D clothes + hat/hair/chain/shades, as real players wear (ArenaTuning `wear`)
	if look and look.wear then
		local acc = {}
		local flat = (T :: any).BOT_FLAT == true
		if flat and desc.Shirt == 0 then
			local sets = (T :: any).BOT_FLAT_SETS
			local n = 0
			for i = 1, #tostring(def.name) do
				n += string.byte(tostring(def.name), i)
			end
			local set = sets[n % #sets + 1]
			desc.Shirt, desc.Pants = set[1], set[2]
		end
		for _, it in look.wear do
			local order = LAYER_ORDER[it[2]]
			if flat and order then
				continue -- (T.BOT_FLAT: the classic shirt and pants instead)
			end
			table.insert(acc, { AssetId = it[1], AccessoryType = (Enum.AccessoryType :: any)[it[2]], IsLayered = order ~= nil, Order = order })
		end
		pcall(function()
			desc:SetAccessories(acc, true)
		end)
	end
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok and look then
		-- (the catalog did not answer: the same body without the items, never no bot)
		warn("[ArenaBots] " .. tostring(def.name) .. "'s look did not load: " .. tostring(model))
		desc.Face, desc.Shirt, desc.Pants = 0, 0, 0
		desc.Torso, desc.LeftArm, desc.RightArm, desc.LeftLeg, desc.RightLeg, desc.Head = 0, 0, 0, 0, 0, 0
		desc.HatAccessory, desc.FaceAccessory, desc.NeckAccessory = "", "", ""
		pcall(function()
			desc:SetAccessories({}, true)
		end)
		desc.TorsoColor, desc.LeftLegColor, desc.RightLegColor = hex(def.top), hex(def.legs), hex(def.legs)
		ok, model = pcall(function()
			return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
		end)
	end
	local rig: Model
	if ok and model then
		rig = model
	else
		-- (no description service: a block man so the game still runs)
		rig = Instance.new("Model")
		local root = Instance.new("Part")
		root.Name = "HumanoidRootPart"
		root.Size = Vector3.new(2, 2, 1)
		root.Transparency = 1
		root.Parent = rig
		local head = Instance.new("Part")
		head.Name = "Head"
		head.Size = Vector3.new(1.2, 1.2, 1.2)
		head.Color = skin
		head.Parent = rig
		local w = Instance.new("Weld")
		w.Part0 = root
		w.Part1 = head
		w.C0 = CFrame.new(0, 1.6, 0)
		w.Parent = head
		Instance.new("Humanoid").Parent = rig
		rig.PrimaryPart = root
	end
	rig.Name = def.tag or def.name
	-- the classic face (the default dynamic head paints its own face and ignores HumanoidDescription.Face): a plain
	-- skin head with the face as a decal, as a classic Roblox head shows it
	local faceHead = rig:FindFirstChild("Head")
	if look and look.faceTex and not (pkg and pkg.head) and faceHead and faceHead:IsA("MeshPart") then
		pcall(function()
			faceHead.TextureID = ""
		end)
		local fc = faceHead:FindFirstChildOfClass("FaceControls")
		if fc then
			fc:Destroy()
		end
		local old = faceHead:FindFirstChild("face")
		if old then
			old:Destroy()
		end
		local decal = Instance.new("Decal")
		decal.Name = "face"
		decal.Face = Enum.NormalId.Front
		decal.Texture = "rbxassetid://" .. tostring(look.faceTex)
		decal.Parent = faceHead
	end
	for _, d in rig:GetDescendants() do
		if d:IsA("LocalScript") or d:IsA("Script") then
			d:Destroy() -- (no Animate script: the server plays the walk/idle itself)
		end
	end
	if def.scale and def.scale ~= 1 then
		pcall(function()
			rig:ScaleTo(def.scale)
		end)
	end
	local head = rig:FindFirstChild("Head") :: BasePart? -- lihfolk-ignore: findfirstchild-chain (a cast; head is checked next)
	if head and def.hat and not def.look then
		local cap = Instance.new("Part")
		cap.Name = "Cap"
		cap.Size = Vector3.new(head.Size.X * 1.05, head.Size.Y * 0.35, head.Size.Z * 1.05)
		cap.Color = hex(def.hat)
		cap.Material = Enum.Material.Fabric
		cap.Massless = true
		cap.CanCollide = false
		cap.CanQuery = false
		cap.CanTouch = false
		cap.CFrame = head.CFrame * CFrame.new(0, head.Size.Y * 0.38, 0)
		local brim = Instance.new("Part")
		brim.Name = "Brim"
		brim.Size = Vector3.new(head.Size.X * 0.9, 0.12, head.Size.Z * 0.55)
		brim.Color = cap.Color
		brim.Massless = true
		brim.CanCollide = false
		brim.CanQuery = false
		brim.CanTouch = false
		brim.CFrame = cap.CFrame * CFrame.new(0, -cap.Size.Y * 0.4, -head.Size.Z * 0.6)
		local w1 = Instance.new("WeldConstraint")
		w1.Part0 = head
		w1.Part1 = cap
		w1.Parent = cap
		local w2 = Instance.new("WeldConstraint")
		w2.Part0 = cap
		w2.Part1 = brim
		w2.Parent = brim
		cap.Parent = rig
		brim.Parent = rig
	end
	local h = rig:FindFirstChildOfClass("Humanoid")
	if h then
		h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		-- (the same overhead tag as a player's is made by ArenaCombat; Roblox's own name stays hidden, as for players)
		h.DisplayName = def.tag or def.name
		h.WalkSpeed = 8
		h:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
		local animator = h:FindFirstChildOfClass("Animator") or Instance.new("Animator")
		animator.Parent = h
	end
	rig:PivotTo(at)
	rig.Parent = folder
	return rig
end

function ArenaBots.face(f: Fighter, target: Vector3)
	local b = f.bot :: any
	local align = b.align :: AlignOrientation?
	if not align or not align.Parent then
		local a = Instance.new("Attachment")
		a.Name = "BotFace"
		a.Parent = f.root
		local al = Instance.new("AlignOrientation")
		al.Mode = Enum.OrientationAlignmentMode.OneAttachment
		al.Attachment0 = a
		al.MaxTorque = 1e6
		al.Responsiveness = 35
		al.PrimaryAxisOnly = false
		al.Parent = f.root
		b.align = al
		align = al
	end
	local pos = f.root.Position
	local flatTo = Vector3.new(target.X - pos.X, 0, target.Z - pos.Z)
	if flatTo.Magnitude > 0.1 then
		-- (3 Dec, PERF) the facing replicates to every client: only a turn of more than ~4 degrees is sent
		local dir = flatTo.Unit
		if not (align :: AlignOrientation).Enabled or not b.faceDir or b.faceDir:Dot(dir) < 0.9975 then
			b.faceDir = dir;
			(align :: AlignOrientation).Enabled = true;
			(align :: AlignOrientation).CFrame = CFrame.lookAt(Vector3.zero, dir)
		end
	end
	if f.humanoid.AutoRotate then
		f.humanoid.AutoRotate = false
	end
end

local function unface(f: Fighter)
	local b = f.bot :: any
	if b.align and b.align.Enabled then
		b.align.Enabled = false
	end
	b.faceDir = nil
	if not f.humanoid.AutoRotate then
		f.humanoid.AutoRotate = true
	end
end

local function anims(f: Fighter)
	local b = f.bot :: any
	local animator = f.humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	local function load(id: string): AnimationTrack?
		local a = Instance.new("Animation")
		a.AnimationId = id
		local ok, track = pcall(function()
			return animator:LoadAnimation(a)
		end)
		return if ok then track else nil
	end
	b.idle = load(T.ANIM_IDLE)
	b.walk = load(T.ANIM_WALK)
	b.run = load(T.ANIM_RUN)
	if b.idle then
		b.idle.Looped = true
		b.idle:Play()
	end
	for _, tr in { b.walk, b.run } do
		if tr then
			tr.Looped = true
		end
	end
end

-- Roblox's own idle, walk and run (as a player's Animate script plays them): run above 15 studs/s, walk below
local function animTick(f: Fighter)
	local b = f.bot :: any
	local v = f.root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local gait = if f.state ~= "Ready" or speed <= 1.5 then "idle" elseif speed > 15 and b.run then "run" else "walk"
	if gait ~= b.gait then
		b.gait = gait
		b.animSpeed = nil
		for name, tr in { walk = b.walk, run = b.run } do
			if tr then
				if name == gait then
					tr:Play(0.2)
				else
					tr:Stop(0.25)
				end
			end
		end
	end
	-- (3 Dec, PERF) a track's speed replicates to every client: set it only when it really changes (was 10x a second
	-- on every walking bot)
	local want = if gait == "walk" then math.max(0.5, speed / 14) elseif gait == "run" then math.max(0.7, speed / 22) else nil
	local tr = if gait == "walk" then b.walk elseif gait == "run" then b.run else nil
	if want and tr and math.abs(want - (b.animSpeed or 0)) > 0.12 then
		b.animSpeed = want
		tr:AdjustSpeed(want)
	end
end

function ArenaBots.spawnBot(def: any, at: CFrame?, extra: { [string]: any }?): Fighter?
	local cf = at or spawns[rng:NextInteger(1, math.max(1, #spawns))] or CFrame.new(0, 5, 0)
	-- (CITY V2, 2 Dec) a bot with a patrol starts (and respawns) on its own route, not in the plaza ring
	local route = if T.CITY_V2 and not (extra and (extra.coach or extra.coachOf or extra.pitFor or extra.firstFor)) then def.patrol else nil
	if route and #route > 0 then
		local p = route[1]
		cf = CFrame.new(p[1], cf.Position.Y, p[2])
	end
	local rig = ArenaBots.makeRig(def, cf)
	local bot = { name = def.name, level = def.level, def = def, home = cf, state = "Idle", nextWander = 0, nextAttack = 0, circle = 1, aggro = nil, aggroAt = 0, assigned = nil, target = nil, retreatUntil = 0, blockUntil = 0,
		-- personality: how hard this one presses (human-like, every bot a little different)
		aggr = rng:NextNumber(T.BOT_AGGRO[1], T.BOT_AGGRO[2]), pauseUntil = 0, patrol = route, zone = if route then def.zone else nil, stop = 1 }
	if extra then
		for k, v in extra do
			(bot :: any)[k] = v
		end
	end
	local f = ArenaCombat.registerBot(rig, bot)
	if not f then
		rig:Destroy()
		return nil
	end
	anims(f)
	if def.name == "THE DOC" then
		ArenaCombat.beltToDoc()
	end
	return f
end

------------------------------------------------------------------------------------------------
-- the brain

local function targetedBy(target: Fighter, except: Fighter): boolean
	for _, f in ArenaCombat.fighters do
		if f ~= except and f.bot and not f.coachOf and (f.bot :: any).target == target then
			return true
		end
	end
	return false
end

local function validTarget(f: Fighter, t: Fighter?): boolean
	if not t or not t.model.Parent or ArenaCombat.fighters[t.id] ~= t then
		return false
	end
	if t.student or t.coachOf or (t :: any).ring then -- (3 Dec: never someone in THE BOXING RING)
		return false
	end
	-- (PvP FIRST: a player fighting a player is nobody's target until that fight is over and cooled down)
	if t.player and ArenaCombat.pvpBusy(t) then
		return false
	end
	-- (THE DOC never leaves the court to fight)
	local zone = (f.bot :: any).zone
	if zone then
		local p = t.root.Position
		if p.X < zone[1] - 3 or p.X > zone[3] + 3 or p.Z < zone[2] - 3 or p.Z > zone[4] + 3 then
			return false
		end
	end
	local reason = ArenaCombat.blockedBy(f, t, "Punch1")
	return reason == "" or reason == "down"
end

local function pickTarget(f: Fighter): Fighter?
	local b = f.bot :: any
	local t = now()
	-- (THE PIT CHALLENGER) fights only the one it was made for, only while the round is on
	if b.pitFor then
		return if validTarget(f, b.pitFor) then b.pitFor else nil
	end
	-- (FIRST FIGHT BOT) fights only the new player it was made for
	if b.firstFor then
		-- (3 Dec, owner: "if you hit him, there is a fight") a calm FIRST FIGHT greeter waits until his player lands or is blocked
		-- on him (ArenaBots.onLanded sets aggro); only then he fights
		if b.passive then
			local a = b.aggro :: Fighter?
			if a and a.player and a.player == (b.firstFor :: Fighter).player and b.aggroAt >= (b.passiveAt or 0) then
				b.passive = false
			else
				return nil
			end
		end
		return if validTarget(f, b.firstFor) then b.firstFor else nil
	end
	-- a bot that is hit always answers (10 s memory)
	if b.aggro and t - b.aggroAt < ((T :: any).BOT_AGGRO_TIME or 10) and validTarget(f, b.aggro) then
		return b.aggro
	end
	if b.assigned and validTarget(f, b.assigned) and (b.assigned :: Fighter).squared then
		return b.assigned
	end
	-- FIGHT ME: the assignment lasts while the player stays relaxed (think() walks up, never hits first)
	local a = b.assigned :: Fighter?
	if not (a and t - (b.assignedAt or 0) < T.FIGHT_ME_TIME and a.model.Parent and ArenaCombat.fighters[a.id] == a and a.state == "Ready") then
		b.assigned = nil
	end
	if b.target and validTarget(f, b.target) and ((b.target :: Fighter).squared or (b.target :: Fighter).state ~= "Ready") then
		local d = ((b.target :: Fighter).root.Position - f.root.Position).Magnitude
		if d < ((T :: any).BOT_CHASE_MAX or 60) then
			return b.target
		end
	end
	local best, bestD = nil, T.BOT_ENGAGE
	for _, p in ArenaCombat.fighters do
		if p.player and p.squared and p.state == "Ready" and validTarget(f, p) and not targetedBy(p, f) then
			if p.rookieUntil > t and f.level > T.ROOKIE_BOT_MAX then
				continue
			end
			local d = (p.root.Position - f.root.Position).Magnitude
			if d < bestD then
				best, bestD = p, d
			end
		end
	end
	return best
end

local function think(f: Fighter)
	local b = f.bot :: any
	local t = now()
	animTick(f)
	if f.state ~= "Ready" then
		unface(f)
		return
	end
	if f.stunUntil > t then
		return
	end
	-- (SLAM2) it stands still while it lifts and smashes someone
	if ((f :: any).holdUntil or 0) > t then
		f.humanoid:Move(Vector3.zero)
		f.humanoid:MoveTo(f.root.Position)
		return
	end
	if b.blockUntil > 0 and t >= b.blockUntil then
		b.blockUntil = 0
		ArenaCombat.setBlock(f, false)
	end
	local target = pickTarget(f)
	b.target = target
	local h = f.humanoid
	if not target and b.passive and b.firstFor then
		-- the FIRST FIGHT greeter, calm: walks up to the new player, relaxed, stops FIRST_FIGHT_NEAR studs away and faces them
		local a = b.firstFor :: Fighter
		local apos = a.root.Position
		local to = Vector3.new(apos.X - f.root.Position.X, 0, apos.Z - f.root.Position.Z)
		local near = (T :: any).FIRST_FIGHT_NEAR or 5
		if f.squared then
			ArenaCombat.setSquared(f, false)
		end
		ArenaBots.face(f, apos)
		h.WalkSpeed = 9
		if to.Magnitude > 16 then
			if not chase(f, apos - to.Unit * near, 1.5) then
				h:MoveTo(apos - to.Unit * near)
			end
		elseif to.Magnitude > near + 1 then
			clearPath(f)
			h:MoveTo(apos - to.Unit * near)
		end
		return
	end
	if not target and b.assigned then
		-- FIGHT ME: walk up relaxed to ~8 studs and wait; the player starts the fight (squares up or hits)
		local a = b.assigned :: Fighter
		local apos = a.root.Position
		local to = Vector3.new(apos.X - f.root.Position.X, 0, apos.Z - f.root.Position.Z)
		if f.squared then
			ArenaCombat.setSquared(f, false)
		end
		ArenaBots.face(f, apos)
		h.WalkSpeed = 10
		if to.Magnitude > 16 then
			if not chase(f, apos - to.Unit * 8, 1.5) then
				h:MoveTo(apos - to.Unit * 8)
			end
		elseif to.Magnitude > 9 then
			clearPath(f)
			h:MoveTo(apos - to.Unit * 8)
		end
		return
	end
	if not target then
		unface(f)
		if f.squared and t - f.lastActive > 3 then
			ArenaCombat.setSquared(f, false)
		end
		local roam = (T :: any).BOT_ROAM and not b.zone
		if roam and not b.pace then
			b.pace = rng:NextNumber(7, 11) -- (its own walking speed)
		end
		h.WalkSpeed = if roam then b.pace else 8
		local moving = followPath(f)
		if roam and moving then
			-- stuck on its path (another bot, a prop): no jump (3 Dec, owner), just somewhere else after 2 s
			local p = f.root.Position
			if not b.lastPos or (p - b.lastPos).Magnitude > 1 then
				b.lastPos, b.stillAt = p, t
			elseif t - (b.stillAt or t) > 2 then
				clearPath(f)
				b.lastPos, b.stillAt = nil, nil
				b.nextWander = 0
			end
		end
		local idleFar = (T :: any).BOT_IDLE_FAR or 0
		if roam and idleFar > 0 and t >= b.nextWander then
			-- (7 Dec, phone lag) nobody near: no new walk, look again in 3 s
			local near = false
			for _, pl in Players:GetPlayers() do
				local r = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if r and (r.Position - f.root.Position).Magnitude < idleFar then
					near = true
					break
				end
			end
			if not near then
				b.nextWander = t + 3
			end
		end
		if t >= b.nextWander then
			local home = (b.home :: CFrame).Position
			local route = b.patrol
			local goal = if roam then pickRoam(f) else nil
			if goal then
				goal = Vector3.new(goal.X, home.Y, goal.Z)
				pathTo(f, goal, true)
				b.lastPos, b.stillAt = nil, nil
				local d = (Vector3.new(goal.X, 0, goal.Z) - Vector3.new(f.root.Position.X, 0, f.root.Position.Z)).Magnitude
				-- the walk there, then a short stop or (sometimes) a long look round
				b.nextWander = t + d / (b.pace or 8) + (if rng:NextNumber() < 0.35 then rng:NextNumber(4, 9) else rng:NextNumber(0.3, 2))
			elseif route and #route > 0 then
				-- (2 Dec) its own route: the next stop is any other one on it, a little off the exact spot
				local i = rng:NextInteger(1, #route)
				if i == b.stop and #route > 1 then
					i = (i % #route) + 1
				end
				b.stop = i
				local goal = Vector3.new(route[i][1] + rng:NextNumber(-3, 3), home.Y, route[i][2] + rng:NextNumber(-3, 3))
				pathTo(f, goal)
				local d = (Vector3.new(goal.X, 0, goal.Z) - Vector3.new(f.root.Position.X, 0, f.root.Position.Z)).Magnitude
				b.nextWander = t + d / 8 + rng:NextNumber(1.5, 6)
			else
				b.nextWander = t + rng:NextNumber(4, 8)
				pathTo(f, home + Vector3.new(rng:NextNumber(-18, 18), 0, rng:NextNumber(-18, 18)))
			end
		end
		return
	end
	if not f.squared then
		ArenaCombat.setSquared(f, true)
	end
	local tpos = target.root.Position
	local pos = f.root.Position
	local to = Vector3.new(tpos.X - pos.X, 0, tpos.Z - pos.Z)
	local dist = to.Magnitude
	local dir = if dist > 0.01 then to / dist else Vector3.new(0, 0, -1)
	ArenaBots.face(f, tpos)
	-- the target is OUT: L4+ come to stomp, lower levels wait
	if target.state ~= "Ready" then
		if target.state == "Out" and f.level >= 4 then
			h.WalkSpeed = T.WALK_SQUARED
			if dist > 3.5 then
				h:MoveTo(tpos - dir * 2.5)
			elseif t >= b.nextAttack and (not target.player or t - target.outAt >= T.BOT_FINISH_WAIT) then
				b.nextAttack = t + 1
				ArenaCombat.attack(f, "Punch", dir)
			end
		else
			h:MoveTo(pos - dir * 1)
		end
		return
	end
	-- retreat when hurt
	if f.hp < T.BOT_RETREAT_HP and b.retreatUntil == 0 then
		b.retreatUntil = t + 2
	end
	if b.retreatUntil > 0 then
		if t < b.retreatUntil then
			h.WalkSpeed = T.WALK_SQUARED
			h:MoveTo(pos - dir * 8)
			return
		elseif f.hp >= T.BOT_RETREAT_HP + 15 or t > b.retreatUntil + 6 then
			b.retreatUntil = 0
		end
	end
	local reach = 5
	if dist > 7 then
		h.WalkSpeed = if dist > 18 then T.RUN_SQUARED else T.WALK_SQUARED
		h:MoveTo(tpos - dir * reach)
		return
	end
	h.WalkSpeed = T.WALK_SQUARED
	local perp = Vector3.new(-dir.Z, 0, dir.X) * b.circle
	if target.player and (T :: any).BOT_FACE_OFF then
		-- FACE OFF (3 Dec, owner: "the NPCs must not move all the time and go behind you; you must see the face and
		-- your fists fly there"): against a player the bot holds a spot right IN FRONT of them (along the way they
		-- face), steps in to BOT_FACE_DIST[1] for a strike, sways only BOT_FACE_SWAY to the side, and stands still while
		-- it is within BOT_FACE_SLACK of that spot. (Bots against bots still circle.)
		local look = target.root.CFrame.LookVector
		look = Vector3.new(look.X, 0, look.Z)
		look = if look.Magnitude > 0.1 then look.Unit else -dir
		local fd = (T :: any).BOT_FACE_DIST
		local near = t >= b.nextAttack - 0.3
		local side = Vector3.new(-look.Z, 0, look.X)
		b.sway = b.sway or rng:NextNumber(-1, 1)
		if rng:NextNumber() < 0.02 then
			b.sway = rng:NextNumber(-1, 1)
		end
		local spot = tpos + look * (if near then fd[1] else fd[2]) + side * (b.sway * (T :: any).BOT_FACE_SWAY)
		local off = Vector3.new(spot.X - pos.X, 0, spot.Z - pos.Z).Magnitude
		if t < b.pauseUntil or off <= (T :: any).BOT_FACE_SLACK then
			h:MoveTo(pos) -- (hold still, squared up, face to face)
		else
			h:MoveTo(spot)
		end
	else
		-- circle at 5-7 studs, flipping now and then
		if rng:NextNumber() < 0.04 then
			b.circle = -b.circle
		end
		local want = tpos - dir * (if t >= b.nextAttack - 0.3 then 4 else rng:NextNumber(T.BOT_CIRCLE[1], T.BOT_CIRCLE[2])) + perp * 3
		-- (human-like: a short pause now and then, like a player sizing the other one up)
		if t < b.pauseUntil then
			h:MoveTo(pos + perp * 1.5)
			return
		end
		h:MoveTo(want)
	end
	if t < b.pauseUntil then
		return
	end
	if t >= b.nextAttack and dist <= 6 and not f.blocking then
		if rng:NextNumber() < T.BOT_HESITATE then
			b.pauseUntil = t + rng:NextNumber(T.BOT_HESITATE_TIME[1], T.BOT_HESITATE_TIME[2])
			b.nextAttack = b.pauseUntil + 0.1
			return
		end
		local moves = T.botMoves(f.level)
		local pick = moves[rng:NextInteger(1, #moves)]
		if pick == "Elbow" and dist > 4 then
			pick = "Punch"
		end
		if (pick == "Slam" or pick == "Grab") and dist > 4.5 then
			pick = "Kick"
		end
		local slow = 1.6 - math.clamp(f.level, 1, 15) / 15
		b.nextAttack = t + (T.botReaction(f.level) + rng:NextNumber(0.5, 1.0) * slow + 0.4) / (b.aggr or 1)
		-- imperfect aim: a low level swings a little off (a miss is part of looking human)
		local err = math.rad(T.BOT_AIM_ERR * (1 - (math.clamp(f.level, 1, 15) - 1) / 14))
		local function aimAt(): Vector3
			local p2 = f.root.Position
			local d2 = Vector3.new(target.root.Position.X - p2.X, 0, target.root.Position.Z - p2.Z)
			local base = if d2.Magnitude > 0.1 then d2.Unit else dir
			return (CFrame.Angles(0, rng:NextNumber(-err, err), 0) * base).Unit
		end
		if pick == "Punch" then
			local count = if f.level >= 4 then rng:NextInteger(2, 3) else T.BOT_COMBO_L1
			ArenaCombat.attack(f, "Punch", aimAt())
			local gen = b.gen or 0
			for i = 2, count do
				-- (the gaps vary a little, like a thumb on a button; dropPvp bumps `gen`, which cancels the rest)
				task.delay((i - 1) * 0.3 + rng:NextNumber(0, 0.08), function()
					if f.state == "Ready" and b.target == target and (b.gen or 0) == gen and validTarget(f, target) then
						ArenaCombat.attack(f, "Punch", aimAt())
					end
				end)
			end
			b.nextAttack += (count - 1) * 0.3
			-- step out after the combo sometimes
			if rng:NextNumber() < T.BOT_BACKOFF then
				task.delay(count * 0.3 + 0.2, function()
					if f.state == "Ready" and b.target == target and (b.gen or 0) == gen then
						b.retreatUntil = now() + 0.6
					end
				end)
			end
		else
			ArenaCombat.attack(f, pick, aimAt())
		end
	end
end

-- A fighter started a move: bots it targets may defend after their reaction time.
function ArenaBots.onAttack(att: Fighter, move: string)
	for _, f in ArenaCombat.fighters do
		local b = f.bot :: any
		if b and not f.coachOf and not b.coach and f ~= att and f.state == "Ready" and (b.target == att or b.aggro == att) then
			local d = (f.root.Position - att.root.Position).Magnitude
			if d < 9 then
				task.delay(T.botReaction(f.level) * rng:NextNumber(0.8, 1.2), function()
					if f.state ~= "Ready" or f.stunUntil > now() then
						return
					end
					if move == "Kick" and rng:NextNumber() < 0.25 + f.level * 0.03 then
						local away = f.root.Position - att.root.Position
						ArenaCombat.dodge(f, Vector3.new(away.X, 0, away.Z))
					elseif move ~= "Stomp" and rng:NextNumber() < T.botBlock(f.level) then
						ArenaCombat.setBlock(f, true)
						b.blockUntil = now() + 0.55
					end
				end)
			end
		end
	end
end

-- PvP FIRST (2 Dec): two real players just traded a move. Every bot that was on either of them lets go at once:
-- the target, its memory of being hit and a FIGHT ME walk-up are cleared, queued combo punches are cancelled (gen),
-- its guard drops, it stops where it is and waits a moment before it picks anyone (pickTarget skips both players
-- until ArenaCombat.pvpBusy is over). A swing already in the air is stopped in ArenaCombat.attack.
function ArenaBots.dropPvp(a: Fighter, c: Fighter)
	for _, f in ArenaCombat.fighters do
		local b = f.bot :: any
		if b and not f.coachOf and not b.coach and (b.target == a or b.target == c or b.aggro == a or b.aggro == c or b.assigned == a or b.assigned == c) then
			b.target, b.aggro, b.assigned = nil, nil, nil
			b.gen = (b.gen or 0) + 1
			b.nextAttack = math.max(b.nextAttack, now() + 1)
			b.pauseUntil = 0
			if f.blocking then
				ArenaCombat.setBlock(f, false)
			end
			b.blockUntil = 0
			unface(f)
			if f.root.Parent then
				f.humanoid:MoveTo(f.root.Position)
			end
		end
	end
end

function ArenaBots.onLanded(att: Fighter, vic: Fighter)
	local b = vic.bot :: any
	if b and not vic.coachOf and not b.coach then
		b.aggro = att
		b.aggroAt = now()
	end
end

-- FIGHT ME (spec 5.2): RICO walks up to a player who just left the lesson and waits, relaxed; only that player
-- sees his small speech bubble (ArenaClient builds it on his head, ~180x55 px, fading as they come close or square up).
function ArenaBots.fightMe(target: Fighter)
	do
		return -- (2 Dec, owner: no FIGHT ME bot walking up after the lesson)
	end
	for _, f in ArenaCombat.fighters do
		local b = f.bot :: any
		if b and b.name == "RICO" and not f.coachOf then
			b.assigned = target
			b.assignedAt = now()
			if target.player then
				ArenaCombat.send(target.player, "FightMe", { a = f.model, t = T.FIGHT_ME_TIME })
			end
			return
		end
	end
end

-- FIRST FIGHT GREETER (3 Dec, owner: "remove the one that comes up and says hi; make it the one closest that comes
-- up and says hi at once; if you run away he stops following you; when you hit first [there is a fight]"). No bot is
-- made: the nearest free street bot (within FIRST_FIGHT_REACH) is given to the new player (`firstFor`). He walks up
-- calm (think's passive branch), says FIRST_FIGHT_SAY[1] in Roblox's chat bubble at once, the next lines
-- FIRST_FIGHT_SAY_AGAIN s apart while he stands by them, and fights only once they hit him (pickTarget), with soft
-- hits (ArenaCombat botTake). He lets go and goes back to his street when they run FIRST_FIGHT_LEAVE studs away, FIRST_FIGHT_AFTER s
-- after their first KO, after FIRST_FIGHT_TIME s, or when they leave the game. No free bot near: tried again each s.
local firstBots: { [Player]: Fighter } = {}
local function freeGreeter(f: Fighter): boolean
	local b = f.bot :: any
	if not b or f.coachOf or b.coach or b.zone or b.pitFor or b.firstFor or (f :: any).ring then
		return false
	end
	if f.state ~= "Ready" or not f.model.Parent or ArenaCombat.fighters[f.id] ~= f then
		return false
	end
	local t = b.target :: Fighter?
	return not (t and t.player) and not b.assigned
end
local function letGo(f: Fighter)
	local b = f.bot :: any
	b.firstFor, b.passive, b.target, b.aggro, b.assigned = nil, nil, nil, nil, nil
	b.nextWander = 0
	if ArenaCombat.fighters[f.id] == f and f.state == "Ready" and f.squared then
		ArenaCombat.setSquared(f, false)
	end
	if f.root.Parent then
		unface(f)
	end
end
function ArenaBots.firstFight(player: Player, done: () -> boolean)
	if not (T :: any).FIRST_FIGHT or firstBots[player] or done() then
		return
	end
	local lines = (T :: any).FIRST_FIGHT_SAY
	if type(lines) ~= "table" or #lines == 0 then
		return
	end
	local t0 = now()
	task.spawn(function()
		-- the nearest free bot (tried each second: they walk around)
		local f: Fighter? = nil
		while not f do
			if player.Parent ~= Players or now() - t0 > (T :: any).FIRST_FIGHT_TIME or done() then
				return
			end
			local me = ArenaCombat.ofPlayer(player)
			if me and me.root.Parent and me.state == "Ready" then
				local best = (T :: any).FIRST_FIGHT_REACH or 150
				for _, o in ArenaCombat.fighters do
					if freeGreeter(o) then
						local d = (o.root.Position - me.root.Position).Magnitude
						if d < best then
							f, best = o, d
						end
					end
				end
				if f then
					local b = (f :: Fighter).bot :: any
					b.firstFor = me
					b.passive = true
					b.passiveAt = now()
					b.target, b.aggro, b.assigned = nil, nil, nil
					clearPath(f :: Fighter)
					break
				end
			end
			task.wait(1)
		end
		local g = f :: Fighter
		firstBots[player] = g
		local said, saidAt = 0, -1e9
		local doneAt: number? = nil
		while true do
			local bot = g.bot :: any
			if ArenaCombat.fighters[g.id] ~= g or not g.model.Parent or bot.firstFor == nil then
				break -- (knocked out and gone: botGone brings a new one to the street)
			end
			-- a new body of theirs (respawn, back from the block): keep to that one
			local cur = ArenaCombat.ofPlayer(player)
			if cur and cur ~= bot.firstFor then
				bot.firstFor = cur
			end
			local foe = bot.firstFor :: Fighter
			local d = if foe.root.Parent then (foe.root.Position - g.root.Position).Magnitude else math.huge
			if not doneAt and done() then
				doneAt = now()
			end
			local ranOff = d > ((T :: any).FIRST_FIGHT_LEAVE or 40) and foe.state == "Ready"
			if player.Parent ~= Players or now() - t0 > (T :: any).FIRST_FIGHT_TIME or ranOff
				or (doneAt and now() - doneAt > (T :: any).FIRST_FIGHT_AFTER and g.state ~= "Out") then
				letGo(g)
				break
			end
			-- "Hey, you new here?" at once, in Roblox's own bubble; the next lines while he stands by them, ignored
			if bot.passive and g.state == "Ready" and said < #lines then
				local close = d <= ((T :: any).FIRST_FIGHT_NEAR or 5) + 3
				if said == 0 or (close and now() - saidAt >= ((T :: any).FIRST_FIGHT_SAY_AGAIN or 12)) then
					said += 1
					saidAt = now()
					ArenaCombat.send(player, "Say", { a = g.model, t = lines[said] })
				end
			end
			task.wait(0.5)
		end
		if firstBots[player] == g then
			firstBots[player] = nil
		end
	end)
end

local function fillTick()
	local t = now()
	for _, p in ArenaCombat.fighters do
		if p.player and p.squared and p.state == "Ready" and not p.student and not p.pit then
			local near = 0
			for _, o in ArenaCombat.fighters do
				if o ~= p and o.state == "Ready" and not o.coachOf and not o.student and (o.root.Position - p.root.Position).Magnitude <= T.FILL_RADIUS then
					near += 1
				end
			end
			if near < T.FILL_MIN and not targetedBy(p, p) then
				lonelySince[p] = lonelySince[p] or t
				if t - (lonelySince[p] :: number) >= T.FILL_AFTER then
					lonelySince[p] = nil
					local best, bestD = nil, math.huge
					for _, f in ArenaCombat.fighters do
						local b = f.bot :: any
						if b and not f.coachOf and not b.coach and not b.zone and not b.pitFor and not b.firstFor and f.state == "Ready" and not b.target and not b.assigned then
							if p.rookieUntil > t and f.level > T.ROOKIE_BOT_MAX then
								continue
							end
							local d = (f.root.Position - p.root.Position).Magnitude
							if d < bestD then
								best, bestD = f, d
							end
						end
					end
					if best then
						(best.bot :: any).assigned = p
					end
				end
			else
				lonelySince[p] = nil
			end
		end
	end
	for p in lonelySince do
		if not p.model.Parent then
			lonelySince[p] = nil
		end
	end
end

function ArenaBots.start(points: any)
	folder = Instance.new("Folder")
	folder.Name = "ArenaBots"
	folder.Parent = workspace
	pcall(navWalls)
	spawns = points.botSpawns
	for i, def in T.BOTS do
		if (T :: any).BOTS_OFF and (T :: any).BOTS_OFF[def.name] then
			continue -- (2 Dec: fewer bots)
		end
		ArenaBots.spawnBot(def, spawns[((i - 1) % #spawns) + 1])
		task.wait()
	end
	ArenaCombat.botGone = function(f: Fighter)
		local def = (f.bot :: any).def
		local model = f.model
		task.delay(1, function()
			model:Destroy()
		end)
		-- (3 Dec: a FIRST FIGHT greeter is a street bot of its own, so it comes back like the others)
		if def and not f.coachOf and not (f.bot :: any).coach and not (f.bot :: any).pitFor then
			task.delay(T.BOT_RESPAWN, function()
				ArenaBots.spawnBot(def, nil)
			end)
		end
	end
	task.spawn(function()
		local acc = 0
		while true do
			task.wait(T.BOT_TICK)
			-- (7 Dec, OPTIMISE 4) BOT SLEEP: a calm bot with no player within BOT_SLEEP_FAR studs (past what any screen
			-- streams in) does not think: it stands where it is, nothing to work out or send; it wakes when one comes near
			local sleepFar = (T :: any).BOT_SLEEP_FAR or 0
			local eyes: { Vector3 } = {}
			if sleepFar > 0 then
				for _, pl in Players:GetPlayers() do
					local r = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
					if r and r:IsA("BasePart") then
						table.insert(eyes, r.Position)
					end
				end
			end
			for _, f in ArenaCombat.fighters do
				if f.bot and not f.coachOf and not (f.bot :: any).coach then
					local b = f.bot :: any
					if sleepFar > 0 and f.state == "Ready" and not b.target and not b.aggro and not b.assigned and not b.firstFor and not b.pitFor then
						local near = false
						local pos = f.root.Position
						for _, e in eyes do
							if (e - pos).Magnitude < sleepFar then
								near = true
								break
							end
						end
						if not near then
							if not b.asleep then
								b.asleep = true
								pcall(function()
									f.humanoid:Move(Vector3.zero)
									f.humanoid:MoveTo(pos)
								end)
							end
							continue
						end
						b.asleep = nil
					end
					local ok, err = pcall(think, f)
					if not ok then
						warn("[ArenaBots] " .. tostring(err))
					end
				end
			end
			acc += T.BOT_TICK
			if acc >= 1 then
				acc = 0
				fillTick()
			end
		end
	end)
end

return ArenaBots
