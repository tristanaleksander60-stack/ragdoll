--!strict
-- RAGDOLL FIGHTS' profile clock and the all-time board (master spec phase 4F).
--   Playtime: every player's record gains the seconds they spend here (once a minute, and the rest on leaving).
--   TOP FIGHTERS: all-time KOs in an OrderedDataStore (T.BOARD_STORE), written every BOARD_WRITE s for the players
--   whose KOs changed, the top 10 read every BOARD_REFRESH s and sent with "Board" when a window asks (PitQueue
--   "info" sends THE PIT's own board; "Board" is this one). Studio never writes (the data is memory-only there).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaCombat = require(script.Parent:WaitForChild("ArenaCombat"))
local ArenaData = require(script.Parent:WaitForChild("ArenaData"))

local ArenaBoard = {}

local since: { [Player]: number } = {}
local written: { [Player]: number } = {}
local top: { { name: string, kos: number, userId: number? } } = {}
local store: OrderedDataStore? = nil
local names: { [string]: string } = {} -- (user id -> name, asked once)

-- (7 Dec, owner: "rank the board by level") T.BOARD_BY_LEVEL replaces the all-time KOs: the board's score is the XP
-- (the level comes from it; XP also breaks ties) in its own store T.BOARD_LEVEL_STORE. The field stays `kos` (= score).
local BY_LEVEL = (T :: any).BOARD_BY_LEVEL == true
local function score(r: any): number
	return if BY_LEVEL then (r.xp or 0) else (r.kos or 0)
end
local function scoreText(n: number): string
	return if BY_LEVEL then "LEVEL " .. T.level(n) else tostring(n) .. " KOs"
end

local function addTime(p: Player)
	local t0 = since[p]
	if not t0 then
		return
	end
	local t = os.clock()
	local add = math.floor(t - t0)
	if add > 0 then
		since[p] = t0 + add
		ArenaData.edit(p, function(rec)
			rec.playtime += add
		end)
	end
end

local merged: () -> { any }
function ArenaBoard.send(p: Player)
	local list = merged()
	local ten = {}
	for i = 1, math.min(10, #list) do
		ten[i] = { name = list[i].name, kos = list[i].kos, userId = list[i].userId, txt = scoreText(list[i].kos or 0) }
	end
	ArenaCombat.send(p, "Board", { top = ten })
end

-- THE PODIUM (2 Dec, owner: "the leaderboard is a podium with the top 3 and their Roblox characters; remove the
-- old one"): three steps by the basketball court's gate (where the old sign stood), facing the court where everyone
-- spawns: #1 in the middle and highest (gold), #2 on its left (silver), #3 on its right (bronze), each with the
-- fighter's own Roblox avatar standing on it (Players:CreateHumanoidModelFromUserId; a street bot = a copy of its
-- body), idling, its name on a small plaque at its step (no floating display), and a gold TOP FIGHTERS banner behind. The all-time top by KOs;
-- while that list is empty (Studio, a new game) this server's fighters. A figure is only rebuilt when its fighter
-- changes. Redrawn every BOARD_PAINT s.
local BOARD_PAINT = 5 -- (3 Dec) was 15
-- (2 Dec, owner: "face the road, not right behind the lamp post") on the park's north edge, its front to the
-- street (z 92), clear of the park lamp at (-50, 135) and the court fence (x -30 from z 146)
local PODIUM_AT = Vector3.new(-38, 0, 130)
local PODIUM_FACE = Vector3.new(-38, 0, 92)
local IDLE = "rbxassetid://507766388" -- (Roblox's own R15 idle)
local STEPS = {
	{ x = 0, h = 4.2, color = Color3.fromRGB(255, 196, 46) },
	{ x = 6, h = 3, color = Color3.fromRGB(200, 206, 216) }, -- (+X of a frame facing you is on your left)
	{ x = -6, h = 2, color = Color3.fromRGB(205, 127, 70) },
}
local podium: Model? = nil
local podiumBase = CFrame.identity
local standing: { { key: string, model: Model?, label: TextLabel?, stats: TextLabel? } } = { { key = "" }, { key = "" }, { key = "" } }

local function buildPodium()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local world = workspace:FindFirstChild("ArenaWorld")
	params.FilterDescendantsInstances = if world then { world } else {}
	local hit = workspace:Raycast(PODIUM_AT + Vector3.new(0, 60, 0), Vector3.new(0, -120, 0), params)
	local gy = if hit then hit.Position.Y else 1
	local m = Instance.new("Model")
	m.Name = "TopFightersPodium"
	local base = CFrame.lookAt(Vector3.new(PODIUM_AT.X, gy, PODIUM_AT.Z), Vector3.new(PODIUM_FACE.X, gy, PODIUM_FACE.Z))
	podiumBase = base
	local function block(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = mat
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = m
		return p
	end
	-- the plinth all three stand on
	block("Plinth", Vector3.new(19, 0.6, 7.5), base * CFrame.new(0, 0.3, 0), Color3.fromRGB(44, 46, 54), Enum.Material.Concrete)
	for i, s in STEPS do
		local body = block("Step" .. i, Vector3.new(5.6, s.h, 5.6), base * CFrame.new(s.x, 0.6 + s.h / 2, 0), Color3.fromRGB(30, 31, 36), Enum.Material.SmoothPlastic)
		block("Trim" .. i, Vector3.new(5.9, 0.35, 5.9), base * CFrame.new(s.x, 0.6 + s.h - 0.17, 0), s.color, if i == 1 then Enum.Material.Foil else Enum.Material.Metal)
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 40
		g.LightInfluence = 0
		g.Parent = body
		local n = Instance.new("TextLabel")
		n.Size = UDim2.fromScale(0.7, 0.42)
		n.Position = UDim2.fromScale(0.15, 0.04)
		n.BackgroundTransparency = 1
		n.Font = Enum.Font.LuckiestGuy
		n.TextScaled = true
		n.TextColor3 = s.color
		n.TextStrokeTransparency = 0
		n.Text = tostring(i)
		n.Parent = g
		-- (2 Dec, owner: "no display over them, just their name on a little sign under them") a small metal plaque
		-- standing on the plinth's lip in front of the step, the name printed on it in ink
		local plaque = block("Plaque" .. i, Vector3.new(4.6, 1.6, 0.16), base * CFrame.new(s.x, 1.3, -3.1) * CFrame.Angles(math.rad(12), 0, 0), s.color, Enum.Material.Metal)
		plaque.CanCollide = false
		local pg = Instance.new("SurfaceGui")
		pg.Face = Enum.NormalId.Front
		pg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		pg.PixelsPerStud = 50
		pg.LightInfluence = 0.4
		pg.Parent = plaque
		local pl = Instance.new("TextLabel")
		pl.Size = UDim2.fromScale(0.92, 0.46)
		pl.Position = UDim2.fromScale(0.04, 0.06)
		pl.BackgroundTransparency = 1
		pl.Font = Enum.Font.FredokaOne
		pl.TextScaled = true
		pl.TextColor3 = Color3.fromRGB(18, 18, 22)
		pl.Text = "\u{2014}"
		pl.Parent = pg
		standing[i].label = pl
		-- (2 Dec, owner: "you can see the stats of the 3 on the podium") their numbers under the name
		local ps = Instance.new("TextLabel")
		ps.Size = UDim2.fromScale(0.92, 0.36)
		ps.Position = UDim2.fromScale(0.04, 0.56)
		ps.BackgroundTransparency = 1
		ps.Font = Enum.Font.FredokaOne
		ps.TextScaled = true
		ps.TextColor3 = Color3.fromRGB(40, 40, 46)
		ps.Text = ""
		ps.Parent = pg
		standing[i].stats = ps
	end
	-- the banner behind, on two posts
	for _, x in { -9, 9 } do
		block("Post", Vector3.new(0.6, 12, 0.6), base * CFrame.new(x, 6, 3.2), Color3.fromRGB(40, 42, 48), Enum.Material.Metal)
	end
	local banner = block("Banner", Vector3.new(18.6, 2.6, 0.4), base * CFrame.new(0, 11, 3.2), Color3.fromRGB(255, 196, 46), Enum.Material.SmoothPlastic)
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.LightInfluence = 0
	g.Parent = banner
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(0.94, 0.8)
	t.Position = UDim2.fromScale(0.03, 0.1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.LuckiestGuy
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(10, 10, 12)
	t.Text = "\u{1F451} TOP FIGHTERS"
	t.Parent = g
	m.Parent = workspace
	podium = m
end

-- THE OG STAND (7 Dec, owner: "a small place beside the leaderboard where you can claim an OG tag, under your name"): a
-- black and gold pedestal next to the podium with a button; the first press saves `og` and the tag shows at once, for
-- everyone and in every later visit (ArenaCombat.refreshTag). (Z: the keys round E are fighting moves.)
local OG_AT = Vector3.new(-22.5, 0, 130)
local function buildOgStand()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local world = workspace:FindFirstChild("ArenaWorld")
	params.FilterDescendantsInstances = if world then { world } else {}
	local hit = workspace:Raycast(OG_AT + Vector3.new(0, 60, 0), Vector3.new(0, -120, 0), params)
	local at = Vector3.new(OG_AT.X, if hit then hit.Position.Y else 1, OG_AT.Z)
	local base = CFrame.lookAt(at, at + Vector3.new(0, 0, -1)) -- (its front to the street, as the podium)
	local GOLD = Color3.fromRGB(255, 196, 46)
	local m = Instance.new("Model")
	m.Name = "OgStand"
	local function block(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = size
		p.CFrame = base * cf
		p.Color = color
		p.Material = mat
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = m
		return p
	end
	local function write(p: Part, face: Enum.NormalId, words: string, color: Color3, font: Enum.Font)
		local g = Instance.new("SurfaceGui")
		g.Face = face
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 50
		g.LightInfluence = 0
		g.Parent = p
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(0.9, 0.84)
		l.Position = UDim2.fromScale(0.05, 0.08)
		l.BackgroundTransparency = 1
		l.Font = font
		l.TextScaled = true
		l.TextColor3 = color
		l.Text = words
		l.Parent = g
	end
	block("Plinth", Vector3.new(6, 0.6, 6), CFrame.new(0, 0.3, 0), Color3.fromRGB(44, 46, 54), Enum.Material.Concrete)
	local body = block("Body", Vector3.new(4.4, 2.2, 3.4), CFrame.new(0, 1.7, 0), Color3.fromRGB(24, 25, 30), Enum.Material.SmoothPlastic)
	write(body, Enum.NormalId.Front, "GET YOUR TAG", GOLD, Enum.Font.LuckiestGuy)
	block("Trim", Vector3.new(4.7, 0.3, 3.7), CFrame.new(0, 2.9, 0), GOLD, Enum.Material.Foil)
	local plate = block("Plate", Vector3.new(4, 2.6, 0.5), CFrame.new(0, 4.45, 0), GOLD, Enum.Material.SmoothPlastic)
	write(plate, Enum.NormalId.Front, "OG", Color3.fromRGB(40, 26, 0), Enum.Font.LuckiestGuy)
	write(plate, Enum.NormalId.Back, "OG", Color3.fromRGB(40, 26, 0), Enum.Font.LuckiestGuy)
	local glow = Instance.new("PointLight")
	glow.Color = GOLD
	glow.Range = 12
	glow.Brightness = 1.2
	glow.Shadows = false
	glow.Parent = plate
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "CLAIM"
	prompt.ObjectText = "OG TAG"
	prompt.KeyboardKeyCode = Enum.KeyCode.Z
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonSelect -- (every other pad button is a move or the view)
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = body
	prompt.Triggered:Connect(function(p: Player)
		local r = ArenaData.get(p)
		if not r or not ArenaData.isLoaded(p) then
			ArenaCombat.send(p, "Toast", { text = "TRY AGAIN IN A MOMENT", color = "9AA0AA" })
			return
		end
		if r.og then
			ArenaCombat.send(p, "Toast", { text = "THE OG TAG IS ALREADY YOURS", color = "FFC83D" })
			return
		end
		ArenaData.edit(p, function(rec)
			rec.og = true
		end)
		ArenaCombat.profile(p)
		ArenaCombat.send(p, "Toast", { text = "OG TAG CLAIMED: IT IS UNDER YOUR NAME", color = "FFC83D" })
		ArenaCombat.event(p, "ArenaOgTag", 1, nil)
	end)
	m.Parent = workspace
end

-- a fighter's figure: the avatar from its user id, else a copy of a bot's body; anchored at the root, idling
local function figureFor(e: { [string]: any }): Model?
	local fig: Model? = nil
	if typeof(e.userId) == "number" and e.userId > 0 then
		pcall(function()
			fig = Players:CreateHumanoidModelFromUserId(e.userId)
		end)
	elseif typeof(e.model) == "Instance" and (e.model :: Instance):IsA("Model") and (e.model :: Model).Parent then
		local src = e.model :: Model
		local was = src.Archivable
		src.Archivable = true
		fig = src:Clone()
		src.Archivable = was
	end
	if not fig then
		return nil
	end
	local model = fig :: Model
	for _, d in model:GetDescendants() do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("BillboardGui") or d:IsA("Highlight") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Anchored = false
			d.Massless = true
		elseif d:IsA("Constraint") and not d:IsA("Motor6D") then
			d:Destroy()
		elseif d:IsA("Motor6D") then
			d.Enabled = true
		end
	end
	for _, name in { "GloveLeftHand", "GloveRightHand" } do
		local gl = model:FindFirstChild(name)
		if gl then
			gl:Destroy()
		end
		-- (the mesh glove hid the hand: shown again)
		local hand = model:FindFirstChild(string.sub(name, 6))
		local tr0 = hand and hand:GetAttribute("HandTr")
		if hand and hand:IsA("BasePart") and type(tr0) == "number" then
			hand.Transparency = tr0
		end
	end
	local h = model:FindFirstChildOfClass("Humanoid")
	if h then
		h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		h.PlatformStand = false
		h.EvaluateStateMachine = false
	end
	model:SetAttribute("Podium", true)
	return model
end

local function stand(i: number, e: { [string]: any }?)
	local slot = standing[i]
	local key = if e then tostring(e.userId or e.name) else ""
	local s = STEPS[i]
	if slot.label then
		(slot.label :: TextLabel).Text = if e then string.upper(tostring(e.name)) else "\u{2014}"
	end
	if slot.stats then
		local line = ""
		if e then
			line = scoreText(e.kos or 0)
			-- (a player on this server: their level, finishes and best streak too)
			local p = if e.userId then Players:GetPlayerByUserId(e.userId) else nil
			local r = if p then ArenaData.get(p) else nil
			if r then
				line = if BY_LEVEL
					then "LEVEL " .. tostring(T.level(r.xp)) .. " \u{00B7} " .. tostring(r.kos or 0) .. " KOs"
					else "LV " .. tostring(T.level(r.xp)) .. " \u{00B7} " .. line .. " \u{00B7} " .. tostring(r.finishers or 0) .. " FINISHES"
			end
		end
		(slot.stats :: TextLabel).Text = line
	end
	if slot.key == key then
		return
	end
	slot.key = key
	if slot.model then
		(slot.model :: Model):Destroy()
		slot.model = nil
	end
	local fig = if e then figureFor(e) else nil
	local top = podiumBase * CFrame.new(s.x, 0.6 + s.h, 0)
	local anchor = if fig then fig.PrimaryPart or fig:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if fig and anchor then
		local h = fig:FindFirstChildOfClass("Humanoid")
		local hip = if h then h.HipHeight + anchor.Size.Y / 2 else 3
		if h and h.RigType == Enum.HumanoidRigType.R6 then
			hip = 3
		end
		fig:PivotTo(top * CFrame.new(0, hip, 0)) -- (the podium's front faces the court, and so do they)
		anchor.Anchored = true
		fig.Parent = podium
		if h then
			local animator = h:FindFirstChildOfClass("Animator") or Instance.new("Animator")
			animator.Parent = h
			pcall(function()
				local a = Instance.new("Animation")
				a.AnimationId = IDLE
				local track = (animator :: Animator):LoadAnimation(a)
				track.Looped = true
				track:Play()
			end)
		end
		slot.model = fig
	elseif fig then
		fig:Destroy()
	end
end

-- (3 Dec, owner: "the podium must update correctly") the saved top was written every BOARD_WRITE s and read every
-- BOARD_REFRESH s (and never on leaving), so a player here passing someone took minutes to show, or never did. Now
-- the saved top is merged with this server's players and their KOs right now (the higher count wins, one entry per
-- user), so it moves the moment someone here passes the next one.
function merged(): { any }
	local byId: { [number]: any } = {}
	local list: { any } = {}
	for _, e in top do
		local copy = { name = e.name, kos = e.kos, userId = e.userId }
		if typeof(e.userId) == "number" then
			byId[e.userId] = copy
		end
		table.insert(list, copy)
	end
	for _, p in Players:GetPlayers() do
		local r = ArenaData.get(p)
		local kos = if r then score(r) else 0
		if kos > 0 then
			local e = byId[p.UserId]
			if e then
				e.kos = math.max(e.kos, kos)
			else
				table.insert(list, { name = p.Name, kos = kos, userId = p.UserId })
			end
		end
	end
	table.sort(list, function(a, b)
		if a.kos ~= b.kos then
			return a.kos > b.kos
		end
		return tostring(a.name) < tostring(b.name)
	end)
	return list
end

local function paintBoard()
	local list: { any } = merged()
	if #list == 0 then
		-- (no all-time list yet: this server's fighters by KOs this visit, players and the street crew)
		local live = {}
		for _, f in ArenaCombat.fighters do
			if not f.coachOf and not (f.bot and (f.bot :: any).coach) then
				local kos = 0
				if f.player then
					local r = ArenaData.get(f.player :: Player)
					kos = if r then score(r) else 0
				else
					kos = if BY_LEVEL then 25 * ((f.level or 1) - 1) ^ 2 else (f :: any).streak or 0
				end
				table.insert(live, { name = f.name, kos = kos, userId = if f.player then (f.player :: Player).UserId else nil, model = if f.player then nil else f.model })
			end
		end
		table.sort(live, function(a, b)
			if a.kos ~= b.kos then
				return a.kos > b.kos
			end
			return tostring(a.name) < tostring(b.name) -- (a steady order, so the figures do not swap on ties)
		end)
		list = live
	end
	for i = 1, 3 do
		stand(i, list[i])
	end
end

function ArenaBoard.start()
	pcall(function()
		store = DataStoreService:GetOrderedDataStore(if BY_LEVEL then (T :: any).BOARD_LEVEL_STORE else T.BOARD_STORE)
	end)
	task.delay(4, function()
		pcall(buildPodium)
		if T.OG_STAND then
			local made, why = pcall(buildOgStand)
			if not made then
				warn("[ArenaBoard] OG stand " .. tostring(why))
			end
		end
		while true do
			local ok, err = pcall(paintBoard)
			if not ok then
				warn("[ArenaBoard] podium " .. tostring(err))
			end
			task.wait(BOARD_PAINT)
		end
	end)
	local function joined(p: Player)
		since[p] = os.clock()
	end
	Players.PlayerAdded:Connect(joined)
	for _, p in Players:GetPlayers() do
		joined(p)
	end
	local prev = ArenaData.beforeLeave
	ArenaData.beforeLeave = function(p)
		if prev then
			prev(p)
		end
		addTime(p)
		since[p] = nil
		-- (3 Dec) their KOs go on the board as they leave (they used to be lost if they left between writes)
		local r = ArenaData.get(p)
		if store and not RunService:IsStudio() and r and score(r) > 0 and written[p] ~= score(r) then
			local s, uid, kos = store :: OrderedDataStore, p.UserId, math.floor(score(r))
			task.spawn(function()
				pcall(function()
					s:SetAsync(tostring(uid), kos)
				end)
			end)
		end
		written[p] = nil
	end
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(60)
			for p in since do
				if p.Parent == Players then
					addTime(p)
				end
			end
			if os.clock() - last >= T.BOARD_WRITE and store and not RunService:IsStudio() then
				last = os.clock()
				for p in since do
					local r = ArenaData.get(p)
					if r and ArenaData.isLoaded(p) and written[p] ~= score(r) and score(r) > 0 then
						written[p] = score(r)
						local kos = math.floor(score(r))
						local s = store :: OrderedDataStore
						task.spawn(function()
							local ok = pcall(function()
								s:SetAsync(tostring(p.UserId), kos)
							end)
							if not ok then
								written[p] = nil -- (try again on the next write)
							end
						end)
					end
				end
			end
		end
	end)
	task.spawn(function()
		while true do
			if store and not RunService:IsStudio() then
				pcall(function()
					local page = (store :: OrderedDataStore):GetSortedAsync(false, 10):GetCurrentPage()
					local list = {}
					for _, e in page do
						local name = names[e.key]
						if not name then
							name = tostring(e.key)
							pcall(function()
								name = Players:GetNameFromUserIdAsync(tonumber(e.key) :: number)
								names[e.key] = name
							end)
						end
						table.insert(list, { name = name, kos = e.value, userId = tonumber(e.key) })
					end
					top = list
				end)
			end
			task.wait(T.BOARD_REFRESH)
		end
	end)
end

return ArenaBoard
