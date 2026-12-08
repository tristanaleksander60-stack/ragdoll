--!strict
-- SIGNS, NOT WORDS (7 Dec, owner: "remove every text that comes up on the screen; everything must be intuitive, so all
-- ages understand ALL of it without text"). One small picture language for the whole fight screen. Every banner, pop,
-- notice and button asks this module; a word becomes a picture, a number, or nothing when the effect already shows it.
-- Left as they are: player names, numbers, money, the names of keys, the menus a player opens, and NPC chat bubbles.
-- T.NO_TEXT = false brings every word back.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))

local ArenaSigns = {}

ArenaSigns.on = (T :: any).NO_TEXT ~= false

-- the moves: the same picture on the phone button, in the computer's key list and in the lesson
ArenaSigns.MOVE = {
	PUNCH = "\u{1F44A}", BLOCK = "\u{1F6E1}", DODGE = "\u{1F4A8}", KICK = "\u{1F9B5}", SLAM = "\u{1F4A5}",
	ELBOW = "\u{1F4AA}", HEAVY = "\u{26A1}", GRAB = "\u{270B}", ["DROP KICK"] = "\u{1F9B6}", TAUNT = "\u{1F61C}",
	RUN = "\u{1F3C3}", MORE = "\u{2795}", LESS = "\u{2796}", ["1ST"] = "\u{1F441}", ["3RD"] = "\u{1F441}",
	FINISH = "\u{1F45F}", ["WALK TO HIM"] = "\u{1F6B6}",
} :: { [string]: string }

-- the computer's keys
ArenaSigns.KEY = {
	["1"] = "\u{270A}", LMB = "\u{1F44A}", RMB = "\u{1F6E1}", SPACE = "\u{1F4A8}", G = "\u{26A1}", H = "\u{2753}",
	V = "\u{1F441}", J = "\u{1F4F1}", K = "\u{1F648}", E = "\u{1F9B5}", Q = "\u{1F4A5}", R = "\u{1F4AA}",
	X = "\u{270B}", SHIFT = "\u{1F3C3}", F = "\u{1F9B6}", T = "\u{1F61C}", M = "\u{1F4B5}", B = "\u{1F392}",
	N = "\u{1F381}", P = "\u{1F465}", U = "\u{1F94A}", L = "\u{2699}",
} :: { [string]: string }

-- THE MENUS (7 Dec): a window's title, its tabs, and what an item does. The names stay; the preview (tap the picture)
-- and the Robux cards keep their one line of words, so nobody buys the wrong thing.
ArenaSigns.MENU = {
	SHOP = "\u{1F6D2}", BAG = "\u{1F392}", DAILY = "\u{1F381}", SETTINGS = "\u{2699}", CONTROLS = "\u{1F3AE}", PARTY = "\u{1F465}", ["THE PIT"] = "\u{1F94A} \u{1F3C6}",
	["ONE LIFE"] = "\u{2764}", PASSES = "\u{2B50}", CASH = "\u{1F4B5}",
	STYLES = "\u{1F94B}", HANDS = "\u{1F94A}", ["KO FX"] = "\u{1F4A5}", TRAITS = "\u{1F4AA}", ROBUX = "\u{E002}", MINE = "\u{2705}",
	["MASTER VOLUME"] = "\u{1F50A}", ["SOUND EFFECTS"] = "\u{1F44A} \u{1F50A}", ["CAMERA SHAKE"] = "\u{1F4F3}",
	SENSITIVITY = "\u{1F5B1}", ["UI SCALE"] = "\u{1F50D}", ["SCREEN FLASHES"] = "\u{26A1}",
} :: { [string]: string }
function ArenaSigns.menu(title: string): string
	return if ArenaSigns.on then ArenaSigns.MENU[string.upper(title)] or title else title
end
-- (the numbers are ArenaTuning's `mods` and `perk`)
ArenaSigns.ITEM = {
	Boxer = "\u{1F44A}+8%  \u{1F9B5}-8%", Kicker = "\u{1F9B5}+10%  \u{1F44A}-5%", Bruiser = "\u{26A1}+10%  \u{1F6E1}+15%  \u{1F44A}-5%",
	Ghost = "\u{1F4A8}+20%  \u{26A1}-5%",
	PerkPower = "\u{1F44A}+5%", PerkCrit = "\u{1F3B2}6%  \u{1F4A5}x1.5", PerkKnock = "\u{1F3B2}8%  \u{1F4A8}x1.5", PerkGuard = "\u{1F6E1}+25%",
	PerkSurvive = "\u{1F480} \u{27A1} \u{2764}1", PerkRecover = "\u{2764} \u{23E9}",
} :: { [string]: string }

-- "2 of 3" as dots
function ArenaSigns.dots(n: number, of: number): string
	n = math.clamp(math.floor(n), 0, of)
	return string.rep("\u{25CF}", n) .. string.rep("\u{25CB}", of - n)
end

-- no word in it (numbers, money, "!", pictures): shown as it is
local function wordless(s: string): boolean
	return string.find(s, "%a%a") == nil
end

-- WORDS IN THE WORLD AND IN THE MIDDLE OF THE SCREEN (ArenaFx.pop / ArenaFx.banner). "" = show nothing: the blow's own
-- effect, sound, shake and slow motion say it.
local WORD = {
	["PARRY!"] = "\u{1F6E1}", ["PERFECT!"] = "\u{2B50}", ["GUARD BREAK!"] = "\u{1F6E1}\u{1F4A5}", ["CRIT!"] = "\u{1F4A5}",
	["COUNTER!"] = "\u{26A1}", ["LAST STAND!"] = "\u{2764}", ["GETTING UP!"] = "\u{2B06}", ["DODGE!"] = "\u{1F4A8}",
	["FIGHT!"] = "\u{1F44A}", ["ROUND WON!"] = "\u{1F3C6}", ["ROUND LOST"] = "\u{1F494}", ["DRAW ROUND"] = "\u{1F91D}",
	["CLASS OVER"] = "\u{2705}",
	-- why a hit on someone does not count
	ROOKIE = "\u{1F6E1}", SHIELD = "\u{1F6E1}", ["ROOKIE SHIELD"] = "\u{1F6E1}", ["RING IS BUSY"] = "\u{26D4}",
	["IN THE RING"] = "\u{26D4}", PIT = "\u{26D4}", WAIT = "\u{23F3}", PARTY = "\u{1F465}", TEAM = "\u{1F465}",
	["WAITING FOR A CHALLENGER"] = "\u{1F94A} \u{23F3}",
} :: { [string]: string }

function ArenaSigns.word(text: string): string
	if not ArenaSigns.on or wordless(text) then
		return text
	end
	local up = string.upper(text)
	local w = WORD[up]
	-- (8 Dec, owner: "remove the stars and lightning emoji round your head", T.NO_HEAD_SIGNS) PERFECT and COUNTER
	-- show nothing over the head: the blow's own flash and sound say it
	if (T :: any).NO_HEAD_SIGNS and (up == "PERFECT!" or up == "COUNTER!") then
		w = ""
	end
	if w then
		return w
	end
	-- "KICK! [ E ]", "DODGE! [SPACE]": the move's picture and its key
	local move, key = string.match(up, "^([%a ]+)!%s*%[%s*(.-)%s*%]$")
	if move then
		local sign = ArenaSigns.MOVE[if move == "DUCK" then "DODGE" else move]
		return if sign then sign .. " " .. key else key
	end
	local only = string.match(up, "^([%a ]+)!$")
	if only == "DUCK" or only == "KICK" then
		return ArenaSigns.MOVE[if only == "DUCK" then "DODGE" else only]
	end
	local n, of = string.match(up, "^STOMP (%d+)/(%d+)$")
	if n then
		return ArenaSigns.dots(tonumber(n) or 0, tonumber(of) or 3)
	end
	local round = string.match(up, "^ROUND (%d+)")
	if round then
		return round
	end
	local again = string.match(up, "^RING AGAIN IN (%d+)")
	if again then
		return "\u{23F3} " .. again
	end
	local day = string.match(up, "^DAY (%d+)")
	if day then
		return "\u{1F381} " .. day
	end
	if string.find(up, "SOON", 1, true) then
		return "\u{1F512}"
	end
	if string.find(up, "^SQUARE UP") then
		return "\u{2694}"
	end
	return ""
end

-- NOTICES (the server's "Toast"): only what is about YOU and needs an answer, as one picture. { find, sign }, first match
-- wins, "" = nothing (news about others, or something you already see happen).
local NOTICE: { { string } } = {
	{ "NOT ENOUGH CASH", "\u{1F4B5} \u{274C}" },
	{ "BUSIER SERVER", "\u{1F680}" },
	{ "FISTS DOWN", "\u{270A} \u{2B07}" },
	{ "AFTER A HIT", "\u{23F3}" }, { "WAIT A MOMENT", "\u{23F3}" },
	{ "SEARCHING", "\u{1F50D} \u{1F94A}" }, { "IN THE QUEUE", "\u{1F50D} \u{1F94A}" },
	{ "LEFT THE QUEUE", "\u{1F94A} \u{274C}" }, { "CHALLENGER STEPS IN", "\u{2694}" }, { "PIT RANK", "\u{1F3C6} \u{2B06}" },
	{ "JOINED THE PARTY", "\u{1F465} \u{2705}" }, { "LEFT THE PARTY", "\u{1F465} \u{2B07}" }, { "PARTY ENDED", "\u{1F465} \u{274C}" },
	{ "LEAD THE PARTY", "\u{1F465} \u{1F451}" }, { "PARTY IS FULL", "\u{1F465} \u{274C}" }, { "INVITE SENT", "\u{2709} \u{2705}" },
	{ "SENT TO", "\u{2709} \u{2705}" }, { "DID NOT ANSWER", "\u{2709} \u{274C}" }, { "DECLINED", "\u{2709} \u{274C}" },
	{ "WINNER GETS 2X", "\u{1F44A} 2x \u{1F4B5}" },
	{ "NEXT LIFE", "\u{23F3} \u{2705}" }, { "THIS LIFE", "\u{2705}" },
	{ "BACK UP! NEXT KO", "\u{2764} 1" },
	{ "FIRST KO", "\u{1F94A} \u{2B50}" },
	{ "JOIN THE COMMUNITY", "\u{1F465} \u{2795}" }, { "JOIN THE GROUP", "\u{1F465} \u{2795}" },
	{ "YOU GOT", "\u{2705}" }, { "UNLOCKED", "\u{1F513}" }, { "GIFT", "\u{1F381}" }, { "STREAK", "\u{1F381}" },
	{ "VIP", "\u{2B50} x1.5 \u{1F4B5}" }, { "THANK", "\u{2764} \u{2705}" },
	-- about others, or seen in the world already
	{ " SLAMMED ", "" }, { " IS ON FIRE", "" }, { " TOOK ", "" }, { " VS ", "" }, { "BOXING RING", "" }, { "PAYBACK", "" },
	{ " WON ", "" }, { "LEFT THE MATCH", "" }, { "SQUARE UP:", "" }, { "REMATCH:", "" },
}

function ArenaSigns.notice(text: string, color: string?): string
	if not ArenaSigns.on or wordless(text) then
		return text
	end
	local up = string.upper(text)
	local lv = string.match(up, "^LEVEL (%d+)")
	if lv then
		return "\u{2B50} " .. lv
	end
	-- money you got ("GOAL DONE ... +$40")
	local cash = string.match(text, "%+%$[%d,]+")
	if cash then
		return cash
	end
	for _, n in NOTICE do
		if string.find(up, n[1], 1, true) then
			return n[2]
		end
	end
	-- a "no" (grey or red), or good news (gold, cyan)
	return if color == nil or color == "9AA0AA" or color == "FF3B3B" then "\u{274C}" else "\u{2705}"
end

-- THE MOUSE with the button to press lit up (computer). `side` "L" or "R".
function ArenaSigns.mouse(parent: Instance, side: string, h: number): Frame
	local m = Instance.new("Frame")
	m.Name = "Mouse"
	m.Size = UDim2.fromOffset(math.floor(h * 0.72), h)
	m.BackgroundColor3 = T.BONE
	m.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.45, 0)
	c.Parent = m
	local st = Instance.new("UIStroke")
	st.Color = T.INK
	st.Thickness = 2
	st.Parent = m
	local b = Instance.new("Frame")
	b.Name = "Press"
	b.Size = UDim2.fromScale(0.5, 0.45)
	b.Position = UDim2.fromScale(if side == "R" then 0.5 else 0, 0)
	b.BackgroundColor3 = T.RED
	b.BorderSizePixel = 0
	b.Parent = m
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(0.45, 0)
	bc.Parent = b
	return m
end

-- A HAND ON THE BUTTON TO PRESS: it taps (or presses and holds) until it is moved or taken away (nil).
local hand: TextLabel? = nil
function ArenaSigns.hand(target: GuiObject?, hold: boolean?)
	local old = hand
	if old and old.Parent == target and old:GetAttribute("Hold") == (hold == true) then
		return
	end
	if old then
		old:Destroy()
		hand = nil
	end
	if not target or not ArenaSigns.on then
		return
	end
	local l = Instance.new("TextLabel")
	l.Name = "Hand"
	l:SetAttribute("Hold", hold == true)
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.Position = UDim2.fromScale(0.5, 0.95)
	l.Size = UDim2.fromScale(0.6, 0.6)
	l.BackgroundTransparency = 1
	l.TextScaled = true
	l.Text = "\u{1F446}"
	l.ZIndex = 12
	l.Parent = target
	hand = l
	-- a tap: quick and over again; a hold: up slowly and it stays there most of the time
	local info = if hold then TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, -1, false, 1.4) else TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut, -1, true)
	TweenService:Create(l, info, { Position = UDim2.fromScale(0.5, 0.55) }):Play()
end

-- a second hand that taps fast, for good (the GET UP button)
function ArenaSigns.tapper(target: GuiObject)
	local l = Instance.new("TextLabel")
	l.Name = "Tapper"
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.Position = UDim2.fromScale(0.82, 0.75)
	l.Size = UDim2.fromScale(0.35, 0.75)
	l.BackgroundTransparency = 1
	l.TextScaled = true
	l.Text = "\u{1F446}"
	l.ZIndex = 12
	l.Parent = target
	TweenService:Create(l, TweenInfo.new(0.13, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut, -1, true), { Position = UDim2.fromScale(0.82, 0.45) }):Play()
end

-- A BOUNCING ARROW over the one to go to (the lesson's last step). nil takes it away.
local arrow: BillboardGui? = nil
function ArenaSigns.arrow(model: Model?, up: number?)
	local part = model and (model:FindFirstChild("UpperTorso") or model:FindFirstChild("HumanoidRootPart"))
	local old = arrow
	if old and old.Parent and old.Adornee == part then
		return
	end
	if old then
		old:Destroy()
		arrow = nil
	end
	if not part or not part:IsA("BasePart") or not ArenaSigns.on then
		return
	end
	local g = Instance.new("BillboardGui")
	g.Name = "SignArrow"
	g.Adornee = part
	g.Size = UDim2.fromScale(2.4, 2.4)
	local high = up or 2.2 -- (over a name plate it hangs higher)
	g.StudsOffsetWorldSpace = Vector3.new(0, high + 1, 0)
	g.AlwaysOnTop = true
	g.LightInfluence = 0
	g.ResetOnSpawn = false
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.TextScaled = true
	l.Text = "\u{2B07}"
	l.TextColor3 = T.GOLD
	l.Parent = g
	local pg = game:GetService("Players").LocalPlayer:FindFirstChildOfClass("PlayerGui")
	g.Parent = pg
	TweenService:Create(g, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut, -1, true), { StudsOffsetWorldSpace = Vector3.new(0, high, 0) }):Play()
	arrow = g
end

return ArenaSigns
