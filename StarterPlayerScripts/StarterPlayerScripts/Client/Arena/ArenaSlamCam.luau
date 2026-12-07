--!strict
-- SLAM CAM and DOWN CAM (7 Dec, T.SLAM2 / T.HIT2, the owner's reference SQUARE UP). A slam cuts both fighters' screens
-- from first person to a LOW side shot near the ground that looks up at the lift and falls with the body. The one on the
-- floor with life left (a slam or a drop kick) then sees their own body from above until they stand; a KO hands the
-- camera back (its own picture comes with KO2, docs/SQUAREUP_PLAN.md part B). The view you had is put back, so you still
-- look the way you looked before. One render bind; nothing runs between shots.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))

local ArenaSlamCam = {}

local BIND = "ArenaSlamCam"
local SIDE = 7.5 -- studs to the side of the two
local LOW = 1.1 -- studs over the ground
local AFTER = 0.45 -- s the side shot holds after the body lands
local DOWN_UP = 8.5 -- studs over the lying body
local DOWN_BACK = 4 -- studs back from straight above
local DOWN_MAX = 5 -- s at most over the body
local EASE = 0.3 -- s from the view you have to over the body

local player = Players.LocalPlayer
local token = 0
local before: CFrame? = nil -- the view when the first shot began

local function rootOf(m: any): BasePart?
	if typeof(m) ~= "Instance" or not (m :: Instance):IsA("Model") then
		return nil
	end
	local r = (m :: Model):FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

-- (first person hides your own body: it shows in these shots)
local function showMe()
	local me = player.Character
	if me then
		for _, d in me:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				(d :: any).LocalTransparencyModifier = 0
			end
		end
	end
end

local function finish(mine: number)
	if token ~= mine then
		return
	end
	RunService:UnbindFromRenderStep(BIND)
	local cam = workspace.CurrentCamera
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if cam and cam.CameraType == Enum.CameraType.Scriptable then
		-- the default camera goes on from where this one looks: give it the old direction back
		if before then
			cam.CFrame = CFrame.new(cam.CFrame.Position) * (before :: CFrame).Rotation
		end
		cam.CameraType = Enum.CameraType.Custom
		if hum then
			cam.CameraSubject = hum
		end
	end
	before = nil
end

local function begin(step: (Camera, number) -> boolean): number
	local cam = workspace.CurrentCamera
	token += 1
	local mine = token
	if not cam then
		return mine
	end
	if cam.CameraType ~= Enum.CameraType.Scriptable then
		before = cam.CFrame
		cam.CameraType = Enum.CameraType.Scriptable
	end
	local t0 = os.clock()
	RunService:UnbindFromRenderStep(BIND)
	RunService:BindToRenderStep(BIND, Enum.RenderPriority.Camera.Value + 1, function()
		if token ~= mine then
			return
		end
		local ok, go = pcall(step, cam, os.clock() - t0)
		if not ok or not go then
			finish(mine)
			return
		end
		showMe()
	end)
	return mine
end

local wall = RaycastParams.new()
wall.FilterType = Enum.RaycastFilterType.Exclude

-- `from` to `to`, stopped in front of a wall
local function clear(from: Vector3, to: Vector3): Vector3
	local hit = workspace:Raycast(from, to - from, wall)
	return if hit then hit.Position + hit.Normal * 0.4 else to
end

-- Your own body lies on the floor with life left: from above, until you stand up.
function ArenaSlamCam.floored()
	local char = player.Character
	local root = rootOf(char)
	local cam = workspace.CurrentCamera
	if not char or not root or not cam then
		return
	end
	wall.FilterDescendantsInstances = { char, workspace:FindFirstChild("ArenaBots") or char }
	local from = cam.CFrame
	local chest = char:FindFirstChild("UpperTorso")
	local at = if chest and chest:IsA("BasePart") then chest else root
	local look = Vector3.new(from.LookVector.X, 0, from.LookVector.Z)
	look = if look.Magnitude > 0.05 then look.Unit else Vector3.new(0, 0, -1)
	local focus = at.Position
	begin(function(c: Camera, t: number): boolean
		if t > DOWN_MAX or not at.Parent or (t > 0.2 and (char:GetAttribute("Out") ~= true or (tonumber(char:GetAttribute("HP")) or 0) <= 0)) then
			return false
		end
		focus = focus:Lerp(at.Position, 0.2)
		local goal = CFrame.lookAt(clear(focus + Vector3.new(0, 1, 0), focus + Vector3.new(0, DOWN_UP, 0) - look * DOWN_BACK), focus)
		local k = math.clamp(t / EASE, 0, 1)
		c.CFrame = from:Lerp(goal, k * k * (3 - 2 * k))
		return true
	end)
end

-- `att` has taken hold of `vic` (you are one of them).
function ArenaSlamCam.slam(att: any, vic: any)
	local ar, vr = rootOf(att), rootOf(vic)
	if not ar or not vr then
		return
	end
	wall.FilterDescendantsInstances = { att, vic, workspace:FindFirstChild("ArenaBots") or att }
	local right = ar.CFrame.RightVector
	local fwd = ar.CFrame.LookVector
	local mid0 = ar.Position + fwd * 2
	local ground = workspace:Raycast(mid0, Vector3.new(0, -12, 0), wall)
	local floorY = if ground then ground.Position.Y else ar.Position.Y - 3
	-- the side with the most room
	local function room(dir: Vector3): number
		local hit = workspace:Raycast(mid0, dir * (SIDE + 1), wall)
		return if hit then hit.Distance else SIDE + 1
	end
	local side = if room(right) >= room(-right) then right else -right
	local total = T.SLAM_RISE + T.SLAM_DROP
	local isVic = vic == player.Character
	local focus = mid0
	begin(function(c: Camera, t: number): boolean
		if not ar.Parent or not vr.Parent then
			return false
		end
		if t > total + AFTER then
			-- still on the floor and not knocked out: over the body
			local me = player.Character
			if isVic and me and me:GetAttribute("Out") == true and (tonumber(me:GetAttribute("HP")) or 0) > 0 then
				task.defer(ArenaSlamCam.floored)
				return true
			end
			return false
		end
		local want = (ar.Position + vr.Position * 1.4) / 2.4
		focus = focus:Lerp(want, if t > T.SLAM_RISE then 0.45 else 0.25)
		local push = math.clamp(t / total, 0, 1) * 1.5 -- (a slow push in)
		local eye = Vector3.new(mid0.X, floorY + LOW, mid0.Z) + side * (SIDE - push) + fwd * 1.5
		c.CFrame = CFrame.lookAt(clear(mid0, eye), focus)
		return true
	end)
end

return ArenaSlamCam
