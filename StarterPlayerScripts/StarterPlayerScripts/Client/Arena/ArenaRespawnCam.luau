--!strict
-- RESPAWN CAMERA (2 Dec, owner: "when you respawn it should be like GTA: you see the whole map from above and it
-- cuts down in flashes to where you stand, so you can see where PAYBACK is"). After a real death (the old body went
-- while it was still OUT) the camera starts high over your spawn looking straight down, then
-- cuts closer in three hard steps with a white flash and a whoosh, drifting slowly while it holds, and hands the
-- camera back. Every join plays it once too (after the loading screen). The PAYBACK marker draws on top (AlwaysOnTop), so it shows from up there. Cheap: one render bind.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ArenaFx = require(script.Parent:WaitForChild("ArenaFx"))

local ArenaRespawnCam = {}

local player = Players.LocalPlayer
local STEPS = { { h = 280, hold = 0.7 }, { h = 120, hold = 0.5 }, { h = 45, hold = 0.45 }, { h = 16, hold = 0.35 } }
local flash: Frame? = nil
local running = 0

local function blink()
	local f = flash
	if not f then
		return
	end
	f.BackgroundTransparency = 0.15
	TweenService:Create(f, TweenInfo.new(0.18), { BackgroundTransparency = 1 }):Play()
	ArenaFx.sound("whoosh", nil, 0.35, 0.7)
end

local function play(char: Model)
	running += 1
	local me = running
	local root = char:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	local cam = workspace.CurrentCamera
	if not root or not cam or me ~= running then
		return
	end
	task.wait(0.1) -- (the body is placed at its spawn first)
	cam.CameraType = Enum.CameraType.Scriptable
	-- (2 Dec, owner: "you first see your arms and skin once you have landed from the GTA intro") your own body (and
	-- the first-person arms, ArenaViewmodel reads "IntroCam") stays hidden on this screen until the last cut
	player:SetAttribute("IntroCam", true)
	local function hideBody(on: boolean)
		for _, d in char:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				(d :: any).LocalTransparencyModifier = if on then 1 else 0
			end
		end
	end
	local t0 = os.clock()
	local step = 1
	local stepAt = t0
	blink()
	RunService:BindToRenderStep("ArenaRespawnCam", Enum.RenderPriority.Camera.Value + 1, function()
		if me ~= running or not root.Parent then
			RunService:UnbindFromRenderStep("ArenaRespawnCam")
			player:SetAttribute("IntroCam", nil)
			return
		end
		hideBody(step < #STEPS)
		local s = STEPS[step]
		local held = os.clock() - stepAt
		if held >= s.hold then
			step += 1
			stepAt = os.clock()
			if step > #STEPS then
				RunService:UnbindFromRenderStep("ArenaRespawnCam")
				hideBody(false)
				player:SetAttribute("IntroCam", nil)
				cam.CameraType = Enum.CameraType.Custom
				if hum then
					cam.CameraSubject = hum
				end
				blink()
				return
			end
			blink()
			s = STEPS[step]
			held = 0
		end
		-- straight down from high up, a little tilt and a slow turn the closer it gets
		local pos = root.Position
		local tilt = if step == #STEPS then 0.9 elseif step == 1 then 0.02 else 0.25
		local turn = (os.clock() - t0) * 0.15
		local back = Vector3.new(math.sin(turn), 0, math.cos(turn)) * (s.h * tilt)
		local drop = held * s.h * 0.08 -- (it sinks a touch while it holds)
		cam.CFrame = CFrame.lookAt(pos + back + Vector3.new(0, s.h - drop, 0), pos)
	end)
end

function ArenaRespawnCam.start(gui: ScreenGui)
	local g = Instance.new("ScreenGui")
	g.Name = "RespawnFlash"
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.DisplayOrder = 45
	pcall(function()
		(g :: any).ScreenInsets = Enum.ScreenInsets.None
	end)
	g.Parent = gui.Parent
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Active = false
	f.Parent = g
	flash = f
	-- (a real death: the old body was still OUT when it went; the server clears "WasKilled" too early to read here)
	local died = false
	player.CharacterRemoving:Connect(function(old)
		died = old:GetAttribute("Out") == true
	end)
	-- (2 Dec, owner: "you spawn with the GTA intro when you join, the 2nd time too, etc.") every join plays it once
	-- on your first body, after the loading screen (ReplicatedFirst/FirstCover sets "Loaded") has faded
	local joined = false
	local function join(char: Model)
		if joined then
			return
		end
		joined = true
		task.spawn(function()
			local t0 = os.clock()
			while player:GetAttribute("Loaded") ~= true and os.clock() - t0 < 15 do
				task.wait(0.1)
			end
			if char.Parent then
				play(char)
			end
		end)
	end
	player.CharacterAdded:Connect(function(char)
		if not joined then
			join(char)
		elseif died then
			died = false
			task.spawn(play, char)
		end
	end)
	if player.Character then
		join(player.Character)
	end
end

return ArenaRespawnCam
