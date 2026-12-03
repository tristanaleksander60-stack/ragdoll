--!strict
-- SMALLER NAME PLATES ON SMALL SCREENS (2 Dec, owner: "make the names/tags smaller so they are not so much in the way
-- on a small screen"). The plate (ArenaTag, built on the server in ArenaCombat.makeTag) is 260 x 112 px at any
-- distance; on this client its parts go into one "Scaled" frame with a UIScale that shrinks toward the plate's bottom
-- centre, so it stays just over the head. PC (720 px high and up) keeps full size; a phone in landscape is about 0.6.
-- The markers stacked over the plate (FIGHT HIM, PAYBACK, VS) use `ArenaTagScale.height()` for its height.

local Players = game:GetService("Players")

local ArenaTagScale = {}

local PLATE_H = 112

function ArenaTagScale.get(): number
	local cam = workspace.CurrentCamera
	local y = if cam then cam.ViewportSize.Y else 720
	return math.clamp(y / 720, 0.6, 1)
end

-- the plate's height on this screen, in px (for markers placed right over it)
function ArenaTagScale.height(): number
	return math.floor(PLATE_H * ArenaTagScale.get() + 0.5)
end

local function fit(tag: BillboardGui, s: number)
	local box = tag:FindFirstChild("Scaled") :: Frame?
	if not box then
		if s >= 0.99 then
			return
		end
		local f = Instance.new("Frame")
		f.Name = "Scaled"
		f.AnchorPoint = Vector2.new(0.5, 1)
		f.Position = UDim2.fromScale(0.5, 1)
		f.Size = UDim2.fromScale(1, 1)
		f.BackgroundTransparency = 1
		local u = Instance.new("UIScale")
		u.Parent = f
		f.Parent = tag
		box = f
	end
	local b = box :: Frame
	for _, c in tag:GetChildren() do
		if c ~= b and c:IsA("GuiObject") then
			c.Parent = b
		end
	end
	local u = b:FindFirstChildOfClass("UIScale")
	if u and u.Scale ~= s then
		u.Scale = s
	end
end

local function pass()
	local s = ArenaTagScale.get()
	local function head(m: Instance?)
		local h = m and m:FindFirstChild("Head")
		local tag = h and h:FindFirstChild("ArenaTag")
		if tag and tag:IsA("BillboardGui") then
			fit(tag, s)
		end
		-- (3 Dec) the belt crown: the same anchor and bottom as the plate, so it shrinks with it and stays over it
		local crown = h and h:FindFirstChild("BeltMarker")
		if crown and crown:IsA("BillboardGui") then
			fit(crown, s)
		end
	end
	for _, p in Players:GetPlayers() do
		head(p.Character)
	end
	local bots = workspace:FindFirstChild("ArenaBots")
	if bots then
		for _, b in bots:GetChildren() do
			head(b)
		end
	end
end

function ArenaTagScale.start(_gui: ScreenGui)
	task.spawn(function()
		while true do
			local ok, err = pcall(pass)
			if not ok then
				warn("[ArenaTagScale] " .. tostring(err))
			end
			task.wait(0.5)
		end
	end)
end

return ArenaTagScale
