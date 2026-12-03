--!strict
-- COME BACK TOMORROW, the ping (3 Dec, GROWTH_PLAN #4: Day-1 return was 1 of 78). When a player who claimed today's
-- login reward leaves, one job goes into a MemoryStore sorted map (ArenaNotify_v1, one key per user, sort key = due
-- time): NOTIFY_AFTER s later, and never before the next UTC day (when DAY n+1 can be claimed). Every server checks
-- the due jobs once a minute, claims one (UpdateAsync, so two servers never both send), skips a player who is in
-- this server, and sends ONE experience notification through Roblox's Open Cloud package (ServerScriptService
-- OpenCloud, inserted 3 Dec, malware-checked): the string T.NOTIFY_MESSAGE_ID with {day} and {cash}. Roblox itself
-- only delivers to opted-in players of 13+ (the opt-in prompt is the "tomorrow" card, ArenaGoals) and throttles to
-- one a day. NOTIFY_MESSAGE_ID "" (until the owner creates the string in Creator Hub) = nothing is queued or sent.
-- Never in Studio.

local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaData = require(script.Parent:WaitForChild("ArenaData"))

local ArenaNotify = {}

local CLAIM = 120 -- s a claimed job is left alone by other servers

local function today(): number
	return math.floor(os.time() / 86400)
end

local function on(): boolean
	local id = (T :: any).NOTIFY_MESSAGE_ID
	return type(id) == "string" and id ~= "" and not RunService:IsStudio()
end

-- the reward the player can claim next (after today's claim)
local function nextReward(r: any): (number, number)
	local streak = (r.login and r.login.streak) or 0
	local day = (streak % #T.LOGIN_REWARDS) + 1
	return day, T.LOGIN_REWARDS[day]
end

function ArenaNotify.start()
	if not on() then
		return
	end
	local okMap, map = pcall(MemoryStoreService.GetSortedMap, MemoryStoreService, "ArenaNotify_v1")
	local okOc, oc = pcall(function()
		return require(ServerScriptService:WaitForChild("OpenCloud", 10):WaitForChild("V2"):WaitForChild("UserNotification")) :: any
	end)
	if not okMap or not okOc or not oc then
		warn("[ArenaNotify] off: " .. (if okMap then "no Open Cloud package" else "no MemoryStore"))
		return
	end
	-- queue on leave (only someone who claimed today: their next reward opens tomorrow)
	local before = ArenaData.beforeLeave
	ArenaData.beforeLeave = function(player: Player)
		if before then
			before(player)
		end
		local r = ArenaData.get(player)
		if not r or not r.login or r.login.day ~= today() then
			return
		end
		local day, cash = nextReward(r)
		local due = math.max(os.time() + (T :: any).NOTIFY_AFTER, (today() + 1) * 86400 + 300)
		local uid = player.UserId
		task.spawn(function()
			pcall(function()
				-- lihfolk-ignore: datastore-setasync-player (a MemoryStore job that expires, never player data)
				map:SetAsync("u" .. uid, { u = uid, day = day, cash = cash }, math.min(due - os.time() + 12 * 3600, 3_000_000), due)
			end)
		end)
	end
	-- a player who comes back before the ping: drop it
	Players.PlayerAdded:Connect(function(player)
		task.spawn(function()
			pcall(function()
				map:RemoveAsync("u" .. player.UserId)
			end)
		end)
	end)
	task.spawn(function()
		task.wait(math.random(5, 60))
		while true do
			pcall(function()
				local due = map:GetRangeAsync(Enum.SortDirection.Ascending, 10, nil, { sortKey = os.time() })
				for _, item in due :: { any } do
					local job = item.value
					local key = item.key
					if type(job) ~= "table" or type(job.u) ~= "number" then
						map:RemoveAsync(key)
						continue
					end
					if Players:GetPlayerByUserId(job.u) then
						map:RemoveAsync(key) -- (here now: no ping)
						continue
					end
					local mine = false
					map:UpdateAsync(key, function(old: any, sortKey: any)
						if type(old) ~= "table" or (old.at and os.time() - old.at < CLAIM) then
							return nil
						end
						old.at = os.time()
						mine = true
						return old, sortKey
					end, CLAIM * 2)
					if mine then
						local res = oc.createUserNotification(job.u, {
							payload = {
								messageId = (T :: any).NOTIFY_MESSAGE_ID,
								type = "MOMENT",
								parameters = {
									day = { stringValue = tostring(job.day) },
									cash = { stringValue = tostring(job.cash) },
								},
								joinExperience = { launchData = "login_ping" },
								analyticsData = { category = "LoginReady" },
							},
						})
						if res and res.statusCode ~= 200 then
							warn("[ArenaNotify] " .. tostring(res.statusCode) .. " " .. tostring(res.error and res.error.code))
						end
						map:RemoveAsync(key)
					end
				end
			end)
			task.wait(60 + math.random(0, 15))
		end
	end)
end

return ArenaNotify
