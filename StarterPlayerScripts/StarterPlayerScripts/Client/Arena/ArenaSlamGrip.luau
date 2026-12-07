--!strict
-- SLAM GRIP (7 Dec, owner: "when you slam someone you must really take hold of the hips, not just watch the other one
-- fly"; T.SLAM_HIP). On every screen, while a SLAM2 lift runs, the slammer's two hands are pulled onto the slammed
-- one's hips by IKControls (the arms bend to reach them, on top of the SlamLift animation): the left hand on one side
-- of the hips, the right hand on the other, all the way up over the head and down to the floor. Then they let go.
-- Works on players and bots alike (R15 arms); a rig without them is left alone.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))

local ArenaSlamGrip = {}

local running: { [Model]: number } = {}

local function part(m: Model, name: string): BasePart?
	local p = m:FindFirstChild(name)
	return if p and p:IsA("BasePart") then p else nil
end

-- the slammer `att` holds `vic` by the hips for `seconds`
function ArenaSlamGrip.grip(att: any, vic: any, seconds: number)
	local cfg = (T :: any).SLAM_HIP
	if not cfg or typeof(att) ~= "Instance" or typeof(vic) ~= "Instance" or not att:IsA("Model") or not vic:IsA("Model") then
		return
	end
	local a, v = att :: Model, vic :: Model
	local hum = a:FindFirstChildOfClass("Humanoid")
	local hips = part(v, "LowerTorso") or part(v, "HumanoidRootPart")
	if not hum or not hips then
		return
	end
	local token = (running[a] or 0) + 1
	running[a] = token
	-- two grip points on the hips: the slammed one faces the slammer, so its right side is the slammer's left
	local made: { Instance } = {}
	local iks: { IKControl } = {}
	for _, side in { { "Left", 1 }, { "Right", -1 } } do
		local upper = part(a, side[1] .. "UpperArm")
		local hand = part(a, side[1] .. "Hand")
		if upper and hand then
			local at = Instance.new("Attachment")
			at.Name = "SlamGrip" .. side[1]
			at.Position = Vector3.new((side[2] :: number) * cfg.side, 0, 0)
			at.Parent = hips
			table.insert(made, at)
			local ik = Instance.new("IKControl")
			ik.Name = "SlamGrip" .. side[1]
			ik.Type = Enum.IKControlType.Position
			ik.ChainRoot = upper
			ik.EndEffector = hand
			ik.Target = at
			ik.Weight = 0
			ik.SmoothTime = 0.03
			ik.Priority = 10
			ik.Parent = hum
			table.insert(made, ik)
			table.insert(iks, ik)
		end
	end
	if #iks == 0 then
		for _, x in made do
			x:Destroy()
		end
		return
	end
	-- in fast, held, out again
	local t0 = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local dt = os.clock() - t0
		local w
		if running[a] ~= token or not a.Parent or not v.Parent or dt > seconds + cfg.release then
			w = -1
		elseif dt < cfg.reach then
			w = dt / cfg.reach
		elseif dt > seconds then
			w = 1 - (dt - seconds) / cfg.release
		else
			w = 1
		end
		if w < 0 then
			if conn then
				conn:Disconnect()
			end
			for _, x in made do
				x:Destroy()
			end
			if running[a] == token then
				running[a] = nil
			end
			return
		end
		for _, ik in iks do
			ik.Weight = math.clamp(w, 0, 1)
		end
	end)
end

return ArenaSlamGrip
