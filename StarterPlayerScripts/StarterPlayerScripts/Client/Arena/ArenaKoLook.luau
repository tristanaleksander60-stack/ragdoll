--!strict
-- THE KO PICTURE (7 Dec, T.KO2, the owner's reference SQUARE UP, times read frame by frame: docs/SQUAREUP_PLAN.md). Your
-- own KO: an IMPACT FRAME (black and white, very high contrast, film grain, dark edges, KO_IMPACT s), a blink of full
-- colour, then the colour drains in KO_DRAIN s to a warm grey with soft brown-red edges until you stand or get a new
-- body. A FINISH on you is a second, shorter impact frame. The one who did it gets only a short impact frame.
-- Replaces the black eyelids (ArenaEyes), OutGrey and the blue KO tint, so there is never more than one look at a time.
-- Cheap: one ColorCorrectionEffect, four gradient frames and one tiled picture, all off between uses; no blur.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaFx = require(script.Parent:WaitForChild("ArenaFx"))

local ArenaKoLook = {}

local WHITE = Color3.new(1, 1, 1)
local WARM = Color3.fromRGB(255, 240, 222)
local BROWN = Color3.fromRGB(74, 24, 14)
local GRAIN = "rbxasset://textures/noise.dds" -- (Roblox's own noise picture, on every device; nothing to load)

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local cc: ColorCorrectionEffect? = nil
local grain: ImageLabel? = nil
local edges: { Frame } = {}
local tweens: { Tween } = {}
local run = 0
local koChar: Model? = nil -- the body this screen's grey belongs to
local koAt = 0
local beatAt = 0 -- the next heartbeat
local resting = true -- (the heart beats: not during the replay)

local function tween(o: Instance, seconds: number, goal: { [string]: any })
	local tw = TweenService:Create(o, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), goal)
	table.insert(tweens, tw)
	tw:Play()
end

-- a new look begins: whatever was moving stops where it is
local function take(): number
	run += 1
	for _, tw in tweens do
		tw:Cancel()
	end
	table.clear(tweens)
	if gui then
		(gui :: ScreenGui).Enabled = true
	end
	if cc then
		(cc :: ColorCorrectionEffect).Enabled = true
	end
	return run
end

local function look(saturation: number, contrast: number, brightness: number, tint: Color3)
	local c = cc :: ColorCorrectionEffect
	c.Saturation, c.Contrast, c.Brightness, c.TintColor = saturation, contrast, brightness, tint
end

local function rim(color: Color3, alpha: number)
	for _, f in edges do
		f.BackgroundColor3 = color
		f.BackgroundTransparency = 1 - alpha
	end
end

-- black and white; with the FLASHES setting low it stays a soft grey instead of a hard flash
local function impactFrame()
	local k = math.clamp(ArenaFx.settings.flashes, 0, 1)
	look(-1, 0.25 + 0.65 * k, -0.05 * k, WHITE)
	rim(Color3.new(0, 0, 0), 0.85);
	(grain :: ImageLabel).ImageTransparency = 1 - 0.3 * k
end

local function off()
	if gui then
		(gui :: ScreenGui).Enabled = false
	end
	if cc then
		(cc :: ColorCorrectionEffect).Enabled = false
	end
end

local function toGrey(seconds: number)
	tween(cc :: ColorCorrectionEffect, seconds, { Saturation = -0.92, Contrast = 0.12, Brightness = -0.03, TintColor = WARM })
	tween(grain :: ImageLabel, seconds, { ImageTransparency = 0.94 })
	for _, f in edges do
		tween(f, seconds, { BackgroundColor3 = BROWN, BackgroundTransparency = 0.42 })
	end
end

local function toColour(seconds: number, me: number)
	tween(cc :: ColorCorrectionEffect, seconds, { Saturation = 0, Contrast = 0, Brightness = 0, TintColor = WHITE })
	tween(grain :: ImageLabel, seconds, { ImageTransparency = 1 })
	for _, f in edges do
		tween(f, seconds, { BackgroundTransparency = 1 })
	end
	task.delay(seconds + 0.05, function()
		if run == me then
			off()
		end
	end)
end

-- You were knocked out.
function ArenaKoLook.ko()
	if not gui then
		return
	end
	koChar = player.Character
	koAt = os.clock()
	local me = take()
	impactFrame()
	-- a deep hit in your own head, then the world goes dull and you hear your heart
	resting = true
	beatAt = koAt + 0.5
	ArenaFx.sound("slam", nil, 0.7, 0.55, true)
	ArenaFx.muffle(true, 0.25)
	task.delay(T.KO_IMPACT, function()
		if run ~= me then
			return
		end
		if ArenaFx.settings.flashes >= 0.3 then
			-- (one or two frames in full colour)
			look(0.1, 0, 0.03, WHITE)
			rim(BROWN, 0.4);
			(grain :: ImageLabel).ImageTransparency = 1
			task.wait(0.05)
			if run ~= me then
				return
			end
		end
		toGrey(T.KO_DRAIN)
	end)
end

-- You were finished: a second impact, then the grey again until the new body.
function ArenaKoLook.finished()
	if not gui then
		return
	end
	koChar = player.Character
	koAt = os.clock()
	local me = take()
	impactFrame()
	task.delay(T.FINISH_IMPACT, function()
		if run == me then
			toGrey(0.15)
		end
	end)
end

-- THE REPLAY (ArenaReplay) borrows the picture: plain colour with soft dark edges, the still in black and white, and back
-- to the grey for the rest of the time down
function ArenaKoLook.replay()
	if gui then
		take()
		resting = false
		look(0.05, 0.06, 0, WHITE)
		rim(Color3.new(0, 0, 0), 0.4);
		(grain :: ImageLabel).ImageTransparency = 0.95
	end
end
function ArenaKoLook.still()
	if gui then
		take()
		impactFrame()
	end
end
function ArenaKoLook.grey()
	if gui and koChar then
		take()
		toGrey(0.2)
	end
end

-- You did it: a short impact frame and straight back to colour. (Never over your own grey.)
function ArenaKoLook.impact(seconds: number)
	if not gui or koChar then
		return
	end
	local me = take()
	impactFrame()
	task.delay(seconds, function()
		if run == me then
			toColour(0.12, me)
		end
	end)
end

-- up again, or a new body: the colour comes back
local function watch()
	local c = koChar
	if not c then
		return
	end
	if player.Character ~= c or not c.Parent or (os.clock() - koAt > 0.4 and c:GetAttribute("Out") ~= true) then
		koChar = nil
		toColour(0.35, take())
		ArenaFx.muffle(false, 0.5)
		return
	end
	local t = os.clock()
	if resting and t >= beatAt then
		beatAt = t + 0.95
		ArenaFx.sound("body", nil, 0.42, 0.5, true)
		task.delay(0.24, ArenaFx.sound, "body", nil, 0.26, 0.45, true)
	end
end

-- the film grain jumps about, some 20 times a second
local grainAt = 0
local rng = Random.new()
local function shimmer()
	local g, i = gui, grain
	if not g or not i or not g.Enabled or i.ImageTransparency >= 0.99 then
		return
	end
	local t = os.clock()
	if t - grainAt >= 0.05 then
		grainAt = t
		i.Position = UDim2.fromOffset(-rng:NextInteger(0, 120), -rng:NextInteger(0, 120))
	end
end

function ArenaKoLook.start(hud: ScreenGui)
	if not (T :: any).KO2 then
		return
	end
	local g = Instance.new("ScreenGui")
	g.Name = "KoLook"
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.DisplayOrder = 50 -- (over the HUD, under the GET UP button)
	g.Enabled = false
	pcall(function()
		(g :: any).ScreenInsets = Enum.ScreenInsets.None
	end)
	for _, d in { { 0.5, 0, 1, 0.42, 90 }, { 0.5, 1, 1, 0.42, -90 }, { 0, 0.5, 0.32, 1, 0 }, { 1, 0.5, 0.32, 1, 180 } } do
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(d[1], d[2])
		f.Position = UDim2.fromScale(d[1], d[2])
		f.Size = UDim2.fromScale(d[3], d[4])
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		f.Active = false
		local eg = Instance.new("UIGradient")
		eg.Rotation = d[5]
		eg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.45, 0.65), NumberSequenceKeypoint.new(1, 1) })
		eg.Parent = f
		f.Parent = g
		table.insert(edges, f)
	end
	local i = Instance.new("ImageLabel")
	i.Name = "Grain"
	i.BackgroundTransparency = 1
	i.Size = UDim2.new(1, 130, 1, 130)
	i.Image = GRAIN
	i.ScaleType = Enum.ScaleType.Tile
	i.TileSize = UDim2.fromOffset(64, 64)
	i.ImageTransparency = 1
	i.Active = false
	i.ZIndex = 2
	i.Parent = g
	grain = i
	g.Parent = hud.Parent
	gui = g
	local c = Instance.new("ColorCorrectionEffect")
	c.Name = "KoLook"
	c.Enabled = false
	c.Parent = Lighting
	cc = c
	RunService.Heartbeat:Connect(function()
		watch()
		shimmer()
	end)
end

return ArenaKoLook
