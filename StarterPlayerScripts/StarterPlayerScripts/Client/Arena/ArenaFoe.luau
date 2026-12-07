--!strict
-- THE FOE BAR and THE HIT COUNTER (2 Dec, polish 3, fight feel; Square Up style). While you trade hits with someone
-- (you hit them or they hit you), a bar at the top shows who: [LV] NAME and their HP (the model's "HP" attribute),
-- a white ghost chunk that drains after the red fill, a flash on each hit, "KO!" when they go down; it fades 3.5 s
-- after the last exchange. Your own clean hits in a row (each within COMBO_GAP s) count up on the right: "3 HITS!",
-- popping bigger and warmer as the chain grows; a hit taken or a pause ends the chain.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))

local ArenaFoe = {}

local player = Players.LocalPlayer
local SHOW_FOR = 3.5
local COMBO_GAP = 1.2

local gui: ScreenGui
local bar: Frame
local nameLabel: TextLabel
local fill: Frame
local ghost: Frame
local koLabel: TextLabel
local counter: TextLabel
local counterScale: UIScale
local foe: Model? = nil
local lastTrade = 0
local ghostFrac = 1
local ghostHoldUntil = 0
local combo = 0
local lastLanded = 0
local conn: RBXScriptConnection? = nil

local function hpFrac(m: Model): number
	return math.clamp((tonumber(m:GetAttribute("HP")) or T.HP) / T.HP, 0, 1)
end

local function nameOf(m: Model): string
	local p = Players:GetPlayerFromCharacter(m)
	if p then
		return p.DisplayName
	end
	local h = m:FindFirstChildOfClass("Humanoid")
	return if h and h.DisplayName ~= "" then h.DisplayName else m.Name
end

local function step()
	local t = os.clock()
	local m = foe
	if not m or not m.Parent or t - lastTrade > SHOW_FOR then
		bar.Visible = false
		foe = nil
		if conn then
			conn:Disconnect()
			conn = nil
		end
		return
	end
	local f = hpFrac(m)
	fill.Size = UDim2.fromScale(f, 1)
	-- (the ghost waits a beat, then drains down to the fill)
	if f > ghostFrac then
		ghostFrac = f
	elseif t > ghostHoldUntil then
		ghostFrac = math.max(f, ghostFrac - 0.9 * (1 / 60))
	end
	ghost.Size = UDim2.fromScale(ghostFrac, 1)
	koLabel.Visible = m:GetAttribute("Out") == true
end

local function show(m: Model)
	-- (2 Dec, owner: "remove this extra HP thing completely") the foe bar is off; the name plates carry the HP
	if not T.FOE_BAR then
		return
	end
	-- (not in the lesson: its instruction panel holds the top of the screen)
	local lesson = gui:FindFirstChild("Lesson")
	if lesson and lesson:IsA("GuiObject") and lesson.Visible then
		return
	end
	if foe ~= m then
		foe = m
		ghostFrac = hpFrac(m)
		local lv = tonumber(m:GetAttribute("Level"))
		nameLabel.Text = (if lv then "[" .. lv .. "] " else "") .. string.upper(nameOf(m))
	end
	lastTrade = os.clock()
	ghostHoldUntil = lastTrade + 0.35
	bar.Visible = true
	if not conn then
		conn = RunService.RenderStepped:Connect(step)
	end
end

-- A landed hit (ArenaClient onHit): `att` hit `vic`; `blocked` = it was blocked.
function ArenaFoe.hit(att: Model?, vic: Model?, blocked: boolean)
	local me = player.Character
	if not me then
		return
	end
	if att == me and vic then
		show(vic)
		fill.BackgroundColor3 = Color3.new(1, 1, 1)
		TweenService:Create(fill, TweenInfo.new(0.18), { BackgroundColor3 = T.RED }):Play()
		if not blocked then
			local t = os.clock()
			combo = if t - lastLanded <= COMBO_GAP then combo + 1 else 1
			lastLanded = t
			-- (2 Dec, owner: "3 HITS stuck on my screen") a new chain after a gap clears the old count at once
			if combo < 2 then
				counter.Visible = false
			end
			if combo >= 2 then
				counter.Text = (if (T :: any).NO_TEXT ~= false then "x" .. combo else combo .. " HITS!")
				counter.TextColor3 = Color3.new(1, 1, 1):Lerp(T.GOLD, math.clamp((combo - 1) / 4, 0, 1))
				counter.Visible = true
				counterScale.Scale = 1.35 + math.min(combo, 8) * 0.04
				TweenService:Create(counterScale, TweenInfo.new(0.16, Enum.EasingStyle.Back), { Scale = 1 }):Play()
				local mine = lastLanded
				task.delay(COMBO_GAP + 0.3, function()
					if lastLanded == mine then
						counter.Visible = false
						combo = 0
					end
				end)
			end
		end
	elseif vic == me and att then
		show(att)
		combo = 0
		counter.Visible = false
	end
end

-- A KO: the bar says KO! for its foe.
function ArenaFoe.ko(victim: Model?)
	if victim and victim == foe then
		lastTrade = os.clock()
		koLabel.Visible = true
	end
end

function ArenaFoe.isShowing(): boolean
	return bar ~= nil and bar.Visible
end

function ArenaFoe.start(hud: ScreenGui)
	gui = hud
	local cam = workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local k = math.clamp(vp.Y / 640, 0.7, 1)
	bar = Instance.new("Frame")
	bar.Name = "FoeBar"
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.fromScale(0.5, 0.13)
	bar.Size = UDim2.fromOffset(210, 30) -- (2 Dec, owner: "much smaller on every device"; was 360 x 52)
	bar.BackgroundColor3 = T.INK
	bar.BackgroundTransparency = 0.15
	bar.Visible = false
	bar.Parent = gui
	local sc = Instance.new("UIScale")
	sc.Scale = k
	sc.Parent = bar
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 7)
	c.Parent = bar
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(10, 10, 12)
	st.Thickness = 2
	st.Parent = bar
	nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, -12, 0, 12)
	nameLabel.Position = UDim2.fromOffset(6, 3)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.FredokaOne
	nameLabel.TextScaled = true
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.TextColor3 = Color3.new(1, 1, 1)
	nameLabel.Parent = bar
	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, -12, 0, 9)
	track.Position = UDim2.fromOffset(6, 17)
	track.BackgroundColor3 = Color3.fromRGB(40, 42, 50)
	track.ClipsDescendants = true
	track.Parent = bar
	local tc = Instance.new("UICorner")
	tc.CornerRadius = UDim.new(0, 4)
	tc.Parent = track
	ghost = Instance.new("Frame")
	ghost.Size = UDim2.fromScale(1, 1)
	ghost.BackgroundColor3 = Color3.fromRGB(255, 236, 210)
	ghost.BorderSizePixel = 0
	ghost.Parent = track
	fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = T.RED
	fill.BorderSizePixel = 0
	fill.ZIndex = 2
	fill.Parent = track
	koLabel = Instance.new("TextLabel")
	koLabel.Size = UDim2.fromOffset(40, 18)
	koLabel.Position = UDim2.new(1, -46, 0, -3)
	koLabel.BackgroundTransparency = 1
	koLabel.Font = Enum.Font.LuckiestGuy
	koLabel.TextScaled = true
	koLabel.TextColor3 = T.GOLD
	koLabel.TextStrokeTransparency = 0
	koLabel.Text = if (T :: any).NO_TEXT ~= false then "\u{1F4AB}" else "KO!"
	koLabel.Rotation = -8
	koLabel.ZIndex = 3
	koLabel.Visible = false
	koLabel.Parent = bar
	counter = Instance.new("TextLabel")
	counter.Name = "HitCounter"
	counter.AnchorPoint = Vector2.new(0.5, 0.5)
	counter.Position = UDim2.fromScale(0.68, 0.36)
	counter.Size = UDim2.fromOffset(math.floor(110 * k), math.floor(32 * k))
	counter.BackgroundTransparency = 1
	counter.Font = Enum.Font.LuckiestGuy
	counter.TextScaled = true
	counter.TextColor3 = Color3.new(1, 1, 1)
	counter.TextStrokeTransparency = 0
	counter.Rotation = 6
	counter.Visible = false
	counter.Parent = gui
	counterScale = Instance.new("UIScale")
	counterScale.Parent = counter
end

return ArenaFoe
