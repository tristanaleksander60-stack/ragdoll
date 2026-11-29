--!strict
-- STAGE (RUN.md THE ORDER item 1, 29 Nov 2026): the server half of the staging tool. It puts the game into the
-- situation an item must be proven in, through the REAL code paths, so "could not stage" is never a reason to stop.
-- Studio-only: every function does nothing unless Config.STAGE_HOOKS is true (false for release; the gate checks it).
-- Call it from the MCP (execute_luau, Server) through a runtime Script:
--   local Stage = require(game.ServerScriptService.Server.Tests.Stage)
-- The client half (fireAt, camera, openUi, pressPrompt, selectScan) is StarterPlayerScripts/Client/StageClient.
-- SelfTest requires every module in Tests: run() says it is a tool, not a test.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Toys = require(Shared:WaitForChild("Toys")) :: any

local Systems = ServerScriptService:WaitForChild("Server"):WaitForChild("Systems")

local Stage = {}

local function on(): boolean
	-- (Config.STAGE_HOOKS, or the Studio attribute workspace.StageOn (both halves read it) for one test without touching Config; never live)
	return RunService:IsStudio() and (Config.STAGE_HOOKS == true or Workspace:GetAttribute("StageOn") == true)
end
Stage.on = on

local function sys(name: string): any
	return require(Systems:WaitForChild(name)) :: any
end

-- A new standing body at `at`, looking at `look` (DummyFactory, the real spawn).
function Stage.spawnBody(at: Vector3, look: Vector3?, owner: Player?): Model?
	if not on() then
		return nil
	end
	return sys("DummyFactory").spawn(at, look, owner)
end

-- Knock a body out with the real hit path (HitService.applyToy, the Launch toy, a small upward push).
function Stage.ko(body: Model): boolean
	if not on() then
		return false
	end
	local chest = body:FindFirstChild("UpperTorso")
	if not (chest and chest:IsA("BasePart")) then
		return false
	end
	sys("HitService").applyToy(Toys.byId.Launch, chest, chest.Position, Vector3.new(0, 0.3, 0))
	return true
end

-- n real hits of a weapon on one part (HitService.applyToy: wounds, bones, vitals, blood, all as in play).
function Stage.wound(body: Model, partName: string, weapon: string, n: number?): number
	if not on() then
		return 0
	end
	local part = body:FindFirstChild(partName)
	local toy = Toys.byId[weapon]
	if not (part and part:IsA("BasePart") and toy) then
		return 0
	end
	local hit = sys("HitService")
	local count = math.max(1, n or 1)
	for _ = 1, count do
		hit.applyToy(toy, part, part.Position, part.CFrame.LookVector * -1)
		task.wait(0.12)
	end
	return count
end

-- The machine's real drop spot (the part named DropSpot_<name>, e.g. "Press", "Bear", "Whale", "Fan", "Stretch",
-- "Bowling", "Chair", "Boxing"), or nil.
function Stage.dropSpot(name: string): BasePart?
	for _, d in Workspace:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "DropSpot_" .. name then
			return d
		end
	end
	return nil
end

-- Put a body at a machine's drop spot and let the machine run (a machine that locks a body only with a player near,
-- like the stretch rack, needs `player` moved there first: Stage.near). Returns the spot's position.
function Stage.putIn(name: string, body: Model): Vector3?
	if not on() then
		return nil
	end
	local spot = Stage.dropSpot(name)
	if not spot then
		return nil
	end
	body:PivotTo(CFrame.new(spot.Position + Vector3.new(0, 2.5, 0)))
	return spot.Position
end

-- Move a player's character next to a point (for machines that act only with a player near).
function Stage.near(player: Player, at: Vector3, distance: number?): boolean
	if not on() then
		return false
	end
	local character = player.Character
	if not character then
		return false
	end
	local d = distance or 6
	character:PivotTo(CFrame.new(at + Vector3.new(d, 3, d)))
	return true
end

-- Set the player's played minutes today (PlaytimeGifts' own test hooks: a fresh day, then the seconds added).
function Stage.setMinutesToday(player: Player, minutes: number): boolean
	if not on() then
		return false
	end
	local gifts = sys("PlaytimeGifts")
	gifts.joinForTest(player)
	gifts.addForTest(player, minutes * 60)
	return true
end

-- The first standing body this player's lab simulates (a handy target).
function Stage.firstBody(player: Player): Model?
	local dummies = Workspace:FindFirstChild("Dummies")
	for _, d in if dummies then dummies:GetChildren() else {} do
		local st = d:GetAttribute("RagdollState")
		if d:IsA("Model") and d:GetAttribute("SimulatedBy") == player.UserId and (st == "Standing" or st == "Walking") and d:GetAttribute("InMachine") == nil then
			return d
		end
	end
	return nil
end

return table.freeze({
	on = Stage.on,
	spawnBody = Stage.spawnBody,
	ko = Stage.ko,
	wound = Stage.wound,
	dropSpot = Stage.dropSpot,
	putIn = Stage.putIn,
	near = Stage.near,
	setMinutesToday = Stage.setMinutesToday,
	firstBody = Stage.firstBody,
	-- (SelfTest requires every module in Tests)
	name = "Stage (a staging tool, not a test)",
	run = function(): string?
		return "skipped (Stage is the staging tool)"
	end,
})
