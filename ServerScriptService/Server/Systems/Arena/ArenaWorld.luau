--!strict
-- RAGDOLL FIGHTS' map (ARENA_SPEC 6 and 9): the lab's world is put away for this server only (never deleted, never
-- saved), the terrain is cleared at run time, and our City block (OutdoorMaps "City") is built round the origin. On
-- top: the schoolyard court in the crossing with the ring (a red band, a white line, yellow lane dashes), a fence with
-- 4 gaps, benches, a hoop, a dressed Christmas tree; the lesson yard (a walled gym corner with a punching bag) up the
-- north street; the spawn at the court's south edge facing the ring. Every part is anchored; nothing is saved.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Systems = script.Parent.Parent
local OutdoorMaps = require(Systems:WaitForChild("OutdoorMaps")) :: any
local V3Assets = require(Systems:WaitForChild("V3Assets")) :: any
local Places = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Places")) :: any

local ArenaWorld = {}

export type Points = {
	center: Vector3,
	ground: number,
	spawn: CFrame,
	botSpawns: { CFrame },
	lessonSlots: { { player: CFrame, coach: CFrame } },
	lessonExit: CFrame,
	folder: Model,
}

local KEEP = { Terrain = true, Camera = true, ArenaWorld = true, ArenaBots = true }

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, collide: boolean?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.CanCollide = collide ~= false
	if collide == false then
		p.CanQuery = false
		p.CanTouch = false
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function moveOldWorld()
	local old = Instance.new("Folder")
	old.Name = "OldWorld"
	old.Parent = ServerStorage
	for _, child in workspace:GetChildren() do
		if not KEEP[child.Name] and not child:IsA("Terrain") and not child:IsA("Camera") and not Players:GetPlayerFromCharacter(child) then
			pcall(function()
				child.Parent = old
			end)
		end
	end
	pcall(function()
		workspace.Terrain:Clear()
	end)
end

local function winterLight()
	Lighting.ClockTime = 15.2
	Lighting.Brightness = 2.6
	Lighting.Ambient = Color3.fromRGB(110, 118, 135)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 160, 180)
	Lighting.EnvironmentDiffuseScale = 0.5
	Lighting.EnvironmentSpecularScale = 0.5
	Lighting.GlobalShadows = true
	for _, child in Lighting:GetChildren() do
		if child:IsA("Atmosphere") or child:IsA("ColorCorrectionEffect") or child:IsA("DepthOfFieldEffect") then
			child:Destroy()
		end
	end
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.3
	atmosphere.Offset = 0.15
	atmosphere.Color = Color3.fromRGB(205, 215, 235)
	atmosphere.Decay = Color3.fromRGB(140, 150, 180)
	atmosphere.Glare = 0.1
	atmosphere.Haze = 1.2
	atmosphere.Parent = Lighting
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "ArenaColor"
	cc.Saturation = 0.12
	cc.Contrast = 0.08
	cc.TintColor = Color3.fromRGB(248, 250, 255)
	cc.Parent = Lighting
end

local function groundAt(x: number, z: number, folder: Instance): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { folder }
	local hit = workspace:Raycast(Vector3.new(x, 80, z), Vector3.new(0, -200, 0), params)
	return if hit then hit.Position.Y else 0
end

-- The court ring (spec 9): a red band, a white line inside it, yellow dashes pointing in.
local function ring(m: Instance, c: Vector3)
	local disc = CFrame.new(c) * CFrame.Angles(0, 0, math.rad(90))
	part(m, "RingRed", Vector3.new(0.12, 40, 40), disc + Vector3.new(0, 0.06, 0), Color3.fromHex("E23B3B"), Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
	part(m, "RingWhite", Vector3.new(0.14, 35.2, 35.2), disc + Vector3.new(0, 0.07, 0), Color3.fromHex("F2EEE3"), Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
	part(m, "RingFloor", Vector3.new(0.16, 34, 34), disc + Vector3.new(0, 0.08, 0), Color3.fromRGB(58, 62, 70), Enum.Material.Asphalt, false, Enum.PartType.Cylinder)
	part(m, "RingLogo", Vector3.new(0.18, 6, 6), disc + Vector3.new(0, 0.09, 0), Color3.fromHex("4FE3FF"), Enum.Material.Neon, false, Enum.PartType.Cylinder).Transparency = 0.55
	for i = 0, 7 do
		local a = math.rad(i * 45)
		local dir = Vector3.new(math.sin(a), 0, math.cos(a))
		for k = 0, 2 do
			local at = c + dir * (23 + k * 4) + Vector3.new(0, 0.06, 0)
			part(m, "LaneDash", Vector3.new(0.8, 0.1, 2.4), CFrame.lookAt(at, at + dir), Color3.fromHex("FFC83D"), Enum.Material.SmoothPlastic, false)
		end
	end
end

-- The owner-approved Creator Store models (master spec 1.2), kept in ServerStorage.ArenaAssets under the keys of
-- ArenaTuning.WORLD_ASSETS. A clone is anchored, its scripts removed (props only), scaled so its largest side (or its
-- height with `byHeight`) is `size`, and stood on `cf`'s point. Returns nil when the asset is missing (the old
-- procedural piece is the fallback). `sub` picks one child (the Boxing Ring's "Main Ring").
function ArenaWorld.asset(key: string, parent: Instance, cf: CFrame, size: number, byHeight: boolean?, sub: string?, collide: boolean?): Model?
	local store = ServerStorage:FindFirstChild("ArenaAssets")
	local src = store and store:FindFirstChild(key)
	if src and sub then
		src = src:FindFirstChild(sub, true)
	end
	if not src then
		return nil
	end
	local m = Instance.new("Model")
	m.Name = key
	if src:IsA("Model") then
		for _, c in src:GetChildren() do
			c:Clone().Parent = m
		end
	elseif src:IsA("BasePart") then
		src:Clone().Parent = m
	else
		for _, c in src:GetChildren() do
			c:Clone().Parent = m
		end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BaseScript") or d:IsA("ClickDetector") or d:IsA("ProximityPrompt") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			if collide == false then
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
	end
	local ok, _, bb = pcall(function()
		return m:GetBoundingBox()
	end)
	if not ok or not bb then
		m:Destroy()
		return nil
	end
	local now = if byHeight then bb.Y else math.max(bb.X, bb.Y, bb.Z)
	if now > 0.01 then
		pcall(function()
			m:ScaleTo(size / now)
		end)
	end
	m.Parent = parent
	-- stand it on the point: the bounding box's bottom on cf's position
	local bcf, bsize = m:GetBoundingBox()
	local pivot = m:GetPivot()
	local lift = (pivot.Position.Y - (bcf.Position.Y - bsize.Y / 2))
	m:PivotTo(cf + Vector3.new(0, lift, 0))
	return m
end

local function hoop(m: Instance, at: Vector3, facing: Vector3)
	local cf = CFrame.lookAt(at, at + facing)
	-- (the approved Basketball hoop asset first)
	if ArenaWorld.asset("Hoop", m, cf, 16, true) then
		return
	end
	part(m, "HoopPole", Vector3.new(0.8, 14, 0.8), cf * CFrame.new(0, 7, 0), Color3.fromRGB(70, 74, 82), Enum.Material.Metal)
	part(m, "HoopBoard", Vector3.new(7, 4.4, 0.3), cf * CFrame.new(0, 13.5, -0.9), Color3.fromRGB(240, 240, 240), Enum.Material.SmoothPlastic)
	part(m, "HoopSquare", Vector3.new(2.6, 2, 0.32), cf * CFrame.new(0, 13, -0.92), Color3.fromHex("E23B3B"), Enum.Material.SmoothPlastic, false).Transparency = 0.2
	local rimCentre = cf * CFrame.new(0, 12.2, -2.6)
	for i = 0, 9 do
		local a = math.rad(i * 36)
		part(m, "Rim", Vector3.new(0.18, 0.18, 0.95), rimCentre * CFrame.Angles(0, a, 0) * CFrame.new(1.4, 0, 0), Color3.fromRGB(255, 120, 30), Enum.Material.Metal, false)
	end
end

local function xmasTree(m: Instance, at: Vector3)
	-- (the approved Christmas Tree asset first, then the pack's pine)
	local tree = ArenaWorld.asset("XmasTree", m, CFrame.new(at), 24, true) or V3Assets.place("TreePine", m, CFrame.new(at), { height = 24, collide = true })
	local rng = Random.new(7)
	local colours = { Color3.fromHex("FF3B3B"), Color3.fromHex("FFC83D"), Color3.fromHex("4FE3FF"), Color3.fromRGB(80, 255, 120) }
	for i = 1, 34 do
		local h = rng:NextNumber(3, 20)
		local r = (24 - h) * 0.33 + 0.6
		local a = rng:NextNumber(0, math.pi * 2)
		local ball = part(m, "Light", Vector3.one * 0.7, CFrame.new(at + Vector3.new(math.cos(a) * r, h, math.sin(a) * r)), colours[(i % 4) + 1], Enum.Material.Neon, false, Enum.PartType.Ball)
		ball.CastShadow = false
	end
	local star = part(m, "Star", Vector3.new(1.6, 1.6, 0.4), CFrame.new(at + Vector3.new(0, 25, 0)) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromHex("FFC83D"), Enum.Material.Neon, false)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromHex("FFC83D")
	light.Range = 18
	light.Brightness = 2
	light.Parent = star
	if not tree then
		-- (no pine in the pack: a cone of green parts)
		for i = 0, 4 do
			local w = 14 - i * 2.6
			part(m, "TreeTier", Vector3.new(w, 4.5, w), CFrame.new(at + Vector3.new(0, 3 + i * 4.2, 0)) * CFrame.Angles(0, math.rad(i * 20), 0), Color3.fromRGB(30, 90, 50), Enum.Material.Grass)
		end
	end
end

local function fenceRun(m: Instance, a: Vector3, b: Vector3)
	local d = b - a
	local len = d.Magnitude
	local n = math.max(1, math.floor(len / 12 + 0.5))
	for i = 0, n - 1 do
		local p = a + d * ((i + 0.5) / n)
		local placed = V3Assets.place("Fence", m, CFrame.new(p) * CFrame.Angles(0, math.atan2(-d.Z, d.X), 0), { size = len / n, collide = true })
		if not placed then
			part(m, "Fence", Vector3.new(0.3, 7, len / n), CFrame.lookAt(p + Vector3.new(0, 3.5, 0), p + Vector3.new(0, 3.5, 0) + d.Unit), Color3.fromRGB(150, 155, 160), Enum.Material.DiamondPlate).Transparency = 0.4
		end
	end
end

local function lessonYard(m: Instance, c: Vector3): ({ { player: CFrame, coach: CFrame } }, CFrame)
	local W, D = 76, 52
	part(m, "YardFloor", Vector3.new(W, 0.3, D), CFrame.new(c + Vector3.new(0, 0.15, 0)), Color3.fromRGB(120, 60, 50), Enum.Material.Rubber)
	for i = -1, 1, 2 do
		part(m, "YardStripe", Vector3.new(W - 4, 0.32, 0.5), CFrame.new(c + Vector3.new(0, 0.16, i * (D / 2 - 3))), Color3.fromHex("F2EEE3"), Enum.Material.SmoothPlastic, false)
	end
	-- walls: invisible, all round (the students stay in until CLASS OVER moves them), a fence to see
	for _, w in {
		{ Vector3.new(W + 2, 14, 2), Vector3.new(0, 7, -D / 2 - 1) },
		{ Vector3.new(W + 2, 14, 2), Vector3.new(0, 7, D / 2 + 1) },
		{ Vector3.new(2, 14, D), Vector3.new(-W / 2 - 1, 7, 0) },
		{ Vector3.new(2, 14, D), Vector3.new(W / 2 + 1, 7, 0) },
	} do
		local wall = part(m, "YardWall", w[1], CFrame.new(c + w[2]), Color3.new(1, 1, 1))
		wall.Transparency = 1
	end
	fenceRun(m, c + Vector3.new(-W / 2, 0, -D / 2), c + Vector3.new(W / 2, 0, -D / 2))
	fenceRun(m, c + Vector3.new(-W / 2, 0, D / 2), c + Vector3.new(W / 2, 0, D / 2))
	fenceRun(m, c + Vector3.new(-W / 2, 0, -D / 2), c + Vector3.new(-W / 2, 0, D / 2))
	fenceRun(m, c + Vector3.new(W / 2, 0, -D / 2), c + Vector3.new(W / 2, 0, D / 2))
	-- the punching bag on its stand, and a sign
	local bagAt = c + Vector3.new(W / 2 - 6, 0, -D / 2 + 6)
	-- (the approved Punching Bag asset first)
	if not ArenaWorld.asset("Bag", m, CFrame.new(bagAt), 11, true) then
		part(m, "BagStand", Vector3.new(0.6, 12, 0.6), CFrame.new(bagAt + Vector3.new(-2.5, 6, 0)), Color3.fromRGB(60, 60, 66), Enum.Material.Metal)
		part(m, "BagArm", Vector3.new(3.2, 0.5, 0.5), CFrame.new(bagAt + Vector3.new(-1, 11.8, 0)), Color3.fromRGB(60, 60, 66), Enum.Material.Metal)
		part(m, "Bag", Vector3.new(5, 2.2, 2.2), CFrame.new(bagAt + Vector3.new(0, 7.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromHex("E23B3B"), Enum.Material.Leather, true, Enum.PartType.Cylinder)
	end
	local sign = part(m, "YardSign", Vector3.new(26, 5, 0.4), CFrame.new(c + Vector3.new(0, 11, -D / 2 - 2)), Color3.fromHex("14161C"), Enum.Material.SmoothPlastic)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.PixelsPerStud = 30
	gui.Parent = sign
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "\u{1F9B4} COACH BONES' GYM"
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.fromHex("FFC83D")
	label.Parent = gui
	local slots = {}
	for i, x in { -27, -9, 9, 27 } do
		local p = c + Vector3.new(x, 3, 10)
		local q = c + Vector3.new(x, 3, -2)
		slots[i] = { player = CFrame.lookAt(p, q), coach = CFrame.lookAt(q, p) }
	end
	return slots, CFrame.new(c + Vector3.new(0, 3, D / 2 + 10))
end

function ArenaWorld.build(): Points
	moveOldWorld()
	winterLight()
	local place = Places.byId and Places.byId.City
	local m = Instance.new("Model")
	m.Name = "ArenaWorld"
	local c = Vector3.zero
	if place then
		local ok, err = pcall(OutdoorMaps.build, m, place, c)
		if not ok then
			warn("[ArenaWorld] City did not build: " .. tostring(err))
		end
	end
	if not m:FindFirstChild("Floor") then
		-- (no City: a plain concrete block so the fight still has a floor)
		local f = part(m, "Floor", Vector3.new(440, 8, 440), CFrame.new(0, -4, 0), Color3.fromRGB(150, 150, 154), Enum.Material.Concrete)
		f:SetAttribute("Floor", true)
	end
	-- (the City's launch pads and arrival pad are lab toys: not on the block)
	for _, d in m:GetChildren() do
		if d.Name == "Launcher" or d.Name == "LauncherRim" or d.Name == "Arrival" then
			d:Destroy()
		end
	end
	-- the City's cars, cones and barriers out of the court and the lesson yard (the ground pieces stay)
	local GROUND = { Floor = true, Street = true, Sidewalk = true, Curb = true, YellowLine = true, LaneDash = true, Road_Intersection_01_A = true, WallN = true, WallS = true, WallE = true, WallW = true }
	for _, d in m:GetChildren() do
		if not GROUND[d.Name] then
			local pos = if d:IsA("Model") then d:GetPivot().Position elseif d:IsA("BasePart") then d.Position else nil
			if pos and ((math.abs(pos.X) < 56 and math.abs(pos.Z) < 56) or (math.abs(pos.X) < 42 and pos.Z < -118 and pos.Z > -182)) then
				d:Destroy()
			end
		end
	end
	m.Parent = workspace
	local g = groundAt(0, 0, m)
	local centre = Vector3.new(0, g, 0)
	-- the court: asphalt, painted squares, the ring
	local court = Instance.new("Model")
	court.Name = "Court"
	court.Parent = m
	part(court, "CourtFloor", Vector3.new(100, 0.2, 100), CFrame.new(centre + Vector3.new(0, 0.1, 0)), Color3.fromRGB(64, 68, 78), Enum.Material.Asphalt)
	for i, cfg in { { -36, -36, "4FE3FF" }, { 36, -36, "FFC83D" }, { -36, 36, "8A4FFF" }, { 36, 36, "3A7D44" } } do
		part(court, "Paint" .. i, Vector3.new(14, 0.22, 14), CFrame.new(centre + Vector3.new(cfg[1], 0.12, cfg[2])), Color3.fromHex(cfg[3]), Enum.Material.SmoothPlastic, false).Transparency = 0.25
	end
	ring(court, centre + Vector3.new(0, 0.2, 0))
	local H = 50
	local GAP = 14
	for _, side in { { Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1) }, { Vector3.new(1, 0, 0), Vector3.new(0, 0, 1) }, { Vector3.new(0, 0, -1), Vector3.new(1, 0, 0) }, { Vector3.new(0, 0, 1), Vector3.new(1, 0, 0) } } do
		local out, along = side[1] * H, side[2]
		fenceRun(court, centre + out - along * H, centre + out - along * GAP)
		fenceRun(court, centre + out + along * GAP, centre + out + along * H)
	end
	for _, b in { { -27, -14, 90 }, { 27, 14, -90 }, { -14, 27, 0 }, { 14, -27, 180 } } do
		local at = CFrame.new(centre + Vector3.new(b[1], 0, b[2])) * CFrame.Angles(0, math.rad(b[3]), 0)
		-- (the approved Park Bench first, then the pack's) and a trash can beside each
		if not ArenaWorld.asset("Bench", court, at, 8) then
			V3Assets.place("ParkBench", court, at, { size = 8, collide = true })
		end
		ArenaWorld.asset("TrashCan", court, at * CFrame.new(5.5, 0, 0), 3.6, true)
	end
	hoop(court, centre + Vector3.new(0, 0, -H + 3), Vector3.new(0, 0, 1))
	xmasTree(court, centre + Vector3.new(36, 0.2, -36))
	-- street lamps at the court's four outer corners, the Christmas lights along the north fence, a bus stop and
	-- parked cars on the south street behind the spawn (all approved assets; skipped if missing)
	for _, k in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local at = centre + Vector3.new(k[1] * (H + 4), 0, k[2] * (H + 4))
		ArenaWorld.asset("Lamp", m, CFrame.lookAt(at, Vector3.new(centre.X, at.Y, centre.Z)), 18, true)
	end
	ArenaWorld.asset("Lights", m, CFrame.new(centre + Vector3.new(-26, 0, -H - 3)), 20, true, nil, false)
	ArenaWorld.asset("Lights", m, CFrame.new(centre + Vector3.new(26, 0, -H - 3)), 20, true, nil, false)
	ArenaWorld.asset("BusStop", m, CFrame.lookAt(centre + Vector3.new(34, 0, H + 10), centre), 8.5, true)
	local cars = ServerStorage:FindFirstChild("ArenaAssets") and (ServerStorage :: any).ArenaAssets:FindFirstChild("Cars")
	if cars then
		-- two cars and a bus from the pack, parked along the south street
		local pack = cars:FindFirstChildWhichIsA("Model") or cars
		local picks, n = {}, 0
		for _, v in pack:GetChildren() do
			if v:IsA("BasePart") and n < 3 then
				n += 1
				picks[n] = v
			end
		end
		for i, v in picks do
			local c2 = v:Clone()
			c2.Anchored = true
			local x = -40 + (i - 1) * 24
			c2.CFrame = CFrame.new(centre + Vector3.new(x, c2.Size.Y / 2, H + 22)) * CFrame.Angles(0, 0, 0)
			c2.Parent = m
		end
	end
	-- snow piles round the court's edge (kid-friendly winter): the approved Snow Pile mesh, small
	local rng = Random.new(11)
	for i = 1, 18 do
		local a = i / 18 * math.pi * 2
		local r = H + rng:NextNumber(2, 6)
		local s = rng:NextNumber(3, 6)
		local at = CFrame.new(centre + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)) * CFrame.Angles(0, a, 0)
		local pile = ArenaWorld.asset("SnowPile", m, at, s * 1.6, false, nil, false)
		if not pile then
			part(m, "SnowPile", Vector3.new(s * 1.6, s * 0.7, s * 1.3), at + Vector3.new(0, 0.1, 0), Color3.fromRGB(245, 248, 255), Enum.Material.Snow, false, Enum.PartType.Ball)
		end
	end
	-- the lesson yard up the north street
	local yc = Vector3.new(0, groundAt(0, -150, m), -150)
	local yard = Instance.new("Model")
	yard.Name = "LessonYard"
	yard.Parent = m
	local slots, exit = lessonYard(yard, yc)
	-- spawn and bot spawns
	local spawnAt = centre + Vector3.new(0, 3, 40)
	local sp = Instance.new("SpawnLocation")
	sp.Name = "ArenaSpawn"
	sp.Anchored = true
	sp.Neutral = true
	sp.Duration = 0
	sp.Size = Vector3.new(6, 0.2, 6)
	sp.CFrame = CFrame.new(centre + Vector3.new(0, 0.3, 40))
	sp.Transparency = 1
	sp.CanCollide = false
	sp.Parent = m
	local bots = {}
	for i = 0, 5 do
		local a = math.rad(i * 60 + 30)
		local p = centre + Vector3.new(math.sin(a) * 30, 3, math.cos(a) * 30)
		bots[i + 1] = CFrame.lookAt(p, centre + Vector3.new(0, 3, 0))
	end
	return {
		center = centre,
		ground = g,
		spawn = CFrame.lookAt(spawnAt, centre + Vector3.new(0, 3, 0)),
		botSpawns = bots,
		lessonSlots = slots,
		lessonExit = CFrame.lookAt(exit.Position + Vector3.new(0, 0, 150 - 40), centre + Vector3.new(0, 3, 0)),
		folder = m,
	}
end

return ArenaWorld
