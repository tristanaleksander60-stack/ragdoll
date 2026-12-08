--!strict
-- THE PIT (master spec phase 10): ranked fights, apart from the street. Career XP and levels are never touched here;
-- a ranked result changes only rp / peakRp / rWins / rLosses / season / tiers in the record (ArenaData, additive).
--   Queue (PitQueue "1"/"2"/"3" = 1v1/2v2/3v3, "info" = the window's data; PitLeave): when 2 x mode players wait, a
--   match forms; the teams are balanced by RP (snake draft). The players vote the arena (PitVote "1".."3": THE
--   CELLAR, THE CAGE, THE ROOF) for PIT_VOTE s; the most votes wins (a tie is drawn at random).
--   Best of PIT_ROUNDS: a round ends when one side is all OUT, or after PIT_ROUND_TIME s (more HP left wins; equal =
--   no point). Between rounds everyone stands up full and goes back to their corner. The first to a majority wins.
--   RP: Elo-like on the team averages (PIT_K); the same opponents again within PIT_REPEAT_WINDOW s give
--   x PIT_REPEAT_FACTOR per repeat (anti-boosting). Win cash PIT_WIN_CASH. A new tier the first time pays its
--   PIT_TIERS cash once (rec.tiers). A match books its result once (match.done). Leaving or PitLeave mid-match is a
--   loss for that player; a side with nobody left loses the match.
--   Rules in a match (ArenaPit.blocks, chained into ArenaCombat.extraBlock): only the two sides of the same match hit
--   each other, never a teammate, never before the round starts, no finish on an OUT body, nobody from outside.
--   KING OF THE PIT: the season's top 10 by RP (OrderedDataStore PIT_STORE .. season). A new season (T.season()) gives
--   last season's tier cash / 2 once, on the first join after it.
--   THE PIT GRIND (2 Dec, owner: "make THE PIT much better in every way, something people grind"):
--   CHALLENGERS: alone in the 1v1 queue for PIT_BOT_WAIT s = a challenger bot near your RP (its level follows the RP;
--   PIT_BOT_RP x the RP, PIT_BOT_CASH a win); it fights only you, only while the round is on, and goes after the match.
--   WIN STREAK (saved, rec.pit.streak): + PIT_STREAK_CASH x streak and + PIT_STREAK_RP RP per win in a row.
--   DAILY: the first PIT_DAILY_WINS wins a day pay PIT_DAILY_MULT x. PLAY AGAIN: queueing while your match is over is
--   allowed (the result card's button), so the next fight starts from the arena.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaCombat = require(script.Parent:WaitForChild("ArenaCombat"))
local ArenaData = require(script.Parent:WaitForChild("ArenaData"))
local ArenaWorld = require(script.Parent:WaitForChild("ArenaWorld"))
local ArenaBots = require(script.Parent:WaitForChild("ArenaBots"))

local ArenaPit = {}

type Fighter = ArenaCombat.Fighter
type Match = {
	id: number,
	mode: number,
	teams: { { Player } },
	team: { [Player]: number },
	votes: { [Player]: number },
	arena: number,
	phase: string, -- "vote" | "round" | "pause" | "done"
	round: number,
	score: { number },
	out: { [Player]: boolean },
	roundEnds: number,
	done: boolean,
	left: { [Player]: boolean },
	bot: Fighter?, -- (CHALLENGER) side 2 is this bot
	botDef: any,
	botRp: number,
	botOut: boolean,
}

local queues: { [number]: { Player } } = { {}, {}, {} }
local matchOf: { [Player]: Match } = {}
local history: { [string]: { number } } = {} -- "uidA_uidB" -> match end times (anti-boosting)
local arenas: { { spawns: { { CFrame } }, center: Vector3 } } = {}
local board: { { name: string, rp: number } } = {}
local boardStore: OrderedDataStore? = nil
local nextId = 0
local queuedAt: { [Player]: number } = {}
local rng = Random.new()

local function now(): number
	return os.clock()
end

local function toast(p: Player, text: string, color: string?, big: boolean?)
	ArenaCombat.send(p, "Toast", { text = text, color = color or "9AA0AA", big = big })
end

local function all(m: Match): { Player }
	local out = {}
	for _, team in m.teams do
		for _, p in team do
			if not m.left[p] and p.Parent == Players then
				table.insert(out, p)
			end
		end
	end
	return out
end

local function tell(m: Match, kind: string, arg: any)
	for _, p in all(m) do
		ArenaCombat.send(p, kind, arg)
	end
end

------------------------------------------------------------------------------------------------
-- the three arenas (built once, far from the block, anchored, never saved)

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, transparency: number?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Transparency = transparency or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function buildArenas(origin: Vector3)
	local folder = Instance.new("Model")
	folder.Name = "ThePit"
	folder.Parent = workspace
	local looks = {
		{ name = "THE CELLAR", floor = Color3.fromRGB(70, 60, 52), floorMat = Enum.Material.Concrete, wall = Color3.fromRGB(96, 52, 40), wallMat = Enum.Material.Brick, light = Color3.fromRGB(255, 190, 120) },
		{ name = "THE CAGE", floor = Color3.fromRGB(52, 56, 64), floorMat = Enum.Material.DiamondPlate, wall = Color3.fromRGB(160, 165, 170), wallMat = Enum.Material.ForceField, light = Color3.fromRGB(200, 230, 255) },
		{ name = "THE ROOF", floor = Color3.fromRGB(88, 92, 100), floorMat = Enum.Material.Asphalt, wall = Color3.fromRGB(60, 64, 72), wallMat = Enum.Material.Metal, light = Color3.fromRGB(255, 120, 200) },
	}
	for i, look in looks do
		local m = Instance.new("Model")
		m.Name = look.name
		m.Parent = folder
		local c = origin + Vector3.new((i - 2) * 160, 0, 0)
		local size = 68
		part(m, Vector3.new(size, 2, size), CFrame.new(c - Vector3.new(0, 1, 0)), look.floor, look.floorMat)
		-- the walls (the roof's are low rails with an open sky; the cage's are see-through mesh)
		local h = if i == 3 then 4 else 16
		for _, s in { Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) } do
			local wsize = if s.X ~= 0 then Vector3.new(2, h, size) else Vector3.new(size, h, 2)
			local w = part(m, wsize, CFrame.new(c + s * (size / 2 + 1) + Vector3.new(0, h / 2, 0)), look.wall, look.wallMat, if i == 2 then 0.35 else 0)
			if i == 3 then
				-- (an invisible high fence so nobody falls off the roof)
				part(m, Vector3.new(wsize.X, 30, wsize.Z), w.CFrame + Vector3.new(0, 15 + h / 2, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1)
			end
		end
		if i ~= 3 then
			part(m, Vector3.new(size + 4, 2, size + 4), CFrame.new(c + Vector3.new(0, h + 1, 0)), look.wall, look.wallMat, if i == 2 then 0.5 else 0)
		end
		-- the approved assets: THE CAGE gets the Boxing Ring's main ring, THE CELLAR hanging chains, THE ROOF stands on
		-- the Brownstone; the painted ring mark is the fallback
		local dressed = false
		if i == 2 then
			dressed = ArenaWorld.asset("Ring", m, CFrame.new(c), 62, false, "Main Ring") ~= nil
		elseif i == 1 then
			for k = 1, 6 do
				local a = k / 6 * math.pi * 2
				-- (the chain model lies along Z: stood on end, 9 studs long, hanging from the ceiling)
				local chain = ArenaWorld.asset("ChainLink", m, CFrame.new(c + Vector3.new(math.cos(a) * 26, 0, math.sin(a) * 26)), 9, false, nil, false)
				if chain then
					chain:PivotTo(chain:GetPivot() * CFrame.Angles(math.rad(90), 0, 0))
					-- (the box is measured in the turned pivot's frame: the long side is now the vertical one)
					local bcf, bsize = chain:GetBoundingBox()
					chain:PivotTo(chain:GetPivot() + Vector3.new(0, (c.Y + h) - (bcf.Position.Y + math.max(bsize.X, bsize.Y, bsize.Z) / 2), 0))
				end
			end
			ArenaWorld.asset("Bag", m, CFrame.new(c + Vector3.new(28, 0, 28)), 11, true)
		elseif i == 3 then
			local b = ArenaWorld.asset("Brownstone", m, CFrame.new(c - Vector3.new(0, 60, 0)), 58, true)
			if b then
				-- (the building's roof just under the arena floor)
				local bcf, bsize = b:GetBoundingBox()
				b:PivotTo(b:GetPivot() + Vector3.new(0, (c.Y - 2) - (bcf.Position.Y + bsize.Y / 2), 0))
			end
			ArenaWorld.asset("Lamp", m, CFrame.new(c + Vector3.new(-30, 0, -30)), 14, true)
			ArenaWorld.asset("Lights", m, CFrame.new(c + Vector3.new(30, 0, 30)), 16, true, nil, false)
		end
		if not dressed then
			local ring = part(m, Vector3.new(0.12, 30, 30), CFrame.new(c + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, 0, math.rad(90)), T.RED, Enum.Material.SmoothPlastic)
			ring.Shape = Enum.PartType.Cylinder
			ring.CanCollide = false
		end
		local lamp = part(m, Vector3.new(1, 1, 1), CFrame.new(c + Vector3.new(0, h - 1, 0)), look.light, Enum.Material.Neon, 1)
		lamp.CanCollide = false
		local light = Instance.new("PointLight")
		light.Color = look.light
		light.Range = 60
		light.Brightness = 2
		light.Parent = lamp
		-- the sign over the arena
		local sign = Instance.new("BillboardGui")
		sign.Size = UDim2.fromScale(24, 4)
		sign.StudsOffset = Vector3.new(0, h - 4, 0)
		sign.MaxDistance = 120
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.FredokaOne
		l.TextScaled = true
		l.TextColor3 = T.GOLD
		l.TextStrokeTransparency = 0
		l.Text = look.name
		l.Parent = sign
		sign.Parent = lamp
		-- corners: side 1 on -Z, side 2 on +Z, three places each
		local spawns = { {}, {} }
		for side = 1, 2 do
			local z = if side == 1 then -18 else 18
			for k = 1, 3 do
				-- (stand on whatever floor is there: the ring's canvas sits higher than the arena floor)
				local probe = c + Vector3.new((k - 2) * 7, 0, z)
				local rp = RaycastParams.new()
				rp.FilterType = Enum.RaycastFilterType.Include
				rp.FilterDescendantsInstances = { m }
				local hit = workspace:Raycast(probe + Vector3.new(0, h - 3, 0), Vector3.new(0, -(h + 2), 0), rp)
				local at = Vector3.new(probe.X, (if hit then hit.Position.Y else c.Y) + 3, probe.Z)
				table.insert(spawns[side], CFrame.lookAt(at, Vector3.new(c.X, at.Y, c.Z)))
			end
		end
		arenas[i] = { spawns = spawns, center = c }
	end
end

------------------------------------------------------------------------------------------------
-- RP and the board

local function season(rec: any)
	local id = T.season()
	if rec.season.id ~= id then
		rec.season = { id = id, rp = rec.rp, wins = 0, losses = 0 }
	end
end

local function pairKey(a: Player, b: Player): string
	return if a.UserId < b.UserId then a.UserId .. "_" .. b.UserId else b.UserId .. "_" .. a.UserId
end

local function repeatFactor(m: Match): number
	local t = now()
	local worst = 0
	for _, a in m.teams[1] do
		for _, b in m.teams[2] do
			local keep = {}
			for _, at in history[pairKey(a, b)] or {} do
				if t - at < T.PIT_REPEAT_WINDOW then
					table.insert(keep, at)
				end
			end
			history[pairKey(a, b)] = keep
			worst = math.max(worst, #keep)
		end
	end
	return T.PIT_REPEAT_FACTOR ^ worst
end

local function avgRp(team: { Player }): number
	local sum, n = 0, 0
	for _, p in team do
		local r = ArenaData.get(p)
		if r then
			sum += r.rp
			n += 1
		end
	end
	return if n > 0 then sum / n else T.PIT_START_RP
end

local function sideRp(m: Match, side: number): number
	if side == 2 and m.botDef then
		return m.botRp
	end
	return avgRp(m.teams[side])
end

local function today(): number
	return math.floor(os.time() / 86400)
end

local function writeBoard(p: Player, rp: number)
	local s = boardStore
	if not s or RunService:IsStudio() then
		return
	end
	task.spawn(function()
		pcall(function()
			(s :: OrderedDataStore):SetAsync(tostring(p.UserId), math.floor(rp))
		end)
	end)
end

-- One player's result (once per match): RP, the record, tier rewards, cash.
local function book(m: Match, p: Player, won: boolean, delta: number, draw: boolean?)
	local r = ArenaData.get(p)
	if not r then
		return
	end
	local newTiers = {}
	local newRp = 0
	local prevRp = r.rp
	local streak, best, dailyN = 0, 0, 0
	ArenaData.edit(p, function(rec)
		season(rec)
		-- (THE PIT GRIND) today's wins and the win streak
		local pit = rec.pit
		local day = today()
		if pit.day ~= day then
			pit.day = day
			pit.wins = 0
		end
		if won then
			pit.streak += 1
			pit.best = math.max(pit.best, pit.streak)
			pit.wins += 1
			dailyN = pit.wins
			delta += math.min(pit.streak - 1, T.PIT_STREAK_CAP) * T.PIT_STREAK_RP
		elseif not draw then
			pit.streak = 0
		end
		streak, best = pit.streak, pit.best
		rec.rp = math.max(0, rec.rp + delta)
		rec.peakRp = math.max(rec.peakRp, rec.rp)
		rec.season.rp = rec.rp
		if won then
			rec.rWins += 1
			rec.season.wins += 1
		else
			rec.rLosses += 1
			rec.season.losses += 1
		end
		for _, tier in T.PIT_TIERS do
			if rec.rp >= tier.min and tier.cash > 0 and not rec.tiers[tier.name] then
				rec.tiers[tier.name] = true
				table.insert(newTiers, tier)
			end
		end
		newRp = rec.rp
	end)
	local cash = 0
	local daily = won and dailyN <= T.PIT_DAILY_WINS
	if won then
		cash = (if m.botDef then T.PIT_BOT_CASH else T.PIT_WIN_CASH) + T.PIT_STREAK_CASH * (math.min(streak, T.PIT_STREAK_CAP) - 1)
		if daily then
			cash *= T.PIT_DAILY_MULT
		end
		ArenaCombat.reward(p, cash, 0, if daily then "PIT WIN x" .. T.PIT_DAILY_MULT else "PIT WIN")
	end
	for _, tier in newTiers do
		ArenaCombat.reward(p, tier.cash, 0, "NEW RANK: " .. tier.name)
		toast(p, "NEW PIT RANK: " .. tier.name .. "!", "FFC83D", true)
	end
	ArenaCombat.profile(p)
	writeBoard(p, newRp)
	ArenaCombat.send(p, "PitResult", {
		won = won, draw = draw == true, delta = delta, rp = newRp, prevRp = prevRp, tier = T.tier(newRp), score = m.score, team = m.team[p],
		cash = cash, streak = streak, best = best, daily = if daily then dailyN else nil, vsBot = m.botDef ~= nil, mode = m.mode,
	})
end

------------------------------------------------------------------------------------------------
-- a match

local function fighterOf(p: Player): Fighter?
	return ArenaCombat.ofPlayer(p)
end

-- (2 Dec playtest fix: botIn sat below place and placeBot, so both called nil and every CHALLENGER match died)
local function botIn(m: Match): boolean
	local b = m.bot
	return b ~= nil and ArenaCombat.fighters[b.id] == b
end

local function place(m: Match, p: Player, slot: number)
	local f = fighterOf(p)
	local a = arenas[m.arena]
	if not f or not a then
		return
	end
	local side = m.team[p]
	local cf = a.spawns[side][((slot - 1) % 3) + 1]
	f.pit = m
	if f.state ~= "Ready" then
		ArenaCombat.getUp(f, T.HP, 0)
	end
	f.hp = T.HP
	f.stamina = T.STAMINA
	if (T :: any).RUN_STAMINA then
		(f :: any).run = (T :: any).RUN_STAMINA.max
	end
	f.root.AssemblyLinearVelocity = Vector3.zero
	f.model:PivotTo(cf)
	f.iframesUntil = 0
	f.shieldUntil = 0
	f.rookieUntil = 0
	ArenaCombat.setSquared(f, true)
	-- (2 Dec playtest fix: botIn is declared further down, so this called nil and every CHALLENGER match died here)
	local b = m.bot
	if b and b.model.Parent and b.bot then
		(b.bot :: any).pitFor = f -- (a new body of yours after a fall)
	end
end

-- the CHALLENGER into its corner (side 2, the middle place)
local function placeBot(m: Match)
	local f = m.bot
	local a = arenas[m.arena]
	if not f or not a or not botIn(m) then
		return
	end
	local cf = a.spawns[2][2]
	f.pit = m
	if f.state ~= "Ready" then
		ArenaCombat.getUp(f, T.HP, 0)
	end
	f.hp = T.HP
	f.stamina = T.STAMINA
	if (T :: any).RUN_STAMINA then
		(f :: any).run = (T :: any).RUN_STAMINA.max
	end
	f.root.AssemblyLinearVelocity = Vector3.zero
	f.model:PivotTo(cf)
	f.iframesUntil = 0
	f.shieldUntil = 0
	local b = f.bot :: any
	b.home = cf
	b.aggro = nil
	ArenaCombat.setSquared(f, true)
end

-- a challenger near this player's RP: the bot crew's look nearest its level, the level from the RP
local function pickChallenger(p: Player): (any, number)
	local r = ArenaData.get(p)
	local rp = math.max(0, (if r then r.rp else T.PIT_START_RP) + rng:NextInteger(-T.PIT_BOT_SPREAD, T.PIT_BOT_SPREAD))
	local level = math.clamp(math.floor((rp - 900) / 45 + 0.5), 1, 15)
	local base, bestD = nil, math.huge
	for _, d in T.BOTS do
		if d.patrol and d.name ~= "THE DOC" then
			local dd = math.abs(d.level - level) + rng:NextNumber(0, 1.5)
			if dd < bestD then
				base, bestD = d, dd
			end
		end
	end
	local def = table.clone(base or T.BOTS[1])
	def.level = level
	def.patrol = nil
	def.zone = nil
	return def, rp
end

local function placeAll(m: Match)
	for _, team in m.teams do
		for slot, p in team do
			if not m.left[p] and p.Parent == Players then
				place(m, p, slot)
			end
		end
	end
end

local function sideAlive(m: Match, side: number): number
	if side == 2 and m.botDef then
		return if botIn(m) and not m.botOut then 1 else 0
	end
	local n = 0
	for _, p in m.teams[side] do
		if not m.left[p] and p.Parent == Players and not m.out[p] then
			n += 1
		end
	end
	return n
end

local function sideHp(m: Match, side: number): number
	if side == 2 and m.botDef then
		return if botIn(m) and not m.botOut then (m.bot :: Fighter).hp else 0
	end
	local hp = 0
	for _, p in m.teams[side] do
		local f = fighterOf(p)
		if f and not m.left[p] and not m.out[p] then
			hp += f.hp
		end
	end
	return hp
end

local function leaveMatch(p: Player)
	local m = matchOf[p]
	matchOf[p] = nil
	local f = fighterOf(p)
	if f and f.pit then
		f.pit = nil
	end
	if not m then
		return
	end
	if p.Parent == Players then
		ArenaCombat.send(p, "PitEnd", {})
		-- back to the block: a fresh body at the spawn
		if f then
			ArenaCombat.respawn(f)
		end
	end
end

local finishMatch: (m: Match, winner: number) -> ()

local function nextRound(m: Match)
	if m.done then
		return
	end
	local need = math.floor(T.PIT_ROUNDS / 2) + 1
	if m.score[1] >= need or m.score[2] >= need or m.round >= T.PIT_ROUNDS + 2 then
		finishMatch(m, if m.score[1] > m.score[2] then 1 elseif m.score[2] > m.score[1] then 2 else 0)
		return
	end
	m.round += 1
	m.phase = "pause"
	m.out = {}
	m.botOut = false
	placeAll(m)
	placeBot(m)
	local pause = if m.botDef and m.round == 1 then 1.5 else 3 -- (a challenger: the first bell comes sooner)
	tell(m, "PitRound", { round = m.round, score = m.score, arena = T.PIT_ARENAS[m.arena], t = pause })
	task.delay(pause, function()
		if m.done then
			return
		end
		m.phase = "round"
		m.roundEnds = now() + T.PIT_ROUND_TIME
		tell(m, "PitFight", { round = m.round, t = T.PIT_ROUND_TIME })
	end)
end

local function endRound(m: Match, winner: number)
	if m.phase ~= "round" or m.done then
		return
	end
	m.phase = "pause"
	if winner > 0 then
		m.score[winner] += 1
	end
	tell(m, "PitRoundEnd", { winner = winner, score = m.score, round = m.round })
	task.delay(3, nextRound, m)
end

function finishMatch(m: Match, winner: number)
	if m.done then
		return
	end
	m.done = true
	m.phase = "done"
	-- RP for both sides from the team averages; a draw changes nothing but the record of play
	local factor = if m.botDef then T.PIT_BOT_RP else repeatFactor(m)
	local avg = { sideRp(m, 1), sideRp(m, 2) }
	for side = 1, 2 do
		local other = 3 - side
		local expected = 1 / (1 + 10 ^ ((avg[other] - avg[side]) / 400))
		local score = if winner == side then 1 elseif winner == 0 then 0.5 else 0
		local delta = math.floor(T.PIT_K * (score - expected) * factor + 0.5)
		if winner == side then
			delta = math.max(1, delta)
		end
		for _, p in m.teams[side] do
			if not m.left[p] and p.Parent == Players then
				book(m, p, winner == side, delta, winner == 0)
			end
		end
	end
	local t = now()
	for _, a in m.teams[1] do
		for _, b in m.teams[2] do
			local k = pairKey(a, b)
			history[k] = history[k] or {}
			table.insert(history[k], t)
		end
	end
	task.delay(4, function()
		for _, p in all(m) do
			if matchOf[p] == m then
				leaveMatch(p)
			end
		end
		if botIn(m) then
			ArenaCombat.respawn(m.bot :: Fighter) -- (a challenger leaves with its match)
		end
	end)
end

-- A player quits the match (PitLeave or left the game): a loss for them, booked once.
local function forfeit(p: Player)
	local m = matchOf[p]
	if not m or m.done or m.left[p] then
		return
	end
	m.left[p] = true
	local side = m.team[p]
	local avg = { sideRp(m, 1), sideRp(m, 2) }
	local expected = 1 / (1 + 10 ^ ((avg[3 - side] - avg[side]) / 400))
	local k = if m.botDef then T.PIT_K * T.PIT_BOT_RP else T.PIT_K
	book(m, p, false, math.min(-1, math.floor(-k * expected + 0.5)))
	tell(m, "Toast", { text = string.upper(p.DisplayName) .. " LEFT THE MATCH", color = "9AA0AA" })
	local stillIn = 0
	for _, q in m.teams[side] do
		if not m.left[q] and q.Parent == Players then
			stillIn += 1
		end
	end
	if stillIn == 0 then
		finishMatch(m, 3 - side)
	elseif m.phase == "round" and sideAlive(m, side) == 0 then
		endRound(m, 3 - side)
	end
end

local function startMatch(mode: number, players: { Player }, challenger: boolean?)
	-- the teams: sorted by RP, a snake draft (1,2,2,1,1,2)
	table.sort(players, function(a, b)
		local ra, rb = ArenaData.get(a), ArenaData.get(b)
		return (if ra then ra.rp else 0) > (if rb then rb.rp else 0)
	end)
	nextId += 1
	local m: Match = {
		id = nextId, mode = mode, teams = { {}, {} }, team = {}, votes = {}, arena = 1, phase = "vote", round = 0,
		score = { 0, 0 }, out = {}, roundEnds = 0, done = false, left = {}, bot = nil, botDef = nil, botRp = 0, botOut = false,
	}
	if challenger then
		m.botDef, m.botRp = pickChallenger(players[1])
	end
	local order = { 1, 2, 2, 1, 1, 2 }
	for i, p in players do
		local side = order[i] or (if i % 2 == 1 then 1 else 2)
		table.insert(m.teams[side], p)
		m.team[p] = side
		matchOf[p] = m
	end
	local roster = { {}, {} }
	for side, team in m.teams do
		for _, p in team do
			local r = ArenaData.get(p)
			table.insert(roster[side], { name = p.DisplayName, rp = if r then r.rp else T.PIT_START_RP, tier = if r then T.tier(r.rp) else "STREET" })
		end
	end
	if m.botDef then
		table.insert(roster[2], { name = tostring(m.botDef.tag or m.botDef.name), rp = m.botRp, tier = T.tier(m.botRp), level = m.botDef.level, bot = true })
	end
	for _, p in players do
		ArenaCombat.send(p, "PitVote", { arenas = T.PIT_ARENAS, t = if m.botDef then 0 else T.PIT_VOTE, roster = roster, team = m.team[p], mode = mode, vsBot = m.botDef ~= nil })
	end
	-- (2 Dec, owner: "the fight starts at once with a bot in THE PIT") a challenger match has no vote: a random arena
	task.delay(if m.botDef then 0 else T.PIT_VOTE, function()
		if m.done then
			return
		end
		local count = { 0, 0, 0 }
		for _, v in m.votes do
			count[v] += 1
		end
		local best, bestN, ties = 1, -1, {}
		for i, n in count do
			if n > bestN then
				best, bestN, ties = i, n, { i }
			elseif n == bestN then
				table.insert(ties, i)
			end
		end
		m.arena = if #ties > 1 then ties[math.random(1, #ties)] else best
		-- the CHALLENGER steps in, in its corner of the chosen arena
		if m.botDef and arenas[m.arena] then
			local me = fighterOf(m.teams[1][1])
			m.bot = ArenaBots.spawnBot(m.botDef, arenas[m.arena].spawns[2][2], { pitFor = me })
			if not m.bot then
				finishMatch(m, 0)
				return
			end
		end
		-- a side that left during the vote loses at once
		for side = 1, 2 do
			if sideAlive(m, side) == 0 then
				finishMatch(m, 3 - side)
				return
			end
		end
		nextRound(m)
	end)
end

local function tryMatch(mode: number)
	local q = queues[mode]
	local keep = {}
	for _, p in q do
		if p.Parent == Players and (not matchOf[p] or matchOf[p].done) then
			table.insert(keep, p)
		end
	end
	queues[mode] = keep
	while #queues[mode] >= mode * 2 do
		local players = {}
		for _ = 1, mode * 2 do
			table.insert(players, table.remove(queues[mode], 1) :: Player)
		end
		startMatch(mode, players)
	end
end

local function unqueue(p: Player): boolean
	queuedAt[p] = nil
	for _, q in queues do
		local i = table.find(q, p)
		if i then
			table.remove(q, i)
			return true
		end
	end
	return false
end

------------------------------------------------------------------------------------------------
-- hooks and intents

-- the rules inside a match: "" = the hit is allowed
function ArenaPit.blocks(att: Fighter, vic: Fighter): string
	local ma, mv = att.pit, vic.pit
	if ma == nil and mv == nil then
		return ""
	end
	if ma ~= mv then
		return "PIT"
	end
	local m = ma :: Match
	if m.phase ~= "round" then
		return "WAIT"
	end
	if att.player and vic.player and m.team[att.player :: Player] == m.team[vic.player :: Player] then
		return "TEAM"
	end
	if vic.state ~= "Ready" then
		return "PIT" -- (no finish in THE PIT)
	end
	return ""
end

function ArenaPit.onKO(_att: Fighter?, vic: Fighter)
	local m = vic.pit :: Match?
	local p = vic.player
	if m and m.phase == "round" and m.bot == vic then
		m.botOut = true -- (the CHALLENGER is down: the round is yours)
		endRound(m, 1)
		return
	end
	if not m or not p or m.phase ~= "round" then
		return
	end
	m.out[p :: Player] = true
	local side = m.team[p :: Player]
	if side and sideAlive(m, side) == 0 then
		endRound(m, 3 - side)
	end
end

-- a fresh body (died, fell) of a player in a match goes back into the arena (OUT for the rest of the round)
function ArenaPit.onSpawn(player: Player, _character: Model)
	local m = matchOf[player]
	if not m or m.done then
		return
	end
	local slot = table.find(m.teams[m.team[player]], player) or 1
	place(m, player, slot)
	if m.phase == "round" then
		m.out[player] = true
		local side = m.team[player]
		if sideAlive(m, side) == 0 then
			endRound(m, 3 - side)
		end
	end
end

function ArenaPit.inMatch(p: Player): boolean
	return matchOf[p] ~= nil
end

local function info(p: Player)
	local r = ArenaData.get(p)
	local sizes = {}
	for mode, q in queues do
		sizes[mode] = #q
	end
	local queued = 0
	for mode, q in queues do
		if table.find(q, p) then
			queued = mode
		end
	end
	ArenaCombat.send(p, "PitInfo", {
		rp = if r then r.rp else T.PIT_START_RP, peak = if r then r.peakRp else T.PIT_START_RP,
		tier = if r then T.tier(r.rp) else "STREET", peakTier = if r then T.tier(r.peakRp) else "STREET",
		wins = if r then r.rWins else 0, losses = if r then r.rLosses else 0,
		seasonId = T.season(), sWins = if r then r.season.wins else 0, sLosses = if r then r.season.losses else 0,
		queued = queued, sizes = sizes, board = board, tiers = T.PIT_TIERS, inMatch = matchOf[p] ~= nil and not matchOf[p].done,
		streak = if r then r.pit.streak else 0, best = if r then r.pit.best else 0,
		dailyLeft = if r then (if r.pit.day == today() then math.max(0, T.PIT_DAILY_WINS - r.pit.wins) else T.PIT_DAILY_WINS) else T.PIT_DAILY_WINS,
		botWait = T.PIT_BOT_WAIT, waitedFor = if queuedAt[p] then math.floor(now() - (queuedAt[p] :: number)) else 0,
	})
end

function ArenaPit.queue(p: Player, word: any)
	if word == "info" then
		info(p)
		return
	end
	local mode = type(word) == "string" and (T.PIT_MODES :: any)[word] or nil
	local f = fighterOf(p)
	local cur = matchOf[p]
	if not mode or (cur and not cur.done) then
		return
	end
	-- (PLAY AGAIN: from a finished match you may be down; the next match stands you up)
	if not f or f.student or f.recording or (f.state ~= "Ready" and not cur) then
		toast(p, "NOT NOW")
		return
	end
	if not ArenaData.isLoaded(p) and not RunService:IsStudio() then
		toast(p, "YOUR DATA IS NOT LOADED: NO RANKED NOW")
		return
	end
	unqueue(p)
	table.insert(queues[mode], p)
	queuedAt[p] = now()
	tryMatch(mode)
	-- (2 Dec, owner: "the fight starts at once with a bot") nobody to fight in the 1v1 queue: a CHALLENGER right now
	local i = if mode == 1 and T.PIT_BOT_WAIT <= 0 then table.find(queues[1], p) else nil
	if i then
		table.remove(queues[1], i)
		queuedAt[p] = nil
		toast(p, "A CHALLENGER STEPS IN!", "4FE3FF")
		startMatch(1, { p }, true)
	else
		toast(p, if mode == 1 then "SEARCHING 1v1 - A CHALLENGER IN " .. T.PIT_BOT_WAIT .. "s" else "IN THE QUEUE: " .. mode .. "v" .. mode, "4FE3FF")
	end
	info(p)
end

function ArenaPit.leave(p: Player)
	if unqueue(p) then
		toast(p, "LEFT THE QUEUE")
		info(p)
		return
	end
	if matchOf[p] then
		forfeit(p)
		leaveMatch(p)
	end
end

function ArenaPit.vote(p: Player, word: any)
	local m = matchOf[p]
	local i = tonumber(word)
	if m and m.phase == "vote" and i and i >= 1 and i <= #T.PIT_ARENAS and i % 1 == 0 then
		m.votes[p] = i
		local c = { 0, 0, 0 }
		for _, v in m.votes do
			c[v] += 1
		end
		tell(m, "PitVotes", { votes = c })
	end
end

-- the first join in a new season: last season's tier cash / 2, once
function ArenaPit.onReady(p: Player)
	local r = ArenaData.get(p)
	if not r then
		return
	end
	local id = T.season()
	if r.season.id ~= "" and r.season.id ~= id and (r.season.wins + r.season.losses) > 0 then
		local tierName = T.tier(r.season.rp)
		local cash = 0
		for _, tier in T.PIT_TIERS do
			if tier.name == tierName then
				cash = math.floor(tier.cash / 2)
			end
		end
		ArenaData.edit(p, function(rec)
			season(rec)
		end)
		if cash > 0 then
			ArenaCombat.reward(p, cash, 0, "SEASON REWARD")
			toast(p, "LAST SEASON: " .. tierName .. "! +$" .. cash, "FFC83D", true)
		end
	end
end

function ArenaPit.start(extra: { [string]: (Player, any) -> () }, origin: Vector3)
	buildArenas(origin)
	extra.PitQueue = ArenaPit.queue
	extra.PitLeave = function(p)
		ArenaPit.leave(p)
	end
	extra.PitVote = ArenaPit.vote
	pcall(function()
		boardStore = DataStoreService:GetOrderedDataStore(T.PIT_STORE .. T.season())
	end)
	local prev = ArenaData.beforeLeave
	ArenaData.beforeLeave = function(p)
		if prev then
			prev(p)
		end
		unqueue(p)
		forfeit(p)
		matchOf[p] = nil
	end
	-- round clocks
	task.spawn(function()
		while true do
			task.wait(0.5)
			local seen: { [Match]: boolean } = {}
			for _, m in matchOf do
				if not seen[m] then
					seen[m] = true
					if m.phase == "round" and now() >= m.roundEnds then
						local a, b = sideHp(m, 1), sideHp(m, 2)
						endRound(m, if a > b then 1 elseif b > a then 2 else 0)
					end
				end
			end
			-- (THE PIT GRIND) a challenger vanished mid-match (fell out of the world): the player takes it
			for m in seen do
				if m.botDef and m.bot and not m.done and not botIn(m) then
					finishMatch(m, 1)
				end
			end
			-- CHALLENGERS: alone in the 1v1 queue for PIT_BOT_WAIT s = a challenger match
			local q1 = queues[1]
			for i = #q1, 1, -1 do
				local p = q1[i]
				local at = queuedAt[p]
				if p.Parent == Players and (not matchOf[p] or matchOf[p].done) and at and now() - at >= T.PIT_BOT_WAIT then
					table.remove(q1, i)
					queuedAt[p] = nil
					startMatch(1, { p }, true)
				end
			end
			-- (2 Dec, owner: a "(!)" on THE PIT when someone searches for a fight) how many wait, all modes; the
			-- client badges THE PIT when anyone but itself waits
			local waiting = 0
			for _, q in queues do
				for _, p in q do
					if p.Parent == Players and (not matchOf[p] or matchOf[p].done) then
						waiting += 1
					end
				end
			end
			if ReplicatedStorage:GetAttribute("PitWaiting") ~= waiting then
				ReplicatedStorage:SetAttribute("PitWaiting", waiting)
			end
		end
	end)
	-- KING OF THE PIT: the season's top 10
	task.spawn(function()
		while true do
			local s = boardStore
			if s and not RunService:IsStudio() then
				pcall(function()
					local page = (s :: OrderedDataStore):GetSortedAsync(false, 10):GetCurrentPage()
					local list = {}
					for _, e in page do
						local name = tostring(e.key)
						pcall(function()
							name = Players:GetNameFromUserIdAsync(tonumber(e.key) :: number)
						end)
						table.insert(list, { name = name, rp = e.value })
					end
					board = list
				end)
			end
			task.wait(T.BOARD_REFRESH)
		end
	end)
end

return ArenaPit
