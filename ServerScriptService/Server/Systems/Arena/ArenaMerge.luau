--!strict
-- SERVER MERGE (3 Dec, owner: "fill the servers up so there are not 2-3 alone in a server"). Roblox's matchmaking
-- splits players by region and ping, so at low CCU many servers hold 1-3 players with nobody to fight. Every public
-- server writes its player count to a MemoryStore sorted map (ArenaServers_v1, sort key = count, gone after
-- MERGE_TTL s). A server that has held MERGE_SMALL players or fewer for MERGE_AFTER s looks for the fullest other
-- server of the SAME build with room (at least MERGE_GAIN more players than here, and space for everyone moving), tells
-- its players "MOVING YOU TO A BUSIER SERVER" and MERGE_WARN s later teleports them there together. Only players who
-- are free are moved: never in the lesson, in THE PIT, knocked down, or hit within MERGE_CALM s (the next check takes
-- them). Their record is saved first (ArenaData.save), so the new server loads it fresh. Never in Studio or a private
-- server. T.SERVER_MERGE false = off.

local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaCombat = require(script.Parent:WaitForChild("ArenaCombat"))
local ArenaData = require(script.Parent:WaitForChild("ArenaData"))

local ArenaMerge = {}

local TICK = 15
local moving = false

local function free(p: Player): boolean
	local f = ArenaCombat.ofPlayer(p)
	if not f or not ArenaData.isLoaded(p) then
		return false
	end
	return not f.student and f.pit == nil and f.state == "Ready" and os.clock() - (f.lastDamageAt or -1e9) > (T :: any).MERGE_CALM
end

-- the fullest other server of this build that has room for `n` more
local function pick(map: MemoryStoreSortedMap, here: number, n: number): string?
	local ok, items = pcall(function()
		return map:GetRangeAsync(Enum.SortDirection.Descending, 30)
	end)
	if not ok or type(items) ~= "table" then
		return nil
	end
	for _, it in items :: { any } do
		local v = it.value
		if it.key ~= game.JobId and type(v) == "table" and v.v == game.PlaceVersion then
			local count = tonumber(v.n) or 0
			local max = tonumber(v.max) or Players.MaxPlayers
			if count >= here + (T :: any).MERGE_GAIN and count + n <= max - (T :: any).MERGE_ROOM then
				return it.key
			end
		end
	end
	return nil
end

local function move(map: MemoryStoreSortedMap)
	local here = #Players:GetPlayers()
	local group = {}
	for _, p in Players:GetPlayers() do
		if free(p) then
			table.insert(group, p)
		end
	end
	if #group == 0 then
		return
	end
	local target = pick(map, here, #group)
	if not target then
		return
	end
	moving = true
	for _, p in group do
		ArenaCombat.send(p, "Toast", { text = "MOVING YOU TO A BUSIER SERVER...", color = "FFC83D", big = true })
	end
	task.wait((T :: any).MERGE_WARN)
	local go = {}
	for _, p in group do
		if p.Parent == Players and free(p) then
			ArenaData.save(p) -- (yields: the record is stored before the new server reads it)
			table.insert(go, p)
		end
	end
	if #go > 0 then
		local opts = Instance.new("TeleportOptions")
		opts.ServerInstanceId = target
		opts:SetTeleportData({ merged = true })
		local ok, err = pcall(function()
			TeleportService:TeleportAsync(game.PlaceId, go, opts)
		end)
		if not ok then
			warn("[ArenaMerge] teleport failed: " .. tostring(err))
		end
	end
	task.wait(20) -- (a failed or partial move tries again later, never in a tight loop)
	moving = false
end

function ArenaMerge.start()
	if not (T :: any).SERVER_MERGE or RunService:IsStudio() or game.PrivateServerId ~= "" then
		return
	end
	local okMap, map = pcall(MemoryStoreService.GetSortedMap, MemoryStoreService, "ArenaServers_v1")
	if not okMap then
		return
	end
	local smallSince: number? = nil
	task.spawn(function()
		while true do
			task.wait(TICK)
			local n = #Players:GetPlayers()
			pcall(function()
				-- lihfolk-ignore: datastore-setasync-player (a MemoryStore server-count row that expires, never player data)
				map:SetAsync(game.JobId, { n = n, max = Players.MaxPlayers, v = game.PlaceVersion }, (T :: any).MERGE_TTL, n)
			end)
			if n > 0 and n <= (T :: any).MERGE_SMALL then
				smallSince = smallSince or os.clock()
				if not moving and os.clock() - (smallSince :: number) >= (T :: any).MERGE_AFTER then
					task.spawn(move, map)
				end
			else
				smallSince = nil
			end
		end
	end)
	game:BindToClose(function()
		pcall(function()
			map:RemoveAsync(game.JobId)
		end)
	end)
end

return ArenaMerge
