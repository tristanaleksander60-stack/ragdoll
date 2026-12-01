--!strict
-- RAGDOLL FIGHTS' feel on this screen (ARENA_SPEC 4.2-4.5, 5.8): sounds (pitch varied), the white hit spark, the
-- screen shake (after the hit-stop), the red edge vignette on your own hits taken, world pops ("PARRY!", "ROOKIE"),
-- stars over an OUT body, the slam's dust ring, and THE KO CARD: the victim's own ragdoll turns X-ray (skin 85 % see-
-- through, a cyan outline, bone-white bones inside each limb, the broken ones red and pulsing twice), a short tint and
-- FOV punch, the bell and one crack per bone, then the strip at the bottom ("KNOCKOUT · 6 BONES · HOOK +$25").

local Debris = game:GetService("Debris")
local HapticService = game:GetService("HapticService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local T = require(Shared:WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local SledBones = require(Shared:WaitForChild("Sled"):WaitForChild("SledBones"))

local ArenaFx = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local shakeAmp = 0
local shakeUntil = 0
local shakeLen = 0.2
local rng = Random.new()
local sparksThisSecond = 0
local SPARK_BUDGET = if UserInputService.TouchEnabled then 10 else 24

function ArenaFx.sound(kind: string, at: Instance?, volume: number?, pitch: number?)
	local ids = (T.SOUNDS :: any)[kind] :: { number }?
	if not ids or #ids == 0 then
		return
	end
	local id = ids[rng:NextInteger(1, #ids)]
	if id == 0 then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. id
	s.Volume = volume or 0.6
	s.PlaybackSpeed = (pitch or 1) * rng:NextNumber(0.95, 1.05)
	s.RollOffMaxDistance = 140
	s.Parent = if at then at else SoundService
	s:Play()
	Debris:AddItem(s, 4)
end

function ArenaFx.shake(amp: number, len: number?)
	if amp > shakeAmp or os.clock() > shakeUntil then
		shakeAmp = amp
		shakeLen = len or 0.2
		shakeUntil = os.clock() + shakeLen
	end
end

function ArenaFx.haptic(strength: number, ms: number)
	task.spawn(function()
		pcall(function()
			local input = if UserInputService.GamepadEnabled then Enum.UserInputType.Gamepad1 else Enum.UserInputType.Touch
			local s = if input == Enum.UserInputType.Touch then strength * 0.5 else strength
			if HapticService:IsMotorSupported(input, Enum.VibrationMotor.Large) then
				HapticService:SetMotor(input, Enum.VibrationMotor.Large, s)
				task.wait(ms / 1000)
				HapticService:SetMotor(input, Enum.VibrationMotor.Large, 0)
			end
		end)
	end)
end

local function anchorAt(pos: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.WorldPosition = pos
	a.Parent = workspace.Terrain
	return a
end

function ArenaFx.spark(pos: Vector3, big: boolean, color: Color3?)
	if sparksThisSecond >= SPARK_BUDGET then
		return
	end
	sparksThisSecond += 1
	local a = anchorAt(pos)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(color or Color3.new(1, 1, 1))
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, if big then 1.4 else 0.9), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.12, 0.25)
	e.Speed = NumberRange.new(14, 26)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	e.Parent = a
	e:Emit(if big then 22 else 12)
	local flash = Instance.new("PointLight")
	flash.Color = color or Color3.new(1, 1, 1)
	flash.Range = if big then 10 else 6
	flash.Brightness = 3
	flash.Parent = a
	Debris:AddItem(a, 0.5)
	task.delay(0.06, function()
		flash:Destroy()
	end)
end

-- A word that floats up from a world point.
function ArenaFx.pop(pos: Vector3, text: string, color: Color3?, size: number?)
	local a = anchorAt(pos)
	local g = Instance.new("BillboardGui")
	g.Adornee = a
	g.Size = UDim2.fromOffset(220, 60)
	g.AlwaysOnTop = true
	g.LightInfluence = 0
	g.MaxDistance = 90
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.Text = text
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0
	l.Parent = g
	local scale = Instance.new("UIScale")
	scale.Scale = (size or 1) * 0.6
	scale.Parent = l
	g.Parent = a
	TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Back), { Scale = size or 1 }):Play()
	TweenService:Create(g, TweenInfo.new(0.8), { StudsOffset = Vector3.new(0, 2.2, 0) }):Play()
	task.delay(0.45, function()
		TweenService:Create(l, TweenInfo.new(0.35), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
	Debris:AddItem(a, 0.9)
end

-- A big word in the middle of the screen ("SLAM!", "FINISHED").
function ArenaFx.banner(text: string, color: Color3, seconds: number?)
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale(0.5, 0.32)
	l.Size = UDim2.fromScale(0.6, 0.13)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.Text = text
	l.TextColor3 = color
	l.TextStrokeTransparency = 0
	l.ZIndex = 20
	local scale = Instance.new("UIScale")
	scale.Scale = 1.6
	scale.Parent = l
	l.Parent = gui
	TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(seconds or 1.1, function()
		TweenService:Create(l, TweenInfo.new(0.3), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		Debris:AddItem(l, 0.35)
	end)
end

local vignette: Frame? = nil
function ArenaFx.hurt(strength: number)
	local v = vignette
	if not v then
		return
	end
	v.BackgroundTransparency = 1 - math.clamp(strength * 0.6, 0.15, 0.6)
	TweenService:Create(v, TweenInfo.new(0.45), { BackgroundTransparency = 1 }):Play()
end

-- Stars over an OUT body until it gets up.
function ArenaFx.stars(model: Model)
	local head = model:FindFirstChild("Head")
	if not head or head:FindFirstChild("ArenaStars") then
		return
	end
	local g = Instance.new("BillboardGui")
	g.Name = "ArenaStars"
	g.Size = UDim2.fromScale(3.4, 1.2)
	g.StudsOffset = Vector3.new(0, 1.6, 0)
	g.LightInfluence = 0
	g.MaxDistance = 100
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale(0.5, 0.5)
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.TextScaled = true
	l.Text = "\u{2B50} \u{2B50} \u{2B50}"
	l.Parent = g
	g.Parent = head
	task.spawn(function()
		local t0 = os.clock()
		while g.Parent and model:GetAttribute("Out") == true and os.clock() - t0 < 12 do
			local t = os.clock() - t0
			l.Rotation = math.sin(t * 3) * 25
			l.Position = UDim2.fromScale(0.5 + math.sin(t * 4) * 0.15, 0.5)
			RunService.RenderStepped:Wait()
		end
		g:Destroy()
	end)
end

function ArenaFx.dustRing(pos: Vector3)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(0.3, 2, 2)
	p.CFrame = CFrame.new(pos.X, pos.Y - 2.4, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
	p.Color = Color3.fromRGB(235, 238, 245)
	p.Material = Enum.Material.SmoothPlastic
	p.Transparency = 0.25
	p.Parent = workspace
	TweenService:Create(p, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { Size = Vector3.new(0.3, 18, 18), Transparency = 1 }):Play()
	Debris:AddItem(p, 0.5)
end

function ArenaFx.blink(model: Model, seconds: number)
	local h = Instance.new("Highlight")
	h.FillColor = Color3.new(1, 1, 1)
	h.OutlineTransparency = 1
	h.FillTransparency = 0.6
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = model
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < seconds and h.Parent do
			h.Enabled = not h.Enabled
			task.wait(0.1)
		end
		h:Destroy()
	end)
end

------------------------------------------------------------------------------------------------
-- the KO card

local function partOfLabel(label: string): string?
	for _, p in SledBones.PARTS do
		if table.find(p.bones, label) then
			return p.id
		end
	end
	return nil
end

local function xray(model: Model, bones: { string }, seconds: number)
	local broken: { [string]: number } = {}
	for _, b in bones do
		local p = partOfLabel(b)
		if p then
			broken[p] = (broken[p] or 0) + 1
		end
	end
	local made: { Instance } = {}
	local skins: { BasePart } = {}
	local redParts: { BasePart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			table.insert(skins, d)
			d.LocalTransparencyModifier = 0.85
			local id = SledBones.partOf(d.Name)
			if id and not d:FindFirstAncestorOfClass("Accessory") then
				local b = Instance.new("Part")
				b.Name = "XrayBone"
				b.Massless = true
				b.CanCollide = false
				b.CanQuery = false
				b.CanTouch = false
				b.CastShadow = false
				b.Material = Enum.Material.Neon
				local s = d.Size
				if id == "Head" then
					b.Shape = Enum.PartType.Ball
					b.Size = Vector3.one * math.min(s.X, s.Y) * 0.75
				elseif id == "UpperTorso" or id == "LowerTorso" then
					b.Size = Vector3.new(s.X * 0.7, s.Y * 0.8, s.Z * 0.35)
				else
					b.Size = Vector3.new(math.max(s.X * 0.32, 0.2), s.Y * 0.92, math.max(s.Z * 0.32, 0.2))
				end
				b.CFrame = d.CFrame
				b.Color = if broken[id] then T.RED else T.BONE
				local w = Instance.new("WeldConstraint")
				w.Part0 = d
				w.Part1 = b
				w.Parent = b
				b.Parent = model
				table.insert(made, b)
				if broken[id] then
					table.insert(redParts, b)
				end
			end
		elseif d:IsA("Decal") then
			(d :: any).LocalTransparencyModifier = 0.85
		end
	end
	local hl = Instance.new("Highlight")
	hl.FillTransparency = 0.85
	hl.FillColor = T.CYAN
	hl.OutlineColor = T.CYAN
	hl.OutlineTransparency = 0
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Parent = model
	table.insert(made, hl)
	-- the broken bones pulse twice
	task.spawn(function()
		for _ = 1, 2 do
			for _, b in redParts do
				TweenService:Create(b, TweenInfo.new(0.2), { Color = Color3.new(1, 1, 1) }):Play()
			end
			task.wait(0.2)
			for _, b in redParts do
				TweenService:Create(b, TweenInfo.new(0.25), { Color = T.RED }):Play()
			end
			task.wait(0.3)
		end
	end)
	task.delay(seconds, function()
		for _, x in made do
			x:Destroy()
		end
		for _, s in skins do
			if s.Parent then
				s.LocalTransparencyModifier = 0
			end
		end
		for _, d in model:GetDescendants() do
			if d:IsA("Decal") then
				(d :: any).LocalTransparencyModifier = 0
			end
		end
	end)
end

local function strip(title: string, count: number, sub: string, bones: { string })
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 1)
	f.Position = UDim2.new(0.5, 0, 1, 40)
	f.Size = UDim2.fromOffset(560, 118)
	f.BackgroundColor3 = T.INK
	f.BackgroundTransparency = 0.08
	f.ZIndex = 30
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 16)
	c.Parent = f
	local st = Instance.new("UIStroke")
	st.Color = T.CYAN
	st.Thickness = 2
	st.Parent = f
	local sc = Instance.new("UISizeConstraint")
	sc.MaxSize = Vector2.new(560, 118)
	sc.Parent = f
	local icon = Instance.new("TextLabel")
	icon.Size = UDim2.fromOffset(100, 100)
	icon.Position = UDim2.fromOffset(10, 9)
	icon.BackgroundTransparency = 1
	icon.TextScaled = true
	icon.Text = "\u{1F9B4}"
	icon.ZIndex = 31
	icon.Parent = f
	local n = Instance.new("TextLabel")
	n.Size = UDim2.fromOffset(70, 54)
	n.Position = UDim2.fromOffset(62, 52)
	n.BackgroundTransparency = 1
	n.Font = Enum.Font.FredokaOne
	n.TextScaled = true
	n.TextColor3 = T.CYAN
	n.TextStrokeTransparency = 0
	n.Text = tostring(count)
	n.ZIndex = 32
	n.Parent = f
	local t = Instance.new("TextLabel")
	t.Size = UDim2.new(1, -150, 0, 46)
	t.Position = UDim2.fromOffset(140, 12)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextColor3 = Color3.new(1, 1, 1)
	t.Text = title
	t.ZIndex = 31
	t.Parent = f
	local s = Instance.new("TextLabel")
	s.Size = UDim2.new(1, -150, 0, 26)
	s.Position = UDim2.fromOffset(140, 58)
	s.BackgroundTransparency = 1
	s.Font = Enum.Font.GothamBold
	s.TextScaled = true
	s.TextXAlignment = Enum.TextXAlignment.Left
	s.TextColor3 = T.GOLD
	s.Text = sub
	s.ZIndex = 31
	s.Parent = f
	local list = {}
	for i = 1, math.min(4, #bones) do
		table.insert(list, bones[i])
	end
	local b = Instance.new("TextLabel")
	b.Size = UDim2.new(1, -150, 0, 20)
	b.Position = UDim2.fromOffset(140, 88)
	b.BackgroundTransparency = 1
	b.Font = Enum.Font.Gotham
	b.TextScaled = true
	b.TextXAlignment = Enum.TextXAlignment.Left
	b.TextColor3 = Color3.fromRGB(200, 205, 215)
	b.Text = table.concat(list, " \u{00B7} ") .. (if #bones > 4 then " \u{00B7} +" .. (#bones - 4) else "")
	b.ZIndex = 31
	b.Parent = f
	f.Parent = gui
	TweenService:Create(f, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 1, -150) }):Play()
	task.delay(2.4, function()
		TweenService:Create(f, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.new(0.5, 0, 1, 140) }):Play()
		Debris:AddItem(f, 0.35)
	end)
end

function ArenaFx.ko(data: { [string]: any })
	local victim = data.v :: Model?
	local attacker = data.a :: Model?
	local me = player.Character
	local mine = me ~= nil and (me == attacker or me == victim)
	local root = victim and victim:FindFirstChild("HumanoidRootPart") :: BasePart?
	local near = false
	if root and me then
		local myRoot = me:FindFirstChild("HumanoidRootPart") :: BasePart?
		near = myRoot ~= nil and (myRoot.Position - root.Position).Magnitude <= 40
	end
	local bones = if type(data.bones) == "table" then data.bones else {}
	if root then
		ArenaFx.sound("bell", root, 0.7)
		for i = 1, math.min(#bones, 7) do
			task.delay(0.15 + i * 0.08, ArenaFx.sound, "crack", root, 0.45)
		end
		if data.slam then
			ArenaFx.sound("crowd", root, 0.5)
		end
	end
	if victim then
		ArenaFx.stars(victim)
	end
	if not (mine or near) or not victim then
		return
	end
	xray(victim, bones, 2.5)
	ArenaFx.shake(0.45, 0.3)
	-- the slow-mo feel: a short cool tint and a FOV punch (the physics keeps its speed)
	local cc = Instance.new("ColorCorrectionEffect")
	cc.TintColor = Color3.fromRGB(190, 225, 255)
	cc.Saturation = -0.4
	cc.Contrast = 0.2
	cc.Parent = Lighting
	TweenService:Create(cc, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Saturation = 0, Contrast = 0, TintColor = Color3.new(1, 1, 1) }):Play()
	Debris:AddItem(cc, 0.65)
	local cam = workspace.CurrentCamera
	if cam then
		local fov = cam.FieldOfView
		cam.FieldOfView = fov - 10
		TweenService:Create(cam, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { FieldOfView = fov }):Play()
	end
	if mine then
		ArenaFx.haptic(1, 200)
		if me == attacker then
			local cash = tonumber(data.cash) or 0
			strip("KNOCKOUT \u{00B7} " .. #bones .. " BONES", #bones, tostring(data.label or "") .. (if cash > 0 then "  +$" .. cash else ""), bones)
			ArenaFx.banner("KNOCKOUT!", T.GOLD, 1)
		else
			strip("KNOCKED OUT BY " .. string.upper(tostring(data.an or "")), #bones, #bones .. " BONES \u{00B7} GET UP OR GET FINISHED", bones)
		end
	end
end

function ArenaFx.start(parent: ScreenGui)
	gui = parent
	local v = Instance.new("Frame")
	v.Name = "HurtVignette"
	v.Size = UDim2.fromScale(1, 1)
	v.BackgroundColor3 = T.RED
	v.BackgroundTransparency = 1
	v.BorderSizePixel = 0
	v.ZIndex = 1
	-- (a soft red edge left and right: the UIGradient clears the middle)
	local g = Instance.new("UIGradient")
	g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.25, 0.85), NumberSequenceKeypoint.new(0.75, 0.85), NumberSequenceKeypoint.new(1, 0) })
	g.Parent = v
	v.Parent = gui
	vignette = v
	task.spawn(function()
		while true do
			task.wait(1)
			sparksThisSecond = 0
		end
	end)
	RunService:BindToRenderStep("ArenaShake", Enum.RenderPriority.Camera.Value + 2, function()
		local t = os.clock()
		if t < shakeUntil then
			local cam = workspace.CurrentCamera
			local k = (shakeUntil - t) / shakeLen
			local a = shakeAmp * k
			cam.CFrame *= CFrame.new(rng:NextNumber(-a, a) * 0.5, rng:NextNumber(-a, a) * 0.5, 0) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-a, a) * 2))
		end
	end)
end

return ArenaFx
