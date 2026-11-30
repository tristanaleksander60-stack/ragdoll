--!strict
-- SpawnCamera (30 Nov 2026, Config.SPAWN_CAMERA). Measured in a Play: after the server moves and turns the avatar onto the
-- lab's spawn (Lab placeOnPlot), the camera still looked the way the SpawnLocation faced (north, at the fence and the
-- boards), so a new player saw no ragdoll in the first 10 s. When the server writes SpawnFacing (SpawnTurn counts up),
-- the camera is put behind the avatar looking that way, a little from above; the player turns it from there as usual.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any

local SpawnCamera = {}

SpawnCamera.BACK = 12 -- studs behind the avatar
SpawnCamera.UP = 5 -- studs above its root

local player = Players.LocalPlayer

-- (CAM_SET, measured 30 Nov in a Play: Roblox's camera now runs inside the engine (no PlayerModule in PlayerScripts) and
-- keeps its own turn: a CFrame written while it is Custom is put back the next frame. Switched to Scriptable for two
-- frames, set, and back to Custom, the new turn stays. Never yields the caller.)
function SpawnCamera.set(cf: CFrame)
	local camera = Workspace.CurrentCamera
	if not camera or camera.CameraType ~= Enum.CameraType.Custom then
		return
	end
	task.spawn(function()
		local RunService = game:GetService("RunService")
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = cf
		RunService.RenderStepped:Wait()
		RunService.RenderStepped:Wait()
		if camera.CameraType == Enum.CameraType.Scriptable then
			camera.CameraType = Enum.CameraType.Custom
		end
	end)
end

local function turn()
	local facing = player:GetAttribute("SpawnFacing")
	if typeof(facing) ~= "Vector3" then
		return
	end
	local flat = Vector3.new(facing.X, 0, facing.Z)
	if flat.Magnitude < 0.1 then
		return
	end
	flat = flat.Unit
	-- (the move lands a frame or two after the attribute; wait for the root to stand there)
	for _ = 1, 2 do
		task.wait(0.2)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local camera = Workspace.CurrentCamera
		if root and root:IsA("BasePart") and camera and camera.CameraType == Enum.CameraType.Custom then
			local at = root.Position
			SpawnCamera.set(CFrame.lookAt(at - flat * SpawnCamera.BACK + Vector3.new(0, SpawnCamera.UP, 0), at + flat * 20))
		end
	end
end

function SpawnCamera.start()
	if not Config.SPAWN_CAMERA then
		return
	end
	player:GetAttributeChangedSignal("SpawnTurn"):Connect(function()
		task.spawn(turn)
	end)
	if player:GetAttribute("SpawnTurn") ~= nil then
		task.spawn(turn)
	end
end

return SpawnCamera
