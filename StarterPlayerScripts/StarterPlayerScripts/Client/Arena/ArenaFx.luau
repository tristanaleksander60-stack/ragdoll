--!strict
-- RAGDOLL FIGHTS' feel on this screen (ARENA_SPEC 4.2-4.5, 5.8): sounds (pitch varied), the white hit spark, the
-- screen shake (after the hit-stop), the red edge vignette on your own hits taken, world pops ("PARRY!", "ROOKIE"),
-- stars over an OUT body, the slam's dust ring, and THE KO CARD: the victim's own ragdoll turns X-ray (skin 85 % see-
-- through, a cyan outline, bone-white bones inside each limb, the broken ones red and pulsing twice), a short tint and
-- FOV punch, the bell and one crack per bone, then the KO card at the bottom: a 3D X-ray figure of the body with its
-- bones, the broken ones red, and every spot your hits landed with how many times ("KNOCKOUT · 6 BONES · HOOK +$25").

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
local ArenaSigns = require(script.Parent:WaitForChild("ArenaSigns"))
local ArenaLayout = require(script.Parent:WaitForChild("ArenaLayout"))

local ArenaFx = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local shakeAmp = 0
local shakeUntil = 0
local shakeLen = 0.2
local rng = Random.new()
local sparksThisSecond = 0
local SPARK_BUDGET = if UserInputService.TouchEnabled then 10 else 24

-- THE WORLD GOES DULL while you are down (7 Dec, T.KO2, SQUARE UP): every fight sound runs through one group; `muffle` takes
-- its highs away and brings them back. `dry` = your own head's sounds (the heart, the replay), never muffled.
local sfx = Instance.new("SoundGroup")
sfx.Name = "ArenaSfx"
local dull = Instance.new("EqualizerSoundEffect")
dull.HighGain, dull.MidGain, dull.LowGain = 0, 0, 0
dull.Enabled = false
dull.Parent = sfx
sfx.Parent = SoundService
local dullRun = 0
function ArenaFx.muffle(on: boolean, seconds: number)
	dullRun += 1
	local mine = dullRun
	dull.Enabled = true
	TweenService:Create(dull, TweenInfo.new(seconds), { HighGain = if on then -40 else 0, MidGain = if on then -14 else 0 }):Play()
	if not on then
		task.delay(seconds + 0.05, function()
			if dullRun == mine then
				dull.Enabled = false
			end
		end)
	end
end

function ArenaFx.sound(kind: string, at: Instance?, volume: number?, pitch: number?, dry: boolean?)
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
	local vol = (volume or 0.6) * ArenaFx.settings.master * ArenaFx.settings.sfx
	s.Volume = vol
	s.PlaybackSpeed = (pitch or 1) * rng:NextNumber(0.95, 1.05)
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = (T :: any).SOUND_ROLLOFF.min
	s.RollOffMaxDistance = (T :: any).SOUND_ROLLOFF.max
	-- HIT SOUND SHAPE (ArenaTuning.SOUND_SHAPE): less bright crack, more body, the tail cut short with a fade
	local shape = ((T :: any).SOUND_SHAPE :: any)[kind]
	if shape then
		local eq = Instance.new("EqualizerSoundEffect")
		eq.LowGain = shape.low
		eq.MidGain = shape.mid
		eq.HighGain = shape.high
		eq.Parent = s
		task.delay(shape.cut, function()
			if s.Parent then
				TweenService:Create(s, TweenInfo.new(0.08), { Volume = 0 }):Play()
			end
		end)
	end
	if not dry then
		s.SoundGroup = sfx
	end
	s.Parent = if at then at else SoundService
	s:Play()
	Debris:AddItem(s, 4)
end

-- the player's saved SETTINGS (phase 12) as 0..1 scales (ArenaMenus sets them from the profile)
ArenaFx.settings = { master = 1, sfx = 1, shake = 1, flashes = 1 }

function ArenaFx.shake(amp: number, len: number?)
	amp *= ArenaFx.settings.shake
	if amp <= 0 then
		return
	end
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
	-- (7 Dec, owner: "far too many particles when you hit someone", T.HIT_SPARK; replaces the fixed 12-22 sparks, 5-12
	-- stars and the bright flash) a hit is a small burst now
	local hs = (T :: any).HIT_SPARK
	-- (7 Dec, HIT2: SQUARE UP) a clean hit throws orange stars that hang in the air a moment
	if (T :: any).HIT2 and not color then
		color = Color3.fromRGB(255, 190, 110)
		local st = Instance.new("ParticleEmitter")
		st.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		st.Color = ColorSequence.new(Color3.fromRGB(255, 225, 170), Color3.fromRGB(255, 140, 50))
		st.LightEmission = 1
		st.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.12, (if big then 1.5 else 0.9) * (if hs then hs.size else 1)), NumberSequenceKeypoint.new(1, 0) })
		st.Lifetime = NumberRange.new(0.45, 0.95)
		st.Speed = NumberRange.new(5, if big then 16 else 10)
		st.Drag = 4
		st.Acceleration = Vector3.new(0, -5, 0)
		st.Rotation = NumberRange.new(0, 90)
		st.SpreadAngle = Vector2.new(180, 180)
		st.Rate = 0
		st.Parent = a
		st:Emit(if hs then (if big then hs.starsBig else hs.stars) elseif UserInputService.TouchEnabled then (if big then 7 else 3) else (if big then 12 else 5))
	end
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(color or Color3.new(1, 1, 1))
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, (if big then 1.4 else 0.9) * (if hs then hs.size else 1)), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.12, 0.25)
	e.Speed = NumberRange.new(14, 26)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	e.Parent = a
	e:Emit(if hs then (if big then hs.sparksBig else hs.sparks) elseif big then 22 else 12)
	local flash = Instance.new("PointLight")
	flash.Color = color or Color3.new(1, 1, 1)
	flash.Range = if big then 10 else 6
	flash.Brightness = if hs then hs.flash else 3
	flash.Parent = a
	Debris:AddItem(a, if (T :: any).HIT2 then 1.1 else 0.5) -- (the stars live up to 0.95 s)
	task.delay(0.06, function()
		flash:Destroy()
	end)
end

-- A word that floats up from a world point.
-- The PERFECT DUCK's slow-motion look on your own screen (0.6 s): the colour drains, the view squeezes in a little,
-- then both ease back. Cheap: one ColorCorrectionEffect (kept, off between uses) and the camera's FOV.
local slowCC: ColorCorrectionEffect? = nil
local slowRun = 0
function ArenaFx.slowmo()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local cc = slowCC
	if not cc or not cc.Parent then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "PerfectSlowmo"
		cc.Parent = cam
		slowCC = cc
	end
	local c = cc :: ColorCorrectionEffect
	slowRun += 1
	local mine = slowRun
	c.Enabled = true
	c.Saturation = -0.75
	c.Contrast = 0.15
	c.TintColor = Color3.fromRGB(215, 240, 255)
	local fov = cam.FieldOfView
	TweenService:Create(cam, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = fov - 7 }):Play()
	task.delay(0.3, function()
		TweenService:Create(cam, TweenInfo.new(0.35, Enum.EasingStyle.Sine), { FieldOfView = fov }):Play()
		TweenService:Create(c, TweenInfo.new(0.35, Enum.EasingStyle.Sine), { Saturation = 0, Contrast = 0, TintColor = Color3.new(1, 1, 1) }):Play()
		task.delay(0.4, function()
			if slowRun == mine then
				c.Enabled = false
			end
		end)
	end)
end

function ArenaFx.pop(pos: Vector3, text: string, color: Color3?, size: number?)
	text = ArenaSigns.word(text) -- (7 Dec, owner: pictures, not words)
	if text == "" then
		return
	end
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
	l.Font = Enum.Font.LuckiestGuy -- (3 Dec: the theme's letters and outline)
	l.TextScaled = true
	l.Text = text
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 1
	local pst = Instance.new("UIStroke")
	pst.Color = Color3.fromRGB(10, 10, 12)
	pst.Thickness = 2.5
	pst.Parent = l
	l.Parent = g
	local scale = Instance.new("UIScale")
	scale.Scale = (size or 1) * 0.6
	scale.Parent = l
	g.Parent = a
	TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Back), { Scale = size or 1 }):Play()
	TweenService:Create(g, TweenInfo.new(0.8), { StudsOffset = Vector3.new(0, 2.2, 0) }):Play()
	task.delay(0.45, function()
		TweenService:Create(l, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
		TweenService:Create(pst, TweenInfo.new(0.35), { Transparency = 1 }):Play()
	end)
	Debris:AddItem(a, 0.9)
end

-- QUIET WHILE KNOCKED OUT ON A PHONE (2 Dec, owner: "remove the notifications in the middle of the screen on mobile
-- when you are knocked out; you cannot see what comes because they all come at once"). From your own KO until you
-- get up, respawn or 8 s pass, a phone shows only the eyes and the KO card: no big banners, no toasts; the RUN IT
-- BACK banner waits until you are up (ArenaPayback).
local myKoChar: Model? = nil
local myKoAt = -100
function ArenaFx.setKnocked(on: boolean)
	myKoChar = if on then player.Character else nil
	myKoAt = os.clock()
end
function ArenaFx.quietKO(): boolean
	local phone = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	return phone and myKoChar ~= nil and myKoChar == player.Character and os.clock() - myKoAt < 8
end

-- A big word in the middle of the screen ("SLAM!", "FINISHED").
local lastBanner: TextLabel? = nil
function ArenaFx.banner(text: string, color: Color3, seconds: number?)
	if ArenaFx.quietKO() then
		return
	end
	-- (7 Dec, T.NO_OVERLAP) one word banner at a time (a new one takes the old one's place), and none on top of the
	-- PAYBACK banner or an offer card: it waits a moment for the top to be free, or is dropped
	if (T :: any).NO_OVERLAP then
		if ArenaLayout.busy("top", "banner") then
			ArenaLayout.whenFree("top", function()
				ArenaFx.banner(text, color, seconds)
			end, 1.5, "banner")
			return
		end
		if lastBanner and lastBanner.Parent then
			lastBanner:Destroy()
		end
	end
	text = ArenaSigns.word(text)
	if text == "" then
		return
	end
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	-- (2 Dec, owner: "texts take far too much room") a third of the old size, high up, out of the fight's way
	-- (3 Dec, owner: "every notification in our theme") the theme's LuckiestGuy capitals with a thick black outline,
	-- no emoji, a little smaller and higher
	l.Position = UDim2.fromScale(0.5, 0.2)
	l.Size = UDim2.fromScale(0.3, if ArenaSigns.on then 0.11 else 0.055)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.LuckiestGuy
	l.TextScaled = true
	local clean = {}
	for _, c in utf8.codes(text) do
		if ArenaSigns.on or c < 0x2190 then
			table.insert(clean, utf8.char(c))
		end
	end
	l.Text = string.upper((string.gsub(table.concat(clean), "^%s+", "")))
	l.TextColor3 = color
	l.TextStrokeTransparency = 1
	local bst = Instance.new("UIStroke")
	bst.Color = Color3.fromRGB(10, 10, 12)
	bst.Thickness = 3
	bst.Parent = l
	l.ZIndex = 20
	local scale = Instance.new("UIScale")
	scale.Scale = 1.6
	scale.Parent = l
	l.Parent = gui
	lastBanner = l
	if (T :: any).NO_OVERLAP then
		ArenaLayout.hold("top", "banner", (seconds or 1.1) + 0.35, l)
	end
	TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(seconds or 1.1, function()
		TweenService:Create(l, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
		TweenService:Create(bst, TweenInfo.new(0.3), { Transparency = 1 }):Play()
		Debris:AddItem(l, 0.35)
	end)
end

-- (7 Dec, owner: "NOT ENOUGH CASH must come up in the middle of the screen, it cannot be seen behind the menus") a
-- word on a dark plate in the very middle, on its own screen above every menu window (DisplayOrder 60)
local centerGui: ScreenGui? = nil
function ArenaFx.center(text: string, color: Color3, seconds: number?)
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return
	end
	local g = centerGui
	if not g or not g.Parent then
		local ng = Instance.new("ScreenGui")
		ng.Name = "CenterNotice"
		ng.ResetOnSpawn = false
		ng.IgnoreGuiInset = true
		ng.DisplayOrder = 60
		ng.Parent = pg
		centerGui = ng
		g = ng
	end
	local sg = g :: ScreenGui
	sg:ClearAllChildren()
	local plate = Instance.new("Frame")
	plate.AnchorPoint = Vector2.new(0.5, 0.5)
	plate.Position = UDim2.fromScale(0.5, 0.5)
	-- (7 Dec, T.NO_OVERLAP: 0.42 wide reached under the GET BACKUP card on the right) 0.34 wide, the middle only
	plate.Size = if (T :: any).NO_OVERLAP then UDim2.fromScale(0.34, 0.08) else UDim2.fromScale(0.42, 0.1)
	plate.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
	plate.BackgroundTransparency = 0.15
	plate.Parent = sg
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 6
	ar.Parent = plate
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.25, 0)
	c.Parent = plate
	local st = Instance.new("UIStroke")
	st.Color = color
	st.Thickness = 3
	st.Parent = plate
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(0.92, 0.7)
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale(0.5, 0.5)
	l.Font = Enum.Font.LuckiestGuy
	l.TextScaled = true
	l.TextColor3 = color
	l.Text = string.upper(text)
	l.Parent = plate
	local sc = Instance.new("UIScale")
	sc.Scale = 1.3
	sc.Parent = plate
	TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	ArenaLayout.hold("center", "notice", seconds or 1.6, plate)
	task.delay(seconds or 1.6, function()
		if plate.Parent then
			plate:Destroy()
		end
	end)
end

local vignette: Frame? = nil
-- HIT2: soft edges round the whole screen (four gradient frames, off between uses): warm red when you are hit, dark on a
-- DROP KICK
local softEdges: { Frame } = {}
local function edgeFlash(color: Color3, alpha: number, seconds: number)
	for _, f in softEdges do
		f.BackgroundColor3 = color
		f.BackgroundTransparency = 1 - alpha
		TweenService:Create(f, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
	end
end
function ArenaFx.dark(seconds: number)
	edgeFlash(Color3.new(0, 0, 0), 0.75 * ArenaFx.settings.flashes, seconds)
end
function ArenaFx.hurt(strength: number)
	if (T :: any).HIT2 and #softEdges > 0 then
		edgeFlash(Color3.fromRGB(150, 38, 20), math.clamp(strength * 0.7, 0.2, 0.7), 0.4)
		return
	end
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

-- HEAVY MOVE TELEGRAPH (2 Dec, fight polish 3): a hot orange glow builds over the striker's body during the move's
-- startup and snaps off at the strike. One Highlight per striker, reused.
local glows: { [Model]: Highlight } = setmetatable({}, { __mode = "k" }) :: any
function ArenaFx.telegraph(model: Model, startup: number)
	local hl = glows[model]
	if not hl or not hl.Parent then
		hl = Instance.new("Highlight")
		hl.Name = "Telegraph"
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.FillColor = Color3.fromRGB(255, 120, 30)
		hl.OutlineColor = Color3.fromRGB(255, 200, 60)
		hl.Adornee = model
		hl.Parent = model
		glows[model] = hl
	end
	local h = hl :: Highlight
	h.Enabled = true
	h.FillTransparency = 1
	h.OutlineTransparency = 0.6
	TweenService:Create(h, TweenInfo.new(math.max(0.05, startup), Enum.EasingStyle.Quad, Enum.EasingDirection.In), { FillTransparency = 0.45, OutlineTransparency = 0 }):Play()
	task.delay(startup + 0.06, function()
		TweenService:Create(h, TweenInfo.new(0.15), { FillTransparency = 1, OutlineTransparency = 1 }):Play()
		task.delay(0.16, function()
			if h.FillTransparency >= 0.99 then
				h.Enabled = false
			end
		end)
	end)
end

-- THE STOMP'S GROUND SHATTER (2 Dec, owner: "small earthquakes and the ground smashing under"): dark cracks run out
-- from under the body, chunks of the floor jump up and drop back tilted, and the camera quakes for everyone near
-- (harder the closer). All anchored and tweened (no physics); gone after 4 s.
function ArenaFx.groundCrack(pos: Vector3, body: Instance?)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local ex: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ex, p.Character)
		end
	end
	local bots = workspace:FindFirstChild("ArenaBots")
	if bots then
		table.insert(ex, bots)
	end
	if body then
		table.insert(ex, body)
	end
	rp.FilterDescendantsInstances = ex
	local hit = workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0), rp)
	local floor = if hit then hit.Position else pos - Vector3.new(0, 2.5, 0)
	local base = if hit and hit.Instance:IsA("BasePart") then hit.Instance.Color else Color3.fromRGB(150, 150, 155)
	local holder = Instance.new("Folder")
	holder.Name = "GroundCrack"
	holder.Parent = workspace
	local rng = Random.new()
	local parts: { BasePart } = {}
	local function piece(size: Vector3, cf: CFrame, color: Color3): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = Enum.Material.Slate
		p.Parent = holder
		table.insert(parts, p)
		return p
	end
	-- the cracks: jagged dark lines in two bent pieces each
	for i = 1, 7 do
		local a = (i / 7) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local len1, len2 = rng:NextNumber(1.2, 2.2), rng:NextNumber(0.8, 1.8)
		local d1 = Vector3.new(math.cos(a), 0, math.sin(a))
		local a2 = a + rng:NextNumber(-0.5, 0.5)
		local d2 = Vector3.new(math.cos(a2), 0, math.sin(a2))
		local p0 = floor + d1 * 0.5
		local p1 = p0 + d1 * len1
		local p2 = p1 + d2 * len2
		for _, seg in { { p0, p1, 0.22 }, { p1, p2, 0.14 } } do
			local m = (seg[1] + seg[2]) / 2 + Vector3.new(0, 0.03, 0)
			piece(Vector3.new(seg[3], 0.05, (seg[2] - seg[1]).Magnitude), CFrame.lookAt(m, m + (seg[2] - seg[1])), Color3.fromRGB(28, 26, 26))
		end
	end
	-- the chunks: jump up, drop back tilted
	for _ = 1, 9 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(0.6, 2.4)
		local at = floor + Vector3.new(math.cos(a) * r, 0.1, math.sin(a) * r)
		local s = rng:NextNumber(0.35, 0.8)
		local c = piece(Vector3.new(s, s * 0.45, s * rng:NextNumber(0.7, 1.2)), CFrame.new(at), base:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0.1, 0.35)))
		local rest = CFrame.new(at + Vector3.new(0, s * 0.15, 0)) * CFrame.Angles(rng:NextNumber(-0.6, 0.6), rng:NextNumber(0, 6.28), rng:NextNumber(-0.6, 0.6))
		local up = CFrame.new(at + Vector3.new(0, rng:NextNumber(0.6, 1.4), 0)) * CFrame.Angles(rng:NextNumber(-1, 1), rng:NextNumber(0, 6.28), rng:NextNumber(-1, 1))
		TweenService:Create(c, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = up }):Play()
		task.delay(0.14, function()
			TweenService:Create(c, TweenInfo.new(0.22, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), { CFrame = rest }):Play()
		end)
	end
	-- the quake
	local me = Players.LocalPlayer.Character
	local root = me and me:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local d = (root.Position - floor).Magnitude
		if d < 45 then
			ArenaFx.shake(0.55 * (1 - d / 45) + 0.1, 0.35)
		end
	end
	task.delay(3, function()
		for _, p in parts do
			TweenService:Create(p, TweenInfo.new(1), { Transparency = 1 }):Play()
		end
		task.delay(1.05, function()
			holder:Destroy()
		end)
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

-- CASH BURST (8 Dec, owner: "make it clear that dollars fall out for every stomp", T.STOMP_CASH_FX; only a look, it pays
-- nothing): drawn dollar bills jump up out of `pos`, spin, fall flat to the floor and shrink away. One Heartbeat loop per
-- burst, no physics, nothing that collides.
-- one face of a dollar bill, drawn: a pale edge, a dark green frame, a light middle with an oval portrait, "$" in
-- the corners and "1" big on the sides (owner 8 Dec: "real dollar bills, not just green dollar signs")
local BILL_FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
local function billFace(part: BasePart, face: Enum.NormalId)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.CanvasSize = Vector2.new(236, 100)
	sg.LightInfluence = 0.4
	sg.Parent = part
	local function box(parent: Instance, pos: UDim2, size: UDim2, color: Color3, round: number?): Frame
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.Position = pos
		f.Size = size
		f.BackgroundColor3 = color
		f.Parent = parent
		if round then
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(round, 0)
			c.Parent = f
		end
		return f
	end
	local function txt(parent: Instance, pos: UDim2, size: UDim2, text: string, color: Color3)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = pos
		t.Size = size
		t.Text = text
		t.TextScaled = true
		t.FontFace = BILL_FONT
		t.TextColor3 = color
		t.Parent = parent
	end
	local edge = box(sg, UDim2.new(), UDim2.fromScale(1, 1), Color3.fromRGB(214, 232, 196))
	local frame = box(edge, UDim2.fromScale(0.03, 0.07), UDim2.fromScale(0.94, 0.86), Color3.fromRGB(46, 112, 52))
	local mid = box(frame, UDim2.fromScale(0.035, 0.08), UDim2.fromScale(0.93, 0.84), Color3.fromRGB(150, 200, 120))
	local oval = box(mid, UDim2.fromScale(0.36, 0.08), UDim2.fromScale(0.28, 0.84), Color3.fromRGB(62, 128, 64), 1)
	box(oval, UDim2.fromScale(0.12, 0.1), UDim2.fromScale(0.76, 0.8), Color3.fromRGB(196, 226, 170), 1)
	txt(oval, UDim2.fromScale(0.12, 0.1), UDim2.fromScale(0.76, 0.8), "$", Color3.fromRGB(46, 112, 52))
	local dark = Color3.fromRGB(36, 92, 42)
	txt(mid, UDim2.fromScale(0.02, 0.02), UDim2.fromScale(0.14, 0.36), "$", dark)
	txt(mid, UDim2.fromScale(0.84, 0.02), UDim2.fromScale(0.14, 0.36), "$", dark)
	txt(mid, UDim2.fromScale(0.02, 0.62), UDim2.fromScale(0.14, 0.36), "1", dark)
	txt(mid, UDim2.fromScale(0.84, 0.62), UDim2.fromScale(0.14, 0.36), "1", dark)
	txt(mid, UDim2.fromScale(0.13, 0.25), UDim2.fromScale(0.2, 0.5), "100", dark)
	txt(mid, UDim2.fromScale(0.67, 0.25), UDim2.fromScale(0.2, 0.5), "100", dark)
end
local cashFloorRay = RaycastParams.new()
cashFloorRay.FilterType = Enum.RaycastFilterType.Exclude
cashFloorRay.RespectCanCollide = true
function ArenaFx.cashBurst(pos: Vector3, ignore: Instance?)
	local cfg = (T :: any).STOMP_CASH_FX
	if not cfg then
		return
	end
	local n = if UserInputService.TouchEnabled then cfg.phone else cfg.n
	cashFloorRay.FilterDescendantsInstances = { ignore or workspace.Terrain, player.Character or workspace.Terrain }
	local hit = workspace:Raycast(pos + Vector3.new(0, 1, 0), Vector3.new(0, -20, 0), cashFloorRay)
	local floorY = if hit then hit.Position.Y + 0.05 else pos.Y - 2.5
	local bills: { any } = {}
	local BILL = Vector3.new(1.5, 0.04, 0.64) -- (a real bill is about 2.35 : 1)
	for i = 1, n do
		local b = Instance.new("Part")
		b.Anchored = true
		b.CanCollide = false
		b.CanQuery = false
		b.CanTouch = false
		b.CastShadow = false
		b.Size = BILL
		b.Color = Color3.fromRGB(150, 200, 120)
		b.Material = Enum.Material.SmoothPlastic
		b.CFrame = CFrame.new(pos)
		billFace(b, Enum.NormalId.Top)
		billFace(b, Enum.NormalId.Bottom)
		b.Parent = workspace
		local a = rng:NextNumber(0, math.pi * 2) + i
		local out = rng:NextNumber(cfg.out * 0.5, cfg.out)
		table.insert(bills, {
			p = b,
			v = Vector3.new(math.cos(a) * out, rng:NextNumber(cfg.up * 0.7, cfg.up), math.sin(a) * out),
			spin = Vector3.new(rng:NextNumber(-9, 9), rng:NextNumber(-9, 9), rng:NextNumber(-9, 9)),
			r = CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0),
			at = pos,
		})
	end
	local t0 = os.clock()
	local life = cfg.life
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt)
		local age = os.clock() - t0
		local fade = math.clamp((age - (life - 0.4)) / 0.4, 0, 1)
		for _, d in bills do
			if d.at.Y > floorY then
				d.v -= Vector3.new(0, 55 * dt, 0)
				d.at += d.v * dt
				d.r = d.r * CFrame.Angles(d.spin.X * dt, d.spin.Y * dt, d.spin.Z * dt)
				if d.at.Y <= floorY then
					d.at = Vector3.new(d.at.X, floorY, d.at.Z)
					d.r = CFrame.Angles(0, rng:NextNumber(0, 6), 0) -- (it lands flat)
				end
			end
			-- (the drawn faces cannot fade, so the bill shrinks away at the end)
			d.p.Size = BILL * (1 - fade * 0.98)
			d.p.CFrame = CFrame.new(d.at) * d.r
		end
		if age >= life then
			conn:Disconnect()
			for _, d in bills do
				d.p:Destroy()
			end
		end
	end)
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

-- The X-ray (V2 spec 1): only a brief cyan scan over the body (a Highlight that fades in 0.45 s). The body itself
-- is never changed: the same avatar, clothes, hair, accessories, face and colours stay fully visible while it is
-- OUT. The broken bones are shown on the KO card (strip), not on the body.
local function xray(model: Model, _bones: { string }, _seconds: number)
	local hl = Instance.new("Highlight")
	hl.Name = "ArenaScan"
	hl.FillColor = T.CYAN
	hl.OutlineColor = T.CYAN
	hl.FillTransparency = 0.55
	hl.OutlineTransparency = 0
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Parent = model
	TweenService:Create(hl, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { FillTransparency = 1, OutlineTransparency = 1 }):Play()
	Debris:AddItem(hl, 0.5)
end

-- THE KO CARD (owner 2 Dec: "a 3D figure of the one you knocked out, every place you hit him and how many times, and
-- you must see the bones"). Bottom centre, ~3.6 s: on the left a ViewportFrame with an X-ray copy of the body
-- (its own parts in its rest pose, see-through cyan), bone-white bones inside every part (skull and jaw, ribs and
-- spine, pelvis, the long bones with their knuckle ends, hands and feet), the broken ones red and pulsing; the
-- figure sways slowly. (owner 2 Dec: "no counts; you must SEE where he was hit many times, or slammed, e.g. his
-- spine smashed") The damage logged per body part (ArenaFx.noteHit: 1 a hit, 2 a heavy; noteSlam: 4 on the back)
-- shows on the bones themselves: a tinted bruise on the skin where the hits landed, bones going from white to
-- sore red, dark crack lines from 2, and from 5 (or a bone the server broke) the bones snap apart into pieces with
-- chips round them. On the right: the title, the move and cash and the broken bones.
type Damage = { n: number, sum: Vector3, dmg: number }
local hitLog: { [Model]: { [string]: Damage } } = setmetatable({}, { __mode = "k" }) :: any

local function logOn(vic: Model, part: BasePart, l: Vector3, dmg: number)
	local log = hitLog[vic]
	if not log then
		log = {}
		hitLog[vic] = log
	end
	local e = log[part.Name]
	if not e then
		e = { n = 0, sum = Vector3.zero, dmg = 0 }
		log[part.Name] = e
	end
	e.n += 1
	e.sum += l
	e.dmg += dmg
end

-- A landed hit you dealt or took (ArenaClient onHit): the body part nearest the spot and the spot in its own space.
function ArenaFx.noteHit(vic: Model, pos: Vector3, weight: number?)
	local best: BasePart?, bestD = nil, math.huge
	for _, bp in vic:GetChildren() do
		if bp:IsA("BasePart") and bp.Name ~= "HumanoidRootPart" and SledBones.partOf(bp.Name) then
			local d = (bp.Position - pos).Magnitude
			if d < bestD then
				best, bestD = bp, d
			end
		end
	end
	if not best then
		return
	end
	local part = best :: BasePart
	local half = part.Size / 2
	local l = part.CFrame:PointToObjectSpace(pos)
	l = Vector3.new(math.clamp(l.X, -half.X, half.X), math.clamp(l.Y, -half.Y, half.Y), math.clamp(l.Z, -half.Z, half.Z))
	logOn(vic, part, l, weight or 1)
end

-- A slam you did or took: the back takes it (the spine and the ribs behind, the pelvis).
function ArenaFx.noteSlam(vic: Model)
	for _, name in { "UpperTorso", "LowerTorso", "Torso" } do
		local part = vic:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			logOn(vic, part, Vector3.new(0, 0, part.Size.Z * 0.45), 4)
		end
	end
end

local XRAY_SKIN = Color3.fromRGB(120, 205, 235)
local BROKEN = Color3.fromRGB(255, 70, 70)

-- the rest pose of every body part relative to the root, from the Motor6Ds (kept, disabled, while ragdolled); a part
-- with no motor path keeps where it is now
local function restPose(model: Model, root: BasePart): { [BasePart]: CFrame }
	local pose: { [BasePart]: CFrame } = { [root] = CFrame.identity }
	local motors: { Motor6D } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and d.Part0 and d.Part1 then
			table.insert(motors, d)
		end
	end
	for _ = 1, 8 do
		local added = false
		for _, m in motors do
			local p0, p1 = m.Part0 :: BasePart, m.Part1 :: BasePart
			if pose[p0] and not pose[p1] then
				pose[p1] = pose[p0] * m.C0 * m.C1:Inverse()
				added = true
			end
		end
		if not added then
			break
		end
	end
	for _, bp in model:GetChildren() do
		if bp:IsA("BasePart") and not pose[bp] then
			pose[bp] = root.CFrame:ToObjectSpace(bp.CFrame)
		end
	end
	return pose
end

local collecting: { Part }? = nil -- (the pieces of the body part being built, for its damage)
local function bonePiece(world: Instance, cf: CFrame, size: Vector3, broken: boolean, shape: string?, list: { BasePart })
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = if broken then BROKEN else T.BONE
	p.Material = if broken then Enum.Material.Neon else Enum.Material.SmoothPlastic
	if shape == "ball" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	elseif shape == "rod" then
		p.Shape = Enum.PartType.Cylinder
	end
	p.Parent = world
	if broken then
		table.insert(list, p)
	end
	if collecting then
		table.insert(collecting :: { Part }, p)
	end
end

-- The damage on one body part's bones: sore red from the first hit, cracks from 2, snapped into pieces from 5 (or
-- broken by the server). Seeded by the part's name, so the same beating always looks the same.
local CRACK = Color3.fromRGB(46, 18, 16)
local SORE = Color3.fromRGB(214, 88, 66)
local function damageBones(world: Instance, pieces: { Part }, dmg: number, broken: boolean, seed: string, pulse: { BasePart })
	if dmg <= 0 and not broken then
		return
	end
	local rng = Random.new(#seed * 131 + string.byte(seed, 1) * 7)
	local tint = math.clamp(dmg / 6, 0, 1) * 0.8
	local cracks = if dmg >= 2 then math.min(math.floor(dmg / 2), 4) else 0
	local shatter = dmg >= 5 or broken
	local function chip(at: CFrame, size: number, color: Color3)
		local c = Instance.new("Part")
		c.Anchored = true
		c.CanCollide = false
		c.CastShadow = false
		c.Size = Vector3.new(size, size * rng:NextNumber(0.5, 1), size * rng:NextNumber(0.6, 1.2))
		c.CFrame = at * CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28))
		c.Color = color
		c.Material = Enum.Material.SmoothPlastic
		c.Parent = world
	end
	for _, p in pieces do
		if p.Material ~= Enum.Material.Neon then
			p.Color = T.BONE:Lerp(SORE, tint)
		end
		local big = math.max(p.Size.X, p.Size.Y, p.Size.Z)
		-- cracks: dark lines across the bone (a thin band round a shaft, a thin slash over the rest)
		for k = 1, cracks do
			local line = Instance.new("Part")
			line.Anchored = true
			line.CanCollide = false
			line.CastShadow = false
			line.Color = CRACK
			line.Material = Enum.Material.SmoothPlastic
			if p.Shape == Enum.PartType.Cylinder then
				local x = rng:NextNumber(-0.35, 0.35) * p.Size.X
				line.Size = Vector3.new(0.03, p.Size.Y * 1.06, p.Size.Z * 1.06)
				line.Shape = Enum.PartType.Cylinder
				line.CFrame = p.CFrame * CFrame.new(x, 0, 0) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-25, 25)))
			else
				line.Size = Vector3.new(big * rng:NextNumber(0.55, 0.9), 0.03, 0.03)
				line.CFrame = p.CFrame * CFrame.new(rng:NextNumber(-0.15, 0.15) * p.Size.X, rng:NextNumber(-0.3, 0.3) * p.Size.Y, -p.Size.Z * 0.48 * (if k % 2 == 0 then -1 else 1))
					* CFrame.Angles(0, 0, math.rad(rng:NextNumber(-60, 60)))
			end
			line.Parent = world
		end
		if shatter then
			if p.Shape == Enum.PartType.Cylinder then
				-- a snapped shaft: two halves, apart and bent at the break
				-- (the piece itself becomes one half, so a broken bone's red pulse still drives it; the clone joins it)
				local len = p.Size.X
				local at = p.CFrame
				for _, side in { -1, 1 } do
					local half = if side < 0 then p else p:Clone()
					half.Size = Vector3.new(len * 0.44, p.Size.Y, p.Size.Z)
					half.CFrame = at * CFrame.new(side * len * 0.29, rng:NextNumber(-0.04, 0.04), rng:NextNumber(-0.04, 0.04))
						* CFrame.Angles(0, math.rad(rng:NextNumber(-8, 8)), math.rad(side * rng:NextNumber(6, 16)))
					half.Parent = world
					if side > 0 and table.find(pulse, p) then
						table.insert(pulse, half)
					end
				end
			else
				p.CFrame = p.CFrame * CFrame.new(rng:NextNumber(-0.06, 0.06) * big, rng:NextNumber(-0.06, 0.06) * big, rng:NextNumber(-0.06, 0.06) * big)
					* CFrame.Angles(math.rad(rng:NextNumber(-14, 14)), math.rad(rng:NextNumber(-14, 14)), math.rad(rng:NextNumber(-14, 14)))
			end
			for _ = 1, rng:NextInteger(2, 4) do
				chip(p.CFrame * CFrame.new(rng:NextNumber(-0.5, 0.5) * p.Size.X, rng:NextNumber(-0.5, 0.5) * p.Size.Y, rng:NextNumber(-0.5, 0.5) * p.Size.Z), big * rng:NextNumber(0.08, 0.16), p.Color)
			end
		end
	end
end

-- bones inside one body part (part space: +Y up, -Z front), sized from the part
local ALONG_Y = CFrame.Angles(0, 0, math.rad(90))
local function bonesIn(world: Instance, kind: string, cf: CFrame, S: Vector3, broken: boolean, list: { BasePart })
	if kind == "Head" then
		bonePiece(world, cf * CFrame.new(0, S.Y * 0.08, 0.02), Vector3.new(S.X * 0.62, S.Y * 0.66, S.Z * 0.66), broken, "ball", list)
		bonePiece(world, cf * CFrame.new(0, -S.Y * 0.28, -S.Z * 0.12), Vector3.new(S.X * 0.42, S.Y * 0.16, S.Z * 0.36), broken, "ball", list)
		for _, x in { -1, 1 } do
			local eye = Instance.new("Part")
			eye.Anchored = true
			eye.Size = Vector3.one * S.X * 0.17
			eye.Shape = Enum.PartType.Ball
			eye.Color = T.INK
			eye.CFrame = cf * CFrame.new(x * S.X * 0.13, S.Y * 0.05, -S.Z * 0.3)
			eye.Parent = world
		end
	elseif kind == "UpperTorso" then
		bonePiece(world, cf * CFrame.new(0, 0, S.Z * 0.22) * ALONG_Y, Vector3.new(S.Y * 0.95, S.X * 0.1, S.X * 0.1), broken, "rod", list)
		for i, y in { 0.26, 0.1, -0.06, -0.22 } do
			local w = 0.82 - i * 0.04
			bonePiece(world, cf * CFrame.new(0, S.Y * y, 0.02), Vector3.new(S.X * w, S.Y * 0.07, S.Z * 0.72), broken, "ball", list)
		end
		bonePiece(world, cf * CFrame.new(0, S.Y * 0.4, -S.Z * 0.12), Vector3.new(S.X * 0.86, S.X * 0.07, S.X * 0.07), broken, "rod", list)
		bonePiece(world, cf * CFrame.new(0, S.Y * 0.05, -S.Z * 0.34), Vector3.new(S.X * 0.1, S.Y * 0.5, S.Z * 0.06), broken, nil, list)
	elseif kind == "LowerTorso" then
		bonePiece(world, cf * CFrame.new(0, S.Y * 0.2, S.Z * 0.22) * ALONG_Y, Vector3.new(S.Y * 0.6, S.X * 0.1, S.X * 0.1), broken, "rod", list)
		bonePiece(world, cf * CFrame.new(0, -S.Y * 0.08, 0), Vector3.new(S.X * 0.82, S.Y * 0.55, S.Z * 0.55), broken, "ball", list)
	elseif kind == "Torso" then -- (R6: one block for chest and hips)
		bonesIn(world, "UpperTorso", cf * CFrame.new(0, S.Y * 0.2, 0), Vector3.new(S.X, S.Y * 0.6, S.Z), broken, list)
		bonesIn(world, "LowerTorso", cf * CFrame.new(0, -S.Y * 0.32, 0), Vector3.new(S.X, S.Y * 0.36, S.Z), broken, list)
	elseif kind == "end" then -- hands and feet
		bonePiece(world, cf, Vector3.new(S.X * 0.6, S.Y * 0.55, S.Z * 0.6), broken, "ball", list)
	else -- the long bones of arms and legs: a shaft with a knuckle at each end
		local d = math.min(S.X, S.Z)
		bonePiece(world, cf * ALONG_Y, Vector3.new(S.Y * 0.82, d * 0.3, d * 0.3), broken, "rod", list)
		for _, y in { -1, 1 } do
			bonePiece(world, cf * CFrame.new(0, y * S.Y * 0.41, 0), Vector3.one * d * 0.46, broken, "ball", list)
		end
	end
end

local function kindOf(id: string): string
	if id == "Head" or id == "UpperTorso" or id == "LowerTorso" then
		return id
	elseif string.find(id, "Hand") or string.find(id, "Foot") then
		return "end"
	end
	return "long"
end

-- the X-ray figure in `holder`; returns a stop function (ends the sway loop)
local function koFigure(holder: Frame, victim: Model, ids: { string }, log: { [string]: Damage }?): () -> ()
	local root = victim:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return function() end
	end
	local brokenAt: { [string]: boolean } = {}
	for _, id in ids do
		local part = string.match(id, "^(%w+)/")
		if part then
			brokenAt[part] = true
		end
	end
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(150, 160, 180)
	vp.LightColor = Color3.new(1, 1, 1)
	vp.LightDirection = Vector3.new(-0.4, -1, -0.7)
	vp.ZIndex = holder.ZIndex + 1
	vp.Parent = holder
	local world = Instance.new("WorldModel")
	world.Parent = vp
	local pose = restPose(victim, root :: BasePart)
	local pulse: { BasePart } = {}
	local minY, maxY = math.huge, -math.huge
	local placed: { [string]: CFrame } = {}
	for _, bp in victim:GetChildren() do
		if bp:IsA("BasePart") and bp ~= root then
			local id = SledBones.partOf(bp.Name)
			local cf = pose[bp]
			if id and cf then
				local shell = bp:Clone()
				for _, ch in shell:GetChildren() do
					if not ch:IsA("SpecialMesh") then
						ch:Destroy()
					end
				end
				if shell:IsA("MeshPart") then
					pcall(function()
						(shell :: MeshPart).TextureID = ""
					end)
				end
				shell.Anchored = true
				shell.CFrame = cf
				shell.Color = XRAY_SKIN
				shell.Material = Enum.Material.SmoothPlastic
				shell.Transparency = 0.78
				shell.CastShadow = false
				shell.Parent = world
				local S = bp.Size
				local kind = if bp.Name == "Torso" then "Torso" else kindOf(id)
				local broken = brokenAt[id] == true or (bp.Name == "Torso" and (brokenAt.UpperTorso or brokenAt.LowerTorso) == true)
				local pieces: { Part } = {}
				collecting = pieces
				bonesIn(world, kind, cf, S, broken, pulse)
				collecting = nil
				local e = log and log[bp.Name]
				damageBones(world, pieces, if e then e.dmg else 0, broken, bp.Name, pulse)
				placed[bp.Name] = cf
				minY = math.min(minY, cf.Position.Y - S.Y / 2)
				maxY = math.max(maxY, cf.Position.Y + S.Y / 2)
			end
		end
	end
	if minY > maxY then
		return function() end
	end
	-- the bruises: a soft red patch on the skin where the hits landed, bigger and darker the more it took (no numbers)
	if log then
		for name, e in log do
			local cf = placed[name]
			if cf and e.n > 0 then
				local b = Instance.new("Part")
				b.Anchored = true
				b.CanCollide = false
				b.CastShadow = false
				b.Shape = Enum.PartType.Ball
				b.Size = Vector3.one * math.clamp(0.3 + e.dmg * 0.07, 0.3, 0.85)
				b.Color = Color3.fromRGB(150, 30, 60):Lerp(Color3.fromRGB(70, 10, 40), math.clamp(e.dmg / 8, 0, 1))
				b.Transparency = 0.45
				b.Material = Enum.Material.SmoothPlastic
				b.CFrame = CFrame.new(cf:PointToWorldSpace(e.sum / e.n))
				b.Parent = world
			end
		end
	end
	local cam = Instance.new("Camera")
	cam.FieldOfView = 28
	cam.Parent = vp
	vp.CurrentCamera = cam
	local h = maxY - minY
	local mid = Vector3.new(0, (minY + maxY) / 2, 0)
	local dist = (h * 0.62) / math.tan(math.rad(14))
	local t0 = os.clock()
	local function place()
		local a = math.rad(28) * math.sin((os.clock() - t0) * 1.6)
		cam.CFrame = CFrame.lookAt(mid + Vector3.new(math.sin(a) * dist, h * 0.06, -math.cos(a) * dist), mid)
		local glow = 0.15 + 0.35 * (0.5 + 0.5 * math.sin((os.clock() - t0) * 9))
		for _, bp in pulse do
			bp.Transparency = glow
		end
	end
	place()
	local conn = RunService.RenderStepped:Connect(place)
	return function()
		conn:Disconnect()
	end
end

local function koCard(title: string, sub: string, victim: Model?, bones: { string }, ids: { string }, log: { [string]: Damage }?)
	-- (8 Dec, owner: "remove it") T.KO_CARD = false: no KO card (the X-ray skeleton with the cash and bone count)
	if (T :: any).KO_CARD == false then
		return
	end
	-- (2 Dec, owner: "the same theme as the rest of the UI, the fight look") built like the menu windows
	-- (ArenaMenus.frame): a dark panel with a thick black outline and a hard shadow, a gold header strip with the
	-- title in black LuckiestGuy, a strip of warning tape under it; the X-ray figure keeps its cyan
	-- (2 Dec, owner: "smaller on every device, not in the way, tall so you see the skeleton more than the text") a
	-- narrow upright card at the left edge: the X-ray figure fills most of it, one gold line and the first bones
	-- under it (was 560 x 200 at the bottom centre)
	-- (7 Dec, owner: no text) your money (or the stars when it was you), the figure, and how many bones
	local W, H = 170, if ArenaSigns.on then 242 else 268
	local HEAD = 30
	local FIG_H = 170
	local BLACK = Color3.fromRGB(10, 10, 12)
	local f = Instance.new("Frame")
	-- (2 Dec, owner: "the knockout card with the skeleton comes out on the left, not the right where the controls are")
	f.AnchorPoint = Vector2.new(0, 0.5)
	f.Position = UDim2.new(0, -(W + 40), 0.45, 0)
	f.Size = UDim2.fromOffset(W, H)
	f.BackgroundTransparency = 1
	f.ZIndex = 30
	-- (every screen: the card scales with the screen and never takes more than ~45% of its height)
	local cam = workspace.CurrentCamera
	local vpSize = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local sc = Instance.new("UIScale")
	sc.Scale = math.clamp(vpSize.Y * 0.4 / H, 0.55, 1)
	sc.Parent = f
	local shadow = Instance.new("Frame")
	shadow.Size = UDim2.fromScale(1, 1)
	shadow.Position = UDim2.fromOffset(7, 7)
	shadow.BackgroundColor3 = BLACK
	shadow.BackgroundTransparency = 0.25
	shadow.ZIndex = 30
	shadow.Parent = f
	local panel = Instance.new("Frame")
	panel.Size = UDim2.fromScale(1, 1)
	panel.BackgroundColor3 = Color3.fromRGB(30, 31, 36)
	panel.ZIndex = 30
	panel.Parent = f
	for _, x in { shadow, panel } do
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 8)
		c.Parent = x
	end
	local st = Instance.new("UIStroke")
	st.Color = BLACK
	st.Thickness = 4
	st.Parent = panel
	local head = Instance.new("Frame")
	head.Size = UDim2.new(1, 0, 0, HEAD)
	head.BackgroundColor3 = T.GOLD
	head.ZIndex = 31
	head.Parent = f
	local hc = Instance.new("UICorner")
	hc.CornerRadius = UDim.new(0, 8)
	hc.Parent = head
	local sq = Instance.new("Frame") -- (square bottom corners under the rounded top)
	sq.Size = UDim2.new(1, 0, 0, 10)
	sq.Position = UDim2.new(0, 0, 1, -10)
	sq.BackgroundColor3 = T.GOLD
	sq.BorderSizePixel = 0
	sq.ZIndex = 31
	sq.Parent = head
	local under = Instance.new("Frame")
	under.Size = UDim2.new(1, 0, 0, 4)
	under.Position = UDim2.fromOffset(0, HEAD)
	under.BackgroundColor3 = BLACK
	under.BorderSizePixel = 0
	under.ZIndex = 31
	under.Parent = f
	local tape = Instance.new("Frame")
	tape.Size = UDim2.new(1, -8, 0, 6)
	tape.Position = UDim2.fromOffset(4, HEAD + 4)
	tape.BackgroundColor3 = T.GOLD
	tape.BorderSizePixel = 0
	tape.ClipsDescendants = true
	tape.ZIndex = 31
	tape.Parent = f
	for k = 0, 34 do
		local s = Instance.new("Frame")
		s.Size = UDim2.fromOffset(9, 14)
		s.Position = UDim2.fromOffset(k * 18, -4)
		s.Rotation = 35
		s.BackgroundColor3 = BLACK
		s.BorderSizePixel = 0
		s.ZIndex = 32
		s.Parent = tape
	end
	local tl = Instance.new("TextLabel")
	tl.Size = UDim2.new(1, -16, 0, 22)
	tl.Position = UDim2.fromOffset(8, 4)
	tl.BackgroundTransparency = 1
	tl.Font = Enum.Font.LuckiestGuy
	tl.TextScaled = true
	tl.TextXAlignment = Enum.TextXAlignment.Left
	tl.TextColor3 = BLACK
	tl.Rotation = -1.5
	tl.Text = string.upper(title)
	tl.ZIndex = 33
	tl.Parent = f
	-- the figure, on a dark cyan panel with the same black outline
	local fig = Instance.new("Frame")
	fig.Size = UDim2.fromOffset(W - 16, FIG_H)
	fig.Position = UDim2.fromOffset(8, HEAD + 14)
	fig.BackgroundColor3 = Color3.fromRGB(14, 40, 52)
	fig.ZIndex = 31
	fig.ClipsDescendants = true
	fig.Parent = f
	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(0, 6)
	fc.Parent = fig
	local fs = Instance.new("UIStroke")
	fs.Color = BLACK
	fs.Thickness = 3
	fs.Parent = fig
	local stop = function() end
	if victim then
		local ok, res = pcall(koFigure, fig, victim, ids, log)
		if ok then
			stop = res
		else
			warn("[ArenaFx] ko figure " .. tostring(res))
		end
	end
	local function line(text: string, y: number, h: number, color: Color3, font: Enum.Font): TextLabel
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(1, -16, 0, h)
		l.Position = UDim2.fromOffset(8, y)
		l.BackgroundTransparency = 1
		l.Font = font
		l.TextScaled = true
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextColor3 = color
		l.Text = text
		l.ZIndex = 31
		l.Parent = f
		return l
	end
	local sl = line(string.upper(sub), HEAD + 14 + FIG_H + 4, 20, T.GOLD, Enum.Font.LuckiestGuy)
	sl.TextStrokeTransparency = 0
	sl.TextStrokeColor3 = BLACK
	local list = {}
	for i = 1, math.min(2, #bones) do
		table.insert(list, bones[i])
	end
	if ArenaSigns.on then
		local cash = string.match(sub, "%+%$%d+")
		tl.Text = cash or (if string.find(title, "^KNOCKED") then "\u{1F4AB}" else "\u{1F44A}")
		tl.TextXAlignment = Enum.TextXAlignment.Center
		sl.Text = "\u{1F9B4} x" .. #bones
		sl.TextXAlignment = Enum.TextXAlignment.Center
	end
	local b = line("\u{1F9B4} " .. table.concat(list, " \u{00B7} ") .. (if #bones > 2 then " \u{00B7} +" .. (#bones - 2) else ""), HEAD + 14 + FIG_H + 26, 24, T.BONE, Enum.Font.FredokaOne)
	b.TextWrapped = true
	b.Visible = not ArenaSigns.on
	f.Parent = gui
	TweenService:Create(f, TweenInfo.new(0.28, Enum.EasingStyle.Back), { Position = UDim2.new(0.03, 0, 0.45, 0) }):Play()
	task.delay(3.6, function()
		TweenService:Create(f, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.new(0, -(W + 40), 0.45, 0) }):Play()
		task.delay(0.35, function()
			stop()
			f:Destroy()
		end)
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
	local ids = if type(data.ids) == "table" then data.ids else {}
	-- (the hits you landed on this body, or took on yours, for the card; the log starts over with the KO)
	local log = victim and hitLog[victim]
	if victim then
		hitLog[victim] = nil
	end
	if root then
		-- (3 Dec, owner: "remove the bell when you are knocked out") only the cracks now
		for i = 1, math.min(#bones, 7) do
			task.delay(0.15 + i * 0.08, ArenaFx.sound, "crack", root, 0.45)
		end
	end
	if victim and not (T :: any).NO_HEAD_SIGNS then -- (8 Dec, owner: no stars round the head)
		ArenaFx.stars(victim)
	end
	if not (mine or near) or not victim then
		return
	end
	xray(victim, bones, 2.5)
	ArenaFx.shake(0.45, 0.3)
	-- the slow-mo feel: a short cool tint and a FOV punch (the physics keeps its speed)
	-- (KO2: the picture is ArenaKoLook's; only the one who did it keeps the FOV punch)
	local ko2 = (T :: any).KO2 == true
	if not ko2 then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.TintColor = Color3.fromRGB(190, 225, 255)
		cc.Saturation = -0.4
		cc.Contrast = 0.2
		cc.Parent = Lighting
		TweenService:Create(cc, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Saturation = 0, Contrast = 0, TintColor = Color3.new(1, 1, 1) }):Play()
		Debris:AddItem(cc, 0.65)
	end
	local cam = workspace.CurrentCamera
	if cam and (not ko2 or me == attacker) then
		local fov = cam.FieldOfView
		cam.FieldOfView = fov - 10
		TweenService:Create(cam, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { FieldOfView = fov }):Play()
	end
	if mine then
		ArenaFx.haptic(1, 200)
		if me == attacker then
			local cash = tonumber(data.cash) or 0
			koCard("KNOCKOUT \u{00B7} " .. #bones .. " BONES", tostring(data.label or "") .. (if cash > 0 then "  +$" .. cash else ""), victim, bones, ids, log)
			-- (3 Dec, owner: "remove the knockout text that comes up on the screen") no KNOCKOUT! banner; the KO card stays
		else
			koCard("KNOCKED OUT BY " .. string.upper(tostring(data.an or "")), #bones .. " BONES \u{00B7} GET UP OR GET FINISHED", victim, bones, ids, log)
		end
	end
end

-- A full-screen flash (white on the attacker's slam, red on the victim's).
local function flash(color: Color3, from: number, seconds: number)
	-- (accessibility: the FLASHES setting fades full-screen flashes, 0 = none)
	from = 1 - (1 - from) * ArenaFx.settings.flashes
	if from >= 0.99 then
		return
	end
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = from
	f.BorderSizePixel = 0
	f.ZIndex = 25
	f.Parent = gui
	TweenService:Create(f, TweenInfo.new(seconds, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 }):Play()
	Debris:AddItem(f, seconds + 0.05)
end

-- THE SLAM's impact (V2 spec 2), on every screen, scaled to who you are: the attacker gets the big confirmation
-- (white flash, SLAM!), the victim the hardest shake, a red flash and ~0.55 s of slow-motion tint naming who did it,
-- players within SLAM_FX_RANGE a shake scaled by distance, the shockwave, the dust and the 3D sound; players far away
-- only the top-right notice (ArenaClient). The physics never slows: the "slow motion" is a local look.
-- GROUND CRACKS (2 Dec, owner): a slam splits the ground: dark jagged cracks radiating from the impact with a dark
-- dent in the middle; they stay CRACK_HOLD s and fade. This screen only (thin anchored parts, no collision).
local CRACK_HOLD = 4
local crackRay = RaycastParams.new()
crackRay.FilterType = Enum.RaycastFilterType.Exclude
function ArenaFx.cracks(at: Vector3, big: boolean?)
	local skip: { Instance } = {}
	for _, p in game:GetService("Players"):GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	local bots = workspace:FindFirstChild("ArenaBots")
	if bots then
		table.insert(skip, bots)
	end
	crackRay.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(at + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0), crackRay)
	if not hit then
		return
	end
	local ground = hit.Position + Vector3.new(0, 0.03, 0)
	local folder = Instance.new("Folder")
	folder.Name = "SlamCracks"
	local parts: { BasePart } = {}
	local function seg(a: Vector3, b: Vector3, w: number)
		local len = (b - a).Magnitude
		if len < 0.05 then
			return
		end
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = Color3.fromRGB(22, 20, 22)
		p.Size = Vector3.new(w, 0.05, len + w * 0.6)
		p.CFrame = CFrame.lookAt((a + b) / 2, b)
		p.Parent = folder
		table.insert(parts, p)
	end
	local rng = Random.new()
	local rays = if big == false then 7 else 11
	local reach = if big == false then 4.5 else 7.5
	for i = 1, rays do
		local ang = (i / rays) * math.pi * 2 + rng:NextNumber(-0.25, 0.25)
		local from = ground + Vector3.new(math.cos(ang), 0, math.sin(ang)) * rng:NextNumber(0.6, 1.2)
		local len = reach * rng:NextNumber(0.6, 1.1)
		local steps = 4
		local w = 0.28
		for s = 1, steps do
			ang += rng:NextNumber(-0.45, 0.45)
			local to = from + Vector3.new(math.cos(ang), 0, math.sin(ang)) * (len / steps)
			seg(from, to, w)
			-- a small branch now and then
			if s == 2 and rng:NextNumber() < 0.5 then
				local ba = ang + rng:NextNumber(0.5, 0.9) * (if rng:NextNumber() < 0.5 then -1 else 1)
				seg(to, to + Vector3.new(math.cos(ba), 0, math.sin(ba)) * len * 0.3, w * 0.6)
			end
			from = to
			w *= 0.72
		end
	end
	-- the dent in the middle
	local dent = Instance.new("Part")
	dent.Shape = Enum.PartType.Cylinder
	dent.Anchored = true
	dent.CanCollide = false
	dent.CanQuery = false
	dent.CanTouch = false
	dent.CastShadow = false
	dent.Material = Enum.Material.SmoothPlastic
	dent.Color = Color3.fromRGB(30, 28, 30)
	dent.Transparency = 0.25
	dent.Size = Vector3.new(0.05, 3.2, 3.2)
	dent.CFrame = CFrame.new(ground) * CFrame.Angles(0, 0, math.rad(90))
	dent.Parent = folder
	table.insert(parts, dent)
	folder.Parent = workspace
	task.delay(CRACK_HOLD, function()
		for _, p in parts do
			TweenService:Create(p, TweenInfo.new(1.2), { Transparency = 1 }):Play()
		end
		task.wait(1.3)
		folder:Destroy()
	end)
end

function ArenaFx.slamLand(d: { [string]: any })
	local pos = d.p :: Vector3
	local victim = d.v :: Model?
	local attacker = d.a :: Model?
	local me = player.Character
	local myRoot = me and me:FindFirstChild("HumanoidRootPart") :: BasePart? -- lihfolk-ignore: findfirstchild-chain (checked below)
	local dist = if myRoot then (myRoot.Position - pos).Magnitude else math.huge
	local isAtt = me ~= nil and me == attacker
	local isVic = me ~= nil and me == victim
	if dist <= T.SLAM_FX_RANGE or isAtt or isVic then
		local vroot = victim and victim:FindFirstChild("HumanoidRootPart") :: BasePart? -- lihfolk-ignore: findfirstchild-chain (nil-safe: sound() takes nil)
		ArenaFx.dustRing(pos)
		task.delay(0.08, ArenaFx.dustRing, pos + Vector3.new(0, 0.3, 0))
		pcall(ArenaFx.cracks, pos, not d.small) -- (2 Dec, owner) the ground splits for a few seconds
		-- the shockwave: a wide flat ring over the dust
		local ring = Instance.new("Part")
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanQuery = false
		ring.CanTouch = false
		ring.CastShadow = false
		ring.Shape = Enum.PartType.Cylinder
		ring.Size = Vector3.new(0.15, 3, 3)
		ring.CFrame = CFrame.new(pos.X, pos.Y - 2.3, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
		ring.Color = Color3.new(1, 1, 1)
		ring.Material = Enum.Material.Neon
		ring.Transparency = 0.35
		ring.Parent = workspace
		TweenService:Create(ring, TweenInfo.new(0.6, Enum.EasingStyle.Quart), { Size = Vector3.new(0.15, 34, 34), Transparency = 1 }):Play()
		Debris:AddItem(ring, 0.65)
		-- dust off the ground
		local a = anchorAt(pos - Vector3.new(0, 2, 0))
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(225, 228, 235))
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 4) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(0.6, 1)
		e.Speed = NumberRange.new(10, 18)
		e.SpreadAngle = Vector2.new(80, 80)
		e.EmissionDirection = Enum.NormalId.Top
		e.Rate = 0
		e.Parent = a
		e:Emit(if UserInputService.TouchEnabled then 10 else 18)
		Debris:AddItem(a, 1.2)
		-- the sound: the slam and a low second thud (all 3D, fading with distance; 3 Dec, owner: no crowd sounds)
		ArenaFx.sound("slam", vroot, 0.9)
		task.delay(0.07, ArenaFx.sound, "heavy", vroot, 0.6, 0.55)
		if not isAtt and not isVic then
			ArenaFx.shake(T.SLAM_SHAKE_NEAR * math.clamp(1 - dist / T.SLAM_FX_RANGE, 0, 1), 0.3)
		end
	end
	if d.small then
		-- the GRAB's throw (phase 2): the same impact, smaller, no slow motion
		if isAtt then
			ArenaFx.shake(T.SLAM_SHAKE_ATTACKER * 0.5, 0.2)
			ArenaFx.banner(if d.ko then "THROW KO!" else "THROW!", T.GOLD, 0.8)
			ArenaFx.haptic(0.5, 100)
		elseif isVic then
			ArenaFx.shake(T.SLAM_SHAKE_VICTIM * 0.5, 0.25)
			flash(T.RED, 0.6, 0.25)
			ArenaFx.banner("THROWN BY " .. string.upper(tostring(d.an or "")), T.RED, 1)
			ArenaFx.haptic(0.7, 160)
		end
		return
	end
	if isAtt then
		ArenaFx.shake(T.SLAM_SHAKE_ATTACKER, 0.3)
		if not (d.ko and (T :: any).KO2) then -- (a KO has its own impact frame, ArenaKoLook)
			flash(Color3.new(1, 1, 1), 0.45, 0.18)
		end
		ArenaFx.banner(if d.ko then "SLAM KO!" else "SLAM!", T.GOLD, 1)
		ArenaFx.haptic(0.8, 160)
	elseif isVic then
		ArenaFx.shake(T.SLAM_SHAKE_VICTIM, 0.35)
		ArenaFx.haptic(1, 260)
		if d.ko and (T :: any).KO2 then
			return -- (the KO picture is the whole look, ArenaKoLook)
		end
		flash(T.RED, 0.4, T.SLAM_FX_TIME)
		ArenaFx.banner("SLAMMED BY " .. string.upper(tostring(d.an or "")), T.RED, 1.4)
		-- the local slow motion: a hard desaturated tint and a FOV squeeze that ease out over SLAM_FX_TIME
		local cc = Instance.new("ColorCorrectionEffect")
		cc.TintColor = Color3.fromRGB(255, 205, 205)
		cc.Saturation = -0.6
		cc.Contrast = 0.25
		cc.Parent = Lighting
		TweenService:Create(cc, TweenInfo.new(T.SLAM_FX_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Saturation = 0, Contrast = 0, TintColor = Color3.new(1, 1, 1) }):Play()
		Debris:AddItem(cc, T.SLAM_FX_TIME + 0.05)
		local cam = workspace.CurrentCamera
		if cam then
			local fov = cam.FieldOfView
			cam.FieldOfView = fov - 14
			TweenService:Create(cam, TweenInfo.new(T.SLAM_FX_TIME, Enum.EasingStyle.Quad), { FieldOfView = fov }):Play()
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
	if (T :: any).HIT2 then
		for _, d in { { 0.5, 0, 1, 0.28, 90 }, { 0.5, 1, 1, 0.28, -90 }, { 0, 0.5, 0.2, 1, 0 }, { 1, 0.5, 0.2, 1, 180 } } do
			local f = Instance.new("Frame")
			f.Name = "SoftEdge"
			f.AnchorPoint = Vector2.new(d[1], d[2])
			f.Position = UDim2.fromScale(d[1], d[2])
			f.Size = UDim2.fromScale(d[3], d[4])
			f.BackgroundTransparency = 1
			f.BorderSizePixel = 0
			f.Active = false
			f.ZIndex = 1
			local eg = Instance.new("UIGradient")
			eg.Rotation = d[5]
			eg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, 0.6), NumberSequenceKeypoint.new(1, 1) })
			eg.Parent = f
			f.Parent = gui
			table.insert(softEdges, f)
		end
	end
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
