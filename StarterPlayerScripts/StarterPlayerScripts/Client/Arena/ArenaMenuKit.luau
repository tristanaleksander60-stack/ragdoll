--!strict
-- THE MENUS' LOOK (7 Dec, owner: "all menus much nicer, like SQUARE UP 1:1"; T.MENU2). Measured from a public gameplay
-- video: one stone-framed window in the middle (about 72 % of the screen's height), the HUD gone and the world dimmed
-- behind it, your cash and the tabs down the left side, the cards three in a row in frames of brick, ring ropes and
-- gold, metal price plates, heavy white letters with a black edge, a red X on the corner. Own pictures (art/ui/menu2).
-- This module only draws; what a page shows is ArenaMenuPages, what a tap does is ArenaMenus.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaFx = require(script.Parent:WaitForChild("ArenaFx"))

local Kit = {}

Kit.on = (T :: any).MENU2 == true
Kit.keepHud = false -- (8 Dec) ArenaMenus sets it while it redraws the open window (Kit.closed leaves the HUD hidden)

local ART = (T :: any).MENU_ART or {} :: { [string]: number }
local INK = Color3.fromRGB(8, 8, 10)
local WHITE = Color3.new(1, 1, 1)
local GREY = Color3.fromRGB(176, 179, 188)
local GOLD = Color3.fromRGB(255, 205, 74)
Kit.GOLD, Kit.GREY = GOLD, GREY

local HEAVY = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
local MARKER = Font.fromEnum(Enum.Font.PermanentMarker)
Kit.HEAVY, Kit.MARKER = HEAVY, MARKER

-- the window's own units: the art is W x H, every number below is in them, one UIScale fits it to the screen
local W, H = 920, 530
local IN = { x = 82, y = 66, r = 80, b = 64 } -- (inside the stones)
local NAV = 104
Kit.CARD_W, Kit.CARD_H, Kit.GAP = 200, 243, 12

function Kit.image(key: string?): string
	local id = key and ART[key]
	return if id then "rbxassetid://" .. id else ""
end
function Kit.has(key: string?): boolean
	return key ~= nil and ART[key] ~= nil
end

------------------------------------------------------------------------------------------------
-- small pieces

export type TextOpts = { font: Font?, color: Color3?, left: boolean?, right: boolean?, wrap: boolean?, edge: number? }
-- a line of letters at most `px` high; it shrinks when the box is too narrow. (One line: the box itself is made px high.
-- Several lines: a size limit, which Roblox counts in screen pixels, hence * winScale.)
local winScale = 1
function Kit.text(parent: Instance, text: string, px: number, size: UDim2, pos: UDim2, o: TextOpts?): TextLabel
	local opt: TextOpts = o or {}
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos
	if not opt.wrap and size.Y.Scale == 0 and size.Y.Offset > px then
		l.Size = UDim2.new(size.X, UDim.new(0, px))
		l.Position = pos + UDim2.fromOffset(0, (size.Y.Offset - px) / 2)
	end
	l.FontFace = opt.font or HEAVY
	l.TextColor3 = opt.color or WHITE
	l.TextScaled = true -- (never touch TextWrapped after it: that turns the scaling off)
	l.TextXAlignment = if opt.left then Enum.TextXAlignment.Left elseif opt.right then Enum.TextXAlignment.Right else Enum.TextXAlignment.Center
	l.Text = text
	if opt.wrap then
		local lim = Instance.new("UITextSizeConstraint")
		lim.MaxTextSize = math.clamp(px * winScale, 1, 100)
		lim.Parent = l
	end
	local edge = opt.edge or math.clamp(px / 8, 1.5, 4)
	if edge > 0 then
		local s = Instance.new("UIStroke")
		s.Color = INK
		s.Thickness = edge
		s.LineJoinMode = Enum.LineJoinMode.Round
		s.Parent = l
	end
	l.Parent = parent
	return l
end

local function pic(parent: Instance, image: string, size: UDim2, pos: UDim2): ImageLabel
	local i = Instance.new("ImageLabel")
	i.BackgroundTransparency = 1
	i.Image = image
	i.ScaleType = Enum.ScaleType.Fit
	i.Size = size
	i.Position = pos
	i.Parent = parent
	return i
end
Kit.pic = pic

local function round(p: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = p
end

-- A METAL PLATE (the price and every other button). kind: gold (too dear), bright (you can pay), green (Robux, claim),
-- blue (equip, join), grey (done, locked), red
local PLATE_H = 156 -- (the picture's height)
local function plateImage(i: any, kind: string, h: number)
	i.Image = Kit.image("btn_" .. kind)
	i.ScaleType = Enum.ScaleType.Slice
	i.SliceCenter = Rect.new(66, 56, 446, 100)
	i.SliceScale = h / PLATE_H
end
function Kit.plate(parent: Instance, kind: string, text: string, w: number, h: number, pos: UDim2, fn: (() -> ())?): ImageButton
	local b = Instance.new("ImageButton")
	b.Name = "Plate"
	b.BackgroundTransparency = 1
	b.AutoButtonColor = fn ~= nil
	b.Selectable = fn ~= nil
	b.Size = UDim2.fromOffset(w, h)
	b.Position = pos
	plateImage(b, kind, h)
	b.Parent = parent
	local l = Kit.text(b, text, h * 0.44, UDim2.new(1, -h * 0.64, 0, h * 0.5), UDim2.fromOffset(h * 0.32, h * 0.235), { color = if kind == "grey" then Color3.fromRGB(222, 225, 232) else WHITE, edge = 2 })
	l.Name = "Label"
	if fn then
		local sc = Instance.new("UIScale")
		sc.Parent = b
		b.Activated:Connect(function()
			ArenaFx.sound("click", nil, 0.4)
			sc.Scale = 0.93
			TweenService:Create(sc, TweenInfo.new(0.15, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			fn()
		end)
	end
	return b
end

-- the windows of other modules colour their buttons freely: the nearest plate
local function kindOf(c: Color3): string
	local hue, sat, v = c:ToHSV()
	if sat < 0.32 or v < 0.25 then
		return "grey"
	elseif hue < 0.06 or hue > 0.9 then
		return "red"
	elseif hue < 0.19 then
		return "bright"
	elseif hue < 0.46 then
		return "green"
	end
	return "blue"
end
-- same shape of call as ArenaMenus' old btn(): a TextButton whose .Text the caller may change
function Kit.btn(parent: Instance, text: string, size: UDim2, pos: UDim2, color: Color3, fn: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos
	b.BackgroundTransparency = 1
	b.AutoButtonColor = false
	b.TextColor3 = WHITE
	b.TextTransparency = 1 -- (a button's own letters lie under its children, so a label on the plate shows them)
	b.Text = text
	b.Parent = parent
	local h = if size.Y.Offset > 0 then size.Y.Offset else 44
	local i = Instance.new("ImageLabel")
	i.Name = "Back"
	i.BackgroundTransparency = 1
	i.Size = UDim2.fromScale(1, 1)
	i.Parent = b
	local px = math.min(h, 60) * 0.34
	-- (an X is the window's red pad, any other button a plate)
	if text == "X" then
		i.Image = Kit.image("btn_x")
		px = h * 0.27
	else
		plateImage(i, kindOf(color), math.min(h, 60))
		if size.X.Scale == 0 and size.X.Offset < h * 1.6 then -- (a square one: smaller corners)
			i.SliceScale *= 0.5
			px = h * 0.2
		end
	end
	local th = if #text == 1 and text ~= "X" then h * 0.75 else math.min(h * 0.46, 24)
	local l = Kit.text(b, text, th, UDim2.new(1, -2 * px, 0, th), UDim2.new(0, px, 0.5, -th / 2), { edge = 2 })
	l.Name = "Label"
	b:GetPropertyChangedSignal("Text"):Connect(function()
		l.Text = b.Text
	end)
	b:GetPropertyChangedSignal("TextColor3"):Connect(function()
		l.TextColor3 = b.TextColor3
	end)
	b.MouseEnter:Connect(function()
		i.ImageColor3 = Color3.fromRGB(225, 225, 225)
	end)
	b.MouseLeave:Connect(function()
		i.ImageColor3 = WHITE
	end)
	b.Activated:Connect(function()
		ArenaFx.sound("click", nil, 0.4)
		fn()
	end)
	return b
end

-- same shape of call as the old label()
function Kit.label(parent: Instance, text: string, size: UDim2, pos: UDim2, color: Color3?): TextLabel
	local c = color or WHITE
	local hue, sat, v = c:ToHSV()
	if hue > 0.46 and hue < 0.56 and sat > 0.4 then -- (the old menus' light blue: here it is gold, like the other numbers)
		c = GOLD
	end
	local h = if size.Y.Offset > 0 then size.Y.Offset else 24
	return Kit.text(parent, text, h * 0.82, size, pos, { color = c, edge = if v < 0.3 then 0 else math.clamp(h / 13, 1.25, 3), wrap = string.find(text, "\n") ~= nil })
end

-- A ROW (TEAM, SETTINGS, PARTY): a dark plate with a gold cap at each end
function Kit.row(parent: Instance, order: number, h: number): Frame
	local r = Instance.new("Frame")
	r.Name = "Row"
	r.LayoutOrder = order
	r.Size = UDim2.new(1, -8, 0, h)
	r.BackgroundColor3 = Color3.fromRGB(24, 25, 31)
	r.BackgroundTransparency = 0.1
	r.Parent = parent
	round(r, 6)
	local s = Instance.new("UIStroke")
	s.Color = INK
	s.Thickness = 3
	s.Parent = r
	for _, y in { 0, 1 } do
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0, y)
		line.Position = UDim2.new(0, 10, y, if y == 0 then 3 else -3)
		line.Size = UDim2.new(1, -20, 0, 2)
		line.BackgroundColor3 = Color3.fromRGB(150, 112, 34)
		line.BorderSizePixel = 0
		line.Parent = r
	end
	for _, x in { 0, 1 } do
		local cap = Instance.new("Frame")
		cap.AnchorPoint = Vector2.new(x, 0.5)
		cap.Position = UDim2.new(x, if x == 0 then -2 else 2, 0.5, 0)
		cap.Size = UDim2.new(0, 13, 1, 6)
		cap.BackgroundColor3 = WHITE
		cap.Parent = r
		round(cap, 4)
		local g = Instance.new("UIGradient")
		g.Rotation = 90
		g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 226, 120)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(240, 170, 34)), ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 92, 10)) })
		g.Parent = cap
		local cs = Instance.new("UIStroke")
		cs.Color = INK
		cs.Thickness = 2.5
		cs.Parent = cap
		for _, y in { 0.16, 0.84 } do
			local dot = Instance.new("Frame")
			dot.AnchorPoint = Vector2.new(0.5, 0.5)
			dot.Position = UDim2.fromScale(0.5, y)
			dot.Size = UDim2.fromOffset(4, 4)
			dot.BackgroundColor3 = Color3.fromRGB(96, 58, 8)
			dot.BorderSizePixel = 0
			dot.Parent = cap
			round(dot, 2)
		end
	end
	return r
end

-- the small gold-edged sign on a card (ONE LIFE, BEST DEAL)
function Kit.tag(parent: Instance, text: string, pos: UDim2)
	local f = Instance.new("Frame")
	f.Name = "Tag"
	f.Position = pos
	f.Size = UDim2.fromOffset(0, 24)
	f.AutomaticSize = Enum.AutomaticSize.X
	f.BackgroundColor3 = Color3.fromRGB(38, 28, 8)
	f.ZIndex = 4
	f.Parent = parent
	round(f, 5)
	local s = Instance.new("UIStroke")
	s.Color = GOLD
	s.Thickness = 2.5
	s.Parent = f
	local p = Instance.new("UIPadding")
	p.PaddingLeft, p.PaddingRight = UDim.new(0, 9), UDim.new(0, 9)
	p.Parent = f
	local l = Instance.new("TextLabel")
	l.AutomaticSize = Enum.AutomaticSize.X
	l.Size = UDim2.fromScale(0, 1)
	l.BackgroundTransparency = 1
	l.FontFace = HEAVY
	l.TextSize = 12
	l.TextColor3 = GOLD
	l.Text = text
	l.ZIndex = 4
	l.Parent = f
end

------------------------------------------------------------------------------------------------
-- A CARD

export type Card = {
	frame: string, -- common (brick), rare (ring ropes), epic (gold and velvet), legendary (red and gold ropes), steel
	name: string,
	by: string?, -- the handwritten gold line
	line: string?, -- the small white line
	tag: string?,
	image: string?, -- a picture of the kit (art key)
	asset: string?, -- or a finished rbxassetid
	draw: ((GuiObject) -> ())?, -- or drawn by the caller
	plate: string,
	plateText: string,
	dim: boolean?, -- (already claimed)
	press: (() -> ())?,
	look: (() -> ())?, -- a tap on the picture
}
local WIDE = { common = "card_wide_common", steel = "card_wide_steel", gold = "card_wide_gold" }

local function picture(parent: Instance, c: Card, size: UDim2, pos: UDim2)
	local b = Instance.new("ImageButton")
	b.Name = "Picture"
	b.BackgroundTransparency = 1
	b.AutoButtonColor = false
	b.Selectable = false
	b.Size = size
	b.Position = pos
	b.ScaleType = Enum.ScaleType.Fit
	b.Parent = parent
	if c.dim then
		b.ImageTransparency = 0.45
	end
	if c.draw then
		c.draw(b)
	else
		b.Image = c.asset or Kit.image(c.image)
	end
	local look = c.look
	if look then
		b.Activated:Connect(function()
			ArenaFx.sound("click", nil, 0.4)
			look()
		end)
	end
end

-- at x, y in the page; wide = two columns, small = the DAILY size (four in a row)
function Kit.card(parent: Instance, x: number, y: number, c: Card, shape: string?): Frame
	local wide, small = shape == "wide" or shape == "smallwide", shape == "small" or shape == "smallwide"
	local k = if small then 0.66 else 1
	local h = Kit.CARD_H * k
	local w = if wide then (2 * Kit.CARD_W + Kit.GAP / k) * k else Kit.CARD_W * k
	local f = Instance.new("Frame")
	f.Name = "Card"
	f.BackgroundTransparency = 1
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.Parent = parent
	local back = pic(f, Kit.image(if wide then WIDE[c.frame] or WIDE.gold else "card_" .. c.frame), UDim2.fromScale(1, 1), UDim2.new())
	back.ScaleType = Enum.ScaleType.Stretch
	if c.dim then
		back.ImageColor3 = Color3.fromRGB(150, 150, 155)
	end
	if not wide and (c.frame == "epic" or c.frame == "legendary") then
		local crown = pic(f, Kit.image("crown"), UDim2.fromOffset(44 * k, 34 * k), UDim2.new(0.5, -22 * k, 0, -13 * k))
		crown.ZIndex = 3
	end
	if wide and not small then
		picture(f, c, UDim2.fromOffset(150, 150), UDim2.fromOffset(38, 52))
		local t = Kit.text(f, c.name, 29, UDim2.fromOffset(186, 62), UDim2.fromOffset(196, 32), { left = true, wrap = true, edge = 3.5 })
		t.TextYAlignment = Enum.TextYAlignment.Bottom
		if c.by then
			Kit.text(f, c.by, 19, UDim2.fromOffset(200, 24), UDim2.fromOffset(196, 98), { left = true, font = MARKER, color = GOLD, edge = 2 })
		end
		if c.line then
			local l = Kit.text(f, c.line, 16, UDim2.fromOffset(188, 34), UDim2.fromOffset(196, if c.by then 124 else 102), { left = true, wrap = true, edge = 1.75, color = Color3.fromRGB(232, 234, 240) })
			l.TextYAlignment = Enum.TextYAlignment.Top
		end
		Kit.plate(f, c.plate, c.plateText, 164, 46, UDim2.fromOffset(216, 168), c.press)
	elseif wide then
		picture(f, c, UDim2.fromOffset(88, 88), UDim2.fromOffset(26, 34))
		Kit.text(f, c.name, 22, UDim2.fromOffset(126, 50), UDim2.fromOffset(122, 40), { wrap = true })
		Kit.plate(f, c.plate, c.plateText, 118, 32, UDim2.fromOffset(126, 102), c.press)
	elseif small then
		picture(f, c, UDim2.fromOffset(66, 60), UDim2.fromOffset((w - 66) / 2, 24))
		Kit.text(f, c.name, 17, UDim2.new(1, -34, 0, 20), UDim2.fromOffset(17, 86), { color = if c.dim then GREY else nil })
		Kit.plate(f, c.plate, c.plateText, 104, 30, UDim2.fromOffset((w - 104) / 2, 112), c.press)
	else
		picture(f, c, UDim2.fromOffset(116, 112), UDim2.fromOffset(42, 36))
		local n = Kit.text(f, c.name, 20, UDim2.new(1, -56, 0, 24), UDim2.fromOffset(28, 142))
		n.ZIndex = 2
		if c.by then
			Kit.text(f, c.by, 16, UDim2.new(1, -44, 0, 17), UDim2.fromOffset(22, 166), { font = MARKER, color = GOLD, edge = 1.75 }).ZIndex = 2
		elseif c.line then
			Kit.text(f, c.line, 14, UDim2.new(1, -56, 0, 16), UDim2.fromOffset(28, 167), { edge = 1.5 }).ZIndex = 2
		end
		Kit.plate(f, c.plate, c.plateText, 158, 44, UDim2.fromOffset(21, 187), c.press).ZIndex = 3
	end
	if c.tag then
		Kit.tag(f, c.tag, UDim2.fromOffset(if wide then 34 else 30, if small then 18 else 30))
	end
	return f
end

------------------------------------------------------------------------------------------------
-- THE WINDOW

local root: ScreenGui? = nil
local hud: ScreenGui? = nil
local hudHid = false
local closedAt, closedName = 0, ""
local openName = ""
local scrolled: { [string]: number } = {}

-- everything that must show over an open menu (an invite, THE PIT's vote) goes in here too
function Kit.top(): ScreenGui
	local r = root
	if r and r.Parent then
		return r
	end
	local g = Instance.new("ScreenGui")
	g.Name = "ArenaMenu"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.DisplayOrder = 20
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	root = g
	return g
end

function Kit.start(theHud: ScreenGui)
	hud = theHud
	if Kit.on then
		task.delay(8, function() -- (the pictures are fetched in the quiet, so the first menu does not open empty)
			local all = {}
			for key in ART do
				table.insert(all, Kit.image(key))
			end
			pcall(function()
				ContentProvider:PreloadAsync(all)
			end)
		end)
	end
end

function Kit.cashText(n: any): string
	local s = tostring(math.floor(tonumber(n) or 0))
	local out, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
	while k > 0 do
		out, k = string.gsub(out, "^(-?%d+)(%d%d%d)", "%1,%2")
	end
	return "$" .. out
end

export type Tab = { name: string, icon: string?, asset: string?, alert: boolean? }
export type Win = { w: Frame, body: ScrollingFrame, scale: number, mark: (string) -> (), jump: (number, boolean?) -> () }

-- `tabs` = the list down the left (a tap calls `pick`); without it the body takes the whole width under `title`
function Kit.window(name: string, title: string?, cash: any, tabs: { Tab }?, picked: string?, pick: ((string) -> ())?, close: () -> (), parentOver: Instance?): Win
	local again = closedName == name and os.clock() - closedAt < 0.1 -- (a redraw: no pop, the list stays where it was)
	openName = name
	local parent = parentOver or Kit.top()
	local h = hud
	if h and h.Enabled then
		h.Enabled = false
		hudHid = true
	end
	local cam = workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local touchSmall = vp.Y < 560
	local scale = math.min(vp.Y * (if touchSmall then 0.9 else 0.74) / H, vp.X * 0.9 / W)
	winScale = scale
	local holder = Instance.new("Frame") -- (the dark over the world; it also takes the taps beside the window)
	holder.Name = "ArenaWindow"
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundColor3 = Color3.fromRGB(34, 38, 52)
	holder.BackgroundTransparency = 0.42
	holder.BorderSizePixel = 0
	holder.Active = true
	holder.ZIndex = 10
	holder.Parent = parent
	-- (a Modal button frees the mouse from first person while a window is open)
	local modal = Instance.new("TextButton")
	modal.Name = "MouseFree"
	modal.Modal = true
	modal.Text = ""
	modal.BackgroundTransparency = 1
	modal.Size = UDim2.fromOffset(1, 1)
	modal.Selectable = false
	modal.Parent = holder
	local w = Instance.new("Frame")
	w.Name = "Window"
	w.AnchorPoint = Vector2.new(0.5, 0.5)
	w.Position = UDim2.fromScale(0.5, 0.5)
	w.Size = UDim2.fromOffset(W, H)
	w.BackgroundTransparency = 1
	w.Parent = holder
	local sc = Instance.new("UIScale")
	sc.Scale = scale
	sc.Parent = w
	local stone = pic(w, Kit.image("window"), UDim2.fromScale(1, 1), UDim2.new())
	stone.Name = "Stone"
	stone.ScaleType = Enum.ScaleType.Stretch
	-- the red X on the corner
	local x = Instance.new("ImageButton")
	x.Name = "Close"
	x.BackgroundTransparency = 1
	x.AnchorPoint = Vector2.new(0.5, 0.5)
	x.Position = UDim2.new(1, -36, 0, 30)
	x.Size = UDim2.fromOffset(62, 58)
	x.Image = Kit.image("btn_x")
	x.ZIndex = 20
	x.Parent = w
	Kit.text(x, "X", 32, UDim2.new(1, 0, 0, 32), UDim2.fromOffset(0, 13), { edge = 3 })
	x.Activated:Connect(function()
		ArenaFx.sound("click", nil, 0.4)
		close()
	end)
	-- the cash, then the tabs
	local left = IN.x + 2
	local marks: { [string]: (boolean) -> () } = {}
	if tabs then
		pic(w, Kit.image("cash1"), UDim2.fromOffset(28, 28), UDim2.fromOffset(left + 4, IN.y + 8))
		Kit.text(w, Kit.cashText(cash), 16, UDim2.fromOffset(NAV - 32, 22), UDim2.fromOffset(left + 34, IN.y + 11), { left = true, edge = 2 })
		for i, t in tabs do
			local b = Instance.new("TextButton")
			b.Name = t.name
			b.Text = ""
			b.AutoButtonColor = false
			b.Position = UDim2.fromOffset(left, IN.y + 44 + (i - 1) * 46)
			b.Size = UDim2.fromOffset(NAV, 40)
			b.BackgroundColor3 = Color3.fromRGB(12, 13, 17)
			b.Parent = w
			round(b, 7)
			local edge = Instance.new("UIStroke")
			edge.Color = Color3.fromRGB(58, 61, 72)
			edge.Thickness = 2
			edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			edge.Parent = b
			local bar = Instance.new("Frame")
			bar.Position = UDim2.fromOffset(0, 5)
			bar.Size = UDim2.new(0, 5, 1, -10)
			bar.BackgroundColor3 = Color3.fromRGB(232, 44, 48)
			bar.BorderSizePixel = 0
			bar.Parent = b
			local icon = pic(b, t.asset or Kit.image(t.icon), UDim2.fromOffset(25, 25), UDim2.fromOffset(7, 7))
			local l = Kit.text(b, t.name, 14, UDim2.new(1, -37, 0, 20), UDim2.fromOffset(34, 10), { left = true, edge = 1.75 })
			if t.alert then
				local dot = Kit.text(b, "1", 12, UDim2.fromOffset(19, 19), UDim2.new(1, -13, 0, -6), { edge = 0 })
				dot.BackgroundTransparency = 0
				dot.BackgroundColor3 = Color3.fromRGB(224, 40, 44)
				dot.ZIndex = 5
				round(dot, 10)
			end
			marks[t.name] = function(on: boolean)
				b.BackgroundTransparency = if on then 0.1 else 1
				edge.Enabled = on
				bar.Visible = on
				l.TextColor3 = if on then WHITE else GREY
				icon.ImageTransparency = if on then 0 else 0.25
			end
			marks[t.name](t.name == picked)
			b.Activated:Connect(function()
				ArenaFx.sound("click", nil, 0.4)
				if pick then
					pick(t.name)
				end
			end)
		end
		left += NAV + 12
	end
	local top = IN.y
	if title then
		Kit.text(w, title, 34, UDim2.new(1, -(left + IN.r + 190), 0, 40), UDim2.fromOffset(left + 6, IN.y + 8), { left = true, edge = 4 }).Name = "Title"
		top += 56
	end
	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.Position = UDim2.fromOffset(left, top)
	body.Size = UDim2.new(1, -(left + IN.r - 4), 1, -(top + IN.b))
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.ScrollBarThickness = 7
	body.ScrollBarImageColor3 = Color3.fromRGB(126, 158, 206)
	body.VerticalScrollBarInset = Enum.ScrollBarInset.None
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.CanvasSize = UDim2.new()
	body.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
	body.Parent = w
	body:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		scrolled[name] = body.CanvasPosition.Y
	end)
	if again then
		local y = scrolled[name] or 0
		if y > 0 then
			task.delay(0.03, function() -- (once the page has its height)
				if body.Parent then
					body.CanvasPosition = Vector2.new(0, y)
				end
			end)
		end
	else
		scrolled[name] = 0
		sc.Scale = scale * 0.9
		TweenService:Create(sc, TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = scale }):Play()
	end
	local win: Win = {
		w = holder,
		body = body,
		scale = scale,
		mark = function(tab: string)
			for n, f in marks do
				f(n == tab)
			end
		end,
		jump = function(y: number, now: boolean?)
			local to = Vector2.new(0, math.max(0, y * scale))
			if now then
				body.CanvasPosition = to
			else
				TweenService:Create(body, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CanvasPosition = to }):Play()
			end
		end,
	}
	return win
end

function Kit.closed()
	if openName == "" then
		return
	end
	closedName, closedAt = openName, os.clock()
	openName = ""
	if Kit.keepHud then
		return -- (8 Dec: a redraw opens the window again at once, so the big HUD is not switched on and off)
	end
	local h = hud
	if h and hudHid then
		h.Enabled = true
	end
	hudHid = false
end

return Kit
