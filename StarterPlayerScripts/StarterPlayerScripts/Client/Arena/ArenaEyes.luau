--!strict
-- KNOCKED OUT: YOUR EYES (2 Dec, owner: "the whole screen goes black when you are knocked out, then your eyes open
-- slowly on the ground over 1-2 s; not just a black screen, you must feel the eye close and open, a bit blurred,
-- lag-free, full fps on phones"). Two eyelids (huge black circles, so their edges are curved like a lid, with a soft
-- dark rim) snap shut, stay shut a beat, crack open, droop half shut again, then open; a camera blur fades out as they
-- open. Cheap: two frames moved by TweenService and one BlurEffect that is off again when the eyes are open.

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local ArenaEyes = {}

local gui: ScreenGui? = nil
local top: Frame? = nil
local bottom: Frame? = nil
local blur: BlurEffect? = nil
local run = 0

local OPEN_TOP, OPEN_BOTTOM = -0.04, 1.04 -- (the lids' edge positions, screen heights, wide open)

local function lid(parent: Instance, anchorY: number): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, anchorY)
	-- a circle twice the screen's width: across the screen its edge bows like a real lid
	f.SizeConstraint = Enum.SizeConstraint.RelativeXX
	f.Size = UDim2.fromScale(2.2, 2.2)
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BorderSizePixel = 0
	f.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
	-- the soft rim: a wide half-dark stroke round the lid's edge
	local s = Instance.new("UIStroke")
	s.Color = Color3.new(0, 0, 0)
	s.Thickness = 46
	s.Transparency = 0.45
	s.Parent = f
	return f
end

local function build()
	if gui and gui.Parent then
		return
	end
	local g = Instance.new("ScreenGui")
	g.Name = "KnockedEyes"
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.DisplayOrder = 50 -- (over the HUD and the KO card)
	g.Enabled = false
	pcall(function()
		(g :: any).ScreenInsets = Enum.ScreenInsets.None
	end)
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = g
	top = lid(g, 1)
	bottom = lid(g, 0)
end

local function set(t: number, b: number)
	(top :: Frame).Position = UDim2.fromScale(0.5, t);
	(bottom :: Frame).Position = UDim2.fromScale(0.5, b)
end

local function move(t: number, b: number, dur: number, style: Enum.EasingStyle, dir: Enum.EasingDirection)
	local info = TweenInfo.new(dur, style, dir)
	TweenService:Create(top :: Frame, info, { Position = UDim2.fromScale(0.5, t) }):Play()
	TweenService:Create(bottom :: Frame, info, { Position = UDim2.fromScale(0.5, b) }):Play()
end

-- Your own body was knocked out.
function ArenaEyes.knockedOut()
	build()
	run += 1
	local me = run
	local g = gui :: ScreenGui
	set(OPEN_TOP, OPEN_BOTTOM)
	g.Enabled = true
	local cam = workspace.CurrentCamera
	local b = blur
	if not b or not b.Parent then
		b = Instance.new("BlurEffect")
		b.Name = "KnockedBlur"
		b.Parent = cam
		blur = b
	end
	local phone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local maxBlur = if phone then 14 else 22
	local bl = b :: BlurEffect
	bl.Size = maxBlur
	bl.Enabled = true
	-- shut: the lids meet a little past the middle (the rims overlap: no gap)
	move(0.56, 0.44, 0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local function still(): boolean
		return run == me
	end
	task.delay(0.16 + 0.35, function()
		if not still() then
			return
		end
		-- crack open
		move(0.4, 0.6, 0.4, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		TweenService:Create(bl, TweenInfo.new(1.75, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Size = 0 }):Play()
		task.delay(0.4, function()
			if not still() then
				return
			end
			-- heavy lids: half shut again
			move(0.47, 0.53, 0.3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			task.delay(0.3, function()
				if not still() then
					return
				end
				-- and open
				move(OPEN_TOP, OPEN_BOTTOM, 1.05, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
				task.delay(1.1, function()
					if still() then
						g.Enabled = false
						bl.Enabled = false
					end
				end)
			end)
		end)
	end)
end

return ArenaEyes
