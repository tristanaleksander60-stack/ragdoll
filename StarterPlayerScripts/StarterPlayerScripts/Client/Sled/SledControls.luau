--!strict
-- Steering your own sled (owner spec 1: left / right / brake, made for phones first). Your screen simulates your sled
-- (the server gave it to you), so the forces are set here every frame: grip that turns sideways slide into carving,
-- a yaw torque for steering, the brake, a speed cap per sled tier, and in the air: steer spins, brake flips backwards.
-- Inputs: the Roblox thumbstick / WASD / arrows / gamepad stick (the PlayerModule's move vector), plus big LEFT,
-- RIGHT and BRAKE buttons on touch screens. Nothing here is sent to the server: it measures what the sled does.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local SledConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sled"):WaitForChild("SledConfig"))

local SledControls = {}

local player = Players.LocalPlayer
local touchSteer = 0
local touchBrake = false
local keyBrake = false
local startedAt = 0
local controlModule: any = nil
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

SledControls.speed = 0

local function mySled(): (Model?, BasePart?)
	local name = player:GetAttribute("SledName")
	local folder = workspace:FindFirstChild("Sleds")
	if type(name) ~= "string" or not folder then
		return nil, nil
	end
	local sled = folder:FindFirstChild(name)
	if not sled or not sled:IsA("Model") then
		return nil, nil
	end
	local base = sled:FindFirstChild("Base")
	return sled, if base and base:IsA("BasePart") then base else nil
end

local function moveVector(): Vector3
	if controlModule then
		local ok, v = pcall(function()
			return controlModule:GetMoveVector()
		end)
		if ok and typeof(v) == "Vector3" then
			return v
		end
	end
	return Vector3.zero
end

local function inputs(): (number, number)
	local mv = moveVector()
	local steer = math.clamp(mv.X + touchSteer, -1, 1)
	local brake = if touchBrake or keyBrake or mv.Z > 0.5 then 1 else 0
	return steer, brake
end

local function step(dt: number)
	local _, base = mySled()
	local mode = player:GetAttribute("SledMode")
	if mode ~= "Riding" then
		startedAt = 0
	end
	if not base then
		SledControls.speed = 0
		return
	end
	local drive = base:FindFirstChild("Drive") :: VectorForce?
	local turn = base:FindFirstChild("Turn") :: Torque?
	if not drive or not turn then
		return
	end
	if mode ~= "Riding" or base.Anchored then
		drive.Force = Vector3.zero
		turn.Torque = Vector3.zero
		return
	end
	if startedAt == 0 then
		startedAt = os.clock()
	end
	local sled = base.Parent :: Model
	local mass = base.AssemblyMass
	local inertia = mass * 7
	local v = base.AssemblyLinearVelocity
	local w = base.AssemblyAngularVelocity
	local speed = v.Magnitude
	SledControls.speed = speed
	local maxSpeed = (sled:GetAttribute("MaxSpeed") :: number?) or SledConfig.MAX_SPEED
	local grip = (sled:GetAttribute("Grip") :: number?) or SledConfig.GRIP
	local push = (sled:GetAttribute("Push") :: number?) or SledConfig.PUSH
	local steer, brake = inputs()
	local cf = base.CFrame

	rayParams.FilterDescendantsInstances = { sled, player.Character :: any }
	local hit = workspace:Raycast(cf.Position, -cf.UpVector * 3.2, rayParams) or workspace:Raycast(cf.Position, Vector3.new(0, -3.2, 0), rayParams)
	local force = Vector3.zero
	local torque = Vector3.zero
	if hit then
		local n = hit.Normal
		local icy = hit.Material == Enum.Material.Ice or hit.Material == Enum.Material.Glacier
		local g = if icy then SledConfig.ICE_GRIP * (grip / SledConfig.GRIP) else grip
		local right = cf.RightVector
		local look = (cf.LookVector - n * cf.LookVector:Dot(n))
		look = if look.Magnitude > 0.01 then look.Unit else cf.LookVector
		-- carve: take sideways slide away
		local lateral = v:Dot(right)
		force += -right * math.clamp(lateral * g, -120, 120) * mass
		-- brake
		if brake > 0 and speed > 2 then
			force += -v.Unit * SledConfig.BRAKE * mass
		end
		-- speed cap (drag grows with the square of speed) and a push on flat bits / the start
		if speed > 1 then
			force += -v.Unit * mass * 70 * (speed / maxSpeed) ^ 2
		end
		local forwardSpeed = v:Dot(look)
		if brake == 0 and forwardSpeed < maxSpeed * 0.55 then
			force += look * push * mass
		end
		if os.clock() - startedAt < 2.5 and forwardSpeed < 35 then
			force += look * 45 * mass
		end
		-- steer: yaw rate round the ground's normal (more grip at speed feels better on phones)
		local wantYaw = -steer * SledConfig.STEER_RATE * math.clamp(0.6 + speed / 80, 0.6, 1.4)
		local yaw = w:Dot(n)
		torque += n * (wantYaw - yaw) * inertia * 8
		-- stay flat on the snow: align the sled's up with the ground's normal, damp the wobble
		local up = cf.UpVector
		local axis = up:Cross(n)
		local s = axis.Magnitude
		if s > 1e-3 then
			torque += axis.Unit * math.asin(math.min(s, 1)) * inertia * 45
		end
		local tilt = w - n * yaw
		torque += -tilt * inertia * 6
	else
		-- airborne: steer spins round world up, brake flips backwards
		local wantYaw = -steer * SledConfig.AIR_SPIN
		torque += Vector3.yAxis * (wantYaw - w.Y) * inertia * 4
		if brake > 0 then
			local right = cf.RightVector
			torque += right * (SledConfig.AIR_SPIN - w:Dot(right)) * inertia * 4
		end
		if speed > maxSpeed * 1.4 then
			force += -v.Unit * mass * 40
		end
	end
	drive.Force = force
	turn.Torque = torque
	-- a wider view at speed
	local camera = workspace.CurrentCamera
	if camera then
		local want = 70 + math.clamp(speed - 30, 0, 60) * 0.3
		camera.FieldOfView += (want - camera.FieldOfView) * math.min(1, dt * 3)
	end
end

-- Big touch buttons (phones first): LEFT and RIGHT on the left thumb, BRAKE on the right thumb.
local function touchButtons(gui: ScreenGui)
	local function button(name: string, text: string, pos: UDim2, color: Color3): TextButton
		local b = Instance.new("TextButton")
		b.Name = name
		b.Text = text
		b.Font = Enum.Font.FredokaOne
		b.TextScaled = true
		b.TextColor3 = Color3.new(1, 1, 1)
		b.BackgroundColor3 = color
		b.BackgroundTransparency = 0.25
		b.AutoButtonColor = false
		b.Size = UDim2.fromOffset(96, 96)
		b.Position = pos
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = b
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0.22, 0)
		pad.PaddingBottom = UDim.new(0.22, 0)
		pad.Parent = b
		b.Parent = gui
		return b
	end
	local left = button("Left", "\u{25C0}", UDim2.new(0, 80, 1, -90), Color3.fromRGB(40, 90, 170))
	local right = button("Right", "\u{25B6}", UDim2.new(0, 190, 1, -90), Color3.fromRGB(40, 90, 170))
	local brakeB = button("Brake", "BRAKE", UDim2.new(1, -95, 1, -100), Color3.fromRGB(200, 50, 50))
	brakeB.Size = UDim2.fromOffset(120, 120)
	local held: { [TextButton]: boolean } = {}
	local function update()
		touchSteer = (if held[right] then 1 else 0) - (if held[left] then 1 else 0)
		touchBrake = held[brakeB] == true
		for b, on in { [left] = held[left], [right] = held[right], [brakeB] = held[brakeB] } do
			b.BackgroundTransparency = if on then 0 else 0.25
		end
	end
	for _, b in { left, right, brakeB } do
		b.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				held[b] = true
				update()
			end
		end)
		b.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				held[b] = nil
				update()
			end
		end)
	end
	local function show()
		local riding = player:GetAttribute("SledMode") == "Riding" or player:GetAttribute("SledMode") == "Waiting"
		for _, b in { left, right, brakeB } do
			b.Visible = riding and UserInputService.TouchEnabled
		end
		if not riding then
			held = {}
			update()
		end
	end
	player:GetAttributeChangedSignal("SledMode"):Connect(show)
	show()
end

function SledControls.start(gui: ScreenGui)
	task.spawn(function()
		local ok, m = pcall(function()
			local playerModule = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 10)
			return if playerModule and playerModule:IsA("ModuleScript") then (require(playerModule) :: any):GetControls() else nil
		end)
		controlModule = if ok and m then m else nil
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonL2 or input.KeyCode == Enum.KeyCode.ButtonB then
			keyBrake = true
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonL2 or input.KeyCode == Enum.KeyCode.ButtonB then
			keyBrake = false
		end
	end)
	touchButtons(gui)
	RunService.Heartbeat:Connect(step)
end

return SledControls
