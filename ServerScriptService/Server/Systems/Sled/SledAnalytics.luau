--!strict
-- Ragdoll Sled Crash's numbers (owner spec 7), server only, never in Studio, a failing call never breaks the game.
--   Funnel "SledCrash" (once per player, in order): 1 Joined  2 FirstRide  3 FirstReport  4 RoundTwo  5 Purchase
--   Custom events: "BonesPerCrash" (value = bones, label = the hill), "SessionLength" (value = seconds), "LeftDuring"
--   (value 1, label = the phase they left in: Lobby / Ride / Crashed / Podium), "SledPurchase" (label = the item).

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SledConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sled"):WaitForChild("SledConfig"))

local SledAnalytics = {}

SledAnalytics.STEPS = { "Joined", "FirstRide", "FirstReport", "RoundTwo", "Purchase" }

local steps: { [Player]: number } = {}
local joinedAt: { [Player]: number } = {}

SledAnalytics.phaseOf = nil :: ((Player) -> string)?

local function live(): boolean
	return SledConfig.ANALYTICS and not RunService:IsStudio()
end

-- A funnel step: logged once, and only when every step before it was logged (the dashboard reads a clean funnel).
function SledAnalytics.step(player: Player, name: string)
	local i = table.find(SledAnalytics.STEPS, name)
	local at = steps[player] or 0
	if not i or i ~= at + 1 then
		return
	end
	steps[player] = i
	if live() then
		pcall(function()
			AnalyticsService:LogFunnelStepEvent(player, "SledCrash", tostring(player.UserId), i, name)
		end)
	end
end

function SledAnalytics.event(player: Player, name: string, value: number, label: string?)
	if not live() then
		return
	end
	pcall(function()
		if label then
			AnalyticsService:LogCustomEvent(player, name, value, { [Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = label })
		else
			AnalyticsService:LogCustomEvent(player, name, value)
		end
	end)
end

function SledAnalytics.start()
	local function joined(p: Player)
		joinedAt[p] = os.clock()
		SledAnalytics.step(p, "Joined")
	end
	Players.PlayerAdded:Connect(joined)
	for _, p in Players:GetPlayers() do
		joined(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		SledAnalytics.event(p, "SessionLength", math.floor(os.clock() - (joinedAt[p] or os.clock())))
		local phase = SledAnalytics.phaseOf
		SledAnalytics.event(p, "LeftDuring", 1, if phase then phase(p) else "Unknown")
		steps[p] = nil
		joinedAt[p] = nil
	end)
end

return SledAnalytics
