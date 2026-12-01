--!strict
-- Ragdoll Sled Crash on this screen (Config.SLED_CRASH: Client/Main starts only this). Wires the Sled remote to the
-- HUD, the sled controls and the autopsy, and lets it snow round the camera (lighter on phones).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))

local SledHud = require(script.Parent:WaitForChild("SledHud"))
local SledControls = require(script.Parent:WaitForChild("SledControls"))
local SledAutopsy = require(script.Parent:WaitForChild("SledAutopsy"))

local SledClient = {}

local function snow()
	local part = Instance.new("Part")
	part.Name = "SnowFall"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(120, 1, 120)
	local e = Instance.new("ParticleEmitter")
	e.Rate = if UserInputService.TouchEnabled then 35 else 90
	e.Lifetime = NumberRange.new(5, 7)
	e.Speed = NumberRange.new(8, 14)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.SpreadAngle = Vector2.new(15, 15)
	e.Size = NumberSequence.new(0.35)
	e.Color = ColorSequence.new(Color3.new(1, 1, 1))
	e.LightEmission = 0.3
	e.Parent = part
	part.Parent = workspace.CurrentCamera
	RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if cam then
			part.CFrame = CFrame.new(cam.CFrame.Position + Vector3.new(0, 35, 0))
		end
	end)
end

function SledClient.start()
	local remote = Net.event(Net.Names.Sled)
	local gui = SledHud.start()
	SledHud.ask = function(kind: string, arg: any?)
		remote:FireServer(kind, arg)
	end
	SledControls.start(gui)
	SledAutopsy.start(gui)
	SledAutopsy.onAgain = function()
		remote:FireServer("Again")
	end
	SledAutopsy.onHospital = function()
		remote:FireServer("Buy", "SledHospital")
	end
	remote.OnClientEvent:Connect(function(kind: unknown, arg: any)
		if kind == "State" and type(arg) == "table" then
			SledHud.setState(arg)
		elseif kind == "Score" and type(arg) == "number" then
			SledHud.setScore(arg)
		elseif kind == "Profile" and type(arg) == "table" then
			SledHud.setProfile(arg)
			SledAutopsy.hospitalLive = type(arg.shopLive) == "table" and arg.shopLive.products == true
		elseif kind == "Board" and type(arg) == "table" then
			SledHud.setBoard(arg)
		elseif kind == "Style" and type(arg) == "table" then
			SledHud.style(tostring(arg.text), tonumber(arg.points) or 0)
		elseif kind == "Toast" and type(arg) == "string" then
			SledHud.toast(arg)
		elseif kind == "Advent" and type(arg) == "string" then
			SledHud.toast("\u{1F381} " .. arg)
		elseif kind == "Stuck" then
			SledHud.setStuck(arg == true)
		elseif kind == "Finish" and type(arg) == "table" then
			SledHud.style("FINISH!", tonumber(arg.points) or 0)
		elseif kind == "Crash" and type(arg) == "table" then
			SledHud.setStuck(false)
			SledAutopsy.crash(arg)
		elseif kind == "Bone" and type(arg) == "table" then
			local ids = if type(arg.ids) == "table" then arg.ids else {}
			if #ids > 0 then
				SledHud.style("CRACK x" .. #ids, 0)
			end
		elseif kind == "Autopsy" and type(arg) == "table" then
			SledAutopsy.report(arg)
		elseif kind == "Podium" and type(arg) == "table" then
			SledHud.podium(arg)
		end
	end)
	-- the camera returns to the character after a crash and a respawn
	Players.LocalPlayer.CharacterAdded:Connect(function(character)
		local cam = workspace.CurrentCamera
		local humanoid = character:WaitForChild("Humanoid", 10)
		if cam and humanoid then
			cam.CameraType = Enum.CameraType.Custom
			cam.CameraSubject = humanoid :: Humanoid
		end
	end)
	snow()
	remote:FireServer("Hello")
end

return SledClient
