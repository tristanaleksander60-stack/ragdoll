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
local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning")) :: any

local ArenaWorld = {}

export type Points = {
	center: Vector3,
	ground: number,
	spawn: CFrame,
	spawnPoints: { CFrame }, -- (CITY V2) the basketball court's spawn spots; empty = `spawn` plus a random offset
	spreadPoints: { CFrame }, -- (2 Dec night) spawn spots spread over the streets round the plaza; empty = spawnPoints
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

-- The winter light (owner 2 Dec, the SQUARE UP reference: bright, cinematic, cool; distant blocks fade blue-grey,
-- the fight stays sharp). One Atmosphere, a soft colour grade, a little bloom, no blur or depth of field, no sun rays.
local function winterLight()
	pcall(function()
		(Lighting :: any).LightingStyle = Enum.LightingStyle.Realistic
	end)
	Lighting.ClockTime = 13.3
	Lighting.Brightness = 2.1
	Lighting.ExposureCompensation = -0.15
	Lighting.GlobalShadows = true
	pcall(function()
		Lighting.ShadowSoftness = 0.7
	end)
	Lighting.Ambient = Color3.fromRGB(140, 153, 172)
	Lighting.OutdoorAmbient = Color3.fromRGB(158, 174, 193)
	Lighting.EnvironmentDiffuseScale = 0.8
	Lighting.EnvironmentSpecularScale = 0.15
	for _, child in Lighting:GetChildren() do
		if child:IsA("Atmosphere") or child:IsA("ColorCorrectionEffect") or child:IsA("DepthOfFieldEffect") or child:IsA("BlurEffect") or child:IsA("BloomEffect") or child:IsA("SunRaysEffect") then
			child:Destroy()
		end
	end
	local atmosphere = Instance.new("Atmosphere")
	-- (2 Dec, owner: match SQUARE UP's winter look) a thick pale winter haze: the near street crisp, the far blocks
	-- melting into a white-grey sky
	atmosphere.Density = 0.5
	atmosphere.Offset = 0.05
	atmosphere.Color = Color3.fromRGB(206, 213, 223)
	atmosphere.Decay = Color3.fromRGB(180, 190, 206)
	atmosphere.Glare = 0
	atmosphere.Haze = 2.8
	atmosphere.Parent = Lighting
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "ArenaColor"
	cc.Brightness = 0.02
	cc.Contrast = 0.1 -- (2 Dec night polish: a little more punch and colour on phone screens)
	cc.Saturation = 0.08
	cc.TintColor = Color3.fromRGB(242, 247, 255)
	cc.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "ArenaBloom"
	bloom.Intensity = 0.12
	bloom.Size = 18
	bloom.Threshold = 1.2
	bloom.Parent = Lighting
	-- a bright winter sky (Roblox's own clear sky, a pale sun) and a light cloud cover
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if not sky then
		local s = Instance.new("Sky")
		s.Name = "ArenaSky"
		s.Parent = Lighting
		sky = s
	end
	local sk = sky :: Sky
	sk.SunAngularSize = 14
	sk.MoonAngularSize = 8
	sk.StarCount = 0
	sk.CelestialBodiesShown = true
	pcall(function()
		local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
		clouds.Cover = 0.5
		clouds.Density = 0.55
		clouds.Color = Color3.fromRGB(240, 244, 250)
		clouds.Parent = workspace.Terrain
	end)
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
	-- (owner 2 Dec: refined borders, a thin dark edge round the red band; the cyan centre mark small and quiet)
	part(m, "RingEdge", Vector3.new(0.1, 40.8, 40.8), disc + Vector3.new(0, 0.05, 0), Color3.fromRGB(32, 34, 40), Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
	part(m, "RingRed", Vector3.new(0.12, 40, 40), disc + Vector3.new(0, 0.06, 0), Color3.fromHex("D8353A"), Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
	part(m, "RingWhite", Vector3.new(0.14, 35.6, 35.6), disc + Vector3.new(0, 0.07, 0), Color3.fromHex("F2EEE3"), Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
	part(m, "RingFloor", Vector3.new(0.16, 34.6, 34.6), disc + Vector3.new(0, 0.08, 0), Color3.fromRGB(58, 62, 70), Enum.Material.Asphalt, false, Enum.PartType.Cylinder)
	part(m, "RingLogo", Vector3.new(0.18, 3, 3), disc + Vector3.new(0, 0.09, 0), Color3.fromHex("4FE3FF"), Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder).Transparency = 0.7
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
	-- (8 Dec, owner: "make it so you can claim your gift at the Christmas tree", T.TREE_GIFT) a pile of presents
	-- in front of the tree with a prompt: it opens today's advent door (ArenaShop.advent, the same as DAILY's button).
	-- Each player's own screen writes DEC <day> and CLAIM! or NEXT IN over it (Client/Arena/ArenaTreeGift).
	local tg = (T :: any).TREE_GIFT
	if tg then
		local front = at + Vector3.new(-7, 0, 7)
		local boxes = {
			{ Vector3.new(2.6, 2.2, 2.6), Vector3.new(0, 1.1, 0), Color3.fromHex("2B5BD7"), Color3.fromHex("FFFFFF") },
			{ Vector3.new(2, 1.6, 2), Vector3.new(2.6, 0.8, 0.8), Color3.fromHex("E23B3B"), Color3.fromHex("FFC83D") },
			{ Vector3.new(1.6, 2.6, 1.6), Vector3.new(-2.3, 1.3, 1), Color3.fromHex("1E8C4E"), Color3.fromHex("FF3B3B") },
			{ Vector3.new(1.4, 1.2, 1.4), Vector3.new(0.6, 2.8, 0.3), Color3.fromHex("F2EEE3"), Color3.fromHex("E23B3B") },
		}
		for i, b in boxes do
			local cf = CFrame.new(front + b[2]) * CFrame.Angles(0, math.rad(i * 23), 0)
			part(m, "Present", b[1], cf, b[3], Enum.Material.SmoothPlastic, true)
			part(m, "Ribbon", Vector3.new(b[1].X + 0.05, b[1].Y + 0.05, b[1].Z * 0.2), cf, b[4], Enum.Material.SmoothPlastic, false)
			part(m, "Ribbon", Vector3.new(b[1].X * 0.2, b[1].Y + 0.05, b[1].Z + 0.05), cf, b[4], Enum.Material.SmoothPlastic, false)
		end
		local anchor = part(m, "AdventGift", Vector3.new(3, 3, 3), CFrame.new(front + Vector3.new(0, 1.5, 0)), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, false)
		anchor.Transparency = 1
		local pp = Instance.new("ProximityPrompt")
		pp.ActionText = tg.prompt
		pp.ObjectText = "GIFT"
		pp.HoldDuration = tg.hold
		pp.MaxActivationDistance = tg.reach
		pp.RequiresLineOfSight = false
		pp.Parent = anchor
		game:GetService("CollectionService"):AddTag(anchor, "TreeGift")
	end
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

------------------------------------------------------------------------------------------------
-- CITY V2 (owner 2 Dec: "a real Brooklyn neighbourhood, not a parking lot"; ArenaTuning.CITY_V2). A street grid round
-- the fighting plaza, built from the owner-picked Creator Store kits in ServerStorage.ArenaAssets (CityKit prefab
-- buildings, the brick School, the NYC Brownstone, PropsPack street furniture, ForestPack trees) plus our own anchored
-- roads, curbs, lines and crosswalks. Layout (studs from the plaza centre):
--   plaza +-60 (the court +-50 inside) · sidewalk +-60..72 · streets +-72..112 (N/S streets run x -400..400, the
--   avenues x +-92 run z -250..330) · outer sidewalks 12 · building blocks beyond · the school street z -210..-250
--   with the High School behind it (its front at z -262) · the lesson yard at z -170 between them · the park and
--   basketball court south of the plaza · two rows of background towers fading into the Atmosphere.
-- Every piece is anchored, scripts are removed from clones, small props do not collide with players' feet badly
-- (benches/bins collide; lamps and signs are thin), nothing is placed inside the court.

local ROAD_Y = 0 -- the asphalt top; sidewalks and the plaza sit CURB higher
local CURB = 0.6
-- (2 Dec slam fix) every walkable ground piece reaches this far DOWN under its top: a slammed ragdoll is driven into
-- the ground at SLAM_DOWN studs/s, and the old 0.2-0.6 stud plates let its limbs pass through onto the snow floor
-- below ("half under the ground" until the get-up). The tops are unchanged; only the hidden depth grows.
local DEEP = 4
local ASPHALT = Color3.fromRGB(46, 48, 54)
local WALK = Color3.fromRGB(176, 178, 182)
local SNOW = Color3.fromRGB(236, 241, 248)
local YELLOW = Color3.fromRGB(236, 190, 60)
local WHITE = Color3.fromRGB(235, 236, 238)

local function slab(m: Instance, name: string, x0: number, z0: number, x1: number, z1: number, top: number, th: number, color: Color3, mat: Enum.Material, collide: boolean?): Part
	local sx, sz = math.abs(x1 - x0), math.abs(z1 - z0)
	return part(m, name, Vector3.new(sx, th, sz), CFrame.new((x0 + x1) / 2, top - th / 2, (z0 + z1) / 2), color, mat, collide)
end

-- A clone of an asset (an Instance), no scale, its front turned to `facing`, its bounding-box bottom on `pos`.
-- front: "-Z" (CityKit prefabs), "-X" (the Brownstone), "+Z" (the School). Returns the model.
local function prefab(src: Instance?, parent: Instance, pos: Vector3, facing: Vector3, front: string, scale: number?): Model?
	if not src then
		return nil
	end
	local mdl = Instance.new("Model")
	mdl.Name = src.Name
	for _, c in (if src:IsA("BasePart") then { src } else src:GetChildren()) do
		c:Clone().Parent = mdl
	end
	for _, d in mdl:GetDescendants() do
		if d:IsA("BaseScript") or d:IsA("ClickDetector") or d:IsA("ProximityPrompt") or d:IsA("Sound") or d:IsA("Seat") then
			if d:IsA("Seat") then
				d.Disabled = true
			else
				d:Destroy()
			end
		elseif d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	if scale and scale ~= 1 then
		pcall(function()
			mdl:ScaleTo(scale)
		end)
	end
	local f = Vector3.new(facing.X, 0, facing.Z).Unit
	local look = if front == "-Z" then f elseif front == "+Z" then -f else (CFrame.Angles(0, -math.pi / 2, 0) * f)
	mdl.Parent = parent
	-- The fronts were found in the SOURCE model's own frame (its bounding box's orientation), so turn in that frame:
	-- measure the clone's parts in it (after any scaling), then move the whole clone rigidly so that frame's -Z points
	-- along `look`, the box's centre stands over pos and its bottom sits on pos.Y.
	local srcRot = if src:IsA("Model") then (select(1, src:GetBoundingBox()) :: CFrame).Rotation else CFrame.identity
	local mn, mx = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, d in mdl:GetDescendants() do
		if d:IsA("BasePart") then
			local half = d.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local p = srcRot:PointToObjectSpace(d.CFrame:PointToWorldSpace(half * Vector3.new(sx, sy, sz)))
						mn = mn:Min(p)
						mx = mx:Max(p)
					end
				end
			end
		end
	end
	if mn.X == math.huge then
		return mdl
	end
	local box = srcRot + srcRot:PointToWorldSpace((mn + mx) / 2) -- the box frame, centred
	local size = mx - mn
	local centre = pos + Vector3.new(0, size.Y / 2, 0)
	local target = CFrame.lookAt(centre, centre + look)
	mdl:PivotTo(target * box:ToObjectSpace(mdl:GetPivot()))
	return mdl
end

-- matte snow on the top of a model's box (roofs, cars, benches): one thin non-colliding slab
local function snowCap(m: Instance, mdl: Model?, inset: number?)
	if not mdl then
		return
	end
	local cf, size = mdl:GetBoundingBox()
	local i = inset or 0.15
	local p = part(m, "RoofSnow", Vector3.new(size.X * (1 - i), 0.5, size.Z * (1 - i)), cf * CFrame.new(0, size.Y / 2 + 0.2, 0), SNOW, Enum.Material.Snow, false)
	p.CastShadow = false
end

local function kit(path: string): Instance?
	local node: Instance? = ServerStorage:FindFirstChild("ArenaAssets")
	for name in string.gmatch(path, "[^/]+") do
		node = node and node:FindFirstChild(name)
	end
	return node
end

-- a street-name / traffic sign: a grey pole and a plate with text on both faces
local function sign(m: Instance, at: Vector3, facing: Vector3, words: string, color: Color3)
	part(m, "SignPole", Vector3.new(0.3, 10, 0.3), CFrame.new(at + Vector3.new(0, 5, 0)), Color3.fromRGB(120, 124, 130), Enum.Material.Metal, false)
	local plate = part(m, "SignPlate", Vector3.new(4.6, 1, 0.15), CFrame.lookAt(at + Vector3.new(0, 9.6, 0), at + Vector3.new(0, 9.6, 0) + facing), color, Enum.Material.SmoothPlastic, false)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local g = Instance.new("SurfaceGui")
		g.Face = face
		g.PixelsPerStud = 40
		g.LightInfluence = 0.6
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.GothamBold
		l.TextScaled = true
		l.TextColor3 = Color3.new(1, 1, 1)
		l.Text = words
		l.Parent = g
		g.Parent = plate
	end
end

-- one straight street from a to b (centre line), `w` wide: asphalt, a double yellow centre, white edge lines,
-- curbs and sidewalks either side (with snow along the building side and grey slush in the gutter).
-- `cuts`: the centres of crossing streets; the lines, curbs and sidewalks stop `cutHalf` studs either side of each,
-- so no curb runs across an intersection (2 Dec map polish: the curbs and lines used to cut through the crossings)
local function street(m: Instance, a: Vector3, b: Vector3, w: number, side: number, cuts: { Vector3 }?, cutHalf: number?)
	local d = b - a
	local len = d.Magnitude
	local dir = d.Unit
	local mid = (a + b) / 2
	local cf = CFrame.lookAt(Vector3.new(mid.X, ROAD_Y, mid.Z), Vector3.new(mid.X, ROAD_Y, mid.Z) + dir)
	part(m, "Street", Vector3.new(w, DEEP, len), cf * CFrame.new(0, -DEEP / 2, 0), ASPHALT, Enum.Material.Asphalt)
	-- the open spans along the street (distance from the middle along `dir`) between the crossings
	local holes = {}
	for _, c in cuts or {} do
		local at = Vector3.new(c.X - mid.X, 0, c.Z - mid.Z):Dot(dir)
		table.insert(holes, { at - (cutHalf or 20), at + (cutHalf or 20) })
	end
	table.sort(holes, function(x, y)
		return x[1] < y[1]
	end)
	local spans, from = {}, -len / 2
	for _, h in holes do
		if h[1] > from + 0.5 then
			table.insert(spans, { from, math.min(h[1], len / 2) })
		end
		from = math.max(from, h[2])
	end
	if len / 2 > from + 0.5 then
		table.insert(spans, { from, len / 2 })
	end
	local function run(name: string, sx: number, sy: number, x: number, y: number, color: Color3, mat: Enum.Material, collide: boolean?)
		for _, sp in spans do
			part(m, name, Vector3.new(sx, sy, sp[2] - sp[1]), cf * CFrame.new(x, y, -(sp[1] + sp[2]) / 2), color, mat, collide)
		end
	end
	for _, x in { -0.35, 0.35 } do
		run("YellowLine", 0.3, 0.06, x, 0.03, YELLOW, Enum.Material.SmoothPlastic, false)
	end
	local rng = Random.new(math.floor(len + mid.X * 3 + mid.Z * 7))
	-- (owner 2 Dec night: "make what we have prettier") ROAD DETAIL, only where players fight and look (within
	-- DETAIL_R of the plaza; the far road melts into the haze anyway). White dashed lane lines, a granite band on the
	-- sidewalk's curb edge, worn asphalt patches, manhole covers and gutter drains. Flat, no collision, no shadows.
	local DETAIL_R = 230
	local function near(along: number): boolean
		local p = mid + dir * along
		-- (and off the plaza's own crosswalks on the x = 0 / z = 0 lines)
		return math.abs(p.X) < DETAIL_R and math.abs(p.Z) < DETAIL_R and math.min(math.abs(p.X), math.abs(p.Z)) > 8
	end
	local function flat(name: string, size: Vector3, x: number, y: number, along: number, color: Color3, mat: Enum.Material, shape: Enum.PartType?): Part
		local p = part(m, name, size, cf * CFrame.new(x, y, -along), color, mat, false, shape)
		p.CastShadow = false
		return p
	end
	for _, sp in spans do
		local at = sp[1] + 4
		while at < sp[2] - 6 do
			if near(at) then
				for _, s in { -1, 1 } do
					flat("LaneDash", Vector3.new(0.3, 0.06, 6), s * w / 4, 0.03, at + 3, WHITE, Enum.Material.SmoothPlastic)
				end
			end
			at += 14
		end
		-- worn patches and the street's metal: a few per span, never on a crosswalk end
		local n = math.floor((sp[2] - sp[1]) / 45)
		for i = 1, n do
			local a = sp[1] + (sp[2] - sp[1]) * (i - 0.5) / n + rng:NextNumber(-8, 8)
			if near(a) then
				local x = rng:NextNumber(-w / 2 + 4, w / 2 - 4)
				local tone = rng:NextNumber(-8, 10)
				flat("AsphaltPatch", Vector3.new(rng:NextNumber(4, 9), 0.04, rng:NextNumber(5, 12)), x, 0.02, a, Color3.fromRGB(46 + tone, 48 + tone, 54 + tone), Enum.Material.Asphalt)
				if i % 2 == 1 then
					-- a cylinder lies on its X axis: turned 90 degrees about Z it lies flat as a disc
					local mh = flat("Manhole", Vector3.new(0.08, 3.2, 3.2), rng:NextNumber(-w / 4, w / 4), 0.04, a + 9, Color3.fromRGB(70, 66, 62), Enum.Material.DiamondPlate, Enum.PartType.Cylinder)
					mh.CFrame = CFrame.new(mh.Position) * CFrame.Angles(0, 0, math.rad(90))
					-- (2 Dec, polish 6: a living winter street) every other cover near the plaza breathes a slow plume
					-- of steam; few, slow particles (phone-light), drifting with the snow's wind
					if (Vector3.new(mh.Position.X, 0, mh.Position.Z)).Magnitude < 170 and rng:NextNumber() < 0.5 then
						local at = Instance.new("Attachment")
						at.Orientation = Vector3.new(0, 0, -90) -- (the disc lies on its X axis: point +Y up again)
						at.Parent = mh
						local e = Instance.new("ParticleEmitter")
						e.Name = "Steam"
						e.Texture = "rbxasset://textures/particles/smoke_main.dds"
						e.Rate = 3
						e.Lifetime = NumberRange.new(3, 4.5)
						e.Speed = NumberRange.new(2, 3.5)
						e.SpreadAngle = Vector2.new(10, 10)
						e.EmissionDirection = Enum.NormalId.Top
						e.Acceleration = Vector3.new(1.2, 0.4, 0.5)
						e.Drag = 0.4
						e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 6) })
						e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.72), NumberSequenceKeypoint.new(1, 1) })
						e.Color = ColorSequence.new(Color3.fromRGB(235, 238, 242))
						e.LightInfluence = 1
						e.Rotation = NumberRange.new(0, 360)
						e.RotSpeed = NumberRange.new(-15, 15)
						e.Parent = at
					end
				end
				for _, s in { -1, 1 } do
					flat("Drain", Vector3.new(1.1, 0.05, 3), s * (w / 2 - 0.55), 0.1, a - 6, Color3.fromRGB(34, 34, 38), Enum.Material.DiamondPlate)
				end
			end
		end
	end
	for _, s in { -1, 1 } do
		run("GraniteEdge", 1.4, 0.04, s * (w / 2 + 1.3), CURB + 0.02, Color3.fromRGB(198, 196, 190), Enum.Material.Granite, false)
		run("EdgeLine", 0.3, 0.06, s * (w / 2 - 1.6), 0.03, WHITE, Enum.Material.SmoothPlastic, false)
		-- the curb and the sidewalk
		run("Curb", 0.6, CURB + DEEP, s * (w / 2 + 0.3), (CURB - DEEP) / 2, Color3.fromRGB(150, 152, 156), Enum.Material.Concrete)
		run("Sidewalk", side - 0.6, CURB + DEEP, s * (w / 2 + 0.6 + (side - 0.6) / 2), (CURB - DEEP) / 2, WALK, Enum.Material.Pavement)
		-- slush in the gutter: the soft grey line where the road meets the curb
		for _, sp in spans do
			local slush = part(m, "Slush", Vector3.new(1.3, 0.08, sp[2] - sp[1]), cf * CFrame.new(s * (w / 2 - 0.65), 0.04, -(sp[1] + sp[2]) / 2), Color3.fromRGB(196, 202, 210), Enum.Material.Snow, false)
			slush.CastShadow = false
		end
		-- snow drifted against the building side, in uneven heaps rather than one straight bar
		for _, sp in spans do
			local at = sp[1]
			while at < sp[2] - 1 do
				local l = math.min(rng:NextNumber(8, 26), sp[2] - at)
				local wd, ht = rng:NextNumber(1.6, 3), rng:NextNumber(0.25, 0.6)
				local drift = part(m, "SnowDrift", Vector3.new(wd, ht, l), cf * CFrame.new(s * (w / 2 + side - wd / 2), CURB + ht / 2 - 0.02, -(at + l / 2)), SNOW, Enum.Material.Snow, false)
				drift.CastShadow = false
				at += l + rng:NextNumber(0, 6)
			end
		end
	end
end

local function crosswalk(m: Instance, centre: Vector3, along: Vector3, width: number)
	-- white stripes across a street, `along` = the street's direction
	local across = Vector3.new(-along.Z, 0, along.X)
	for i = -math.floor(width / 3), math.floor(width / 3) do
		local at = centre + across * (i * 2.6)
		part(m, "Crosswalk", Vector3.new(1.4, 0.07, 7), CFrame.lookAt(at + Vector3.new(0, ROAD_Y + 0.065, 0), at + Vector3.new(0, ROAD_Y + 0.065, 0) + along), WHITE, Enum.Material.SmoothPlastic, false)
	end
end

-- street furniture every `step` studs along a sidewalk line (lamp, then a mix of hydrant/mailbox/news/bin/planter)
local PROPS = { "FireHydrant_01_A", "Mailbox_01_A", "Newspaper_Stand_01_A", "Newspaper_Stand_01_C", "Planter_Round_01_A", "StreeBarrel_01_A", "FireHydrant_01_B", "MetalBench_01_A" }
local function furnish(m: Instance, from: Vector3, to: Vector3, facing: Vector3, step: number, seed: number)
	local rng = Random.new(seed)
	local d = to - from
	local n = math.max(1, math.floor(d.Magnitude / step))
	for i = 0, n do
		local at = from + d * (i / n)
		if i % 2 == 0 then
			local lamp = prefab(kit("PropsPack/StreetLightPole_01_A"), m, at + Vector3.new(0, CURB, 0), facing, "-Z", 0.7)
			local _ = lamp
		else
			local name = PROPS[rng:NextInteger(1, #PROPS)]
			prefab(kit("PropsPack/" .. name), m, at + Vector3.new(0, CURB, 0), facing, "-Z", 1)
		end
	end
end

-- a simple background tower (few parts: body, floor bands, a roof cap), coloured from a palette
-- (2 Dec) Brooklyn brick: warm reds, a brownstone, a cream; the old blue-grey office boxes are gone
local TOWER = { Color3.fromRGB(168, 86, 66), Color3.fromRGB(150, 74, 60), Color3.fromRGB(186, 110, 84), Color3.fromRGB(124, 82, 66), Color3.fromRGB(206, 188, 160), Color3.fromRGB(176, 96, 76) }
local function tower(m: Instance, at: Vector3, w: number, dpt: number, h: number, rng: Random)
	-- (2 Dec map polish: the further away, the paler, so the skyline has depth)
	local far = math.clamp((Vector3.new(at.X, 0, at.Z).Magnitude - 300) / 400, 0, 1)
	local col = TOWER[rng:NextInteger(1, #TOWER)]:Lerp(Color3.fromRGB(196, 206, 220), far * 0.45 + rng:NextNumber(0, 0.08))
	local body = part(m, "Tower", Vector3.new(w, h, dpt), CFrame.new(at + Vector3.new(0, h / 2, 0)), col, Enum.Material.Brick)
	body.CastShadow = false
	-- (2 Dec) a real window grid, cheaply: a dark glass strip on every floor, and brick piers standing proud of it
	-- every ~7 studs on each face, so the strips read as rows of single windows
	local FLOOR = 9
	local floors = math.floor(h / FLOOR)
	for f = 1, floors - 1 do
		local band = part(m, "Windows", Vector3.new(w + 0.2, 4.2, dpt + 0.2), CFrame.new(at + Vector3.new(0, f * FLOOR + 1, 0)), Color3.fromRGB(52, 62, 76), Enum.Material.Glass, false)
		band.Transparency = 0.05
		band.CastShadow = false
	end
	local pierH = (floors - 1) * FLOOR + 4
	local pierY = at.Y + FLOOR / 2 + pierH / 2 - 1
	for x = -w / 2 + 3.5, w / 2 - 3.5, 7 do
		local p = part(m, "Pier", Vector3.new(1.8, pierH, dpt + 0.6), CFrame.new(at.X + x, pierY, at.Z), col, Enum.Material.Brick, false)
		p.CastShadow = false
	end
	for z = -dpt / 2 + 3.5, dpt / 2 - 3.5, 7 do
		local p = part(m, "Pier", Vector3.new(w + 0.6, pierH, 1.8), CFrame.new(at.X, pierY, at.Z + z), col, Enum.Material.Brick, false)
		p.CastShadow = false
	end
	-- a cornice at the top
	local cornice = part(m, "Cornice", Vector3.new(w + 1.4, 1.6, dpt + 1.4), CFrame.new(at + Vector3.new(0, h - 0.8, 0)), col:Lerp(Color3.new(1, 1, 1), 0.35), Enum.Material.Concrete, false)
	cornice.CastShadow = false
	local cap = part(m, "TowerSnow", Vector3.new(w - 1, 0.6, dpt - 1), CFrame.new(at + Vector3.new(0, h + 0.3, 0)), SNOW, Enum.Material.Snow, false)
	cap.CastShadow = false
	if rng:NextNumber() < 0.4 then
		-- a water tank on the roof, as in New York
		local t = part(m, "WaterTank", Vector3.new(6, 7, 6), CFrame.new(at + Vector3.new(rng:NextNumber(-w / 4, w / 4), h + 6.5, rng:NextNumber(-dpt / 4, dpt / 4))) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(120, 88, 60), Enum.Material.Wood, false, Enum.PartType.Cylinder)
		t.CastShadow = false
	end
end

-- THE SMALL CITY (7 Dec, owner: "the buildings stand right up to the sidewalk on both sides, the map becomes a square, and
-- the road between the basketball court and the other platform is the only road"; T.CITY_SMALL). One closed block:
--   x -72..72 (a sidewalk 12 wide down each side), z -72 (north) .. 250 (south): the plaza, THE road (z 92), the park
--   the building fronts stand on those lines all the way round; at the two ends of the road it runs on between the
--   houses into the haze behind a road block (concrete barriers and an invisible wall)
--   the lesson yard (z -170) lies behind the north row; students are moved in and out of it, as before
local SMALL = { x = 72, north = -72, south = 250, roadEnd = 250 }

-- `list` = { name, width, depth } one after the other from `from` along +Z (sides) or +X (ends), fronts on `line`
local function row(list: { { any } }, from: number, line: number, facing: Vector3): { { any } }
	local out, at = {}, from
	for _, b in list do
		local mid = at + b[2] / 2
		local front = if b[1] == "Brownstone" then "-X" else "-Z"
		local back = line - (if facing.X ~= 0 then facing.X else facing.Z) * b[3] / 2
		table.insert(out, if facing.X ~= 0 then { b[1], back, mid, facing, front } else { b[1], mid, back, facing, front })
		at += b[2]
	end
	return out
end

local function smallStreets(m: Model)
	local S = SMALL
	street(m, Vector3.new(-S.roadEnd, 0, 92), Vector3.new(S.roadEnd, 0, 92), 40, 12)
	-- the sidewalk along the houses: both sides of the plaza and of the park, and the north and south ends
	local top = ROAD_Y + CURB
	local function walk(x0: number, z0: number, x1: number, z1: number)
		slab(m, "Sidewalk", x0, z0, x1, z1, top, CURB + DEEP, WALK, Enum.Material.Pavement)
	end
	for _, s in { -1, 1 } do
		walk(s * 60, S.north, s * S.x, 60)
		walk(s * 62, 124, s * S.x, S.south)
	end
	walk(-60, S.north, 60, -60)
	-- snow against the walls, in heaps
	local rng = Random.new(77)
	local function heaps(a: Vector3, b: Vector3)
		local d = b - a
		local at = 0
		while at < d.Magnitude - 3 do
			local l = math.min(rng:NextNumber(6, 16), d.Magnitude - at)
			local wide, high = rng:NextNumber(1, 2), rng:NextNumber(0.2, 0.5)
			local p = a + d.Unit * (at + l / 2)
			part(m, "SnowDrift", Vector3.new(wide, high, l), CFrame.lookAt(Vector3.new(p.X, top + high / 2 - 0.02, p.Z), Vector3.new(p.X, top + high / 2 - 0.02, p.Z) + d.Unit), SNOW, Enum.Material.Snow, false).CastShadow = false
			at += l + rng:NextNumber(3, 12)
		end
	end
	for _, s in { -1, 1 } do
		heaps(Vector3.new(s * (S.x - 1), 0, S.north), Vector3.new(s * (S.x - 1), 0, 58))
		heaps(Vector3.new(s * (S.x - 1), 0, 126), Vector3.new(s * (S.x - 1), 0, S.south))
	end
	heaps(Vector3.new(-S.x, 0, S.north + 1), Vector3.new(S.x, 0, S.north + 1))
	-- the road blocks: red and white concrete barriers across the road and both sidewalks
	for _, s in { -1, 1 } do
		for i = -5, 5 do
			local z = 92 + i * 5.7
			local y = if math.abs(z - 92) < 20 then ROAD_Y else top
			part(m, "RoadBlock", Vector3.new(1.6, 3, 5.3), CFrame.new(s * (S.x + 5), y + 1.5, z), if i % 2 == 0 then Color3.fromRGB(206, 54, 48) else Color3.fromRGB(232, 232, 230), Enum.Material.Concrete)
		end
		sign(m, Vector3.new(s * (S.x + 2), top, 66), Vector3.new(-s, 0, 0), "ROAD CLOSED", Color3.fromRGB(190, 30, 30))
	end
	sign(m, Vector3.new(-62, CURB, 126), Vector3.new(0, 0, -1), "KNUCKLE AVE", Color3.fromRGB(30, 110, 60))
end

-- THE SHOPS (T.CITY_SHOPS): solid one-floor shop fronts that stand 0.6 in front of the house line, 14 deep, so the arcades,
-- doorways and gaps of the houses behind them are closed. Each: brick, a window on each side of a shut door (or the
-- roller shutter down), an awning with stripes, the name, a stone edge with snow on it.
local SHOPS = {
	{ "CORNER BODEGA", "C8202B", "F6D23A" }, { "PIZZA", "1E7A3C", "FFFFFF" }, { "FRESH FADES", "1D3F8F", "FFFFFF" },
	{ "BRONX BAGELS", "8A4B20", "FFE9B8" }, { "LAUNDROMAT", "2A86B8", "FFFFFF" }, { "SNEAKER SPOT", "1A1A1E", "FFC83D" },
	{ "DINER", "B3202A", "FFFFFF" }, { "COMICS", "6A2FA0", "FFE14A" }, { "DONUTS", "E0609A", "FFFFFF" },
	{ "HARDWARE", "D9761E", "1A1A1E" }, { "BONES DELI", "14603A", "FFE9B8" }, { "RECORDS", "222226", "4FE3FF" },
	{ "TACOS", "E39A1C", "7A1420" }, { "BAKERY", "C9A36A", "4A2A12" }, { "PHONE FIX", "0F8F8A", "FFFFFF" },
	{ "FLOWERS", "4C9A4A", "FFFFFF" }, { "CHICKEN SPOT", "D42A1E", "FFD84A" }, { "BOOKS", "5A3A22", "F2E6C8" },
	{ "GAME ZONE", "3A2A9A", "7CFF6A" }, { "COFFEE", "3E2A1E", "F2E6C8" }, { "TOY BOX", "E8402E", "FFFFFF" },
	{ "PET SHOP", "2E8F5A", "FFE14A" }, { "BOXING GYM", "8F1820", "FFFFFF" }, { "ICE CREAM", "6EC4D8", "FFFFFF" },
	{ "GOLDEN WOK", "B01C1C", "FFC83D" }, { "JERSEYS", "20449A", "FFFFFF" },
}
local BRICKS = { "8C4A3A", "A8674C", "6E5348", "B9A88C", "7A3F36" }
local GOODS = { Color3.fromHex("F2B134"), Color3.fromHex("D9483B"), Color3.fromHex("4FA3D9"), Color3.fromHex("6FBF5A"), Color3.fromHex("F4EBD8") }
local shopNo = 0

-- `at` = the middle of the front on the ground, `f` = the way it looks, `w` = its width
local function shop(m: Instance, at: Vector3, f: Vector3, w: number)
	shopNo += 1
	local s = SHOPS[(shopNo - 1) % #SHOPS + 1]
	local paint, ink = Color3.fromHex(s[2]), Color3.fromHex(s[3])
	local box = Instance.new("Model")
	box.Name = "Shop"
	local o = CFrame.lookAt(at, at + f) -- (-Z = out to the sidewalk, X = along the front)
	local function p(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, solid: boolean?): Part
		return part(box, name, size, o * cf, color, mat, solid == true)
	end
	local H = 13
	local dark = Color3.fromRGB(30, 32, 36)
	p("ShopWall", Vector3.new(w, H, 14.6), CFrame.new(0, H / 2, 7.3), Color3.fromHex(BRICKS[(shopNo * 3) % #BRICKS + 1]), Enum.Material.Brick, true)
	-- the painted front between two brick piers
	local fw = w - 2.4
	p("ShopFront", Vector3.new(fw, 8.6, 0.3), CFrame.new(0, 4.3, -0.1), paint:Lerp(dark, 0.35), Enum.Material.SmoothPlastic)
	if shopNo % 4 == 0 then
		-- the roller shutter is down
		p("Shutter", Vector3.new(fw - 1, 7.6, 0.3), CFrame.new(0, 3.9, -0.25), Color3.fromRGB(142, 148, 156), Enum.Material.Metal)
		for i = 1, 6 do
			p("ShutterLine", Vector3.new(fw - 1, 0.14, 0.1), CFrame.new(0, 0.2 + i * 1.08, -0.43), Color3.fromRGB(96, 102, 110), Enum.Material.Metal)
		end
	else
		local dw = 3.6
		local ww = (fw - dw - 2) / 2
		for _, side in { -1, 1 } do
			local x = side * (dw / 2 + 0.5 + ww / 2)
			p("ShopWindow", Vector3.new(ww, 5.4, 0.2), CFrame.new(x, 4.9, -0.24), Color3.fromRGB(74, 98, 112), Enum.Material.SmoothPlastic).Reflectance = 0.22
			-- what is in the window: a warm light at the top and goods in three colours at the bottom
			p("Glow", Vector3.new(ww - 0.5, 0.16, 0.1), CFrame.new(x, 7.3, -0.36), Color3.fromRGB(255, 226, 168), Enum.Material.Neon)
			for i, c in { ink, paint, GOODS[(shopNo + (if side > 0 then 2 else 0)) % #GOODS + 1] } do
				local tall = 0.8 + ((shopNo * 7 + i * 5 + side) % 5) * 0.28
				p("Goods", Vector3.new(ww / 3 - 0.35, tall, 0.1), CFrame.new(x + (i - 2) * ww / 3, 2.25 + tall / 2, -0.36), c, Enum.Material.SmoothPlastic)
			end
			p("Bar", Vector3.new(0.18, 5.4, 0.12), CFrame.new(x, 4.9, -0.4), dark, Enum.Material.Metal)
		end
		p("ShopDoor", Vector3.new(dw, 7.4, 0.25), CFrame.new(0, 3.7, -0.26), dark, Enum.Material.Metal)
		p("DoorGlass", Vector3.new(dw - 1, 4.6, 0.1), CFrame.new(0, 4.4, -0.42), Color3.fromRGB(88, 112, 126), Enum.Material.SmoothPlastic).Reflectance = 0.22
		p("Handle", Vector3.new(0.16, 1.2, 0.2), CFrame.new(dw / 2 - 0.4, 3.4, -0.5), Color3.fromRGB(214, 176, 86), Enum.Material.Metal)
	end
	-- the awning, striped
	local tilt = CFrame.new(0, 8.9, -1.75) * CFrame.Angles(math.rad(-22), 0, 0)
	p("Awning", Vector3.new(fw, 0.2, 3.6), tilt, paint, Enum.Material.Fabric)
	local n = math.max(2, math.floor(fw / 4))
	for i = 0, n - 1 do
		p("Stripe", Vector3.new(fw / n / 2, 0.08, 3.62), tilt * CFrame.new(-fw / 2 + (i + 0.5) * fw / n, 0.1, 0), Color3.fromRGB(240, 238, 230), Enum.Material.Fabric)
	end
	-- the name
	local board = p("ShopSign", Vector3.new(fw, 2.3, 0.4), CFrame.new(0, 11.1, -0.2), paint, Enum.Material.SmoothPlastic)
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 24
	g.LightInfluence = 0.6
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(0.92, 0.8)
	l.Position = UDim2.fromScale(0.04, 0.1)
	l.BackgroundTransparency = 1
	l.Font = if shopNo % 3 == 0 then Enum.Font.Bangers elseif shopNo % 3 == 1 then Enum.Font.LuckiestGuy else Enum.Font.Oswald
	l.TextScaled = true
	l.TextColor3 = ink
	l.Text = s[1]
	l.Parent = g
	g.Parent = board
	-- the stone edge and the snow on it
	p("Cornice", Vector3.new(w, 0.7, 1.2), CFrame.new(0, H - 0.2, 0), Color3.fromRGB(176, 170, 158), Enum.Material.Concrete)
	p("ShopSnow", Vector3.new(w - 0.3, 0.35, 15), CFrame.new(0, H + 0.3, 7), SNOW, Enum.Material.Snow)
	box.Parent = m
end

-- shops side by side from `a` to `b` along a house line (the line's own X or Z), about 17 wide each
local function shopRow(m: Instance, a: number, b: number, line: number, f: Vector3)
	local n = math.max(1, math.round((b - a) / 17))
	local w = (b - a) / n
	for i = 1, n do
		local mid = a + (i - 0.5) * w
		local front = line + (if f.X ~= 0 then f.X else f.Z) * 0.6
		shop(m, if f.X ~= 0 then Vector3.new(front, CURB, mid) else Vector3.new(mid, CURB, front), f, w)
	end
end

local function smallShops(m: Instance)
	local S = SMALL
	shopNo = 0
	local east, west, north, south = Vector3.new(-1, 0, 0), Vector3.new(1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1)
	shopRow(m, -28, 60, -S.x, west)
	shopRow(m, 183.5, S.south - 0.6, -S.x, west)
	shopRow(m, 170.8, S.south - 0.6, S.x, east)
	shopRow(m, -S.x + 0.6, 14, S.north, north)
	shopRow(m, -S.x + 0.6, 39.5, S.south, south)
	-- the last finger-wide gaps between two houses
	for _, g in { { S.x + 6, -58.5 }, { S.x + 6, 0.5 }, { S.x - 1, S.south + 6 } } do
		part(m, "GapWall", Vector3.new(if g[2] > S.south then 3 else 9, 30, if g[2] > S.south then 9 else 3), CFrame.new(g[1], 15, g[2]), Color3.fromHex(BRICKS[1]), Enum.Material.Brick)
	end
end

local function smallRows(): { { any } }
	local S = SMALL
	local PB = "CityKit/PrefabBuildings/"
	local E, C, A, G, F, B = { PB .. "E", 64, 64 }, { PB .. "C", 55, 70 }, { PB .. "A", 34, 49 }, { PB .. "G", 39, 44 }, { PB .. "F", 50, 58 }, { PB .. "B", 34, 57 }
	local H, I, J, K, M = { PB .. "H", 88, 61 }, { PB .. "I", 109, 84 }, { PB .. "J", 53, 119 }, { PB .. "K", 87, 57 }, { PB .. "Model", 35, 32 }
	local N = { "Brownstone", 59, 36 }
	local east, west, north, south = Vector3.new(-1, 0, 0), Vector3.new(1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1)
	local rows = {}
	local function add(list: { { any } })
		for _, r in list do
			table.insert(rows, r)
		end
	end
	-- (each row starts at the road's sidewalk and runs past the corner, so no corner is open)
	add(row({ N, H }, 60 - 59 - 88, -S.x, west))
	add(row({ N, E, M }, 124, -S.x, west))
	add(row({ A, N, N }, 60 - 34 - 59 * 2, S.x, east))
	add(row({ C, J, G }, 124, S.x, east))
	add(row({ K, N }, -S.x - 1, S.north, north)) -- (not deeper: the lesson yard starts at z -144)
	add(row({ I, A }, -S.x + 0.5, S.south, south))
	-- the houses along the road outside the road blocks, only to look at
	add(row({ K }, -S.x - 70 - 87, 60, north))
	add(row({ F, B }, -S.x - 66 - 84, 124, south))
	add(row({ F, G }, S.x + 52, 60, north))
	add(row({ H }, S.x + 122, 124, south))
	return rows
end

local function buildCity(m: Model)
	local rng = Random.new(2026)
	local small = T.CITY_SMALL == true
	-- the ground: snow everywhere off the paving, a paved plaza, the fighting court sits on it (made later)
	-- (2 Dec road fix: the snow ground's top was at ROAD_Y, the same height as every street's asphalt top and the place's
	-- own Baseplate top, so three surfaces fought and the snow showed through the roads. The ground now sits GROUND_DROP
	-- under the asphalt, the intersections a hair above the streets, and the Baseplate steps out while the city runs.)
	local GROUND_DROP = 0.12
	local base = part(m, "Floor", Vector3.new(1600, 8, 1600), CFrame.new(0, ROAD_Y - 4 - GROUND_DROP, 0), SNOW, Enum.Material.Snow)
	local plate = workspace:FindFirstChild("Baseplate")
	if plate and plate:IsA("BasePart") then
		plate.Transparency = 1
		plate.CanCollide = false
		plate.CanQuery = false
		plate.CanTouch = false
	end
	base:SetAttribute("Floor", true)
	slab(m, "Plaza", -60, -60, 60, 60, ROAD_Y + CURB, CURB + DEEP, Color3.fromRGB(168, 170, 176), Enum.Material.Pavement)
	-- (2 Dec night polish) the plaza's frame round the court: warm granite slabs with dark joints every 10 studs and a
	-- dark stone kerb on the outer edge, so the fighting square reads as a designed city plaza, not a grey plate
	do
		local top = ROAD_Y + CURB
		for _, s in { -1, 1 } do
			slab(m, "PlazaFrame", -60, s * 50, 60, s * 60, top + 0.03, 0.06, Color3.fromRGB(190, 182, 168), Enum.Material.Granite, false).CastShadow = false
			slab(m, "PlazaFrame", s * 50, -50, s * 60, 50, top + 0.03, 0.06, Color3.fromRGB(190, 182, 168), Enum.Material.Granite, false).CastShadow = false
			slab(m, "PlazaKerb", -60, s * 59, 60, s * 60, top + 0.05, 0.1, Color3.fromRGB(92, 92, 98), Enum.Material.Slate, false).CastShadow = false
			slab(m, "PlazaKerb", s * 59, -59, s * 60, 59, top + 0.05, 0.1, Color3.fromRGB(92, 92, 98), Enum.Material.Slate, false).CastShadow = false
			for k = -50, 50, 10 do
				slab(m, "PlazaJoint", k - 0.1, s * 50, k + 0.1, s * 59, top + 0.04, 0.02, Color3.fromRGB(120, 116, 110), Enum.Material.SmoothPlastic, false).CastShadow = false
				slab(m, "PlazaJoint", s * 50, k - 0.1, s * 59, k + 0.1, top + 0.04, 0.02, Color3.fromRGB(120, 116, 110), Enum.Material.SmoothPlastic, false).CastShadow = false
			end
		end
	end
	if small then
		smallStreets(m)
	else
	-- streets: N and S streets across the map, W and E avenues, the school street
	-- (the E-W streets keep their sidewalks through the corners; the avenues' stop at the E-W sidewalks' outer edge)
	local function xs(z: number): { Vector3 }
		return { Vector3.new(-92, 0, z), Vector3.new(92, 0, z) }
	end
	local avenueCuts = { Vector3.new(0, 0, -230), Vector3.new(0, 0, -92), Vector3.new(0, 0, 92) }
	street(m, Vector3.new(-420, 0, -92), Vector3.new(420, 0, -92), 40, 12, xs(-92), 20)
	street(m, Vector3.new(-420, 0, 92), Vector3.new(420, 0, 92), 40, 12, xs(92), 20)
	street(m, Vector3.new(-92, 0, -250), Vector3.new(-92, 0, 340), 40, 12, avenueCuts, 32)
	street(m, Vector3.new(92, 0, -250), Vector3.new(92, 0, 340), 40, 12, avenueCuts, 32)
	street(m, Vector3.new(-420, 0, -230), Vector3.new(420, 0, -230), 40, 12, xs(-230), 20)
	-- the intersections: clean asphalt squares over the crossing curbs, crosswalks on all four sides
	for _, x in { -92, 92 } do
		for _, z in { -230, -92, 92 } do
			part(m, "Intersection", Vector3.new(40, DEEP + 0.06, 40), CFrame.new(x, ROAD_Y + 0.06 - (DEEP + 0.06) / 2, z), ASPHALT, Enum.Material.Asphalt)
			crosswalk(m, Vector3.new(x, 0, z - 24), Vector3.new(1, 0, 0), 40)
			crosswalk(m, Vector3.new(x, 0, z + 24), Vector3.new(1, 0, 0), 40)
			crosswalk(m, Vector3.new(x - 24, 0, z), Vector3.new(0, 0, 1), 40)
			crosswalk(m, Vector3.new(x + 24, 0, z), Vector3.new(0, 0, 1), 40)
			-- traffic lights on two corners
			prefab(kit("PropsPack/Traffic_Light_02"), m, Vector3.new(x + 23, CURB, z + 23), Vector3.new(-1, 0, 0), "-Z", 1)
			prefab(kit("PropsPack/Traffic_Light_02"), m, Vector3.new(x - 23, CURB, z - 23), Vector3.new(1, 0, 0), "-Z", 1)
		end
	end
	-- (2 Dec, owner: "remove the white stripes over the yellow ones") the plaza's own crosswalks lay along the street,
	-- on top of the yellow centre lines; gone. The intersections keep theirs.
	-- parking spaces on the outer lanes of the N and S streets
	for _, z in { -110.5, 110.5 } do
		for x = -380, 380, 16 do
			if math.abs(x) > 130 then
				part(m, "ParkingLine", Vector3.new(0.25, 0.06, 6), CFrame.new(x, ROAD_Y + 0.03, z + (if z < 0 then 3 else -3)), WHITE, Enum.Material.SmoothPlastic, false)
			end
		end
	end
	-- street names
	sign(m, Vector3.new(-115, CURB, -115), Vector3.new(1, 0, 0), "BONE ST", Color3.fromRGB(30, 110, 60))
	sign(m, Vector3.new(115, CURB, 115), Vector3.new(-1, 0, 0), "KNUCKLE AVE", Color3.fromRGB(30, 110, 60))
	sign(m, Vector3.new(-115, CURB, -207), Vector3.new(1, 0, 0), "SCHOOL ST", Color3.fromRGB(30, 110, 60))
	sign(m, Vector3.new(115, CURB, -115), Vector3.new(-1, 0, 0), "STOP", Color3.fromRGB(190, 30, 30))
	sign(m, Vector3.new(-115, CURB, 115), Vector3.new(1, 0, 0), "ONE WAY", Color3.fromRGB(20, 20, 24))
	end

	------------------------------------------------------------------ buildings
	local PB = "CityKit/PrefabBuildings/"
	-- the High School: the long brick front on the far side of the school street, facing the plaza
	local school = if small then nil else prefab(kit("School"), m, Vector3.new(0, CURB, -316), Vector3.new(0, 0, 1), "+Z", 1)
	if school then
		snowCap(m, school, 0.05)
		-- the school's name over the street (our own sign; the model has none)
		local s = part(m, "SchoolSign", Vector3.new(60, 6, 0.6), CFrame.new(0, 34, -261), Color3.fromRGB(30, 34, 46), Enum.Material.SmoothPlastic, false)
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front
		g.PixelsPerStud = 20
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.Merriweather
		l.TextScaled = true
		l.TextColor3 = Color3.fromRGB(242, 230, 200)
		l.Text = "RIVERSIDE BONES HIGH SCHOOL"
		l.Parent = g
		g.Parent = s
		s.CFrame = CFrame.lookAt(s.Position, s.Position + Vector3.new(0, 0, 1))
	end
	-- block rows: { prefab path or "Brownstone", x, z, facing, front }
	-- (each box centre is set so its front sits on the sidewalk's outer edge, +-126, and neighbours do not overlap:
	-- the prefab footprints are width x depth E 64x64, C 55x70, A 34x49, G 39x44, F 50x58, Model 35x32, B 34x57,
	-- I 109x84, H 88x61, J 53x119, K 87x57; the Brownstone at x1.25 is 59 wide, 36 deep)
	local rows: { { any } } = if small then smallRows() else {
		-- north-west and north-east blocks (between the N street and the school street), facing the N street
		{ PB .. "E", -160, -158, Vector3.new(0, 0, 1), "-Z" }, { "Brownstone", -222, -144, Vector3.new(0, 0, 1), "-X" },
		{ PB .. "C", -279, -161, Vector3.new(0, 0, 1), "-Z" }, { PB .. "A", -325, -150.5, Vector3.new(0, 0, 1), "-Z" },
		{ PB .. "G", 146, -148, Vector3.new(0, 0, 1), "-Z" }, { PB .. "F", 191, -155, Vector3.new(0, 0, 1), "-Z" },
		{ "Brownstone", 246, -144, Vector3.new(0, 0, 1), "-X" }, { PB .. "Model", 294, -142, Vector3.new(0, 0, 1), "-Z" },
		{ PB .. "B", 329, -154.5, Vector3.new(0, 0, 1), "-Z" },
		-- west block (between the N and S streets), facing the west avenue; a tall one behind for the skyline
		{ "Brownstone", -144, -30, Vector3.new(1, 0, 0), "-X" }, { "Brownstone", -144, 30, Vector3.new(1, 0, 0), "-X" },
		{ PB .. "I", -270, 0, Vector3.new(1, 0, 0), "-Z" },
		-- east block, facing the east avenue: the storefront with its sign, a second one behind
		{ PB .. "H", 156.5, 0, Vector3.new(-1, 0, 0), "-Z" }, { PB .. "E", 250, 0, Vector3.new(-1, 0, 0), "-Z" },
		-- south-west and south-east blocks: tall apartments facing the S street
		{ PB .. "J", -152.5, 185.5, Vector3.new(0, 0, -1), "-Z" }, { PB .. "K", -223, 154.5, Vector3.new(0, 0, -1), "-Z" },
		{ "Brownstone", -297, 144, Vector3.new(0, 0, -1), "-X" },
		{ PB .. "I", 180.5, 168, Vector3.new(0, 0, -1), "-Z" }, { PB .. "C", 263, 161, Vector3.new(0, 0, -1), "-Z" },
		{ "Brownstone", 321, 144, Vector3.new(0, 0, -1), "-X" },
	}
	-- (2 Dec map polish: a prefab used more than once gets its own wall tint each time, so the repeats read as
	-- different buildings; glass, neon and snow keep their colour)
	local TINTS = { Color3.fromRGB(150, 96, 80), Color3.fromRGB(196, 184, 160), Color3.fromRGB(120, 130, 146), Color3.fromRGB(170, 120, 96), Color3.fromRGB(110, 92, 86) }
	local seen: { [string]: number } = {}
	for _, r in rows do
		local src = if r[1] == "Brownstone" then kit("Brownstone") else kit(r[1])
		local mdl = prefab(src, m, Vector3.new(r[2], CURB, r[3]), r[4], r[5], if r[1] == "Brownstone" then 1.25 else 1)
		seen[r[1]] = (seen[r[1]] or 0) + 1
		if mdl and seen[r[1]] > 1 then
			local tint = TINTS[((seen[r[1]] + #r[1]) % #TINTS) + 1]
			for _, d in mdl:GetDescendants() do
				if d:IsA("BasePart") and d.Material ~= Enum.Material.Glass and d.Material ~= Enum.Material.Neon and d.Material ~= Enum.Material.Snow and d.Transparency < 0.5 then
					d.Color = d.Color:Lerp(tint, 0.3)
				end
			end
		end
		snowCap(m, mdl)
	end
	if small and T.CITY_SHOPS then
		smallShops(m)
	end

	------------------------------------------------------------------ the park and basketball court (south block)
	local pc = Vector3.new(0, CURB, 190)
	slab(m, "ParkGround", -62, 124, 62, if small then SMALL.south else 262, CURB + 0.02, CURB + 0.02 + DEEP, Color3.fromRGB(222, 228, 236), Enum.Material.Snow)
	-- (2 Dec, owner: like SQUARE UP's court) a green apron, a warm terracotta court, green keys and centre circle
	local COURT_RED = Color3.fromRGB(176, 82, 66)
	local COURT_GREEN = Color3.fromRGB(34, 98, 74)
	slab(m, "BallApron", -30, 146, 30, 234, CURB + 0.06, 0.2, COURT_GREEN, Enum.Material.SmoothPlastic)
	slab(m, "BallCourt", -26, 150, 26, 230, CURB + 0.08, 0.2, COURT_RED, Enum.Material.SmoothPlastic)
	slab(m, "BallKey", -8, 150, 8, 168, CURB + 0.1, 0.05, COURT_GREEN, Enum.Material.SmoothPlastic, false)
	slab(m, "BallKey", -8, 212, 8, 230, CURB + 0.1, 0.05, COURT_GREEN, Enum.Material.SmoothPlastic, false)
	-- the free-throw circles at the keys (white rings)
	for _, kz in { 168, 212 } do
		local ring = part(m, "KeyRing", Vector3.new(0.05, 16.8, 16.8), CFrame.new(0, CURB + 0.105, kz) * CFrame.Angles(0, 0, math.rad(90)), WHITE, Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
		ring.CastShadow = false
		local fill = part(m, "KeyRingFill", Vector3.new(0.06, 16, 16), CFrame.new(0, CURB + 0.11, kz) * CFrame.Angles(0, 0, math.rad(90)), COURT_GREEN, Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
		fill.CastShadow = false
	end
	slab(m, "HalfLine", -26, 189.8, 26, 190.2, CURB + 0.11, 0.05, WHITE, Enum.Material.SmoothPlastic, false)
	for _, z0 in { 150, 229.6 } do
		slab(m, "BaseLine", -26, z0, 26, z0 + 0.4, CURB + 0.11, 0.05, WHITE, Enum.Material.SmoothPlastic, false)
	end
	for _, x0 in { -26, 25.6 } do
		slab(m, "SideLine", x0, 150, x0 + 0.4, 230, CURB + 0.11, 0.05, WHITE, Enum.Material.SmoothPlastic, false)
	end
	local ccRing = part(m, "CentreRing", Vector3.new(0.06, 15, 15), CFrame.new(0, CURB + 0.115, 190) * CFrame.Angles(0, 0, math.rad(90)), WHITE, Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
	ccRing.CastShadow = false
	local cc = part(m, "CentreCircle", Vector3.new(0.07, 14, 14), CFrame.new(0, CURB + 0.12, 190) * CFrame.Angles(0, 0, math.rad(90)), COURT_GREEN, Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
	cc.CastShadow = false
	ArenaWorld.asset("Hoop", m, CFrame.lookAt(Vector3.new(0, CURB, 147), Vector3.new(0, CURB, 190)), 14, true)
	ArenaWorld.asset("Hoop", m, CFrame.lookAt(Vector3.new(0, CURB, 233), Vector3.new(0, CURB, 190)), 14, true)
	-- the chain-link fence round the court (V3Assets Fence, the same as the plaza's)
	-- (the north side has a gate in the middle: players spawn on this court and walk out toward the plaza)
	-- (2 Dec: the court is where everyone spawns; a sign at its gate toward the plaza says so)
	sign(m, Vector3.new(-9, CURB, 144), Vector3.new(0, 0, -1), "SPAWN PARK", Color3.fromRGB(30, 110, 60))
	sign(m, Vector3.new(9, CURB, 144), Vector3.new(0, 0, -1), "TO THE PLAZA", Color3.fromRGB(190, 30, 30))
	fenceRun(m, Vector3.new(-30, CURB, 146), Vector3.new(-8, CURB, 146))
	fenceRun(m, Vector3.new(8, CURB, 146), Vector3.new(30, CURB, 146))
	fenceRun(m, Vector3.new(-30, CURB, 234), Vector3.new(30, CURB, 234))
	fenceRun(m, Vector3.new(-30, CURB, 146), Vector3.new(-30, CURB, 182))
	fenceRun(m, Vector3.new(-30, CURB, 198), Vector3.new(-30, CURB, 234))
	fenceRun(m, Vector3.new(30, CURB, 146), Vector3.new(30, CURB, 234))
	-- benches, lamps, trees and bushes round it
	for _, z in { 160, 200, 220 } do
		ArenaWorld.asset("Bench", m, CFrame.lookAt(Vector3.new(-40, CURB, z), Vector3.new(-30, CURB, z)), 8)
		ArenaWorld.asset("Bench", m, CFrame.lookAt(Vector3.new(40, CURB, z), Vector3.new(30, CURB, z)), 8)
	end
	for _, at in { Vector3.new(-50, CURB, 135), Vector3.new(50, CURB, 135), Vector3.new(-50, CURB, if small then 243 else 250), Vector3.new(50, CURB, if small then 243 else 250) } do
		prefab(kit("PropsPack/StreetLightPole_01_A"), m, at, Vector3.new(0, 0, 1), "-Z", 0.7)
	end
	local TREES = { "ForestPack/BroadLeafTree_Var01", "ForestPack/DogwoodTree_Var01", "ForestPack/MapleLeafTreeVar01" }
	local BUSHES = { "ForestPack/MountainLaurelBush_Var01", "ForestPack/RhododendronVar01", "ForestPack/RhododendronVar02" }
	for i, at in { Vector3.new(-52, CURB, 160), Vector3.new(52, CURB, 175), Vector3.new(-50, CURB, 215), Vector3.new(54, CURB, 230), Vector3.new(-20, CURB, if small then 242 else 252), Vector3.new(22, CURB, if small then 241 else 254) } do
		local t = prefab(kit(TREES[(i % #TREES) + 1]), m, at, Vector3.new(0, 0, 1), "-Z", 0.55)
		if t then
			-- winter: the leaves frosted pale
			for _, d in t:GetDescendants() do
				if d:IsA("BasePart") and d.Color.G > d.Color.R then
					d.Color = d.Color:Lerp(Color3.fromRGB(226, 234, 238), 0.6)
				end
			end
		end
		prefab(kit(BUSHES[(i % #BUSHES) + 1]), m, at + Vector3.new(6, 0, 4), Vector3.new(0, 0, 1), "-Z", 0.8)
	end

	------------------------------------------------------------------ festive lights over the plaza (2 Dec, polish 6)
	-- three strings of warm bulbs hung from the lamp posts on the north sidewalk to the south one (x -56, 0, 56),
	-- sagging over the fight; a dark wire (a curved Beam) and neon bulbs on the same curve. High enough (12+ studs)
	-- that nothing on the ground touches them; no collision, no queries, no shadows.
	do
		local BULBS = { Color3.fromHex("FFC83D"), Color3.fromHex("FF3B3B"), Color3.fromRGB(255, 240, 210), Color3.fromHex("4FE3FF") }
		local hiY, sag = ROAD_Y + CURB + 16.5, 4.5
		local holder = Instance.new("Folder")
		holder.Name = "PlazaLights"
		holder.Parent = m
		-- (2 Dec, owner: "remove the light string through the basketball hoop and the lamp post") the middle string
		-- (x 0) ran through the plaza hoop at (-3, 15, -46) and a street lamp: gone, the two outer ones stay
		for si, x in { -56, 56 } do
			local a0 = Vector3.new(x, hiY, -66)
			local a1 = Vector3.new(x, hiY, 66)
			local anchor = part(holder, "LightWireEnd", Vector3.new(0.2, 0.2, 0.2), CFrame.new(a0), Color3.new(0, 0, 0), Enum.Material.SmoothPlastic, false)
			anchor.Transparency = 1
			anchor.CanQuery = false
			local other = part(holder, "LightWireEnd", Vector3.new(0.2, 0.2, 0.2), CFrame.new(a1), Color3.new(0, 0, 0), Enum.Material.SmoothPlastic, false)
			other.Transparency = 1
			other.CanQuery = false
			local at0 = Instance.new("Attachment")
			at0.Parent = anchor
			local at1 = Instance.new("Attachment")
			at1.Parent = other
			local wire = Instance.new("Beam")
			wire.Attachment0 = at0
			wire.Attachment1 = at1
			wire.Width0 = 0.12
			wire.Width1 = 0.12
			wire.Color = ColorSequence.new(Color3.fromRGB(28, 28, 32))
			wire.Transparency = NumberSequence.new(0)
			wire.LightInfluence = 1
			wire.FaceCamera = true
			wire.Segments = 24
			-- (a Beam's curve is a cubic Bezier; both handles pulled down by 4/3 of the sag puts its middle `sag` low)
			wire.CurveSize0 = -sag * 4 / 3
			wire.CurveSize1 = sag * 4 / 3
			at0.Orientation = Vector3.new(0, 0, 90)
			at1.Orientation = Vector3.new(0, 0, 90)
			wire.Parent = anchor
			local n = 30
			for k = 1, n - 1 do
				local t = k / n
				local pos = a0:Lerp(a1, t) - Vector3.new(0, sag * 4 * t * (1 - t), 0)
				local b = part(holder, "Bulb", Vector3.one * 0.55, CFrame.new(pos - Vector3.new(0, 0.3, 0)), BULBS[((k + si) % #BULBS) + 1], Enum.Material.Neon, false, Enum.PartType.Ball)
				b.CastShadow = false
				b.CanQuery = false
				b.CanTouch = false
			end
		end
	end

	------------------------------------------------------------------ street furniture along the sidewalks
	-- (lamps every other stop; hydrants, mailboxes, news boxes, barrels, planters, benches between)
	furnish(m, Vector3.new(-56, 0, -66), Vector3.new(56, 0, -66), Vector3.new(0, 0, -1), 28, 1)
	furnish(m, Vector3.new(-56, 0, 66), Vector3.new(56, 0, 66), Vector3.new(0, 0, 1), 28, 2)
	furnish(m, Vector3.new(-66, 0, -40), Vector3.new(-66, 0, 40), Vector3.new(-1, 0, 0), 40, 3)
	furnish(m, Vector3.new(66, 0, -40), Vector3.new(66, 0, 40), Vector3.new(1, 0, 0), 40, 4)
	if small then
		-- along the houses: the west and east sides of the plaza (above) have theirs; the park's sides, and the south
		-- sidewalk of the road left and right of the park's gate
		furnish(m, Vector3.new(-66, 0, 140), Vector3.new(-66, 0, 236), Vector3.new(1, 0, 0), 32, 3)
		furnish(m, Vector3.new(66, 0, 140), Vector3.new(66, 0, 236), Vector3.new(-1, 0, 0), 32, 4)
	else
	furnish(m, Vector3.new(-380, 0, -118), Vector3.new(-130, 0, -118), Vector3.new(0, 0, -1), 34, 5)
	furnish(m, Vector3.new(130, 0, -118), Vector3.new(380, 0, -118), Vector3.new(0, 0, -1), 34, 6)
	furnish(m, Vector3.new(-380, 0, 118), Vector3.new(-130, 0, 118), Vector3.new(0, 0, 1), 34, 7)
	furnish(m, Vector3.new(130, 0, 118), Vector3.new(380, 0, 118), Vector3.new(0, 0, 1), 34, 8)
	furnish(m, Vector3.new(-118, 0, -60), Vector3.new(-118, 0, 60), Vector3.new(-1, 0, 0), 30, 9)
	furnish(m, Vector3.new(118, 0, -60), Vector3.new(118, 0, 60), Vector3.new(1, 0, 0), 30, 10)
	furnish(m, Vector3.new(-200, 0, -204), Vector3.new(200, 0, -204), Vector3.new(0, 0, -1), 40, 11)
	-- telephone poles and utility boxes along the S street's far side
	for x = -360, 360, 90 do
		if math.abs(x) > 130 then
			prefab(kit("PropsPack/Telephone_Pole_01_A"), m, Vector3.new(x, CURB, 122), Vector3.new(0, 0, -1), "-Z", 0.8)
			part(m, "UtilityBox", Vector3.new(2.4, 3.6, 1.6), CFrame.new(x + 6, CURB + 1.8, 122), Color3.fromRGB(96, 112, 100), Enum.Material.Metal)
		end
	end
	prefab(kit("PropsPack/Bus_Stop_01_A"), m, Vector3.new(-160, CURB, 118), Vector3.new(0, 0, -1), "-Z", 1)
	end
	-- the corner kiosk
	prefab(kit("PropsPack/Kiosk_01_A"), m, Vector3.new(-66, CURB, 62), Vector3.new(0, 0, 1), "-Z", 1)
	-- parked cars on the N street's parking lane (the court's own three are on the S street)
	local cars = kit("Cars")
	local pack = cars and (cars:FindFirstChildWhichIsA("Model") or cars)
	if pack and not small then
		local list = {}
		for _, v in pack:GetChildren() do
			if v:IsA("BasePart") and v.Size.X < 20 then
				table.insert(list, v)
			end
		end
		for i, x in { -330, -250, -170, 170, 250, 330 } do
			local v = list[(i % math.max(1, #list)) + 1]
			if v then
				local car = v:Clone()
				car.Anchored = true
				car.CFrame = CFrame.new(x, ROAD_Y + car.Size.Y / 2, -108)
				car.Parent = m
				local cm = Instance.new("Model")
				cm.Parent = m
				car.Parent = cm
				snowCap(m, cm, 0.3)
			end
		end
	end

	------------------------------------------------------------------ the background city (two rows, fading out)
	-- (the small city: one row of 24 close behind the houses, and the lesson yard kept free)
	for ringNo, dist in (if small then { 330 } else { 470, 620 }) do
		local n = if small then 24 else 28
		for i = 0, n - 1 do
			local a = i / n * math.pi * 2 + ringNo * 0.11
			local at = Vector3.new(math.cos(a) * dist, ROAD_Y, math.sin(a) * dist * (if small then 1.05 else 0.8) + (if small then 89 else 0))
			if at.Z > 700 then
				continue
			end
			local h = rng:NextNumber(70, 150) + ringNo * 40
			tower(m, at, rng:NextNumber(40, 80), rng:NextNumber(40, 70), h, rng)
		end
	end
	-- the edge of the playable city: invisible walls beyond the last sidewalks
	if small then
		local S = SMALL
		local midZ, longZ = (S.north + S.south) / 2, S.south - S.north + 4
		for _, w in {
			{ Vector3.new(2, 80, 66), Vector3.new(-S.x - 3, 40, 92) }, { Vector3.new(2, 80, 66), Vector3.new(S.x + 3, 40, 92) },
			-- (behind the fronts: stairs and doorways stay open, nobody gets through a gap between two houses)
			{ Vector3.new(2, 80, longZ + 40), Vector3.new(-S.x - 14, 40, midZ) }, { Vector3.new(2, 80, longZ + 40), Vector3.new(S.x + 14, 40, midZ) },
			{ Vector3.new(S.x * 2 + 30, 80, 2), Vector3.new(0, 40, S.north - 14) }, { Vector3.new(S.x * 2 + 30, 80, 2), Vector3.new(0, 40, S.south + 14) },
		} do
			local wall = part(m, "CityEdge", w[1], CFrame.new(w[2]), Color3.new(1, 1, 1))
			wall.Transparency = 1
			wall.CanQuery = false
		end
		return
	end
	for _, w in { { Vector3.new(2, 60, 760), Vector3.new(-400, 30, 40) }, { Vector3.new(2, 60, 760), Vector3.new(400, 30, 40) }, { Vector3.new(800, 60, 2), Vector3.new(0, 30, -262) }, { Vector3.new(800, 60, 2), Vector3.new(0, 30, 340) } } do
		local wall = part(m, "CityEdge", w[1], CFrame.new(w[2]), Color3.new(1, 1, 1))
		wall.Transparency = 1
		wall.CanQuery = false
	end
end

ArenaWorld.buildCity = buildCity -- (also for a static check in Edit: builds into a model that is never parented)

function ArenaWorld.build(): Points
	moveOldWorld()
	winterLight()
	local place = Places.byId and Places.byId.City
	local m = Instance.new("Model")
	m.Name = "ArenaWorld"
	local c = Vector3.zero
	if T.CITY_V2 then
		buildCity(m)
	elseif place then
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
		elseif d.Name == "Bus" or d.Name == "Car" then
			d:Destroy() -- (2 Dec, owner: the bus and the car by the court are gone)
		end
	end
	-- the City's cars, cones and barriers out of the court and the lesson yard (the ground pieces stay)
	local GROUND = { Floor = true, Street = true, Sidewalk = true, Curb = true, YellowLine = true, LaneDash = true, Road_Intersection_01_A = true, WallN = true, WallS = true, WallE = true, WallW = true }
	for _, d in (if T.CITY_V2 then {} else m:GetChildren()) do -- (CITY V2 places nothing there: no clean-up)
		if not GROUND[d.Name] then
			local pos = if d:IsA("Model") then d:GetPivot().Position elseif d:IsA("BasePart") then d.Position else nil
			if pos and ((math.abs(pos.X) < 56 and math.abs(pos.Z) < 56) or (math.abs(pos.X) < 42 and pos.Z < -118 and pos.Z > -182)) then
				d:Destroy()
			end
		end
	end
	local function noStandIns()
		if (T :: any).CITY_PHONE_LITE then
			-- (7 Dec PHONE LAG, replaces the Persistent below) every big piece streams whole; the root streams normally
			for _, d in m:GetChildren() do
				if d:IsA("Model") and #d:GetDescendants() >= 12 then
					pcall(function()
						d.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
					end)
				end
			end
		elseif T.CITY_PERSIST and T.CITY_SMALL then
			-- (7 Dec JOIN FIX: a game script may not write LevelOfDetail ("lacking capability PluginOrOpenCloud"): the write
			-- threw, ArenaMain failed at boot and nothing was built, so a player fell from the sky. The stand-ins are switched
			-- off in the place file's sources instead (ServerStorage, in Edit); here only the streaming mode, and never fatal.)
			pcall(function()
				m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
			end)
		end
	end
	noStandIns()
	m.Parent = workspace
	-- (2 Dec, owner) no bus and no car by the court: some city pieces arrive after the build (loaded kits), so
	-- they are removed whenever they show up
	local function noVehicle(d: Instance)
		if d.Name == "Bus" or d.Name == "Car" then
			task.defer(function()
				d:Destroy()
			end)
		end
	end
	for _, d in m:GetChildren() do
		noVehicle(d)
	end
	m.ChildAdded:Connect(noVehicle)
	-- (2 Dec, owner: "the best FPS on phones") small or see-through pieces cast no shadow (lines, curbs, props,
	-- leaves, signs): the shadow pass was drawing ~12k parts; only big shapes keep theirs
	local lite = (T :: any).CITY_PHONE_LITE == true
	local minSide = if lite then ((T :: any).CITY_SHADOW_MIN or 10) else 4
	local function lightShadow(d: Instance)
		if lite and d:IsA("Light") then
			(d :: any).Shadows = false
		elseif d:IsA("BasePart") and d.CastShadow then
			local s = d.Size
			if math.max(s.X, s.Y, s.Z) < minSide or d.Transparency > 0.4 or s.Y < 0.6 then
				d.CastShadow = false
			end
		end
	end
	for _, d in m:GetDescendants() do
		lightShadow(d)
	end
	m.DescendantAdded:Connect(lightShadow)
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
	-- (2 Dec night polish) a crisp white boundary line 2 studs in from the court's edge, and a faint centre cross
	for _, s in { -1, 1 } do
		part(court, "CourtLine", Vector3.new(96, 0.04, 0.5), CFrame.new(centre + Vector3.new(0, 0.22, s * 48)), WHITE, Enum.Material.SmoothPlastic, false).CastShadow = false
		part(court, "CourtLine", Vector3.new(0.5, 0.04, 96), CFrame.new(centre + Vector3.new(s * 48, 0.22, 0)), WHITE, Enum.Material.SmoothPlastic, false).CastShadow = false
	end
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
			-- (on the S street's kerb lane; CITY V2: the lane is at z 78, below the curb)
			c2.CFrame = if T.CITY_V2 then CFrame.new(x, ROAD_Y + c2.Size.Y / 2, 78) else CFrame.new(centre + Vector3.new(x, c2.Size.Y / 2, H + 22))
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
	-- (CITY V2: the yard sits between the N street and the school street)
	local yardZ = if T.CITY_V2 then -170 else -150
	local yc = Vector3.new(0, groundAt(0, yardZ, m), yardZ)
	local yard = Instance.new("Model")
	yard.Name = "LessonYard"
	yard.Parent = m
	local slots, exit = lessonYard(yard, yc)
	-- spawn and bot spawns. (owner 2 Dec, CITY V2) every player spawns right beside the park's basketball court:
	-- (2 Dec UI repair: the owner saw spawns on snow by the sidewalk) now on the flat asphalt of the S street in front
	-- of the park, never on snow, a curb or a pile: 10 spots in two rows, each on the measured road height, facing the
	-- court; one invisible anchored marker each (ArenaSpawnPoints); ArenaCombat picks a free one. The bots stay on the
	-- plaza.
	local courtC = Vector3.new(0, CURB + 0.2, 190)
	local roadC = Vector3.new(0, groundAt(0, 104, m), 104)
	local spawnAt = if T.CITY_V2 then roadC + Vector3.new(0, 3, 0) else centre + Vector3.new(0, 3, 40)
	local spawnPoints: { CFrame } = {}
	if T.CITY_V2 then
		local marks = Instance.new("Folder")
		marks.Name = "ArenaSpawnPoints"
		marks.Parent = m
		for _, x in { -16, -8, 0, 8, 16 } do
			for _, z in { 100, 107 } do
				local g = groundAt(x, z, m)
				local at = Vector3.new(x, g + 3, z)
				local cf = CFrame.lookAt(at, Vector3.new(x, g + 3, courtC.Z))
				table.insert(spawnPoints, cf)
				local mk = part(marks, "SpawnPoint", Vector3.new(2, 0.1, 2), CFrame.new(x, g + 0.05, z), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, false)
				mk.Transparency = 1
			end
		end
	end
	-- SPREAD SPAWNS (owner 2 Dec: "spawn on the basketball court and the other court, spread over them"): a grid of
	-- candidate spots over the basketball court (x -22..22, z 156..224) and the plaza court (x -42..42, z -42..42); a
	-- spot is kept only on the court's own low floor (never snow, never a raised ring or a bench) with 5 studs of clear
	-- air above it. Each faces its court's middle. ArenaCombat picks one far from the other fighters.
	local spreadPoints: { CFrame } = {}
	if T.CITY_V2 then
		local areas = {
			{ xs = { -22, -13, -4, 5, 14, 22 }, zs = { 158, 168, 178, 190, 202, 212, 222 }, mid = courtC, top = CURB + 0.6 },
			{ xs = { -42, -30, -18, -6, 6, 18, 30, 42 }, zs = { -42, -30, -18, -6, 6, 18, 30, 42 }, mid = centre, top = g + 0.6 },
		}
		local down = RaycastParams.new()
		down.FilterType = Enum.RaycastFilterType.Include
		down.FilterDescendantsInstances = { m }
		local air = OverlapParams.new()
		air.FilterType = Enum.RaycastFilterType.Include
		air.FilterDescendantsInstances = { m }
		for _, a in areas do
			for _, x in a.xs do
				for _, z in a.zs do
					local hit = workspace:Raycast(Vector3.new(x, 80, z), Vector3.new(0, -200, 0), down)
					if hit and hit.Material ~= Enum.Material.Snow and hit.Position.Y <= a.top and hit.Position.Y > -2 then
						local y = hit.Position.Y
						local busy = false
						for _, p in workspace:GetPartBoundsInBox(CFrame.new(x, y + 3, z), Vector3.new(4, 5, 4), air) do
							if p.CanCollide and p.Transparency < 1 then
								busy = true
								break
							end
						end
						if not busy then
							local at = Vector3.new(x, y + 3, z)
							table.insert(spreadPoints, CFrame.lookAt(at, Vector3.new(a.mid.X, y + 3, a.mid.Z)))
						end
					end
				end
				task.wait()
			end
		end
	end
	local sp = Instance.new("SpawnLocation")
	sp.Name = "ArenaSpawn"
	sp.Anchored = true
	sp.Neutral = true
	sp.Duration = 0
	sp.Size = Vector3.new(6, 0.2, 6)
	sp.CFrame = if T.CITY_V2 then CFrame.lookAt(roadC + Vector3.new(0, 0.1, 0), Vector3.new(0, roadC.Y + 0.1, courtC.Z)) else CFrame.new(centre + Vector3.new(0, 0.3, 40))
	sp.Transparency = 1
	sp.CanCollide = false
	sp.Parent = m
	if T.CITY_V2 then
		-- (2 Dec UI repair) the place's own default SpawnLocation (Workspace.SpawnLocation at the plaza's middle) would
		-- win half the spawns; switched off while the arena runs, never deleted
		for _, d in workspace:GetDescendants() do
			if d:IsA("SpawnLocation") and d ~= sp then
				d.Enabled = false
			end
		end
	end
	noStandIns() -- (the court's and the yard's own pieces, built after the city)
	local bots = {}
	for i = 0, 5 do
		local a = math.rad(i * 60 + 30)
		local p = centre + Vector3.new(math.sin(a) * 30, 3, math.cos(a) * 30)
		bots[i + 1] = CFrame.lookAt(p, centre + Vector3.new(0, 3, 0))
	end
	return {
		center = centre,
		ground = g,
		spawn = CFrame.lookAt(spawnAt, if T.CITY_V2 then Vector3.new(spawnAt.X, spawnAt.Y, courtC.Z) else Vector3.new(centre.X, spawnAt.Y, centre.Z)),
		spawnPoints = spawnPoints,
		spreadPoints = spreadPoints,
		botSpawns = bots,
		lessonSlots = slots,
		lessonExit = CFrame.lookAt(exit.Position + Vector3.new(0, 0, 150 - 40), centre + Vector3.new(0, 3, 0)),
		folder = m,
	}
end

return ArenaWorld
