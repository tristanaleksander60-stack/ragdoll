--!strict
-- STOMP CAM (2 Dec, owner: "if you are in first person, you see yourself stomp in third person with no HUD"). When you
-- stomp someone while in first person, the camera cuts out to a low side shot of you and the one on the ground: your
-- own body shows, the first-person arms go (ArenaViewmodel reads "StompCam"), every HUD is off, the camera eases in a
-- little while it holds. A stomp that did not finish holds STOMP_SHOT s, the finishing stomp FINISH_SHOT s; then the
-- camera and every HUD come back as they were. A new stomp during a shot starts a fresh one. Third person: nothing.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))

local ArenaStompCam = {}

local STOMP_SHOT = 0.7
local FINISH_SHOT = 1.5
local SIDE = 8 -- studs out to the side
local UP = 4.5 -- studs up
local EASE = 0.25 -- share of the way the camera closes in while it holds

local player = Players.LocalPlayer
local running = 0
local hidden: { ScreenGui } = {}

local function rootOf(m: any): BasePart?
	if typeof(m) ~= "Instance" or not (m :: Instance):IsA("Model") then
		return nil
	end
	local r = (m :: Model):FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local function inFirstPerson(): boolean
	local cam = workspace.CurrentCamera
	local c = player.Character
	local head = c and c:FindFirstChild("Head")
	if not cam or not head or not head:IsA("BasePart") or cam.CameraType ~= Enum.CameraType.Custom then
		return false
	end
	return (cam.CFrame.Position - head.Position).Magnitude < 1.5
end

local function restore()
	for _, g in hidden do
		if g.Parent and g:GetAttribute("Down") ~= true then
			g.Enabled = true
		end
	end
	table.clear(hidden)
end

local function stop(cam: Camera)
	RunService:UnbindFromRenderStep("ArenaStompCam")
	restore()
	player:SetAttribute("StompCam", nil)
	cam.CameraType = Enum.CameraType.Custom
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if hum then
		cam.CameraSubject = hum
	end
end

-- you stomped `victim` (final = it finished them)
function ArenaStompCam.play(victim: any, final: boolean)
	-- (7 Dec, owner: "you must not see the stomp in third person") T.STOMP_CAM = false: no cut-away, you stay in first person
	if (T :: any).STOMP_CAM == false then
		return
	end
	local cam = workspace.CurrentCamera
	local me = rootOf(player.Character)
	local vr = rootOf(victim)
	if not cam or not me or not vr then
		return
	end
	-- (a stomp during a shot: a fresh shot from where it is; otherwise only from first person)
	if running == 0 and not inFirstPerson() then
		return
	end
	running += 1
	local token = running
	if #hidden == 0 then
		local pg = player:FindFirstChildOfClass("PlayerGui")
		if pg then
			for _, g in pg:GetChildren() do
				if g:IsA("ScreenGui") and g.Enabled and g.Name ~= "KoLook" then -- (the impact frame stays on)
					g.Enabled = false
					table.insert(hidden, g)
				end
			end
		end
	end
	player:SetAttribute("StompCam", true)
	cam.CameraType = Enum.CameraType.Scriptable
	-- a low side shot across the line from you to them
	local along = vr.Position - me.Position
	along = Vector3.new(along.X, 0, along.Z)
	along = if along.Magnitude > 0.1 then along.Unit else Vector3.new(me.CFrame.LookVector.X, 0, me.CFrame.LookVector.Z).Unit
	local side = along:Cross(Vector3.yAxis)
	local hold = if final then FINISH_SHOT else STOMP_SHOT
	local t0 = os.clock()
	local char = player.Character
	RunService:UnbindFromRenderStep("ArenaStompCam") -- (a shot already running: this one takes over)
	RunService:BindToRenderStep("ArenaStompCam", Enum.RenderPriority.Camera.Value + 2, function()
		if token ~= running then
			return
		end
		local k = (os.clock() - t0) / hold
		if k >= 1 or not me.Parent or not vr.Parent then
			running = 0
			stop(cam)
			return
		end
		local mid = (me.Position + vr.Position) / 2
		local ease = 1 - EASE * (1 - (1 - k) * (1 - k))
		cam.CFrame = CFrame.lookAt(mid + (side * SIDE + Vector3.new(0, UP, 0) - along * 1.5) * ease, mid + Vector3.new(0, 0.5, 0))
		-- your own body shows in this shot (first person had it hidden)
		if char then
			for _, d in char:GetDescendants() do
				if d:IsA("BasePart") or d:IsA("Decal") then
					(d :: any).LocalTransparencyModifier = 0
				end
			end
		end
	end)
end

return ArenaStompCam
