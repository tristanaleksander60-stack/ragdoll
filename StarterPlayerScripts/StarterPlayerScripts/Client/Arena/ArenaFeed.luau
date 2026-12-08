--!strict
-- THE NEWS AT THE TOP RIGHT (7 Dec, owner: "notices like TOOK THE BELT visible, exactly like SQUARE UP"; T.FEED).
-- Measured from a public gameplay video (1280 x 720): small heavy letters with a black edge, no box behind them, right
-- edge 18 px in, 86 px down, lines 19-25 px apart; a small picture, the NAME in white and what happened in colour; the
-- newest on top, the older ones move down; it fades in with a short slide, stays about 7.5 s and fades out. It also
-- shows while you fight.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local Kit = require(script.Parent:WaitForChild("ArenaMenuKit"))

local ArenaFeed = {}

ArenaFeed.on = (T :: any).FEED == true

local LIFE = 7.5
local MAX = 4
local GOLD = Color3.fromRGB(255, 205, 74)
local RED = Color3.fromRGB(255, 92, 92)
local ORANGE = Color3.fromRGB(255, 154, 46)
local WHITE = Color3.new(1, 1, 1)

-- { what the server says after the name, the picture, the colour }: the first one found splits the line
local NEWS: { { any } } = {
	{ " TOOK THE BELT", "belt", GOLD }, { " HAS THE BELT", "belt", GOLD }, { " IS ON FIRE", "fire", ORANGE }, { " GOT PAYBACK ON ", nil, RED }, { " FINISHED YOU", nil, RED },
	{ " WON THE SQUARE UP VS ", "trophy", GOLD }, { " STEPPED INTO THE BOXING RING", "PerkPower", GOLD }, { " VS ", "PerkPower", GOLD },
	{ " LEFT THE MATCH", nil, Color3.fromRGB(176, 179, 188) }, { " TOOK ", "cash1", GOLD },
}
-- about you: one colour, the picture by what it says
local MINE: { { string } } = {
	{ "OG TAG", "crown" }, { "CASH", "cash1" }, { "GOAL", "trophy" }, { "LEVEL", "PerkCrit" }, { "GIFT", "gift" }, { "STREAK", "calendar" }, { "VIP", "crown" }, { "GLOVES", "PerkPower" }, { "CODE", "ticket" },
	{ "PIT", "trophy" }, { "YOU GOT", "gift" }, { "UNLOCKED", "crown" }, { "+$", "cash1" },
}

local gui: ScreenGui? = nil
local list: Frame
local count = 0

local function build()
	local g = Instance.new("ScreenGui")
	g.Name = "ArenaFeed"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.DisplayOrder = 15 -- (over the HUD, under an open menu's dark)
	pcall(function()
		(g :: any).ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	end)
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	list = Instance.new("Frame")
	list.Name = "List"
	list.AnchorPoint = Vector2.new(1, 0)
	list.BackgroundTransparency = 1
	list.Parent = g
	local l = Instance.new("UIListLayout")
	l.HorizontalAlignment = Enum.HorizontalAlignment.Right
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = list
	gui = g
end

local function plain(s: string): string
	local out = {}
	for _, c in utf8.codes(s) do
		if c < 0x2190 then
			table.insert(out, utf8.char(c))
		end
	end
	return (string.gsub(string.gsub(string.upper(table.concat(out)), "%s+", " "), "^%s*(.-)%s*$", "%1"))
end

function ArenaFeed.visible(on: boolean)
	if gui then
		(gui :: ScreenGui).Enabled = on
	end
end

-- HOLD WHILE FIGHTING (8 Dec, owner: "no notices while you are in a fight or stomping someone", T.FEED_HOLD): a line
-- that comes while you fight waits; once you have been out of the fight FEED_HOLD.calm s they show, newest last, at
-- most MAX of them, none older than FEED_HOLD.keep s. ArenaClient calls ArenaFeed.fight() on your swing, stomp, dodge,
-- and on every hit, slam, stomp or KO that you give or take.
local busyUntil = 0
local held: { { any } } = {}
local flushing = false
local function flush()
	if flushing then
		return
	end
	flushing = true
	task.spawn(function()
		local cfg = (T :: any).FEED_HOLD
		while #held > 0 do
			task.wait(0.25)
			if os.clock() >= busyUntil then
				local h = table.remove(held, 1) :: { any }
				if os.clock() - (h[5] :: number) <= cfg.keep then
					ArenaFeed.line(h[1], h[2], h[3], h[4])
					task.wait(0.2)
				end
			end
		end
		flushing = false
	end)
end
function ArenaFeed.fight()
	local cfg = (T :: any).FEED_HOLD
	if cfg then
		busyUntil = math.max(busyUntil, os.clock() + cfg.calm)
	end
end

-- one line: `name` in white, `what` in its colour
function ArenaFeed.line(icon: string?, name: string, what: string, color: Color3)
	if (T :: any).FEED_HOLD and os.clock() < busyUntil then
		table.insert(held, { icon, name, what, color, os.clock() })
		if #held > MAX then
			table.remove(held, 1)
		end
		flush()
		return
	end
	if not gui or not (gui :: ScreenGui).Parent then
		build()
	end
	local cam = workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local px = math.clamp(math.floor(vp.Y * 0.0215 + 0.5), 12, 26)
	local high = math.floor(px * 1.5)
	list.Position = UDim2.new(1, -math.floor(math.max(10, vp.X * 0.014)), 0, math.max(54, math.floor(vp.Y * 0.107)))
	list.Size = UDim2.new(0.6, 0, 0, high * MAX)
	count += 1
	local rows = {}
	for _, r in list:GetChildren() do
		if r:IsA("Frame") then
			table.insert(rows, r)
		end
	end
	table.sort(rows, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = MAX, #rows do
		rows[i]:Destroy()
	end
	local slot = Instance.new("Frame") -- (the list moves this; the line inside slides)
	slot.Name = "News"
	slot.LayoutOrder = -count
	slot.BackgroundTransparency = 1
	slot.Size = UDim2.new(1, 0, 0, 0)
	slot.Parent = list
	TweenService:Create(slot, TweenInfo.new(0.12), { Size = UDim2.new(1, 0, 0, high) }):Play()
	local row = Instance.new("Frame")
	row.AnchorPoint = Vector2.new(1, 0)
	row.Position = UDim2.new(1, 14, 0, 0)
	row.Size = UDim2.new(1, 0, 0, high)
	row.BackgroundTransparency = 1
	row.Parent = slot
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.HorizontalAlignment = Enum.HorizontalAlignment.Right
	l.VerticalAlignment = Enum.VerticalAlignment.Center
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, math.floor(px * 0.35))
	l.Parent = row
	local parts: { { any } } = {} -- { instance, property, shown value }
	if icon and Kit.has(icon) then
		local i = Kit.pic(row, Kit.image(icon), UDim2.fromOffset(px * 1.35, px * 1.35), UDim2.new())
		i.LayoutOrder = 1
		table.insert(parts, { i, "ImageTransparency" })
	end
	for k, s in { { name, WHITE }, { what, color } } do
		if s[1] ~= "" then
			local t = Instance.new("TextLabel")
			t.LayoutOrder = 1 + k
			t.AutomaticSize = Enum.AutomaticSize.X
			t.Size = UDim2.fromOffset(0, high)
			t.BackgroundTransparency = 1
			t.FontFace = Kit.HEAVY
			t.TextSize = px
			t.TextColor3 = s[2] :: Color3
			t.Text = s[1] :: string
			t.Parent = row
			local st = Instance.new("UIStroke")
			st.Color = Color3.fromRGB(8, 8, 10)
			st.Thickness = math.max(1.5, px * 0.13)
			st.LineJoinMode = Enum.LineJoinMode.Round
			st.Parent = t
			table.insert(parts, { t, "TextTransparency" })
			table.insert(parts, { st, "Transparency" })
		end
	end
	for _, p in parts do
		(p[1] :: any)[p[2]] = 1
		TweenService:Create(p[1], TweenInfo.new(0.15), { [p[2]] = 0 }):Play()
	end
	TweenService:Create(row, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromScale(1, 0) }):Play()
	task.delay(LIFE, function()
		if not slot.Parent then
			return
		end
		for _, p in parts do
			TweenService:Create(p[1], TweenInfo.new(0.35), { [p[2]] = 1 }):Play()
		end
		task.wait(0.37)
		slot:Destroy()
	end)
end

-- the server's notice, in its own words
function ArenaFeed.say(text: string, color: string?)
	local s = plain(text)
	if s == "" or string.find(s, " SLAMMED ", 1, true) then
		return -- (you see a slam; SQUARE UP does not tell it either)
	end
	for _, n in NEWS do
		local a, b = string.find(s, n[1], 1, true)
		if a and b and a > 1 then
			ArenaFeed.line(n[2], string.sub(s, 1, a - 1), string.sub(s, a + 1), n[3])
			return
		end
	end
	local icon: string? = nil
	for _, m in MINE do
		if string.find(s, m[1], 1, true) then
			icon = m[2]
			break
		end
	end
	-- (grey = a plain word back to you: white letters, like theirs)
	local c = if color == nil or color == "9AA0AA" then WHITE elseif color == "FF3B3B" then RED elseif color == "FF9A2E" then ORANGE else GOLD
	ArenaFeed.line(icon, "", s, c)
end

return ArenaFeed
