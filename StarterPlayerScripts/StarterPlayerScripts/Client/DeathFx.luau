--!strict
-- DEATH_FX (RUN step 6, ANSWERS 3): five kid-safe effects a player can own as game passes (Shop.OFFERS deathFx = true):
-- when that player knocks out a body, every screen near it plays the effect over it. The server decides who owns
-- what (ProgressService.credit -> Progress remote "DeathFx" { kind, at }); this only draws it. No blood, no gore:
-- fireworks, confetti, a friendly ghost, a gold sparkle and a cartoon POW. DeathFx.play is also the shop's PREVIEW.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Net = require(Shared:WaitForChild("Net")) :: any

local DeathFx = {}

DeathFx.REACH = 160 -- studs from the camera: farther ones are not drawn
DeathFx.KINDS = { "DeathFireworks", "DeathConfetti", "DeathGhost", "DeathGold", "DeathBlast" }

local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local function anchor(at: Vector3, life: number): Attachment
	local a = Instance.new("Attachment")
	a.Name = "DeathFx"
	a.WorldPosition = at
	a.Parent = Workspace.Terrain
	Debris:AddItem(a, life)
	return a
end

local function emitter(parent: Attachment, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.LightEmission = 0.6
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

local function billboard(at: Vector3, text: string, color: Color3, rise: number, life: number)
	-- (on an invisible anchored part: the dependable way to draw a world billboard)
	local a = Instance.new("Part")
	a.Name = "DeathFxSign"
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.CanTouch = false
	a.Transparency = 1
	a.Size = Vector3.new(0.2, 0.2, 0.2)
	a.CFrame = CFrame.new(at)
	a.Parent = Workspace
	Debris:AddItem(a, life + 0.2)
	local g = Instance.new("BillboardGui")
	g.Size = UDim2.fromScale(6, 3)
	g.LightInfluence = 0
	g.AlwaysOnTop = not Config.BILLBOARD_NO_AOT -- (BILLBOARD_NO_AOT: an always-on-top billboard is not drawn here)
	g.MaxDistance = DeathFx.REACH
	g.Adornee = a
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	t.TextStrokeTransparency = 0.2
	t.Parent = g
	local scale = Instance.new("UIScale")
	scale.Scale = 0.2
	scale.Parent = t
	g.Parent = a
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(g, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffsetWorldSpace = Vector3.new(0, rise, 0) }):Play()
	task.delay(life * 0.6, function()
		TweenService:Create(t, TweenInfo.new(life * 0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
end

-- Each colour its own emitter: a ColorSequence colours a particle by its AGE, so one emitter gives one colour at a time.
local PARTY = { Color3.fromRGB(255, 80, 90), Color3.fromRGB(255, 200, 60), Color3.fromRGB(90, 220, 120), Color3.fromRGB(80, 170, 255), Color3.fromRGB(200, 110, 255) }
local function burstEach(a: Attachment, props: { [string]: any }, each: number)
	for _, c in PARTY do
		local p = table.clone(props)
		p.Color = ColorSequence.new(c)
		emitter(a, p):Emit(each)
	end
end

local PLAY: { [string]: (Vector3) -> () } = {}

PLAY.DeathFireworks = function(at: Vector3)
	for i = 1, 3 do
		task.delay((i - 1) * 0.25, function()
			local burst = at + Vector3.new(math.random(-3, 3), 6 + i * 1.5, math.random(-3, 3))
			local a = anchor(burst, 3)
			burstEach(a, {
				Texture = SPARK,
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1), NumberSequenceKeypoint.new(1, 0) }),
				Lifetime = NumberRange.new(1, 1.6),
				Speed = NumberRange.new(14, 20),
				SpreadAngle = Vector2.new(180, 180),
				Drag = 3,
				Acceleration = Vector3.new(0, -10, 0),
			}, 14)
		end)
	end
end

PLAY.DeathConfetti = function(at: Vector3)
	local a = anchor(at + Vector3.new(0, 3, 0), 4)
	burstEach(a, {
		Texture = SPARK,
		LightEmission = 0.2,
		Size = NumberSequence.new(0.5),
		Lifetime = NumberRange.new(1.8, 2.6),
		Speed = NumberRange.new(16, 24),
		SpreadAngle = Vector2.new(45, 45),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.new(0, -14, 0),
		Drag = 1.5,
		RotSpeed = NumberRange.new(-360, 360),
		Rotation = NumberRange.new(0, 360),
	}, 20)
end

PLAY.DeathGhost = function(at: Vector3)
	billboard(at + Vector3.new(0, 2.5, 0), "\u{1F47B}", Color3.new(1, 1, 1), 7, 2.2)
	local a = anchor(at + Vector3.new(0, 1.5, 0), 3)
	local e = emitter(a, {
		Texture = SMOKE,
		Color = ColorSequence.new(Color3.fromRGB(235, 240, 255)),
		LightEmission = 0.3,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) }),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 3) }),
		Lifetime = NumberRange.new(1.2, 1.8),
		Speed = NumberRange.new(2, 4),
		EmissionDirection = Enum.NormalId.Top,
	})
	e:Emit(12)
end

PLAY.DeathGold = function(at: Vector3)
	local a = anchor(at + Vector3.new(0, 1.5, 0), 3)
	local e = emitter(a, {
		Texture = SPARK,
		Color = ColorSequence.new(Color3.fromRGB(255, 215, 70), Color3.fromRGB(255, 245, 180)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(1, 1.6),
		Speed = NumberRange.new(4, 9),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, 3, 0),
		Drag = 2,
	})
	e:Emit(70)
	billboard(at + Vector3.new(0, 3, 0), "\u{2728}", Color3.fromRGB(255, 220, 90), 3, 1.4)
end

PLAY.DeathBlast = function(at: Vector3)
	billboard(at + Vector3.new(0, 3, 0), "POW!", Color3.fromRGB(255, 210, 40), 2.5, 1.2)
	local a = anchor(at + Vector3.new(0, 1, 0), 3)
	local e = emitter(a, {
		Texture = SMOKE,
		Color = ColorSequence.new(Color3.fromRGB(255, 240, 200), Color3.fromRGB(255, 170, 60)),
		LightEmission = 0.5,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) }),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 5) }),
		Lifetime = NumberRange.new(0.5, 0.8),
		Speed = NumberRange.new(8, 14),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 6,
	})
	e:Emit(24)
end

-- Draws one effect at a point (also the shop's PREVIEW). Unknown kinds and far points are ignored.
function DeathFx.play(kind: string, at: Vector3)
	local f = PLAY[kind]
	local cam = Workspace.CurrentCamera
	if not f or not cam or (cam.CFrame.Position - at).Magnitude > DeathFx.REACH then
		return
	end
	f(at)
end

function DeathFx.start()
	if not Config.DEATH_FX then
		return
	end
	Net.event(Net.Names.Progress).OnClientEvent:Connect(function(kind: unknown, data: unknown)
		if kind ~= "DeathFx" or type(data) ~= "table" then
			return
		end
		local d = data :: any
		if type(d.kind) == "string" and typeof(d.at) == "Vector3" then
			DeathFx.play(d.kind, d.at)
		end
	end)
end

return DeathFx
