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

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ArenaData = {}

local STORE = "RagdollFights_v1"
local TRIES = 4
local AUTOSAVE = 90

export type Record = {
	v: number,
	cash: number, xp: number, kos: number, finishers: number, outs: number, bestStreak: number, belts: number, views: number,
	lesson: boolean,
	gloves: { [string]: boolean }, glove: string,
	kofx: { [string]: boolean }, fx: string,
	group: boolean,
	codes: { [string]: boolean },
	advent: { [string]: boolean },
	paid: { [string]: boolean },
}

local records: { [Player]: Record } = {}
local loaded: { [Player]: boolean } = {}
local dirty: { [Player]: boolean } = {}
local store: DataStore? = nil
local memoryOnly = false

ArenaData.changed = nil :: ((Player) -> ())?
ArenaData.ready = nil :: ((Player) -> ())?

local function blank(): Record
	return {
		v = 1, cash = 0, xp = 0, kos = 0, finishers = 0, outs = 0, bestStreak = 0, belts = 0, views = 0,
		lesson = false,
		gloves = { Tape = true }, glove = "Tape",
		kofx = { Stars = true }, fx = "Stars",
		group = false, codes = {}, advent = {}, paid = {},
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
	for k in set(old.gloves) do
		r.gloves[k] = true
	end
	r.glove = if type(old.glove) == "string" and r.gloves[old.glove] then old.glove else "Tape"
	for k in set(old.kofx) do
		r.kofx[k] = true
	end
	r.fx = if type(old.fx) == "string" and r.kofx[old.fx] then old.fx else "Stars"
	r.group = old.group == true
	r.codes = set(old.codes)
	r.advent = set(old.advent)
	r.paid = set(old.paid)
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
