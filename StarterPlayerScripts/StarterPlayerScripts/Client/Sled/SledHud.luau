--!strict
-- Ragdoll Sled Crash's HUD, phones first: the round's phase and clock at the top, your points and coins, four menu
-- buttons (SHOP, ALBUM, BOARD and the Christmas ADVENT), style pop-ups ("FLIP +250"), toasts, the BAIL button when
-- you are stuck, the top-3 podium after each round, and the menus themselves. Every button only asks the server
-- (Sled remote); what you own and earn comes back in "Profile".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Sled = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sled")
local SledConfig = require(Sled:WaitForChild("SledConfig"))
local SledBones = require(Sled:WaitForChild("SledBones"))
local SledItems = require(Sled:WaitForChild("SledItems"))

local SledHud = {}

local player = Players.LocalPlayer
local FONT = Enum.Font.FredokaOne
local DARK = Color3.fromRGB(18, 26, 44)

local gui: ScreenGui
local phaseLabel: TextLabel
local pointsLabel: TextLabel
local coinsLabel: TextLabel
local bail: TextButton
local panel: Frame? = nil
local panelKind = ""
local profile: { [string]: any } = {}
local board: { any } = {}
local state: { [string]: any } = { phase = "Lobby", endsAt = 0 }

SledHud.ask = nil :: ((string, any?) -> ())?

local function ask(kind: string, arg: any?)
	local a = SledHud.ask
	if a then
		a(kind, arg)
	end
end

local function corner(parent: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = parent
end

local function text(parent: Instance, t: string, size: UDim2, color: Color3?, font: Enum.Font?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Font = font or FONT
	l.TextScaled = true
	l.TextWrapped = true
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.6
	l.Text = t
	l.Parent = parent
	return l
end

local function pill(parent: Instance, t: string, size: UDim2, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.BackgroundColor3 = color
	b.Font = FONT
	b.TextScaled = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = t
	corner(b, 12)
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, 5)
	p.PaddingBottom = UDim.new(0, 5)
	p.PaddingLeft = UDim.new(0, 6)
	p.PaddingRight = UDim.new(0, 6)
	p.Parent = b
	b.Parent = parent
	return b
end

function SledHud.toast(t: string)
	local l = text(gui, t, UDim2.new(0.8, 0, 0, 34), Color3.new(1, 1, 1))
	l.AnchorPoint = Vector2.new(0.5, 1)
	l.Position = UDim2.new(0.5, 0, 1, -150)
	l.BackgroundTransparency = 0.3
	l.BackgroundColor3 = DARK
	corner(l, 10)
	local max = Instance.new("UISizeConstraint")
	max.MaxSize = Vector2.new(520, 34)
	max.Parent = l
	task.delay(2.6, function()
		TweenService:Create(l, TweenInfo.new(0.4), { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
		task.wait(0.45)
		l:Destroy()
	end)
end

function SledHud.style(t: string, points: number)
	local l = text(gui, if points > 0 then string.format("%s  +%d", t, points) else t, UDim2.new(0.7, 0, 0, 52), Color3.fromRGB(255, 220, 80))
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale(0.5, 0.32)
	l.TextStrokeTransparency = 0
	local max = Instance.new("UISizeConstraint")
	max.MaxSize = Vector2.new(600, 52)
	max.Parent = l
	TweenService:Create(l, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.22), TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(1.5, function()
		l:Destroy()
	end)
end

function SledHud.setState(s: { [string]: any })
	state = s
end

function SledHud.setScore(points: number)
	pointsLabel.Text = string.format("\u{2B50} %d", points)
end

function SledHud.setBoard(entries: { any })
	board = entries
	if panelKind == "Board" then
		SledHud.open("Board")
	end
end

function SledHud.setStuck(on: boolean)
	bail.Visible = on
end

-- MENUS ----------------------------------------------------------------------------------------------------------------

local function closePanel()
	if panel then
		panel:Destroy()
		panel = nil
	end
	panelKind = ""
end

local function newPanel(title: string): ScrollingFrame
	closePanel()
	local f = Instance.new("Frame")
	f.Name = "Panel"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.53)
	f.Size = UDim2.fromScale(0.9, 0.78)
	f.BackgroundColor3 = DARK
	f.BackgroundTransparency = 0.03
	corner(f, 16)
	local max = Instance.new("UISizeConstraint")
	max.MaxSize = Vector2.new(620, 560)
	max.Parent = f
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(120, 190, 255)
	stroke.Thickness = 2
	stroke.Parent = f
	local head = text(f, title, UDim2.new(1, -70, 0, 40), Color3.fromRGB(255, 220, 120))
	head.Position = UDim2.fromOffset(14, 6)
	head.TextXAlignment = Enum.TextXAlignment.Left
	local x = pill(f, "X", UDim2.fromOffset(44, 40), Color3.fromRGB(190, 60, 60))
	x.AnchorPoint = Vector2.new(1, 0)
	x.Position = UDim2.new(1, -8, 0, 6)
	x.Activated:Connect(closePanel)
	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromOffset(10, 52)
	list.Size = UDim2.new(1, -20, 1, -60)
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollBarThickness = 8
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, 6)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = list
	list.Parent = f
	f.Parent = gui
	panel = f
	return list
end

-- One row: a name, a line under it, and a button on the right (nil = none).
local function row(list: Instance, name: string, sub: string, buttonText: string?, color: Color3?, onPress: (() -> ())?)
	local r = Instance.new("Frame")
	r.BackgroundColor3 = Color3.fromRGB(32, 44, 70)
	r.Size = UDim2.new(1, -6, 0, 58)
	corner(r, 10)
	local n = text(r, name, UDim2.new(0.62, 0, 0, 28), Color3.new(1, 1, 1))
	n.Position = UDim2.fromOffset(10, 4)
	n.TextXAlignment = Enum.TextXAlignment.Left
	local s = text(r, sub, UDim2.new(0.62, 0, 0, 20), Color3.fromRGB(170, 190, 220), Enum.Font.GothamMedium)
	s.Position = UDim2.fromOffset(10, 33)
	s.TextXAlignment = Enum.TextXAlignment.Left
	if buttonText then
		local b = pill(r, buttonText, UDim2.new(0.33, 0, 0, 44), color or Color3.fromRGB(50, 150, 80))
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.new(1, -7, 0.5, 0)
		if onPress then
			b.Activated:Connect(onPress)
		else
			b.AutoButtonColor = false
		end
	end
	r.Parent = list
end

local function heading(list: Instance, t: string)
	local h = text(list, t, UDim2.new(1, 0, 0, 28), Color3.fromRGB(140, 200, 255))
	h.TextXAlignment = Enum.TextXAlignment.Left
end

local function shop()
	local list = newPanel("\u{1F6F7} SHOP")
	local coins = tonumber(profile.coins) or 0
	local live = if type(profile.shopLive) == "table" then profile.shopLive else {}
	heading(list, "SLEDS (coins from broken bones)")
	local tiers = if type(profile.tiers) == "table" then profile.tiers else {}
	for _, t in SledItems.TIERS do
		local owned = tiers[t.id] == true
		local using = profile.tier == t.id
		row(list, t.name, t.text, if using then "RIDING" elseif owned then "USE" else string.format("%d \u{1FA99}", t.price), if using then Color3.fromRGB(80, 90, 110) elseif owned or coins >= t.price then Color3.fromRGB(50, 150, 80) else Color3.fromRGB(90, 90, 100), if using then nil else function()
			ask(if owned then "EquipTier" else "BuyTier", t.id)
		end)
	end
	heading(list, "SLED LOOKS")
	local looks = if type(profile.looks) == "table" then profile.looks else {}
	for _, l in SledItems.LOOKS do
		if looks[l.id] then
			local using = profile.look == l.id
			row(list, l.name, "Cosmetic", if using then "USING" else "USE", if using then Color3.fromRGB(80, 90, 110) else Color3.fromRGB(50, 150, 80), if using then nil else function()
				ask("EquipLook", l.id)
			end)
		end
	end
	heading(list, "SKELETON SKINS (your X-ray)")
	local skins = if type(profile.skins) == "table" then profile.skins else {}
	for _, s in SledItems.SKINS do
		if skins[s.id] then
			local using = profile.skin == s.id
			row(list, s.name .. " Skeleton", "Shows in your autopsy", if using then "USING" else "USE", if using then Color3.fromRGB(80, 90, 110) else Color3.fromRGB(50, 150, 80), if using then nil else function()
				ask("EquipSkin", s.id)
			end)
		end
	end
	if live.passes then
		heading(list, "PACKS (cosmetic only)")
		local passes = if type(profile.passes) == "table" then profile.passes else {}
		for _, p in SledItems.PASSES do
			local owned = passes[p.key] == true
			row(list, p.name, p.gives, if owned then "OWNED" else "R$ " .. p.price, if owned then Color3.fromRGB(80, 90, 110) else Color3.fromRGB(40, 120, 200), if owned then nil else function()
				ask("Buy", p.key)
			end)
		end
	end
	if live.products then
		heading(list, "EXTRAS")
		for _, p in SledItems.PRODUCTS do
			row(list, p.name, p.text, "R$ " .. p.price, Color3.fromRGB(40, 120, 200), function()
				ask("Buy", p.key)
			end)
		end
		row(list, "Replay FX left", string.format("%d", tonumber(profile.fx) or 0), nil)
	end
end

local function album()
	local list = newPanel("\u{1F480} SKELETON ALBUM")
	local have: { [string]: boolean } = {}
	if type(profile.album) == "table" then
		for _, id in profile.album do
			have[tostring(id)] = true
		end
	end
	local bones, parts = SledBones.albumCount(have)
	heading(list, string.format("%d / %d bones  \u{00B7}  %d / %d body parts complete", bones, SledBones.TOTAL, parts, #SledBones.PARTS))
	for _, p in SledBones.PARTS do
		local n = 0
		local missing = {}
		for i, name in p.bones do
			if have[SledBones.boneId(p.id, i)] then
				n += 1
			else
				table.insert(missing, name)
			end
		end
		local done = n == #p.bones
		row(list, (if done then "\u{2705} " else "") .. p.label, if done then "Complete!" else "Still whole: " .. table.concat(missing, ", "), string.format("%d/%d", n, #p.bones), if done then Color3.fromRGB(200, 160, 40) else Color3.fromRGB(70, 80, 100))
	end
end

local function boardPanel()
	local list = newPanel("\u{1F3C6} TODAY'S HILL")
	heading(list, string.upper(tostring(workspace:GetAttribute("SledHill") or "")) .. ": " .. tostring(workspace:GetAttribute("SledHillText") or ""))
	if #board == 0 then
		row(list, "Nobody yet", "Finish a round to get on today's board", nil)
	end
	for i, e in board do
		row(list, string.format("%d. %s", i, tostring(e.name)), "best round today", tostring(e.score), if i == 1 then Color3.fromRGB(200, 160, 40) else Color3.fromRGB(70, 80, 100))
	end
	local stats = if type(profile.stats) == "table" then profile.stats else {}
	heading(list, string.format("You: best round %d  \u{00B7}  %d crashes  \u{00B7}  %d bones  \u{00B7}  %d finishes", tonumber(stats.best) or 0, tonumber(stats.crashes) or 0, tonumber(stats.bones) or 0, tonumber(stats.finishes) or 0))
end

local function advent()
	local list = newPanel("\u{1F384} ADVENT CALENDAR")
	local a = if type(profile.advent) == "table" then profile.advent else {}
	local open = tonumber(a.open) or 0
	if a.canOpen then
		row(list, "Today's door is ready!", "One door a day until 24 December", "OPEN", Color3.fromRGB(200, 50, 60), function()
			ask("Advent")
		end)
	else
		row(list, if a.today then "Come back tomorrow" else "Opens on 1 December", string.format("%d / 24 doors open", open), nil)
	end
	for d, door in SledItems.ADVENT do
		row(list, string.format("Door %d", d), door.text, if d <= open then "\u{2705}" else "\u{1F381}", if d <= open then Color3.fromRGB(50, 120, 70) else Color3.fromRGB(90, 50, 60))
	end
end

function SledHud.open(kind: string)
	panelKind = kind
	if kind == "Shop" then
		shop()
	elseif kind == "Album" then
		album()
	elseif kind == "Board" then
		boardPanel()
	elseif kind == "Advent" then
		advent()
	end
	panelKind = kind
end

function SledHud.setProfile(p: { [string]: any })
	profile = p
	coinsLabel.Text = string.format("\u{1FA99} %d", tonumber(p.coins) or 0)
	if panel and panelKind ~= "" then
		SledHud.open(panelKind)
	end
end

-- PODIUM --------------------------------------------------------------------------------------------------------------

function SledHud.podium(data: { [string]: any })
	closePanel()
	local top = if type(data.top) == "table" then data.top else {}
	local f = Instance.new("Frame")
	f.Name = "Podium"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(0.9, 0.7)
	f.BackgroundColor3 = DARK
	f.BackgroundTransparency = 0.08
	corner(f, 18)
	local max = Instance.new("UISizeConstraint")
	max.MaxSize = Vector2.new(620, 420)
	max.Parent = f
	local head = text(f, "\u{1F3C6} ROUND " .. tostring(data.round or "") .. " PODIUM", UDim2.new(1, 0, 0.14, 0), Color3.fromRGB(255, 220, 120))
	head.Position = UDim2.fromScale(0, 0.02)
	local order = { 2, 1, 3 }
	local heights = { [1] = 0.42, [2] = 0.3, [3] = 0.22 }
	local colors = { [1] = Color3.fromRGB(230, 180, 40), [2] = Color3.fromRGB(180, 190, 200), [3] = Color3.fromRGB(190, 120, 60) }
	for col, place in order do
		local e = top[place]
		local x = (col - 1) / 3
		local block = Instance.new("Frame")
		block.AnchorPoint = Vector2.new(0, 1)
		block.Position = UDim2.fromScale(x + 0.02, 0.97)
		block.Size = UDim2.fromScale(0.29, heights[place])
		block.BackgroundColor3 = colors[place]
		corner(block, 10)
		local num = text(block, tostring(place), UDim2.fromScale(1, 0.5), Color3.new(1, 1, 1))
		num.Position = UDim2.fromScale(0, 0.05)
		block.Parent = f
		if e then
			local img = Instance.new("ImageLabel")
			img.BackgroundTransparency = 1
			img.AnchorPoint = Vector2.new(0.5, 1)
			img.Size = UDim2.fromScale(0.2, 0.28)
			img.Position = UDim2.fromScale(x + 0.165, 0.97 - heights[place] - 0.1)
			local ratio = Instance.new("UIAspectRatioConstraint")
			ratio.Parent = img
			img.Parent = f
			task.spawn(function()
				local ok, content = pcall(function()
					return Players:GetUserThumbnailAsync(tonumber(e.userId) or 1, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
				end)
				if ok then
					img.Image = content
				end
			end)
			local name = text(f, tostring(e.name), UDim2.fromScale(0.29, 0.07), Color3.new(1, 1, 1))
			name.Position = UDim2.fromScale(x + 0.02, 0.97 - heights[place] - 0.09)
			local score = text(f, tostring(e.score) .. " pts", UDim2.fromScale(0.29, 0.06), Color3.fromRGB(255, 230, 150))
			score.Position = UDim2.fromScale(x + 0.02, 0.97 - heights[place] - 0.03)
		end
	end
	if #top == 0 then
		text(f, "Nobody scored this round!", UDim2.fromScale(1, 0.1), Color3.new(1, 1, 1)).Position = UDim2.fromScale(0, 0.4)
	end
	f.Parent = gui
	task.delay(SledConfig.PODIUM_TIME, function()
		f:Destroy()
	end)
end

-- BUILD ---------------------------------------------------------------------------------------------------------------

function SledHud.start(): ScreenGui
	gui = Instance.new("ScreenGui")
	gui.Name = "SledHud"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	phaseLabel = text(gui, "", UDim2.new(0.5, 0, 0, 40), Color3.new(1, 1, 1))
	phaseLabel.AnchorPoint = Vector2.new(0.5, 0)
	phaseLabel.Position = UDim2.new(0.5, 0, 0, 8)
	phaseLabel.TextStrokeTransparency = 0.2
	local phaseMax = Instance.new("UISizeConstraint")
	phaseMax.MaxSize = Vector2.new(420, 40)
	phaseMax.Parent = phaseLabel

	local stats = Instance.new("Frame")
	stats.BackgroundColor3 = DARK
	stats.BackgroundTransparency = 0.3
	stats.Position = UDim2.fromOffset(10, 50)
	stats.Size = UDim2.fromOffset(150, 62)
	corner(stats, 12)
	stats.Parent = gui
	pointsLabel = text(stats, "\u{2B50} 0", UDim2.new(1, -12, 0, 28), Color3.fromRGB(255, 230, 120))
	pointsLabel.Position = UDim2.fromOffset(8, 3)
	pointsLabel.TextXAlignment = Enum.TextXAlignment.Left
	coinsLabel = text(stats, "\u{1FA99} 0", UDim2.new(1, -12, 0, 26), Color3.fromRGB(255, 210, 90))
	coinsLabel.Position = UDim2.fromOffset(8, 32)
	coinsLabel.TextXAlignment = Enum.TextXAlignment.Left

	local menu = Instance.new("Frame")
	menu.BackgroundTransparency = 1
	menu.AnchorPoint = Vector2.new(1, 0)
	menu.Position = UDim2.new(1, -10, 0, 120)
	menu.Size = UDim2.fromOffset(120, 220)
	local ml = Instance.new("UIListLayout")
	ml.Padding = UDim.new(0, 6)
	ml.Parent = menu
	menu.Parent = gui
	local buttons = { { "Shop", "\u{1F6F7} SHOP" }, { "Album", "\u{1F480} ALBUM" }, { "Board", "\u{1F3C6} BOARD" } }
	if SledConfig.XMAS then
		table.insert(buttons, { "Advent", "\u{1F384} ADVENT" })
	end
	for _, b in buttons do
		local kind = b[1]
		local button = pill(menu, b[2], UDim2.new(1, 0, 0, 44), Color3.fromRGB(35, 70, 130))
		button.Activated:Connect(function()
			if panelKind == kind then
				closePanel()
			else
				SledHud.open(kind)
			end
		end)
	end

	bail = pill(gui, "BAIL OUT", UDim2.fromOffset(180, 56), Color3.fromRGB(220, 120, 30))
	bail.AnchorPoint = Vector2.new(0.5, 0.5)
	bail.Position = UDim2.fromScale(0.5, 0.62)
	bail.Visible = false
	bail.Activated:Connect(function()
		bail.Visible = false
		ask("Bail")
	end)

	if not UserInputService.TouchEnabled then
		local hint = text(gui, "A / D  steer     S / Space  brake     in the air: steer = spin, brake = flip", UDim2.new(0.6, 0, 0, 22), Color3.fromRGB(220, 230, 255), Enum.Font.GothamMedium)
		hint.AnchorPoint = Vector2.new(0.5, 1)
		hint.Position = UDim2.new(0.5, 0, 1, -8)
	end

	RunService.RenderStepped:Connect(function()
		local left = math.max(0, math.ceil((tonumber(state.endsAt) or 0) - workspace:GetServerTimeNow()))
		local p = state.phase
		if p == "Lobby" then
			phaseLabel.Text = if left > 0 then string.format("GET READY  %d", left) else "GO!"
		elseif p == "Ride" then
			phaseLabel.Text = string.format("\u{1F6F7} %d:%02d", left // 60, left % 60)
		else
			phaseLabel.Text = "ROUND OVER"
		end
	end)
	return gui
end

return SledHud
