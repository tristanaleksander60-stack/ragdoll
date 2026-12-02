--!strict
-- ROCKED (2 Dec, fight polish 4): under ROCKED_AT of your life your own screen tells you a KO is close: dark red
-- edges that pulse with a heartbeat, the colour draining, a slow drunk sway of the camera and a low thump on every
-- beat; all of it grows as the life drops (full at ROCKED_FULL) and goes when you heal, get knocked out or the life
-- comes back. Everyone else sees you wobble (ArenaAnim reads the same "HP" attribute). Cheap: four gradient frames,
-- one ColorCorrectionEffect (off when not rocked), one render-step bind; no blur.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaFx = require(script.Parent:WaitForChild("ArenaFx"))

local ArenaRocked = {}

local player = Players.LocalPlayer
local edges: { Frame } = {}
local cc: ColorCorrectionEffect? = nil
local level = 0 -- smoothed 0..1
local beatAt = 0

-- how rocked a body is (0 = fine, 1 = about to go), from its "HP" attribute; 0 while OUT
function ArenaRocked.of(model: Model?): number
	if not model or model:GetAttribute("Out") == true then
		return 0
	end
	local hp = tonumber(model:GetAttribute("HP"))
	if not hp then
		return 0
	end
	local f = hp / T.HP
	return math.clamp((T.ROCKED_AT - f) / (T.ROCKED_AT - T.ROCKED_FULL), 0, 1)
end

local function edge(gui: ScreenGui, anchor: Vector2, pos: UDim2, size: UDim2, rot: number)
	local f = Instance.new("Frame")
	f.AnchorPoint = anchor
	f.Position = pos
	f.Size = size
	f.BackgroundColor3 = Color3.fromRGB(110, 0, 10)
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	f.Active = false
	f.Parent = gui
	local g = Instance.new("UIGradient")
	g.Rotation = rot
	g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	g.Parent = f
	table.insert(edges, f)
end

local function render(dt: number)
	local want = ArenaRocked.of(player.Character)
	level += (want - level) * math.min(1, dt * 4)
	if level < 0.01 then
		if level ~= 0 then
			level = 0
			for _, f in edges do
				f.BackgroundTransparency = 1
			end
			if cc then
				(cc :: ColorCorrectionEffect).Enabled = false
			end
		end
		return
	end
	local t = os.clock()
	-- the heartbeat: faster as it gets worse (70 -> 120 a minute), a double beat
	local bpm = 70 + 50 * level
	local period = 60 / bpm
	local ph = (t % period) / period
	local pulse = math.max(math.exp(-((ph - 0.05) / 0.05) ^ 2), 0.6 * math.exp(-((ph - 0.22) / 0.05) ^ 2))
	if t - beatAt >= period then
		beatAt = t
		ArenaFx.sound("body", nil, 0.18 + 0.3 * level, 0.55)
	end
	for _, f in edges do
		f.BackgroundTransparency = 1 - (0.35 + 0.35 * pulse) * level
	end
	local c = cc
	local cam = workspace.CurrentCamera
	if not c or not c.Parent then
		c = Instance.new("ColorCorrectionEffect")
		c.Name = "Rocked"
		c.Parent = cam
		cc = c
	end
	local e = c :: ColorCorrectionEffect
	e.Enabled = true
	e.Saturation = -0.55 * level
	e.TintColor = Color3.new(1, 1 - 0.12 * level, 1 - 0.12 * level)
	-- the drunk sway (after the camera scripts have placed the camera)
	if cam then
		local roll = math.sin(t * 1.3) * 2.2 * level
		local pitch = math.sin(t * 0.9 + 1) * 1.0 * level
		cam.CFrame = cam.CFrame * CFrame.Angles(math.rad(pitch), 0, math.rad(roll))
	end
end

function ArenaRocked.start(gui: ScreenGui)
	local g = Instance.new("ScreenGui")
	g.Name = "Rocked"
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.DisplayOrder = -5 -- (under the HUD)
	pcall(function()
		(g :: any).ScreenInsets = Enum.ScreenInsets.None
	end)
	g.Parent = gui.Parent
	edge(g, Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0), UDim2.fromScale(1, 0.3), 90)
	edge(g, Vector2.new(0.5, 1), UDim2.fromScale(0.5, 1), UDim2.fromScale(1, 0.3), -90)
	edge(g, Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5), UDim2.fromScale(0.22, 1), 0)
	edge(g, Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5), UDim2.fromScale(0.22, 1), 180)
	RunService:BindToRenderStep("ArenaRocked", Enum.RenderPriority.Camera.Value + 2, function(dt)
		local ok, err = pcall(render, dt)
		if not ok then
			warn("[ArenaRocked] " .. tostring(err))
		end
	end)
end

return ArenaRocked
