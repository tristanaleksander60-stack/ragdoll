--!strict
-- RAGDOLL FIGHTS' fighting (ARENA_SPEC 3, 4, 5.3-5.5, 10, 19). The server decides every hit, damage and state; a
-- client only sends intents (ArenaMain checks and rate-limits them). One Fighter per body: players' characters and
-- the bots (ArenaBots), both registered here. State that every screen needs lives in attributes on the body (HP,
-- Squared, Blocking, Out, Level) and in its overhead tag; moments go out as events (Swing, Hit, KO, Finish, Slam).
--
-- v1 (ARENA_PLAN v3 point 3): no rewind. The hit cone gets 0.75 studs of slack plus up to 1.5 for a moving target
-- (its speed x the attacker's ping x 0.5). An OUT body is owned by the server (players too, until they get up), so
-- the launch, the slam and the finish are the same on every screen.

local BadgeService = game:GetService("BadgeService")
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local T = require(Shared:WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local SledBones = require(Shared:WaitForChild("Sled"):WaitForChild("SledBones"))
local ArenaData = require(script.Parent:WaitForChild("ArenaData"))
local ArenaVisits = require(script.Parent:WaitForChild("ArenaVisits"))

local ArenaCombat = {}

export type Fighter = {
	id: string,
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	player: Player?,
	bot: { [string]: any }?,
	name: string,
	level: number,
	hp: number,
	stamina: number,
	squared: boolean,
	blocking: boolean,
	blockAt: number,
	blockUntil: number,
	iframesUntil: number,
	stunUntil: number,
	busyUntil: number,
	lastDodge: number,
	combo: number,
	lastPunchEnd: number,
	windUntil: number, -- (COUNTER!) the end of the startup of the move being thrown
	perfectUntil: number, -- (PERFECT DUCK) the next clean hit before this does PERFECT_MULT
	token: number,
	state: string, -- "Ready" | "Out" | "Grabbed" | "Down"
	outUntil: number,
	lastActive: number,
	lastDamageAt: number,
	lastStaminaUse: number,
	run: number, -- (T.RUN_STAMINA) the run bar
	lastRunAt: number,
	running: boolean, -- the player holds RUN (the "Run" intent); it drains stamina while the body moves
	lastHitBy: any?,
	lastHitAt: number,
	hitTimes: { number },
	streak: number,
	rookieUntil: number,
	shieldUntil: number,
	cds: { [string]: number }, -- per-move cooldowns (MOVES.cd)
	mods: { [string]: any }, -- the fighting style and perks in use (ArenaShop.applyMods): punch kick heavy stam guard crit knock survive regenAfter special
	recording: boolean, -- BONE CAM: cannot hit or be hit
	pit: any?, -- THE PIT: the match this fighter is in
	survived: boolean, -- Last Stand used this life
	coachOf: any?, -- a coach: the student fighter it teaches
	student: boolean,
	limp: boolean,
	sockets: { BallSocketConstraint },
	motors: { Motor6D },
	collide: { [BasePart]: boolean },
	tag: BillboardGui?,
	moving: boolean,
	lastMove: string?,
	recent: { { k: string, t: number } }, -- (LESS SPAM) this fighter's recent landed strikes
	downs: number, -- (KNOCKDOWNS) times down this life
	outAt: number, -- (GET UP) when this down began
	stomps: number, -- (STOMP x3) stomps taken this down
	slamDown: boolean?, -- (SLAM STOMP) lying from a slam (state "Down", not finished): stompable
	slamUpAt: number?, -- when that slam lie ends
	slamStomps: number?, -- stomps taken during this slam lie
	oneLife: any?, -- (ONE LIFE item) the T.ONE_LIFE entry this body has, street only
	mashable: boolean, -- (GET UP) the GET UP button works for this down
	lastMash: number,
}

ArenaCombat.fighters = {} :: { [string]: Fighter }
ArenaCombat.byModel = {} :: { [Model]: Fighter }
ArenaCombat.points = nil :: any
local lastSpawn: { [Player]: CFrame } = {} -- (spread spawns) never the same spot twice in a row
ArenaCombat.send = function(_p: Player, _k: string, _a: any) end
ArenaCombat.broadcast = function(_k: string, _a: any) end
-- hooks for the lesson and the bots
ArenaCombat.filter = nil :: ((att: Fighter, vic: Fighter, move: string, dmg: number) -> number)?
ArenaCombat.onLanded = nil :: ((att: Fighter, vic: Fighter, move: string, blocked: boolean, parried: boolean) -> ())?
ArenaCombat.onAvoided = nil :: ((att: Fighter, vic: Fighter, move: string, how: string) -> ())?
ArenaCombat.onKO = nil :: ((att: Fighter?, vic: Fighter, move: string) -> ())?
ArenaCombat.koMult = nil :: ((att: Fighter, vic: Fighter) -> number)? -- (3 Dec: THE BOXING RING pays 2x, ArenaRing)
ArenaCombat.onFinish = nil :: ((att: Fighter, vic: Fighter) -> ())?
ArenaCombat.onGoal = nil :: ((player: Player, kind: string, n: number) -> ())? -- (2 Dec: the visit's goals, ArenaGoals)
ArenaCombat.onSquared = nil :: ((f: Fighter) -> ())?
ArenaCombat.onAttack = nil :: ((f: Fighter, move: string) -> ())?
ArenaCombat.botGone = nil :: ((f: Fighter) -> ())?
ArenaCombat.placeSpawn = nil :: ((player: Player, character: Model) -> boolean)?
ArenaCombat.cashMult = nil :: ((player: Player) -> number)?
-- (7 Dec, economy) set by ArenaShop: give a glove for free (first KO); by ArenaVisits: cash earned outside reward()
ArenaCombat.giveGlove = nil :: ((player: Player, id: string) -> ())?
ArenaCombat.onCash = nil :: ((player: Player, n: number) -> ())?
ArenaCombat.onLevel = nil :: ((player: Player) -> ())? -- (8 Dec) after a level up (ArenaShop.ladder: the next hand wrap)
ArenaCombat.fxOf = nil :: ((player: Player) -> string?)?
ArenaCombat.onSpawn = nil :: ((player: Player, character: Model) -> ())?
-- Other systems that forbid a hit (PARTY friends, THE PIT, BONE CAM): "" = allowed, else the reason.
ArenaCombat.extraBlock = nil :: ((att: Fighter, vic: Fighter) -> string)?
ArenaCombat.onWall = nil :: ((att: Fighter, vic: Fighter, pos: Vector3) -> ())?
ArenaCombat.isRival = nil :: ((a: Fighter, b: Fighter) -> boolean)? -- an accepted SQUARE UP pair (ArenaSocial)

local fighters = ArenaCombat.fighters
local byModel = ArenaCombat.byModel
local rng = Random.new()
local beltHolder: Fighter? = nil
local awarded: { [Player]: { [string]: boolean } } = {}
local funnel: { [Player]: { [string]: number } } = {}
local funnelSession: { [Player]: string } = {}
local blockEntered: { [Player]: boolean } = {}

local function now(): number
	return os.clock()
end

------------------------------------------------------------------------------------------------
-- profile, rewards, badges, analytics

-- (2 Dec, owner: honest funnels while the ads run) two funnels in Creator Hub Analytics, each step logged only when
-- it really happens, and only right after the step before it in the same funnel (never filled in for the player):
--   RagdollFightsStart (new players only, one run per account): Joined -> LessonStart -> LessonDone -> FirstKO ->
--     FirstFinish. "Joined" is logged only when the saved record says the lesson is not done yet, so returning
--     players never enter it.
--   RagdollFightsTime (every visit, its own run per visit): Min1 -> Min3 -> Min5 -> Min10.
-- (replaces the one "RagdollFights" funnel, which back-filled every earlier step: Min3 also counted FirstKO)
ArenaCombat.FUNNELS = {
	RagdollFightsStart = { "Joined", "LessonStart", "LessonDone", "FirstKO", "FirstFinish" },
	RagdollFightsTime = { "Min1", "Min3", "Min5", "Min10" },
}

function ArenaCombat.step(player: Player, name: string)
	for fname, steps in ArenaCombat.FUNNELS do
		local i = table.find(steps, name)
		if i then
			local done = funnel[player]
			if not done then
				done = {}
				funnel[player] = done
			end
			if (done[fname] or 0) ~= i - 1 then
				return -- (not the next step of this run: never skip ahead, never log twice)
			end
			done[fname] = i
			if not RunService:IsStudio() then
				local session = if fname == "RagdollFightsTime" then funnelSession[player] or tostring(player.UserId) else tostring(player.UserId)
				pcall(function()
					AnalyticsService:LogFunnelStepEvent(player, fname, session, i, name)
				end)
			end
			return
		end
	end
end

function ArenaCombat.event(player: Player, name: string, value: number, label: string?)
	if RunService:IsStudio() then
		return
	end
	pcall(function()
		if label then
			AnalyticsService:LogCustomEvent(player, name, value, { [Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = label })
		else
			AnalyticsService:LogCustomEvent(player, name, value)
		end
	end)
end

function ArenaCombat.badge(player: Player, key: string)
	local id = (T.BADGES :: any)[key] :: number?
	local mine = awarded[player]
	if not mine then
		mine = {}
		awarded[player] = mine
	end
	if not id or id == 0 or mine[key] then
		return
	end
	mine[key] = true
	task.spawn(function()
		pcall(function()
			if not BadgeService:UserHasBadgeAsync(player.UserId, id) then
				BadgeService:AwardBadgeAsync(player.UserId, id)
			end
		end)
	end)
end

function ArenaCombat.profile(player: Player)
	local r = ArenaData.get(player)
	if not r then
		return
	end
	local level = T.level(r.xp)
	local f = ArenaCombat.ofPlayer(player)
	if f and (f.level ~= level or (f :: any).og ~= r.og) then
		f.level = level;
		(f :: any).og = r.og
		f.model:SetAttribute("Level", level)
		ArenaCombat.refreshTag(f)
	end
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		local lv = ls:FindFirstChild("Level") :: IntValue?
		local cash = ls:FindFirstChild("Cash") :: IntValue?
		if lv then
			lv.Value = level
		end
		if cash then
			cash.Value = r.cash
		end
	end
	local thisLevelXp = 25 * (level - 1) ^ 2
	local nextXp = 25 * level ^ 2
	ArenaCombat.send(player, "Profile", {
		cash = r.cash, xp = r.xp, level = level, rank = T.rank(level), kos = r.kos, finishers = r.finishers,
		bestStreak = r.bestStreak, belts = r.belts, lesson = r.lesson, firstKo = r.firstKo,
		progress = (r.xp - thisLevelXp) / math.max(1, nextXp - thisLevelXp),
		gloves = r.gloves, glove = r.glove, kofx = r.kofx, fx = r.fx, group = r.group, advent = r.advent,
		styles = r.styles, style = r.style, perks = r.perks, perkOn = r.perkOn, views = r.views, playtime = r.playtime,
		rp = r.rp, peakRp = r.peakRp, tier = T.tier(r.rp), rWins = r.rWins, rLosses = r.rLosses, settings = r.settings,
	})
end

-- Cash and XP; `why` pops on the player's screen ("+$25").
function ArenaCombat.reward(player: Player, cash: number, xp: number, why: string?)
	local before = 0
	if cash > 0 and ArenaCombat.cashMult then
		cash = math.floor(cash * (ArenaCombat.cashMult :: any)(player))
	end
	ArenaData.edit(player, function(r)
		before = T.level(r.xp)
		r.cash = math.max(0, r.cash + math.floor(cash))
		r.xp += math.floor(xp)
	end)
	if cash > 0 and ArenaCombat.onCash then
		(ArenaCombat.onCash :: any)(player, math.floor(cash))
	end
	local r = ArenaData.get(player)
	if cash ~= 0 and why then
		ArenaCombat.send(player, "Cash", { n = math.floor(cash), why = why })
	end
	if r and T.level(r.xp) > before then
		local lv = T.level(r.xp)
		local per = (T :: any).LEVEL_CASH :: number?
		if per then
			-- (7 Dec, economy #2) every level pays, a rank level (a new name) RANK_CASH_MULT x, with a gold flash
			local isRank = false
			for _, rk in T.RANKS do
				if rk.min == lv then
					isRank = true
				end
			end
			local pay = per * lv * (if isRank then ((T :: any).RANK_CASH_MULT or 1) else 1)
			ArenaData.edit(player, function(rec)
				rec.cash += pay
			end)
			if ArenaCombat.onCash then
				(ArenaCombat.onCash :: any)(player, pay)
			end
			ArenaCombat.send(player, "Cash", { n = pay, why = "LEVEL " .. lv })
			ArenaCombat.send(player, "LevelUp", { lv = lv, rank = T.rank(lv), big = isRank })
		else
			ArenaCombat.send(player, "Toast", { text = "LEVEL " .. lv .. " \u{00B7} " .. T.rank(lv), color = "FFC83D" })
		end
		if ArenaCombat.onLevel then
			task.spawn(ArenaCombat.onLevel :: any, player)
		end
	end
	ArenaCombat.profile(player)
end

------------------------------------------------------------------------------------------------
-- the overhead tag (server-built, so every screen shows the same)

local function label(parent: Instance, name: string, size: UDim2, pos: UDim2, color: Color3, text: string): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.Size = size
	l.Position = pos
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = color
	l.TextStrokeTransparency = 0.2
	l.TextStrokeColor3 = Color3.new(0, 0, 0)
	l.Text = text
	l.Parent = parent
	return l
end

local function makeTag(f: Fighter)
	local head = f.model:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local old = head:FindFirstChild("ArenaTag")
	if old then
		old:Destroy()
	end
	-- (2 Dec, owner: "exactly like SQUARE UP's tags") one plate on every head, the same size on screen at any
	-- distance: (streak fire + bounty above) | [LEVEL] NAME (centred) | a red crew / status pill | a 5-block HP bar
	local INKC = Color3.fromRGB(16, 16, 20)
	local g = Instance.new("BillboardGui")
	g.Name = "ArenaTag"
	g.Size = UDim2.fromOffset(260, 112)
	-- (2 Dec, owner: "over the player, never in the middle of the body") the plate's bottom edge sits just above
	-- the head (SizeOffset lifts it by half its own height), so it never covers the body in a fight
	g.SizeOffset = Vector2.new(0, 0.5)
	g.StudsOffset = Vector3.new(0, 1.4, 0)
	g.MaxDistance = 120
	g.LightInfluence = 0
	g.ResetOnSpawn = false
	if f.player then
		g.PlayerToHideFrom = f.player
	end
	local function stroke(p: Instance, th: number)
		local s = Instance.new("UIStroke")
		s.Color = INKC
		s.Thickness = th
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = p
	end
	local function round(p: Instance, r: number)
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(r, 0)
		c.Parent = p
	end
	-- the streak: a fire with the number on it, the bounty under it (only from FIRE_AT)
	local streak = Instance.new("Frame")
	streak.Name = "Streak"
	streak.Size = UDim2.fromOffset(120, 46)
	streak.Position = UDim2.new(0.5, -60, 0, 0)
	streak.BackgroundTransparency = 1
	streak.Visible = false
	streak.Parent = g
	local fire = label(streak, "Fire", UDim2.fromOffset(40, 40), UDim2.new(0, 4, 0, -6), Color3.new(1, 1, 1), "\u{1F525}")
	fire.TextStrokeTransparency = 1
	local num = label(streak, "Num", UDim2.fromOffset(30, 24), UDim2.new(0, 9, 0, 10), Color3.new(1, 1, 1), "")
	num.TextStrokeTransparency = 0
	local bounty = label(streak, "Bounty", UDim2.fromOffset(76, 22), UDim2.new(0, 44, 0, 14), Color3.fromRGB(255, 214, 64), "")
	bounty.TextXAlignment = Enum.TextXAlignment.Left
	-- the name row, centred: [LV] NAME
	local row = Instance.new("Frame")
	row.Name = "Row"
	row.Size = UDim2.new(1, 0, 0, 30)
	row.Position = UDim2.fromOffset(0, 46)
	row.BackgroundTransparency = 1
	row.Parent = g
	local rl = Instance.new("UIListLayout")
	rl.FillDirection = Enum.FillDirection.Horizontal
	rl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rl.VerticalAlignment = Enum.VerticalAlignment.Center
	rl.SortOrder = Enum.SortOrder.LayoutOrder
	rl.Padding = UDim.new(0, 6)
	rl.Parent = row
	local lv = Instance.new("Frame")
	lv.Name = "Lv"
	lv.LayoutOrder = 1
	lv.Size = UDim2.fromOffset(30, 24)
	lv.AutomaticSize = Enum.AutomaticSize.X
	lv.BackgroundColor3 = Color3.fromRGB(232, 186, 58)
	lv.Parent = row
	round(lv, 0.28)
	stroke(lv, 2.5)
	local lvGrad = Instance.new("UIGradient") -- (a lighter top, like a minted badge)
	lvGrad.Rotation = 90
	lvGrad.Color = ColorSequence.new(Color3.fromRGB(255, 226, 120), Color3.fromRGB(214, 160, 40))
	lvGrad.Parent = lv
	local lvPad = Instance.new("UIPadding")
	lvPad.PaddingLeft = UDim.new(0, 5)
	lvPad.PaddingRight = UDim.new(0, 5)
	lvPad.Parent = lv
	local lvText = label(lv, "Text", UDim2.new(0, 20, 1, -4), UDim2.fromOffset(0, 2), Color3.fromRGB(40, 30, 6), tostring(f.level))
	lvText.AutomaticSize = Enum.AutomaticSize.X
	lvText.TextScaled = false
	lvText.TextSize = 19
	lvText.TextStrokeTransparency = 1
	local name = label(row, "Name", UDim2.fromOffset(0, 30), UDim2.new(), Color3.new(1, 1, 1), string.upper(f.name))
	name.LayoutOrder = 2
	name.AutomaticSize = Enum.AutomaticSize.X
	name.TextScaled = false
	name.TextSize = 26
	name.TextStrokeTransparency = 1
	local ns = Instance.new("UIStroke")
	ns.Color = INKC
	ns.Thickness = 2.5
	ns.Parent = name
	-- the crew / status pill (red, like a crew name)
	local pill = Instance.new("TextLabel")
	pill.Name = "Status"
	pill.AnchorPoint = Vector2.new(0.5, 0)
	pill.Position = UDim2.new(0.5, 0, 0, 76)
	pill.Size = UDim2.fromOffset(0, 16)
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.BackgroundColor3 = Color3.fromRGB(214, 44, 56)
	pill.TextColor3 = Color3.new(1, 1, 1)
	pill.Font = Enum.Font.FredokaOne
	pill.TextSize = 13
	pill.Text = ""
	pill.Visible = false
	pill.Parent = g
	round(pill, 0.5)
	stroke(pill, 2)
	local pp = Instance.new("UIPadding")
	pp.PaddingLeft = UDim.new(0, 8)
	pp.PaddingRight = UDim.new(0, 8)
	pp.Parent = pill
	-- OG (7 Dec, owner: "a tag under your name"): a small gold plate, claimed at the stand by the podium (ArenaBoard)
	local og = Instance.new("TextLabel")
	og.Name = "OG"
	og.AnchorPoint = Vector2.new(0.5, 0)
	og.Position = UDim2.new(0.5, 0, 0, 76)
	og.Size = UDim2.fromOffset(38, 16)
	og.BackgroundColor3 = Color3.new(1, 1, 1)
	og.TextColor3 = Color3.fromRGB(52, 34, 0)
	og.Font = Enum.Font.FredokaOne
	og.TextSize = 14
	og.Text = "OG"
	og.Visible = false
	og.Parent = g
	round(og, 0.4)
	stroke(og, 2)
	local shine = Instance.new("UIGradient")
	shine.Rotation = 90
	shine.Color = ColorSequence.new(Color3.fromRGB(255, 232, 130), Color3.fromRGB(232, 160, 28))
	shine.Parent = og
	-- the HP bar: a dark rounded plate, five green blocks with a light top edge
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Size = UDim2.fromOffset(124, 15)
	bar.Position = UDim2.new(0.5, 0, 0, 78)
	bar.BackgroundColor3 = Color3.fromRGB(34, 36, 42)
	bar.Parent = g
	round(bar, 0.45)
	stroke(bar, 2.5)
	local bp = Instance.new("UIPadding")
	bp.PaddingLeft = UDim.new(0, 3)
	bp.PaddingRight = UDim.new(0, 3)
	bp.PaddingTop = UDim.new(0, 3)
	bp.PaddingBottom = UDim.new(0, 3)
	bp.Parent = bar
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.Padding = UDim.new(0, 2)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = bar
	for i = 1, 5 do
		local s = Instance.new("Frame")
		s.Name = "S" .. i
		s.Size = UDim2.new(0.2, -2, 1, 0)
		s.BackgroundColor3 = Color3.fromRGB(88, 214, 76)
		s.BorderSizePixel = 0
		s.LayoutOrder = i
		s.Parent = bar
		round(s, 0.3)
		local hi = Instance.new("UIGradient")
		hi.Rotation = 90
		hi.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190))
		hi.Parent = s
	end
	g.Parent = head
	f.tag = g
end

function ArenaCombat.refreshTag(f: Fighter)
	local g = f.tag
	if not g or not g.Parent then
		makeTag(f)
		g = f.tag
	end
	if not g then
		return
	end
	local lv = g:FindFirstChild("Lv", true)
	local lvText = lv and lv:FindFirstChild("Text") :: TextLabel?
	if lvText then
		lvText.Text = tostring(f.level)
	end
	local nameLabel = g:FindFirstChild("Name", true) :: TextLabel?
	if nameLabel then
		-- (2 Dec, owner) just the name, in capitals, like a player's plate in SQUARE UP
		nameLabel.Text = string.upper(f.name)
	end
	local bar = g:FindFirstChild("Bar") :: Frame?
	if bar then
		bar.Visible = f.state ~= "Out"
		local segs = math.ceil(f.hp / T.HP * 5)
		local low = segs <= 1
		for i = 1, 5 do
			local s = bar:FindFirstChild("S" .. i) :: Frame?
			if s then
				s.BackgroundColor3 = if i > segs then Color3.fromRGB(52, 54, 62) elseif low then Color3.fromRGB(232, 64, 64) else Color3.fromRGB(88, 214, 76)
			end
		end
	end
	-- the streak fire and the bounty on it
	local streak = g:FindFirstChild("Streak", true) :: Frame?
	if streak then
		local onFire = f.streak >= T.FIRE_AT
		streak.Visible = onFire
		-- (3 Dec) the belt crown sits over the name, or over the fire while it shows
		local head = f.model:FindFirstChild("Head")
		local marker = head and head:FindFirstChild("BeltMarker")
		local crown = marker and marker:FindFirstChild("Crown", true) :: TextLabel?
		if crown then
			crown.Position = UDim2.new(0.5, -23, 0, if onFire then 0 else 46)
		end
		local num = streak:FindFirstChild("Num") :: TextLabel?
		if num then
			num.Text = tostring(f.streak)
		end
		local bounty = streak:FindFirstChild("Bounty") :: TextLabel?
		if bounty then
			bounty.Text = if f.streak >= T.BOUNTY_AT then "\u{1F4B5}$" .. T.BOUNTY_PER * f.streak else ""
		end
	end
	-- the red pill under the name: OUT / the belt / ROOKIE (the crew name's place)
	local status = g:FindFirstChild("Status") :: TextLabel?
	if status then
		local word = if f.state == "Out" then "OUT" elseif beltHolder == f then "\u{1F451} CHAMP" elseif f.player and f.rookieUntil > now() then "ROOKIE" else ""
		status.Text = word
		status.Visible = word ~= ""
		status.BackgroundColor3 = if word == "ROOKIE" then Color3.fromRGB(46, 150, 210) elseif word == "\u{1F451} CHAMP" then Color3.fromRGB(214, 160, 40) else Color3.fromRGB(214, 44, 56)
		-- OG right under the name, the status pill beside it
		local og = g:FindFirstChild("OG") :: TextLabel?
		local rec = if f.player then ArenaData.get(f.player :: Player) else nil
		local isOg = rec ~= nil and (rec :: any).og == true
		if og then
			og.Visible = isOg
			og.AnchorPoint = Vector2.new(if status.Visible then 1 else 0.5, 0)
			og.Position = UDim2.new(0.5, if status.Visible then -3 else 0, 0, 76)
			status.AnchorPoint = Vector2.new(if isOg then 0 else 0.5, 0)
			status.Position = UDim2.new(0.5, if isOg then 3 else 0, 0, 76)
		end
		-- (the bar steps down under the pill when it shows)
		if bar then
			bar.Position = UDim2.new(0.5, 0, 0, if status.Visible or isOg then 96 else 78)
		end
	end
end

local function setAttr(f: Fighter)
	local m = f.model
	m:SetAttribute("HP", math.floor(f.hp + 0.5))
	m:SetAttribute("Squared", f.squared)
	m:SetAttribute("Blocking", f.blocking)
	m:SetAttribute("Out", f.state == "Out" or f.state == "Grabbed" or f.state == "Down")
	-- (3 Dec, PERF: client "Networking" was the biggest CPU cost on every device) every attribute goes to every
	-- client; the stamina refill wrote a new 0.1 step 4x a second on EVERY body. Now only a player's body has it (only
	-- their own HUD reads it), in 0.5 steps
	if f.player then
		m:SetAttribute("Stamina", math.floor(f.stamina * 2 + 0.5) / 2)
		if (T :: any).RUN_STAMINA then
			m:SetAttribute("Run", math.floor(((f :: any).run or 0) * 2 + 0.5) / 2)
		end
	end
end

------------------------------------------------------------------------------------------------
-- ragdoll (server-owned while limp)

-- LONG ARMS (2 Dec, owner: "make the arms longer so you really see an arm land on someone's face"): every fighter's
-- upper and lower arms are stretched along their length by T.ARM_LENGTH (the hands stay their size). The joints and
-- attachments in those parts move with them (Motor6D C0/C1, the rig attachments an AnimationConstraint rig uses), so
-- the shoulder stays put and the hand ends further out. Done once per body, before the ragdoll sockets are made.
local LONG_ARM = { LeftUpperArm = true, LeftLowerArm = true, RightUpperArm = true, RightLowerArm = true }
local function longArms(model: Model)
	local k = T.ARM_LENGTH
	if k == 1 or model:GetAttribute("LongArms") ~= nil then
		return
	end
	model:SetAttribute("LongArms", k)
	local function stretch(cf: CFrame): CFrame
		local p = cf.Position
		return CFrame.new(p.X, p.Y * k, p.Z) * cf.Rotation
	end
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			if d.Part0 and LONG_ARM[d.Part0.Name] and d.Part0.Parent == model then
				d.C0 = stretch(d.C0)
			end
			if d.Part1 and LONG_ARM[d.Part1.Name] and d.Part1.Parent == model then
				d.C1 = stretch(d.C1)
			end
		end
	end
	for name in LONG_ARM do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local sz = part.Size
			part.Size = Vector3.new(sz.X, sz.Y * k, sz.Z)
			for _, a in part:GetChildren() do
				if a:IsA("Attachment") then
					a.CFrame = stretch(a.CFrame)
				end
			end
		end
	end
end

local function prepRig(f: Fighter)
	pcall(longArms, f.model)
	f.motors = {}
	f.sockets = {}
	f.collide = {}
	for _, d in f.model:GetDescendants() do
		if d:IsA("Motor6D") and d.Name ~= "Root" and d.Name ~= "RootJoint" and d.Part0 and d.Part1 then
			local a0 = Instance.new("Attachment")
			a0.Name = "ArenaRag0"
			a0.CFrame = d.C0
			a0.Parent = d.Part0
			local a1 = Instance.new("Attachment")
			a1.Name = "ArenaRag1"
			a1.CFrame = d.C1
			a1.Parent = d.Part1
			local bs = Instance.new("BallSocketConstraint")
			bs.Name = "ArenaRag"
			bs.Attachment0 = a0
			bs.Attachment1 = a1
			bs.LimitsEnabled = true
			bs.UpperAngle = if d.Name == "Neck" then 35 elseif string.find(d.Name, "Knee") or string.find(d.Name, "Elbow") then 70 else 80
			bs.TwistLimitsEnabled = true
			bs.TwistLowerAngle = -35
			bs.TwistUpperAngle = 35
			bs.Enabled = false
			bs.Parent = d.Part1
			table.insert(f.motors, d)
			table.insert(f.sockets, bs)
		end
	end
	-- (Avatar Joint Upgrade rigs: AnimationConstraints drive the limbs and BallSocketConstraints are already in place;
	-- going limp = the AnimationConstraints let go)
	local acs = {}
	for _, d in f.model:GetDescendants() do
		if d:IsA("AnimationConstraint") and d.Name ~= "Root" then
			table.insert(acs, { c = d, k = d.IsKinematic, f = d.MaxForce, q = d.MaxTorque })
		end
	end
	(f :: any).acs = acs
	for _, d in f.model:GetDescendants() do
		if d:IsA("BasePart") then
			f.collide[d] = d.CanCollide
		end
	end
end

-- every fighter's body (never a floor)
local function bodies(): { Instance }
	local out: { Instance } = {}
	for _, f in fighters do
		table.insert(out, f.model)
	end
	return out
end

-- REST (7 Dec, OPTIMISE 3: client CPU was mostly Networking). A loose body is up to 15 bodies of its own (RAG2), each sent
-- to every screen near it while it moves, and the joints never quite let it sleep. Once it has lain still for T.RAG_REST s
-- every part is anchored: nothing more is sent, it looks the same. Anything that moves it again (a hit, a stomp, a push,
-- the get-up, a slam) calls wake first.
local function wake(f: Fighter)
	local x = f :: any
	x.stillSince = nil
	local parts = x.restParts
	if not parts then
		return
	end
	x.restParts = nil
	for _, p in parts do
		if p.Parent then
			p.Anchored = false
		end
	end
	-- (7 Dec, owner: "the physics got much worse"; measured: anchoring and letting go puts a part back on automatic
	-- ownership, the nearest player's machine) the server takes the body back: every part of a player's body, the
	-- root of a bot's (as ArenaCombat.registerBot set it). Before, a woken bot was simulated on a player's machine
	-- while the server pushed it: hits jumped, bodies froze and snapped, and the bot walked on that machine after
	if f.player then
		for _, p in parts do
			if p.Parent and not p.Anchored then
				pcall(function()
					p:SetNetworkOwner(nil)
				end)
			end
		end
	else
		pcall(function()
			f.root:SetNetworkOwner(nil)
		end)
	end
end

local function restCheck(f: Fighter, t: number)
	local x = f :: any
	if x.restParts or ((T :: any).RAG_REST or 0) <= 0 then
		return
	end
	if t < (x.restAt or 0) then
		return
	end
	x.restAt = t + 0.2
	local fast = (T :: any).RAG_REST_SPEED or 0.6
	for p in f.collide do
		if p.Parent and not p.Anchored and (p.AssemblyLinearVelocity.Magnitude > fast or p.AssemblyAngularVelocity.Magnitude > fast * 2) then
			x.stillSince = nil
			return
		end
	end
	if not x.stillSince then
		x.stillSince = t
		return
	end
	if t - x.stillSince < (T :: any).RAG_REST then
		return
	end
	local parts = {}
	for _, d in f.model:GetDescendants() do
		if d:IsA("BasePart") and not d.Anchored then
			table.insert(parts, d)
		end
	end
	for _, p in parts do
		p.Anchored = true
	end
	x.restParts = parts
end

local function limp(f: Fighter, on: boolean)
	if f.limp == on then
		return
	end
	wake(f)
	f.limp = on;
	(f :: any).floorY = nil
	local h = f.humanoid
	if on then
		if f.player then
			pcall(function()
				f.root:SetNetworkOwner(nil)
			end)
		end
		h.PlatformStand = true
		if not f.player then
			pcall(function()
				h:ChangeState(Enum.HumanoidStateType.Physics)
			end)
		end
		for _, m in f.motors do
			m.Enabled = false
		end
		for _, s in f.sockets do
			s.Enabled = true
		end
		-- (7 Dec, RAG2) THE STIFF BODY: the joints were let go but kept their full turning strength (MaxTorque 3000), so a
		-- knocked out body held its last pose like a doll. Without it only the rig's own limits (knees and elbows one
		-- way, hips, neck) and their friction are left: the body goes loose
		for _, a in (f :: any).acs or {} do
			a.c.IsKinematic = false
			a.c.MaxForce = 0
			if T.RAG2 then
				a.c.MaxTorque = T.RAG_TONE
			end
		end
		for p in f.collide do
			if p.Parent and p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" and not p:FindFirstAncestorOfClass("Accessory") then
				p.CanCollide = true
			end
		end
		f.root.CanCollide = false
		if T.RAG2 and f.player then
			-- (every limb is its own body now: the server has them all, not only the root)
			for p in f.collide do
				if p.Parent and not p.Anchored then
					pcall(function()
						p:SetNetworkOwner(nil)
					end)
				end
			end
		end
	else
		for _, s in f.sockets do
			s.Enabled = false
		end
		for _, a in (f :: any).acs or {} do
			a.c.IsKinematic = a.k
			a.c.MaxForce = a.f
			a.c.MaxTorque = a.q
		end
		for _, m in f.motors do
			m.Enabled = true
		end
		for p, c in f.collide do
			if p.Parent then
				p.CanCollide = c
			end
		end
		local pos = f.root.Position
		local look = f.root.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude < 0.1 then
			flat = Vector3.new(0, 0, -1)
		end
		-- (Phase 1: stand on the real floor under the body at the rig's own standing height, not "lying height + 3"
		-- in the air; the clients' GetUp pose starts in a low crouch, so the body is seen rising, not popping up)
		local ground = (ArenaCombat.points and ArenaCombat.points.ground or 0) :: number
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = bodies()
		rp.RespectCanCollide = true
		local hit = workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0), rp)
		local floorY = if hit then hit.Position.Y else ground
		local stand = if h.HipHeight > 0.1 then h.HipHeight + f.root.Size.Y / 2 else 3
		local y = floorY + stand + 0.05
		f.root.AssemblyLinearVelocity = Vector3.zero
		f.root.AssemblyAngularVelocity = Vector3.zero
		f.root.CFrame = CFrame.lookAt(Vector3.new(pos.X, y, pos.Z), Vector3.new(pos.X, y, pos.Z) + flat.Unit)
		h.PlatformStand = false
		if f.player then
			local p = f.player :: Player
			pcall(function()
				f.root:SetNetworkOwner(p)
			end)
			ArenaCombat.send(p, "GetUp", nil)
		else
			pcall(function()
				f.root:SetNetworkOwner(nil) -- (a bot stands up on the server, also after a REST)
			end)
			pcall(function()
				h:ChangeState(Enum.HumanoidStateType.GettingUp)
			end)
		end
	end
end

-- KEEP UP (7 Dec, owner: "when you knock someone out or they fall, they sometimes fall a little through the ground").
-- Two things let a loose body sink: the Humanoid may switch the limbs' collision off again, and a hard slam or stomp drives
-- them in. Before every physics step, for every body that lies loose: the limbs collide, a hand or foot under the floor is
-- pushed up, and a torso or head under it lifts the whole body back onto it. One ray per body ten times a second, one more
-- only for a part that looks sunk. (A body held in a slam is left alone: there the limbs must not collide.)
local CORE = { UpperTorso = true, LowerTorso = true, Head = true } :: { [string]: boolean }
local LIMB = {
	LeftUpperArm = true, LeftLowerArm = true, LeftHand = true, RightUpperArm = true, RightLowerArm = true, RightHand = true,
	LeftUpperLeg = true, LeftLowerLeg = true, LeftFoot = true, RightUpperLeg = true, RightLowerLeg = true, RightFoot = true,
} :: { [string]: boolean }
local upRay = RaycastParams.new()
upRay.FilterType = Enum.RaycastFilterType.Exclude
upRay.RespectCanCollide = true
local function keepUp(f: Fighter)
	local x = f :: any
	local chest = f.model:FindFirstChild("UpperTorso")
	if not chest or not chest:IsA("BasePart") then
		return
	end
	local t = now()
	if t >= (x.floorAt or 0) or not x.floorY then
		x.floorAt = t + 0.1
		local c = chest.Position
		-- (8 Dec, T.RAG_SUNK_FIX) start well above the chest: a chest already 1.5+ under the floor made the ray start
		-- inside the ground and find the floor under it, so the sunk body was never seen
		local from = math.max(c.Y, x.floorY or c.Y) + (if (T :: any).RAG_SUNK_FIX then 4 else 1.5)
		local hit = workspace:Raycast(Vector3.new(c.X, from, c.Z), Vector3.new(0, -60, 0), upRay)
		x.floorY = hit and hit.Position.Y
	end
	local floorY = x.floorY
	if not floorY then
		return
	end
	local raise = 0
	-- (8 Dec, owner: "you lie half under the ground when KO'd", T.RAG_SUNK_FIX) a body at REST is anchored, and the
	-- anchored parts were skipped: a body that came to rest sunk stayed sunk. Now a resting body is checked too, and
	-- any part of it under the floor lifts the whole body (an anchored limb cannot be pushed up on its own)
	local fix = (T :: any).RAG_SUNK_FIX == true
	local resting = fix and (f :: any).restParts ~= nil
	for p in f.collide do
		local core, limb = CORE[p.Name], LIMB[p.Name]
		if (core or limb) and p.Parent == f.model and (not p.Anchored or resting) then
			if not p.CanCollide then
				p.CanCollide = true
			end
			local cf, s = p.CFrame, p.Size
			local low = cf.Y - (math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z) / 2
			if low < floorY - T.RAG_SUNK then
				-- (its own floor: an arm may hang over the edge of the sidewalk)
				local hit = workspace:Raycast(Vector3.new(cf.X, floorY + 1.5, cf.Z), Vector3.new(0, -60, 0), upRay)
				local deep = if hit then hit.Position.Y - low else 0
				if deep > T.RAG_SUNK then
					if core or p.Anchored then
						raise = math.max(raise, deep)
					else
						local v = p.AssemblyLinearVelocity
						p.AssemblyLinearVelocity = Vector3.new(v.X, math.max(v.Y, math.min(deep * 14, 20)), v.Z)
					end
				end
			end
		end
	end
	if fix and raise > 3 then
		raise = 0 -- (a roof or awning over the body read as its floor: never lift a body up onto it)
	end
	if raise > 0 then
		f.model:PivotTo(f.model:GetPivot() + Vector3.new(0, raise, 0))
		for p in f.collide do
			if p.Parent and not p.Anchored then
				local v = p.AssemblyLinearVelocity
				if v.Y < 0 then
					p.AssemblyLinearVelocity = Vector3.new(v.X, 0, v.Z)
				end
			end
		end
	end
end
local function keepAllUp()
	local any = false
	for _, f in fighters do
		if f.limp and f.state ~= "Grabbed" and f.model.Parent then
			if not any then
				any = true
				upRay.FilterDescendantsInstances = bodies()
			end
			keepUp(f)
			restCheck(f, now())
		end
	end
end

local function pushAll(f: Fighter, v: Vector3, spin: Vector3?)
	wake(f)
	for _, d in f.model:GetDescendants() do
		if d:IsA("BasePart") and not d.Anchored then
			d.AssemblyLinearVelocity = v
			if spin then
				d.AssemblyAngularVelocity = spin
			end
		end
	end
end

-- RAG2 (7 Dec, the owner's reference SQUARE UP: a body DROPS where it was hit, it does not fly). The part that was hit
-- takes most of the push, the chest follows, the legs hardly: the body tips over the way the hit went.
local PUSH_SHARE = {
	Head = 1, UpperTorso = 1, LowerTorso = 0.75, HumanoidRootPart = 0.75,
	LeftUpperArm = 0.9, RightUpperArm = 0.9, LeftLowerArm = 0.9, RightLowerArm = 0.9, LeftHand = 0.9, RightHand = 0.9,
	LeftUpperLeg = 0.4, RightUpperLeg = 0.4, LeftLowerLeg = 0.15, RightLowerLeg = 0.15, LeftFoot = 0.1, RightFoot = 0.1,
} :: { [string]: number }
local STRUCK = {
	Punch1 = "Head", Punch2 = "Head", Punch3 = "Head", Elbow = "Head", Heavy = "Head", Kick = "UpperTorso", DropKick = "UpperTorso",
} :: { [string]: string }
local function koPush(f: Fighter, move: string, dir: Vector3)
	wake(f)
	local m = T.MOVES[move]
	local push = dir * m.out + Vector3.new(0, m.outUp, 0)
	local struck = STRUCK[move]
	local tip = Vector3.yAxis:Cross(dir) * T.RAG_TIP
	-- a hook and an elbow come in from the side: the chest turns with them
	local turn = Vector3.new(0, if move == "Punch3" then -m.spin else m.spin, 0)
	for p in f.collide do
		if p.Parent and not p.Anchored then
			local share = PUSH_SHARE[p.Name]
			if share then
				p.AssemblyLinearVelocity = push * (if p.Name == struck then T.RAG_STRUCK else share)
				if p.Name == "Head" or p.Name == "UpperTorso" or p.Name == "LowerTorso" then
					p.AssemblyAngularVelocity = tip + turn
				end
			end
		end
	end
end

-- ...and it comes to rest on its back: a body still upright is tipped over backwards, one on its face or side rolls
-- round its own length. A push of the turning speed a few times a second, never a jump of the body (the old path moved
-- the whole body with PivotTo after 1 s). Ends when the chest looks up.
local function settle(f: Fighter)
	local token = f.token
	local ut = f.model:FindFirstChild("UpperTorso")
	local lt = f.model:FindFirstChild("LowerTorso")
	if not ut or not ut:IsA("BasePart") or not lt or not lt:IsA("BasePart") then
		return
	end
	task.delay(T.RAG_SETTLE_AFTER, function()
		local tEnd = now() + T.RAG_SETTLE_TIME
		while now() < tEnd and f.limp and f.token == token and f.model.Parent do
			local cf = ut.CFrame
			local look, up = cf.LookVector, cf.UpVector
			if look.Y > 0.7 then
				return
			end
			local spin: Vector3
			if up.Y > 0.5 then
				spin = cf.RightVector * T.RAG_SETTLE_SPIN -- (backwards)
			else
				spin = up * (if up:Cross(look).Y >= 0 then T.RAG_SETTLE_SPIN else -T.RAG_SETTLE_SPIN)
			end
			ut.AssemblyAngularVelocity = spin
			lt.AssemblyAngularVelocity = spin
			task.wait(0.06)
		end
	end)
end

-- A stomp on a lying body: the chest is driven down, the head, hands and feet jump (the old path pushed all of it down)
local function jolt(f: Fighter, k: number)
	wake(f)
	if not T.RAG2 then
		pushAll(f, Vector3.new(0, -T.FINISH_BOUNCE * k, 0), nil)
		return
	end
	for p in f.collide do
		local share = PUSH_SHARE[p.Name]
		if share and p.Parent and not p.Anchored then
			local chest = p.Name == "UpperTorso" or p.Name == "LowerTorso" or p.Name == "HumanoidRootPart"
			p.AssemblyLinearVelocity = Vector3.new(0, if chest then -T.FINISH_BOUNCE * 0.5 * k else T.RAG_JOLT * k, 0)
		end
	end
end

------------------------------------------------------------------------------------------------
-- registry

local function newFighter(model: Model, humanoid: Humanoid, root: BasePart, player: Player?, bot: any?): Fighter
	local f: Fighter = {
		id = if player then tostring(player.UserId) else "B" .. tostring(bot and bot.name or "") .. "#" .. tostring(rng:NextInteger(1, 1e9)),
		model = model, humanoid = humanoid, root = root, player = player, bot = bot,
		name = if player then player.DisplayName else tostring(bot and (bot.def and bot.def.tag or bot.name) or "BOT"), -- (a bot shows its player-style tag)
		level = if bot then (bot.level or 1) else 1,
		hp = T.HP, stamina = T.STAMINA, run = if (T :: any).RUN_STAMINA then (T :: any).RUN_STAMINA.max else 0, lastRunAt = -10, squared = false, blocking = false, blockAt = 0, blockUntil = 0,
		iframesUntil = 0, stunUntil = 0, busyUntil = 0, lastDodge = -10, combo = 0, lastPunchEnd = -10, windUntil = 0, perfectUntil = 0, token = 0,
		state = "Ready", outUntil = 0, lastActive = now(), lastDamageAt = -10, lastStaminaUse = -10, running = false,
		lastHitBy = nil, lastHitAt = -10, hitTimes = {}, streak = 0, rookieUntil = 0, shieldUntil = 0,
		cds = {}, mods = {}, recording = false, pit = nil, survived = false,
		coachOf = nil, student = false, limp = false, sockets = {}, motors = {}, collide = {}, tag = nil, moving = false, lastMove = nil,
		recent = {},
		downs = 0,
		outAt = 0,
		stomps = 0,
		oneLife = nil,
		mashable = false,
		lastMash = 0,
	}
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.MaxHealth = 100
	humanoid.Health = 100
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	model:SetAttribute("Fighter", true)
	model:SetAttribute("Level", f.level)
	model:SetAttribute("FighterName", f.name)
	prepRig(f)
	setAttr(f)
	fighters[f.id] = f
	byModel[model] = f
	makeTag(f)
	ArenaCombat.refreshTag(f)
	return f
end

function ArenaCombat.registerBot(model: Model, bot: any): Fighter?
	local h = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not h or not root then
		return nil
	end
	local f = newFighter(model, h, root, nil, bot)
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	return f
end

function ArenaCombat.unregister(f: Fighter)
	if fighters[f.id] == f then
		fighters[f.id] = nil
	end
	byModel[f.model] = nil
	if beltHolder == f then
		beltHolder = nil
		task.defer(function()
			ArenaCombat.beltToDoc()
			local h = ArenaCombat.beltHolder()
			if h then
				ArenaCombat.broadcast("Toast", { text = h.name .. " HAS THE BELT", color = "FFC83D" })
			end
		end)
	end
end

function ArenaCombat.ofPlayer(player: Player): Fighter?
	local f = fighters[tostring(player.UserId)]
	return if f and f.player == player then f else nil
end

function ArenaCombat.ofModel(model: Instance?): Fighter?
	return if model and model:IsA("Model") then byModel[model] else nil
end

------------------------------------------------------------------------------------------------
-- the rules of who may hit whom

local function isRookie(f: Fighter): boolean
	return f.player ~= nil and f.rookieUntil > now()
end

-- Why `vic` cannot be hit by `att` now ("" = it can).
local function blockedBy(att: Fighter, vic: Fighter, move: string): string
	if att == vic then
		return "self"
	end
	if att.bot and vic.bot and not T.BOTS_HIT_BOTS then
		return "bots"
	end
	if ArenaCombat.extraBlock then
		local why = (ArenaCombat.extraBlock :: any)(att, vic)
		if why ~= "" then
			return why
		end
	end
	if att.student or vic.student or att.coachOf or vic.coachOf then
		if not (att.coachOf == vic or vic.coachOf == att) then
			return "lesson"
		end
	end
	if move == "Stomp" then
		return if vic.state == "Out" or (vic.state == "Down" and vic.slamDown == true) then "" else "notout"
	end
	if vic.state ~= "Ready" then
		return "down"
	end
	if vic.shieldUntil > now() then
		return "SHIELD"
	end
	-- (an accepted SQUARE UP: the two agreed to fight, so the rookie shield does not stand between them)
	-- (2 Dec playtest: a ROOKIE's PIT challenger stood still: the shield blocked it) a THE PIT match is a fight both
	-- sides asked for, so the shield is off between the two in it
	if isRookie(vic) and not isRookie(att) and not (ArenaCombat.isRival and (ArenaCombat.isRival :: any)(att, vic)) and not (att.pit ~= nil and att.pit == vic.pit) then
		local lowBot = att.bot ~= nil and att.level <= T.ROOKIE_BOT_MAX
		-- (2 Dec, owner) a bot you hit fights back, ROOKIE or not (its 10 s aggro memory, ArenaBots.onLanded)
		local ab = att.bot :: any
		local provoked = ab ~= nil and ab.aggro == vic and os.clock() - (ab.aggroAt or -1e9) < 10
		if not lowBot and not provoked then
			return "ROOKIE"
		end
	end
	return ""
end
ArenaCombat.blockedBy = blockedBy

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
end

local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Exclude

-- The nearest valid target in `att`'s cone for `move` (spec 3: a half-angle of 40 degrees, a height within 4).
local function findTarget(att: Fighter, move: string, aim: Vector3): (Fighter?, string?)
	local m = T.MOVES[move]
	local ping = 0.1
	if att.player then
		pcall(function()
			ping = (att.player :: Player):GetNetworkPing()
		end)
	end
	local pos = att.root.Position
	local best: Fighter? = nil
	local bestD = math.huge
	local why: string? = nil
	-- (GRAB ASSIST) a SLAM or GRAB reaches a little further and wider than a strike
	local grab = move == "Slam" or move == "Grab"
	local cosHalf = math.cos(math.rad(if grab then (T :: any).GRAB_HALF_ANGLE else T.HALF_ANGLE))
	local reach = m.range + (if grab then (T :: any).GRAB_REACH else 0)
		+ (if att.oneLife and not att.pit and not grab and move ~= "Stomp" then (att.oneLife.reach or 0) else 0) -- (THE BAT)
	for _, vic in fighters do
		if vic ~= att and vic.model.Parent then
			local vpos = vic.root.Position
			local to = vpos - pos
			local dist = Vector3.new(to.X, 0, to.Z).Magnitude
			local speed = vic.root.AssemblyLinearVelocity.Magnitude
			local slack = 0.75 + math.min(T.SLACK, speed * ping * 0.5)
			if dist <= reach + slack and math.abs(to.Y) <= T.HEIGHT + (if move == "Stomp" then 2 else 0) then
				local inCone = dist < 2.5 or flat(to):Dot(aim) >= cosHalf
				-- (AIM ASSIST's server half: never through a wall)
				if inCone and dist < bestD and dist > 2.5 then
					losParams.FilterDescendantsInstances = { att.model, vic.model, workspace:FindFirstChild("ArenaBots") or att.model }
					local hit = workspace:Raycast(pos + Vector3.new(0, 1, 0), (vpos - pos), losParams)
					local body = hit and hit.Instance:FindFirstAncestorOfClass("Model")
					if hit and not (body and body:FindFirstChildOfClass("Humanoid")) then
						inCone = false
					end
				end
				if inCone and dist < bestD then
					local reason = blockedBy(att, vic, move)
					if reason == "" then
						best = vic
						bestD = dist
					elseif reason == "SHIELD" or reason == "ROOKIE" then
						why = reason
					end
				end
			end
		end
	end
	return best, why
end

local function nearestOut(att: Fighter): Fighter?
	local pos = att.root.Position
	-- (8 Dec, T.STOMP_HEAD) the nearest one, as the client picks it (was the first in the list)
	local best: Fighter?, bestD = nil, T.MOVES.Stomp.range + 1
	for _, f in fighters do
		-- (8 Dec, T.STOMP_UNTIL_GONE) a FINISHED body (Done) can still be stomped until it respawns
		local done = (T :: any).STOMP_UNTIL_GONE and f.state == "Down" and f.model:GetAttribute("Done") == true
		if f ~= att and (f.state == "Out" or done or (f.state == "Down" and f.slamDown == true)) and (done or blockedBy(att, f, "Stomp") == "") then
			local d = (f.root.Position - pos).Magnitude
			if d <= bestD then
				best, bestD = f, d
				if not (T :: any).STOMP_HEAD then
					return f
				end
			end
		end
	end
	return best
end

------------------------------------------------------------------------------------------------
-- state changes

function ArenaCombat.setSquared(f: Fighter, on: boolean)
	if f.squared == on then
		return
	end
	f.squared = on
	if not on then
		f.blocking = false
		(f :: any).wantBlock = nil
	end
	f.lastActive = now()
	setAttr(f)
	ArenaCombat.refreshTag(f)
	if on and ArenaCombat.onSquared then
		(ArenaCombat.onSquared :: any)(f)
	end
end

local function pop(at: Vector3, text: string, color: string, to: Player?)
	if to then
		ArenaCombat.send(to, "Pop", { p = at, t = text, c = color })
	else
		ArenaCombat.broadcast("Pop", { p = at, t = text, c = color })
	end
end

local function knock(f: Fighter, dv: Vector3, stun: number)
	if f.player then
		ArenaCombat.send(f.player :: Player, "Knock", { dv = dv, stun = stun })
	else
		f.root.AssemblyLinearVelocity += dv
	end
end

local function bonesFor(move: string): { string }
	local m = T.MOVES[move]
	local parts = T.BONE_PARTS[move] or { "Head" }
	local count = rng:NextInteger(m.bones[1], m.bones[2]) + rng:NextInteger(0, 2)
	local broken: { [string]: boolean } = {}
	local out = {}
	local guard = 0
	while #out < count and guard < 30 do
		guard += 1
		local part = parts[rng:NextInteger(1, #parts)]
		if guard > 10 then
			part = SledBones.PARTS[rng:NextInteger(1, #SledBones.PARTS)].id
		end
		for _, id in SledBones.pick(part, 1, broken, rng) do
			broken[id] = true
			table.insert(out, id)
		end
	end
	return out
end

local function giveBelt(f: Fighter?)
	local old = beltHolder
	beltHolder = f
	for _, x in { old, f } do
		if x then
			local belt = x.model:FindFirstChild("ArenaBelt")
			if belt then
				belt:Destroy()
			end
			local head = x.model:FindFirstChild("Head")
			local marker = head and head:FindFirstChild("BeltMarker")
			if marker then
				marker:Destroy()
			end
		end
	end
	if old then
		ArenaCombat.refreshTag(old)
	end
	if not f then
		return
	end
	local torso = f.model:FindFirstChild("LowerTorso") or f.model:FindFirstChild("Torso")
	if torso and torso:IsA("BasePart") then
		local belt = Instance.new("Part")
		belt.Name = "ArenaBelt"
		-- (2 Dec: thinner and close to the waist, a real belt rather than a gold block)
		belt.Size = Vector3.new(torso.Size.X + 0.08, 0.32, torso.Size.Z + 0.08)
		belt.Color = T.GOLD
		belt.Material = Enum.Material.Foil
		belt.Reflectance = 0
		belt.Massless = true
		belt.CanCollide = false
		belt.CanQuery = false
		belt.CanTouch = false
		belt.CFrame = torso.CFrame * CFrame.new(0, 0.1, 0)
		local plate = Instance.new("Part")
		plate.Name = "Plate"
		plate.Size = Vector3.new(0.8, 0.55, 0.08)
		plate.Color = Color3.fromHex("FFE38A")
		plate.Material = Enum.Material.Foil
		plate.Massless = true
		plate.CanCollide = false
		plate.CanQuery = false
		plate.CanTouch = false
		plate.CFrame = belt.CFrame * CFrame.new(0, 0, -belt.Size.Z / 2 - 0.05)
		local w1 = Instance.new("WeldConstraint")
		w1.Part0 = torso
		w1.Part1 = belt
		w1.Parent = belt
		local w2 = Instance.new("WeldConstraint")
		w2.Part0 = belt
		w2.Part1 = plate
		w2.Parent = plate
		plate.Parent = belt
		belt.Parent = f.model
	end
	local head = f.model:FindFirstChild("Head")
	if head then
		local g = Instance.new("BillboardGui")
		g.Name = "BeltMarker"
		g.AlwaysOnTop = true
		g.MaxDistance = 600
		-- (3 Dec, owner: "the crown must sit over the tag, not bug beside it") in pixels on the plate's own anchor
		-- (its bottom = the plate's bottom), centred, right over the name; over the streak fire while that shows
		-- (refreshTag moves it). ArenaTagScale shrinks it with the plate on small screens.
		g.Size = UDim2.fromOffset(260, 112 + 46)
		g.SizeOffset = Vector2.new(0, 0.5)
		g.StudsOffset = Vector3.new(0, 1.4, 0)
		g.LightInfluence = 0
		local l = Instance.new("TextLabel")
		l.Name = "Crown"
		l.Size = UDim2.fromOffset(46, 46)
		l.Position = UDim2.new(0.5, -23, 0, if f.streak >= T.FIRE_AT then 0 else 46)
		l.BackgroundTransparency = 1
		l.Text = "\u{1F451}"
		l.TextScaled = true
		l.Parent = g
		g.Parent = head
	end
	ArenaCombat.refreshTag(f)
end

function ArenaCombat.beltToDoc()
	if beltHolder and beltHolder.model.Parent then
		return
	end
	for _, f in fighters do
		if f.bot and f.bot.name == "THE DOC" and f.state ~= "Out" then
			giveBelt(f)
			return
		end
	end
	giveBelt(nil)
end

function ArenaCombat.beltHolder(): Fighter?
	return beltHolder
end

local function setFire(f: Fighter, on: boolean)
	local head = f.model:FindFirstChild("Head")
	if not head then
		return
	end
	local old = head:FindFirstChild("OnFire")
	if old then
		old:Destroy()
	end
	if on then
		local e = Instance.new("ParticleEmitter")
		e.Name = "OnFire"
		e.Texture = "rbxasset://textures/particles/fire_main.dds"
		e.Color = ColorSequence.new(Color3.fromHex("FFC83D"), Color3.fromHex("FF6A1F"))
		e.LightEmission = 0.8
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(0.4, 0.7)
		e.Rate = 30
		e.Speed = NumberRange.new(3, 5)
		e.EmissionDirection = Enum.NormalId.Top
		e.Parent = head
	end
end

-- The body stands up (not finished in time) with GETUP_HP and i-frames, or `hp`/`iframes` after a slam.
local function getUp(f: Fighter, hp: number?, iframes: number?)
	if not f.model.Parent or (f.state ~= "Out" and f.state ~= "Down") then
		return
	end
	limp(f, false)
	f.state = "Ready"
	f.slamDown = nil
	if f.model:GetAttribute("Done") then
		f.model:SetAttribute("Done", nil)
	end
	if hp then
		f.hp = hp
	end
	f.iframesUntil = now() + (iframes or T.GETUP_IFRAMES)
	f.stunUntil = 0
	f.busyUntil = 0
	f.lastActive = now()
	setAttr(f)
	ArenaCombat.refreshTag(f)
	ArenaCombat.broadcast("GetUp", { v = f.model, t = iframes or T.GETUP_IFRAMES })
end
ArenaCombat.getUp = getUp

local function knockOut(att: Fighter?, vic: Fighter, move: string, dir: Vector3, knockdown: boolean?)
	if vic.state == "Out" then
		return
	end
	vic.token += 1
	vic.state = "Out"
	vic.slamDown = nil
	local hpBefore = vic.hp
	vic.hp = 0
	if not vic.pit then
		vic.downs += 1 -- (THE PIT runs its own rounds)
	end
	-- (KNOCKDOWNS) the last down of this life: no getting up (the lesson's coach always gets up)
	local last = vic.downs > T.KD_LIVES and not (vic.bot and vic.bot.lessonOut) and not vic.coachOf
	vic.blocking = false
	local outTime = if vic.bot then T.OUT_BOT else T.OUT_TIME
	if vic.bot and vic.bot.lessonOut then
		outTime = T.LESSON_OUT
	end
	vic.outUntil = now() + outTime
	limp(vic, true)
	local m = T.MOVES[move]
	if T.RAG2 then
		if m.out > 0 then
			koPush(vic, move, dir)
		end
		settle(vic)
	elseif m.out > 0 then
		local spin = if m.spin > 0 then Vector3.new(0, m.spin, 0) else nil
		pushAll(vic, dir * m.out + Vector3.new(0, m.outUp, 0), spin)
	end
	-- (2 Dec, owner: "when you are killed you lie FLAT on the ground") the body topples over backwards, and if it
	-- still sits or stands a second later it is laid flat on its back where it is (RAG2 replaces it: settle)
	if not T.RAG2 then
		local right = vic.root.CFrame.RightVector
		for _, n in { "UpperTorso", "LowerTorso", "Head", "Torso" } do
			local p = vic.model:FindFirstChild(n)
			if p and p:IsA("BasePart") then
				p.AssemblyAngularVelocity += right * 7
			end
		end
		local flatToken = vic.token
		task.delay(1, function()
			if vic.token ~= flatToken or vic.state ~= "Out" or not vic.model.Parent then
				return
			end
			local ut = vic.model:FindFirstChild("UpperTorso") or vic.model:FindFirstChild("Torso")
			if not ut or not ut:IsA("BasePart") or ut.CFrame.UpVector.Y < 0.55 then
				return -- (already lying)
			end
			local pos = vic.root.Position
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { vic.model }
			local hit = workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -12, 0), params)
			local gy = if hit then hit.Position.Y else pos.Y - 2.5
			local look = vic.root.CFrame.LookVector
			local yaw = CFrame.lookAt(Vector3.zero, Vector3.new(look.X, 0, look.Z) + Vector3.new(0, 0, 1e-4))
			-- on the back, face up (up becomes backward), the torso half a stud over the ground
			vic.model:PivotTo(CFrame.new(pos.X, gy + 0.6, pos.Z) * yaw * CFrame.Angles(math.rad(90), 0, 0))
			for _, d in vic.model:GetDescendants() do
				if d:IsA("BasePart") then
					d.AssemblyLinearVelocity = Vector3.zero
					d.AssemblyAngularVelocity = Vector3.zero
				end
			end
		end)
	end
	local bones = bonesFor(move)
	local labels = {}
	for _, b in bones do
		table.insert(labels, SledBones.label(b))
	end
	local cash = 0
	local bounty = if vic.streak >= T.BOUNTY_AT then T.BOUNTY_PER * vic.streak else 0
	-- (THE PIT: a ranked KO pays RP at the match's end, never the street's cash, streak, bounty or belt)
	local pit = vic.pit ~= nil
	if pit then
		bounty = 0
	end
	if att and att.player and not pit then
		local p = att.player :: Player
		local vr = vic.player and ArenaData.get(vic.player :: Player)
		if vic.bot then
			cash = T.BOT_CASH_PER_LEVEL * math.min(vic.level, 15)
		else
			local steal = if vr then math.floor(vr.cash * T.KO_STEAL) else 0
			-- (8 Dec, T.KO_STEAL_CAP / KO_STEAL_GAP) a KO never takes more than the cap (bought cash was lost 10 % a
			-- KO, uncapped), and a much higher level takes nothing from a lower one (no farming the small ones).
			local cap = (T :: any).KO_STEAL_CAP :: number?
			if cap then
				steal = math.min(steal, cap)
			end
			local gap = (T :: any).KO_STEAL_GAP :: number?
			if gap and att.level - vic.level >= gap then
				steal = 0
			end
			cash = T.KO_CASH + steal
			if vic.player and steal > 0 then
				ArenaData.edit(vic.player :: Player, function(r)
					r.cash = math.max(0, r.cash - steal)
				end)
				ArenaCombat.profile(vic.player :: Player)
			end
		end
		cash += bounty
		if beltHolder == att then
			cash = math.floor(cash * T.BELT_BONUS)
		end
		if vic.coachOf then
			cash = 0
		end
		if not vic.coachOf then
			att.streak += 1
		end
		ArenaData.edit(p, function(r)
			r.kos += 1
			r.bestStreak = math.max(r.bestStreak, att.streak)
		end)
		if ArenaCombat.koMult then
			cash = math.floor(cash * (ArenaCombat.koMult :: any)(att, vic))
		end
		ArenaCombat.reward(p, cash, if vic.coachOf then 0 else T.XP_KO, nil)
		if not vic.coachOf then
			ArenaCombat.badge(p, "OUT_COLD")
			ArenaCombat.step(p, "FirstKO")
			-- (2 Dec, first two minutes) the FIRST FIGHT goal: the first real KO after the lesson pays a bonus that,
			-- with the lesson's cash, buys the first gloves; the client's guide marker goes away
			local rec = ArenaData.get(p)
			if rec and rec.lesson and not rec.firstKo then
				ArenaData.edit(p, function(r)
					r.firstKo = true
				end)
				ArenaCombat.reward(p, T.FIRST_KO_CASH, 0, "FIRST KO!")
				ArenaVisits.mark(p, "tFirstKo")
				-- (7 Dec, economy #1) the first gloves are a gift: owned, on your hands, a big notice (ArenaShop.give)
				local gift = (T :: any).FIRST_KO_GLOVES
				if gift and ArenaCombat.giveGlove then
					(ArenaCombat.giveGlove :: any)(p, gift)
				elseif (T :: any).GLOVE_LADDER then
					-- (8 Dec, T.GLOVE_LADDER: no gloves for the first KO, and no "new gloves in the shop" either)
				else
					ArenaCombat.send(p, "Toast", { text = "FIRST KO! NEW GLOVES IN THE SHOP \u{1F94A}", color = "FFC83D", big = true })
				end
			end
		end
		if not vic.coachOf and not pit and ArenaCombat.onGoal then
			(ArenaCombat.onGoal :: any)(p, "kos", 1)
			;(ArenaCombat.onGoal :: any)(p, "streak", att.streak)
		end
		if att.streak == T.FIRE_AT then
			setFire(att, true)
			ArenaCombat.badge(p, "ON_FIRE")
			ArenaCombat.broadcast("Toast", { text = att.name .. " IS ON FIRE \u{1F525}", color = "FF9A2E" })
		end
		if bounty > 0 then
			ArenaCombat.broadcast("Toast", { text = att.name .. " TOOK " .. vic.name .. "'S BOUNTY $" .. bounty, color = "FFC83D" })
		end
	elseif att and att.bot and not vic.coachOf then
		att.streak += 1
	end
	if vic.player then
		ArenaData.edit(vic.player :: Player, function(r)
			r.outs += 1
		end)
	end
	if vic.streak >= T.FIRE_AT and not pit then
		setFire(vic, false)
	end
	if not pit then
		vic.streak = 0
	end
	-- the belt: a KO of the holder passes it; nobody holding it, the first player KO gives it
	if att and not pit and not vic.coachOf and not vic.student and (beltHolder == vic or (beltHolder == nil and att.player)) then
		giveBelt(att)
		ArenaCombat.broadcast("Toast", { text = att.name .. " TOOK THE BELT \u{1F451}", color = "FFC83D", big = true })
		if att.player then
			ArenaCombat.badge(att.player :: Player, "BELT_HOLDER")
			ArenaData.edit(att.player :: Player, function(r)
				r.belts += 1
			end)
		end
	end
	if att then
		ArenaCombat.refreshTag(att)
	end
	setAttr(vic)
	ArenaCombat.refreshTag(vic)
	ArenaCombat.broadcast("KO", {
		a = att and att.model, v = vic.model, m = move, label = m.label, bones = labels, ids = bones, cash = cash,
		an = att and att.name or "", vn = vic.name, slam = move == "Slam",
		fx = if att and att.player and ArenaCombat.fxOf then (ArenaCombat.fxOf :: any)(att.player) else nil,
	})
	if ArenaCombat.onKO then
		(ArenaCombat.onKO :: any)(att, vic, move)
	end
	if pit then
		return -- (THE PIT stands its fighters up itself at the next round)
	end
	local token = vic.token
	-- SECOND WIND: decided now, shown SECOND_WIND_WARN s before the end so the other side can still finish
	local wakes = not last and not vic.student and (vic.player == nil or math.random() < T.SECOND_WIND_CHANCE)
	local upHp = if knockdown then math.max(1, math.floor(hpBefore)) else math.max(1, math.floor(T.HP * T.SECOND_WIND_HP))
	-- GET UP: the one down sees only the button (ArenaGetUp) and mashing it pulls vic.outUntil in (ArenaCombat.mash)
	vic.outAt = now()
	vic.stomps = 0
	vic.mashable = wakes and vic.player ~= nil
	local auto = (T :: any).AUTO_GETUP
	if auto and vic.mashable then
		-- (8 Dec, T.AUTO_GETUP) up by yourself, no button to mash
		vic.outUntil = math.min(vic.outUntil, vic.outAt + auto.after)
		vic.mashable = false
	end
	if vic.player then
		ArenaCombat.send(vic.player :: Player, "Downed", { wake = wakes, t = math.max(0, vic.outUntil - now()), last = last == true }) -- (3 Dec: last = WASTED)
	end
	task.spawn(function()
		local warned = false
		while vic.token == token and vic.state == "Out" and vic.model.Parent do
			local left = vic.outUntil - now()
			if wakes and not warned and left <= T.SECOND_WIND_WARN then
				warned = true
				ArenaCombat.broadcast("Stirring", { v = vic.model, t = math.max(0.3, left) })
			end
			if left <= 0 then
				break
			end
			task.wait(0.1)
		end
		vic.mashable = false
		if vic.token == token and vic.state == "Out" and vic.model.Parent then
			if wakes then
				getUp(vic, upHp, T.GETUP_IFRAMES)
				if vic.player then
					ArenaCombat.send(vic.player :: Player, "Toast", { text = "BACK UP! NEXT KO = OUT", color = "4FE3FF" })
				end
				return
			end
			-- (2 Dec, owner: "you must not wake up in the same place after being killed") a PLAYER wakes up at a
			-- spawn spot with a new body; a bot down for the last time goes too; the lesson's coach gets up
			if ((vic.player and not vic.student) or (last and vic.bot)) and ArenaCombat.respawn then
				(ArenaCombat.respawn :: any)(vic)
			else
				getUp(vic, T.GETUP_HP, T.GETUP_IFRAMES)
			end
		end
	end)
end
ArenaCombat.knockOut = knockOut

-- GET UP: one press of the button while down
function ArenaCombat.mash(player: Player)
	local f = ArenaCombat.ofPlayer(player)
	local t = now()
	if not f or f.state ~= "Out" or not f.mashable or t - f.lastMash < T.MASH_GAP then
		return
	end
	f.lastMash = t
	f.outUntil = math.max(f.outAt + T.MASH_MIN, f.outUntil - T.MASH_STEP)
end

-- A fighter respawns: players get a new body, bots go to ArenaBots.
ArenaCombat.beforeRespawn = nil :: ((player: Player) -> ())? -- PAYBACK says where its target is (the respawn camera)
local function respawn(f: Fighter)
	f.token += 1
	if f.player then
		local p = f.player :: Player
		if p.Parent == Players then
			if ArenaCombat.beforeRespawn then
				pcall(ArenaCombat.beforeRespawn :: any, p)
			end
			p:SetAttribute("WasKilled", true) -- (ArenaBackup: this new body follows a real death)
			p:LoadCharacter()
		end
	else
		ArenaCombat.unregister(f)
		if ArenaCombat.botGone then
			(ArenaCombat.botGone :: any)(f)
		end
	end
end
ArenaCombat.respawn = respawn

-- (2 Dec, owner: "NPCs much easier to kill without it looking like they play badly") a street bot hit by a real
-- player takes T.BOT_TAKE x the damage: it still blocks, dodges and swings as before, it just goes down sooner.
-- Never the lesson coach, never in THE PIT.
local function botTake(att: Fighter, vic: Fighter): number
	local b = vic.bot :: any
	if b and att.player and not b.coach and not vic.coachOf and not vic.pit then
		return T.BOT_TAKE
	end
	-- (FIRST FIGHT BOT) the bot made for a new player's first fight hits softly, so it almost never wins
	local ab = att.bot :: any
	if ab and ab.firstFor == vic then
		return (T :: any).FIRST_FIGHT_TAKE or 1
	end
	-- (2 Dec, owner: harder to get knocked out) a player takes less from every hit
	if vic.player and not vic.student then
		return (T :: any).PLAYER_TAKE or 1
	end
	return 1
end

-- SLAM STOMP (3 Dec, owner: "you can stomp people who were slammed"): a stomp on a body lying from a slam is a hit of
-- its own (SLAM_STOMP_DAMAGE), keeps them down STOMP_HOLD s more (SLAM_STOMP_MAX per slam) and at 0 HP knocks them OUT
local function slamStomp(att: Fighter, vic: Fighter)
	local n = (vic.slamStomps or 0) + 1
	if n > ((T :: any).SLAM_STOMP_MAX or 2) then
		return
	end
	vic.slamStomps = n
	local dmg = ((T :: any).SLAM_STOMP_DAMAGE or 12) * botTake(att, vic)
	if ArenaCombat.filter then
		dmg = (ArenaCombat.filter :: any)(att, vic, "Stomp", dmg)
	end
	vic.hp = math.max(0, vic.hp - dmg)
	vic.lastDamageAt = now()
	vic.lastHitBy, vic.lastHitAt = att, now()
	jolt(vic, 0.6)
	if att.player then
		ArenaCombat.reward(att.player :: Player, 0, T.XP_HIT, nil)
	end
	if vic.hp <= 0 then
		vic.state = "Ready" -- (knockOut wants a body that is not Out yet)
		knockOut(att, vic, "Stomp", att.root.CFrame.LookVector)
		return
	end
	ArenaCombat.broadcast("Stomp", { a = att.model, v = vic.model, an = att.name, n = 0, need = 0 })
	-- the lie ends STOMP_HOLD s later than it would have
	vic.token += 1
	local token = vic.token
	vic.slamUpAt = math.max(vic.slamUpAt or now(), now()) + T.STOMP_HOLD
	task.delay(math.max(0, (vic.slamUpAt :: number) - now()), function()
		if vic.token == token and vic.state == "Down" then
			getUp(vic, nil, T.SLAM_IFRAMES)
		end
	end)
	setAttr(vic)
end

-- On the floor for `seconds` with life left, then up again where they lie (a SLAM, a DROP KICK): they can be STOMPED
local function lieDown(vic: Fighter, seconds: number)
	vic.state = "Down"
	vic.slamDown = (T :: any).SLAM_STOMP == true and not vic.coachOf and not vic.student
	vic.slamUpAt = now() + seconds
	vic.slamStomps = 0
	setAttr(vic)
	ArenaCombat.refreshTag(vic)
	local token = vic.token
	task.delay(seconds, function()
		if vic.token == token and vic.state == "Down" then
			getUp(vic, nil, T.SLAM_IFRAMES)
		end
	end)
end

local function finish(att: Fighter, vic: Fighter)
	-- (8 Dec, owner: "you stomp as long as he is there, until he has respawned", T.STOMP_UNTIL_GONE) a stomp on a body
	-- already finished: the bounce, the thud and the dust for everyone; no damage, cash, XP or count
	if (T :: any).STOMP_UNTIL_GONE and vic.state == "Down" and vic.model:GetAttribute("Done") == true then
		jolt(vic, 0.5)
		ArenaCombat.broadcast("Stomp", { a = att.model, v = vic.model, an = att.name, n = 0, need = 0, after = true })
		return
	end
	if vic.state == "Down" and vic.slamDown == true then
		slamStomp(att, vic)
		return
	end
	if vic.state ~= "Out" then
		return
	end
	-- (2 Dec, owner: "you have to stomp 3 times before he dies, and it is dramatic every time for the one lying down")
	-- every stomp but the last is a hit of its own: the body bounces, everyone sees "STOMP 1/3", the one down gets
	-- the big shake and still has the GET UP button (each stomp holds them down STOMP_HOLD s more, never past the cap)
	vic.stomps += 1
	local need = if vic.coachOf then 1 else T.STOMPS_TO_FINISH
	if vic.stomps < need then
		jolt(vic, 0.6)
		vic.outUntil = math.max(vic.outUntil, math.min(vic.outAt + T.OUT_TIME + T.STOMP_HOLD * need, vic.outUntil + T.STOMP_HOLD))
		ArenaCombat.broadcast("Stomp", { a = att.model, v = vic.model, an = att.name, n = vic.stomps, need = need })
		return
	end
	vic.token += 1
	vic.state = "Down"
	vic.model:SetAttribute("Done", true) -- (the clients: nothing left to stomp here)
	jolt(vic, 1)
	-- (8 Dec, T.FILMED_VIEW) a player recording with BONE CAM who has this body in the shot: the one finished sees
	-- their footage before the PAYBACK (ArenaBoneCam sets ArenaCombat.filmedBy)
	local film = if vic.player and (ArenaCombat :: any).filmedBy then (ArenaCombat :: any).filmedBy(vic) else nil
	ArenaCombat.broadcast("Finish", {
		a = att.model, v = vic.model, an = att.name, vn = vic.name,
		fc = film and film.c, fb = film and film.n, ft = film and film.t,
	})
	if att.player and not vic.coachOf then
		local p = att.player :: Player
		ArenaData.edit(p, function(r)
			r.finishers += 1
		end)
		ArenaCombat.reward(p, T.FINISH_CASH + T.FINISH_PER_LEVEL * math.max(1, math.floor(tonumber(vic.level) or 1)), T.XP_FINISH, "FINISHED")
		ArenaCombat.badge(p, "NO_GETTING_UP")
		ArenaCombat.step(p, "FirstFinish")
		if ArenaCombat.onGoal and not vic.coachOf then
			(ArenaCombat.onGoal :: any)(p, "finish", 1)
		end
	end
	if ArenaCombat.onFinish then
		(ArenaCombat.onFinish :: any)(att, vic)
	end
	if vic.coachOf then
		return -- the lesson stands the coach up itself
	end
	local token = vic.token
	task.delay(if T.REPLAY and vic.player then T.REPLAY_RESPAWN else T.FINISH_RESPAWN, function()
		if vic.state == "Down" and vic.token == token then
			respawn(vic)
		end
	end)
end

------------------------------------------------------------------------------------------------
-- hits

-- PvP FIRST (2 Dec): the last time each player traded a move with another real player (the move reached them:
-- landed, blocked, parried or dodged). Bots read pvpBusy and drop both fighters (ArenaBots.dropPvp).
local pvpAt: { [Fighter]: number } = setmetatable({}, { __mode = "k" }) :: any
ArenaCombat.onPvp = nil :: ((a: Fighter, b: Fighter) -> ())?
local function markPvp(att: Fighter, vic: Fighter)
	if not att.player or not vic.player or att == vic then
		return
	end
	local t = now()
	local fresh = t - (pvpAt[att] or -1e9) > 0.5 or t - (pvpAt[vic] or -1e9) > 0.5
	pvpAt[att], pvpAt[vic] = t, t
	if fresh and ArenaCombat.onPvp then
		(ArenaCombat.onPvp :: any)(att, vic)
	end
end
-- true while a player is in a PvP exchange, and for the cool-down after it
function ArenaCombat.pvpBusy(f: Fighter): boolean
	local at = pvpAt[f]
	return at ~= nil and now() - at < T.BOT_PVP_HOLD + T.BOT_PVP_COOLDOWN
end

local function land(att: Fighter, vic: Fighter, move: string, dir: Vector3)
	local m = T.MOVES[move]
	local t = now()
	markPvp(att, vic)
	-- dodge i-frames
	if vic.iframesUntil > t then
		-- PERFECT DUCK: the duck began just before this strike reached them
		-- (players only: the street bots stay easy, owner 2 Dec)
		if vic.player and t - vic.lastDodge <= T.PERFECT_WINDOW and vic.state == "Ready" then
			att.token += 1 -- (their move is over)
			att.stunUntil = math.max(att.stunUntil, t + T.PERFECT_STUN)
			att.busyUntil = math.max(att.busyUntil, att.stunUntil)
			att.windUntil = 0
			vic.perfectUntil = t + T.PERFECT_BUFF
			pop(vic.root.Position + Vector3.new(0, 3.6, 0), "PERFECT!", "4FE3FF")
			ArenaCombat.broadcast("Perfect", { a = att.model, v = vic.model, t = T.PERFECT_STUN })
		end
		if ArenaCombat.onAvoided then
			(ArenaCombat.onAvoided :: any)(att, vic, move, "dodge")
		end
		return
	end
	local isPunch = move == "Punch1" or move == "Punch2" or move == "Punch3"
	local blocked = vic.blocking and vic.squared
	local dmg = m.damage
	-- (7 Dec, T.CHARGE) the charged punch: damage and knock grow with how long it was held
	local chargeK = if move == "Charge" then math.clamp((att :: any).chargeK or 0, 0, 1) else 0
	if chargeK > 0 then
		dmg *= 1 + (((T :: any).CHARGE_DMG_MULT or 2) - 1) * chargeK
	end
	local stun = m.hitstun
	local parried = false
	-- (STYLE SPECIALS) the Heavy is the style's special (ArenaTuning.SPECIALS)
	local sp = if move == "Heavy" then ((T :: any).SPECIALS[att.mods.special or "HAYMAKER"] or (T :: any).SPECIALS.HAYMAKER) else nil
	if blocked and sp and sp.guardBreak then
		blocked = false
		stun = math.max(stun, T.GUARD_BREAK_STUN)
		pop(vic.root.Position + Vector3.new(0, 3, 0), "GUARD BREAK!", "FF3B3B")
	end
	if blocked then
		if (isPunch or move == "Elbow") and t - vic.blockAt <= T.PARRY_WINDOW + T.PARRY_SLACK then
			parried = true
		elseif move == "Kick" then
			blocked = false
			stun = math.max(stun, T.GUARD_BREAK_STUN)
			pop(vic.root.Position + Vector3.new(0, 3, 0), "GUARD BREAK!", "FF3B3B")
		elseif move == "Elbow" then
			dmg *= T.BLOCK_ELBOW
			stun *= 0.5
		else
			dmg *= T.BLOCK_TAKE
			stun *= 0.5
		end
	end
	if parried then
		att.token += 1
		att.stunUntil = t + T.PARRY_STUN
		att.busyUntil = att.stunUntil
		pop(vic.root.Position + Vector3.new(0, 3, 0), "PARRY!", "FFFFFF")
		ArenaCombat.broadcast("Hit", { a = vic.model, v = att.model, m = "Parry", p = att.root.Position, d = -dir, b = false, parry = true })
		knock(att, -dir * 6, T.PARRY_STUN)
		if ArenaCombat.onLanded then
			(ArenaCombat.onLanded :: any)(att, vic, move, true, true)
		end
		return
	end
	-- the fighting style and perks (phase 8): damage per move group, a CRIT, a KNOCKDOWN
	local group = if isPunch then "punch" elseif move == "Kick" or move == "DropKick" then "kick" else "heavy"
	dmg *= (att.mods[group] or 1)
	if att.oneLife and not att.pit and group == "punch" then
		dmg *= att.oneLife.punch or 1 -- (ONE LIFE: BRASS KNUCKLES, THE BAT; never in THE PIT)
	end
	local knockMult = 1
	if not blocked then
		if att.mods.crit and rng:NextNumber() < att.mods.crit then
			dmg *= 1.5
			pop(vic.root.Position + Vector3.new(0, 4, 0), "CRIT!", "FF3B3B")
		end
		if att.mods.knock and rng:NextNumber() < att.mods.knock then
			knockMult = 1.5
			pop(vic.root.Position + Vector3.new(0, 4.6, 0), "KNOCKDOWN!", "FFC83D")
		end
	end
	-- the PERFECT DUCK's answer: the ducker's next clean hit
	if not blocked and att.perfectUntil > t then
		att.perfectUntil = 0
		dmg *= T.PERFECT_MULT
		pop(vic.root.Position + Vector3.new(0, 4.2, 0), "PUNISHED!", "4FE3FF")
	end
	if sp and not blocked then
		dmg *= sp.dmg
		stun *= sp.stun
		pop(vic.root.Position + Vector3.new(0, 5.2, 0), sp.word, sp.color)
	end
	-- COUNTER!: caught in the wind-up of their own move
	local counter = not blocked and t < vic.windUntil
	if counter then
		vic.windUntil = 0
		dmg *= T.COUNTER_MULT
		stun = math.max(stun, 0.2) * T.COUNTER_STUN
		pop(vic.root.Position + Vector3.new(0, 3.6, 0), "COUNTER!", "FFC83D")
	end
	-- LESS SPAM: the same strike over and over does less (T.STALE_*)
	if T.STALE_ON then
		local kind = if isPunch then "Punch" else move
		local same = 0
		local keep = {}
		for _, r in att.recent do
			if t - r.t <= T.STALE_TIME then
				table.insert(keep, r)
				if r.k == kind then
					same += 1
				end
			end
		end
		table.insert(keep, { k = kind, t = t })
		att.recent = keep
		local over = math.max(0, same - ((T.STALE_FREE[kind] or 1) - 1))
		if over > 0 then
			dmg *= math.max(T.STALE_MIN, 1 - T.STALE_STEP * over)
			if over == 1 and att.player then
				pop(att.root.Position + Vector3.new(0, 4, 0), "MIX IT UP!", "B8B8C8", att.player)
			end
		end
	end
	dmg *= botTake(att, vic)
	if ArenaCombat.filter then
		dmg = (ArenaCombat.filter :: any)(att, vic, move, dmg)
	end
	vic.hp = math.max(0, vic.hp - dmg)
	if att.player and not blocked and not vic.coachOf and not vic.pit and ArenaCombat.onGoal then
		(ArenaCombat.onGoal :: any)(att.player, "hits", 1)
	end
	-- Last Stand (perk): once per life a KO is survived on 1 HP
	if vic.hp <= 0 and vic.mods.survive and not vic.survived and not vic.pit then
		vic.survived = true
		vic.hp = 1
		pop(vic.root.Position + Vector3.new(0, 4, 0), "LAST STAND!", "4FE3FF")
	end
	vic.lastDamageAt = t
	vic.lastHitBy = att
	-- (8 Dec, T.FACE_MARKS) a clean hit to the head adds to the bruises on that face
	if not blocked and STRUCK[move] == "Head" and (T :: any).FACE_MARKS then
		require(script.Parent:WaitForChild("ArenaFace")).hit(vic.model, dmg)
	end
	vic.lastHitAt = t
	vic.lastActive = t
	att.lastActive = t
	-- auto square up (spec 10): the hit lands in full, then you can answer
	if not vic.squared then
		ArenaCombat.setSquared(vic, true)
	end
	-- the breaker (19.2): 3 hits in 1 s gives i-frames
	table.insert(vic.hitTimes, t)
	while #vic.hitTimes > 0 and t - vic.hitTimes[1] > 1 do
		table.remove(vic.hitTimes, 1)
	end
	if #vic.hitTimes >= T.BREAKER_HITS then
		vic.hitTimes = {}
		vic.iframesUntil = t + T.BREAKER_IFRAMES
	end
	if stun > 0 then
		vic.token += 1 -- a hit cancels the victim's own move (19.4)
		vic.stunUntil = math.max(vic.stunUntil, math.min(t + stun, t + T.MAX_STUN))
		vic.busyUntil = math.max(vic.busyUntil, vic.stunUntil)
	end
	local hitPos = vic.root.Position + Vector3.new(0, if move == "Kick" then 0 else 1.2, 0) - dir * 0.8
	ArenaCombat.broadcast("Hit", { a = att.model, v = vic.model, m = move, p = hitPos, d = dir, b = blocked, dmg = math.floor(dmg + 0.5), c = if counter then true else nil })
	if att.player then
		ArenaCombat.reward(att.player :: Player, 0, T.XP_HIT, nil)
	end
	if ArenaCombat.onLanded then
		(ArenaCombat.onLanded :: any)(att, vic, move, blocked, false)
	end
	setAttr(vic)
	ArenaCombat.refreshTag(vic)
	-- KNOCKDOWNS: a clean hit may drop them while they still have life (more likely the lower it is)
	local kdChance = 0
	if T.KD_ON and not blocked and vic.hp > 0 and not vic.pit and not vic.student and not vic.coachOf and not (vic.bot and vic.bot.lessonOut) then
		kdChance = math.min(T.KD_MAX, T.KD_BASE * (1 - vic.hp / T.HP) ^ T.KD_CURVE)
	end
	if vic.hp <= 0 then
		knockOut(att, vic, move, dir)
	elseif kdChance > 0 and rng:NextNumber() < kdChance then
		pop(vic.root.Position + Vector3.new(0, 4, 0), "KNOCKED DOWN!", "FFC83D")
		knockOut(att, vic, move, dir, true)
	elseif T.HIT2 and move == "DropKick" and not blocked then
		-- (HIT2, 7 Dec: SQUARE UP) a clean DROP KICK puts them on the floor for DROP_LIE s
		vic.token += 1
		vic.blocking = false
		limp(vic, true)
		koPush(vic, move, dir)
		settle(vic)
		lieDown(vic, T.DROP_LIE)
		ArenaCombat.broadcast("Floored", { a = att.model, v = vic.model })
	else
		local kb = (if blocked then m.kb * 0.4 else m.kb) * knockMult * (if sp and not blocked then sp.kb else 1) * (1 + (((T :: any).CHARGE_KB_MULT or 2) - 1) * chargeK)
		knock(vic, dir * kb + Vector3.new(0, if blocked then 0 else m.up * (if sp then sp.up else 1), 0), stun)
		-- WALL BOUNCE: a hard hit that sends the body into a wall right behind it
		if not blocked and kb >= T.WALL_MIN_KB then
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			rp.FilterDescendantsInstances = { vic.model, att.model }
			local hit = workspace:Raycast(vic.root.Position, dir * T.WALL_CHECK, rp)
			if hit and math.abs(hit.Normal.Y) < 0.5 and not (hit.Instance.Parent and hit.Instance.Parent:FindFirstChildOfClass("Humanoid")) then
				ArenaCombat.broadcast("Wall", { p = hit.Position, v = vic.model })
				if ArenaCombat.onWall then
					(ArenaCombat.onWall :: any)(att, vic, hit.Position)
				end
			end
		end
	end
end

-- THE SLAM, or with `throw` the GRAB (X): a short lift and a toss forward (smaller, no server-wide notice).
local function slam(att: Fighter, vic: Fighter, dir: Vector3, throw: boolean?)
	local moveName = if throw then "Grab" else "Slam"
	local t = now()
	wake(vic)
	markPvp(att, vic)
	if vic.iframesUntil > t or (vic.blocking and vic.squared and not (T :: any).GRAB_BEATS_BLOCK) then
		att.busyUntil = math.max(att.busyUntil, t + T.WHIFF_RECOVERY)
		pop(att.root.Position + Vector3.new(0, 3, 0), "WHIFF", "AAAAAA")
		if ArenaCombat.onAvoided then
			(ArenaCombat.onAvoided :: any)(att, vic, "Slam", if vic.blocking then "block" else "dodge")
		end
		return
	end
	vic.token += 1
	vic.state = "Grabbed"
	vic.blocking = false
	vic.lastHitBy = att
	vic.lastHitAt = t
	vic.lastActive = t
	att.lastActive = t
	if not vic.squared then
		vic.squared = true
	end
	limp(vic, true)
	setAttr(vic)
	local big = T.SLAM2 and not throw
	local slamTime = T.SLAM_RISE + T.SLAM_DROP
	if big then
		att.busyUntil = math.max(att.busyUntil, t + slamTime + T.SLAM_KNEEL);
		(att :: any).holdUntil = t + slamTime + T.SLAM_KNEEL
	end
	ArenaCombat.broadcast("Slam", { a = att.model, v = vic.model, g = throw == true })
	-- (2 Dec, owner: "the one being slammed flails their arms") the server takes every limb (each one its own body
	-- while limp) and whips the arms round, alternating, through the lift and the fall; the get-up hands the body
	-- back to its player (limp off)
	for _, d in vic.model:GetDescendants() do
		if d:IsA("BasePart") and not d.Anchored then
			pcall(function()
				d:SetNetworkOwner(nil)
			end)
		end
	end
	task.spawn(function()
		local token = vic.token
		local arms = {}
		for _, n in { "LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm", "Left Arm", "Right Arm" } do
			local p = vic.model:FindFirstChild(n)
			if p and p:IsA("BasePart") then
				table.insert(arms, p)
			end
		end
		local sign = 1
		local tEnd = now() + (if big then slamTime else 0.95)
		while now() < tEnd and vic.token == token and vic.state == "Grabbed" and vic.model.Parent do
			sign = -sign
			for i, p in arms do
				local s = if i % 2 == 0 then sign else -sign
				local base = vic.root.AssemblyAngularVelocity
				p.AssemblyAngularVelocity = base + Vector3.new(rng:NextNumber(14, 22) * s, rng:NextNumber(-8, 8), rng:NextNumber(10, 18) * -s)
			end
			task.wait(0.09)
		end
	end)
	local a0 = Instance.new("Attachment")
	a0.Name = "SlamGrip"
	a0.Parent = vic.root
	local align = Instance.new("AlignPosition")
	align.Mode = Enum.PositionAlignmentMode.OneAttachment
	align.Attachment0 = a0
	align.MaxForce = 1e6
	align.Responsiveness = 80
	align.Parent = vic.root
	-- (2 Dec, owner: "you see the one slammed face you, you take hold of the hips and smash them down, not from the
	-- side") the body is turned to face the slammer the whole hold: its hips in the slammer's hands, rising from hip
	-- to head height while it tips over backwards (SLAM_TIP degrees); the release carries that turn on, so it comes
	-- down on its back right in front of the slammer
	local turn = Instance.new("AlignOrientation")
	turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turn.Attachment0 = a0
	turn.MaxTorque = 1e6
	turn.Responsiveness = 60
	turn.Parent = vic.root
	local hold = if throw then T.THROW_HOLD else T.SLAM_HOLD + T.SLAM_LIFT
	local t0 = now()
	-- SLAM2 (7 Dec, SQUARE UP: 0.85 s from the grab to the ground): up over the head lying flat in the hands, then driven
	-- down in front of the slammer, who goes down on one knee with it. The body is carried all the way to the floor, so
	-- it always lands on its back; the blow (damage, dust, cracks) comes when it is there, not on a fixed clock
	local dropped = false
	local hipBase: number? = nil
	if big then
		-- (on the way up the loose arms and legs must not shove the slammer about: they collide again on the way down)
		local solid = false
		local function limbs(on: boolean)
			solid = on
			for p in vic.collide do
				if p.Parent and p.Name ~= "HumanoidRootPart" and not p:FindFirstAncestorOfClass("Accessory") then
					p.CanCollide = on
				end
			end
		end
		limbs(false)
		local floorParams = RaycastParams.new()
		floorParams.FilterType = Enum.RaycastFilterType.Exclude
		floorParams.FilterDescendantsInstances = { att.model, vic.model, workspace:FindFirstChild("ArenaBots") or att.model }
		while now() - t0 < slamTime and vic.model.Parent do
			if not att.model.Parent or att.state ~= "Ready" then
				dropped = true -- (the slammer was knocked down with them in the air)
				break
			end
			local dt = now() - t0
			local out, high, tip, low
			-- (7 Dec, T.SLAM_HIP) the hips go where the slammer's hands can hold them
			local hip = (T :: any).SLAM_HIP
			local gripOut = if hip then hip.out else T.SLAM_GRIP_OUT
			local over = if hip then hip.over else T.SLAM_OVER
			local landOut = if hip then hip.land else T.SLAM_LAND_OUT
			if dt < T.SLAM_RISE then
				local k = dt / T.SLAM_RISE
				k = k * k * (3 - 2 * k)
				out = gripOut + (T.SLAM_OVER_OUT - gripOut) * k
				high = T.SLAM_GRIP_LOW + (over - T.SLAM_GRIP_LOW) * k
				tip = 90 * k
				low = 0
			else
				if not solid then
					limbs(true)
				end
				local k = math.clamp((dt - T.SLAM_RISE) / T.SLAM_DROP, 0, 1)
				low = k * k
				out = T.SLAM_OVER_OUT + (landOut - T.SLAM_OVER_OUT) * k
				high = over
				tip = 90
				align.Responsiveness = 200
				turn.Responsiveness = 200
				-- (a bot's own hips go down with the kneel; a player's do on their screen, ArenaAnim)
				if att.bot and not hipBase then
					local base = att.humanoid.HipHeight
					hipBase = base
					att.humanoid.HipHeight = math.max(0.5, base - 0.9) -- (7 Dec: 1.3 put the knee under the ground)
					task.delay(T.SLAM_DROP + T.SLAM_KNEEL, function()
						if att.model.Parent then
							att.humanoid.HipHeight = base
						end
					end)
				end
			end
			local at = (att.root.CFrame * CFrame.new(0, high, -out)).Position
			if low > 0 then
				local hit = workspace:Raycast(at + Vector3.new(0, 1, 0), Vector3.new(0, -16, 0), floorParams)
				local floorY = (if hit then hit.Position.Y else att.root.Position.Y - 3) + 0.7
				at = Vector3.new(at.X, at.Y + (floorY - at.Y) * low, at.Z)
			end
			align.Position = at
			local face = att.root.Position
			local flatFace = Vector3.new(face.X, at.Y, face.Z)
			if (flatFace - at).Magnitude > 0.05 then
				turn.CFrame = CFrame.lookAt(at, flatFace).Rotation * CFrame.Angles(math.rad(tip), 0, 0)
			end
			RunService.Heartbeat:Wait()
		end
		if not solid then
			limbs(true)
		end
		-- (the last bit of the way: the body is a frame or two behind the hands)
		local tLand = now() + 0.1
		while not dropped and now() < tLand and vic.model.Parent and vic.root.Position.Y > align.Position.Y + 0.5 do
			RunService.Heartbeat:Wait()
		end
	end
	while not big and now() - t0 < hold and att.model.Parent and vic.model.Parent do
		local k = math.clamp((now() - t0) / hold, 0, 1)
		local at = (att.root.CFrame * CFrame.new(0, T.SLAM_GRIP_LOW + k * (T.SLAM_GRIP_HIGH - T.SLAM_GRIP_LOW), -T.SLAM_GRIP_OUT)).Position
		align.Position = at
		local face = att.root.Position
		turn.CFrame = CFrame.lookAt(at, Vector3.new(face.X, at.Y, face.Z)).Rotation * CFrame.Angles(math.rad(T.SLAM_TIP * k), 0, 0)
		RunService.Heartbeat:Wait()
	end
	align:Destroy()
	turn:Destroy()
	a0:Destroy()
	if not vic.model.Parent then
		return
	end
	if dropped then
		pushAll(vic, Vector3.zero, nil)
		settle(vic)
		lieDown(vic, 1)
		return
	end
	local fwd = flat(att.root.CFrame.LookVector)
	local side = att.root.CFrame.RightVector
	if big then
		-- the blow: the chest stops dead, the head, arms and legs whip up and fall loose
		jolt(vic, 0.7)
	elseif throw then
		pushAll(vic, fwd * T.THROW_FORWARD + Vector3.new(0, T.THROW_UP, 0), side * (T.SLAM_SPIN * 0.5))
	else
		-- (it faces the slammer: its own right is the slammer's left, so -side keeps it tipping onto its back)
		pushAll(vic, fwd * T.SLAM_FORWARD + Vector3.new(0, -T.SLAM_DOWN, 0), -side * T.SLAM_SPIN)
	end
	-- (2 Dec, owner: "no flat legs when they land, it looks like half of them goes through the ground") a hard
	-- landing could push the limbs through the floor: for a moment after the release every limb that sinks under
	-- the floor below it is lifted back on top of it and stops going down
	task.spawn(function()
		local token = vic.token
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		local skip: { Instance } = { vic.model, att.model }
		rp.FilterDescendantsInstances = skip
		local tEnd = now() + T.SLAM_GROUND_FIX
		-- (3 Dec, LAG-FREE AT 20) the limbs once, not the whole body tree every frame
		local limbs: { BasePart } = {}
		for _, d in vic.model:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(limbs, d)
			end
		end
		while now() < tEnd and vic.token == token and vic.model.Parent do
			for _, d in limbs do
				if d.Parent and not d.Anchored and d.CanCollide then
					local pos = d.Position
					local hit = workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, -6, 0), rp)
					if hit then
						local low = math.min(d.Size.X, d.Size.Y, d.Size.Z) / 2
						local floor = hit.Position.Y + low
						if pos.Y < floor - 0.05 then
							d.CFrame += Vector3.new(0, floor - pos.Y, 0)
							local v = d.AssemblyLinearVelocity
							if v.Y < 0 then
								d.AssemblyLinearVelocity = Vector3.new(v.X, 0, v.Z)
							end
						end
					end
				end
			end
			RunService.Heartbeat:Wait()
		end
	end)
	-- the impact, to every screen: who slammed whom and whether it was the KO (the clients scale it by distance;
	-- `pl` = a player was in it, so the server-wide "A SLAMMED B!" shows)
	local slamKO = false
	task.delay(if big then 0 else 0.28, function()
		if vic.model.Parent then
			ArenaCombat.broadcast("SlamLand", {
				p = vic.root.Position + Vector3.new(0, if big then 1.8 else 0, 0), -- (the rings are drawn 2.4 under a standing root)
				v = vic.model, a = att.model, an = att.name, vn = vic.name,
				ko = slamKO, pl = (att.player ~= nil or vic.player ~= nil) and not vic.coachOf and not vic.student, small = throw == true,
			})
		end
	end)
	local dmg = T.MOVES[moveName].damage * (att.mods.heavy or 1) * botTake(att, vic)
	if ArenaCombat.filter then
		dmg = (ArenaCombat.filter :: any)(att, vic, moveName, dmg)
	end
	vic.hp = math.max(0, vic.hp - dmg)
	slamKO = vic.hp <= 0
	vic.lastDamageAt = now()
	if att.player and not vic.coachOf and not vic.pit and ArenaCombat.onGoal then
		(ArenaCombat.onGoal :: any)(att.player, "slams", 1)
	end
	if att.player then
		ArenaCombat.reward(att.player :: Player, 0, T.XP_HIT, nil)
	end
	if ArenaCombat.onLanded then
		(ArenaCombat.onLanded :: any)(att, vic, moveName, false, false)
	end
	if vic.hp <= 0 then
		vic.state = "Ready" -- (knockOut wants a body that is not Out yet)
		knockOut(att, vic, moveName, fwd)
	else
		if T.RAG2 then
			settle(vic)
		end
		lieDown(vic, T.SLAM_LIE)
	end
end

------------------------------------------------------------------------------------------------
-- actions (players through intent, bots directly)

local function canAct(f: Fighter): boolean
	local t = now()
	return f.state == "Ready" and f.stunUntil <= t and f.model.Parent ~= nil
end

-- Starts a move. `kind` is Punch/Kick/Elbow/Slam; a Punch next to an OUT body is a Stomp. True if it started.
function ArenaCombat.attack(f: Fighter, kind: string, aim: Vector3?): boolean
	if not canAct(f) or f.recording then
		return false
	end
	local t = now()
	if f.busyUntil > t + T.EARLY_OK then
		return false
	end
	if f.busyUntil > t then
		task.delay(f.busyUntil - t, ArenaCombat.attack, f, kind, aim)
		return true
	end
	if f.blocking then
		return false
	end
	local move = kind
	-- (2 Dec, owner) whatever you press near someone lying OUT is a STOMP
	local STOMPS = { Kick = true, Elbow = true, Slam = true, Heavy = true, DropKick = true, Grab = true, Charge = true }
	if STOMPS[kind] and nearestOut(f) then
		kind = "Punch"
	end
	-- (7 Dec, T.SLAM_NEEDS_FISTS, owner: "only SLAM with your fists up, not just by the key") a player's SLAM / GRAB
	-- with the fists down is refused (no more raising the fists and grabbing in the same press); the lesson is exempt
	local nf = (T :: any).SLAM_NEEDS_FISTS
	if nf and nf[kind] and f.player and not f.squared and f.player:GetAttribute("InLesson") ~= true then
		return false
	end
	if kind == "Punch" then
		local body = nearestOut(f)
		if body then
			move = "Stomp"
		else
			-- (2 Dec, owner) every punch swaps hands: L jab, R cross, L hook (in a fast combo, off cooldown) ...
			local fa = f :: any
			if fa.lastHand == "L" then
				f.combo = 2
			elseif t - f.lastPunchEnd <= T.COMBO_WINDOW and f.combo == 2 and (f.cds.Punch3 or 0) <= t then
				f.combo = 3
			else
				f.combo = 1
			end
			fa.lastHand = if f.combo == 2 then "R" else "L"
			move = "Punch" .. f.combo
		end
	end
	local m = T.MOVES[move]
	if not m then
		return false
	end
	-- the move's own cooldown (phase 2)
	if (m :: any).cd then
		if (f.cds[move] or 0) > t then
			return false
		end
		f.cds[move] = t + (m :: any).cd
	end
	local cost = m.stamina * (f.mods.stam or 1)
	if cost > 0 then
		if f.stamina < cost then
			return false
		end
		f.stamina -= cost
		f.lastStaminaUse = t
	end
	if not f.squared then
		ArenaCombat.setSquared(f, true)
	end
	f.lastActive = t
	f.lastMove = move
	f.busyUntil = t + m.startup + m.active + m.recovery
	f.windUntil = if move == "Stomp" then 0 else t + m.startup
	if kind == "Punch" and move ~= "Stomp" then
		f.lastPunchEnd = f.busyUntil
	end
	local dir = flat(f.root.CFrame.LookVector)
	if aim and aim.Magnitude > 0.5 then
		local a = flat(aim)
		if a:Dot(dir) > -0.2 or f.player then
			dir = a
		end
	end
	ArenaCombat.broadcast("Swing", { a = f.model, m = move })
	-- DROP KICK: bots fly forward here (players fly on their own screen)
	if (m :: any).lunge and not f.player then
		f.root.AssemblyLinearVelocity = dir * (m :: any).lunge + Vector3.new(0, 8, 0)
	end
	if ArenaCombat.onAttack then
		(ArenaCombat.onAttack :: any)(f, move)
	end
	local token = f.token
	-- (3 Dec, owner: "make DODGE blink just as you are grabbed or slammed so you have a chance to dodge") a SLAM or
	-- GRAB aimed at a player waits GRAB_WARN s more, and that player's DODGE button flashes ("Incoming"); a dodge in
	-- that time (its i-frames, and the step out of reach) beats it
	local startup = m.startup
	local warnT = (T :: any).GRAB_WARN
	if (move == "Slam" or move == "Grab") and type(warnT) == "number" and warnT > 0 then
		local foe = findTarget(f, move, dir)
		if foe and foe ~= f and foe.player then
			startup += warnT
			f.busyUntil += warnT
			f.windUntil += warnT
			ArenaCombat.send(foe.player :: Player, "Incoming", { a = f.model, m = move, t = startup })
		end
	end
	-- (8 Dec, T.LAG_COMP) the strike started on the player's screen half a round trip ago: wait that much less
	local lc = (T :: any).LAG_COMP
	if lc and f.player and move ~= "Slam" and move ~= "Grab" then
		local rtt = 0
		pcall(function()
			rtt = (f.player :: Player):GetNetworkPing()
		end)
		startup = math.max(0, startup - math.clamp(rtt / 2, 0, lc.maxOneWay))
	end
	task.delay(startup, function()
		if f.token ~= token or f.state ~= "Ready" or not f.model.Parent then
			return
		end
		if move == "Stomp" then
			local body = nearestOut(f)
			if body then
				finish(f, body)
			end
			return
		end
		if move == "Taunt" then
			pop(f.root.Position + Vector3.new(0, 4, 0), "COME ON!", "FFC83D")
			return
		end
		local vic, why = findTarget(f, move, dir)
		-- (PvP FIRST: a bot's swing that was already on its way never lands on a player who is fighting a player)
		if vic and f.bot and vic.player and ArenaCombat.pvpBusy(vic) then
			return
		end
		if vic then
			if move == "Slam" or move == "Grab" then
				slam(f, vic, dir, move == "Grab")
			else
				land(f, vic, move, dir)
			end
		elseif why and f.player then
			pop(f.root.Position + dir * 3 + Vector3.new(0, 3, 0), why, "9AA0AA", f.player)
		elseif move == "Slam" or move == "Grab" then
			f.busyUntil = math.max(f.busyUntil, now() + T.WHIFF_RECOVERY)
		end
	end)
	setAttr(f)
	return true
end

function ArenaCombat.setBlock(f: Fighter, on: boolean)
	-- (3 Dec, owner: "block must work while you hold it") a player's held block is remembered: pressed during a
	-- swing, a stun or with an empty bar, the tick raises it as soon as it can (BLOCK_RETRY_STAMINA)
	if f.player then
		(f :: any).wantBlock = on
	end
	if on then
		if not canAct(f) or f.busyUntil > now() + 0.05 or f.stamina <= 0 or f.recording then
			return
		end
		if not f.squared then
			ArenaCombat.setSquared(f, true)
		end
		if not f.blocking then
			f.blocking = true
			f.blockAt = now()
		end
	else
		f.blocking = false
	end
	f.lastActive = now()
	setAttr(f)
end

function ArenaCombat.dodge(f: Fighter, dir: Vector3?): boolean
	local t = now()
	local dodgeCost = T.DODGE_COST * (f.mods.stam or 1)
	if f.recording or not canAct(f) or t - f.lastDodge < T.DODGE_COOLDOWN - T.EARLY_OK or f.stamina < dodgeCost then
		return false
	end
	f.lastDodge = t
	f.stamina -= dodgeCost
	f.lastStaminaUse = t
	f.iframesUntil = math.max(f.iframesUntil, t + T.DODGE_IFRAMES)
	f.blocking = false
	f.lastActive = t
	-- (a DUCK: bots drop in place too; only a given direction adds the small shuffle, never a launch back)
	if not f.player and dir and dir.Magnitude > 0.1 and T.DODGE_DIST > 0 then
		f.root.AssemblyLinearVelocity = flat(dir) * (T.DODGE_DIST / T.DODGE_TIME) + Vector3.new(0, f.root.AssemblyLinearVelocity.Y, 0)
	end
	ArenaCombat.broadcast("Dodge", { a = f.model })
	setAttr(f)
	return true
end

function ArenaCombat.toggleFists(f: Fighter)
	-- (BONE CAM: a recorder stays relaxed until the recording ends)
	if f.state ~= "Ready" or (f.recording and not f.squared) then
		return
	end
	ArenaCombat.setSquared(f, not f.squared)
end

-- A player's intent (ArenaMain has checked the kind and the rate).
function ArenaCombat.intent(player: Player, kind: string, arg: any)
	local f = ArenaCombat.ofPlayer(player)
	if not f then
		return
	end
	local aim: Vector3? = nil
	if typeof(arg) == "Vector3" and arg.Magnitude > 0.5 and arg.Magnitude < 1.5 and arg == arg then
		aim = arg
	end
	if kind == "Punch" or kind == "Kick" or kind == "Elbow" or kind == "Slam" or kind == "Heavy" or kind == "Grab" or kind == "DropKick" or kind == "Taunt" then
		ArenaCombat.attack(f, kind, aim)
	elseif kind == "BlockOn" then
		ArenaCombat.setBlock(f, true)
	elseif kind == "BlockOff" then
		ArenaCombat.setBlock(f, false)
	elseif kind == "Dodge" then
		ArenaCombat.dodge(f, aim)
	elseif kind == "Fists" then
		ArenaCombat.toggleFists(f)
	elseif kind == "Run" then
		f.running = arg == true and (if (T :: any).RUN_STAMINA then (f :: any).run > 0 else f.stamina > 0)
	elseif kind == "ChargeOn" and (T :: any).CHARGE then
		-- (7 Dec) the fist starts drawing back; the server keeps the time (the client only says start and let go)
		local fa = f :: any
		if canAct(f) and not f.blocking and not f.recording and f.busyUntil <= now() + T.EARLY_OK and not fa.chargeAt then
			fa.chargeAt = now()
			f.model:SetAttribute("ChargeAt", workspace:GetServerTimeNow())
			if not f.squared then
				ArenaCombat.setSquared(f, true)
			end
		end
	elseif kind == "Charge" and (T :: any).CHARGE then
		local fa = f :: any
		local at = fa.chargeAt
		fa.chargeAt = nil
		f.model:SetAttribute("ChargeAt", nil)
		fa.chargeK = if at then math.clamp((now() - at) / ((T :: any).CHARGE_TIME or 1), 0, 1) else 0
		ArenaCombat.attack(f, "Charge", aim)
	end
end

------------------------------------------------------------------------------------------------
-- players' bodies

local function onCharacter(player: Player, character: Model)
	local old = ArenaCombat.ofPlayer(player)
	if old then
		ArenaCombat.unregister(old)
	end
	local h = character:WaitForChild("Humanoid", 10) :: Humanoid?
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not h or not root or character.Parent == nil then
		return
	end
	-- (the avatar's look can swap body parts after CharacterAdded: wait for it, at most 4 s, before the joints are read)
	character:WaitForChild("Head", 5)
	if not player:HasAppearanceLoaded() then
		local loaded = false
		local conn = player.CharacterAppearanceLoaded:Connect(function()
			loaded = true
		end)
		local t0 = os.clock()
		while not loaded and os.clock() - t0 < 4 and character.Parent do
			task.wait(0.1)
		end
		conn:Disconnect()
	end
	task.wait()
	if character.Parent == nil or player.Character ~= character then
		return
	end
	local placed = ArenaCombat.placeSpawn and (ArenaCombat.placeSpawn :: any)(player, character) or false
	local f = newFighter(character, h, root, player, nil)
	local r = ArenaData.get(player)
	f.level = if r then T.level(r.xp) else 1
	character:SetAttribute("Level", f.level)
	if not placed then
		local pts = ArenaCombat.points
		-- (owner 2 Dec night) SPREAD SPAWNS: every spawn and respawn (new players and after the lesson too) takes a spot
		-- spread over the basketball court and the plaza court, away from the other fighters (ArenaWorld spreadPoints)
		local list = if pts and pts.spreadPoints and #pts.spreadPoints > 0 then pts.spreadPoints elseif pts then pts.spawnPoints else nil
		if list and #list > 0 then
			local last = lastSpawn[player]
			local clear: { CFrame } = {}
			local best, bestD = list[1], -1
			for _, cf in list do
				if cf ~= last then
					local nearest = math.huge
					for _, o in fighters do
						if o.model ~= character and o.model.Parent then
							nearest = math.min(nearest, (o.root.Position - cf.Position).Magnitude)
						end
					end
					if nearest >= T.SPAWN_CLEAR then
						table.insert(clear, cf)
					end
					if nearest > bestD then
						best, bestD = cf, nearest
					end
				end
			end
			if #clear > 0 then
				best = clear[rng:NextInteger(1, #clear)]
			end
			lastSpawn[player] = best
			character:PivotTo(best)
		elseif pts then
			local off = Vector3.new(rng:NextNumber(-8, 8), 0, rng:NextNumber(-3, 3))
			character:PivotTo(pts.spawn + off)
		end
		f.shieldUntil = now() + T.SPAWN_SHIELD
		if not blockEntered[player] then
			blockEntered[player] = true
			if f.level <= T.ROOKIE_MAX_LEVEL then
				f.rookieUntil = now() + T.ROOKIE_TIME
				player:SetAttribute("RookieEnd", workspace:GetServerTimeNow() + T.ROOKIE_TIME)
			end
		elseif (player:GetAttribute("RookieEnd") or 0) > workspace:GetServerTimeNow() then
			f.rookieUntil = now() + ((player:GetAttribute("RookieEnd") :: number) - workspace:GetServerTimeNow())
		end
	else
		f.student = true
	end
	if ArenaCombat.onSpawn then
		task.spawn(ArenaCombat.onSpawn :: any, player, character)
	end
	ArenaCombat.refreshTag(f)
	h.Died:Connect(function()
		ArenaCombat.unregister(f)
		task.delay(2, function()
			if player.Parent == Players and player.Character == character then
				player:LoadCharacter()
			end
		end)
	end)
	ArenaCombat.profile(player)
end

-- A student is let out onto the block (CLASS OVER, SKIP): a fresh body at the spawn.
function ArenaCombat.toBlock(player: Player)
	local f = ArenaCombat.ofPlayer(player)
	if f then
		f.student = false
	end
	player:LoadCharacter()
end

local function leaderstats(player: Player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local lv = Instance.new("IntValue")
	lv.Name = "Level"
	lv.Value = 1
	lv.Parent = ls
	-- (7 Dec, owner: "rank the leaderboard by level") the player list sorts by its primary stat; it showed Cash first
	if (T :: any).BOARD_BY_LEVEL then
		local primary = Instance.new("BoolValue")
		primary.Name = "IsPrimary"
		primary.Value = true
		primary.Parent = lv
	end
	local cash = Instance.new("IntValue")
	cash.Name = "Cash"
	cash.Parent = ls
	ls.Parent = player
end

------------------------------------------------------------------------------------------------
-- the clock: regen, stamina, auto-relax, the falling net

local function tick(dt: number)
	local t = now()
	local ground = (ArenaCombat.points and ArenaCombat.points.ground or 0) :: number
	for _, f in fighters do
		if not f.model.Parent then
			ArenaCombat.unregister(f)
			continue
		end
		-- (7 Dec, T.CHARGE) a charge ends when the body is hit, goes down, blocks, or is held 4 s past full
		local fca = (f :: any).chargeAt
		if fca and (f.state ~= "Ready" or f.blocking or f.stunUntil > t or t - fca > ((T :: any).CHARGE_TIME or 1) + 4) then
			(f :: any).chargeAt = nil
			f.model:SetAttribute("ChargeAt", nil)
		end
		local changed = false
		if f.state == "Ready" then
			if f.hp < T.HP and t - f.lastDamageAt >= (f.mods.regenAfter or T.REGEN_AFTER) then
				f.hp = math.min(T.HP, f.hp + T.REGEN * dt)
				changed = true
			end
			-- stamina (Phase 1 fix): one server number. The run drains here now (it used to drain only on the client,
			-- so the bar never refilled there), a held block drains and an empty one drops, and the refill starts
			-- STAMINA_DELAY s after the last spend while nothing is spending it (no run, block, move or hitstun).
			local v = f.root.AssemblyLinearVelocity
			local runningNow = f.running and Vector3.new(v.X, 0, v.Z).Magnitude > 3
			-- (8 Dec, T.RUN_STAMINA) the run has its own bar: it drains and refills that one, never the fight stamina
			local rs = (T :: any).RUN_STAMINA
			local fa = f :: any
			if rs then
				if runningNow then
					fa.run = math.max(0, fa.run - rs.drain * dt)
					fa.lastRunAt = t
					changed = true
					if fa.run <= 0 then
						f.running = false
					end
				elseif rs.lowHp and f.hp < T.HP * rs.lowHp then
					-- (owner: "the green runs out on low HP") hurt: the run bar empties and stays empty
					if fa.run > 0 then
						fa.run = math.max(0, fa.run - rs.lowDrain * dt)
						changed = true
					end
				elseif fa.run < rs.max and t - fa.lastRunAt >= rs.delay then
					fa.run = math.min(rs.max, fa.run + rs.refill * dt)
					changed = true
				end
			elseif runningNow then
				f.stamina = math.max(0, f.stamina - T.RUN_DRAIN * dt)
				f.lastStaminaUse = t
				changed = true
				if f.stamina <= 0 then
					f.running = false
				end
			end
			if f.blocking then
				f.stamina = math.max(0, f.stamina - T.BLOCK_DRAIN * (f.mods.guard or 1) * dt)
				f.lastStaminaUse = t
				changed = true
				if f.stamina <= 0 then
					f.blocking = false -- (no free endless block)
				end
			end
			-- (3 Dec) a held block that could not go up yet goes up now
			if (f :: any).wantBlock and not f.blocking and canAct(f) and f.busyUntil <= t + 0.05 and f.stamina >= T.STAMINA * ((T :: any).BLOCK_RETRY_STAMINA or 0.15) and not f.recording then
				ArenaCombat.setBlock(f, true)
			end
			local spending = (runningNow and not rs) or f.blocking or t < f.busyUntil or t < f.stunUntil
			if f.stamina < T.STAMINA and not spending and t - f.lastStaminaUse >= T.STAMINA_DELAY then
				f.stamina = math.min(T.STAMINA, f.stamina + T.STAMINA_REFILL * dt)
				changed = true
			end
			if f.squared and not f.blocking and not f.coachOf and not f.student and t - f.lastActive >= T.AUTO_RELAX and t - f.lastDamageAt >= T.AUTO_RELAX then
				ArenaCombat.setSquared(f, false)
			end
		end
		if f.root.Position.Y < ground - 30 then
			if f.player then
				respawn(f)
			elseif f.bot then
				f.root.AssemblyLinearVelocity = Vector3.zero
				local pts = ArenaCombat.points
				if pts then
					f.model:PivotTo(pts.botSpawns[1])
				end
			end
		end
		if changed then
			setAttr(f)
			if f.hp >= T.HP then
				ArenaCombat.refreshTag(f)
			end
		end
		if f.player and f.rookieUntil > 0 and f.rookieUntil <= t then
			f.rookieUntil = 0
			ArenaCombat.refreshTag(f)
		end
	end
end

function ArenaCombat.start(points: any)
	ArenaCombat.points = points
	Players.RespawnTime = 1.5
	ArenaData.ready = function(player: Player)
		ArenaCombat.profile(player)
	end
	local function joined(player: Player)
		leaderstats(player)
		funnelSession[player] = tostring(player.UserId) .. ":" .. tostring(os.time())
		-- (the start funnel only for a new player: wait for the saved record, then log Joined if the lesson is ahead)
		task.spawn(function()
			local t0 = os.clock()
			while player.Parent == Players and not ArenaData.get(player) and os.clock() - t0 < 15 do
				task.wait(0.5)
			end
			local r = ArenaData.get(player)
			if r and not r.lesson and player.Parent == Players then
				ArenaCombat.step(player, "Joined")
			end
		end)
		player.CharacterAdded:Connect(function(c)
			onCharacter(player, c)
		end)
		if player.Character then
			task.spawn(onCharacter, player, player.Character)
		end
		local joinedAt = os.clock()
		task.spawn(function()
			for _, m in { { 60, "Min1" }, { 180, "Min3" }, { 300, "Min5" }, { 600, "Min10" } } do
				task.wait(math.max(0, joinedAt + m[1] - os.clock()))
				if player.Parent ~= Players then
					return
				end
				ArenaCombat.step(player, m[2] :: string)
			end
		end)
	end
	Players.PlayerAdded:Connect(joined)
	for _, p in Players:GetPlayers() do
		task.spawn(joined, p)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastSpawn[player] = nil
		local f = ArenaCombat.ofPlayer(player)
		if f then
			-- leaving during a fight (19.5): the last hitter within 5 s gets the KO at half cash, no streak
			local by = f.lastHitBy :: Fighter?
			if by and by.player and now() - f.lastHitAt <= T.LEAVE_CREDIT and f.state == "Ready" then
				ArenaCombat.reward(by.player :: Player, math.floor((T.KO_CASH) * 0.5), T.XP_KO, "KO (" .. f.name .. " LEFT)")
			end
			ArenaCombat.unregister(f)
		end
		awarded[player] = nil
		funnel[player] = nil
		funnelSession[player] = nil
		blockEntered[player] = nil
	end)
	RunService.Stepped:Connect(function()
		local ok, err = pcall(keepAllUp)
		if not ok then
			warn("[ArenaCombat] keepUp " .. tostring(err))
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.25 then
			tick(acc)
			acc = 0
		end
	end)
end

return ArenaCombat
