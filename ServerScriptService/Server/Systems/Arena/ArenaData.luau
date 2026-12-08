--!strict
-- RAGDOLL FIGHTS' saved data (Config.ARENA): one record per player in its OWN DataStore ("RagdollFights_v1", key
-- "u<userId>"), the same safe pattern as Sled/SledData: UpdateAsync with pcall and retries, a record that failed to
-- load is never saved, Studio is memory-only (a test never touches a live record), and the lab's profile is never
-- touched (old saves are kept as they are).
--
--   cash xp kos finishers outs bestStreak belts views   numbers (views: BONE CAM total, added 1 Dec)
--   lesson        true once COACH BONES' lesson is done (or skipped)
--   gloves kofx   { [id] = true } owned; glove / fx = the one in use
--   group         true once the group reward was given
--   codes         { [CODE] = true } codes redeemed
--   advent        { [door] = true }
--   paid          { [purchaseId] = true }
--   (1 Dec, all additive with defaults) styles/style, perks/perkOn (owned / switched on), playtime (s),
--   login { day, streak } (the daily login streak), rp peakRp rWins rLosses (THE PIT, apart from xp), season
--   { id, rp, wins, losses }, tiers { [TIER] = true } (tier rewards claimed), settings { [key] = 0..130 }

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ArenaData = {}
local LADDER = (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning")) :: any).GLOVE_LADDER
local START_GLOVE: string = if LADDER then LADDER.start else "Tape" -- (8 Dec, T.GLOVE_LADDER: new players start with bare fists)

local STORE = "RagdollFights_v1"
local TRIES = 4
local AUTOSAVE = 90

export type Record = {
	v: number,
	cash: number, xp: number, kos: number, finishers: number, outs: number, bestStreak: number, belts: number, views: number,
	lesson: boolean,
	firstKo: boolean, -- (2 Dec: the FIRST FIGHT goal after the lesson is done; replaces the retired `greeted`)
	gloves: { [string]: boolean }, glove: string,
	kofx: { [string]: boolean }, fx: string,
	group: boolean,
	codes: { [string]: boolean },
	advent: { [string]: boolean },
	paid: { [string]: boolean },
	styles: { [string]: boolean }, style: string,
	perks: { [string]: boolean }, perkOn: { [string]: boolean },
	playtime: number,
	login: { day: number, streak: number },
	rp: number, peakRp: number, rWins: number, rLosses: number,
	season: { id: string, rp: number, wins: number, losses: number },
	tiers: { [string]: boolean },
	pit: { day: number, wins: number, streak: number, best: number }, -- (THE PIT GRIND) today's wins, the win streak
	starter: boolean, -- (ROBUX SHOP) the STARTER PACK was bought
	og: boolean, -- (7 Dec) the OG tag was claimed at the stand by the podium
	settings: { [string]: number },
}

local records: { [Player]: Record } = {}
local loaded: { [Player]: boolean } = {}
local dirty: { [Player]: boolean } = {}
local store: DataStore? = nil
local memoryOnly = false

ArenaData.changed = nil :: ((Player) -> ())?
ArenaData.ready = nil :: ((Player) -> ())?
ArenaData.beforeLeave = nil :: ((Player) -> ())?

local function blank(): Record
	return {
		v = 1, cash = 0, xp = 0, kos = 0, finishers = 0, outs = 0, bestStreak = 0, belts = 0, views = 0,
		lesson = false,
		firstKo = false,
		backup = false, invited = {}, -- (2 Dec) GET BACKUP shown once; the friends this player was paid for (ArenaBackup)
		gloves = { [START_GLOVE] = true }, glove = START_GLOVE,
		kofx = { Stars = true }, fx = "Stars",
		group = false, codes = {}, advent = {}, paid = {},
		styles = { Street = true }, style = "Street", perks = {}, perkOn = {}, playtime = 0,
		login = { day = 0, streak = 0 }, rp = 1000, peakRp = 1000, rWins = 0, rLosses = 0,
		season = { id = "", rp = 1000, wins = 0, losses = 0 }, tiers = {}, settings = {},
		pit = { day = 0, wins = 0, streak = 0, best = 0 },
		starter = false,
		og = false,
		offers = {}, -- (3 Dec) when each NEXT STEP card was last shown (os.time), so it does not come back every visit
	}
end

local function num(x: any, max: number): number
	if type(x) ~= "number" or x ~= x then
		return 0
	end
	return math.clamp(math.floor(x), 0, max)
end

local function set(x: any): { [string]: boolean }
	local out = {}
	if type(x) == "table" then
		for k, v in x do
			if type(k) == "string" and v == true and #k <= 40 then
				out[k] = true
			end
		end
	end
	return out
end

function ArenaData.migrate(old: any): Record
	local r = blank()
	if type(old) ~= "table" then
		return r
	end
	for _, k in { "cash", "xp", "kos", "finishers", "outs", "bestStreak", "belts", "views" } do
		(r :: any)[k] = num(old[k], 1e12)
	end
	r.lesson = old.lesson == true
	-- (an account from before the FIRST FIGHT goal with real KOs already counts as done; a saved value wins)
	r.firstKo = if old.firstKo == nil then r.kos >= 2 else old.firstKo == true
	;(r :: any).backup = old.backup == true
	;(r :: any).invited = set(old.invited)
	for k in set(old.gloves) do
		r.gloves[k] = true
	end
	r.glove = if type(old.glove) == "string" and r.gloves[old.glove] then old.glove elseif r.gloves.Tape then "Tape" else START_GLOVE
	for k in set(old.kofx) do
		r.kofx[k] = true
	end
	r.fx = if type(old.fx) == "string" and r.kofx[old.fx] then old.fx else "Stars"
	r.group = old.group == true
	r.codes = set(old.codes)
	r.advent = set(old.advent)
	r.paid = set(old.paid)
	for k in set(old.styles) do
		r.styles[k] = true
	end
	r.style = if type(old.style) == "string" and r.styles[old.style] then old.style else "Street"
	r.perks = set(old.perks)
	for k in set(old.perkOn) do
		if r.perks[k] then
			r.perkOn[k] = true
		end
	end
	r.playtime = num(old.playtime, 1e12)
	if type(old.login) == "table" then
		r.login = { day = num(old.login.day, 1e7), streak = num(old.login.streak, 1e6) }
	end
	if type(old.rp) == "number" then
		r.rp = num(old.rp, 1e6)
		r.peakRp = math.max(r.rp, num(old.peakRp, 1e6))
	end
	r.rWins = num(old.rWins, 1e9)
	r.rLosses = num(old.rLosses, 1e9)
	if type(old.season) == "table" and type(old.season.id) == "string" then
		r.season = { id = old.season.id, rp = num(old.season.rp, 1e6), wins = num(old.season.wins, 1e9), losses = num(old.season.losses, 1e9) }
	end
	r.tiers = set(old.tiers)
	r.starter = old.starter == true
	r.og = old.og == true
	if type(old.offers) == "table" then
		local n = 0
		for k, v in old.offers do
			if type(k) == "string" and #k <= 40 and type(v) == "number" and n < 40 then
				r.offers[k] = num(v, 1e10)
				n += 1
			end
		end
	end
	if type(old.pit) == "table" then
		r.pit = { day = num(old.pit.day, 1e7), wins = num(old.pit.wins, 1e6), streak = num(old.pit.streak, 1e6), best = num(old.pit.best, 1e6) }
	end
	if type(old.settings) == "table" then
		for k, v in old.settings do
			if type(k) == "string" and type(v) == "number" and #k <= 16 then
				r.settings[k] = math.clamp(math.floor(v), 0, 200)
			end
		end
	end
	return r
end

local function key(player: Player): string
	return "u" .. player.UserId
end

local function retry<T>(fn: () -> T): (boolean, T?)
	for attempt = 1, TRIES do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		warn(string.format("[ArenaData] try %d failed: %s", attempt, tostring(result)))
		task.wait(attempt * 1.5)
	end
	return false, nil
end

function ArenaData.get(player: Player): Record?
	return records[player]
end

function ArenaData.isLoaded(player: Player): boolean
	return loaded[player] == true
end

function ArenaData.edit(player: Player, fn: (Record) -> ()): boolean
	local r = records[player]
	if not r then
		return false
	end
	fn(r)
	dirty[player] = true
	local cb = ArenaData.changed
	if cb then
		task.spawn(cb, player)
	end
	return true
end

local function save(player: Player): boolean
	local r = records[player]
	if not r or not loaded[player] or memoryOnly or not store then
		return true
	end
	local s = store :: DataStore
	local ok = retry(function()
		s:UpdateAsync(key(player), function(_old: any)
			return r
		end)
		return true
	end)
	if ok then
		dirty[player] = nil
	end
	return ok
end
ArenaData.save = save

local function load(player: Player)
	local r: Record
	local good = true
	if memoryOnly or not store then
		r = blank()
	else
		local s = store :: DataStore
		local ok, stored = retry(function()
			return s:GetAsync(key(player))
		end)
		if ok then
			r = ArenaData.migrate(stored)
		else
			warn("[ArenaData] could not load " .. player.UserId .. ": this visit is not saved")
			r = blank()
			good = false
		end
	end
	if player.Parent ~= Players then
		return
	end
	records[player] = r
	loaded[player] = good
	local cb = ArenaData.ready
	if cb then
		task.spawn(cb, player)
	end
end

function ArenaData.start()
	local ok = pcall(function()
		store = DataStoreService:GetDataStore(STORE)
	end)
	memoryOnly = not ok or RunService:IsStudio()
	Players.PlayerAdded:Connect(load)
	for _, p in Players:GetPlayers() do
		task.spawn(load, p)
	end
	Players.PlayerRemoving:Connect(function(p)
		-- (THE PIT books a leaver's forfeit here, while the record still exists and before the last save)
		local before = ArenaData.beforeLeave
		if before then
			pcall(before, p)
		end
		if dirty[p] then
			save(p)
		end
		records[p] = nil
		loaded[p] = nil
		dirty[p] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE)
			for p in dirty do
				task.spawn(save, p)
			end
		end
	end)
	game:BindToClose(function()
		local left = 0
		for p in dirty do
			left += 1
			task.spawn(function()
				save(p)
				left -= 1
			end)
		end
		local t = os.clock()
		while left > 0 and os.clock() - t < 25 do
			task.wait(0.2)
		end
	end)
end

return ArenaData
