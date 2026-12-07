--!strict
-- THE PIT on this screen (master spec phase 10; the server decides all: Server ArenaPit).
--   THE PIT window (the menu button): your RP, tier, peak tier, ranked W/L and the season's, the five tiers and their
--   RP, the queue buttons 1v1 / 2v2 / 3v3 (with how many wait), LEAVE QUEUE, KING OF THE PIT (the season's top 10) and
--   TOP FIGHTERS (all-time KOs, ArenaBoard).
--   A match: the arena vote (THE CELLAR / THE CAGE / THE ROOF, live counts, a timer), ROUND n with the score, FIGHT!,
--   the round's winner, and the result card (WIN/LOSS, RP +/-, the new tier). LEAVE MATCH forfeits (a loss).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaFx = require(script.Parent:WaitForChild("ArenaFx"))
local ArenaMenus = require(script.Parent:WaitForChild("ArenaMenus"))

local ArenaPit = {}

local player = Players.LocalPlayer
ArenaPit.ask = function(_kind: string, _arg: any?) end
ArenaPit.onInfo = function() end -- (ArenaHud: the "(!)" on THE PIT re-checks when your queue changes)


local gui: ScreenGui
local pitInfo: { [string]: any } = {}

-- true while you wait in a queue yourself (2 Dec fix: it sat above pitInfo's declaration, read a nil global and
-- crashed the HUD's build, so no key or click worked)
function ArenaPit.queuedNow(): boolean
	return typeof(pitInfo.queued) == "number" and (pitInfo.queued :: number) > 0 and pitInfo.inMatch ~= true
end
local koBoard: { any } = {}
local voteFrame: Frame? = nil
local resultFrame: Frame? = nil
local resultCard: (a: { [string]: any }) -> ()
local lastMode = 1
local matchBar: Frame? = nil
local myTeam = 1

local TIER_COLOR = {
	STREET = Color3.fromRGB(170, 175, 185), GYM = Color3.fromRGB(90, 200, 120), CONTENDER = Color3.fromRGB(80, 160, 255),
	MASTER = Color3.fromRGB(190, 110, 255), LEGEND = T.GOLD,
}

local function tierColor(name: any): Color3
	return (TIER_COLOR :: any)[tostring(name)] or T.BONE
end

local function pitWindow()
	local ui = ArenaMenus.ui
	local w, body = ui.frame("THE PIT")
	ArenaMenus.setOpen("THE PIT")
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, 10)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = body
	local _ = w
	local GREY = Color3.fromRGB(150, 155, 165)
	-- YOU (2 Dec UI repair: one clear order): the tier big on the left, the RP and the peak under it; ranked and season
	-- records on the right, right-aligned
	local me = Instance.new("Frame")
	me.LayoutOrder = 0
	me.Size = UDim2.new(1, -10, 0, 104)
	me.BackgroundColor3 = Color3.fromRGB(28, 31, 40)
	me.Parent = body
	ui.corner(me, 14)
	ui.stroke(me, tierColor(pitInfo.tier), 3)
	ui.label(me, tostring(pitInfo.tier or "STREET"), UDim2.new(0.55, -16, 0, 44), UDim2.fromOffset(16, 8), tierColor(pitInfo.tier)).TextXAlignment = Enum.TextXAlignment.Left
	ui.label(me, tostring(pitInfo.rp or T.PIT_START_RP) .. " RP", UDim2.new(0.55, -16, 0, 26), UDim2.fromOffset(16, 54), Color3.new(1, 1, 1)).TextXAlignment = Enum.TextXAlignment.Left
	ui.label(me, "PEAK " .. tostring(pitInfo.peakTier or "STREET"), UDim2.new(0.55, -16, 0, 16), UDim2.fromOffset(16, 82), GREY, Enum.Font.GothamBold).TextXAlignment = Enum.TextXAlignment.Left
	ui.label(me, "RANKED", UDim2.new(0.42, -16, 0, 16), UDim2.new(0.58, 0, 0, 12), GREY, Enum.Font.GothamBold).TextXAlignment = Enum.TextXAlignment.Right
	ui.label(me, tostring(pitInfo.wins or 0) .. "W  " .. tostring(pitInfo.losses or 0) .. "L", UDim2.new(0.42, -16, 0, 24), UDim2.new(0.58, 0, 0, 28), T.CYAN).TextXAlignment = Enum.TextXAlignment.Right
	ui.label(me, "SEASON " .. tostring(pitInfo.seasonId or ""), UDim2.new(0.42, -16, 0, 16), UDim2.new(0.58, 0, 0, 56), GREY, Enum.Font.GothamBold).TextXAlignment = Enum.TextXAlignment.Right
	ui.label(me, tostring(pitInfo.sWins or 0) .. "W  " .. tostring(pitInfo.sLosses or 0) .. "L", UDim2.new(0.42, -16, 0, 22), UDim2.new(0.58, 0, 0, 74), T.GOLD).TextXAlignment = Enum.TextXAlignment.Right
	-- the tiers: five equal cells, the name on top and the RP it starts at under it
	local tiers = Instance.new("Frame")
	tiers.LayoutOrder = 2
	tiers.Size = UDim2.new(1, -10, 0, 52)
	tiers.BackgroundTransparency = 1
	tiers.Parent = body
	local list = if type(pitInfo.tiers) == "table" then pitInfo.tiers else T.PIT_TIERS
	local n = #list
	for i, t in list do
		local x = n - i -- (STREET first)
		local mine = pitInfo.tier == t.name
		local c = Instance.new("Frame")
		c.Size = UDim2.new(1 / n, -6, 1, 0)
		c.Position = UDim2.new(x / n, 3, 0, 0)
		c.BackgroundColor3 = if mine then tierColor(t.name) else Color3.fromRGB(40, 44, 56)
		c.Parent = tiers
		ui.corner(c, 8)
		ui.label(c, t.name, UDim2.new(1, -8, 0, 22), UDim2.fromOffset(4, 5), if mine then T.INK else tierColor(t.name))
		ui.label(c, t.min .. "+ RP", UDim2.new(1, -8, 0, 16), UDim2.fromOffset(4, 30), if mine then T.INK else GREY, Enum.Font.GothamBold)
	end
	-- (THE PIT GRIND) the streak and today's double-cash wins
	local grind = ui.label(body, "\u{1F525} WIN STREAK x" .. tostring(pitInfo.streak or 0) .. "  (BEST x" .. tostring(pitInfo.best or 0) .. ")   \u{00B7}   DOUBLE CASH WINS LEFT TODAY: " .. tostring(pitInfo.dailyLeft or T.PIT_DAILY_WINS), UDim2.new(1, -10, 0, 22), UDim2.new(), T.GOLD, Enum.Font.GothamBold)
	grind.LayoutOrder = 1
	-- the queue: three equal buttons; under them the state line and LEAVE (only live while queued or in a match)
	local q = Instance.new("Frame")
	q.LayoutOrder = 3
	q.Size = UDim2.new(1, -10, 0, 104)
	q.BackgroundTransparency = 1
	q.Parent = body
	local sizes = if type(pitInfo.sizes) == "table" then pitInfo.sizes else {}
	local inQueue = typeof(pitInfo.queued) == "number" and (pitInfo.queued :: number) > 0
	for mode = 1, 3 do
		local queued = pitInfo.queued == mode
		local count = tostring(sizes[mode] or 0) .. "/" .. (mode * 2)
		-- (THE PIT GRIND) 1v1 always finds a fight: a challenger after PIT_BOT_WAIT s
		local text = if queued then (if mode == 1 then "SEARCHING... CHALLENGER SOON" else ("SEARCHING " .. count)) elseif mode == 1 then "1v1 \u{00B7} ALWAYS A FIGHT" else (mode .. "v" .. mode .. "  " .. count)
		local color = if queued then Color3.fromRGB(60, 170, 90) elseif inQueue or pitInfo.inMatch then Color3.fromRGB(110, 40, 44) else T.RED
		local b = ui.btn(q, text, UDim2.new(1 / 3, -8, 0, 52), UDim2.new((mode - 1) / 3, 4, 0, 0), color, function()
			if not queued and not pitInfo.inMatch then
				ArenaPit.ask("PitQueue", tostring(mode))
			end
		end)
		if queued then
			ui.stroke(b, Color3.new(1, 1, 1), 3) -- (the one you picked)
		end
	end
	local state = if pitInfo.inMatch then "MATCH FOUND \u{00B7} IN THE PIT" elseif inQueue then ("IN QUEUE \u{00B7} " .. tostring(pitInfo.queued) .. "v" .. tostring(pitInfo.queued) .. " \u{00B7} WAITING FOR FIGHTERS") else "PICK A MODE TO QUEUE"
	ui.label(q, state, UDim2.new(1, -176, 0, 22), UDim2.fromOffset(4, 70), if pitInfo.inMatch then T.GOLD elseif inQueue then Color3.fromRGB(110, 255, 120) else GREY, Enum.Font.GothamBold).TextXAlignment = Enum.TextXAlignment.Left
	local live = inQueue or pitInfo.inMatch == true
	local leave = ui.btn(q, if pitInfo.inMatch then "LEAVE MATCH" else "LEAVE QUEUE", UDim2.fromOffset(160, 40), UDim2.new(1, -164, 0, 62), if live then Color3.fromRGB(110, 114, 126) else Color3.fromRGB(44, 47, 56), function()
		if live then
			ArenaPit.ask("PitLeave", nil)
		end
	end)
	leave.AutoButtonColor = live
	leave.TextTransparency = if live then 0 else 0.55
	-- the boards side by side
	local boards = Instance.new("Frame")
	boards.LayoutOrder = 4
	boards.Size = UDim2.new(1, -10, 0, 260)
	boards.BackgroundTransparency = 1
	boards.Parent = body
	for k, spec in { { "\u{1F451} KING OF THE PIT", pitInfo.board, "rp", " RP" }, { "\u{1F9B4} TOP FIGHTERS", koBoard, "kos", " KOs" } } do
		local b = Instance.new("Frame")
		b.Size = UDim2.new(0.5, -6, 1, 0)
		b.Position = UDim2.new((k - 1) * 0.5, if k == 1 then 0 else 6, 0, 0)
		b.BackgroundColor3 = Color3.fromRGB(28, 31, 40)
		b.Parent = boards
		ui.corner(b, 12)
		ui.stroke(b, T.GOLD, 2)
		ui.label(b, spec[1] :: string, UDim2.new(1, -16, 0, 28), UDim2.fromOffset(8, 6), T.GOLD)
		local rows = if type(spec[2]) == "table" then spec[2] :: { any } else {}
		if #rows == 0 then
			ui.label(b, "Fills up when the game is live", UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 44), Color3.fromRGB(150, 155, 165), Enum.Font.Gotham)
		end
		for i, r in rows do
			if i > 10 then
				break
			end
			local row = ui.label(b, i .. ". " .. tostring(r.name) .. " \u{00B7} " .. (if type(r.txt) == "string" then r.txt else tostring(r[spec[3] :: string]) .. (spec[4] :: string)), UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 38 + (i - 1) * 21), if i == 1 then T.GOLD else Color3.new(1, 1, 1), Enum.Font.GothamBold)
			row.TextXAlignment = Enum.TextXAlignment.Left
		end
	end
	local note = ui.label(body, "Best of 3. 1v1 gives you a CHALLENGER bot if nobody comes (half RP). Win in a row for streak cash. Leaving a match counts as a loss.", UDim2.new(1, -10, 0, 20), UDim2.new(), Color3.fromRGB(150, 155, 165), Enum.Font.Gotham)
	note.LayoutOrder = 5
end

local function openWindow()
	ArenaPit.ask("PitQueue", "info")
	ArenaPit.ask("Board", nil)
	pitWindow()
end

------------------------------------------------------------------------------------------------
-- a match

-- the vote and the result card free the mouse (a Modal button + ArenaMenus.overlay) and give a pad a selection
local function overlayChanged()
	ArenaMenus.overlay = voteFrame ~= nil or resultFrame ~= nil
end
local function freeMouse(f: GuiObject)
	local modal = Instance.new("TextButton")
	modal.Name = "MouseFree"
	modal.Modal = true
	modal.Text = ""
	modal.BackgroundTransparency = 1
	modal.Size = UDim2.fromOffset(1, 1)
	modal.Selectable = false
	modal.Parent = f
end
local function dropSelection(f: Instance)
	local sel = GuiService.SelectedObject
	if sel and sel:IsDescendantOf(f) then
		GuiService.SelectedObject = nil
	end
end

local function clearVote()
	if voteFrame then
		dropSelection(voteFrame)
		voteFrame:Destroy()
		voteFrame = nil
	end
	overlayChanged()
end

local function clearResult()
	if resultFrame then
		dropSelection(resultFrame)
		resultFrame:Destroy()
		resultFrame = nil
	end
	overlayChanged()
end


-- (2 Dec, owner: "no UI too big on any device") a fixed-size panel shrinks to fit the screen (never grows)
local function fitScale(f: GuiObject, w: number, h: number, maxW: number, maxH: number): number
	local cam = workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local k = math.clamp(math.min(vp.X * maxW / w, vp.Y * maxH / h), 0.45, 1)
	local sc = Instance.new("UIScale")
	sc.Scale = k
	sc.Parent = f
	return k
end
local function vote(a: { [string]: any })
	clearVote()
	ArenaMenus.close()
	myTeam = tonumber(a.team) or 1
	lastMode = tonumber(a.mode) or lastMode
	clearResult()
	if (tonumber(a.t) or 1) <= 0 then
		return -- (a CHALLENGER match: no vote, straight to the round)
	end
	local ui = ArenaMenus.ui
	local f = Instance.new("Frame")
	f.Name = "PitVote"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.45)
	f.Size = UDim2.fromOffset(620, 300)
	fitScale(f, 620, 300, 0.94, 0.8)
	f.BackgroundColor3 = T.INK
	f.ZIndex = 60
	f.Parent = ArenaMenus.top(gui)
	ui.corner(f, 18)
	ui.stroke(f, T.GOLD, 3)
	voteFrame = f
	local head = ui.label(f, "THE PIT \u{00B7} " .. tostring(a.mode) .. "v" .. tostring(a.mode) .. " \u{00B7} VOTE THE ARENA", UDim2.new(1, -20, 0, 36), UDim2.fromOffset(10, 10), T.GOLD)
	head.ZIndex = 61
	-- the two sides
	local roster = if type(a.roster) == "table" then a.roster else { {}, {} }
	for side = 1, 2 do
		local names = {}
		for _, r in roster[side] or {} do
			if r.bot then
				table.insert(names, "CHALLENGER " .. tostring(r.name) .. " LV " .. tostring(r.level) .. " (" .. tostring(r.tier) .. ")")
			else
				table.insert(names, tostring(r.name) .. " (" .. tostring(r.tier) .. ")")
			end
		end
		local l = ui.label(f, (if side == myTeam then "YOU: " else "VS: ") .. table.concat(names, ", "), UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 50 + (side - 1) * 24), if side == myTeam then T.CYAN else T.RED, Enum.Font.GothamBold)
		l.ZIndex = 61
	end
	local arenas = if type(a.arenas) == "table" then a.arenas else T.PIT_ARENAS
	local first: GuiObject? = nil
	for i, name in arenas do
		local b = ui.btn(f, tostring(name), UDim2.new(1 / 3, -16, 0, 110), UDim2.new((i - 1) / 3, 8, 0, 110), Color3.fromRGB(50, 54, 66), function()
			ArenaPit.ask("PitVote", tostring(i))
			ArenaFx.sound("click", nil, 0.5)
		end)
		b.Name = "Arena" .. i
		b.ZIndex = 61
		b.Selectable = true
		first = first or b
	end
	-- (2 Dec, owner) the mouse is free while you vote; a pad starts on the first arena (A votes)
	freeMouse(f)
	overlayChanged()
	if first and UserInputService.GamepadEnabled then
		GuiService.SelectedObject = first
	end
	local timer = ui.label(f, "", UDim2.new(1, -20, 0, 30), UDim2.new(0, 10, 1, -44), Color3.new(1, 1, 1))
	timer.ZIndex = 61
	local t0, total = os.clock(), tonumber(a.t) or T.PIT_VOTE
	task.spawn(function()
		while f.Parent do
			local left = total - (os.clock() - t0)
			if left <= 0 then
				clearVote()
				return
			end
			timer.Text = string.format("%ds", math.ceil(left))
			task.wait(0.2)
		end
	end)
end

local function scoreBar(score: { number }?, round: number?)
	if not matchBar then
		local ui = ArenaMenus.ui
		local f = Instance.new("Frame")
		f.Name = "PitScore"
		f.AnchorPoint = Vector2.new(0.5, 0)
		f.Position = UDim2.new(0.5, 0, 0, 70)
		f.Size = UDim2.fromOffset(300, 40)
		fitScale(f, 300, 40, 0.5, 0.08)
		f.BackgroundColor3 = T.INK
		f.Parent = gui
		ui.corner(f, 12)
		ui.stroke(f, T.GOLD, 2)
		local l = ui.label(f, "", UDim2.new(1, -16, 1, -8), UDim2.fromOffset(8, 4), T.GOLD)
		l.Name = "Text"
		matchBar = f
	end
	local bar = matchBar :: Frame
	local l = bar:FindFirstChild("Text") :: TextLabel? -- lihfolk-ignore: findfirstchild-chain (a cast; l is checked next)
	if l and score then
		local mine, theirs = score[myTeam] or 0, score[3 - myTeam] or 0
		-- (7 Dec, owner: no words) green = you, red = them
		l.Text = if (T :: any).NO_TEXT ~= false then "\u{1F7E2} " .. mine .. "  -  " .. theirs .. " \u{1F534}" else "ROUND " .. tostring(round or 1) .. "   YOU " .. mine .. " - " .. theirs .. " THEM"
	end
end

-- the tier you are in and the next one up, for the RP bar (STREET .. LEGEND)
local function tierSpan(rp: number): (string, number, string?, number?)
	local list = T.PIT_TIERS
	for i, t in list do
		if rp >= t.min then
			local up = list[i - 1]
			return t.name, t.min, if up then up.name else nil, if up then up.min else nil
		end
	end
	return "STREET", 0, nil, nil
end

-- THE RESULT CARD (2 Dec, THE PIT GRIND): VICTORY/DEFEAT, the RP change filling the bar to the next tier, the cash
-- (streak and daily bonus named), and PLAY AGAIN (the same mode again at once) / CLOSE. Mouse free, a pad starts on
-- PLAY AGAIN. It stays 14 s, also back on the street.
resultCard = function(a: { [string]: any })
	clearResult()
	local ui = ArenaMenus.ui
	local won, draw = a.won == true, a.draw == true
	local d = tonumber(a.delta) or 0
	local rp = tonumber(a.rp) or 0
	local prev = tonumber(a.prevRp) or (rp - d)
	local f = Instance.new("Frame")
	f.Name = "PitResult"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.48)
	f.Size = UDim2.fromOffset(440, 300)
	fitScale(f, 440, 300, 0.9, 0.75)
	f.BackgroundColor3 = T.INK
	f.ZIndex = 60
	f.Parent = ArenaMenus.top(gui)
	ui.corner(f, 18)
	local edge = if won then T.GOLD elseif draw then T.BONE else T.RED
	ui.stroke(f, edge, 3)
	resultFrame = f
	local function lbl(text: string, h: number, y: number, color: Color3, font: Enum.Font?): TextLabel
		local l = ui.label(f, text, UDim2.new(1, -24, 0, h), UDim2.fromOffset(12, y), color, font)
		l.ZIndex = 61
		return l
	end
	local head = lbl(if won then "VICTORY!" elseif draw then "DRAW" else "DEFEAT", 52, 10, edge)
	local sc = Instance.new("UIScale")
	sc.Scale = 1.6
	sc.Parent = head
	TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	local vs = if a.vsBot then " vs CHALLENGER" else ""
	lbl((if d >= 0 then "+" else "") .. d .. " RP" .. vs, 26, 64, if d >= 0 then Color3.fromRGB(110, 255, 120) else T.RED)
	-- the bar: from your tier's start to the next tier, filling (or emptying) from the old RP to the new
	local tier, lo, nextName, hi = tierSpan(rp)
	local track = Instance.new("Frame")
	track.Position = UDim2.fromOffset(24, 100)
	track.Size = UDim2.new(1, -48, 0, 18)
	track.BackgroundColor3 = Color3.fromRGB(40, 44, 56)
	track.ZIndex = 61
	track.Parent = f
	ui.corner(track, 9)
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = tierColor(tier)
	fill.ZIndex = 62
	fill.Parent = track
	ui.corner(fill, 9)
	local span = if hi then math.max(1, hi - lo) else 1
	local function frac(v: number): number
		return if hi then math.clamp((v - lo) / span, 0, 1) else 1
	end
	fill.Size = UDim2.fromScale(frac(prev), 1)
	TweenService:Create(fill, TweenInfo.new(0.9, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(frac(rp), 1) }):Play()
	lbl(tier .. " \u{00B7} " .. rp .. " RP" .. (if nextName and hi then ("   " .. (hi - rp) .. " TO " .. nextName) else "   TOP TIER"), 20, 122, tierColor(tier), Enum.Font.GothamBold)
	-- the cash and the streak
	local lines = {}
	local cash = tonumber(a.cash) or 0
	if cash > 0 then
		table.insert(lines, "+$" .. cash .. (if a.daily then (" \u{00B7} DAILY x" .. T.PIT_DAILY_MULT .. " (" .. tostring(a.daily) .. "/" .. T.PIT_DAILY_WINS .. ")") else ""))
	end
	local streak = tonumber(a.streak) or 0
	if won and streak >= 2 then
		table.insert(lines, "\u{1F525} WIN STREAK x" .. streak .. (if streak >= (tonumber(a.best) or 0) and streak >= 3 then " \u{00B7} NEW BEST!" else ""))
	elseif not won and not draw then
		table.insert(lines, "STREAK LOST \u{00B7} BEST x" .. tostring(a.best or 0))
	end
	lbl(table.concat(lines, "\n"), 48, 150, T.GOLD, Enum.Font.GothamBold)
	local again = ui.btn(f, "PLAY AGAIN", UDim2.new(0.6, -18, 0, 56), UDim2.new(0, 12, 1, -70), T.RED, function()
		clearResult()
		ArenaPit.ask("PitQueue", tostring(lastMode))
		ArenaFx.sound("click", nil, 0.6)
	end)
	again.ZIndex = 61
	again.Selectable = true
	local close = ui.btn(f, "CLOSE", UDim2.new(0.4, -18, 0, 56), UDim2.new(0.6, 6, 1, -70), Color3.fromRGB(70, 74, 86), function()
		clearResult()
	end)
	close.ZIndex = 61
	close.Selectable = true
	freeMouse(f)
	overlayChanged()
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = again
	end
	task.delay(14, function()
		if resultFrame == f then
			clearResult()
		end
	end)
end

function ArenaPit.handle(kind: string, a: any)
	if kind == "PitInfo" then
		pitInfo = a
		ArenaPit.onInfo()
		if ArenaMenus.isOpen("THE PIT") then
			pitWindow()
		end
	elseif kind == "Board" then
		koBoard = if type(a.top) == "table" then a.top else {}
		if ArenaMenus.isOpen("THE PIT") then
			pitWindow()
		end
	elseif kind == "PitVote" then
		vote(a)
	elseif kind == "PitVotes" then
		local f = voteFrame
		if f and type(a.votes) == "table" then
			for i, n in a.votes do
				local b = f:FindFirstChild("Arena" .. i) :: TextButton? -- lihfolk-ignore: findfirstchild-chain (a cast; b is checked next)
				if b then
					b.Text = tostring(T.PIT_ARENAS[i]) .. " (" .. tostring(n) .. ")"
				end
			end
		end
	elseif kind == "PitRound" then
		clearVote()
		scoreBar(a.score, a.round)
		ArenaFx.banner("ROUND " .. tostring(a.round) .. " \u{00B7} " .. tostring(a.arena), T.GOLD, 2)
	elseif kind == "PitFight" then
		ArenaFx.banner("FIGHT!", T.RED, 0.9)
		ArenaFx.sound("bell", nil, 0.8)
	elseif kind == "PitRoundEnd" then
		scoreBar(a.score, a.round)
		local w = tonumber(a.winner) or 0
		ArenaFx.banner(if w == 0 then "DRAW ROUND" elseif w == myTeam then "ROUND WON!" else "ROUND LOST", if w == myTeam then T.GOLD else T.BONE, 1.6)
	elseif kind == "PitResult" then
		resultCard(a)
		if a.won then
			task.delay(0.2, ArenaFx.sound, "cash", nil, 0.6)
		end
	elseif kind == "PitEnd" then
		clearVote() -- (the result card stays: PLAY AGAIN from the street too)
		if matchBar then
			matchBar:Destroy()
			matchBar = nil
		end
	end
end

function ArenaPit.start(hud: ScreenGui)
	gui = hud
	ArenaMenus.windows["THE PIT"] = openWindow
	local _ = player
end

return ArenaPit
