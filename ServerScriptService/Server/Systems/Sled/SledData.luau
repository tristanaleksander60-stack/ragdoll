--!strict
-- Ragdoll Sled Crash's saved data, one record per player in its OWN DataStore ("SledCrash_v1", key "u<userId>"), so
-- the lab game's profile (ProgressService) is never touched or overwritten. Every read and write goes through
-- UpdateAsync with pcall and retries (owner spec 4: "gem med pcall og retry"). A record that failed to load is never
-- saved (a blank record must never replace a real one). Schema changes go through migrate().
--
--   v       schema version (1)
--   coins   earned by riding (bones, finishes); spent on sled tiers
--   tiers   { [tierId] = true } owned sled tiers; tier = the one in use
--   looks   { [lookId] = true } sled looks from the advent; look = the one in use
--   skins   { [skinId] = true } skeleton skins from the advent; skin = the one in use
--   album   { ["Part/n"] = true } every bone ever broken (the skeleton album)
--   fx      replay FX charges (product SledReplayFx, advent)
--   advent  { [door] = true } doors opened; adventDay = { [decDay] = true } days a door was opened on
--   stats   { crashes, bones, finishes, rounds, best }
--   paid    { [purchaseId] = true } products already delivered (a receipt delivered twice is ignored)

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local SledData = {}

local STORE = "SledCrash_v1"
local TRIES = 4
local VERSION = 1
local AUTOSAVE = 90

export type Record = {
	v: number,
	coins: number,
	tiers: { [string]: boolean },
	tier: string,
	looks: { [string]: boolean },
	look: string,
	skins: { [string]: boolean },
	skin: string,
	album: { [string]: boolean },
	fx: number,
	advent: { [string]: boolean },
	adventDay: { [string]: boolean },
	stats: { crashes: number, bones: number, finishes: number, rounds: number, best: number },
	paid: { [string]: boolean },
}

local records: { [Player]: Record } = {}
local loaded: { [Player]: boolean } = {}
local dirty: { [Player]: boolean } = {}
local store: DataStore? = nil
local memoryOnly = false

SledData.changed = nil :: ((Player) -> ())?

local function blank(): Record
	return {
		v = VERSION,
		coins = 0,
		tiers = { Wood = true },
		tier = "Wood",
		looks = { Plain = true },
		look = "Plain",
		skins = { Classic = true },
		skin = "Classic",
		album = {},
		fx = 0,
		advent = {},
		adventDay = {},
		stats = { crashes = 0, bones = 0, finishes = 0, rounds = 0, best = 0 },
		paid = {},
	}
end

local function num(x: any, min: number, max: number): number
	if type(x) ~= "number" or x ~= x then
		return min
	end
	return math.clamp(math.floor(x), min, max)
end

local function set(x: any): { [string]: boolean }
	local out = {}
	if type(x) == "table" then
		for k, v in x do
			if type(k) == "string" and v == true and #k <= 32 then
				out[k] = true
			end
		end
	end
	return out
end

-- Any stored shape (older versions, damaged rows) into a clean current record. Never loses a known field.
function SledData.migrate(old: any): Record
	local r = blank()
	if type(old) ~= "table" then
		return r
	end
	r.coins = num(old.coins, 0, 1e9)
	for k in set(old.tiers) do
		r.tiers[k] = true
	end
	r.tier = if type(old.tier) == "string" and r.tiers[old.tier] then old.tier else "Wood"
	for k in set(old.looks) do
		r.looks[k] = true
	end
	r.look = if type(old.look) == "string" then old.look else "Plain"
	for k in set(old.skins) do
		r.skins[k] = true
	end
	r.skin = if type(old.skin) == "string" then old.skin else "Classic"
	r.album = set(old.album)
	r.fx = num(old.fx, 0, 9999)
	r.advent = set(old.advent)
	r.adventDay = set(old.adventDay)
	r.paid = {}
	if type(old.paid) == "table" then
		for k, v in old.paid do
			if type(k) == "string" and v == true then
				r.paid[k] = true -- purchase ids already delivered (idempotent products)
			end
		end
	end
	local s = if type(old.stats) == "table" then old.stats else {}
	r.stats = { crashes = num(s.crashes, 0, 1e9), bones = num(s.bones, 0, 1e9), finishes = num(s.finishes, 0, 1e9), rounds = num(s.rounds, 0, 1e9), best = num(s.best, 0, 1e9) }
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
		warn(string.format("[SledData] try %d failed: %s", attempt, tostring(result)))
		task.wait(attempt * 1.5)
	end
	return false, nil
end

function SledData.get(player: Player): Record?
	return if loaded[player] then records[player] else nil
end

function SledData.mark(player: Player)
	dirty[player] = true
	local cb = SledData.changed
	if cb then
		task.spawn(cb, player)
	end
end

-- Applies `fn` to the loaded record and marks it for saving. False when not loaded.
function SledData.edit(player: Player, fn: (Record) -> ()): boolean
	local r = SledData.get(player)
	if not r then
		return false
	end
	fn(r)
	SledData.mark(player)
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
SledData.save = save

local function load(player: Player)
	local r: Record
	if memoryOnly or not store then
		r = blank()
	else
		local s = store :: DataStore
		local ok, stored = retry(function()
			return s:GetAsync(key(player))
		end)
		if not ok then
			warn("[SledData] could not load " .. player.UserId .. ": this visit is not saved")
			records[player] = blank()
			loaded[player] = false
			return
		end
		r = SledData.migrate(stored)
	end
	if player.Parent ~= Players then
		return
	end
	records[player] = r
	loaded[player] = true
	SledData.mark(player)
end

function SledData.isLoaded(player: Player): boolean
	return loaded[player] == true
end

function SledData.start()
	-- Studio never touches the live store (a test must not change a real player's record): memory only.
	local ok = pcall(function()
		store = DataStoreService:GetDataStore(STORE)
	end)
	memoryOnly = not ok or RunService:IsStudio()
	Players.PlayerAdded:Connect(load)
	for _, p in Players:GetPlayers() do
		task.spawn(load, p)
	end
	Players.PlayerRemoving:Connect(function(p)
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

return SledData
