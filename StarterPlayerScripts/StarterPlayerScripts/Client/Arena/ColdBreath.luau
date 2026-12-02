--!strict
-- COLD BREATH (owner 2 Dec): a small white puff from the mouth of every fighter near the camera (players and bots),
-- every 2-3.5 s, faster while running or fighting. On this screen only (no network). Phones: fewer bodies.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local ColdBreath = {}

local PHONE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local RANGE = if PHONE then 45 else 70
local MAX = if PHONE then 8 else 16

local mouths: { [Model]: { e: ParticleEmitter, nextAt: number } } = {}

local function mouthOf(m: Model): ParticleEmitter?
	local head = m:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return nil
	end
	local a = head:FindFirstChild("BreathMouth") :: Attachment?
	if not a then
		local na = Instance.new("Attachment")
		na.Name = "BreathMouth"
		na.Position = Vector3.new(0, -head.Size.Y * 0.22, -head.Size.Z * 0.55)
		na.Parent = head
		a = na
	end
	local e = (a :: Attachment):FindFirstChild("Breath") :: ParticleEmitter?
	if not e then
		local ne = Instance.new("ParticleEmitter")
		ne.Name = "Breath"
		ne.Rate = 0
		ne.Texture = "rbxasset://textures/particles/smoke_main.dds"
		ne.Color = ColorSequence.new(Color3.fromRGB(245, 248, 255))
		ne.LightEmission = 0.1
		ne.LightInfluence = 0.6
		ne.Lifetime = NumberRange.new(0.7, 1.1)
		ne.Speed = NumberRange.new(1.2, 2)
		ne.SpreadAngle = Vector2.new(14, 14)
		ne.Acceleration = Vector3.new(0, 0.9, 0)
		ne.Drag = 2.5
		ne.EmissionDirection = Enum.NormalId.Front
		ne.Rotation = NumberRange.new(0, 360)
		ne.RotSpeed = NumberRange.new(-30, 30)
		ne.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 0.55) })
		ne.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.55), NumberSequenceKeypoint.new(1, 1) })
		ne.Parent = a
		e = ne
	end
	return e
end

local function fighters(): { Model }
	local out = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(out, p.Character)
		end
	end
	local bots = workspace:FindFirstChild("ArenaBots")
	if bots then
		for _, b in bots:GetChildren() do
			if b:IsA("Model") then
				table.insert(out, b)
			end
		end
	end
	return out
end

function ColdBreath.start()
	local rng = Random.new()
	task.spawn(function()
		while true do
			task.wait(0.25)
			local cam = workspace.CurrentCamera
			if cam then
				local t = os.clock()
				local near = {}
				for _, m in fighters() do
					local head = m:FindFirstChild("Head")
					if head and head:IsA("BasePart") and m:GetAttribute("Out") ~= true then
						local d = (head.Position - cam.CFrame.Position).Magnitude
						if d < RANGE then
							table.insert(near, { m = m, d = d })
						end
					end
				end
				table.sort(near, function(a, b)
					return a.d < b.d
				end)
				for i = 1, math.min(#near, MAX) do
					local m = near[i].m
					local s = mouths[m]
					if not s then
						local e = mouthOf(m)
						if e then
							s = { e = e, nextAt = t + rng:NextNumber(0, 2) }
							mouths[m] = s
						end
					end
					if s and t >= s.nextAt and s.e.Parent then
						local h = m:FindFirstChildOfClass("Humanoid")
						local busy = m:GetAttribute("Squared") == true or (h ~= nil and h.MoveDirection.Magnitude > 0.1)
						s.e:Emit(if busy then 4 else 3)
						s.nextAt = t + (if busy then rng:NextNumber(1.3, 2) else rng:NextNumber(2.2, 3.5))
					end
				end
				for m in mouths do
					if not m.Parent then
						mouths[m] = nil
					end
				end
			end
		end
	end)
end

return ColdBreath
