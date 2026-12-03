--!strict
-- ARENA VISITS (3 Dec, leave read: Session_v1 was never written in Arena mode, Server/Main returns before
-- SessionStats.start). One small row per visit of RAGDOLL FIGHTS, written once when the player leaves, in its OWN
-- DataStore "ArenaVisits_v1" under "YYYYMMDDHH_<userId>_<joined>" (UTC hour first), so tools/ArenaVisitReport reads the
-- last hours with ListKeysAsync(prefix) at once. Only the userId and numbers; nothing else about the player. Never in
-- Studio unless ServerStorage ArenaVisitsStudio = true. Write-once (a new key per visit), never player progress.
--   v (PlaceVersion), joined, left (s in the game), dev ("touch" | "pc" | "pad", from the client's Hello),
--   new (no lesson before this visit), lesson (done this visit), firstKo (this visit), kos / outs / fin / pit
--   (this visit), xp, paid (Robux buys this visit), owner (the creator; reports leave it out)

local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local ArenaData = require(script.Parent:WaitForChild("ArenaData"))

local ArenaVisits = {}

local STORE = "ArenaVisits_v1"
local DEVICES = { touch = true, pc = true, pad = true }

type Snap = { joined: number, kos: number, outs: number, fin: number, pit: number, xp: number, paid: number, lesson: boolean, firstKo: boolean }
local snaps: { [Player]: Snap } = {}
local devices: { [Player]: string } = {}
local store: DataStore? = nil

local function count(t: any): number
	local n = 0
	if type(t) == "table" then
		for _ in t do
			n += 1
		end
	end
	return n
end

local function snap(r: any, joined: number): Snap
	return {
		joined = joined, kos = r.kos or 0, outs = r.outs or 0, fin = r.finishers or 0,
		pit = (r.rWins or 0) + (r.rLosses or 0), xp = r.xp or 0, paid = count(r.paid),
		lesson = r.lesson == true, firstKo = r.firstKo == true,
	}
end

-- the client's Hello names its device (ArenaMain passes the cleaned arg); anything else is ignored
function ArenaVisits.device(player: Player, dev: unknown)
	if type(dev) == "string" and DEVICES[dev] then
		devices[player] = dev
	end
end

local function write(player: Player)
	local s = snaps[player]
	snaps[player] = nil
	local dev = devices[player]
	devices[player] = nil
	local r = ArenaData.get(player)
	if not s or not r or not store then
		return
	end
	local now = snap(r, s.joined)
	local row = {
		v = game.PlaceVersion, joined = s.joined, left = os.time() - s.joined, dev = dev or "?",
		new = not s.lesson, lesson = now.lesson and not s.lesson, firstKo = now.firstKo and not s.firstKo,
		kos = now.kos - s.kos, outs = now.outs - s.outs, fin = now.fin - s.fin, pit = now.pit - s.pit,
		xp = now.xp - s.xp, paid = now.paid - s.paid, owner = player.UserId == game.CreatorId or nil,
	}
	local key = string.format("%s_%d_%d", os.date("!%Y%m%d%H", s.joined), player.UserId, s.joined)
	local ds = store :: DataStore
	task.spawn(function()
		pcall(function()
			-- lihfolk-ignore: datastore-setasync-player (a write-once log row under a new key per visit, never player progress)
			ds:SetAsync(key, row)
		end)
	end)
end

function ArenaVisits.start()
	if not RunService:IsStudio() or ServerStorage:GetAttribute("ArenaVisitsStudio") == true then
		local ok, ds = pcall(DataStoreService.GetDataStore, DataStoreService, STORE)
		if ok then
			store = ds
		end
	end
	local ready = ArenaData.ready
	ArenaData.ready = function(player: Player)
		if ready then
			ready(player)
		end
		local r = ArenaData.get(player)
		if r and not snaps[player] then
			snaps[player] = snap(r, os.time())
		end
	end
	-- (before the last save, while the record still exists)
	local before = ArenaData.beforeLeave
	ArenaData.beforeLeave = function(player: Player)
		if before then
			before(player)
		end
		write(player)
	end
end

return ArenaVisits
