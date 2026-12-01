--!strict
-- V6-7: things to buy on the maps (Config.MAP_SHOP). Showcase booths on the plaza and the open-air
-- maps: a stone pedestal under a soft spotlight, the item turning slowly on it (the client spins
-- what is tagged BoothSpin), its name, a one-line pitch and the price, and two prompts:
--   TRY  60 s free (once per item per visit; attribute Try_<key> = server time it ends)
--   BUY  Roblox's own purchase prompt (Shop.OFFERS id; OfferService delivers it and keeps
--        Offer_<key> right on join and after a purchase). Id 0 = no booth live, TEST in Studio.
-- The effects, for an owner or a TRY:
--   RainbowTrail / FireTrail  a trail behind the player (fire: flames at the feet too)
--   CrashSuit                 the yellow and black crash-test look
--   GoldDummies               the player's lab dummies in gold
--   RobotDog                  a robot dog that follows the player
--   Parrot                    a macaw on the player's shoulder
--   MegaTrampoline            a giant trampoline in the player's lab (bodies and players bounce)
--   GiantFan                  a giant fan at the back of the lab blowing dummies forward
--   SpiderDeluxe              the lab's spider in gold, spitting farther (LabCreatures reads it)
--   BoltCrate                 a product: 500 BOLTS (OfferService's grant)
-- Everything is cosmetic or lab fun: nothing here hurts other players (no pay-to-win).

local CollectionService = game:GetService("CollectionService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Shop = require(Shared:WaitForChild("Shop")) :: any
local Places = require(Shared:WaitForChild("Places")) :: any
local Systems = script.Parent

local MapShopService = {}

MapShopService.TRY_SECONDS = 60
MapShopService.TICK = 0.25
MapShopService.MAP_SIDE = 42 -- studs beside an open-air map's arrival path where its booth row stands

local function lazy(name: string): any
	return require(Systems:WaitForChild(name)) :: any
end

local ITEMS: { any } = {}
local BY_KEY: { [string]: any } = {}
for _, o in Shop.OFFERS do
	if o.map then
		table.insert(ITEMS, o)
		BY_KEY[o.key] = o
	end
end
MapShopService.ITEMS = ITEMS

local tried: { [Player]: { [string]: boolean } } = {}
local lastBuy: { [Player]: number } = {}

-- Whether the player has the item now (owned, or in a TRY).
function MapShopService.has(player: Player, key: string): boolean
	if player:GetAttribute("Offer_" .. key) == true then
		return true
	end
	local untilT = player:GetAttribute("Try_" .. key)
	return type(untilT) == "number" and untilT > Workspace:GetServerTimeNow()
end

-- The models an item needs on its pedestal and for its effect (place-file only: checked here).
local NEEDS: { [string]: { string } } = {
	RobotDog = { "PetRobotDog" }, Parrot = { "PetParrot" }, MegaTrampoline = { "Trampoline" },
	GiantFan = { "BigFan" }, SpiderDeluxe = { "MSpider" }, BoltCrate = { "Crate" },
}

-- (Review fix: never sold unless it is finished: an id, and every model it needs is in the place.)
local function sellable(o: any): boolean
	if (tonumber(o.id) or 0) <= 0 and not RunService:IsStudio() then
		return false
	end
	local assets = ServerStorage:FindFirstChild("V3Assets")
	for _, name in NEEDS[o.key] or {} do
		if not assets or not assets:FindFirstChild(name) then
			warn("[MapShop] " .. o.key .. " is not sold: the model " .. name .. " is missing")
			return false
		end
	end
	if (o.show == "Suit" or o.show == "GoldDummy" or o.show == "Trail" or o.show == "Fire") and not game:GetService("ReplicatedStorage"):FindFirstChild("DummySkin") then
		return false
	end
	return true
end
MapShopService.sellable = sellable

------------------------------------------------------------------------------------------------
-- Booths

local function part(into: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = into
	return p
end

-- The model on the pedestal (about `size` studs at its longest).
local function showpiece(o: any, at: CFrame, size: number, into: Instance): Model?
	local m: Model
	local assets = ServerStorage:FindFirstChild("V3Assets")
	local src = assets and assets:FindFirstChild(o.show)
	if src and src:IsA("Model") then
		m = src:Clone()
	elseif o.show == "Suit" or o.show == "GoldDummy" or o.show == "Trail" or o.show == "Fire" then
		-- (A display mannequin: a copy of the dummies' own sculpted skin rig, never a live body.)
		local skin = game:GetService("ReplicatedStorage"):FindFirstChild("DummySkin")
		if not skin or not skin:IsA("Model") then
			return nil
		end
		m = skin:Clone()
		for _, d in m:GetDescendants() do
			if d:IsA("LuaSourceContainer") or d:IsA("Humanoid") then
				d:Destroy()
			end
		end
		local colour = if o.show == "GoldDummy" then Color3.fromRGB(240, 196, 60) elseif o.show == "Suit" then Color3.fromRGB(250, 205, 40) else nil
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and colour then
				d.Color = if o.show == "Suit" and (string.find(d.Name, "Leg") or string.find(d.Name, "Foot") or string.find(d.Name, "Arm") or string.find(d.Name, "Hand")) then Color3.fromRGB(30, 30, 34) else colour
				if o.show == "GoldDummy" then
					d.Material = Enum.Material.Foil
				end
			end
		end
	else
		return nil
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	local _, s = m:GetBoundingBox()
	local longest = math.max(s.X, s.Y, s.Z)
	if longest > 0 then
		m:ScaleTo(m:GetScale() * size / longest)
	end
	m:PivotTo(at)
	local cf, s2 = m:GetBoundingBox()
	m:PivotTo(m:GetPivot() + Vector3.new(0, at.Position.Y - (cf.Position.Y - s2.Y / 2), 0))
	if o.show == "MSpider" then
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Color = Color3.fromRGB(230, 186, 60)
				d.Material = Enum.Material.Foil
			end
		end
	end
	if o.show == "Trail" or o.show == "Fire" then
		local torso = m:FindFirstChild("UpperTorso") or m:FindFirstChild("Torso")
		if torso and torso:IsA("BasePart") then
			local a0 = Instance.new("Attachment")
			a0.Position = Vector3.new(0, 1, 0)
			a0.Parent = torso
			local fx = Instance.new("ParticleEmitter")
			fx.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			fx.Color = if o.show == "Fire" then ColorSequence.new(Color3.fromRGB(255, 150, 40), Color3.fromRGB(255, 60, 30)) else ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 220, 120)), ColorSequenceKeypoint.new(1, Color3.fromRGB(90, 120, 255)) })
			fx.Rate = 30
			fx.Lifetime = NumberRange.new(1, 1.5)
			fx.Speed = NumberRange.new(2, 4)
			fx.Size = NumberSequence.new(0.6, 0)
			fx.Parent = a0
		end
	end
	CollectionService:AddTag(m, "BoothSpin")
	m.Parent = into
	return m
end

local function prompt(on: BasePart, action: string, object: string, key: Enum.KeyCode, order: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.KeyboardKeyCode = key
	p.HoldDuration = 0
	p.MaxActivationDistance = 12
	p.RequiresLineOfSight = false
	p.UIOffset = Vector2.new(0, order * 72)
	p.Parent = on
	return p
end

function MapShopService.buildBooth(o: any, at: CFrame, into: Instance): Model
	local booth = Instance.new("Model")
	booth.Name = "Booth_" .. o.key
	booth:SetAttribute("Offer", o.key)
	-- Pedestal: a round stone base, a dark top with a soft rim light, a spotlight from above.
	local base = part(booth, "Pedestal", Vector3.new(2.6, 7, 7), at * CFrame.new(0, 1.3, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(214, 210, 200), Enum.Material.Marble, Enum.PartType.Cylinder)
	local top = part(booth, "PedestalTop", Vector3.new(0.4, 7.6, 7.6), at * CFrame.new(0, 2.8, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(40, 42, 48), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	local rim = part(booth, "PedestalRim", Vector3.new(0.15, 7.9, 7.9), at * CFrame.new(0, 2.6, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 196, 90), Enum.Material.Neon, Enum.PartType.Cylinder)
	rim.CanCollide = false
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Bottom
	light.Angle = 50
	light.Brightness = 2.2
	light.Range = 18
	light.Color = Color3.fromRGB(255, 236, 210)
	local lamp = part(booth, "BoothLamp", Vector3.new(1, 0.4, 1), at * CFrame.new(0, 14, 0), Color3.fromRGB(30, 30, 34), Enum.Material.Metal)
	lamp.CanCollide = false
	light.Parent = lamp
	showpiece(o, at * CFrame.new(0, 3, 0), if o.show == "MSpider" then 7 elseif o.show == "Trampoline" or o.show == "BigFan" or o.show == "Suit" or o.show == "GoldDummy" or o.show == "Trail" or o.show == "Fire" then 7 else 5, booth)
	-- The sign: name, pitch, price (fixed text from Shop.OFFERS; nobody types here).
	local sign = Instance.new("BillboardGui")
	sign.Name = "BoothSign"
	sign.Size = UDim2.fromScale(11, 4.3) -- (in studs: it shrinks with distance, so neighbours never overlap)
	sign.StudsOffsetWorldSpace = Vector3.new(0, 11, 0)
	sign.MaxDistance = 70
	sign.Adornee = top
	local card = Instance.new("Frame")
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(22, 24, 30)
	card.BackgroundTransparency = 0.08
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 12)
	c.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 196, 90)
	stroke.Thickness = 1.5
	stroke.Parent = card
	local function line(text: string, y: number, h: number, size: number, color: Color3, weight: Enum.FontWeight)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = UDim2.new(0.05, 0, y / 86, 0)
		t.Size = UDim2.new(0.9, 0, h / 86, 0)
		t.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", weight)
		t.TextScaled = true
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = size
		cap.Parent = t
		t.TextColor3 = color
		t.TextWrapped = true
		t.Text = text
		t.Parent = card
	end
	line(string.upper(o.name), 6, 24, 20, Color3.fromRGB(255, 255, 255), Enum.FontWeight.Heavy)
	line(o.pitch or o.gives, 30, 30, 13, Color3.fromRGB(196, 202, 214), Enum.FontWeight.Medium)
	line(if (tonumber(o.id) or 0) > 0 then "\u{E002} " .. tostring(o.robux) else "TEST (no id yet) \u{E002} " .. tostring(o.robux), 60, 20, 16, Color3.fromRGB(120, 230, 140), Enum.FontWeight.Bold)
	card.Parent = sign
	sign.Parent = top
	local tryPrompt = if o.kind == "pass" then prompt(base, "Try 60 s free", o.name, Enum.KeyCode.T, 1) else nil
	local buyPrompt = prompt(base, "Buy", o.name, Enum.KeyCode.E, 0)
	local function near(player: Player): boolean
		local c = player.Character
		local r = c and c:FindFirstChild("HumanoidRootPart")
		return r ~= nil and r:IsA("BasePart") and (r.Position - base.Position).Magnitude < 16
	end
	buyPrompt.Triggered:Connect(function(player: Player)
		if near(player) then
			MapShopService.buy(player, o.key)
		end
	end)
	if tryPrompt then
		tryPrompt.Triggered:Connect(function(player: Player)
			if near(player) then
				MapShopService.try(player, o.key)
			end
		end)
	end
	booth.Parent = into
	return booth
end

-- Where the booths stand: a row by the plaza's front, a row by each open-air map's arrival.
local function spots(place: string, labOrigin: Vector3): Vector3?
	if place == "Plaza" then
		return labOrigin + Vector3.new(0, 0, 130) -- (in front of the plaza's boards and benches)
	end
	local ok, centre = pcall(function()
		return Places.floorCenter(labOrigin, place)
	end)
	local def = Places.byId and Places.byId[place]
	if ok and centre and def then
		return centre + Vector3.new(0, 0, (def.arrive or 100) - 34)
	end
	return nil
end

function MapShopService.build(labOrigin: Vector3)
	local root = Instance.new("Folder")
	root.Name = "MapBooths"
	local rows: { [string]: { any } } = {}
	for _, o in ITEMS do
		if sellable(o) then
			for _, place in o.places do
				rows[place] = rows[place] or {}
				table.insert(rows[place], o)
			end
		end
	end
	for place, list in rows do
		local at = spots(place, labOrigin)
		if at then
			local folder = Instance.new("Folder")
			folder.Name = place
			folder.Parent = root
			local gap = 16
			for i, o in list do
				-- (The plaza: a row across its front. A map: a row along the arrival path, 40 studs to its
				-- side, so the road and the arrival pad stay clear.)
				local step = (i - (#list + 1) / 2) * gap
				-- (The plaza: two columns at its sides, facing in, clear of the leaderboards at its front.)
				local side = if i % 2 == 1 then -1 else 1
				local offset = if place == "Plaza" then Vector3.new(side * 56, 0, -60 + math.floor((i - 1) / 2) * 16) else Vector3.new(MapShopService.MAP_SIDE, 0, step)
				local spot = at + offset
				-- (The ground itself, never a roof: the open-air maps stand on terrain; the plaza on parts.)
				local rp = RaycastParams.new()
				if place ~= "Plaza" then
					rp.FilterType = Enum.RaycastFilterType.Include
					rp.FilterDescendantsInstances = { Workspace.Terrain }
				end
				local ground = Workspace:Raycast(spot + Vector3.new(0, 120, 0), Vector3.new(0, -400, 0), rp)
				local y = if ground then ground.Position.Y else at.Y
				MapShopService.buildBooth(o, CFrame.new(spot.X, y, spot.Z) * CFrame.Angles(0, if place == "Plaza" then math.rad(side * 90) else math.rad(-90), 0), folder)
			end
		end
	end
	root.Parent = Workspace
	return root
end

------------------------------------------------------------------------------------------------
-- The weapon stand (PAID_EIGHT, owner 30 Nov: "a stand at the spawn where you can buy each of the 8 best weapons, or all
-- of them cheaper"). A wooden counter on the spawn plaza, to the side of the spawn (clear of the first two ragdolls 7
-- studs in front and the leaderboards behind): 8 weapons turning on their plinths and the gold ALL 8 box in the middle,
-- each with its name, its price and a Buy prompt (Roblox's own game pass prompt; OfferService opens the weapon). Fixed
-- text from Shop.OFFERS, nobody types here. Id 0 reads "Coming soon" live and is a TEST buy in Studio.

local STAND: { [string]: any } = {}
local STAND_LIST: { any } = {}
for _, o in Shop.OFFERS do
	if o.stand ~= nil then
		STAND[o.key] = o
		table.insert(STAND_LIST, o)
	end
end
table.sort(STAND_LIST, function(a, b)
	return a.stand < b.stand
end)

MapShopService.STAND_AT = Vector3.new(-23, 4, -145) -- (STAND_FREE 1 Dec: a free spot left-behind the spawn, facing it; placeStandFree moves it to the nearest free floor once the map stands) (from the lab's origin: the plaza is 4 high, the spawn at (0, -132))
MapShopService.STAND_GAP = 4 -- studs between two items
MapShopService.STAND_SPOT = Vector2.new(14, -88) :: Vector2? -- (1 Dec, measured free in a Play: (40, -70) had the picket rail through it, so the stand fell back by the spawn) (owner 1 Dec: on the lawn between the gate flagpole and the sandcastle, lab-relative X, Z; placeStandFree)
MapShopService.SPAWN_REL = Vector3.new(0, 4, -132) -- (the spawn from the lab origin, as LabOwnerMap passes it)

local function standLabel(on: BasePart, title: string, price: string, gold: boolean)
	local sign = Instance.new("BillboardGui")
	sign.Name = "StandSign"
	sign.Size = UDim2.fromScale(if gold then 4.6 else 3.8, 1.7) -- (in studs: it shrinks with distance)
	sign.StudsOffsetWorldSpace = Vector3.new(0, if gold then 4.4 else 3.6, 0)
	sign.MaxDistance = 50
	sign.LightInfluence = 0
	sign.Adornee = on
	local card = Instance.new("Frame")
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = if gold then Color3.fromRGB(60, 44, 10) else Color3.fromRGB(22, 24, 30)
	card.BackgroundTransparency = 0.1
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.2, 0)
	c.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 196, 90)
	stroke.Thickness = if gold then 2 else 1
	stroke.Parent = card
	for i, text in { title, price } do
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromScale(0.06, if i == 1 then 0.06 else 0.54)
		t.Size = UDim2.fromScale(0.88, if i == 1 then 0.46 else 0.4)
		t.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", if i == 1 then Enum.FontWeight.Heavy else Enum.FontWeight.Bold)
		t.TextScaled = true
		t.TextColor3 = if i == 1 then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(120, 230, 140)
		t.Text = text
		t.Parent = card
	end
	card.Parent = sign
	sign.Parent = on
end

-- The weapon on its plinth (the same models the hands hold: ReplicatedStorage N7Assets.Weapons), turning slowly.
local function standPiece(id: string, at: CFrame, into: Instance)
	local assets = game:GetService("ReplicatedStorage"):FindFirstChild("N7Assets")
	local weapons = assets and assets:FindFirstChild("Weapons")
	local src = weapons and weapons:FindFirstChild(id)
	if not (src and src:IsA("Model")) then
		return
	end
	local m = src:Clone()
	m.Name = "Show_" .. id
	for _, d in m:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
		end
	end
	local _, s = m:GetBoundingBox()
	local longest = math.max(s.X, s.Y, s.Z)
	if longest > 0 then
		m:ScaleTo(m:GetScale() * 2.8 / longest)
	end
	m:PivotTo(at)
	local cf, s2 = m:GetBoundingBox()
	m:PivotTo(m:GetPivot() + (at.Position - cf.Position) + Vector3.new(0, s2.Y / 2, 0))
	CollectionService:AddTag(m, "BoothSpin")
	m.Parent = into
end

function MapShopService.buildWeaponStand(into: Instance, origin: Vector3): Model?
	if not (Config :: any).PAID_EIGHT or #STAND_LIST == 0 then
		return nil
	end
	local studio = RunService:IsStudio()
	-- (PAID_LIVE: live, no stand until a pass is on sale: "Coming soon" over weapons everyone still has would only confuse)
	local anyLive = false
	for _, o in STAND_LIST do
		if (tonumber(o.id) or 0) > 0 then
			anyLive = true
		end
	end
	if not anyLive and not studio then
		return nil
	end
	local stand = Instance.new("Model")
	stand.Name = "WeaponStand"
	local base = origin + MapShopService.STAND_AT -- (the plaza floor under the counter's middle)
	-- (The floor itself where the map has one: the plaza's top, within a few studs of the plan's height.)
	local hit = Workspace:Raycast(base + Vector3.new(0, 20, 0), Vector3.new(0, -40, 0))
	if hit and math.abs(hit.Position.Y - base.Y) < 3 then
		base = Vector3.new(base.X, hit.Position.Y, base.Z)
	end
	-- (The counter faces the spawn, +X: its length runs along Z, its back board on the far side.)
	local face = CFrame.lookAt(base, base + Vector3.xAxis)
	-- (STAND_FREE, 1 Dec: two rows, 22 studs wide instead of one 38-stud row: the long one fitted nowhere on the spawn
	-- plaza without standing through something. Front row low, back row on a raised step.)
	local perRow = math.ceil(#STAND_LIST / 2)
	local length = perRow * MapShopService.STAND_GAP + 2
	local wood = Color3.fromRGB(122, 84, 52)
	part(stand, "Counter", Vector3.new(length, 3.2, 5.4), face * CFrame.new(0, 1.6, 0), wood, Enum.Material.WoodPlanks)
	part(stand, "CounterTop", Vector3.new(length + 0.4, 0.3, 5.8), face * CFrame.new(0, 3.35, 0), Color3.fromRGB(40, 42, 48), Enum.Material.SmoothPlastic)
	part(stand, "Riser", Vector3.new(length, 1.2, 2.6), face * CFrame.new(0, 4.1, 1.3), Color3.fromRGB(40, 42, 48), Enum.Material.SmoothPlastic)
	local back = part(stand, "BackBoard", Vector3.new(length, 6, 0.5), face * CFrame.new(0, 7.2, 2.8), Color3.fromRGB(30, 32, 38), Enum.Material.SmoothPlastic)
	for _, x in { -length / 2, length / 2 } do
		part(stand, "Post", Vector3.new(0.6, 12.6, 0.6), face * CFrame.new(x, 6.3, 2.8), wood, Enum.Material.Wood)
	end
	local title = part(stand, "Title", Vector3.new(16, 2.6, 0.4), face * CFrame.new(0, 11.8, 2.6), Color3.fromRGB(30, 32, 38), Enum.Material.SmoothPlastic)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.PixelsPerStud = 24
	sg.MaxDistance = 160
	sg.LightInfluence = 0
	local tt = Instance.new("TextLabel")
	tt.BackgroundTransparency = 1
	tt.Size = UDim2.fromScale(1, 1)
	tt.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Heavy)
	tt.TextScaled = true
	tt.TextColor3 = Color3.fromRGB(255, 200, 70)
	tt.Text = "WEAPON STAND"
	tt.Parent = sg
	sg.Parent = title
	local glow = Instance.new("SurfaceLight")
	glow.Face = Enum.NormalId.Front
	glow.Range = 10
	glow.Brightness = 1.2
	glow.Color = Color3.fromRGB(255, 226, 170)
	glow.Parent = back
	-- (The ALL 8 price beside what the 8 cost one by one.)
	local sum = 0
	for _, o in STAND_LIST do
		if o.weapon then
			sum += o.robux
		end
	end
	-- The items: the bundle in the middle, the weapons either side in their stand order.
	local order: { any } = {}
	local bundle: any = nil
	for _, o in STAND_LIST do
		if o.weapon then
			table.insert(order, o)
		else
			bundle = o
		end
	end
	-- (STAND_FREE two rows: the front row holds the first half with the bundle in its middle, the back row the rest)
	local front = math.ceil(#order / 2)
	local rows: { { any } } = { {}, {} }
	for i, o in order do
		table.insert(rows[if i <= front then 1 else 2], o)
	end
	if bundle then
		table.insert(rows[1], math.floor(#rows[1] / 2) + 1, bundle)
	end
	local placed: { { o: any, row: number, spot: CFrame } } = {}
	for r, row in rows do
		for i, o in row do
			local x = (i - (#row + 1) / 2) * MapShopService.STAND_GAP
			table.insert(placed, { o = o, row = r, spot = if r == 1 then face * CFrame.new(x, 3.5, -1.3) else face * CFrame.new(x, 4.7, 1.3) })
		end
	end
	for _, pl in placed do
		local o = pl.o
		local spot = pl.spot
		local plinth = part(stand, "Plinth_" .. o.key, Vector3.new(2.6, 0.3, 2.4), spot, Color3.fromRGB(20, 21, 26), Enum.Material.SmoothPlastic)
		local rim = part(stand, "Rim_" .. o.key, Vector3.new(2.8, 0.1, 2.6), spot * CFrame.new(0, -0.1, 0), Color3.fromRGB(255, 196, 90), Enum.Material.Neon)
		rim.CanCollide = false
		local live = (tonumber(o.id) or 0) > 0
		local price = if live then "\u{E002} " .. tostring(o.robux) elseif studio then "TEST \u{E002} " .. tostring(o.robux) else "Coming soon"
		if o.weapon then
			standPiece(o.weapon, spot * CFrame.new(0, 0.2, 0), stand)
			standLabel(plinth, string.upper(o.name), price, false)
		else
			local box = part(stand, "AllEightBox", Vector3.new(2.2, 1.8, 2.2), spot * CFrame.new(0, 1.1, 0), Color3.fromRGB(240, 196, 60), Enum.Material.Foil)
			box.CanCollide = false
			local bg = Instance.new("SurfaceGui")
			bg.Face = Enum.NormalId.Front -- (the side towards the spawn)
			bg.PixelsPerStud = 40
			bg.MaxDistance = 80
			bg.LightInfluence = 0
			local bt = tt:Clone()
			bt.Text = "ALL 8"
			bt.TextColor3 = Color3.fromRGB(60, 40, 0)
			bt.Parent = bg
			bg.Parent = box
			local save = if (live or studio) and sum > o.robux then string.format("  (save %d)", sum - o.robux) else ""
			standLabel(plinth, "ALL 8 WEAPONS", price .. save, true)
		end
		-- (STAND_FREE: the back row's labels stood behind the front row's: raised clear of them)
		if pl.row == 2 then
			local sign = plinth:FindFirstChild("StandSign")
			if sign and sign:IsA("BillboardGui") then
				sign.StudsOffsetWorldSpace += Vector3.new(0, 1.9, 0)
			end
		end
		-- (STAND_E, owner 1 Dec "you cannot buy at the stand, no press E shows": PromptGate hides every E panel for a click on
		-- the thing itself, here a thin plinth nobody found. Named StandBuy, PromptGate keeps its E panel, with the price.)
		local p = prompt(plinth, string.format("%s  R$ %d", if o.weapon then "Buy" else "Buy all 8", o.robux or 0), o.name, Enum.KeyCode.E, 0)
		p.Name = "StandBuy"
		p.MaxActivationDistance = 8
		p.Triggered:Connect(function(player: Player)
			local c = player.Character
			local r = c and c:FindFirstChild("HumanoidRootPart")
			if r and r:IsA("BasePart") and (r.Position - plinth.Position).Magnitude < 12 then
				MapShopService.buy(player, o.key)
			end
		end)
	end
	stand.WorldPivot = face -- (STAND_FREE: the pivot on the floor, LookVector = the counter's front)
	stand.Parent = into
	return stand
end

-- (STAND_FREE, owner 1 Dec "fix ASAP so things in the spawn do not stand on top of each other"): the counter stood at a
-- fixed spot from the plan, through the arms stand and its sign, the fountain and the plaza rail. Once the map stands,
-- it is moved to the nearest free floor round the spawn: nothing above the floor in its box (2 studs of room round it),
-- level floor under it, and never in the spawn camera's view (40 degrees each side of where the spawn faces), turned to
-- face the spawn. No free spot: it stays where it is.
function MapShopService.placeStandFree(stand: Model, spawnAt: Vector3, facing: Vector3?)
	if not stand.Parent then
		return false
	end
	local look = if facing and facing.Magnitude > 0.1 then Vector3.new(facing.X, 0, facing.Z).Unit else Vector3.zAxis
	local _, size = stand:GetBoundingBox()
	local long = math.max(size.X, size.Z)
	local deep = math.min(size.X, size.Z)
	local tall = size.Y
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = { stand }
	local dummies = Workspace:FindFirstChild("Dummies")
	if dummies then
		table.insert(skip, dummies)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	params.FilterDescendantsInstances = skip
	local rays = RaycastParams.new()
	rays.FilterType = Enum.RaycastFilterType.Exclude
	rays.FilterDescendantsInstances = skip
	rays.RespectCanCollide = true
	-- (measured 1 Dec in a Play: the open ground beyond the gate is a Baseplate, outside the lab; a rail's flat top read
	-- as floor: neither counts)
	local function floorAt(x: number, z: number): Vector3?
		local hit = Workspace:Raycast(Vector3.new(x, spawnAt.Y + 40, z), Vector3.new(0, -80, 0), rays)
		if hit and hit.Normal.Y > 0.95 and not string.find(hit.Instance.Name, "^Baseplate") and not string.find(hit.Instance.Name, "Rail") then
			return hit.Position
		end
		return nil
	end
	-- (owner 1 Dec "move it out between the flag and the sand tower so it does not take up so much of the spawn": first the
	-- lawn at STAND_SPOT (lab-relative, between the gate's flagpole and the sandcastle), facing the spawn gate; the lawn is
	-- the lab's own BaseplateEast, so this spot reads any flat floor)
	local spot = MapShopService.STAND_SPOT
	if spot then
		local base = spawnAt - MapShopService.SPAWN_REL
		local hit = Workspace:Raycast(Vector3.new(base.X + spot.X, spawnAt.Y + 40, base.Z + spot.Y), Vector3.new(0, -80, 0), rays)
		if hit and hit.Normal.Y > 0.95 then
			local pivot = CFrame.lookAt(hit.Position, Vector3.new(spawnAt.X, hit.Position.Y, spawnAt.Z))
			if #Workspace:GetPartBoundsInBox(pivot * CFrame.new(0, 1 + tall / 2, 0), Vector3.new(long + 2, tall, deep + 2), params) == 0 then
				stand:PivotTo(pivot)
				return true
			end
		end
	end
	-- (then the spawn plaza's own height, then any lab floor near it)
	for _, band in { 1.5, 12 } do
	for dist = 26, 110, 6 do
		for step = 0, 35 do
			local a = math.rad(step * 10)
			local dir = Vector3.new(math.sin(a), 0, math.cos(a))
			if dir:Dot(look) < math.cos(math.rad(40)) then
				local at = Vector3.new(spawnAt.X, 0, spawnAt.Z) + dir * dist
				local floor = floorAt(at.X, at.Z)
				if floor and math.abs(floor.Y - spawnAt.Y) < band then
					local pivot = CFrame.lookAt(floor, Vector3.new(spawnAt.X, floor.Y, spawnAt.Z))
					-- (the counter runs across the way it faces: its long side is the pivot's X)
					local box = pivot * CFrame.new(0, 1 + tall / 2, 0)
					local ok = #Workspace:GetPartBoundsInBox(box, Vector3.new(long + 4, tall, deep + 4), params) == 0
					-- (level floor at both ends too: never hanging off a step)
					local e1 = floorAt((pivot * CFrame.new(-long / 2, 0, 0)).Position.X, (pivot * CFrame.new(-long / 2, 0, 0)).Position.Z)
					local e2 = floorAt((pivot * CFrame.new(long / 2, 0, 0)).Position.X, (pivot * CFrame.new(long / 2, 0, 0)).Position.Z)
					if ok and e1 and e2 and math.abs(e1.Y - floor.Y) < 0.6 and math.abs(e2.Y - floor.Y) < 0.6 then
						stand:PivotTo(pivot)
						return true
					end
				end
			end
		end
	end
	end
	return false
end

------------------------------------------------------------------------------------------------
-- Try and buy

function MapShopService.try(player: Player, key: string): string?
	local o = BY_KEY[key]
	if not o or o.kind ~= "pass" then
		return "junk"
	end
	if player:GetAttribute("Offer_" .. key) == true then
		lazy("ProgressService").notice(player, "You own the " .. o.name .. " already!")
		return "owned"
	end
	-- (V9-0t review: already on, from a code's timed gift or a try: a TRY never cuts it short.)
	if MapShopService.has(player, key) then
		lazy("ProgressService").notice(player, "Your " .. o.name .. " is on already!")
		return "on"
	end
	local mine = tried[player] or {}
	tried[player] = mine
	if mine[key] then
		lazy("ProgressService").notice(player, "You tried the " .. o.name .. " this visit. Buy it to keep it!")
		return "tried"
	end
	mine[key] = true
	player:SetAttribute("Try_" .. key, Workspace:GetServerTimeNow() + MapShopService.TRY_SECONDS)
	lazy("ProgressService").notice(player, "60 seconds of the " .. o.name .. ": enjoy!")
	return nil
end

function MapShopService.buy(player: Player, key: string): string?
	local o = BY_KEY[key] or STAND[key] -- (PAID_EIGHT: the weapon stand's passes too)
	if not o then
		return "junk"
	end
	-- (Review fix: one buy a second per player, only next to a booth, and never while the server
	-- is closing; the delivery itself stays OfferService's, exactly once.)
	local now = os.clock()
	if now - (lastBuy[player] or -math.huge) < 1 then
		return "paced"
	end
	lastBuy[player] = now
	if not sellable(o) then
		if o.stand ~= nil then
			lazy("ProgressService").notice(player, "Coming soon!")
		end
		return "noid"
	end
	local okClosing, closing = pcall(function()
		return lazy("Purchases").isClosing()
	end)
	if okClosing and closing then
		return "closing"
	end
	if o.kind == "pass" and player:GetAttribute("Offer_" .. key) == true then
		lazy("ProgressService").notice(player, "You own the " .. o.name .. "!")
		return "owned"
	end
	if o.stand ~= nil then
		-- (PAID_EIGHT: already yours some other way, AllEight, an ALL pass or Everything: never sold twice)
		local PS = lazy("ProgressService")
		local Toys = require(Shared:WaitForChild("Toys")) :: any
		local all = true
		for _, id in (if o.weapon then { o.weapon } else Toys.PAID_EIGHT) do
			local t = Toys.byId[id]
			if t and not PS.isUnlocked(player, t, true) then
				all = false
			end
		end
		if all then
			PS.notice(player, if o.weapon then "The " .. o.name .. " is yours already!" else "All 8 are yours already!")
			return "owned"
		end
	end
	local id = tonumber(o.id) or 0
	if id <= 0 then
		if RunService:IsStudio() then
			-- (Studio: a TEST purchase through the same delivery as the real one.)
			local OfferService = lazy("OfferService")
			if o.kind == "pass" then
				OfferService.grantPass(player, key)
			else
				OfferService.deliver(player, key, "studio-" .. tostring(os.clock()), true)
			end
			return "test"
		end
		return "noid"
	end
	if o.kind == "pass" then
		MarketplaceService:PromptGamePassPurchase(player, id)
	else
		MarketplaceService:PromptProductPurchase(player, id)
	end
	return nil
end

------------------------------------------------------------------------------------------------
-- Effects

type Fx = { trail: Instance?, fire: Instance?, suit: boolean, dog: Model?, parrot: Model?, tramp: Model?, fan: Model? }
local active: { [Player]: Fx } = {}

local function rootOf(p: Player): BasePart?
	local c = p.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local function clone(name: string): Model?
	local assets = ServerStorage:FindFirstChild("V3Assets")
	local src = assets and assets:FindFirstChild(name)
	return if src and src:IsA("Model") then src:Clone() else nil
end

local function setTrail(p: Player, fx: Fx, on: boolean, fire: boolean)
	local slot = if fire then "fire" else "trail"
	local have = (fx :: any)[slot]
	if on and (not have or not have.Parent) then
		local r = rootOf(p)
		if not r then
			return
		end
		local holder = Instance.new("Folder")
		holder.Name = if fire then "FireTrail" else "RainbowTrail"
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, 1, 0)
		a0.Parent = r
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -1, 0)
		a1.Parent = r
		local t = Instance.new("Trail")
		t.Attachment0 = a0
		t.Attachment1 = a1
		t.Lifetime = 0.6
		t.LightEmission = 0.4
		t.Color = if fire then ColorSequence.new(Color3.fromRGB(255, 200, 60), Color3.fromRGB(255, 60, 20)) else ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 70)), ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 220, 70)), ColorSequenceKeypoint.new(0.66, Color3.fromRGB(80, 220, 120)), ColorSequenceKeypoint.new(1, Color3.fromRGB(80, 120, 255)) })
		t.Transparency = NumberSequence.new(0.2, 1)
		t.Parent = r
		if fire then
			local feet = Instance.new("Attachment")
			feet.Position = Vector3.new(0, -2.8, 0)
			feet.Parent = r
			local e = Instance.new("ParticleEmitter")
			e.Texture = "rbxasset://textures/particles/fire_main.dds"
			e.Color = ColorSequence.new(Color3.fromRGB(255, 170, 60), Color3.fromRGB(255, 70, 20))
			e.Size = NumberSequence.new(1.2, 0)
			e.Lifetime = NumberRange.new(0.4, 0.7)
			e.Speed = NumberRange.new(2, 4)
			e.Rate = 24
			e.LightEmission = 0.6
			e.Parent = feet
			holder:SetAttribute("Feet", true)
			local ref = Instance.new("ObjectValue")
			ref.Value = feet
			ref.Parent = holder
		end
		for _, x in { a0, a1, t } do
			local ref = Instance.new("ObjectValue")
			ref.Value = x
			ref.Parent = holder
		end
		holder.Parent = r
		;(fx :: any)[slot] = holder
	elseif not on and have then
		for _, ref in have:GetChildren() do
			if ref:IsA("ObjectValue") and ref.Value then
				ref.Value:Destroy()
			end
		end
		have:Destroy()
		;(fx :: any)[slot] = nil
	end
end

local SUIT_YELLOW = Color3.fromRGB(250, 205, 40)
local SUIT_BLACK = Color3.fromRGB(30, 30, 34)
local function setSuit(p: Player, fx: Fx, on: boolean)
	local c = p.Character
	if c and on and fx.suit then
		-- (Clothes that load after the suit went on are tucked away too.)
		for _, d in c:GetChildren() do
			if d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") then
				local keep = c:FindFirstChild("SuitClothes")
				if keep then
					d.Parent = keep
				end
			end
		end
	end
	if not c or fx.suit == on then
		return
	end
	fx.suit = on
	for _, d in c:GetChildren() do
		if d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") then
			if on then
				-- (Kept in a folder on the body, put back when the suit comes off.)
				local keep = c:FindFirstChild("SuitClothes") or Instance.new("Folder")
				keep.Name = "SuitClothes"
				keep.Parent = c
				d.Parent = keep
			end
		end
	end
	local keep = c:FindFirstChild("SuitClothes")
	if not on and keep then
		for _, cl in keep:GetChildren() do
			cl.Parent = c
		end
		keep:Destroy()
	end
	for _, d in c:GetChildren() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			if on then
				d:SetAttribute("SuitColor", d.Color)
				d.Color = if string.find(d.Name, "Leg") or string.find(d.Name, "Foot") or string.find(d.Name, "Hand") or string.find(d.Name, "Arm") then SUIT_BLACK elseif d.Name == "Head" then d.Color else SUIT_YELLOW
			else
				local was = d:GetAttribute("SuitColor")
				if typeof(was) == "Color3" then
					d.Color = was
				end
			end
		end
	end
end

local function labFolderOf(p: Player): Instance?
	local pg = Workspace:FindFirstChild("Playground")
	local Lab = lazy("Lab")
	for _, f in if pg then pg:GetChildren() else {} do
		local pad = f:FindFirstChild("CannonPad")
		if pad and pad:IsA("BasePart") and Lab.ownerAt(pad.Position) == p then
			return f
		end
	end
	return nil
end

local function setPet(p: Player, fx: Fx, which: string, on: boolean)
	-- (Review fix: no server PivotTo loop. The parrot is welded to the shoulder; the dog is a light
	-- physics body pulled after the player by AlignPosition/AlignOrientation, simulated by the
	-- player's own machine: smooth on every screen, nothing sent 15 times a second.)
	local have: Model? = if which == "dog" then fx.dog else fx.parrot
	local r = rootOf(p)
	if on and r and (not have or not have.Parent) then
		local m = clone(if which == "dog" then "PetRobotDog" else "PetParrot")
		if not m then
			return
		end
		local _, s = m:GetBoundingBox()
		local want = if which == "dog" then 3.4 else 1.6
		m:ScaleTo(m:GetScale() * want / math.max(s.X, s.Y, s.Z))
		local main = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
		if not main then
			m:Destroy()
			return
		end
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = false
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.Massless = true
				if d ~= main then
					local w = Instance.new("WeldConstraint")
					w.Part0 = main
					w.Part1 = d
					w.Parent = d
				end
			end
		end
		m.Name = if which == "dog" then "PetRobotDog" else "PetParrot"
		if which == "parrot" then
			m:PivotTo(r.CFrame * CFrame.new(1.4, 1.9, 0))
			local w = Instance.new("WeldConstraint")
			w.Part0 = r
			w.Part1 = main
			w.Parent = main
			m.Parent = p.Character
			fx.parrot = m
		else
			main.Massless = false
			m:PivotTo(r.CFrame * CFrame.new(3, -1.4, 4))
			local a0 = Instance.new("Attachment")
			a0.Parent = main
			local a1 = Instance.new("Attachment")
			a1.Name = "PetSpot"
			a1.Position = Vector3.new(3, -1.6, 4)
			a1.Parent = r
			local ap = Instance.new("AlignPosition")
			ap.Attachment0 = a0
			ap.Attachment1 = a1
			ap.MaxForce = 4000
			ap.Responsiveness = 18
			ap.Parent = main
			local ao = Instance.new("AlignOrientation")
			ao.Attachment0 = a0
			ao.Attachment1 = a1
			ao.Responsiveness = 20
			ao.Parent = main
			m.Parent = Workspace
			pcall(main.SetNetworkOwner, main, p)
			fx.dog = m
			m.Destroying:Once(function()
				a1:Destroy()
			end)
		end
	elseif not on and have then
		have:Destroy()
		if which == "dog" then
			fx.dog = nil
		else
			fx.parrot = nil
		end
	end
end

local function setLabThing(p: Player, fx: Fx, which: string, on: boolean)
	local have: Model? = if which == "tramp" then fx.tramp else fx.fan
	if on and (not have or not have.Parent) then
		local lab = labFolderOf(p)
		local pad = lab and lab:FindFirstChild("CannonPad")
		if not lab or not pad or not pad:IsA("BasePart") then
			return
		end
		local sp = (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")) :: any).LAB_SPREAD or 1
		local origin = pad.Position - Vector3.new(48 * sp, 0.5, 6 * sp) -- (the lab's origin, from its cannon pad; 0.37.18: the spread lab)
		if (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")) :: any).LAB_OWNERMAP then
			local cn = (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("PlanSpot")) :: any).at("Cannon", Vector2.new(-235, 335))
			origin = pad.Position - Vector3.new(cn.X, 0.5, cn.Y) -- (the cannon stands at OwnerMapPlan Cannon; M4: from the plan)
		end
		local m = clone(if which == "tramp" then "Trampoline" else "BigFan")
		if not m then
			return
		end
		local tramp10 = (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("LabLayout10")) :: any)
		local trampAt = if tramp10.on then Vector3.new(tramp10.TRAMPOLINE.X, 0, tramp10.TRAMPOLINE.Y) else Vector3.new(0, 0, 108) -- (LAB10: behind the spawn, inside the wall)
		local at = if which == "tramp" then CFrame.new(origin + trampAt) else CFrame.new(origin + (if (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")) :: any).LAB_OWNERMAP then (function() local f = (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("PlanSpot")) :: any).at("GiantFan", Vector2.new(150, -85)) return Vector3.new(f.X, 0, f.Y) end)() else Vector3.new(86, 0, -104))) -- (0.37.18, owner: "the fan in front of the portals": the car area's back corner)
		local _, s = m:GetBoundingBox()
		m:ScaleTo(m:GetScale() * (if which == "tramp" then 16 else 14) / math.max(s.X, s.Y, s.Z))
		m:PivotTo(at)
		local cf, s2 = m:GetBoundingBox()
		m:PivotTo(m:GetPivot() + Vector3.new(0, at.Position.Y - (cf.Position.Y - s2.Y / 2), 0))
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanTouch = false
			elseif d:IsA("LuaSourceContainer") then
				d:Destroy()
			end
		end
		m.Name = if which == "tramp" then "MegaTrampoline" else "GiantFan"
		m:SetAttribute("Owner", p.UserId)
		m.Parent = lab
		if which == "tramp" then
			fx.tramp = m
		else
			fx.fan = m
			if Config.FAN_10 then
				pcall(function()
					lazy("FanMachine").setup(m, p) -- (3.4: the dial, the blade, the roar, the dust cone, the score)
				end)
			end
		end
	elseif not on and have then
		have:Destroy()
		if which == "tramp" then
			fx.tramp = nil
		else
			fx.fan = nil
		end
	end
end

local GOLD = Color3.fromRGB(240, 196, 60)
local function goldDummies(p: Player, on: boolean)
	-- (Review fix: one rule each tick, living bodies only. A dead body's green (VitalsService) is
	-- left alone; it turns gold again once revived. The true colours are kept per part in GoldWas
	-- until put back on a living body.)
	local ok, list = pcall(function()
		return lazy("Lab").dummiesOf(p)
	end)
	for _, m in if ok then list else {} do
		if m:GetAttribute("Vital") == "Dead" then
			continue
		end
		for _, d in m:GetChildren() do
			if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
				local was = d:GetAttribute("GoldWas")
				if on then
					if was == nil then
						d:SetAttribute("GoldWas", d.Color)
					end
					if d.Color ~= GOLD then
						d.Color = GOLD
					end
				elseif typeof(was) == "Color3" then
					d.Color = was
					d:SetAttribute("GoldWas", nil)
				end
			end
		end
		m:SetAttribute("Gold", if on then true else nil)
	end
end

-- Bodies and players on the trampoline bounce; in front of the fan they are blown forward.
local function labMachines(p: Player, fx: Fx)
	local folder = Workspace:FindFirstChild("Dummies")
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local DummyControl = lazy("DummyControl")
	local function bodies(cf: CFrame, size: Vector3): { Model }
		params.FilterDescendantsInstances = if folder then { folder } else {}
		local seen, out = {}, {}
		for _, part in Workspace:GetPartBoundsInBox(cf, size, params) do
			local m = part:FindFirstAncestorOfClass("Model")
			while m and m.Parent ~= folder do
				m = m.Parent and m.Parent:FindFirstAncestorOfClass("Model") or nil
			end
			if m and not seen[m] and m:GetAttribute("InMachine") == nil then
				seen[m] = true
				table.insert(out, m)
			end
		end
		return out
	end
	local t = fx.tramp
	if t and t.Parent then
		local cf, s = t:GetBoundingBox()
		local top = cf * CFrame.new(0, s.Y / 2 + 2, 0)
		for _, m in bodies(top, Vector3.new(s.X, 5, s.Z)) do
			DummyControl.push(m, Vector3.new(0, 140, 0), p)
		end
		for _, pl in Players:GetPlayers() do
			local r = rootOf(pl)
			if r and (Vector3.new(r.Position.X, 0, r.Position.Z) - Vector3.new(cf.Position.X, 0, cf.Position.Z)).Magnitude < s.X / 2 and math.abs(r.Position.Y - top.Position.Y) < 4 then
				pcall(function()
					lazy("PlayerRagdoll").launch(pl, Vector3.new(0, 160, 0))
				end)
			end
		end
	end
	local f = fx.fan
	if f and f.Parent and not (Config.FAN_10 and lazy("FanMachine").active(f)) then
		local cf = f:GetPivot()
		local blowAt = CFrame.new(cf.Position + Vector3.new(0, 5, 30))
		for _, m in bodies(blowAt, Vector3.new(30, 10, 50)) do
			DummyControl.nudge(m, Vector3.new(0, 8, 26))
		end
	end
end

local function step(p: Player)
	if not p.Parent then
		return -- (left: PlayerRemoving cleaned up already; never make a new pet for them)
	end
	local fx = active[p]
	if not fx then
		fx = { trail = nil, fire = nil, suit = false, dog = nil, parrot = nil, tramp = nil, fan = nil }
		active[p] = fx
	end
	local f = fx :: Fx
	setTrail(p, f, MapShopService.has(p, "RainbowTrail"), false)
	setTrail(p, f, MapShopService.has(p, "FireTrail"), true)
	setSuit(p, f, MapShopService.has(p, "CrashSuit"))
	setPet(p, f, "dog", MapShopService.has(p, "RobotDog"))
	setPet(p, f, "parrot", MapShopService.has(p, "Parrot"))
	-- (OPEN_LAB, 30 Nov: in a shared lab a guest's lab passes go with the lab: the host shows each one once if the host or
	-- any guest owns it; a guest shows none of its own (its own lab was given back).)
	local guest = p:GetAttribute("SharedGuest") ~= nil
	local function groupHas(key: string): boolean
		if MapShopService.has(p, key) then
			return true
		end
		if p:GetAttribute("SharedHost") ~= true then
			return false
		end
		for _, o in Players:GetPlayers() do
			if o ~= p and o:GetAttribute("SharedGuest") == p.UserId and MapShopService.has(o, key) then
				return true
			end
		end
		return false
	end
	setLabThing(p, f, "tramp", not guest and groupHas("MegaTrampoline"))
	setLabThing(p, f, "fan", not guest and groupHas("GiantFan"))
	goldDummies(p, not guest and groupHas("GoldDummies") and not (require(script.Parent:WaitForChild("Owner")) :: any).isOwner(p) and p.UserId ~= game.CreatorId) -- (F45: the owner sees plain dummies, also when the game belongs to a group) -- (the owner owns every pass: theirs stay plain, the look everyone else sees)
	local lab = labFolderOf(p)
	if lab then
		lab:SetAttribute("SpiderDeluxe", if groupHas("SpiderDeluxe") then true else nil)
	end
	labMachines(p, f)
	end


function MapShopService.start(labOrigin: Vector3)
	if not Config.MAP_SHOP then
		return
	end
	task.delay(8, MapShopService.build, labOrigin) -- (after the open-air maps are built: booths stand on their ground)
	Players.PlayerRemoving:Connect(function(p)
		local fx = active[p]
		if fx then
			for _, m in { fx.dog, fx.parrot, fx.tramp, fx.fan } do
				if m then
					m:Destroy()
				end
			end
		end
		active[p] = nil
		tried[p] = nil
	end)
	Players.PlayerAdded:Connect(function(p)
		p.CharacterAdded:Connect(function()
			local fx = active[p]
			if fx then
				fx.trail, fx.fire, fx.suit = nil, nil, false -- (a new body gets them again)
			end
		end)
	end)
	for _, p in Players:GetPlayers() do
		p.CharacterAdded:Connect(function()
			local fx = active[p]
			if fx then
				fx.trail, fx.fire, fx.suit = nil, nil, false
			end
		end)
	end
	task.spawn(function()
		while true do
			task.wait(MapShopService.TICK)
			for _, p in Players:GetPlayers() do
				local ok, err = pcall(step, p)
				if not ok then
					warn("[MapShop] " .. tostring(err))
				end
			end
		end
	end)
end

function MapShopService.resetForTest(p: Player)
	tried[p] = nil
	for _, o in ITEMS do
		p:SetAttribute("Try_" .. o.key, nil)
	end
end

return MapShopService
