--!strict
-- (8 Dec, owner: "claim your gift at the Christmas tree", T.TREE_GIFT) the sign over the gift pile under the court's tree:
-- DEC <day> on top, then CLAIM! while today's advent door is shut, or NEXT IN h:mm:ss to the next UTC day once it is
-- open. Reads the AdventDoor / AdventDone attributes the server sets (ArenaShop sendDaily); the prompt shows only
-- while there is something to claim. The server still decides (ArenaShop.advent).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning")) :: any

local ArenaTreeGift = {}

local player = Players.LocalPlayer
local signs: { [Instance]: { top: TextLabel, low: TextLabel, prompt: ProximityPrompt? } } = {}

local function label(parent: Instance, y: number, h: number, colour: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, h)
	l.Position = UDim2.fromScale(0, y)
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = colour
	l.Text = ""
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(20, 20, 26)
	s.Thickness = 3
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = l
	l.Parent = parent
	return l
end

local function add(anchor: Instance)
	if signs[anchor] or not anchor:IsA("BasePart") then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "TreeGiftSign"
	bb.Adornee = anchor
	bb.Size = UDim2.fromOffset(220, 96)
	bb.StudsOffset = Vector3.new(0, 4.5, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 90
	bb.LightInfluence = 0
	bb.Parent = player:WaitForChild("PlayerGui")
	signs[anchor] = {
		top = label(bb, 0, 0.52, Color3.new(1, 1, 1)),
		low = label(bb, 0.54, 0.4, Color3.fromRGB(255, 214, 64)),
		prompt = anchor:FindFirstChildOfClass("ProximityPrompt"),
	}
	anchor.Destroying:Connect(function()
		bb:Destroy()
		signs[anchor] = nil
	end)
end

local function clock(sec: number): string
	sec = math.max(0, math.floor(sec))
	return string.format("%d:%02d:%02d", sec // 3600, (sec % 3600) // 60, sec % 60)
end

local function refresh()
	local door = player:GetAttribute("AdventDoor")
	local done = player:GetAttribute("AdventDone") == true
	local now = os.time()
	local d = os.date("!*t", now)
	local top = if typeof(door) == "number" and door > 0 then "DEC " .. door else "DEC " .. d.day
	local open = typeof(door) == "number" and door > 0 and not done
	local low = if open then "CLAIM!" else "NEXT IN " .. clock(86400 - (now % 86400))
	if typeof(door) ~= "number" or door <= 0 then
		low = "SOON"
	end
	for _, s in signs do
		s.top.Text = top
		s.low.Text = low
		if s.prompt then
			s.prompt.Enabled = open
		end
	end
end

function ArenaTreeGift.start()
	if not T.TREE_GIFT then
		return
	end
	for _, a in CollectionService:GetTagged("TreeGift") do
		add(a)
	end
	CollectionService:GetInstanceAddedSignal("TreeGift"):Connect(add)
	task.spawn(function()
		while true do
			refresh()
			task.wait(1)
		end
	end)
end

return ArenaTreeGift
