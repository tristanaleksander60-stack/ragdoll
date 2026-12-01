--!strict
-- The heart of Ragdoll Sled Crash (owner spec 1-3): rounds, sleds, crashes, bones and points. The server decides
-- everything that counts; the client only steers its own sled (it simulates it, as Roblox does for whatever a player
-- owns) and plays the replay. No remote carries bones or points from a client.
--
-- Round: Lobby (a short countdown on the start line, sleds held) -> Ride (ROUND_TIME, everyone at once; a crash or a
-- finish puts you back at the top) -> Podium (the top 3) -> Lobby. A player who joins is put on a sled at once: in a
-- Ride it goes straight away, in a Lobby on GO, so nobody waits more than ~15 s and nobody sees a menu first.
--
-- Crash: the server watches each sled's velocity (replicated from the rider's screen). A change of velocity over
-- CRASH_DV in one step (gravity taken out), lying on its back, or falling out of the seat throws the rider off: the
-- body goes limp (its joints loosened on the server, so every screen agrees), and for RECORD_TIME every hard hit of a
-- body part breaks bones on that part (the virtual list in SledBones). Then the autopsy report goes to the rider.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Sled = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sled")
local SledConfig = require(Sled:WaitForChild("SledConfig"))
local SledBones = require(Sled:WaitForChild("SledBones"))
local SledLines = require(Sled:WaitForChild("SledLines"))
local SledCourse = require(Sled:WaitForChild("SledCourse"))
local SledItems = require(Sled:WaitForChild("SledItems"))

local SledMountain = require(script.Parent:WaitForChild("SledMountain"))
local SledData = require(script.Parent:WaitForChild("SledData"))
local SledStore = require(script.Parent:WaitForChild("SledStore"))
local SledDaily = require(script.Parent:WaitForChild("SledDaily"))
local SledAnalytics = require(script.Parent:WaitForChild("SledAnalytics"))

local SledRounds = {}

local GRAVITY = Vector3.new(0, workspace.Gravity, 0)
local rng = Random.new()

type BoneEvent = { id: string, t: number }
type Crash = {
	at: number,
	broken: { [string]: boolean },
	events: { BoneEvent },
	perPart: { [string]: number },
	lastBreak: { [string]: number },
	lastVel: { [BasePart]: Vector3 },
	chain: number,
	chainPoints: number,
	impact: number,
	hit: string,
	reported: boolean,
}
type Rider = {
	player: Player,
	mode: string, -- "Waiting" | "Riding" | "Crashed" | "Finished" | "Off"
	sled: Model?,
	base: BasePart?,
	seat: Seat?,
	lastV: Vector3,
	lastT: number,
	startedAt: number,
	air: number,
	pitch: number,
	yaw: number,
	roll: number,
	groundT: number,
	upsideT: number,
	slowT: number,
	stuckTold: boolean,
	style: number, -- style points this ride (go into the next report or the finish)
	crash: Crash?,
	points: number, -- this round
	coins: number, -- this round
	rounds: number, -- rounds ridden this visit
	inRound: boolean,
	ragdolled: number?, -- os.clock() of the crash (cap of 20 bodies)
}

local riders: { [Player]: Rider } = {}
local phase = "Lobby"
local endsAt = 0
local round = 0
local course: SledMountain.Course? = nil
local sledsFolder: Folder

SledRounds.send = nil :: ((Player, string, any) -> ())?
SledRounds.broadcast = nil :: ((string, any) -> ())?

local function tell(player: Player, kind: string, arg: any)
	local s = SledRounds.send
	if s then
		s(player, kind, arg)
	end
end
local function all(kind: string, arg: any)
	local b = SledRounds.broadcast
	if b then
		b(kind, arg)
	end
end

local function now(): number
	return workspace:GetServerTimeNow()
end

local function stateView(): { [string]: any }
	return { phase = phase, endsAt = endsAt, round = round, hill = workspace:GetAttribute("SledHill"), hillText = workspace:GetAttribute("SledHillText") }
end

function SledRounds.phaseOf(player: Player): string
	local r = riders[player]
	if r and r.mode == "Crashed" then
		return "Crashed"
	end
	return phase
end

local function setPoints(r: Rider, points: number)
	r.points = points
	local stats = r.player:FindFirstChild("leaderstats")
	local v = stats and stats:FindFirstChild("Points")
	if v and v:IsA("IntValue") then
		v.Value = points
	end
	tell(r.player, "Score", points)
end

local function addPoints(r: Rider, points: number)
	if phase == "Ride" and points > 0 then
		setPoints(r, r.points + math.floor(points))
	end
end

local function addCoins(r: Rider, coins: number)
	coins = math.min(coins, SledConfig.ROUND_COIN_CAP - r.coins)
	if coins <= 0 then
		return
	end
	r.coins += coins
	SledData.edit(r.player, function(rec)
		rec.coins += coins
	end)
end

-- The sled: a low-friction base (the only part that touches the snow), runners, a front curl and a seat. Two forces in
-- the base (Drive, Turn) are set by the rider's own screen every frame (Client/Sled/SledControls).
local function buildSled(player: Player, at: CFrame): (Model, BasePart, Seat)
	local tier, look = SledStore.ride(player)
	local color = if look.id == "Plain" then tier.color else look.color
	local material = if look.id == "Plain" then Enum.Material.Wood else look.material
	local m = Instance.new("Model")
	m.Name = "Sled_" .. player.UserId
	local base = Instance.new("Part")
	base.Name = "Base"
	base.Size = Vector3.new(4.6, 0.8, 7.6)
	base.CFrame = at
	base.Color = color
	base.Material = material
	base.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.02, 0, 100, 1)
	base.TopSurface = Enum.SurfaceType.Smooth
	base.BottomSurface = Enum.SurfaceType.Smooth
	base.Parent = m
	local function deco(name: string, size: Vector3, offset: CFrame, c: Color3, mat: Enum.Material?)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = at * offset
		p.Color = c
		p.Material = mat or material
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.Parent = m
		local w = Instance.new("WeldConstraint")
		w.Part0 = base
		w.Part1 = p
		w.Parent = p
	end
	for _, x in { -2.1, 2.1 } do
		deco("Runner", Vector3.new(0.4, 0.4, 8.4), CFrame.new(x, -0.55, -0.2), Color3.fromRGB(60, 60, 70), Enum.Material.Metal)
		deco("Curl", Vector3.new(0.4, 1.6, 0.4), CFrame.new(x, 0.1, -4.3) * CFrame.Angles(math.rad(-35), 0, 0), Color3.fromRGB(60, 60, 70), Enum.Material.Metal)
	end
	deco("Front", Vector3.new(4.6, 1.4, 0.6), CFrame.new(0, 0.6, -3.6) * CFrame.Angles(math.rad(-25), 0, 0), color)
	local seat = Instance.new("Seat")
	seat.Name = "Seat"
	seat.Size = Vector3.new(3, 0.4, 3)
	seat.CFrame = at * CFrame.new(0, 0.6, 1)
	seat.Transparency = 1
	seat.CanCollide = false
	seat.Massless = true
	seat.Parent = m
	local sw = Instance.new("WeldConstraint")
	sw.Part0 = base
	sw.Part1 = seat
	sw.Parent = seat
	local a = Instance.new("Attachment")
	a.Name = "Center"
	a.Parent = base
	local drive = Instance.new("VectorForce")
	drive.Name = "Drive"
	drive.Attachment0 = a
	drive.RelativeTo = Enum.ActuatorRelativeTo.World
	drive.ApplyAtCenterOfMass = true
	drive.Force = Vector3.zero
	drive.Parent = base
	local turn = Instance.new("Torque")
	turn.Name = "Turn"
	turn.Attachment0 = a
	turn.RelativeTo = Enum.ActuatorRelativeTo.World
	turn.Torque = Vector3.zero
	turn.Parent = base
	m.PrimaryPart = base
	m:SetAttribute("Owner", player.UserId)
	m:SetAttribute("MaxSpeed", SledConfig.MAX_SPEED + tier.speed)
	m:SetAttribute("Grip", SledConfig.GRIP * tier.grip)
	m:SetAttribute("Push", SledConfig.PUSH + tier.push)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m.Parent = sledsFolder
	pcall(function()
		m:AddPersistentPlayer(player)
	end)
	return m, base, seat
end

local function dropSled(r: Rider)
	local sled = r.sled
	r.sled, r.base, r.seat = nil, nil, nil
	if sled then
		task.delay(3, function()
			sled:Destroy()
		end)
	end
end

local function freeSlot(): CFrame
	local c = course :: SledMountain.Course
	local used: { [number]: boolean } = {}
	for _, r in riders do
		if r.base and r.mode == "Waiting" then
			for i, s in c.slots do
				if (s.Position - r.base.Position).Magnitude < 4 then
					used[i] = true
				end
			end
		end
	end
	local free = {}
	for i in c.slots do
		if not used[i] then
			table.insert(free, i)
		end
	end
	if #free == 0 then
		return c.slots[rng:NextInteger(1, #c.slots)] + Vector3.new(0, 6, 0)
	end
	return c.slots[free[rng:NextInteger(1, #free)]]
end

local function go(r: Rider)
	local base = r.base
	if not base then
		return
	end
	base.Anchored = false
	pcall(function()
		base:SetNetworkOwner(r.player)
	end)
	r.mode = "Riding"
	r.startedAt = os.clock()
	r.lastV = Vector3.zero
	r.lastT = os.clock()
	r.air, r.pitch, r.yaw, r.roll, r.groundT, r.upsideT, r.slowT = 0, 0, 0, 0, 0, 0, 0
	r.stuckTold = false
	r.style = 0
	r.player:SetAttribute("SledMode", "Riding")
	if not r.inRound and phase == "Ride" then
		r.inRound = true
		r.rounds += 1
		if r.rounds == 2 then
			SledAnalytics.step(r.player, "RoundTwo")
		end
	end
	SledAnalytics.step(r.player, "FirstRide")
end

-- Puts a fresh character on a fresh sled at the top: held in a Lobby, off at once in a Ride.
local function seat(r: Rider, character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root or not course then
		return
	end
	dropSled(r)
	local sled, base, seatPart = buildSled(r.player, freeSlot())
	base.Anchored = true
	r.sled, r.base, r.seat = sled, base, seatPart
	r.crash = nil
	r.ragdolled = nil
	r.mode = "Waiting"
	r.player:SetAttribute("SledMode", "Waiting")
	r.player:SetAttribute("SledName", sled.Name)
	humanoid.UseJumpPower = true
	humanoid.JumpPower = 0 -- jumping would leave the seat
	humanoid.BreakJointsOnDeath = false
	character:PivotTo(seatPart.CFrame * CFrame.new(0, 2.2, 0))
	task.defer(function()
		if seatPart.Parent and humanoid.Parent then
			seatPart:Sit(humanoid)
		end
	end)
	if phase == "Ride" then
		task.delay(0.8, function()
			if r.sled == sled and r.mode == "Waiting" and phase == "Ride" then
				go(r)
			end
		end)
	end
end

local function respawn(r: Rider)
	if r.player.Parent ~= Players then
		return
	end
	dropSled(r)
	r.crash = nil
	r.ragdolled = nil
	r.mode = "Off"
	r.player:SetAttribute("SledMode", "Off")
	task.spawn(function()
		r.player:LoadCharacter()
	end)
end
SledRounds.respawn = function(player: Player)
	local r = riders[player]
	if r then
		respawn(r)
	end
end

-- The body goes limp on the server (every screen sees the same loose joints). Avatar Joint Upgrade rigs loosen their
-- AnimationConstraints; classic rigs swap each Motor6D for a ball socket.
local function goLimp(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.RequiresNeck = false
		humanoid.BreakJointsOnDeath = false
		humanoid.PlatformStand = true
	end
	for _, d in character:GetDescendants() do
		if d:IsA("AnimationConstraint") then
			if d.Name == "Root" then
				d.MaxForce = math.max(d.MaxForce, 1e6)
			else
				d.IsKinematic = false
				d.MaxForce = 0
			end
		elseif d:IsA("Motor6D") and d.Name ~= "Root" and d.Name ~= "RootJoint" then
			local p0, p1 = d.Part0, d.Part1
			if p0 and p1 then
				local a0 = Instance.new("Attachment")
				a0.Name = "SledRag0"
				a0.CFrame = d.C0
				a0.Parent = p0
				local a1 = Instance.new("Attachment")
				a1.Name = "SledRag1"
				a1.CFrame = d.C1
				a1.Parent = p1
				local bs = Instance.new("BallSocketConstraint")
				bs.Name = "SledRag"
				bs.Attachment0 = a0
				bs.Attachment1 = a1
				bs.LimitsEnabled = true
				bs.UpperAngle = if d.Name == "Neck" then 40 else 75
				bs.TwistLimitsEnabled = true
				bs.TwistLowerAngle = -40
				bs.TwistUpperAngle = 40
				bs.Parent = p1
				d.Enabled = false
			end
		elseif d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" and SledBones.partOf(d.Name) then
			d.CanCollide = true
		end
	end
end

local function breakBones(r: Rider, part: string, count: number, crash: Crash): { string }
	local ids = SledBones.pick(part, count, crash.broken, rng)
	local t = os.clock() - crash.at
	for _, id in ids do
		crash.broken[id] = true
		crash.perPart[part] = (crash.perPart[part] or 0) + 1
		table.insert(crash.events, { id = id, t = t })
	end
	if #ids > 0 then
		tell(r.player, "Bone", { ids = ids, t = t })
	end
	return ids
end

local function report(r: Rider)
	local crash = r.crash
	if not crash or crash.reported then
		return
	end
	crash.reported = true
	local bones = #crash.events
	local worst, worstN = nil :: string?, 0
	for part, n in crash.perPart do
		if n > worstN then
			worst, worstN = part, n
		end
	end
	local newBones, unlocked = 0, {}
	local fxUsed = false
	SledData.edit(r.player, function(rec)
		local had: { [string]: boolean } = {}
		for part in crash.perPart do
			had[part] = SledBones.unlocked(rec.album, part)
		end
		for id in crash.broken do
			if not rec.album[id] then
				rec.album[id] = true
				newBones += 1
			end
		end
		for part in crash.perPart do
			if not had[part] and SledBones.unlocked(rec.album, part) then
				table.insert(unlocked, SledBones.byId[part].label) -- this crash completed the part
			end
		end
		rec.stats.crashes += 1
		rec.stats.bones += bones
		if rec.fx > 0 then
			rec.fx -= 1
			fxUsed = true
		end
	end)
	local bonePoints = bones * SledConfig.POINTS_PER_BONE
	local total = bonePoints + crash.chainPoints -- (style points were added as they were landed)
	addPoints(r, total)
	addCoins(r, bones * SledConfig.COINS_PER_BONE)
	local rec = SledData.get(r.player)
	local _, skin = SledStore.ride(r.player)
	local worstPart = worst and SledBones.byId[worst]
	tell(r.player, "Autopsy", {
		bones = crash.events,
		count = bones,
		total = SledBones.TOTAL,
		worst = if worstPart then worstPart.label .. ": " .. SledLines.severity(worstN) else "Nothing broken. Lucky!",
		cause = SledLines.cause(rng),
		impact = math.floor(crash.impact),
		hit = crash.hit,
		points = { bones = bonePoints, chain = crash.chainPoints, chains = crash.chain, style = r.style, total = total + r.style },
		coins = bones * SledConfig.COINS_PER_BONE,
		newBones = newBones,
		unlocked = unlocked,
		album = if rec then select(1, SledBones.albumCount(rec.album)) else 0,
		skin = skin.id,
		fx = fxUsed,
		respawnAt = now() + math.max(0, SledConfig.RESPAWN_MIN - (os.clock() - crash.at)),
	})
	SledAnalytics.step(r.player, "FirstReport")
	SledAnalytics.event(r.player, "BonesPerCrash", bones, tostring(workspace:GetAttribute("SledHill")))
	SledStore.push(r.player)
	if r.player:GetAttribute("SledHospitalSaved") then
		r.player:SetAttribute("SledHospitalSaved", nil)
		tell(r.player, "Toast", "HOSPITAL: all patched up!")
		task.delay(1.5, respawn, r)
	end
end

local function crashNow(r: Rider, impact: number, dv: Vector3, why: string)
	local base = r.base
	local character = r.player.Character
	if r.mode ~= "Riding" or not base or not character then
		return
	end
	impact = math.min(impact, SledConfig.IMPACT_CAP)
	r.mode = "Crashed"
	r.ragdolled = os.clock()
	r.player:SetAttribute("SledMode", "Crashed")
	local crash: Crash = {
		at = os.clock(),
		broken = {},
		events = {},
		perPart = {},
		lastBreak = {},
		lastVel = {},
		chain = 0,
		chainPoints = 0,
		impact = impact,
		hit = why,
		reported = false,
	}
	r.crash = crash
	local weld = r.seat and r.seat:FindFirstChild("SeatWeld")
	if weld then
		weld:Destroy()
	end
	goLimp(character)
	-- the first bones: the parts that met the obstacle first, by direction, more for a harder hit
	local localDv = base.CFrame:VectorToObjectSpace(dv)
	local parts = SledBones.partsForCrash(localDv, rng)
	local n = math.max(1, SledBones.countFor(impact, SledConfig.CRASH_DV * 0.8, SledConfig.BONES_PER_DV))
	local first = math.ceil(n / 2)
	breakBones(r, parts[1], first, crash)
	local left = n - first
	local k = 0
	while left > 0 and k < 12 do -- the rest round the other parts, one at a time
		local part = parts[(k % (#parts - 1)) + 2]
		k += 1
		if #breakBones(r, part, 1, crash) > 0 then
			left -= 1
		end
	end
	-- the body keeps most of the sled's speed (thrown off) and a hop up
	local launch = r.lastV * 0.75 + Vector3.new(0, 25 + impact * 0.15, 0)
	tell(r.player, "Crash", { launch = launch, at = now(), why = why })
	-- after the recording window: the report
	task.delay(SledConfig.RECORD_TIME, function()
		if r.crash == crash then
			report(r)
		end
	end)
	task.delay(SledConfig.RESPAWN_MAX, function()
		if r.crash == crash and r.mode == "Crashed" then
			respawn(r)
		end
	end)
	-- the cap of ragdolls: the oldest crashed body goes back on a sled
	local crashed = {}
	for _, o in riders do
		if o.mode == "Crashed" and o.ragdolled then
			table.insert(crashed, o)
		end
	end
	if #crashed > SledConfig.MAX_RAGDOLLS then
		table.sort(crashed, function(a, b)
			return (a.ragdolled :: number) < (b.ragdolled :: number)
		end)
		report(crashed[1])
		respawn(crashed[1])
	end
	dropSled(r)
end

-- What the sled hit (for the card): the nearest named obstacle in the direction it was going.
local function hitName(base: BasePart, v: Vector3): string
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { sledsFolder }
	for _, p in Players:GetPlayers() do
		if p.Character then
			params:AddToFilter(p.Character)
		end
	end
	local dir = if v.Magnitude > 1 then v.Unit * 14 else base.CFrame.LookVector * 14
	local hit = workspace:Raycast(base.Position, dir, params) or workspace:Raycast(base.Position, Vector3.new(0, -8, 0), params)
	if hit then
		local model = hit.Instance:FindFirstAncestorOfClass("Model")
		local name = if model and model.Name ~= "SledMountain" then model.Name else hit.Instance.Name
		return name
	end
	return "Air"
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

local function grounded(base: BasePart): boolean
	groundParams.FilterDescendantsInstances = { sledsFolder }
	for _, p in Players:GetPlayers() do
		if p.Character then
			groundParams:AddToFilter(p.Character)
		end
	end
	return workspace:Raycast(base.Position, Vector3.new(0, -4.5, 0), groundParams) ~= nil
end

local function styleLanding(r: Rider)
	local air = r.air
	local flips = math.floor(math.abs(r.pitch) / (2 * math.pi) + 0.15) + math.floor(math.abs(r.roll) / (2 * math.pi) + 0.15)
	local spins = math.floor(math.abs(r.yaw) / (2 * math.pi) + 0.15)
	r.air, r.pitch, r.yaw, r.roll = 0, 0, 0, 0
	if air < SledConfig.MIN_AIR and flips == 0 and spins == 0 then
		return
	end
	local points = 0
	local words = {}
	if flips > 0 then
		points += flips * SledConfig.FLIP_POINTS
		table.insert(words, if flips > 1 then string.format("FLIP x%d", flips) else "FLIP")
	end
	if spins > 0 then
		points += spins * SledConfig.SPIN_POINTS
		table.insert(words, string.format("%d SPIN", spins * 360))
	end
	if air >= SledConfig.MIN_AIR then
		points += math.floor(air * SledConfig.AIR_POINTS_PER_S)
		table.insert(words, string.format("AIR %.1fs", air))
	end
	-- landed clean: awarded a moment later unless the landing turns into a crash
	task.delay(0.35, function()
		if r.mode == "Riding" then
			addPoints(r, points)
			r.style += points
			tell(r.player, "Style", { text = table.concat(words, " + "), points = points })
		end
	end)
end

local function finish(r: Rider)
	r.mode = "Finished"
	r.player:SetAttribute("SledMode", "Finished")
	local points = SledConfig.FINISH_POINTS
	addPoints(r, points)
	addCoins(r, SledConfig.COINS_PER_FINISH)
	SledData.edit(r.player, function(rec)
		rec.stats.finishes += 1
	end)
	tell(r.player, "Finish", { points = points })
	task.delay(2.5, respawn, r)
end

local function step(dt: number)
	local c = course
	if not c then
		return
	end
	local t = os.clock()
	for _, r in riders do
		local base = r.base
		if r.mode == "Riding" and base and base.Parent then
			local v = base.AssemblyLinearVelocity
			local sdt = t - r.lastT
			local impulse = (v - r.lastV) + GRAVITY * sdt
			local speed = v.Magnitude
			if t - r.startedAt > 0.6 and sdt > 0 and sdt < 0.5 and impulse.Magnitude > SledConfig.CRASH_DV then
				crashNow(r, impulse.Magnitude, -impulse, hitName(base, r.lastV))
				continue
			end
			if base.Position.Y < c.killY then
				tell(r.player, "Toast", "Off the mountain!")
				respawn(r)
				continue
			end
			if base.Position.Z > c.finishZ + 20 then
				finish(r)
				continue
			end
			local humanoid = r.player.Character and r.player.Character:FindFirstChildOfClass("Humanoid")
			if humanoid and not humanoid.Sit and t - r.startedAt > 1.5 then
				crashNow(r, math.max(speed, SledConfig.CRASH_DV), r.lastV, "Fell off")
				continue
			end
			-- airtime and tricks
			local onGround = grounded(base)
			if onGround then
				r.groundT += sdt
				if r.groundT > 0.15 and (r.air > 0 or r.pitch ~= 0 or r.yaw ~= 0) then
					styleLanding(r)
				end
			else
				r.groundT = 0
				r.air += sdt
				local w = base.AssemblyAngularVelocity
				r.pitch += w:Dot(base.CFrame.RightVector) * sdt
				r.roll += w:Dot(base.CFrame.LookVector) * sdt
				r.yaw += w.Y * sdt
			end
			-- on its back
			if base.CFrame.UpVector.Y < -0.2 and (onGround or speed < 15) then
				r.upsideT += sdt
				if r.upsideT > SledConfig.UPSIDE_DOWN_TIME then
					crashNow(r, math.max(speed, SledConfig.CRASH_DV), r.lastV, "Upside down")
					continue
				end
			else
				r.upsideT = 0
			end
			-- stuck
			if speed < 4 then
				r.slowT += sdt
				if r.slowT > SledConfig.STUCK_TIME and not r.stuckTold then
					r.stuckTold = true
					tell(r.player, "Stuck", true)
				end
				if r.slowT > SledConfig.STUCK_TIME + 6 then
					crashNow(r, SledConfig.CRASH_DV, base.CFrame.LookVector * 20, "Bailed")
					continue
				end
			else
				r.slowT = 0
				if r.stuckTold then
					r.stuckTold = false
					tell(r.player, "Stuck", false)
				end
			end
			r.lastV = v
			r.lastT = t
		elseif r.mode == "Crashed" and r.crash and not r.crash.reported then
			-- every hard hit of a body part in the recording window breaks bones on that part
			local crash = r.crash :: Crash
			local character = r.player.Character
			if character and t - crash.at > 0.25 then
				for _, part in character:GetChildren() do
					if part:IsA("BasePart") then
						local id = SledBones.partOf(part.Name)
						if id and part.Name ~= "HumanoidRootPart" then
							local v = part.AssemblyLinearVelocity
							local last = crash.lastVel[part]
							crash.lastVel[part] = v
							if last and id then
								local hit = ((v - last) + GRAVITY * dt).Magnitude
								if hit > SledConfig.LIMB_BREAK_DV and t - (crash.lastBreak[id] or 0) > SledConfig.LIMB_GAP then
									crash.lastBreak[id] = t
									local n = SledBones.countFor(math.min(hit, SledConfig.IMPACT_CAP), SledConfig.LIMB_BREAK_DV, SledConfig.BONES_PER_DV)
									if #breakBones(r, id, n, crash) > 0 then
										crash.chain += 1
										crash.chainPoints += SledConfig.CHAIN_POINTS * crash.chain
										if crash.chain >= 2 then
											tell(r.player, "Style", { text = string.format("CHAIN CRASH x%d", crash.chain), points = SledConfig.CHAIN_POINTS * crash.chain })
										end
									end
								end
							end
						end
					end
				end
			end
		end
	end
end

-- Asked by the rider's screen (RIDE AGAIN, BAIL) or a Hospital purchase.
function SledRounds.again(player: Player)
	local r = riders[player]
	if not r or r.mode ~= "Crashed" or not r.crash then
		return
	end
	if os.clock() - r.crash.at >= SledConfig.RESPAWN_MIN then
		report(r)
		respawn(r)
	end
end

function SledRounds.bail(player: Player)
	local r = riders[player]
	if r and r.mode == "Riding" and r.slowT > SledConfig.STUCK_TIME - 0.5 and r.base then
		crashNow(r, SledConfig.CRASH_DV, r.base.CFrame.LookVector * 20, "Bailed")
	end
end

function SledRounds.hospital(player: Player): boolean
	local r = riders[player]
	if not r or r.mode ~= "Crashed" then
		return false
	end
	report(r)
	respawn(r)
	return true
end

function SledRounds.hello(player: Player)
	tell(player, "State", stateView())
	tell(player, "Board", SledDaily.top())
	local r = riders[player]
	if r then
		tell(player, "Score", r.points)
	end
end

local function podium()
	local list = {}
	for _, r in riders do
		if r.inRound then
			table.insert(list, r)
		end
	end
	table.sort(list, function(a, b)
		return a.points > b.points
	end)
	local top = {}
	for i = 1, math.min(3, #list) do
		table.insert(top, { userId = list[i].player.UserId, name = list[i].player.DisplayName, score = list[i].points })
	end
	for _, r in riders do
		if r.mode == "Crashed" then
			report(r)
		end
		if r.inRound then
			SledDaily.submit(r.player, r.points)
			SledData.edit(r.player, function(rec)
				rec.stats.rounds += 1
				rec.stats.best = math.max(rec.stats.best, r.points)
			end)
		end
	end
	all("Podium", { top = top, round = round })
end

local function setPhase(p: string, seconds: number)
	phase = p
	endsAt = now() + seconds
	workspace:SetAttribute("SledPhase", p)
	all("State", stateView())
end

local function loop()
	local emptyBefore = true
	while true do
		-- LOBBY
		if #Players:GetPlayers() == 0 then
			emptyBefore = true
			task.wait(1)
			continue
		end
		round += 1
		if course and SledConfig.DAILY_HILL and SledCourse.dayIndex() ~= course.day then
			course = SledMountain.build()
			SledDaily.refresh()
			SledDaily.draw(course and course.boardPart)
		end
		setPhase("Lobby", if emptyBefore then SledConfig.FIRST_LOBBY else SledConfig.LOBBY_TIME)
		emptyBefore = false
		for _, r in riders do
			r.inRound = false
			r.coins = 0
			setPoints(r, 0)
			if r.mode ~= "Waiting" then
				respawn(r)
			end
		end
		while now() < endsAt do
			task.wait(0.2)
		end
		-- RIDE
		setPhase("Ride", SledConfig.ROUND_TIME)
		for _, r in riders do
			if r.mode == "Waiting" then
				go(r)
			end
		end
		while now() < endsAt do
			task.wait(0.25)
			if #Players:GetPlayers() == 0 then
				break
			end
		end
		-- PODIUM
		setPhase("Podium", SledConfig.PODIUM_TIME)
		podium()
		while now() < endsAt do
			task.wait(0.25)
		end
	end
end

function SledRounds.start()
	sledsFolder = Instance.new("Folder")
	sledsFolder.Name = "Sleds"
	sledsFolder.Parent = workspace
	course = SledMountain.build()
	local function add(player: Player)
		local r: Rider = {
			player = player,
			mode = "Off",
			lastV = Vector3.zero,
			lastT = os.clock(),
			startedAt = 0,
			air = 0,
			pitch = 0,
			yaw = 0,
			roll = 0,
			groundT = 0,
			upsideT = 0,
			slowT = 0,
			stuckTold = false,
			style = 0,
			points = 0,
			coins = 0,
			rounds = 0,
			inRound = false,
		}
		riders[player] = r
		local stats = Instance.new("Folder")
		stats.Name = "leaderstats"
		local pts = Instance.new("IntValue")
		pts.Name = "Points"
		pts.Parent = stats
		stats.Parent = player
		player.CharacterAdded:Connect(function(character)
			if riders[player] ~= r then
				return
			end
			character:WaitForChild("HumanoidRootPart", 10)
			character:WaitForChild("Humanoid", 10)
			task.wait(0.2)
			if character.Parent then
				seat(r, character)
			end
		end)
		if player.Character then
			task.spawn(seat, r, player.Character)
		end
	end
	Players.PlayerAdded:Connect(add)
	for _, p in Players:GetPlayers() do
		add(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		local r = riders[p]
		if r then
			dropSled(r)
		end
		riders[p] = nil
	end)
	SledStore.hospital = SledRounds.hospital
	SledAnalytics.phaseOf = SledRounds.phaseOf
	RunService.Heartbeat:Connect(step)
	task.spawn(loop)
end

function SledRounds.course(): SledMountain.Course?
	return course
end

-- (tests) a crash without a sled hit
SledRounds._crashForTest = function(player: Player, impact: number)
	local r = riders[player]
	if r then
		crashNow(r, impact, Vector3.new(0, 0, impact), "Test")
	end
end

-- keep SledItems referenced for the type checker (tiers come in through SledStore.ride)
local _ = SledItems

return SledRounds
