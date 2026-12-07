--!strict
-- SLAM CAM and DOWN CAM (7 Dec, T.SLAM2 / T.HIT2, the owner's reference SQUARE UP). A slam cuts both fighters' screens
-- from first person to a LOW side shot near the ground that looks up at the lift and falls with the body. The one on the
-- floor with life left (a slam or a drop kick) then sees their own body from above until they stand. The view you had is
-- put back, so you still look the way you looked before. One render bind; nothing runs between shots.
-- KO CAM (T.KO2, part B): knocked out, you see your own body fall from the side (after a slam the side shot is already
-- there), then straight from above, the head up the screen; when a foot comes the camera sinks to the ground beside you,
-- and after the finish it goes back up until your new body.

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
local KO_SIDE = 7.5 -- studs to the side while the body falls
local KO_FALL = 0.5 -- s of the fall seen from the side
local KO_EASE = 0.3 -- s from there to straight above
local KO_UP = 7.5 -- studs over the body
local KO_LOW_OUT = 5.5 -- studs beside it when the foot comes
local KO_SINK = 0.28 -- s down to the ground (a stomp takes 0.25 to land)
local KO_LOW = 0.35 -- s on the ground after the finish
local KO_MAX = 10 -- s at most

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
local koWait = false -- (a slam was the KO: its side shot holds through the impact frame)
local sideUntil = 0 -- (the side shot of a slam on you runs until then)

-- no body is ever a wall
local function skipBodies()
	local skip: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	local bots = workspace:FindFirstChild("ArenaBots")
	if bots then
		table.insert(skip, bots)
	end
	wall.FilterDescendantsInstances = skip
end

-- `from` to `to`, stopped in front of a wall
local function clear(from: Vector3, to: Vector3): Vector3
	local hit = workspace:Raycast(from, to - from, wall)
	return if hit then hit.Position + hit.Normal * 0.4 else to
end

-- NEVER UNDER THE GROUND (7 Dec, owner: "sometimes you see under the ground"): the floor under a point (from a little over
-- it, so a body that has sunk in still finds the floor above it), and a camera kept over it
local CLEAR_OF_FLOOR = 0.7
local function floorUnder(p: Vector3, up: number): number?
	local hit = workspace:Raycast(p + Vector3.new(0, up, 0), Vector3.new(0, -up - 12, 0), wall)
	return if hit then hit.Position.Y else nil
end
local function lift(p: Vector3): Vector3 -- (what the camera looks at: at least lying height over the floor)
	local y = floorUnder(p, 2.5)
	return if y and p.Y < y + 0.5 then Vector3.new(p.X, y + 0.5, p.Z) else p
end
function ArenaSlamCam.over(cf: CFrame, at: Vector3): CFrame
	local y = floorUnder(Vector3.new(cf.X, math.max(cf.Y, at.Y), cf.Z), 2)
	if y and cf.Y < y + CLEAR_OF_FLOOR then
		return CFrame.new(cf.X, y + CLEAR_OF_FLOOR, cf.Z) * cf.Rotation
	end
	return cf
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
		if t > DOWN_MAX or player.Character ~= char or not at:IsDescendantOf(workspace) or (t > 0.2 and (char:GetAttribute("Out") ~= true or (tonumber(char:GetAttribute("HP")) or 0) <= 0)) then
			return false
		end
		focus = lift(focus:Lerp(at.Position, 0.2))
		local goal = CFrame.lookAt(clear(focus + Vector3.new(0, 1, 0), focus + Vector3.new(0, DOWN_UP, 0) - look * DOWN_BACK), focus)
		local k = math.clamp(t / EASE, 0, 1)
		c.CFrame = ArenaSlamCam.over(from:Lerp(goal, k * k * (3 - 2 * k)), focus)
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
	-- (7 Dec, owner: "the one filming is in the way when you watch the slam") the lesson's filmer near the two is hidden on
	-- this screen for the shot (rays pass through him, so the camera may stand right behind him)
	local near: { Instance } = workspace:GetChildren()
	local botsFolder = workspace:FindFirstChild("ArenaBots")
	if botsFolder then
		for _, m in botsFolder:GetChildren() do
			table.insert(near, m)
		end
	end
	for _, m in near do
		if m.Name == "LessonFilmer" and m:IsA("Model") and (m:GetPivot().Position - mid0).Magnitude < 25 then
			local was: { [Instance]: any } = {}
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") or d:IsA("Decal") then
					was[d] = (d :: any).LocalTransparencyModifier;
					(d :: any).LocalTransparencyModifier = 1
				elseif d:IsA("BillboardGui") or d:IsA("Light") then
					was[d] = (d :: any).Enabled;
					(d :: any).Enabled = false
				end
			end
			task.delay(total + AFTER + 0.6, function()
				for d, v in was do
					if d.Parent then
						if d:IsA("BillboardGui") or d:IsA("Light") then
							(d :: any).Enabled = v
						else
							(d :: any).LocalTransparencyModifier = v
						end
					end
				end
			end)
		end
	end
	local isVic = vic == player.Character
	local focus = mid0
	koWait = false
	sideUntil = if isVic then os.clock() + total + AFTER else 0
	begin(function(c: Camera, t: number): boolean
		if not ar.Parent or not vr.Parent then
			return false
		end
		if t > total + AFTER and not (koWait and t < total + AFTER + 0.5) then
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
		c.CFrame = ArenaSlamCam.over(CFrame.lookAt(clear(mid0, eye), focus), mid0)
		return true
	end)
end

local lowUntil = 0 -- the KO camera is down on the ground until then

-- `att` lifts a foot: over you, the KO camera sinks to the ground beside your body
function ArenaSlamCam.foot(att: any)
	local a, me = rootOf(att), rootOf(player.Character)
	if a and me and (a.Position - me.Position).Magnitude <= T.MOVES.Stomp.range + 3 then
		lowUntil = os.clock() + 0.7
	end
end
function ArenaSlamCam.finished()
	lowUntil = os.clock() + KO_LOW
end

-- the eyes of someone knocked out are shut (faces that can move only; a painted face stays as it is)
function ArenaSlamCam.eyes(m: any, shut: boolean)
	if typeof(m) ~= "Instance" then
		return
	end
	local head = (m :: Instance):FindFirstChild("Head")
	local face = head and head:FindFirstChildOfClass("FaceControls")
	if face then
		pcall(function()
			(face :: any).LeftEyeClosed = if shut then 1 else 0;
			(face :: any).RightEyeClosed = if shut then 1 else 0
		end)
	end
end

local function overBody(afterSlam: boolean)
	local char = player.Character
	local root = rootOf(char)
	if not char or not root or not workspace.CurrentCamera then
		return
	end
	skipBodies()
	local chest = char:FindFirstChild("UpperTorso")
	local at = if chest and chest:IsA("BasePart") then chest else root
	local function flat(v: Vector3, other: Vector3): Vector3
		local f = Vector3.new(v.X, 0, v.Z)
		return if f.Magnitude > 0.35 then f.Unit else other
	end
	local camLook = (workspace.CurrentCamera :: Camera).CFrame.LookVector
	local headWay = flat(at.CFrame.UpVector, flat(camLook, Vector3.new(0, 0, -1)))
	local focus = at.Position
	-- the side with the most room (for the fall and for the ground shot)
	local across = flat(camLook, headWay):Cross(Vector3.yAxis)
	local function room(dir: Vector3): number
		local hit = workspace:Raycast(focus, dir * KO_SIDE, wall)
		return if hit then hit.Distance else KO_SIDE
	end
	local side = if room(across) >= room(-across) then across else -across
	local low = 0
	local last = 0
	lowUntil = 0
	begin(function(c: Camera, t: number): boolean
		if t > KO_MAX or player.Character ~= char or not at:IsDescendantOf(workspace) or (t > 0.3 and char:GetAttribute("Out") ~= true) then
			return false
		end
		local dt = math.min(t - last, 0.1)
		last = t
		focus = lift(focus:Lerp(at.Position, 1 - math.exp(-12 * dt)))
		local want = flat(at.CFrame.UpVector, headWay)
		headWay = flat(headWay:Lerp(want, 1 - math.exp(-5 * dt)), headWay)
		local height = KO_UP - math.min(t, 4) * 0.25 -- (a slow push in)
		local above = CFrame.lookAt(clear(focus + Vector3.new(0, 0.8, 0), focus + Vector3.new(0, height, 0) - headWay * 0.6), focus, headWay)
		local k = if afterSlam then 1 else math.clamp((t - KO_FALL) / KO_EASE, 0, 1)
		k = k * k * (3 - 2 * k)
		local cf = above
		if k < 1 then
			local fall = CFrame.lookAt(clear(focus, focus + side * KO_SIDE + Vector3.new(0, 1.8, 0)), focus)
			cf = if k <= 0 then fall else fall:Lerp(above, k)
		end
		low = math.clamp(low + (if os.clock() < lowUntil then dt else -dt) / KO_SINK, 0, 1)
		if low > 0 then
			local ground = CFrame.lookAt(clear(focus + Vector3.new(0, 0.8, 0), focus + side * KO_LOW_OUT + Vector3.new(0, 0.5, 0)), focus + Vector3.new(0, 0.9, 0))
			cf = cf:Lerp(ground, low * low * (3 - 2 * low))
		end
		c.CFrame = ArenaSlamCam.over(cf, focus)
		return true
	end)
end

-- You were knocked out.
function ArenaSlamCam.knocked()
	if os.clock() >= sideUntil then
		overBody(false)
		return
	end
	koWait = true
	local mine = token
	task.delay(T.KO_IMPACT, function()
		koWait = false
		sideUntil = 0
		if token == mine then
			overBody(true) -- (a hard cut, as the colours come back for a blink)
		end
	end)
end

return ArenaSlamCam
