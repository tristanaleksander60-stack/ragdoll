--!strict
-- MechArms (23 Nov 2026, owner: "the wild mechanical arms standing at the spawn, press E to equip, they hang on your
-- back and you can pull ragdolls apart with them"). Our own design (a graphite backpack with four jointed steel
-- arms, orange bands and three-finger claws), not any film's. Each lab has a stand by the spawn with a display set
-- and a prompt: E puts a set on your back (E again takes it off). The arms are parts on Motor6D joints in your
-- character (massless, no collision); Client/MechArmsClient moves them on every screen (idle sway, and a reach
-- when they tear). Q (or the TEAR button on touch) asks to tear: the server checks you wear them, the body is a
-- lab dummy within REACH in a lab you may use, and the pace; then the next piece comes off (arms, legs, the head,
-- then in half: VitalsService.sever), every screen sees the arms reach, and a kill is a takedown.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Zones = require(Shared:WaitForChild("Zones"))

local MechArms = {}

MechArms.REACH = if (require(Shared:WaitForChild("Config")) :: any).ARMS_HURL then 26 else 16 -- studs from your middle to the body's (ARMS_HURL: further)
MechArms.HURL = 150 -- studs/s the arms throw a held body where you look (ARMS_HURL)
MechArms.HURL_UP = 55
MechArms.GAP = 0.7 -- s between two tears
MechArms.ORDER = { "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Head", "Waist" }
MechArms.STAND_ANGLE = -35 -- degrees from the spawn's facing (left)
MechArms.STAND_DISTANCE = 12
MechArms.STAND_SIDE = 8 -- studs beside the LIKE GOAL post

local GRAPHITE = Color3.fromRGB(46, 48, 54)
local STEEL = Color3.fromRGB(168, 172, 180)
local ORANGE = Color3.fromRGB(235, 120, 30)

local remote: RemoteEvent? = nil
local lastTear: { [Player]: number } = {}

local function lazy(name: string): any
	return require(script.Parent:WaitForChild(name)) :: any
end

-- (ARMS_PAID, owner 1 Dec "the mechanical arms cost Robux"): once Shop.OFFERS MechArmsPass has an id, the arms are the
-- pass's. Whoever had already earned them (ARMS_PLAY_MIN of play) at their first join after that keeps them for good:
-- ArmsKeep_v1 holds true/false per UserId, written once. Before the id exists nothing changes (play time unlocks them).
local function passOffer(): any?
	for _, o in (require(Shared:WaitForChild("Shop")) :: any).OFFERS do
		if o.key == "MechArmsPass" then
			return o
		end
	end
	return nil
end
function MechArms.paidLive(): boolean
	local o = passOffer()
	return (require(Shared:WaitForChild("Config")) :: any).ARMS_PAID == true and o ~= nil and (o.id or 0) ~= 0
end
local keep: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function loadKeep(player: Player)
	if not MechArms.paidLive() or game:GetService("RunService"):IsStudio() then
		return
	end
	task.spawn(function()
		local okD, ds = pcall(function()
			return game:GetService("DataStoreService"):GetDataStore("ArmsKeep_v1")
		end)
		if not okD then
			return
		end
		local key = tostring(player.UserId)
		local okG, v = pcall(function()
			return ds:GetAsync(key)
		end)
		if not okG then
			return
		end
		if type(v) == "boolean" then
			keep[player] = v
			return
		end
		local t0 = os.clock()
		while player.Parent and not lazy("ProgressService").isLoaded(player) and os.clock() - t0 < 30 do
			task.wait(0.5)
		end
		local played = lazy("ProgressService").playSecondsOf(player)
		if not player.Parent or type(played) ~= "number" then
			return -- (no profile read: decide another visit, never a wrong "no")
		end
		local need = (require(Shared:WaitForChild("Config")) :: any).ARMS_PLAY_MIN or 15
		local yes = played >= need * 60
		keep[player] = yes
		pcall(function()
			-- lihfolk-ignore: datastore-setasync-player (written once per UserId, a grandfather flag, never progress)
			ds:SetAsync(key, yes, { player.UserId })
		end)
	end)
end
-- Whether this player may wear the arms now, and why not (nil when they may).
function MechArms.mayWear(player: Player): (boolean, string?)
	if player:GetAttribute("MechArms") == true then
		return true, nil
	end
	if MechArms.paidLive() then
		if player:GetAttribute("Offer_MechArmsPass") == true or keep[player] == true then
			return true, nil
		end
		return false, "pass"
	end
	local need = (require(Shared:WaitForChild("Config")) :: any).ARMS_PLAY_MIN
	if type(need) == "number" and need > 0 then
		local played = lazy("ProgressService").playSecondsOf(player) or 0
		if played < need * 60 then
			return false, string.format("Play %d more min to unlock the MECHANICAL ARMS", math.max(1, math.ceil(need - played / 60)))
		end
	end
	return true, nil
end

local function event(): RemoteEvent
	local r = remote
	if r and r.Parent then
		return r
	end
	local remotes = ReplicatedStorage:FindFirstChild("Remotes") or ReplicatedStorage:WaitForChild("Remotes", 10) -- (23 Nov 2026: it was made before the Remotes folder, so the client never found it)
	local made = (remotes and remotes:FindFirstChild("MechArms")) :: RemoteEvent?
	if not made then
		local e = Instance.new("RemoteEvent")
		e.Name = "MechArms"
		e.Parent = remotes or ReplicatedStorage
		made = e
	end
	remote = made
	return made :: RemoteEvent
end

local function part(name: string, size: Vector3, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.Metal
	if shape then
		p.Shape = shape
	end
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	return p
end

-- One set: a backpack (the root, "Pack") and four arms. Each arm: Upper on a Motor6D "Shoulder<i>" from the pack,
-- Lower on a Motor6D "Elbow<i>" from Upper, a claw welded to Lower. The arm points along its parts' -Y at rest.
-- `anchored`: a display set on the stand.
function MechArms.build(anchored: boolean): Model
	-- (23 Nov 2026, owner: "the arms must face the right way on the body, and look more real"): the upper pair rises
	-- from the back, out over the shoulders and curls forward, claws ahead of you; the lower pair goes out and back,
	-- then down and forward to the ground like legs. Each segment is a steel tube with a hydraulic piston along it,
	-- dark joint housings with an orange ring, and a three-fingered claw with jointed fingers.
	local m = Instance.new("Model")
	m.Name = "MechArms"
	local pack = part("Pack", Vector3.new(1.7, 2, 0.8), GRAPHITE, Enum.Material.DiamondPlate)
	pack.Anchored = anchored
	pack.Parent = m
	m.PrimaryPart = pack
	local function decor(name: string, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?, on: BasePart, at: CFrame)
		local d = part(name, size, color, material, shape)
		d.Parent = m
		local w = Instance.new("Weld")
		w.Part0, w.Part1 = on, d
		w.C0 = at
		w.Parent = d
		return d
	end
	-- The pack: a spine plate, two vents and a core light-free orange band.
	decor("Spine", Vector3.new(0.5, 2.2, 0.35), STEEL, Enum.Material.Metal, nil, pack, CFrame.new(0, 0, 0.5))
	decor("Band", Vector3.new(1.75, 0.22, 0.85), ORANGE, Enum.Material.SmoothPlastic, nil, pack, CFrame.new(0, 0.45, 0))
	for _, x in { -0.5, 0.5 } do
		decor("Vent", Vector3.new(0.35, 0.6, 0.12), Color3.fromRGB(28, 29, 33), Enum.Material.Metal, nil, pack, CFrame.new(x, -0.45, 0.42))
	end
	-- (23 Nov 2026, owner: "the arms fold onto your back when you do not hold Q, not two hanging out in front"): at
	-- rest every forearm bends back behind you; holding Q, a pair reaches forward (Client/MechArmsClient).
	-- (pack space: +Z is behind the player, -Z ahead, +Y up; the sign of X is the side.)
	-- (24 Nov 2026, owner: the arms must not go through the ground: the lower pair folds out behind, well over it.)
	local ARMS = {
		{ at = Vector3.new(-0.65, 0.65, 0.45), up = Vector3.new(-0.55, 0.78, 0.3), low = Vector3.new(-0.3, 0.55, 0.78), upper = 3.0, lower = 3.6 },
		{ at = Vector3.new(0.65, 0.65, 0.45), up = Vector3.new(0.55, 0.78, 0.3), low = Vector3.new(0.3, 0.55, 0.78), upper = 3.0, lower = 3.6 },
		{ at = Vector3.new(-0.65, -0.55, 0.45), up = Vector3.new(-0.78, 0.15, 0.6), low = Vector3.new(-0.35, -0.25, 0.75), upper = 3.2, lower = 4.2 },
		{ at = Vector3.new(0.65, -0.55, 0.45), up = Vector3.new(0.78, 0.15, 0.6), low = Vector3.new(0.35, -0.25, 0.75), upper = 3.2, lower = 4.2 },
	}
	local DOWN = Vector3.new(0, -1, 0)
	local TUBE = CFrame.Angles(0, 0, math.rad(90)) -- (a cylinder's axis is X: turned onto the segment's Y)
	for i, s in ARMS do
		local aim = CFrame.fromRotationBetweenVectors(DOWN, s.up.Unit)
		decor("Joint" .. i, Vector3.one * 0.7, GRAPHITE, Enum.Material.Metal, Enum.PartType.Ball, pack, CFrame.new(s.at))
		-- The upper segment (the moving part: transparent core, the look welded on).
		local upper = part("Upper" .. i, Vector3.new(0.3, s.upper, 0.3), STEEL)
		upper.Transparency = 1
		upper.Parent = m
		local sm = Instance.new("Motor6D")
		sm.Name = "Shoulder" .. i
		sm.Part0, sm.Part1 = pack, upper
		sm.C0 = CFrame.new(s.at) * aim
		sm.C1 = CFrame.new(0, s.upper / 2, 0)
		sm.Parent = pack
		decor("Tube" .. i, Vector3.new(s.upper, 0.34, 0.34), STEEL, Enum.Material.Metal, Enum.PartType.Cylinder, upper, TUBE)
		decor("Piston" .. i, Vector3.new(s.upper * 0.7, 0.14, 0.14), Color3.fromRGB(215, 218, 224), Enum.Material.Metal, Enum.PartType.Cylinder, upper, CFrame.new(0, 0, 0.26) * TUBE)
		decor("Sleeve" .. i, Vector3.new(s.upper * 0.35, 0.2, 0.2), GRAPHITE, Enum.Material.Metal, Enum.PartType.Cylinder, upper, CFrame.new(0, s.upper * 0.2, 0.26) * TUBE)
		decor("Collar" .. i, Vector3.new(0.22, 0.48, 0.48), ORANGE, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, upper, CFrame.new(0, s.upper / 2 - 0.35, 0) * TUBE)
		decor("Knee" .. i, Vector3.one * 0.55, GRAPHITE, Enum.Material.Metal, Enum.PartType.Ball, upper, CFrame.new(0, -s.upper / 2, 0))
		-- The lower segment, bent at the elbow onto its own way (given in the pack's space).
		local lower = part("Lower" .. i, Vector3.new(0.26, s.lower, 0.26), STEEL)
		lower.Transparency = 1
		lower.Parent = m
		local em = Instance.new("Motor6D")
		em.Name = "Elbow" .. i
		em.Part0, em.Part1 = upper, lower
		em.C0 = CFrame.new(0, -s.upper / 2, 0) * CFrame.fromRotationBetweenVectors(DOWN, aim:VectorToObjectSpace(s.low.Unit))
		em.C1 = CFrame.new(0, s.lower / 2, 0)
		em.Parent = upper
		decor("Shin" .. i, Vector3.new(s.lower, 0.28, 0.28), STEEL, Enum.Material.Metal, Enum.PartType.Cylinder, lower, TUBE)
		decor("Rod" .. i, Vector3.new(s.lower * 0.6, 0.12, 0.12), Color3.fromRGB(215, 218, 224), Enum.Material.Metal, Enum.PartType.Cylinder, lower, CFrame.new(0, s.lower * 0.1, 0.22) * TUBE)
		decor("Ring" .. i, Vector3.new(0.18, 0.4, 0.4), ORANGE, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, lower, CFrame.new(0, s.lower / 2 - 0.3, 0) * TUBE)
		-- The claw: a palm and three fingers of two joints each, curled in.
		local palm = decor("Palm" .. i, Vector3.new(0.45, 0.4, 0.45), GRAPHITE, Enum.Material.Metal, nil, lower, CFrame.new(0, -s.lower / 2 - 0.15, 0))
		for f = 0, 2 do
			local around = CFrame.Angles(0, math.rad(f * 120), 0)
			local p1 = decor("Finger" .. i .. "_" .. f, Vector3.new(0.12, 0.5, 0.14), STEEL, Enum.Material.Metal, nil, palm,
				around * CFrame.new(0, -0.35, 0.2) * CFrame.Angles(math.rad(-25), 0, 0))
			decor("Tip" .. i .. "_" .. f, Vector3.new(0.1, 0.42, 0.12), Color3.fromRGB(40, 41, 46), Enum.Material.Metal, nil, p1,
				CFrame.new(0, -0.38, 0) * CFrame.Angles(math.rad(40), 0, 0) * CFrame.new(0, -0.15, 0))
		end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = anchored and d == pack
		end
	end
	return m
end

local function attach(player: Player)
	local character = player.Character
	local torso = character and character:FindFirstChild("UpperTorso")
	if not (character and torso and torso:IsA("BasePart")) then
		return
	end
	local old = character:FindFirstChild("MechArms")
	if old then
		old:Destroy()
	end
	local m = MechArms.build(false)
	local pack = m.PrimaryPart :: BasePart
	pack.CFrame = torso.CFrame * CFrame.new(0, 0.1, torso.Size.Z / 2 + 0.35)
	local w = Instance.new("Weld")
	w.Part0, w.Part1 = torso, pack
	w.C0 = CFrame.new(0, 0.1, torso.Size.Z / 2 + 0.35)
	w.Parent = pack
	m.Parent = character
end

local function detach(player: Player)
	local character = player.Character
	local m = character and character:FindFirstChild("MechArms")
	if m then
		m:Destroy()
	end
end

function MechArms.toggle(player: Player)
	if player:GetAttribute("MechArms") == true then
		player:SetAttribute("MechArms", nil)
		detach(player)
	else
		player:SetAttribute("MechArms", true)
		attach(player)
	end
end

local function floorAt(at: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = {}
	local dummies = Workspace:FindFirstChild("Dummies")
	if dummies then
		table.insert(skip, dummies)
	end
	params.FilterDescendantsInstances = skip
	local hit = Workspace:Raycast(at + Vector3.new(0, 40, 0), Vector3.new(0, -80, 0), params)
	return if hit then hit.Position else at
end

-- The stand by a lab's spawn: a round plinth, a short post with the display set on it, and the prompt.
function MechArms.buildStand(folder: Instance, origin: Vector3)
	-- (23 Nov 2026, owner: "move the stand out to the side, next to the like goal"): beside Playground's LIKE GOAL
	-- post (at -24, 18 times the lab spread), on the same line, facing the spawn the same way.
	local S = (require(Shared:WaitForChild("Config")) :: any).LAB_SPREAD or 1
	local post0 = origin + Vector3.new(-24 * S, 0, 18 * S)
	local toMid = Vector3.new(origin.X - post0.X, 0, origin.Z - post0.Z)
	local side = if toMid.Magnitude > 0.1 then toMid.Unit:Cross(Vector3.yAxis) else Vector3.xAxis
	local ground = floorAt(post0 + side * MechArms.STAND_SIDE)
	local dir = if toMid.Magnitude > 0.1 then -toMid.Unit else Vector3.zAxis
	local m = Instance.new("Model")
	m.Name = "MechArmsStand"
	local base = part("Plinth", Vector3.new(1, 5, 5), GRAPHITE, Enum.Material.Metal, Enum.PartType.Cylinder)
	base.Anchored, base.CanCollide, base.CanQuery = true, true, true
	base.CFrame = CFrame.new(ground + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
	base.Parent = m
	local ring = part("Ring", Vector3.new(0.3, 5.3, 5.3), ORANGE, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	ring.Anchored = true
	-- (Its top above the plinth's: no flicker.)
	ring.CFrame = CFrame.new(ground + Vector3.new(0, 0.93, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = m
	local post = part("Post", Vector3.new(0.7, 3.6, 0.7), STEEL)
	post.Anchored, post.CanCollide = true, true
	post.CFrame = CFrame.new(ground + Vector3.new(0, 2.8, 0))
	post.Parent = m
	local set = MechArms.build(true)
	local look = Vector3.new(dir.X, 0, dir.Z) -- (23 Nov 2026: it faces away from the spawn, so its arms spread towards you as you walk up)
	set:PivotTo(CFrame.lookAt(ground + Vector3.new(0, 5.4, 0), ground + Vector3.new(0, 5.4, 0) + look))
	set.Name = "Display"
	set.Parent = m
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "EquipMechArms"
	prompt.ActionText = "Equip / take off"
	prompt.ObjectText = "Mech Arms"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 12
	prompt.ClickablePrompt = false -- (23 Nov 2026: a clickable prompt took the mouse, the view could not turn near it)
	prompt.RequiresLineOfSight = false
	-- (The whole set takes the press, not only the thin post: a finger finds it.)
	local press = part("Press", Vector3.new(5, 8, 5), GRAPHITE)
	press.Anchored, press.Transparency = true, 1
	press.CFrame = CFrame.new(ground + Vector3.new(0, 4, 0))
	press.Parent = m
	prompt.Parent = press
	-- (23 Nov 2026: on a phone or tablet the stand only puts them on; a button on the screen takes them off.)
	prompt.Triggered:Connect(function(player: Player)
		-- (ARMS_PLAY_MIN, owner 29 Nov: the arms are earned by time played, not by likes: locked until the player has played
		-- that many minutes in all; the sign beside the stand says it.)
		-- (ARMS_PAID, owner 1 Dec: once the pass is on sale, the stand offers it to whoever has not got the arms.)
		local may, why = MechArms.mayWear(player)
		if not may then
			if why == "pass" then
				local o = passOffer()
				if o then
					pcall(function()
						game:GetService("MarketplaceService"):PromptGamePassPurchase(player, o.id)
					end)
				end
			elseif why then
				pcall(function()
					lazy("ProgressService").notice(player, why)
				end)
			end
			return
		end
		if player:GetAttribute("MechArms") == true then
			local okS, rec = pcall(function()
				return lazy("SessionStats").recordFor(player)
			end)
			if okS and rec and (rec.plat == "phone" or rec.plat == "tablet") then
				return
			end
		end
		MechArms.toggle(player)
	end)
	-- (ARMS_SIGN, owner 29 Nov: "a nice wooden sign in front of the spawn: X = Mechanical Arms, with a cool icon"): a plank
	-- sign on two posts beside the stand, facing the spawn, readable from both sides.
	local cfg = require(Shared:WaitForChild("Config")) :: any
	if cfg.ARMS_SIGN and type(cfg.ARMS_PLAY_MIN) == "number" then
		local wood, dark = Color3.fromRGB(150, 104, 64), Color3.fromRGB(96, 64, 38)
		local at = floorAt(ground + side * 6)
		local face = CFrame.lookAt(at, Vector3.new(origin.X, at.Y, origin.Z))
		local function plank(name: string, size: Vector3, cf: CFrame, colour: Color3, material: Enum.Material): Part
			local p = part(name, size, colour, material)
			p.Anchored, p.CanCollide, p.CanQuery, p.Massless = true, true, true, false
			p.CFrame = cf
			p.Parent = m
			return p
		end
		for _, sx in { -3.3, 3.3 } do
			plank("SignPost", Vector3.new(0.6, 7.6, 0.6), face * CFrame.new(sx, 3.8, 0), dark, Enum.Material.Wood)
		end
		local board = plank("ArmsSign", Vector3.new(6, 4.4, 0.4), face * CFrame.new(0, 5.2, 0), wood, Enum.Material.WoodPlanks)
		plank("ArmsSignTop", Vector3.new(7.4, 0.4, 0.7), face * CFrame.new(0, 7.6, 0), dark, Enum.Material.Wood)
		for _, sideFace in { Enum.NormalId.Front, Enum.NormalId.Back } do
			local gui = Instance.new("SurfaceGui")
			gui.Face = sideFace
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 50
			gui.LightInfluence = 1
			local list = Instance.new("UIListLayout")
			list.HorizontalAlignment = Enum.HorizontalAlignment.Center
			list.VerticalAlignment = Enum.VerticalAlignment.Center
			list.Parent = gui
			local top = if MechArms.paidLive() then "R$ " .. tostring((passOffer() :: any).robux) else string.format("PLAY %d MIN", cfg.ARMS_PLAY_MIN) -- (ARMS_PAID: the price)
			for i, line in { { top, 0.22, Color3.fromRGB(255, 236, 200) }, { "\u{1F9BE}", 0.4, Color3.new(1, 1, 1) }, { "MECHANICAL ARMS", 0.24, Color3.fromRGB(255, 255, 255) } } do
				local t = Instance.new("TextLabel")
				t.LayoutOrder = i
				t.BackgroundTransparency = 1
				t.Size = UDim2.fromScale(0.9, line[2] :: number)
				t.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
				t.TextScaled = true
				t.TextColor3 = line[3] :: Color3
				t.TextStrokeColor3 = Color3.fromRGB(60, 36, 20)
				t.TextStrokeTransparency = 0.3
				t.Text = line[1] :: string
				t.Parent = gui
			end
			gui.Parent = board
		end
	end
	m.WorldPivot = CFrame.lookAt(ground, Vector3.new(origin.X, ground.Y, origin.Z)) -- (ARMS_PLACE: the pivot stands on the floor, facing the way the sign reads)
	m.Parent = folder
end

-- (ARMS_PLACE, owner 29 Nov: "you cannot see the arms or the sign anywhere": the stand was built by the old ground
-- before the owner map laid its new ground, hills and buildings over it.) Once the map stands, the stand is moved onto
-- the floor at `at` (on top of whatever is there now), turned so the sign faces `face`.
function MechArms.place(stand: Model, at: Vector3, face: Vector3)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = { stand }
	local dummies = Workspace:FindFirstChild("Dummies")
	if dummies then
		table.insert(skip, dummies)
	end
	params.FilterDescendantsInstances = skip
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(at + Vector3.new(0, 60, 0), Vector3.new(0, -140, 0), params)
	local ground = if hit then hit.Position else at
	stand:PivotTo(CFrame.lookAt(ground, Vector3.new(face.X, ground.Y, face.Z)))
end

-- (23 Nov 2026, owner: "the ragdoll must not move while you hold one of its limbs"): a grab stops the body where
-- it stands (a command Home on the spot, CommandedBy -3, so it neither walks nor roams) until the tear, a let go,
-- or HOLD_MAX s.
MechArms.HOLD_MAX = 10
local held: { [Model]: { by: Player, home: any, look: any, at: number } } = {}
local function letGo(model: Model)
	local h = held[model]
	held[model] = nil
	if h and model.Parent then
		if model:GetAttribute("CommandedBy") == -3 then
			model:SetAttribute("CommandedBy", nil)
		end
		model:SetAttribute("Home", h.home)
		model:SetAttribute("HomeLook", h.look)
	end
end

-- (AUDIT 27 Nov 7: a token bucket per player on this remote: 10 calls a second, a burst of 20; the rest is dropped)
local tearBucket: { [Player]: { n: number, t: number } } = setmetatable({}, { __mode = "k" }) :: any
-- lihfolk-ignore: remote-unvalidated-args (kind is checked first: only TakeOff, Grab, Let, Throw and Tear pass)
local function onTear(player: Player, kind: unknown, target: unknown, asked: unknown)
	local now = os.clock()
	local bk = tearBucket[player] or { n = 20, t = now }
	bk.n = math.min(20, bk.n + (now - bk.t) * 10)
	bk.t = now
	tearBucket[player] = bk
	if bk.n < 1 then
		return
	end
	bk.n -= 1
	if kind == "Tear" and (require(Shared:WaitForChild("Config")) :: any).ARMS_STRETCH then
		return -- (ARMS_STRETCH, owner 29 Nov: the arms only stretch a limb, nothing is torn off)
	end
	if kind == "TakeOff" then
		if player:GetAttribute("MechArms") == true then
			MechArms.toggle(player)
		end
		return
	end
	if (kind ~= "Tear" and kind ~= "Grab" and kind ~= "Let" and kind ~= "Throw") or typeof(target) ~= "Instance" or not (target :: Instance):IsA("Model") then
		return
	end
	local model = target :: Model
	if player:GetAttribute("MechArms") ~= true or model:GetAttribute("IsDummy") ~= true or not model.Parent then
		return
	end
	if kind == "Let" then
		if held[model] and held[model].by == player then
			letGo(model)
		end
		return
	end
	-- (ARMS_HURL, owner 1 Dec "make the arms worth the money, never tear limbs off"): let go of a held body and the arms
	-- throw it the way you look (asked: a flat-ish direction), knocking it over; only a body you hold.
	if kind == "Throw" then
		local h = held[model]
		if not (h and h.by == player) then
			return
		end
		letGo(model)
		if not (require(Shared:WaitForChild("Config")) :: any).ARMS_HURL then
			return
		end
		local dir = if typeof(asked) == "Vector3" and (asked :: Vector3).Magnitude > 0.1 and (asked :: Vector3).Magnitude < 1e4 then (asked :: Vector3).Unit else nil
		local ch = player.Character
		local r = ch and ch:FindFirstChild("HumanoidRootPart")
		if not dir and r and r:IsA("BasePart") then
			dir = r.CFrame.LookVector
		end
		if not dir then
			return
		end
		local flat = Vector3.new(dir.X, math.clamp(dir.Y, -0.2, 0.6), dir.Z)
		flat = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
		local pelvis = model:FindFirstChild("LowerTorso")
		local point = if pelvis and pelvis:IsA("BasePart") then pelvis.Position else nil
		if point then
			event():FireAllClients("Reach", player, point)
		end
		pcall(function()
			lazy("DummyControl").push(model, flat * MechArms.HURL + Vector3.new(0, MechArms.HURL_UP, 0), player)
		end)
		if point then
			pcall(function()
				lazy("FxService").hit(point, 70, "Launch")
			end)
		end
		return
	end
	if kind == "Grab" then
		local ch = player.Character
		local r = ch and ch:FindFirstChild("HumanoidRootPart")
		local p = model:FindFirstChild("LowerTorso")
		if r and r:IsA("BasePart") and p and p:IsA("BasePart") and (p.Position - r.Position).Magnitude <= MechArms.REACH
			and Zones.mayEnter(player, Zones.plotAt(p.Position)) and not held[model] and model:GetAttribute("CommandedBy") == nil then
			held[model] = { by = player, home = model:GetAttribute("Home"), look = model:GetAttribute("HomeLook"), at = os.clock() }
			model.Destroying:Once(function() held[model] = nil end) -- AUDIT 41: no entry left for a destroyed body
			model:SetAttribute("CommandedBy", -3)
			model:SetAttribute("Home", p.Position)
			model:SetAttribute("HomeLook", r.Position)
			model:SetAttribute("PanicUntil", nil)
			task.delay(MechArms.HOLD_MAX, function()
				local h = held[model]
				if h and os.clock() - h.at >= MechArms.HOLD_MAX - 0.1 then
					letGo(model)
				end
			end)
		end
		return
	end
	local now = os.clock()
	if now - (lastTear[player] or -math.huge) < MechArms.GAP then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local pelvis = model:FindFirstChild("LowerTorso")
	if not (root and root:IsA("BasePart") and pelvis and pelvis:IsA("BasePart")) then
		return
	end
	if (pelvis.Position - root.Position).Magnitude > MechArms.REACH then
		return
	end
	if not Zones.mayEnter(player, Zones.plotAt(pelvis.Position)) or model:GetAttribute("InMachine") ~= nil then
		return
	end
	lastTear[player] = now
	local raw = model:GetAttribute("Severed")
	local gone = if type(raw) == "string" then raw else ""
	local piece: string? = nil
	-- (23 Nov 2026: the piece the player pulled off with the claw, when it is one that can still come off.)
	if type(asked) == "string" and table.find(MechArms.ORDER, asked) and not string.find("," .. gone .. ",", "," .. asked .. ",", 1, true) then
		piece = asked
	end
	for _, name in (if piece then {} else MechArms.ORDER) do
		if not string.find("," .. gone .. ",", "," .. name .. ",", 1, true) then
			piece = name
			break
		end
	end
	if not piece then
		return
	end
	local wasDead = model:GetAttribute("Vital") == "Dead"
	local partName = if piece == "Head" then "Head" elseif piece == "Waist" then "UpperTorso" elseif piece == "LeftArm" then "LeftUpperArm"
		elseif piece == "RightArm" then "RightUpperArm" elseif piece == "LeftLeg" then "LeftUpperLeg" else "RightUpperLeg"
	local at = model:FindFirstChild(partName)
	local point = if at and at:IsA("BasePart") then at.Position else pelvis.Position
	event():FireAllClients("Reach", player, point)
	task.delay(0.22, function()
		if not model.Parent then
			return
		end
		pcall(function()
			lazy("VitalsService").sever(model, piece :: string, point)
		end)
		letGo(model)
		event():FireAllClients("Torn", model, piece) -- (every screen: flesh strands from the stump to the piece)
		pcall(function()
			lazy("FxService").hit(point, 70, "Punch")
		end)
		task.delay(0.3, function()
			if not wasDead and model.Parent and model:GetAttribute("Vital") == "Dead" then
				pcall(function()
					lazy("ProgressService").addTakedowns(player, 1)
				end)
			end
		end)
	end)
end

function MechArms.start()
	if (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")) :: any).MECH_ARMS == false then
		return -- (map round 2, owner: "fjern de 4 arme, da de ikke virker længere")
	end
	-- (23 Nov 2026: never hold up the server's boot waiting for the Remotes folder: that stalled every lab ~10 s.)
	task.spawn(function()
		event().OnServerEvent:Connect(onTear)
	end)
	Players.PlayerAdded:Connect(loadKeep) -- (ARMS_PAID)
	for _, player in Players:GetPlayers() do
		loadKeep(player)
	end
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function()
			if player:GetAttribute("MechArms") == true then
				task.wait(0.5)
				attach(player)
			end
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function()
			if player:GetAttribute("MechArms") == true then
				task.wait(0.5)
				attach(player)
			end
		end)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastTear[player] = nil
		for m, h in held do
			if h.by == player then
				letGo(m)
			end
		end
	end)
end

return MechArms
