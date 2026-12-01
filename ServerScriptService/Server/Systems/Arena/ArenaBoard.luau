--!strict
-- RAGDOLL FIGHTS' profile clock and the all-time board (master spec phase 4F).
--   Playtime: every player's record gains the seconds they spend here (once a minute, and the rest on leaving).
--   TOP FIGHTERS: all-time KOs in an OrderedDataStore (T.BOARD_STORE), written every BOARD_WRITE s for the players
--   whose KOs changed, the top 10 read every BOARD_REFRESH s and sent with "Board" when a window asks (PitQueue
--   "info" sends THE PIT's own board; "Board" is this one). Studio never writes (the data is memory-only there).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaCombat = require(script.Parent:WaitForChild("ArenaCombat"))
local ArenaData = require(script.Parent:WaitForChild("ArenaData"))

local ArenaBoard = {}

local since: { [Player]: number } = {}
local written: { [Player]: number } = {}
local top: { { name: string, kos: number } } = {}
local store: OrderedDataStore? = nil

local function addTime(p: Player)
	local t0 = since[p]
	if not t0 then
		return
	end
	local t = os.clock()
	local add = math.floor(t - t0)
	if add > 0 then
		since[p] = t0 + add
		ArenaData.edit(p, function(rec)
			rec.playtime += add
		end)
	end
end

function ArenaBoard.send(p: Player)
	ArenaCombat.send(p, "Board", { top = top })
end

function ArenaBoard.start()
	pcall(function()
		store = DataStoreService:GetOrderedDataStore(T.BOARD_STORE)
	end)
	local function joined(p: Player)
		since[p] = os.clock()
	end
	Players.PlayerAdded:Connect(joined)
	for _, p in Players:GetPlayers() do
		joined(p)
	end
	local prev = ArenaData.beforeLeave
	ArenaData.beforeLeave = function(p)
		if prev then
			prev(p)
		end
		addTime(p)
		since[p] = nil
		written[p] = nil
	end
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(60)
			for p in since do
				if p.Parent == Players then
					addTime(p)
				end
			end
			if os.clock() - last >= T.BOARD_WRITE and store and not RunService:IsStudio() then
				last = os.clock()
				for p in since do
					local r = ArenaData.get(p)
					if r and ArenaData.isLoaded(p) and written[p] ~= r.kos and r.kos > 0 then
						written[p] = r.kos
						local kos = r.kos
						local s = store :: OrderedDataStore
						task.spawn(function()
							local ok = pcall(function()
								s:SetAsync(tostring(p.UserId), kos)
							end)
							if not ok then
								written[p] = nil -- (try again on the next write)
							end
						end)
					end
				end
			end
		end
	end)
	task.spawn(function()
		while true do
			if store and not RunService:IsStudio() then
				pcall(function()
					local page = (store :: OrderedDataStore):GetSortedAsync(false, 10):GetCurrentPage()
					local list = {}
					for _, e in page do
						local name = tostring(e.key)
						pcall(function()
							name = Players:GetNameFromUserIdAsync(tonumber(e.key) :: number)
						end)
						table.insert(list, { name = name, kos = e.value })
					end
					top = list
				end)
			end
			task.wait(T.BOARD_REFRESH)
		end
	end)
end

return ArenaBoard
