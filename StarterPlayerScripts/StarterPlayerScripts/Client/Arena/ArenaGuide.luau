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
local ArenaTagScale = require(script.Parent:WaitForChild("ArenaTagScale"))
local ArenaHud = require(script.Parent:WaitForChild("ArenaHud"))
local ArenaFx = require(script.Parent:WaitForChild("ArenaFx"))
local ArenaSigns = require(script.Parent:WaitForChild("ArenaSigns"))

local ArenaGuide = {}

local player = Players.LocalPlayer
local active = false
local nextFoe = false -- (7 Dec, T.NEXT_FOE_KOS: the arrow over the next easy fighter)
local chip: Frame? = nil
local chipText: TextLabel? = nil
local chipFill: Frame? = nil
local goal: { [string]: any } = { on = false }
local marker: BillboardGui? = nil
local markerText: TextLabel? = nil
local target: Model? = nil
-- (3 Dec, FIRST FIGHT TIPS) when the first fight began, and which tips were shown
local fightAt: number? = nil
local tipsDone: { [number]: boolean } = {}
local TOUCH_TIP = game:GetService("UserInputService").TouchEnabled and not game:GetService("UserInputService").MouseEnabled
local PAD_TIP = game:GetService("UserInputService").GamepadEnabled and not game:GetService("UserInputService").KeyboardEnabled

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
	-- (2 Dec, polish 4) after the FIRST FIGHT the same chip shows the visit's goal (ArenaGoals) with its progress;
	-- during a fight it steps down under the foe bar instead of hiding
	-- (2 Dec, owner: one bar for every next goal) the HUD's bar under the cash shows the FIRST FIGHT and the visit's
	-- goal now (ArenaHud.setGoal / setProfile); this chip stays hidden
	if chip then
		chip.Visible = false
	end
	if false and chip and chipText and chipFill then
		local fight = ArenaFoe.isShowing()
		chip.Position = UDim2.fromScale(0.5, 0.15)
		if on then
			chip.Visible = not fight
			chipText.Text = "FIRST FIGHT: KNOCK OUT A FIGHTER \u{00B7} +$" .. T.FIRST_KO_CASH
			chipFill.Visible = false
		elseif goal.on then
			local have, need = tonumber(goal.have) or 0, math.max(1, tonumber(goal.need) or 1)
			chip.Visible = true
			chip.Position = UDim2.new(0.5, 0, 0.15, if fight then 60 else 0)
			chipText.Text = "\u{1F3AF} " .. tostring(goal.text) .. "  " .. have .. "/" .. need .. " \u{00B7} +$" .. tostring(goal.cash)
			chipFill.Visible = true
			chipFill.Size = UDim2.fromScale(math.clamp(have / need, 0, 1), 1)
		else
			chip.Visible = false
		end
	end
	if not on then
		clearMarker()
		if nextFoe then
			-- (fists up = in a fight: no arrow)
			local foe = if ArenaHud.isSquared() then nil else pickTarget()
			target = foe
			ArenaSigns.arrow(foe, 4.5)
		end
		return
	end
	-- (2 Dec, owner: "remove the FIGHT HIM tag completely") no marker over the bot any more; the target is still picked
	-- so the FIRST FIGHT raises your fists by itself when you walk up to it
	target = pickTarget()
	local me = player.Character
	local root = me and me:FindFirstChild("HumanoidRootPart") :: BasePart? -- lihfolk-ignore: findfirstchild-chain (a cast; checked next)
	local head = target and target:FindFirstChild("Head") :: BasePart? -- lihfolk-ignore: findfirstchild-chain (a cast; checked next)
	-- (3 Dec, owner: fists stay down after the tutorial; the nearest bot walks up calm and the player chooses to hit him) no
	-- automatic fists up near him any more
	-- FIRST FIGHT TIPS: KICK, then DUCK, a word over the fighter and the phone button flashing, once each
	if root and head and ArenaHud.isSquared() and (head.Position - root.Position).Magnitude <= 9 then
		fightAt = fightAt or os.clock()
	end
	if fightAt and head then
		for i, tip in T.FIRST_FIGHT_TIPS do
			if not tipsDone[i] and os.clock() - (fightAt :: number) >= tip.at then
				tipsDone[i] = true
				local text = if TOUCH_TIP then tip.word elseif PAD_TIP then tip.word .. " " .. tip.pad else tip.word .. " " .. tip.pc
				ArenaFx.pop((head :: BasePart).Position + Vector3.new(0, 3, 0), text, T.GOLD, 1.3)
				ArenaHud.nudge(tip.kind)
			end
		end
	end
end

function ArenaGuide.setProfile(p: { [string]: any })
	active = p.lesson == true and p.firstKo == false
	local was = nextFoe
	nextFoe = (T :: any).NEXT_FOE_ARROW ~= false and p.lesson == true and p.firstKo == true and (tonumber(p.kos) or 0) < (T :: any).NEXT_FOE_KOS
	if was and not nextFoe then
		ArenaSigns.arrow(nil)
	end
	tick()
end

-- the visit's goal from the server (ArenaGoals "Goal": on, text, have, need, cash)
function ArenaGuide.setGoal(g: { [string]: any })
	goal = g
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
	l.ZIndex = 2
	l.Parent = f
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = T.GOLD
	fill.BackgroundTransparency = 0.7
	fill.BorderSizePixel = 0
	fill.Visible = false
	fill.Parent = f
	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(0.3, 0)
	fc.Parent = fill
	chip, chipText, chipFill = f, l, fill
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
