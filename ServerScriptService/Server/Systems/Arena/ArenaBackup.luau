--!strict
-- GET BACKUP (owner 2 Dec): the first time a player respawns after dying (once per account) their screen shows the
-- invite card (client ArenaBackupUI). An invite carries the inviter's UserId as LaunchData; when a friend joins with
-- it and the inviter is on this server, the inviter gets T.BACKUP_CASH, once per friend (saved in `invited`).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaData = require(script.Parent:WaitForChild("ArenaData"))
local ArenaCombat = require(script.Parent:WaitForChild("ArenaCombat"))

local ArenaBackup = {}

local CASH = (T :: any).BACKUP_CASH or 500
local SHOW_DELAY = 2.5 -- s after the new body appears

local function onRespawn(player: Player)
	local r = ArenaData.get(player) :: any
	if not r or r.backup then
		return
	end
	task.delay(SHOW_DELAY, function()
		-- (never over the lesson: then it waits for a later respawn)
		local f = ArenaCombat.fighters[tostring(player.UserId)]
		if player.Parent ~= Players or (f and f.student) then
			return
		end
		ArenaData.edit(player, function(rec: any)
			rec.backup = true
		end)
		ArenaCombat.send(player, "Backup", { cash = CASH })
	end)
end

local function payInviter(joiner: Player)
	local ok, data = pcall(function()
		return joiner:GetJoinData()
	end)
	local launch = ok and type(data) == "table" and (data :: any).LaunchData or nil
	local id = tonumber(launch)
	if not id or id == joiner.UserId then
		return
	end
	local inviter = Players:GetPlayerByUserId(id)
	if not inviter then
		return
	end
	-- (the inviter's data may still be loading)
	for _ = 1, 20 do
		if ArenaData.isLoaded(inviter) or inviter.Parent ~= Players then
			break
		end
		task.wait(0.5)
	end
	local r = ArenaData.get(inviter) :: any
	local key = tostring(joiner.UserId)
	if not r or (r.invited and r.invited[key]) then
		return
	end
	ArenaData.edit(inviter, function(rec: any)
		rec.invited = rec.invited or {}
		rec.invited[key] = true
	end)
	ArenaCombat.reward(inviter, CASH, 0, "BACKUP: " .. joiner.DisplayName)
end

local function watch(player: Player)
	task.spawn(payInviter, player)
	-- (2 Dec, owner) only a respawn after a real DEATH counts: the new body after the tutorial (or any other
	-- reload) never shows the card
	local died = false
	local function hook(c: Model)
		local h = c:WaitForChild("Humanoid", 10) :: Humanoid?
		if h then
			h.Died:Connect(function()
				died = true
			end)
		end
	end
	player.CharacterAdded:Connect(function(c)
		if died or player:GetAttribute("WasKilled") == true then
			died = false
			player:SetAttribute("WasKilled", nil)
			onRespawn(player)
		end
		task.spawn(hook, c)
	end)
	if player.Character then
		task.spawn(hook, player.Character)
	end
end

function ArenaBackup.start()
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
end

return ArenaBackup
