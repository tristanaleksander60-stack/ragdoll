--!strict
-- COOLDOWN WIPE (owner 2 Dec, from SQUARE UP: "no time or text, show it on the icon"): a dark veil over a button
-- that clears clockwise from 12 o'clock as the wait runs out, like a clock hand. Two clipped halves, each a full-size
-- veil cut by a hard-edged UIGradient whose Rotation follows the hand.
--   local set = CooldownWipe.attach(button, 1)   -- 1 = round button, 0.2 = rounded square
--   set(remaining)                                -- 1 = just started (all dark) ... 0 = ready (gone)

local CooldownWipe = {}

local HARD = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(0.501, 1),
	NumberSequenceKeypoint.new(1, 1),
})

function CooldownWipe.attach(b: GuiObject, roundness: number?, darkness: number?): (number) -> ()
	local old = b:FindFirstChild("CooldownWipe")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Frame")
	root.Name = "CooldownWipe"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.ZIndex = b.ZIndex + 3
	root.Active = false
	root.Visible = false
	root.ClipsDescendants = true -- (2 Dec: never past the button's own box)
	root.Parent = b
	local halves: { [string]: { clip: Frame, g: UIGradient } } = {}
	for _, side in { "R", "L" } do
		local clip = Instance.new("Frame")
		clip.Name = side
		clip.Size = UDim2.fromScale(0.5, 1)
		clip.Position = UDim2.fromScale(if side == "R" then 0.5 else 0, 0)
		clip.BackgroundTransparency = 1
		clip.ClipsDescendants = true
		clip.ZIndex = root.ZIndex
		clip.Parent = root
		local inner = Instance.new("Frame")
		inner.Size = UDim2.fromScale(2, 1)
		inner.Position = UDim2.fromScale(if side == "R" then -1 else 0, 0)
		inner.BackgroundColor3 = Color3.new(0, 0, 0)
		inner.BackgroundTransparency = darkness or 0.45
		inner.BorderSizePixel = 0
		inner.ZIndex = root.ZIndex
		inner.Parent = clip
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(roundness or 1, 0)
		c.Parent = inner
		local g = Instance.new("UIGradient")
		g.Transparency = HARD
		g.Parent = inner
		halves[side] = { clip = clip, g = g }
	end
	return function(remaining: number)
		if remaining <= 0.001 then
			root.Visible = false
			return
		end
		root.Visible = true
		-- e = the cleared angle, clockwise from 12 o'clock; the dark side of each half-plane faces (cos e, sin e)
		local e = (1 - math.clamp(remaining, 0, 1)) * 360
		halves.R.clip.Visible = e < 180
		halves.R.g.Rotation = e + 180
		halves.L.g.Rotation = math.max(e, 180) + 180
	end
end

return CooldownWipe
