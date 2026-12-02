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
local top: { { name: string, kos: number } } = {}
local store: OrderedDataStore? = nil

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

function ArenaBoard.send(p: Player)
	ArenaCombat.send(p, "Board", { top = top })
end

-- THE PHYSICAL BOARD (2 Dec, owner: "a real leaderboard in the world"): a big sign by the spawn gate, the same look as
-- the menus (a gold banner, a dark board, heavy type): TOP FIGHTERS, the all-time top 10 by KOs; while that list is
-- empty (Studio, a new game) this server's fighters by KOs this visit. Redrawn every BOARD_PAINT s.
local BOARD_PAINT = 15
local BOARD_AT = Vector3.new(-44, 0, 138)
local BOARD_FACE = Vector3.new(0, 0, 190) -- (it faces the court, where everyone spawns)
local rows: { TextLabel } = {}

local function buildBoard()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local world = workspace:FindFirstChild("ArenaWorld")
	params.FilterDescendantsInstances = if world then { world } else {}
	local hit = workspace:Raycast(BOARD_AT + Vector3.new(0, 60, 0), Vector3.new(0, -120, 0), params)
	local gy = if hit then hit.Position.Y else 1
	local m = Instance.new("Model")
	m.Name = "TopFightersBoard"
	local base = CFrame.lookAt(Vector3.new(BOARD_AT.X, gy, BOARD_AT.Z), Vector3.new(BOARD_FACE.X, gy, BOARD_FACE.Z))
	local function block(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = mat
		p.CastShadow = false
		p.Parent = m
		return p
	end
	for _, x in { -8.5, 8.5 } do
		block("Post", Vector3.new(0.8, 17, 0.8), base * CFrame.new(x, 8.5, 0), Color3.fromRGB(40, 42, 48), Enum.Material.Metal)
	end
	local board = block("Board", Vector3.new(19, 12, 0.6), base * CFrame.new(0, 11, 0), Color3.fromRGB(30, 31, 36), Enum.Material.SmoothPlastic)
	local cap = block("Cap", Vector3.new(19.6, 0.6, 1.2), base * CFrame.new(0, 17.2, 0), Color3.fromRGB(255, 196, 46), Enum.Material.SmoothPlastic)
	local _ = cap
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.PixelsPerStud = 40
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.LightInfluence = 0
	g.Brightness = 1.4
	g.Parent = board
	local banner = Instance.new("Frame")
	banner.Size = UDim2.new(1, 0, 0.18, 0)
	banner.BackgroundColor3 = Color3.fromRGB(255, 196, 46)
	banner.BorderSizePixel = 0
	banner.Parent = g
	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(0.94, 0.8)
	title.Position = UDim2.fromScale(0.03, 0.1)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.LuckiestGuy
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(10, 10, 12)
	title.Text = "TOP FIGHTERS \u{00B7} KOS"
	title.Parent = banner
	local tape = Instance.new("Frame")
	tape.Size = UDim2.new(1, 0, 0.02, 0)
	tape.Position = UDim2.fromScale(0, 0.18)
	tape.BackgroundColor3 = Color3.fromRGB(10, 10, 12)
	tape.BorderSizePixel = 0
	tape.Parent = g
	rows = {}
	for i = 1, 10 do
		local col = (i - 1) // 5
		local row = (i - 1) % 5
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(0.46, 0, 0.14, 0)
		l.Position = UDim2.new(0.03 + col * 0.49, 0, 0.23 + row * 0.152, 0)
		l.BackgroundColor3 = if i <= 3 then Color3.fromRGB(58, 50, 26) else Color3.fromRGB(42, 44, 52)
		l.BorderSizePixel = 0
		l.Font = Enum.Font.FredokaOne
		l.TextScaled = true
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextColor3 = if i == 1 then Color3.fromRGB(255, 214, 64) elseif i <= 3 then Color3.fromRGB(235, 225, 200) else Color3.new(1, 1, 1)
		l.Text = ""
		l.Parent = g
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.2, 0)
		c.Parent = l
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0.04, 0)
		pad.PaddingRight = UDim.new(0.04, 0)
		pad.PaddingTop = UDim.new(0.12, 0)
		pad.PaddingBottom = UDim.new(0.12, 0)
		pad.Parent = l
		rows[i] = l
	end
	m.Parent = workspace
end

local function paintBoard()
	local list = top
	if #list == 0 then
		-- (no all-time list yet: this server's fighters by KOs this visit, players and the street crew)
		local live = {}
		for _, f in ArenaCombat.fighters do
			if not f.coachOf and not (f.bot and (f.bot :: any).coach) then
				local kos = 0
				if f.player then
					local r = ArenaData.get(f.player :: Player)
					kos = if r then r.kos else 0
				else
					kos = (f :: any).streak or 0
				end
				table.insert(live, { name = f.name, kos = kos })
			end
		end
		table.sort(live, function(a, b)
			return a.kos > b.kos
		end)
		list = live
	end
	for i, l in rows do
		local e = list[i]
		l.Text = if e then string.format("#%d  %s  \u{00B7}  %d", i, string.upper(tostring(e.name)), tonumber(e.kos) or 0) else string.format("#%d  \u{2014}", i)
	end
end

function ArenaBoard.start()
	pcall(function()
		store = DataStoreService:GetOrderedDataStore(T.BOARD_STORE)
	end)
	task.delay(4, function()
		pcall(buildBoard)
		while true do
			pcall(paintBoard)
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
					if r and ArenaData.isLoaded(p) and written[p] ~= r.kos and r.kos > 0 then
						written[p] = r.kos
						local kos = r.kos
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
						local name = tostring(e.key)
						pcall(function()
							name = Players:GetNameFromUserIdAsync(tonumber(e.key) :: number)
						end)
						table.insert(list, { name = name, kos = e.value })
					end
					top = list
				end)
			end
			task.wait(T.BOARD_REFRESH)
		end
	end)
end

return ArenaBoard
