--!strict
-- ARENA VISITS (3 Dec, leave read: Session_v1 was never written in Arena mode, Server/Main returns before
-- SessionStats.start). One small row per visit of RAGDOLL FIGHTS, written once when the player leaves, in its OWN
-- DataStore "ArenaVisits_v1" under "YYYYMMDDHH_<userId>_<joined>" (UTC hour first), so tools/ArenaVisitReport reads the
-- last hours with ListKeysAsync(prefix) at once. Only the userId and numbers; nothing else about the player. Never in
-- Studio unless ServerStorage ArenaVisitsStudio = true. Write-once (a new key per visit), never player progress.
--   v (PlaceVersion), joined, left (s in the game), dev ("touch" | "pc" | "pad", from the client's Hello),
--   new (no lesson before this visit), lesson (done this visit), firstKo (this visit), kos / outs / fin / pit
--   (this visit), xp, paid (Robux buys this visit), owner (the creator; reports leave it out)
--   (3 Dec, growth read) fps (lowest 5 s average seen), mem (highest MB), boot (s to the client's Hello), shop (SHOP
--   opens), prompts / bought (Robux prompts shown / bought, from MarketplaceService), tLesson / tFirstKo (s from join)
--   (7 Dec, economy) earned (cash from play this visit) / spent (cash spent in the shop this visit)

local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local ArenaData = require(script.Parent:WaitForChild("ArenaData"))

local ArenaVisits = {}

local STORE = "ArenaVisits_v1"
local DEVICES = { touch = true, pc = true, pad = true }

type Snap = { joined: number, kos: number, outs: number, fin: number, pit: number, xp: number, paid: number, lesson: boolean, firstKo: boolean }
local snaps: { [Player]: Snap } = {}
local devices: { [Player]: string } = {}
type Extra = { fps: number?, mem: number?, boot: number?, shop: number, prompts: number, bought: number, tLesson: number?, tFirstKo: number?, net: number?, earned: number, spent: number }
local extras: { [Player]: Extra } = {}
local function extraOf(player: Player): Extra
	local e = extras[player]
	if not e then
		e = { shop = 0, prompts = 0, bought = 0, earned = 0, spent = 0 }
		extras[player] = e
	end
	return e
end

-- "<fps>_<mem>_<boot>_<shop>" from the client (ArenaMain has cleaned it: [%w_] only, 32 long at most)
function ArenaVisits.perf(player: Player, s: unknown)
	if type(s) ~= "string" then
		return
	end
	-- (7 Dec, OPTIMISE 1) an optional 5th field: the data the screen receives (Stats.DataReceiveKbps); the row keeps the most
	local f, m, b, sh, n = string.match(s, "^(%d+)_(%d+)_(%d+)_(%d+)_?(%d*)$")
	if not f then
		return
	end
	local e = extraOf(player)
	local net = tonumber(n)
	if net and net > 0 then
		e.net = math.max(e.net or 0, math.min(net, 99999))
	end
	local fps, mem = math.min(tonumber(f) :: number, 999), math.min(tonumber(m) :: number, 99999)
	e.fps = if e.fps then math.min(e.fps :: number, fps) else fps
	e.mem = if e.mem then math.max(e.mem :: number, mem) else mem
	e.boot = e.boot or math.min(tonumber(b) :: number, 9999)
	e.shop = math.max(e.shop, math.min(tonumber(sh) :: number, 999))
end

-- (7 Dec, economy #5, T.VISIT_CASH) cash earned in play (n > 0) and spent in the shop (n < 0) this visit
function ArenaVisits.cash(player: Player, n: number)
	local e = extraOf(player)
	if n > 0 then
		e.earned += math.floor(n)
	elseif n < 0 then
		e.spent += math.floor(-n)
	end
end

-- a moment of this visit, the first time only ("tLesson", "tFirstKo"): seconds from join
function ArenaVisits.mark(player: Player, key: string)
	local s = snaps[player]
	local e = extraOf(player)
	if s and (e :: any)[key] == nil then
		(e :: any)[key] = os.time() - s.joined
	end
end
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
	local e = extras[player] or { shop = 0, prompts = 0, bought = 0, earned = 0, spent = 0 }
	extras[player] = nil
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
		fps = e.fps, mem = e.mem, boot = e.boot, shop = e.shop, prompts = e.prompts, bought = e.bought,
		tLesson = e.tLesson, tFirstKo = e.tFirstKo, net = e.net,
		earned = e.earned, spent = e.spent,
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
	-- every Robux prompt shown and its answer (server events; the ids are not kept, only the counts)
	local function prompted(player: Player?, bought: boolean)
		if player and snaps[player] then
			local e = extraOf(player)
			e.prompts += 1
			e.bought += if bought then 1 else 0
		end
	end
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number, _id: number, bought: boolean)
		prompted(Players:GetPlayerByUserId(userId), bought)
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, _id: number, bought: boolean)
		prompted(player, bought)
	end)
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
