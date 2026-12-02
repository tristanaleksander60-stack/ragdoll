--!strict
-- FIRST FIGHT (2 Dec, the first two minutes): a new player who just finished the lesson lands on the court with no
-- goal (FIGHT ME is off, bots only come when your fists are up). Until their first real KO (the server's
-- `firstKo`), this shows one clear goal: a gold chip at the top ("FIRST FIGHT: KNOCK OUT A FIGHTER +$100") and a
-- "FIGHT HIM" marker with the distance over the nearest easy street bot (level <= GUIDE_BOT_MAX, else the lowest
-- level near), stacked in pixels over its name plate like PAYBACK. The server pays FIRST_KO_CASH on that KO.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaFoe = require(script.Parent:WaitForChild("ArenaFoe"))

local ArenaGuide = {}

local player = Players.LocalPlayer
local active = false
local chip: Frame? = nil
local marker: BillboardGui? = nil
local markerText: TextLabel? = nil
local target: Model? = nil

local function pickTarget(): Model?
	local me = player.Character
	local root = me and me:FindFirstChild("HumanoidRootPart") :: BasePart? -- lihfolk-ignore: findfirstchild-chain (a cast; root is checked next)
	local bots = workspace:FindFirstChild("ArenaBots")
	if not root or not bots then
		return nil
	end
	local best: Model?, bestScore = nil, math.huge
	for _, m in bots:GetChildren() do
		local head = m:FindFirstChild("Head")
		local lv = tonumber(m:GetAttribute("Level")) or 99
		if m:IsA("Model") and head and head:IsA("BasePart") and m:GetAttribute("Out") ~= true and lv < 10 then
			local d = (head.Position - root.Position).Magnitude
			-- (an easy bot wins unless it is far; stick with the one already marked unless another is much better)
			local score = d + (if lv <= T.GUIDE_BOT_MAX then 0 else 120) - (if m == target then 25 else 0)
			if score < bestScore then
				best, bestScore = m, score
			end
		end
	end
	return best
end

local function clearMarker()
	if marker then
		marker:Destroy()
	end
	marker, markerText, target = nil, nil, nil
end

local function tick()
	local on = active
	if chip then
		chip.Visible = on and not ArenaFoe.isShowing() -- (in a fight the foe bar takes this place)
	end
	if not on then
		clearMarker()
		return
	end
	local t = pickTarget()
	if t ~= target then
		clearMarker()
		local head = t and t:FindFirstChild("Head")
		if t and head and head:IsA("BasePart") then
			local g = Instance.new("BillboardGui")
			g.Name = "GuideMarker"
			g.Adornee = head
			-- (the name plate is 112 px over a 1.4-stud anchor; this sits in pixels right above it)
			g.Size = UDim2.fromOffset(260, 112 + 4 + 34)
			g.SizeOffset = Vector2.new(0, 0.5)
			g.StudsOffset = Vector3.new(0, 1.4, 0)
			g.AlwaysOnTop = true -- (a guide to a bot, never to a player)
			g.LightInfluence = 0
			g.ResetOnSpawn = false
			local l = Instance.new("TextLabel")
			l.Size = UDim2.fromOffset(170, 34)
			l.Position = UDim2.new(0.5, -85, 0, 0)
			l.BackgroundColor3 = T.GOLD
			l.TextColor3 = T.INK
			l.Font = Enum.Font.FredokaOne
			l.TextScaled = true
			l.Text = "\u{1F44A} FIGHT HIM"
			l.Parent = g
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0.4, 0)
			c.Parent = l
			local s = Instance.new("UIStroke")
			s.Color = T.INK
			s.Thickness = 2
			s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			s.Parent = l
			g.Parent = player:FindFirstChildOfClass("PlayerGui")
			marker, markerText, target = g, l, t
		end
	end
	local me = player.Character
	local root = me and me:FindFirstChild("HumanoidRootPart") :: BasePart? -- lihfolk-ignore: findfirstchild-chain (a cast; checked next)
	local head = target and target:FindFirstChild("Head") :: BasePart? -- lihfolk-ignore: findfirstchild-chain (a cast; checked next)
	if markerText and root and head then
		local d = math.floor((head.Position - root.Position).Magnitude)
		markerText.Text = if d > 12 then "\u{1F44A} FIGHT HIM \u{00B7} " .. d .. "m" else "\u{1F44A} FIGHT HIM"
	end
end

-- the profile from the server: the goal is on after the lesson until the first real KO
function ArenaGuide.setProfile(p: { [string]: any })
	active = p.lesson == true and p.firstKo == false
	tick()
end

function ArenaGuide.start(gui: ScreenGui)
	local f = Instance.new("Frame")
	f.Name = "FirstFight"
	f.AnchorPoint = Vector2.new(0.5, 0)
	-- (under the cash and the NEXT GLOVE bar; the foe bar uses the same place during a fight)
	f.Position = UDim2.fromScale(0.5, 0.15)
	f.Size = UDim2.fromOffset(380, 44)
	local cam = workspace.CurrentCamera
	local sc = Instance.new("UIScale")
	sc.Scale = math.clamp((if cam then cam.ViewportSize.Y else 720) / 640, 0.7, 1)
	sc.Parent = f
	f.BackgroundColor3 = T.INK
	f.BackgroundTransparency = 0.1
	f.Visible = false
	f.Parent = gui
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.3, 0)
	c.Parent = f
	local s = Instance.new("UIStroke")
	s.Color = T.GOLD
	s.Thickness = 2
	s.Parent = f
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, -20, 1, -10)
	l.Position = UDim2.fromOffset(10, 5)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = T.GOLD
	l.Text = "FIRST FIGHT: KNOCK OUT A FIGHTER \u{00B7} +$" .. T.FIRST_KO_CASH
	l.Parent = f
	chip = f
	task.spawn(function()
		while true do
			task.wait(0.5)
			local ok, err = pcall(tick)
			if not ok then
				warn("[ArenaGuide] " .. tostring(err))
			end
		end
	end)
end

return ArenaGuide
