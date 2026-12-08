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
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local GloveBuilder = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("GloveBuilder"))
local ArenaFx = require(script.Parent:WaitForChild("ArenaFx"))
local ArenaSigns = require(script.Parent:WaitForChild("ArenaSigns"))
local Kit = require(script.Parent:WaitForChild("ArenaMenuKit"))
local Pages = require(script.Parent:WaitForChild("ArenaMenuPages"))
local ArenaLayout = require(script.Parent:WaitForChild("ArenaLayout"))
local M2 = Kit.on -- (7 Dec, owner: the menus like SQUARE UP, with words)
local SIGNS = ArenaSigns.on and not M2 -- (7 Dec, owner: the menus almost without text)
local function menuWord(s: string): string
	return if M2 then s else ArenaSigns.menu(s)
end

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
	if M2 then
		return Kit.label(parent, text, size, pos, color)
	end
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
	if M2 then
		return Kit.btn(parent, text, size, pos, color, fn)
	end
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
		-- (7 Dec, console) the pad's selection leaves with the window
		local sel = GuiService.SelectedObject
		if sel and sel:IsDescendantOf(window) then
			GuiService.SelectedObject = nil
		end
		window:Destroy()
	end
	window = nil
	openName = nil
	Kit.closed()
end

local FX_ICON = { Stars = "\u{2B50}", BoneBurst = "\u{1F9B4}", Flatline = "\u{1F4C8}", Bell = "\u{1F514}" }
local STYLE_ICON = { Street = "\u{270A}", Boxer = "\u{1F94A}", Kicker = "\u{1F9B6}", Bruiser = "\u{1F4AA}", Ghost = "\u{1F47B}" }
local PERK_ICON = { PerkPower = "\u{1F4A5}", PerkCrit = "\u{1F3AF}", PerkKnock = "\u{1F4A2}", PerkGuard = "\u{1F6E1}", PerkSurvive = "\u{2764}", PerkRecover = "\u{2795}" }

-- The owner's fightui art (phase 12): an uploaded image id from ArenaTuning.ART, or nil (the emoji fallback shows).
local function art(key: string?): string?
	local id = key and (T.ART :: any)[key]
	return if type(id) == "number" and id > 0 then "rbxassetid://" .. id else nil
end
ArenaMenus.art = art

-- what you own and what is in use for an item's kind
local function ownedOf(kind: string): any
	return if kind == "glove" then profile.gloves elseif kind == "style" then profile.styles elseif kind == "perk" then profile.perks else profile.kofx
end
local function inUse(item: any): boolean
	if item.kind == "glove" then
		return profile.glove == item.id
	elseif item.kind == "style" then
		return (profile.style or "Street") == item.id
	elseif item.kind == "perk" then
		return type(profile.perkOn) == "table" and profile.perkOn[item.id] == true
	end
	return profile.fx == item.id
end

local preview: (item: any) -> ()

local function card(parent: Instance, item: any, order: number)
	local f = Instance.new("Frame")
	f.LayoutOrder = order
	f.Size = UDim2.fromOffset(150, 190)
	f.BackgroundColor3 = Color3.fromRGB(28, 31, 40)
	f.Parent = parent
	corner(f, 14)
	stroke(f, T.RARITY[item.rarity] or T.BONE, 3)
	-- the rarity card art behind (fightui 18-21)
	local back = art("card_" .. tostring(item.rarity))
	if back then
		local bg = Instance.new("ImageLabel")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundTransparency = 1
		bg.Image = back
		bg.ImageTransparency = 0.35
		bg.ScaleType = Enum.ScaleType.Crop
		bg.Parent = f
		corner(bg, 14)
	end
	local pic = Instance.new("ImageButton")
	pic.Size = if SIGNS then UDim2.fromOffset(92, 92) else UDim2.fromOffset(74, 74)
	pic.Position = if SIGNS then UDim2.new(0.5, -46, 0, 8) else UDim2.new(0.5, -37, 0, 12)
	pic.BackgroundColor3 = if item.kind == "glove" then (T.RARITY[item.rarity] or T.BONE):Lerp(Color3.fromRGB(20, 22, 30), 0.55) else Color3.fromRGB(40, 44, 56)
	pic.AutoButtonColor = true
	pic.Parent = f
	corner(pic, 46)
	local img = if item.kind == "glove" then nil else art(item.id)
	if item.kind == "glove" then
		-- (2 Dec night) the real 3D glove you get, on a disc in its rarity colour
		GloveBuilder.icon(pic, item)
	elseif img then
		pic.Image = img
		pic.BackgroundTransparency = 1
	else
		local icon = if item.kind == "glove" then "\u{270A}" elseif item.kind == "style" then (STYLE_ICON :: any)[item.id] elseif item.kind == "perk" then (PERK_ICON :: any)[item.id] else (FX_ICON :: any)[item.id]
		label(pic, icon or "\u{2728}", UDim2.fromScale(0.7, 0.7), UDim2.fromScale(0.15, 0.15))
	end
	-- tap the picture: the preview (your avatar, the name, what it does, the price)
	pic.Activated:Connect(function()
		ArenaFx.sound("click", nil, 0.4)
		preview(item)
	end)
	if item.rarity == "legendary" then
		label(f, "\u{1F451}", UDim2.fromOffset(26, 26), UDim2.new(1, -30, 0, 4))
	end
	if SIGNS then
		-- a big picture, the name, what it does in signs
		label(f, string.upper(item.name), UDim2.new(1, -12, 0, 18), UDim2.fromOffset(6, 103))
		local does = ArenaSigns.ITEM[item.id]
		if does and (item.kind == "style" or item.kind == "perk") then
			label(f, does, UDim2.new(1, -12, 0, 18), UDim2.fromOffset(6, 122), Color3.new(1, 1, 1), Enum.Font.GothamBold)
		end
	else
		label(f, string.upper(item.name), UDim2.new(1, -12, 0, 26), UDim2.fromOffset(6, 92))
		label(f, item.line, UDim2.new(1, -12, 0, 18), UDim2.fromOffset(6, 120), Color3.fromRGB(190, 195, 205), Enum.Font.Gotham)
	end
	local mine = ownedOf(item.kind)
	local owns = type(mine) == "table" and mine[item.id] == true or (item.kind == "style" and item.price == 0)
	local using = inUse(item)
	local text, color
	if using then
		text, color = if item.kind == "perk" then "ON" else "EQUIPPED", if item.kind == "perk" then Color3.fromRGB(60, 170, 90) else Color3.fromRGB(90, 94, 104)
	elseif owns then
		text, color = if item.kind == "perk" then "OFF" else "EQUIP", if item.kind == "perk" then Color3.fromRGB(90, 94, 104) else Color3.fromRGB(60, 170, 90)
	elseif item.price < 0 then
		text, color = "GROUP", Color3.fromRGB(90, 94, 104)
	else
		text, color = "$" .. tostring(item.price), Color3.fromHex("D9A21E")
	end
	if SIGNS then
		-- worn / on = a green tick, yours but off = an empty box to tap, else the price
		if using then
			text, color = "\u{2705}", Color3.fromRGB(60, 170, 90)
		elseif owns then
			text, color = "\u{2B1C}", Color3.fromRGB(70, 74, 86)
		elseif item.price < 0 then
			text = "\u{1F465}"
		end
	end
	btn(f, text, UDim2.new(1, -20, 0, 36), UDim2.new(0, 10, 1, -46), color, function()
		-- (a perk toggles; anything else in use does nothing)
		if (using and item.kind ~= "perk") or (item.price < 0 and not owns) then
			return
		end
		if owns then
			ArenaMenus.ask("Equip", T.shopKey(item))
		else
			ArenaMenus.ask("Buy", T.shopKey(item))
		end
	end)
end

-- THE SHARED WINDOW (2 Dec UI repair). The owner's film art (fightui 17) is 9-sliced 12 px outside the window and its
-- border reaches about 46 px in at the top, 38 at the sides and 44 at the bottom; every region sits inside that:
--   HEADER: the title left, the X right, one cyan rule under it (never scrolls);
--   NAV (optional, the SHOP's categories): a fixed column left of the body, scrolls on its own if it must;
--   BODY: the only part that scrolls (a ScrollingFrame with the canvas sized to its content).
-- No cash in the header: the HUD's own cash at the top stays the one cash on screen.
-- (2 Dec, owner: "not AI slop") THE WINDOW v3: a flat poster panel, a thick black outline and a hard offset shadow,
-- a gold banner across the top with the title in a heavy comic face, a red X stamped on its corner, warning-tape
-- stripes under the banner. No glow, no gradients, no film art.
local EDGE = { top = 0, side = 16, bottom = 14 }
local HEAD_H = 52
local WIN_BG = Color3.fromRGB(30, 31, 36)
local WIN_GOLD = Color3.fromRGB(255, 196, 46)
local WIN_BLACK = Color3.fromRGB(10, 10, 12)

local function scroller(parent: Instance, name: string): ScrollingFrame
	local sf = Instance.new("ScrollingFrame")
	sf.Name = name
	sf.BackgroundTransparency = 1
	sf.BorderSizePixel = 0
	sf.ScrollBarThickness = 6
	sf.ScrollBarImageColor3 = Color3.fromRGB(255, 196, 46)
	sf.ScrollingDirection = Enum.ScrollingDirection.Y
	sf.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	sf.AutomaticCanvasSize = Enum.AutomaticSize.Y
	sf.CanvasSize = UDim2.new()
	sf.Parent = parent
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 10)
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingRight = UDim.new(0, 4)
	pad.Parent = sf
	return sf
end

-- (2 Dec, owner: "the menus on phone/tablet much smaller so they do not fill the whole screen") on a touch screen
-- the window is drawn at WIN_SCALE (everything in it smaller) and takes only part of the screen; the content keeps
-- the room it had (the frame is sized up by 1 / scale before the UIScale shrinks it)
local winScale = 1
local function frame(title: string, navWidth: number?): (Frame, ScrollingFrame, ScrollingFrame?)
	close()
	if M2 then
		local win = Kit.window(title, string.upper(title), profile.cash, nil, nil, nil, close)
		winScale = win.scale
		window = win.w
		return win.w, win.body, nil
	end
	local cam = workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local small = vp.Y < 560 -- (a phone on its side)
	local UIS = game:GetService("UserInputService")
	local touch = UIS.TouchEnabled and not UIS.MouseEnabled
	local w = Instance.new("Frame")
	w.Name = "ArenaWindow"
	w.AnchorPoint = Vector2.new(0.5, 0.5)
	w.Position = UDim2.fromScale(0.5, if small then 0.54 else 0.52)
	if touch then
		winScale = if small then 0.72 else 0.8
		local sw, sh = if small then 0.6 else 0.56, if small then 0.74 else 0.62 -- (what it covers on screen)
		w.Size = UDim2.fromScale(sw / winScale, sh / winScale)
		local sc = Instance.new("UIScale")
		sc.Scale = winScale
		sc.Parent = w
	else
		winScale = 1
		w.Size = UDim2.fromScale(if small then 0.9 else 0.7, if small then 0.84 else 0.74)
	end
	w.BackgroundTransparency = 1
	w.ZIndex = 40
	w.Parent = gui
	-- (2 Dec, owner: "use the mouse in the menus on a computer") a Modal button frees the mouse from first person
	-- while a window is open; ArenaHud also stops locking it to the centre (ArenaMenus.anyOpen)
	local modal = Instance.new("TextButton")
	modal.Name = "MouseFree"
	modal.Modal = true
	modal.Text = ""
	modal.BackgroundTransparency = 1
	modal.Size = UDim2.fromOffset(1, 1)
	modal.Selectable = false
	modal.Parent = w
	-- the hard shadow, then the panel (both under everything else in the window)
	local shadow = Instance.new("Frame")
	shadow.Name = "Shadow"
	shadow.Size = UDim2.fromScale(1, 1)
	shadow.Position = UDim2.fromOffset(8, 8)
	shadow.BackgroundColor3 = WIN_BLACK
	shadow.BackgroundTransparency = 0.25
	shadow.ZIndex = -2
	shadow.Parent = w
	corner(shadow, 8)
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Size = UDim2.fromScale(1, 1)
	panel.BackgroundColor3 = WIN_BG
	panel.ZIndex = -1
	panel.Parent = w
	corner(panel, 8)
	stroke(panel, WIN_BLACK, 4)
	-- the gold banner with its black underline and a strip of warning tape
	local banner = Instance.new("Frame")
	banner.Name = "Banner"
	banner.Size = UDim2.new(1, 0, 0, HEAD_H)
	banner.BackgroundColor3 = WIN_GOLD
	banner.ZIndex = -1
	banner.Parent = w
	corner(banner, 8)
	local squareOff = Instance.new("Frame") -- (square bottom corners under the rounded top)
	squareOff.Size = UDim2.new(1, 0, 0, 10)
	squareOff.Position = UDim2.new(0, 0, 1, -10)
	squareOff.BackgroundColor3 = WIN_GOLD
	squareOff.BorderSizePixel = 0
	squareOff.ZIndex = -1
	squareOff.Parent = banner
	local underline = Instance.new("Frame")
	underline.Size = UDim2.new(1, 0, 0, 4)
	underline.Position = UDim2.new(0, 0, 0, HEAD_H)
	underline.BackgroundColor3 = WIN_BLACK
	underline.BorderSizePixel = 0
	underline.ZIndex = -1
	underline.Parent = w
	local tape = Instance.new("Frame")
	tape.Name = "Tape"
	tape.Size = UDim2.new(1, -8, 0, 6)
	tape.Position = UDim2.fromOffset(4, HEAD_H + 4)
	tape.BackgroundColor3 = WIN_GOLD
	tape.BorderSizePixel = 0
	tape.ClipsDescendants = true
	tape.ZIndex = -1
	tape.Parent = w
	for i = 0, 79 do
		local s = Instance.new("Frame")
		s.Size = UDim2.fromOffset(9, 14)
		s.Position = UDim2.fromOffset(i * 18, -4)
		s.Rotation = 35
		s.BackgroundColor3 = WIN_BLACK
		s.BorderSizePixel = 0
		s.ZIndex = -1
		s.Parent = tape
	end
	local sc = Instance.new("UISizeConstraint")
	sc.MaxSize = Vector2.new(920, 600)
	sc.MinSize = Vector2.new(360, 240)
	sc.Parent = w
	-- HEADER
	local head = Instance.new("Frame")
	head.Name = "Header"
	head.BackgroundTransparency = 1
	head.Position = UDim2.fromOffset(EDGE.side, EDGE.top)
	head.Size = UDim2.new(1, -2 * EDGE.side, 0, HEAD_H)
	head.Parent = w
	local t = label(head, menuWord(string.upper(title)), UDim2.new(1, -70, 0, 36), UDim2.fromOffset(2, 8), WIN_BLACK, Enum.Font.LuckiestGuy)
	t.Name = "Title"
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.Rotation = -1.5
	local x = btn(head, "X", UDim2.fromOffset(46, 46), UDim2.new(1, 10, 0, -10), Color3.fromRGB(222, 40, 46), close)
	x.AnchorPoint = Vector2.new(1, 0)
	x.Rotation = 6
	x.Font = Enum.Font.LuckiestGuy
	stroke(x, WIN_BLACK, 4)
	-- BODY (and the optional NAV column)
	local top = EDGE.top + HEAD_H + 18
	local h = -(top + EDGE.bottom)
	local nav: ScrollingFrame? = nil
	local left = EDGE.side
	if navWidth then
		local n = scroller(w, "Nav")
		n.Position = UDim2.fromOffset(EDGE.side, top)
		n.Size = UDim2.new(0, navWidth, 1, h)
		n.ScrollBarThickness = 3
		local l = Instance.new("UIListLayout")
		l.Padding = UDim.new(0, 8)
		l.SortOrder = Enum.SortOrder.LayoutOrder
		l.Parent = n
		nav = n
		left = EDGE.side + navWidth + 10
	end
	local body = scroller(w, "Body")
	body.Position = UDim2.fromOffset(left, top)
	body.Size = UDim2.new(1, -(left + EDGE.side), 1, h)
	window = w
	return w, body, nav
end

-- a card grid that fits the body's width: as many 150+ px columns as fit, the cards share the width evenly
local function grid(body: GuiObject)
	local g = Instance.new("UIGridLayout")
	g.CellPadding = UDim2.fromOffset(12, 12)
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.HorizontalAlignment = Enum.HorizontalAlignment.Left
	g.Parent = body
	local function fit()
		local wd = body.AbsoluteSize.X / winScale - 20 -- (the padding and the scroll bar; in the window's own units)
		if wd <= 0 then
			g.CellSize = UDim2.fromOffset(150, 190)
			return
		end
		local n = math.max(1, math.floor((wd + 12) / 162))
		g.CellSize = UDim2.fromOffset(math.min(220, math.floor((wd - 12 * (n - 1)) / n)), 190)
	end
	fit()
	body:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
end

-- The preview (phase 8): your own avatar in a ViewportFrame (gloves in the item's colour), the item's name, what it
-- does (a style's special move), its price and whether you own or use it. Nothing here asks the server.
function preview(item: any)
	local w = window
	if not w then
		return
	end
	local old = w:FindFirstChild("Preview")
	if old then
		old:Destroy()
	end
	local p = Instance.new("Frame")
	p.Name = "Preview"
	p.BackgroundColor3 = Color3.fromRGB(20, 22, 30)
	p.ZIndex = 45
	if M2 then
		-- over the right part of the stone window (its own units)
		local inner = w:FindFirstChild("Window")
		if not inner then
			return
		end
		p.Size = UDim2.fromOffset(330, 396)
		p.Position = UDim2.fromOffset(508, 68)
		p.BackgroundColor3 = Color3.fromRGB(22, 24, 31)
		local was = inner:FindFirstChild("Preview")
		if was then
			was:Destroy()
		end
		p.Parent = inner
	else
		p.Size = UDim2.new(0.44, -EDGE.side, 1, -(EDGE.top + HEAD_H + 12 + EDGE.bottom))
		p.Position = UDim2.new(0.56, 0, 0, EDGE.top + HEAD_H + 12)
		p.Parent = w
	end
	corner(p, if M2 then 8 else 14)
	stroke(p, T.RARITY[item.rarity] or T.BONE, 3)
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.new(1, -20, 0.55, 0)
	vp.Position = UDim2.fromOffset(10, 10)
	vp.BackgroundColor3 = Color3.fromRGB(32, 36, 46)
	vp.ZIndex = 46
	vp.Parent = p
	corner(vp, 10)
	local c = player.Character
	if c then
		local was = c.Archivable
		c.Archivable = true
		local ok, clone = pcall(function()
			return c:Clone()
		end)
		c.Archivable = was
		if ok and clone then
			for _, d in clone:GetDescendants() do
				if d:IsA("BaseScript") or d:IsA("BillboardGui") or d:IsA("ParticleEmitter") then
					d:Destroy()
				elseif d:IsA("BasePart") then
					d.Anchored = true
				end
			end
			if item.kind == "glove" then
				GloveBuilder.dress(clone, item, false) -- (the real 3D gloves, no aura in the preview)
			end
			local wm = Instance.new("WorldModel")
			wm.Parent = vp
			clone.Parent = wm
			clone:PivotTo(CFrame.new(0, 0, 0) * CFrame.Angles(0, math.rad(200), 0))
			local cam = Instance.new("Camera")
			cam.FieldOfView = 40
			cam.CFrame = CFrame.lookAt(Vector3.new(0, 1, -9), Vector3.new(0, 0.5, 0))
			cam.Parent = vp
			vp.CurrentCamera = cam
		end
	end
	local name = label(p, string.upper(item.name), UDim2.new(1, -20, 0, 30), UDim2.new(0, 10, 0.57, 0), T.BONE)
	name.ZIndex = 46
	local what = if item.kind == "style" then ("SPECIAL (G): " .. tostring(item.special)) elseif item.kind == "perk" then "PERK \u{00B7} up to " .. tostring(daily.slots or T.PERK_SLOTS) .. " on at once" elseif item.kind == "glove" then "GLOVES" else "KO EFFECT"
	local l1 = label(p, what, UDim2.new(1, -20, 0, 22), UDim2.new(0, 10, 0.57, 34), T.CYAN, Enum.Font.GothamBold)
	l1.ZIndex = 46
	local l2 = label(p, item.line, UDim2.new(1, -20, 0, 20), UDim2.new(0, 10, 0.57, 60), Color3.fromRGB(190, 195, 205), Enum.Font.Gotham)
	l2.ZIndex = 46
	local mine = ownedOf(item.kind)
	local owns = type(mine) == "table" and mine[item.id] == true or (item.kind == "style" and item.price == 0)
	local state = if inUse(item) then (if item.kind == "perk" then "ON" else "EQUIPPED") elseif owns then "OWNED" elseif item.price < 0 then "GROUP REWARD" else ("$" .. tostring(item.price))
	local l3 = label(p, state, UDim2.new(1, -20, 0, 26), UDim2.new(0, 10, 0.57, 86), T.GOLD)
	l3.ZIndex = 46
	local x = btn(p, "X", UDim2.fromOffset(34, 34), UDim2.new(1, -42, 0, 8), Color3.fromHex("C8323A"), function()
		p:Destroy()
	end)
	x.ZIndex = 47
end

-- (2 Dec, owner: "make the shop a Robux shop, and the bag is where you buy things for in-game cash") SHOP = Robux
-- only (passes; cash packs once the owner sends their product ids: T.CASH_PACKS), BAG = the cash shop by kind (the
-- same cards: buy, equip, preview) plus MINE, everything you own.
-- THE ROBUX SHOP (2 Dec; restyled after the owner's reference: "we grow on people using Robux"): ONE LIFE (power for
-- this life, street only), PASSES (the STARTER PACK first until it is bought, VIP, 2x CASH, DIAMOND GLOVES, +1 TRAIT
-- SLOT) and CASH (four packs). Each card: a deep red panel in a gold frame, a gold ribbon on top (ONE LIFE, BEST DEAL,
-- MOST POPULAR), the big icon, the name and what it does, and a fat green price button with the Robux sign. A card
-- whose id is still 0 shows SOON and cannot be pressed.
local ROBUX = "\u{E002}"
local function robuxCard(body: GuiObject, order: number, icon: string, title: string, line: string, robux: number, id: number, owned: boolean, buy: () -> (), tag: string?, hot: boolean?)
	local f = Instance.new("Frame")
	f.LayoutOrder = order
	f.BackgroundColor3 = if hot then Color3.fromRGB(120, 28, 30) else Color3.fromRGB(84, 20, 24)
	f.Parent = body
	corner(f, 12)
	stroke(f, T.GOLD, 4)
	local gr = Instance.new("UIGradient")
	gr.Rotation = 90
	gr.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(120, 120, 120))
	gr.Parent = f
	-- the inner black line of the frame
	local inner = Instance.new("Frame")
	inner.Size = UDim2.new(1, -10, 1, -10)
	inner.Position = UDim2.fromOffset(5, 5)
	inner.BackgroundTransparency = 1
	inner.Parent = f
	corner(inner, 9)
	stroke(inner, Color3.fromRGB(20, 8, 8), 2)
	label(f, icon, UDim2.fromOffset(64, 64), UDim2.new(0.5, -32, 0, 16))
	local t = label(f, title, UDim2.new(1, -14, 0, 24), UDim2.fromOffset(7, 82), Color3.new(1, 1, 1))
	local ts = Instance.new("UIStroke")
	ts.Color = Color3.new(0, 0, 0)
	ts.Thickness = 2
	ts.Parent = t
	local l = label(f, line, UDim2.new(1, -14, 0, 30), UDim2.fromOffset(7, 106), Color3.fromRGB(235, 215, 200), Enum.Font.GothamBold)
	l.TextWrapped = true
	if tag then
		local rb = label(f, tag, UDim2.new(0.72, 0, 0, 22), UDim2.new(0.14, 0, 0, -11), T.INK)
		rb.BackgroundTransparency = 0
		rb.BackgroundColor3 = T.GOLD
		rb.ZIndex = 3
		corner(rb, 6)
		stroke(rb, Color3.fromRGB(110, 70, 10), 2)
	end
	local soon = id == 0
	local text = if owned then (if SIGNS then "\u{2705}" else "OWNED") elseif soon then (if SIGNS then "\u{1F512}" else "SOON") else (ROBUX .. " " .. robux)
	local color = if owned or soon then Color3.fromRGB(90, 94, 104) else Color3.fromRGB(46, 178, 72)
	local b = btn(f, text, UDim2.new(1, -20, 0, 40), UDim2.new(0, 10, 1, -50), color, function()
		if not owned and not soon then
			buy()
		end
	end)
	stroke(b, T.GOLD, 3)
end

-- MENU2: what the new pages need from here
local function pageCtx(): Pages.Ctx
	return {
		profile = profile, daily = daily, left = (tonumber(daily.left) or 0) - (os.clock() - dailyAt),
		ask = function(kind: string, arg: any?)
			ArenaMenus.ask(kind, arg)
		end,
		ownedOf = ownedOf, inUse = inUse, preview = preview, art = art,
		open = function(name: string, title: string?, tabs: { Kit.Tab }?, picked: string?, pick: ((string) -> ())?): Kit.Win
			close()
			local win = Kit.window(name, title, profile.cash, tabs, picked, pick, close)
			window = win.w
			openName = name
			return win
		end,
		redraw = function()
			local n = openName
			if n then
				openName = nil
				ArenaMenus.open(n)
			end
		end,
	}
end

local function shop()
	if M2 then
		Pages.shop(pageCtx())
		return
	end
	local _, body, nav = frame("SHOP", 112)
	openName = "SHOP"
	if tab ~= "ONE LIFE" and tab ~= "PASSES" and tab ~= "CASH" then
		tab = "ONE LIFE"
	end
	-- your cash over the tabs
	local cashL = label(nav :: ScrollingFrame, "\u{1F4B5} $" .. tostring(profile.cash or 0), UDim2.new(1, -8, 0, 30), UDim2.new(), T.GOLD)
	cashL.LayoutOrder = 0
	for i, t in { "ONE LIFE", "PASSES", "CASH" } do
		local b = btn(nav :: ScrollingFrame, menuWord(t), UDim2.new(1, -8, 0, 40), UDim2.new(), if tab == t then T.RED else Color3.fromRGB(50, 54, 66), function()
			tab = t
			shop()
		end)
		b.LayoutOrder = i
	end
	grid(body)
	local mine = if type(daily.passes) == "table" then daily.passes else {}
	if tab == "ONE LIFE" then
		for i, it in T.ONE_LIFE do
			robuxCard(body, i, it.icon, it.name, it.line, it.robux, it.id, false, function()
				MarketplaceService:PromptProductPurchase(player, it.id)
			end, "ONE LIFE", it.key == "Knuckles")
		end
		return
	end
	if tab == "PASSES" then
		local st = T.STARTER
		if not daily.starter then
			robuxCard(body, 0, "\u{1F381}", "STARTER PACK", "$" .. st.cash .. " + BOXER + RED GLOVES. Once!", st.robux, st.id, false, function()
				MarketplaceService:PromptProductPurchase(player, st.id)
			end, "BEST DEAL", true)
		end
		robuxCard(body, 1, "\u{2B50}", "VIP", "x1.5 CASH on everything", 149, T.VIP_PASS, daily.vip == true, function()
			MarketplaceService:PromptGamePassPurchase(player, T.VIP_PASS)
		end)
		for i, pass in T.PASSES do
			robuxCard(body, 1 + i, pass.icon, pass.name, pass.line, pass.robux, pass.id, mine[pass.key] == true, function()
				MarketplaceService:PromptGamePassPurchase(player, pass.id)
			end, if pass.key == "DoubleCash" then "MOST POPULAR" elseif pass.key == "Diamond" then "EXCLUSIVE" else nil, pass.key == "DoubleCash")
		end
		return
	end
	for i, pk in T.CASH_PACKS do
		robuxCard(body, i, "\u{1F4B5}", "$" .. pk.cash, "Spend it in the BAG", pk.robux, pk.id, false, function()
			MarketplaceService:PromptProductPurchase(player, pk.id)
		end, pk.tag, pk.tag == "BEST VALUE")
	end
end

-- BAG: the cash shop by kind, ROBUX (2 Dec, owner: "you can see your purchases in your bag": every Robux buy you own,
-- in the shop's gold-and-red card) and MINE (those first, then everything you own); tap BUY / EQUIP (a perk: ON/OFF),
-- the picture previews. Diamond Gloves show under HANDS once owned.
local bagTab = "STYLES"
local function boughtCard(body: GuiObject, order: number, icon: string, title: string, line: string, status: string, live: boolean?)
	local f = Instance.new("Frame")
	f.LayoutOrder = order
	f.BackgroundColor3 = Color3.fromRGB(84, 20, 24)
	f.Parent = body
	corner(f, 12)
	stroke(f, T.GOLD, 3)
	label(f, icon, UDim2.fromOffset(60, 60), UDim2.new(0.5, -30, 0, 12))
	label(f, title, UDim2.new(1, -12, 0, 24), UDim2.fromOffset(6, 78), Color3.new(1, 1, 1))
	local l = label(f, line, UDim2.new(1, -12, 0, 34), UDim2.fromOffset(6, 104), Color3.fromRGB(235, 215, 200), Enum.Font.GothamBold)
	l.TextWrapped = true
	local tag = label(f, if SIGNS then (if live then "\u{2705}" else "\u{2714}") else status, UDim2.new(1, -20, 0, 32), UDim2.new(0, 10, 1, -42), Color3.new(1, 1, 1))
	tag.BackgroundTransparency = 0
	tag.BackgroundColor3 = if live then Color3.fromRGB(46, 178, 72) else Color3.fromRGB(60, 62, 72)
	corner(tag, 8)
end

-- the Robux buys you own (returns how many it drew)
local function boughtCards(body: GuiObject, base: number): number
	local n = 0
	local function add(icon: string, title: string, line: string, status: string, live: boolean?)
		n += 1
		boughtCard(body, base + n, icon, title, line, status, live)
	end
	local char = player.Character
	local life = char and char:GetAttribute("OneLife")
	for _, it in T.ONE_LIFE do
		if life == it.key then
			add(it.icon, it.name, it.line, "ON \u{00B7} THIS LIFE", true)
		end
	end
	if daily.vip == true then
		add("\u{2B50}", "VIP", "x1.5 CASH on everything", "OWNED", true)
	end
	local mine = if type(daily.passes) == "table" then daily.passes else {}
	for _, pass in T.PASSES do
		if mine[pass.key] == true then
			add(pass.icon, pass.name, pass.line, "OWNED", true)
		end
	end
	if daily.starter == true then
		add("\u{1F381}", "STARTER PACK", "$" .. T.STARTER.cash .. " + BOXER + RED GLOVES", "BOUGHT")
	end
	return n
end

local function bag()
	if M2 then
		Pages.bag(pageCtx())
		return
	end
	local _, body, nav = frame("BAG", 112)
	openName = "BAG"
	for i, t in { "STYLES", "HANDS", "KO FX", "TRAITS", "ROBUX", "MINE" } do
		local b = btn(nav :: ScrollingFrame, menuWord(t), UDim2.new(1, -8, 0, 40), UDim2.new(), if bagTab == t then T.RED else Color3.fromRGB(50, 54, 66), function()
			bagTab = t
			bag()
		end)
		b.LayoutOrder = i
	end
	grid(body)
	if bagTab == "ROBUX" then
		if boughtCards(body, 0) == 0 then
			local e = label(body, if SIGNS then "\u{1F6D2} \u{2753}" else "Nothing bought yet. Look in the SHOP!", UDim2.new(1, -10, 0, 40), UDim2.new(), Color3.fromRGB(200, 200, 210))
			e.LayoutOrder = 1
		end
		return
	end
	if bagTab == "MINE" then
		boughtCards(body, -100)
		for i, item in T.SHOP do
			local mine = ownedOf(item.kind)
			if (type(mine) == "table" and mine[item.id]) or (item.kind == "style" and item.price == 0) then
				card(body, item, i)
			end
		end
		return
	end
	local kind = if bagTab == "HANDS" then "glove" elseif bagTab == "STYLES" then "style" elseif bagTab == "TRAITS" then "perk" else "fx"
	for i, item in T.SHOP do
		local mine = ownedOf(item.kind)
		if item.kind == kind and (item.price >= 0 or (type(mine) == "table" and mine[item.id] == true)) then
			card(body, item, i)
		end
	end
end

local function dailyWindow()
	if M2 then
		Pages.daily(pageCtx())
		return
	end
	local w, body = frame("DAILY")
	openName = "DAILY"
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
	label(g, if SIGNS then (if done then "\u{2705}" else ArenaSigns.dots((tonumber(daily.index) or 1) - 1, tonumber(daily.total) or 1) .. "  " .. tostring(daily.label)) elseif done then "ALL GIFTS OPENED TODAY" else ("GIFT " .. tostring(daily.index) .. "/" .. tostring(daily.total) .. ": " .. tostring(daily.label)), UDim2.new(1, -290, 0, 36), UDim2.fromOffset(104, 16), Color3.new(1, 1, 1)).TextXAlignment = Enum.TextXAlignment.Left
	if not done then
		if left <= 0 then
			btn(g, if SIGNS then "\u{1F381} \u{2B07}" else "CLAIM", UDim2.fromOffset(160, 48), UDim2.new(1, -176, 0.5, -24), Color3.fromRGB(60, 170, 90), function()
				ArenaMenus.ask("Claim", nil)
				close()
			end)
		else
			label(g, string.format(if SIGNS then "\u{23F3} %d:%02d" else "READY IN %d:%02d", math.floor(left / 60), math.floor(left % 60)), UDim2.new(0.5, 0, 0, 30), UDim2.fromOffset(104, 60), T.GOLD).TextXAlignment = Enum.TextXAlignment.Left
		end
	end
	-- the daily login streak (phase 9): seven days in a row, day 7 is the milestone
	local rewards = if type(daily.loginRewards) == "table" then daily.loginRewards else T.LOGIN_REWARDS
	local streak = tonumber(daily.loginStreak) or 1
	local ls = Instance.new("Frame")
	ls.Size = UDim2.new(1, -10, 0, 128)
	ls.BackgroundColor3 = Color3.fromRGB(28, 31, 40)
	ls.Parent = body
	corner(ls, 14)
	stroke(ls, if daily.loginReady then Color3.fromRGB(110, 255, 120) else T.GOLD, 2)
	label(ls, if SIGNS then "\u{1F4C5} " .. streak .. (if daily.loginReady then "" else "  \u{2705}") elseif daily.loginReady then ("DAILY STREAK \u{00B7} DAY " .. streak .. " READY") else ("DAILY STREAK \u{00B7} DAY " .. streak .. " CLAIMED \u{00B7} COME BACK TOMORROW"), UDim2.new(1, -160, 0, 28), UDim2.fromOffset(16, 8), Color3.new(1, 1, 1)).TextXAlignment = Enum.TextXAlignment.Left
	-- (2 Dec: CLAIMED green with a tick, TODAY gold, LOCKED dark with grey text)
	for d = 1, #rewards do
		local cell = Instance.new("Frame")
		cell.Size = UDim2.new(1 / 7, -8, 0, 70)
		cell.Position = UDim2.new((d - 1) / 7, 8, 0, 44)
		local got = d < streak or (d == streak and not daily.loginReady)
		local now = d == streak and daily.loginReady
		cell.BackgroundColor3 = if got then Color3.fromRGB(50, 110, 70) elseif now then T.GOLD else Color3.fromRGB(40, 44, 56)
		cell.Parent = ls
		corner(cell, 10)
		local locked = not got and not now
		label(cell, (if got then "\u{2714} " elseif d == #rewards then "\u{1F451} " else "") .. (if SIGNS then "" else "DAY ") .. d, UDim2.new(1, -6, 0.4, 0), UDim2.fromOffset(3, 4), if now then T.INK elseif locked then Color3.fromRGB(150, 155, 165) else Color3.new(1, 1, 1))
		label(cell, "$" .. tostring(rewards[d]), UDim2.new(1, -6, 0.4, 0), UDim2.new(0, 3, 0.5, 0), if now then T.INK elseif locked then Color3.fromRGB(150, 155, 165) else T.GOLD)
	end
	if daily.loginReady then
		btn(ls, if SIGNS then "\u{1F4B5} \u{2B07}" else "CLAIM", UDim2.fromOffset(120, 32), UDim2.new(1, -132, 0, 6), Color3.fromRGB(60, 170, 90), function()
			ArenaMenus.ask("Login", nil)
			ArenaFx.banner("DAY " .. streak .. "!", T.GOLD, 1)
		end)
	end
	-- the advent calendar (December 1-25)
	local door = tonumber(daily.adventDay) or 0
	if door > 0 then
		local ad = Instance.new("Frame")
		ad.Size = UDim2.new(1, -10, 0, 80)
		ad.BackgroundColor3 = Color3.fromRGB(28, 31, 40)
		ad.Parent = body
		corner(ad, 14)
		stroke(ad, T.RED, 2)
		label(ad, "\u{1F384}", UDim2.fromOffset(60, 60), UDim2.fromOffset(12, 10))
		label(ad, (if SIGNS then "\u{1F6AA} " .. door .. "  $" else "ADVENT DOOR " .. door .. " \u{00B7} $") .. tostring(daily.adventCash or 0), UDim2.new(1, -250, 0, 34), UDim2.fromOffset(84, 22)).TextXAlignment = Enum.TextXAlignment.Left
		if daily.adventDone then
			label(ad, if SIGNS then "\u{2705}" else "OPENED", UDim2.fromOffset(140, 30), UDim2.new(1, -156, 0.5, -15), Color3.fromRGB(150, 155, 165))
		else
			btn(ad, if SIGNS then "\u{1F6AA} \u{2B07}" else "OPEN", UDim2.fromOffset(140, 46), UDim2.new(1, -156, 0.5, -23), T.RED, function()
				ArenaMenus.ask("Advent", nil)
			end)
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
		label(c, if SIGNS then "\u{1F465} \u{27A1} \u{1F36C}\u{1F94A} + $500" else "JOIN THE GROUP \u{00B7} FREE CANDY GLOVES + $500", UDim2.new(1, -190, 0, 34), UDim2.fromOffset(16, 28)).TextXAlignment = Enum.TextXAlignment.Left
		btn(c, if SIGNS then "\u{1F465} +" else "JOIN", UDim2.fromOffset(140, 46), UDim2.new(1, -156, 0.5, -23), Color3.fromRGB(60, 170, 90), function()
			-- (the prompt yields until it closes; the server then checks the membership and pays once)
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
	box.Size = UDim2.new(1, -190, 0, 46)
	box.Position = UDim2.fromOffset(16, 17)
	box.BackgroundColor3 = Color3.fromRGB(14, 16, 22)
	box.TextColor3 = Color3.new(1, 1, 1)
	box.PlaceholderText = if SIGNS then "A B C 1 2 3" else "ENTER CODE"
	box.Font = Enum.Font.FredokaOne
	box.TextScaled = true
	box.ClearTextOnFocus = false
	box.Text = ""
	box.Parent = k
	corner(box, 10)
	btn(k, if SIGNS then "\u{2714}" else "REDEEM", UDim2.fromOffset(140, 46), UDim2.new(1, -156, 0, 17), Color3.fromHex("D9A21E"), function()
		local code = string.gsub(box.Text, "[^%w]", "")
		if #code > 0 and #code <= 32 then
			ArenaMenus.ask("Code", string.upper(code))
		end
		box.Text = ""
	end)
	if not SIGNS then
		label(body, "Like and favorite the game for more updates!", UDim2.new(1, -10, 0, 22), UDim2.new(), Color3.fromRGB(170, 175, 185), Enum.Font.Gotham)
	end
	local _ = w
end

------------------------------------------------------------------------------------------------
-- SETTINGS (phase 12): saved on the server per account (Setting "key_value"); applied here at once

local function settingValue(key: string): number
	local s = (T.SETTINGS :: any)[key]
	local saved = type(profile.settings) == "table" and profile.settings[key]
	return if type(saved) == "number" then saved else (if s then s.default else 100)
end

-- the saved settings into this screen: sound, shake, flashes, UI scale, mouse sensitivity
local function applySettings()
	ArenaFx.settings.master = settingValue("master") / 100
	ArenaFx.settings.sfx = settingValue("sfx") / 100
	ArenaFx.settings.shake = settingValue("shake") / 100
	ArenaFx.settings.flashes = settingValue("flashes") / 100
	if gui then
		local sc = gui:FindFirstChild("ArenaScale") :: UIScale?
		if not sc then
			local s = Instance.new("UIScale")
			s.Name = "ArenaScale"
			s.Parent = gui
			sc = s
		end
		(sc :: UIScale).Scale = settingValue("uiscale") / 100
	end
	pcall(function()
		game:GetService("UserInputService").MouseDeltaSensitivity = settingValue("sens") / 100
	end)
end
ArenaMenus.applySettings = applySettings

local SETTING_ROWS = {
	{ "master", "MASTER VOLUME" }, { "sfx", "SOUND EFFECTS" }, { "shake", "CAMERA SHAKE" }, { "sens", "SENSITIVITY" },
	{ "uiscale", "UI SCALE" }, { "flashes", "SCREEN FLASHES" },
}

local function settingsWindow(scrollY: number?)
	local _, body = frame("SETTINGS")
	if scrollY and scrollY > 0 then
		-- (after the rows are laid out and the canvas has its size, so a step keeps the list where it was)
		task.delay(0.03, function()
			if body.Parent then
				body.CanvasPosition = Vector2.new(0, scrollY)
			end
		end)
	end
	openName = "SETTINGS"
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 10)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = body
	for i, row in SETTING_ROWS do
		local key, name = row[1], row[2]
		local s = (T.SETTINGS :: any)[key]
		if not s then
			continue
		end
		local r: Frame
		if M2 then
			r = Kit.row(body, i, 54)
		else
			r = Instance.new("Frame")
			r.LayoutOrder = i
			r.Size = UDim2.new(1, -10, 0, 54)
			r.BackgroundColor3 = Color3.fromRGB(28, 31, 40)
			r.Parent = body
			corner(r, 12)
		end
		-- (2 Dec: four columns that never meet: the name, the track, the value, then - and +, all 40 px)
		label(r, menuWord(name), UDim2.new(0.36, -26, 0, 24), UDim2.fromOffset(24, 15)).TextXAlignment = Enum.TextXAlignment.Left
		local v = settingValue(key)
		local track = Instance.new("Frame")
		track.Size = UDim2.new(0.64, -196, 0, 12)
		track.Position = UDim2.new(0.36, 4, 0.5, -6)
		track.BackgroundColor3 = Color3.fromRGB(14, 16, 22)
		track.Parent = r
		corner(track, 6)
		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale((v - s.min) / math.max(1, s.max - s.min), 1)
		fill.BackgroundColor3 = if M2 then Kit.GOLD else T.CYAN
		fill.Parent = track
		corner(fill, 6)
		label(r, v .. "%", UDim2.fromOffset(60, 24), UDim2.new(1, -172, 0, 15), T.GOLD)
		local function step(d: number)
			local nv = math.clamp(v + d, s.min, s.max)
			if nv == v then
				return
			end
			profile.settings = if type(profile.settings) == "table" then profile.settings else {}
			profile.settings[key] = nv
			applySettings()
			ArenaMenus.ask("Setting", key .. "_" .. nv)
			settingsWindow(body.CanvasPosition.Y)
		end
		btn(r, "-", UDim2.fromOffset(40, 40), UDim2.new(1, -106, 0, 7), Color3.fromRGB(60, 64, 76), function()
			step(-10)
		end)
		btn(r, "+", UDim2.fromOffset(40, 40), UDim2.new(1, -60, 0, 7), Color3.fromRGB(60, 64, 76), function()
			step(10)
		end)
	end
	if not SIGNS then
		label(body, "No background music in " .. T.GAME_NAME .. " \u{00B7} Roblox's own menu (Esc) has graphics and camera mode", UDim2.new(1, -10, 0, 18), UDim2.new(), Color3.fromRGB(150, 155, 165), Enum.Font.Gotham).LayoutOrder = 99
	end
end

-- CONTROLS (H / Select): every action on this device
local function controlsWindow()
	local _, body = frame("CONTROLS")
	openName = "CONTROLS"
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 4)
	list.Parent = body
	local rows = {
		{ "PUNCH", "LMB", "R2", "PUNCH" }, { "BLOCK (tap = PARRY)", "RMB", "L2", "BLOCK" }, { "DODGE", "SPACE", "A", "DODGE" },
		{ "KICK", "E", "B", "KICK" }, { "ELBOW", "R", "X", "ELBOW" }, { "SLAM", "Q", "Y", "SLAM" },
		{ "HEAVY (style special)", "G", "R1", "MORE \u{203A} HEAVY" }, { "GRAB / THROW", "X", "L1", "MORE \u{203A} GRAB" },
		{ "DROP KICK", "F", "DPAD LEFT", "MORE \u{203A} DROP KICK" }, { "TAUNT", "T", "DPAD DOWN", "MORE \u{203A} TAUNT" },
		{ "RUN", "SHIFT", "L3", "RUN" }, { "FISTS UP / DOWN", "1", "DPAD RIGHT", "FISTS" }, { "VIEW 1ST / 3RD", "V", "R3", "VIEW" },
		{ "BONE CAM", "J", "DPAD UP", "\u{1F4F7}" }, { "HIDE UI", "K", "-", "-" }, { "CONTROLS", "H", "-", "-" },
		{ "PARTY", "P", "MENU", "PARTY" }, { "PLAYER LIST", "CLICK A NAME", "SELECT + A", "TAP A NAME" },
	}
	local head = { "ACTION", "PC", "CONTROLLER", "PHONE" }
	if SIGNS then
		-- the same pictures as the buttons; the keys keep their names
		head = { "", "\u{1F4BB}", "\u{1F3AE}", "\u{1F4F1}" }
		for _, r in rows do
			local sign = ArenaSigns.KEY[r[2]] or (if r[1] == "PLAYER LIST" then "\u{1F4CB}" else r[1])
			local more = string.find(r[4], "MORE", 1, true) ~= nil
			r[1] = sign
			r[4] = if r[4] == "-" then "-" else (if more then "\u{2795} " else "") .. sign
			r[2] = if r[2] == "CLICK A NAME" then "\u{1F5B1}" else r[2]
		end
	end
	for i, r in { head, table.unpack(rows) } do
		local f = Instance.new("Frame")
		f.Size = UDim2.new(1, -10, 0, 26)
		f.BackgroundColor3 = if i == 1 then Color3.fromRGB(50, 54, 66) else Color3.fromRGB(28, 31, 40)
		f.Parent = body
		corner(f, 6)
		for k = 1, 4 do
			local l = label(f, r[k], UDim2.new(0.25, -8, 0.8, 0), UDim2.new((k - 1) * 0.25, 6, 0.1, 0), if k == 1 then T.BONE else T.CYAN, if i == 1 then Enum.Font.FredokaOne else Enum.Font.GothamBold)
			l.TextXAlignment = Enum.TextXAlignment.Left
		end
	end
end

-- windows other modules add (PARTY: ArenaSocial, THE PIT: ArenaPit); fn draws into the window it gets
ArenaMenus.windows = {} :: { [string]: () -> () }
-- shared look for those modules
ArenaMenus.ui = { frame = frame, btn = btn, label = label, corner = corner, stroke = stroke, close = close }
-- a window outside the HUD hides the HUD: what must show over it (an invite, THE PIT's vote) goes in the menus' own gui
function ArenaMenus.top(hud: ScreenGui): ScreenGui
	return if M2 then Kit.top() else hud
end
function ArenaMenus.setOpen(name: string?)
	openName = name
end
-- any window up (ArenaHud leaves the mouse free while one is)
-- (2 Dec, owner: "use the mouse when you vote for THE PIT's arena on a computer/console") a panel outside the
-- windows (THE PIT's vote, its result card) sets this while it shows: ArenaHud leaves the mouse free
ArenaMenus.overlay = false

function ArenaMenus.anyOpen(): boolean
	return window ~= nil and window.Parent ~= nil
end

function ArenaMenus.isOpen(name: string): boolean
	return openName == name
end

-- (7 Dec, console: 45 % of new pad players left within a minute) a window that opens puts the pad's selection on its
-- first button (top row first, left first; the X only when there is nothing else), and B closes the window
local function padFocus()
	local w = window
	if not UserInputService.GamepadEnabled or not w or not w.Parent then
		return
	end
	local cur = GuiService.SelectedObject
	if cur and cur:IsDescendantOf(w) then
		return -- (already in it: a redraw keeps the spot when it can)
	end
	local best: GuiObject? = nil
	local by, bx = math.huge, math.huge
	for _, d in w:GetDescendants() do
		if d:IsA("GuiButton") and d.Selectable and d.Visible and d.Name ~= "Close" and d.AbsoluteSize.X > 4 then
			local p = d.AbsolutePosition
			if p.Y < by - 4 or (math.abs(p.Y - by) <= 4 and p.X < bx) then
				best, by, bx = d, p.Y, p.X
			end
		end
	end
	GuiService.SelectedObject = best or w:FindFirstChild("Close", true) :: GuiObject?
end
ContextActionService:BindActionAtPriority("ArenaMenuBack", function(_n, state, _input)
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	if window and window.Parent then
		close()
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.ContextActionPriority.High.Value + 11, Enum.KeyCode.ButtonB)

function ArenaMenus.open(name: string)
	task.delay(0.1, padFocus)
	if openName == name then
		close()
		return
	end
	if name == "SHOP" then
		-- (3 Dec) counted for the visit row (ArenaClient sends it in "Perf"; read locally only)
		player:SetAttribute("ShopOpens", (tonumber(player:GetAttribute("ShopOpens")) or 0) + 1)
		shop()
	elseif name == "BAG" then
		bag()
	elseif name == "DAILY" then
		dailyWindow()
	elseif name == "SETTINGS" then
		settingsWindow()
	elseif name == "CONTROLS" then
		controlsWindow()
	elseif ArenaMenus.windows[name] then
		ArenaMenus.windows[name]()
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
		Kit.keepHud = true
		local ok, err = pcall(ArenaMenus.open, n)
		Kit.keepHud = false
		if not ok then
			warn("[ArenaMenus] redraw", err)
		end
	end
end

-- (8 Dec, owner: "make the menus less laggy and much faster") the server sends the profile on every XP tick; the open
-- window is built again only when something it shows changed (not XP / the level bar), and at most once a frame
local HttpService = game:GetService("HttpService")
local QUIET = { xp = true, progress = true }
local shownSig = ""
local redrawDue = false
local function sigOf(p: { [string]: any }): string
	local copy = {}
	for k, v in p do
		if not QUIET[k] then
			copy[k] = v
		end
	end
	local ok, s = pcall(HttpService.JSONEncode, HttpService, copy)
	return if ok then s else tostring(os.clock())
end

function ArenaMenus.setProfile(p: { [string]: any })
	profile = p
	applySettings()
	local sig = sigOf(p)
	local changed = sig ~= shownSig
	shownSig = sig
	-- (the settings window redraws itself on every step: no redraw here, so a slider never jumps back)
	if changed and openName ~= "SETTINGS" and openName ~= nil and not redrawDue then
		redrawDue = true
		task.defer(function()
			redrawDue = false
			redraw()
		end)
	end
end

function ArenaMenus.setDaily(d: { [string]: any })
	daily = d
	dailyAt = os.clock()
	if openName == "DAILY" then
		redraw()
	end
end

-- THE (!) BADGE (2 Dec, owner: "no READY on DAILY, just a small (!) like THE PIT's"): one red pulsing "!" on a menu
-- tile's top-left corner; THE PIT (someone waits), DAILY (a gift ready) and BAG (your first new gloves affordable)
function ArenaMenus.alert(tile: GuiObject, on: boolean)
	local a = tile:FindFirstChild("Alert") :: TextLabel?
	if not a then
		if not on then
			return
		end
		local l = Instance.new("TextLabel")
		l.Name = "Alert"
		l.Size = UDim2.fromOffset(26, 26)
		l.Position = UDim2.new(0, -8, 0, -8)
		l.BackgroundColor3 = T.RED
		l.TextColor3 = T.BONE
		l.Font = Enum.Font.FredokaOne
		l.TextScaled = true
		l.Text = "!"
		l.ZIndex = 4
		l.Visible = false
		l.Parent = tile
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = l
		local s = Instance.new("UIStroke")
		s.Color = T.INK
		s.Thickness = 2
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = l
		local grow = Instance.new("UIScale")
		grow.Parent = l
		TweenService:Create(grow, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.2 }):Play()
		a = l
	end
	local l = a :: TextLabel
	if l.Visible ~= on then
		l.Visible = on
	end
end

-- The DAILY button's badge: a (!) while a gift is ready (the tile's clock wipe shows the wait).
local CooldownWipe = require(script.Parent:WaitForChild("CooldownWipe"))
local dailyWipe: ((number) -> ())? = nil
local function chipTick()
	local menu = gui:FindFirstChild("Menu")
	local b = menu and menu:FindFirstChild("DAILY") -- lihfolk-ignore: findfirstchild-chain (nil-safe `and`; b is checked next)
	if not b then
		return
	end
	local left = (tonumber(daily.left) or 0) - (os.clock() - dailyAt)
	-- (2 Dec, owner) the wait shows as a clock wipe on the DAILY tile, never as a time
	if not dailyWipe then
		dailyWipe = CooldownWipe.attach(b :: GuiObject, 0.22)
	end
	local waiting = not (daily.loginReady or (tonumber(daily.adventDay) or 0) > 0 and not daily.adventDone) and left > 0 and (tonumber(daily.left) or 0) >= 0;
	(dailyWipe :: any)(if waiting then left / 86400 else 0)
	local ready = (daily.loginReady or (tonumber(daily.adventDay) or 0) > 0 and not daily.adventDone)
		or ((tonumber(daily.left) or 0) >= 0 and left <= 0)
	ArenaMenus.alert(b :: GuiObject, ready == true)
end

------------------------------------------------------------------------------------------------
-- KO FX (played at the victim on a KO by someone who equipped them)

-- KO EFFECTS (2 Dec, owner: "everything in the shop must work and look great in game, so people grind"): your KO
-- effect plays on the body you knock out, for everyone near. Each one is a moment of its own:
--   BONE BURST  a spray of 16 bones and a skull out of the body, a crack and a dust ring
--   FLATLINE    a glowing green heart-monitor line over the body that beats twice and goes flat, with beeps
--   BELL        DING: two gold shock rings along the ground, a gold flash of light and the bell
local function neon(size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Parent = workspace
	return p
end

-- (3 Dec, owner: "KO effects must be much clearer") every bought KO effect now opens with the same big moment so it
-- reads from across the street: a pillar of its colour shooting up out of the body, a wide shock ring along the
-- ground, a flash of light and its name in big letters; then its own show, about twice the size it was and longer.
local function showcase(pos: Vector3, color: Color3, word: string)
	local ground = pos - Vector3.new(0, 2.6, 0)
	local pillar = neon(Vector3.new(60, 2.2, 2.2), CFrame.new(ground + Vector3.new(0, 30, 0)) * CFrame.Angles(0, 0, math.rad(90)), color, Enum.PartType.Cylinder)
	pillar.Transparency = 0.15
	pillar.Size = Vector3.new(4, 2.2, 2.2)
	pillar.CFrame = CFrame.new(ground + Vector3.new(0, 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	TweenService:Create(pillar, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(60, 2.2, 2.2), CFrame = CFrame.new(ground + Vector3.new(0, 30, 0)) * CFrame.Angles(0, 0, math.rad(90)) }):Play()
	task.delay(0.6, function()
		TweenService:Create(pillar, TweenInfo.new(0.9), { Size = Vector3.new(60, 0.2, 0.2), Transparency = 1 }):Play()
	end)
	Debris:AddItem(pillar, 1.6)
	for k = 0, 2 do
		task.delay(0.1 * k, function()
			local ring = neon(Vector3.new(0.25, 3, 3), CFrame.new(ground + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90)), color, Enum.PartType.Cylinder)
			ring.Transparency = 0.1
			TweenService:Create(ring, TweenInfo.new(0.9, Enum.EasingStyle.Quad), { Size = Vector3.new(0.25, 46 - 10 * k, 46 - 10 * k), Transparency = 1 }):Play()
			Debris:AddItem(ring, 1)
		end)
	end
	local flash = neon(Vector3.new(2, 2, 2), CFrame.new(pos), color, Enum.PartType.Ball)
	flash.Transparency = 0.2
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 40
	light.Brightness = 8
	light.Parent = flash
	TweenService:Create(flash, TweenInfo.new(0.5), { Size = Vector3.new(14, 14, 14), Transparency = 1 }):Play()
	TweenService:Create(light, TweenInfo.new(0.9), { Brightness = 0 }):Play()
	Debris:AddItem(flash, 1)
	ArenaFx.pop(pos + Vector3.new(0, 7, 0), word, color, 2.6)
end

function ArenaMenus.koFx(name: string?, victim: Model?)
	local root = victim and victim:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not name or not root then
		return
	end
	local pos = root.Position
	if name == "BoneBurst" then
		showcase(pos, T.BONE, "BONE BURST!")
		-- lihfolk-ignore: paid-random-no-policy (math.random only spreads visual bone pieces; nothing paid is random)
		for i = 1, 32 do
			local b = Instance.new("Part")
			if i == 32 then
				b.Shape = Enum.PartType.Ball
				b.Size = Vector3.new(2, 2, 2) -- (the skull)
			else
				b.Size = Vector3.new(0.5, if i % 3 == 0 then 1.1 else 1.9, 0.5)
			end
			b.Color = T.BONE
			b.Material = Enum.Material.SmoothPlastic
			b.CanCollide = i % 2 == 0 -- (half of them bounce on the ground)
			b.CanQuery = false
			b.CanTouch = false
			b.CFrame = CFrame.new(pos + Vector3.new(0, 1.5, 0)) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
			b.Parent = workspace
			b.AssemblyLinearVelocity = Vector3.new(math.random(-26, 26), math.random(30, 52), math.random(-26, 26))
			b.AssemblyAngularVelocity = Vector3.new(math.random(-14, 14), math.random(-14, 14), math.random(-14, 14))
			task.delay(2.6, function()
				if b.Parent then
					TweenService:Create(b, TweenInfo.new(0.6), { Transparency = 1 }):Play()
				end
			end)
			Debris:AddItem(b, 3.3)
		end
		ArenaFx.sound("crack", root, 1)
		task.delay(0.05, ArenaFx.sound, "crack", root, 0.8, 1.3)
		task.delay(0.12, ArenaFx.sound, "crack", root, 0.7, 0.8)
		pcall(ArenaFx.dustRing, pos)
	elseif name == "Flatline" then
		local green = Color3.fromRGB(90, 255, 120)
		showcase(pos, green, "FLATLINED")
		local cam = workspace.CurrentCamera
		local at = pos + Vector3.new(0, 6.5, 0)
		local face = if cam then CFrame.lookAt(at, Vector3.new(cam.CFrame.Position.X, at.Y, cam.CFrame.Position.Z)) else CFrame.new(at)
		local pts = { { -3.2, 0 }, { -1.6, 0 }, { -1.2, 1.4 }, { -0.8, -1.1 }, { -0.4, 0 }, { 0.2, 0 }, { 0.6, 1.9 }, { 1.0, -1.4 }, { 1.4, 0 }, { 3.2, 0 } }
		local segs: { Part } = {}
		for k = 1, #pts - 1 do
			local a = face * CFrame.new(pts[k][1] * 2, pts[k][2] * 2, 0)
			local b = face * CFrame.new(pts[k + 1][1] * 2, pts[k + 1][2] * 2, 0)
			local len = (b.Position - a.Position).Magnitude
			local seg = neon(Vector3.new(0.32, 0.32, len), CFrame.lookAt(a.Position, b.Position) * CFrame.new(0, 0, -len / 2), green)
			seg.Transparency = 1
			table.insert(segs, seg)
			-- the line draws itself left to right
			task.delay(0.03 * k, function()
				seg.Transparency = 0
			end)
		end
		local light = Instance.new("PointLight")
		light.Color = green
		light.Range = 24
		light.Brightness = 5
		light.Parent = segs[5]
		ArenaFx.sound("bell", root, 0.6, 2.6)
		task.delay(0.35, ArenaFx.sound, "bell", root, 0.6, 2.6)
		-- then it goes flat: one long beep, the line fades
		task.delay(1.4, function()
			ArenaFx.sound("bell", root, 0.55, 2.4)
			for _, seg in segs do
				TweenService:Create(seg, TweenInfo.new(1.2), { Transparency = 1 }):Play()
			end
		end)
		for _, seg in segs do
			Debris:AddItem(seg, 2.8)
		end
	elseif name == "Bell" then
		showcase(pos, T.GOLD, "DING!")
		ArenaFx.sound("bell", root, 1, 0.8)
		task.delay(0.5, ArenaFx.sound, "bell", root, 0.8, 0.8)
		-- a gold bell over the body (a dome and a wide lip, plain parts) that swings and rings twice
		local bell = Instance.new("Model")
		bell.Name = "KoBell"
		local top = pos + Vector3.new(0, 9, 0)
		local dome = neon(Vector3.new(4, 4, 4), CFrame.new(top), T.GOLD, Enum.PartType.Ball)
		dome.Material = Enum.Material.Metal
		dome.Parent = bell
		local lip = neon(Vector3.new(0.7, 5.2, 5.2), CFrame.new(top - Vector3.new(0, 1.6, 0)) * CFrame.Angles(0, 0, math.rad(90)), T.GOLD, Enum.PartType.Cylinder)
		lip.Material = Enum.Material.Metal
		lip.Parent = bell
		local clapper = neon(Vector3.new(1, 1, 1), CFrame.new(top - Vector3.new(0, 2.6, 0)), Color3.fromRGB(120, 90, 30), Enum.PartType.Ball)
		clapper.Parent = bell
		bell.PrimaryPart = dome
		bell.Parent = workspace
		local hang = CFrame.new(top + Vector3.new(0, 2, 0))
		local rel = hang:ToObjectSpace(dome.CFrame)
		task.spawn(function()
			local t0 = os.clock()
			while bell.Parent and os.clock() - t0 < 1.6 do
				local k = os.clock() - t0
				bell:PivotTo(hang * CFrame.Angles(0, 0, math.rad(28 * math.sin(k * 12) * (1 - k / 1.6))) * rel)
				task.wait()
			end
		end)
		task.delay(1.5, function()
			for _, d in bell:GetChildren() do
				if d:IsA("BasePart") then
					TweenService:Create(d, TweenInfo.new(0.4), { Transparency = 1 }):Play()
				end
			end
		end)
		Debris:AddItem(bell, 2)
	end
end

-- NEXT STEP CARD (3 Dec, GROWTH_PLAN #3: minutes 2-10): one small card at the top middle (under the cash and goal
-- bar; never over the joystick or the fight buttons), that offers the next thing at the moment it makes sense (the server picks the moment): "gloves" (first
-- gloves you can afford: BUY + wear them in one tap) or "pit" (after your 3rd KO: a 1v1 in THE PIT, a fight is
-- always found). One card at a time, X closes it, it goes by itself after OFFER_TIME s.
-- (3 Dec, owner: "a keybind to close or accept it on a computer, and a free mouse") while the card shows the mouse
-- is free (a Modal button, and ArenaMenus.offerOpen for ArenaHud's lock), ENTER takes the offer, BACKSPACE closes
-- it (the lesson's SKIP key; the card never shows in the lesson). The key caps show on the buttons on a keyboard.
local offerCard: Frame? = nil
ArenaMenus.offerOpen = false
local OFFER_KEYS = "ArenaOfferKeys"
local function closeOffer(f: Frame)
	local sel = GuiService.SelectedObject
	if sel and sel:IsDescendantOf(f) then
		GuiService.SelectedObject = nil
	end
	if offerCard == f then
		offerCard = nil
		ArenaMenus.offerOpen = false
		ContextActionService:UnbindAction(OFFER_KEYS)
		ArenaLayout.free("top", "offer")
	end
	f:Destroy()
end
local showOffer: ({ [string]: any }) -> ()
local offerWant: { [string]: any }? = nil
-- (7 Dec, T.NO_OVERLAP) an offer card waits (at most 60 s) while PAYBACK, a word banner or the GET BACKUP card is up
function ArenaMenus.offer(d: { [string]: any })
	if offerCard then
		closeOffer(offerCard)
	end
	if not (T :: any).NO_OVERLAP then
		showOffer(d)
		return
	end
	offerWant = d
	local function go()
		if offerWant ~= d then
			return -- (a newer offer came while this one waited)
		end
		if offerCard then
			closeOffer(offerCard)
		end
		if ArenaLayout.busy("side") then
			ArenaLayout.whenFree("side", function()
				ArenaMenus.offer(d)
			end, 60)
			return
		end
		showOffer(d)
		if offerCard then
			ArenaLayout.hold("top", "offer", nil, offerCard)
		end
	end
	ArenaLayout.whenFree("top", go, 60)
end
function showOffer(d: { [string]: any })
	if not gui then
		return
	end
	local keys = UserInputService.KeyboardEnabled
	local f = Instance.new("Frame")
	f.Name = "NextStep"
	f.AnchorPoint = Vector2.new(0.5, 0)
	f.Position = UDim2.new(0.5, 0, 0.21, 0)
	f.Size = UDim2.fromOffset(300, 96)
	f.BackgroundColor3 = T.INK
	f.BackgroundTransparency = 0.05
	f.Parent = gui
	local cam = workspace.CurrentCamera
	local sc = Instance.new("UIScale")
	sc.Scale = math.clamp((if cam then cam.ViewportSize.Y else 720) / 720, 0.6, 1)
	sc.Parent = f
	corner(f, 14)
	stroke(f, T.GOLD, 2)
	label(f, tostring(d.title or ""), UDim2.new(1, -60, 0, 30), UDim2.fromOffset(12, 6), T.GOLD).TextXAlignment = Enum.TextXAlignment.Left
	local line = label(f, tostring(d.line or ""), UDim2.new(1, -24, 0, 18), UDim2.fromOffset(12, 36), Color3.new(1, 1, 1), Enum.Font.GothamBold)
	line.TextXAlignment = Enum.TextXAlignment.Left
	-- (COME BACK TOMORROW) the button asks for notifications when Roblox allows the prompt for this player
	local canPing = false
	local function accept()
		if offerCard ~= f then
			return
		end
		if d.kind == "tomorrow" and canPing then
			task.spawn(function()
				pcall(function()
					game:GetService("ExperienceNotificationService"):PromptOptIn()
				end)
			end)
		elseif d.kind == "starter" and d.id == T.STARTER.id then
			MarketplaceService:PromptProductPurchase(player, T.STARTER.id)
		elseif d.kind == "gloves" and type(d.id) == "string" then
			ArenaMenus.ask("Buy", "glove_" .. d.id)
		elseif d.kind == "pit" then
			ArenaMenus.ask("PitQueue", "1")
		elseif d.kind == "shop" then
			closeOffer(f)
			tab = "GLOVES"
			ArenaMenus.open("SHOP")
			return
		end
		closeOffer(f)
	end
	local goB = btn(f, tostring(d.go or "GO") .. (if keys then "  [ENTER]" else ""), UDim2.fromOffset(if keys then 200 else 150, 30), UDim2.fromOffset(12, 58), Color3.fromRGB(46, 170, 80), accept)
	if d.kind == "tomorrow" and d.notify then
		task.spawn(function()
			local ok, can = pcall(function()
				return game:GetService("ExperienceNotificationService"):CanPromptOptInAsync()
			end)
			if ok and can == true and goB.Parent then
				canPing = true
				goB.Text = "\u{1F514} PING ME" .. (if keys then "  [ENTER]" else "")
			end
		end)
	end
	btn(f, "X", UDim2.fromOffset(30, 30), UDim2.new(1, -38, 0, 8), Color3.fromRGB(70, 74, 86), function()
		closeOffer(f)
	end)
	if keys then
		local cap = label(f, "[BACKSPACE]", UDim2.fromOffset(60, 12), UDim2.new(1, -68, 0, 40), Color3.fromRGB(150, 155, 165), Enum.Font.GothamBold)
		cap.TextXAlignment = Enum.TextXAlignment.Center
	end
	local modal = Instance.new("TextButton")
	modal.Name = "MouseFree"
	modal.Modal = true
	modal.Text = ""
	modal.BackgroundTransparency = 1
	modal.Size = UDim2.fromOffset(1, 1)
	modal.Selectable = false
	modal.Parent = f
	offerCard = f
	ArenaMenus.offerOpen = true
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = goB -- (7 Dec, console: A takes the card's button, B closes it)
	end
	ContextActionService:BindActionAtPriority(OFFER_KEYS, function(_n, state, input)
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		if input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter then
			accept()
		else
			closeOffer(f)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 10, Enum.KeyCode.Return, Enum.KeyCode.KeypadEnter, Enum.KeyCode.Backspace, Enum.KeyCode.ButtonB) -- (7 Dec: pad B closes it too)
	f.Position = UDim2.new(0.5, 0, -0.3, 0)
	TweenService:Create(f, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 0.21, 0) }):Play()
	ArenaFx.sound("click", nil, 0.5, 1.2)
	task.delay(T.OFFER_TIME, function()
		if offerCard == f then
			closeOffer(f)
		end
	end)
end

function ArenaMenus.start(parent: ScreenGui)
	gui = parent
	Kit.start(parent)
	task.spawn(function()
		while true do
			task.wait(1)
			pcall(chipTick)
			if openName == "DAILY" and (tonumber(daily.left) or 0) > 0 then
				local left = (tonumber(daily.left) or 0) - (os.clock() - dailyAt)
				if M2 then
					-- (only the clock's letters change; the page is drawn again once, when the gift is ready)
					if left > 0 then
						Pages.tick(left)
					elseif left > -1.05 then
						redraw()
					end
				elseif left <= 0 or math.floor(left) % 5 == 0 then
					redraw()
				end
			end
		end
	end)
end

return ArenaMenus
