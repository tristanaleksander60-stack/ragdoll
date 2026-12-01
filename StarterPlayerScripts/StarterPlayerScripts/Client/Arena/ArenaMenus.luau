--!strict
-- RAGDOLL FIGHTS' menus on this screen (ARENA_SPEC 11-13): SHOP (GLOVES, KO FX, PASSES), BAG (what you own, tap to
-- equip) and DAILY (the playtime gift, the group card, CODES), in our own look: a dark X-ray-film frame with bone-white
-- edges and a cyan glow line; each card has a rarity frame, the item, its NAME, one line and a price button (gold "$900",
-- green EQUIP, grey EQUIPPED). Every tap only asks the server (Buy / Equip / Claim / Group / Code); the server decides.
-- Also the KO FX you see on a KO (Bone Burst, Flatline, Bell; Stars is ArenaFx's default).

local Debris = game:GetService("Debris")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaFx = require(script.Parent:WaitForChild("ArenaFx"))

local ArenaMenus = {}

local player = Players.LocalPlayer
ArenaMenus.ask = function(_kind: string, _arg: any?) end

local gui: ScreenGui
local window: Frame? = nil
local openName: string? = nil
local tab = "GLOVES"
local profile: { [string]: any } = { cash = 0, gloves = { Tape = true }, glove = "Tape", kofx = { Stars = true }, fx = "Stars" }
local daily: { [string]: any } = { index = 1, total = #T.GIFTS, left = 120, label = "", group = false, groupDone = false, vip = false }
local dailyAt = os.clock()

local function corner(p: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = p
end

local function stroke(p: Instance, color: Color3, th: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = th
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p
end

local function label(parent: Instance, text: string, size: UDim2, pos: UDim2, color: Color3?, font: Enum.Font?): TextLabel
	local l = Instance.new("TextLabel")
	l.Size = size
	l.Position = pos
	l.BackgroundTransparency = 1
	l.Font = font or Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.Text = text
	l.Parent = parent
	return l
end

local function btn(parent: Instance, text: string, size: UDim2, pos: UDim2, color: Color3, fn: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = color
	b.AutoButtonColor = true
	b.Font = Enum.Font.FredokaOne
	b.TextScaled = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = text
	b.Parent = parent
	corner(b, 10)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.15, 0)
	pad.PaddingBottom = UDim.new(0.15, 0)
	pad.Parent = b
	b.Activated:Connect(function()
		ArenaFx.sound("click", nil, 0.4)
		fn()
	end)
	return b
end

local function close()
	if window then
		window:Destroy()
	end
	window = nil
	openName = nil
end

local FX_ICON = { Stars = "\u{2B50}", BoneBurst = "\u{1F9B4}", Flatline = "\u{1F4C8}", Bell = "\u{1F514}" }

local function card(parent: Instance, item: any, order: number)
	local f = Instance.new("Frame")
	f.LayoutOrder = order
	f.Size = UDim2.fromOffset(150, 190)
	f.BackgroundColor3 = Color3.fromRGB(28, 31, 40)
	f.Parent = parent
	corner(f, 14)
	stroke(f, T.RARITY[item.rarity] or T.BONE, 3)
	local pic = Instance.new("Frame")
	pic.Size = UDim2.fromOffset(74, 74)
	pic.Position = UDim2.new(0.5, -37, 0, 12)
	pic.BackgroundColor3 = if item.kind == "glove" then item.color else Color3.fromRGB(40, 44, 56)
	pic.Parent = f
	corner(pic, 37)
	label(pic, if item.kind == "glove" then "\u{270A}" else (FX_ICON :: any)[item.id] or "\u{2728}", UDim2.fromScale(0.7, 0.7), UDim2.fromScale(0.15, 0.15))
	if item.rarity == "legendary" then
		label(f, "\u{1F451}", UDim2.fromOffset(26, 26), UDim2.new(1, -30, 0, 4))
	end
	label(f, string.upper(item.name), UDim2.new(1, -12, 0, 26), UDim2.fromOffset(6, 92))
	label(f, item.line, UDim2.new(1, -12, 0, 18), UDim2.fromOffset(6, 120), Color3.fromRGB(190, 195, 205), Enum.Font.Gotham)
	local mine = if item.kind == "glove" then profile.gloves else profile.kofx
	local using = if item.kind == "glove" then profile.glove == item.id else profile.fx == item.id
	local text, color
	if using then
		text, color = "EQUIPPED", Color3.fromRGB(90, 94, 104)
	elseif type(mine) == "table" and mine[item.id] then
		text, color = "EQUIP", Color3.fromRGB(60, 170, 90)
	elseif item.price < 0 then
		text, color = "GROUP", Color3.fromRGB(90, 94, 104)
	else
		text, color = "$" .. tostring(item.price), Color3.fromHex("D9A21E")
	end
	btn(f, text, UDim2.new(1, -20, 0, 36), UDim2.new(0, 10, 1, -46), color, function()
		if using or item.price < 0 and not (type(mine) == "table" and mine[item.id]) then
			return
		end
		if type(mine) == "table" and mine[item.id] then
			ArenaMenus.ask("Equip", item.id)
		else
			ArenaMenus.ask("Buy", item.id)
		end
	end)
end

local function frame(title: string): (Frame, Frame)
	close()
	local w = Instance.new("Frame")
	w.Name = "ArenaWindow"
	w.AnchorPoint = Vector2.new(0.5, 0.5)
	w.Position = UDim2.fromScale(0.5, 0.5)
	w.Size = UDim2.fromScale(0.7, 0.72)
	w.BackgroundColor3 = T.INK
	w.BackgroundTransparency = 0.04
	w.ZIndex = 40
	w.Parent = gui
	corner(w, 18)
	stroke(w, T.BONE, 3)
	local sc = Instance.new("UISizeConstraint")
	sc.MaxSize = Vector2.new(900, 560)
	sc.Parent = w
	local glow = Instance.new("Frame")
	glow.Size = UDim2.new(1, -36, 0, 2)
	glow.Position = UDim2.fromOffset(18, 58)
	glow.BackgroundColor3 = T.CYAN
	glow.BorderSizePixel = 0
	glow.Parent = w
	label(w, title, UDim2.new(0.5, 0, 0, 40), UDim2.fromOffset(20, 10), T.BONE).TextXAlignment = Enum.TextXAlignment.Left
	label(w, "\u{1F4B5} $" .. tostring(profile.cash or 0), UDim2.new(0.3, 0, 0, 32), UDim2.new(0.55, 0, 0, 14), Color3.fromRGB(110, 255, 120))
	btn(w, "X", UDim2.fromOffset(44, 44), UDim2.new(1, -54, 0, 8), Color3.fromHex("C8323A"), close)
	local body = Instance.new("ScrollingFrame")
	body.Size = UDim2.new(1, -150, 1, -80)
	body.Position = UDim2.fromOffset(140, 70)
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.ScrollBarThickness = 6
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.CanvasSize = UDim2.new()
	body.Parent = w
	window = w
	return w, body
end

local function grid(body: Instance)
	local g = Instance.new("UIGridLayout")
	g.CellSize = UDim2.fromOffset(150, 190)
	g.CellPadding = UDim2.fromOffset(12, 12)
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.Parent = body
end

local function shop()
	local w, body = frame("SHOP")
	openName = "SHOP"
	for i, t in { "GLOVES", "KO FX", "PASSES" } do
		btn(w, t, UDim2.fromOffset(116, 44), UDim2.fromOffset(14, 70 + (i - 1) * 54), if tab == t then T.RED else Color3.fromRGB(50, 54, 66), function()
			tab = t
			shop()
		end)
	end
	grid(body)
	if tab == "PASSES" then
		local f = Instance.new("Frame")
		f.Size = UDim2.fromOffset(150, 190)
		f.BackgroundColor3 = Color3.fromRGB(28, 31, 40)
		f.Parent = body
		corner(f, 14)
		stroke(f, T.GOLD, 3)
		label(f, "\u{2B50}", UDim2.fromOffset(70, 70), UDim2.new(0.5, -35, 0, 12))
		label(f, "VIP", UDim2.new(1, -12, 0, 28), UDim2.fromOffset(6, 90), T.GOLD)
		label(f, "x1.5 CASH on everything", UDim2.new(1, -12, 0, 18), UDim2.fromOffset(6, 120), Color3.fromRGB(190, 195, 205), Enum.Font.Gotham)
		btn(f, if daily.vip then "OWNED" else "R$ VIP", UDim2.new(1, -20, 0, 36), UDim2.new(0, 10, 1, -46), if daily.vip then Color3.fromRGB(90, 94, 104) else Color3.fromRGB(40, 160, 80), function()
			if not daily.vip then
				MarketplaceService:PromptGamePassPurchase(player, T.VIP_PASS)
			end
		end)
		return
	end
	local kind = if tab == "GLOVES" then "glove" else "fx"
	for i, item in T.SHOP do
		if item.kind == kind and item.price >= 0 then
			card(body, item, i)
		end
	end
end

local function bag()
	local _, body = frame("BAG")
	openName = "BAG"
	grid(body)
	for i, item in T.SHOP do
		local mine = if item.kind == "glove" then profile.gloves else profile.kofx
		if type(mine) == "table" and mine[item.id] then
			card(body, item, i)
		end
	end
end

local function dailyWindow()
	local w, body = frame("DAILY")
	openName = "DAILY"
	body.Position = UDim2.fromOffset(20, 70)
	body.Size = UDim2.new(1, -40, 1, -80)
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 12)
	list.Parent = body
	-- the playtime gift
	local g = Instance.new("Frame")
	g.Size = UDim2.new(1, -10, 0, 110)
	g.BackgroundColor3 = Color3.fromRGB(28, 31, 40)
	g.Parent = body
	corner(g, 14)
	stroke(g, T.GOLD, 2)
	local left = math.max(0, (tonumber(daily.left) or 0) - (os.clock() - dailyAt))
	local done = (tonumber(daily.left) or 0) < 0
	label(g, "\u{1F381}", UDim2.fromOffset(80, 80), UDim2.fromOffset(14, 15))
	label(g, if done then "ALL GIFTS OPENED TODAY" else ("GIFT " .. tostring(daily.index) .. "/" .. tostring(daily.total) .. ": " .. tostring(daily.label)), UDim2.new(0.6, 0, 0, 36), UDim2.fromOffset(104, 16), Color3.new(1, 1, 1)).TextXAlignment = Enum.TextXAlignment.Left
	if not done then
		if left <= 0 then
			btn(g, "CLAIM", UDim2.fromOffset(160, 48), UDim2.new(1, -176, 0.5, -24), Color3.fromRGB(60, 170, 90), function()
				ArenaMenus.ask("Claim", nil)
				close()
			end)
		else
			label(g, string.format("READY IN %d:%02d", math.floor(left / 60), math.floor(left % 60)), UDim2.new(0.5, 0, 0, 30), UDim2.fromOffset(104, 60), T.GOLD).TextXAlignment = Enum.TextXAlignment.Left
		end
	end
	-- the group card (hidden while the group id is 0)
	if daily.group and not daily.groupDone then
		local c = Instance.new("Frame")
		c.Size = UDim2.new(1, -10, 0, 90)
		c.BackgroundColor3 = Color3.fromRGB(28, 31, 40)
		c.Parent = body
		corner(c, 14)
		stroke(c, Color3.fromRGB(60, 170, 90), 2)
		label(c, "JOIN THE GROUP \u{00B7} FREE CANDY GLOVES + $500", UDim2.new(0.65, 0, 0, 34), UDim2.fromOffset(16, 28)).TextXAlignment = Enum.TextXAlignment.Left
		btn(c, "JOIN", UDim2.fromOffset(140, 46), UDim2.new(1, -156, 0.5, -23), Color3.fromRGB(60, 170, 90), function()
			pcall(function()
				game:GetService("GroupService"):PromptJoinAsync(T.GROUP_ID)
			end)
			ArenaMenus.ask("Group", nil)
		end)
	end
	-- codes
	local k = Instance.new("Frame")
	k.Size = UDim2.new(1, -10, 0, 80)
	k.BackgroundColor3 = Color3.fromRGB(28, 31, 40)
	k.Parent = body
	corner(k, 14)
	stroke(k, T.CYAN, 2)
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(0.6, 0, 0, 46)
	box.Position = UDim2.fromOffset(16, 17)
	box.BackgroundColor3 = Color3.fromRGB(14, 16, 22)
	box.TextColor3 = Color3.new(1, 1, 1)
	box.PlaceholderText = "ENTER CODE"
	box.Font = Enum.Font.FredokaOne
	box.TextScaled = true
	box.ClearTextOnFocus = false
	box.Text = ""
	box.Parent = k
	corner(box, 10)
	btn(k, "REDEEM", UDim2.fromOffset(140, 46), UDim2.new(1, -156, 0, 17), Color3.fromHex("D9A21E"), function()
		local code = string.gsub(box.Text, "[^%w]", "")
		if #code > 0 and #code <= 32 then
			ArenaMenus.ask("Code", string.upper(code))
		end
		box.Text = ""
	end)
	label(body, "Like and favorite the game for more updates!", UDim2.new(1, -10, 0, 22), UDim2.new(), Color3.fromRGB(170, 175, 185), Enum.Font.Gotham)
	local _ = w
end

function ArenaMenus.open(name: string)
	if openName == name then
		close()
		return
	end
	if name == "SHOP" then
		shop()
	elseif name == "BAG" then
		bag()
	elseif name == "DAILY" then
		dailyWindow()
	else
		ArenaFx.banner(name .. " \u{00B7} SOON", T.BONE, 0.9)
	end
end

function ArenaMenus.close()
	close()
end

local function redraw()
	local n = openName
	if n then
		openName = nil
		ArenaMenus.open(n)
	end
end

function ArenaMenus.setProfile(p: { [string]: any })
	profile = p
	redraw()
end

function ArenaMenus.setDaily(d: { [string]: any })
	daily = d
	dailyAt = os.clock()
	if openName == "DAILY" then
		redraw()
	end
end

-- The DAILY button's chip: READY or the time to the next gift.
local function chipTick()
	local menu = gui:FindFirstChild("Menu")
	local b = menu and menu:FindFirstChild("DAILY")
	if not b then
		return
	end
	local chip = b:FindFirstChild("Chip") :: TextLabel?
	if not chip then
		local c = label(b, "", UDim2.fromOffset(54, 18), UDim2.new(1, -48, 0, -8), T.INK)
		c.Name = "Chip"
		c.BackgroundTransparency = 0
		c.BackgroundColor3 = T.GOLD
		corner(c, 8)
		chip = c
	end
	local left = (tonumber(daily.left) or 0) - (os.clock() - dailyAt)
	local c = chip :: TextLabel
	if (tonumber(daily.left) or 0) < 0 then
		c.Visible = false
	elseif left <= 0 then
		c.Visible = true
		c.Text = "READY"
		c.BackgroundColor3 = Color3.fromRGB(110, 255, 120)
	else
		c.Visible = true
		c.Text = string.format("%d:%02d", math.floor(left / 60), math.floor(left % 60))
		c.BackgroundColor3 = T.GOLD
	end
end

------------------------------------------------------------------------------------------------
-- KO FX (played at the victim on a KO by someone who equipped them)

function ArenaMenus.koFx(name: string?, victim: Model?)
	local root = victim and victim:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not name or not root then
		return
	end
	local pos = root.Position
	if name == "BoneBurst" then
		-- lihfolk-ignore: paid-random-no-policy (math.random only spreads visual bone pieces; nothing paid is random)
		for i = 1, 10 do
			local b = Instance.new("Part")
			b.Size = Vector3.new(0.3, 1.1, 0.3)
			b.Color = T.BONE
			b.Material = Enum.Material.SmoothPlastic
			b.CanCollide = false
			b.CanQuery = false
			b.CanTouch = false
			b.CFrame = CFrame.new(pos + Vector3.new(0, 1, 0)) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
			b.Parent = workspace
			b.AssemblyLinearVelocity = Vector3.new(math.random(-14, 14), math.random(18, 30), math.random(-14, 14))
			b.AssemblyAngularVelocity = Vector3.new(math.random(-10, 10), math.random(-10, 10), 0)
			Debris:AddItem(b, 1.6)
		end
		ArenaFx.sound("crack", root, 0.6)
	elseif name == "Flatline" then
		ArenaFx.pop(pos + Vector3.new(0, 4, 0), "\u{2014}\u{2014}\u{2571}\u{2572}\u{2014}\u{2014}\u{2014}", Color3.fromRGB(90, 255, 120), 1.6)
	elseif name == "Bell" then
		ArenaFx.sound("bell", root, 1, 0.8)
		local ring = Instance.new("Part")
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanQuery = false
		ring.CanTouch = false
		ring.Shape = Enum.PartType.Cylinder
		ring.Material = Enum.Material.Neon
		ring.Color = T.GOLD
		ring.Transparency = 0.3
		ring.Size = Vector3.new(0.2, 2, 2)
		ring.CFrame = CFrame.new(pos - Vector3.new(0, 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
		ring.Parent = workspace
		TweenService:Create(ring, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { Size = Vector3.new(0.2, 26, 26), Transparency = 1 }):Play()
		Debris:AddItem(ring, 0.8)
	end
end

function ArenaMenus.start(parent: ScreenGui)
	gui = parent
	task.spawn(function()
		while true do
			task.wait(1)
			pcall(chipTick)
			if openName == "DAILY" and (tonumber(daily.left) or 0) > 0 then
				local left = (tonumber(daily.left) or 0) - (os.clock() - dailyAt)
				if left <= 0 or math.floor(left) % 5 == 0 then
					redraw()
				end
			end
		end
	end)
end

return ArenaMenus
