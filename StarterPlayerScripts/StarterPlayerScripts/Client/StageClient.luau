--!strict
-- STAGE, the client half (RUN.md THE ORDER item 1, 29 Nov 2026). The server half is Server/Tests/Stage.
-- Studio-only: nothing happens unless Config.STAGE_HOOKS is true or the Studio attribute workspace.StageOn is set.
-- The MCP's execute_luau has its own require cache, so call this from a runtime LocalScript put in PlayerScripts:
--   local S = require(game.Players.LocalPlayer.PlayerScripts.Client.StageClient)
-- Every function goes through the REAL module the game runs (the remote, GrabController, the UI controller, the prompt).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Net = require(Shared:WaitForChild("Net")) :: any

local StageClient = {}

function StageClient.on(): boolean
	return RunService:IsStudio() and (Config.STAGE_HOOKS == true or Workspace:GetAttribute("StageOn") == true)
end
local on = StageClient.on

-- A shot through the real hit remote (the same call PokeController makes).
function StageClient.fireAt(body: Model, partName: string?, weapon: string?): boolean
	if not on() then
		return false
	end
	local part = body:FindFirstChild(partName or "UpperTorso")
	if not (part and part:IsA("BasePart")) then
		return false
	end
	local camera = Workspace.CurrentCamera
	local direction = (part.Position - camera.CFrame.Position).Unit
	Net.event(Net.Names.HitRequest):FireServer(part, part.Position, direction, weapon or "SMG", false)
	return true
end

-- Hold a body with the real GrabController and let go at `at` after `hold` seconds.
function StageClient.grabRelease(body: Model, at: Vector3, hold: number?): boolean
	if not on() then
		return false
	end
	local Grab = require(script.Parent:WaitForChild("GrabController")) :: any
	return Grab.stageGrab(body, at, hold or 1.5) == true
end

-- Press a ProximityPrompt as the player (the prompt's own input hold, so Triggered fires on the server).
function StageClient.pressPrompt(prompt: ProximityPrompt): boolean
	if not on() then
		return false
	end
	prompt:InputHoldBegin()
	task.wait(prompt.HoldDuration + 0.1)
	prompt:InputHoldEnd()
	return true
end

-- Open or close a window through the real UI controller (GiftClock, EventShop and the rest hear it).
function StageClient.openUi(name: string): boolean
	if not on() then
		return false
	end
	local Controller = require(ReplicatedStorage:WaitForChild("LihFolkUI"):WaitForChild("LihFolkUIController")) :: any
	Controller.open(name)
	return Controller.isOpen(name) == true
end

function StageClient.closeUi(name: string): boolean
	if not on() then
		return false
	end
	local Controller = require(ReplicatedStorage:WaitForChild("LihFolkUI"):WaitForChild("LihFolkUIController")) :: any
	if Controller.isOpen(name) then
		Controller.toggle(name)
	end
	return not Controller.isOpen(name)
end

-- Pick a body for the scan card (today the BodyCard; the SCAN item swaps this for its own picker).
function StageClient.selectScan(body: Model): boolean
	if not on() then
		return false
	end
	local Card = require(script.Parent:WaitForChild("BodyCard")) :: any
	Card.show(body)
	return Card.shown() == body
end

-- Put the camera at a CFrame for a capture; nil gives it back to the game.
function StageClient.camera(at: CFrame?): boolean
	if not on() then
		return false
	end
	local camera = Workspace.CurrentCamera
	if at then
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = at
	else
		camera.CameraType = Enum.CameraType.Custom
	end
	return true
end

-- The first standing body this client simulates.
function StageClient.firstBody(): Model?
	local me = Players.LocalPlayer
	local dummies = Workspace:FindFirstChild("Dummies")
	for _, d in if dummies then dummies:GetChildren() else {} do
		local st = d:GetAttribute("RagdollState")
		if d:IsA("Model") and d:GetAttribute("SimulatedBy") == me.UserId and (st == "Standing" or st == "Walking") and d:GetAttribute("InMachine") == nil then
			return d
		end
	end
	return nil
end

return table.freeze(StageClient)
