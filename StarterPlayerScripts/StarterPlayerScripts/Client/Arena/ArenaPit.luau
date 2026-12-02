--!strict
-- THE PIT on this screen (master spec phase 10; the server decides all: Server ArenaPit).
--   THE PIT window (the menu button): your RP, tier, peak tier, ranked W/L and the season's, the five tiers and their
--   RP, the queue buttons 1v1 / 2v2 / 3v3 (with how many wait), LEAVE QUEUE, KING OF THE PIT (the season's top 10) and
--   TOP FIGHTERS (all-time KOs, ArenaBoard).
--   A match: the arena vote (THE CELLAR / THE CAGE / THE ROOF, live counts, a timer), ROUND n with the score, FIGHT!,
--   the round's winner, and the result card (WIN/LOSS, RP +/-, the new tier). LEAVE MATCH forfeits (a loss).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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
	me.LayoutOrder = 1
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
		local text = if queued then ("SEARCHING " .. count) else (mode .. "v" .. mode .. "  " .. count)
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
			local row = ui.label(b, i .. ". " .. tostring(r.name) .. " \u{00B7} " .. tostring(r[spec[3] :: string]) .. (spec[4] :: string), UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 38 + (i - 1) * 21), if i == 1 then T.GOLD else Color3.new(1, 1, 1), Enum.Font.GothamBold)
			row.TextXAlignment = Enum.TextXAlignment.Left
		end
	end
	local note = ui.label(body, "Ranked RP is separate from your level. Best of 3 rounds. Leaving a match counts as a loss.", UDim2.new(1, -10, 0, 20), UDim2.new(), Color3.fromRGB(150, 155, 165), Enum.Font.Gotham)
	note.LayoutOrder = 5
end

local function openWindow()
	ArenaPit.ask("PitQueue", "info")
	ArenaPit.ask("Board", nil)
	pitWindow()
end

------------------------------------------------------------------------------------------------
-- a match

local function clearVote()
	if voteFrame then
		voteFrame:Destroy()
		voteFrame = nil
	end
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
	local ui = ArenaMenus.ui
	local f = Instance.new("Frame")
	f.Name = "PitVote"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.45)
	f.Size = UDim2.fromOffset(620, 300)
	fitScale(f, 620, 300, 0.94, 0.8)
	f.BackgroundColor3 = T.INK
	f.ZIndex = 60
	f.Parent = gui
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
			table.insert(names, tostring(r.name) .. " (" .. tostring(r.tier) .. ")")
		end
		local l = ui.label(f, (if side == myTeam then "YOU: " else "VS: ") .. table.concat(names, ", "), UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 50 + (side - 1) * 24), if side == myTeam then T.CYAN else T.RED, Enum.Font.GothamBold)
		l.ZIndex = 61
	end
	local arenas = if type(a.arenas) == "table" then a.arenas else T.PIT_ARENAS
	for i, name in arenas do
		local b = ui.btn(f, tostring(name), UDim2.new(1 / 3, -16, 0, 110), UDim2.new((i - 1) / 3, 8, 0, 110), Color3.fromRGB(50, 54, 66), function()
			ArenaPit.ask("PitVote", tostring(i))
		end)
		b.Name = "Arena" .. i
		b.ZIndex = 61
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
	ArenaFx.sound("crowd", nil, 0.5)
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
		l.Text = "ROUND " .. tostring(round or 1) .. "   YOU " .. mine .. " - " .. theirs .. " THEM"
	end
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
		local d = tonumber(a.delta) or 0
		ArenaFx.banner((if a.won then "VICTORY! " else "DEFEAT ") .. (if d >= 0 then "+" else "") .. d .. " RP", if a.won then T.GOLD else T.RED, 2.4)
		if a.won then
			ArenaFx.sound("crowd", nil, 0.7)
		end
	elseif kind == "PitEnd" then
		clearVote()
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
