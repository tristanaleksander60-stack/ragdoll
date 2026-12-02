--!strict
-- GET UP (2 Dec, owner: "when you are knocked out there is no HUD on your screen, only a GET UP button you have to
-- spam to get up before you are stomped"). The server's "Downed" turns the whole HUD off; when this down can still
-- be got up from, one big GET UP button sits low in the middle with a bar of the time left. Every press (tap, click,
-- SPACE, or A on a pad) sends "Mash" (the server takes ArenaTuning.MASH_STEP off the time down) and pops the button.
-- The last down of a life shows nothing: you stay down. Back up or a new body: the HUD comes back.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaHud = require(script.Parent:WaitForChild("ArenaHud"))
local ArenaFx = require(script.Parent:WaitForChild("ArenaFx"))

local ArenaGetUp = {}

local player = Players.LocalPlayer
local hud: ScreenGui? = nil
local hudWas = true
local down = false
local own: ScreenGui? = nil
local btn: TextButton? = nil
local fill: Frame? = nil
local pop: UIScale? = nil
local outAt = 0
local outUntil = 0
local lastPress = 0

local function press()
	local t = os.clock()
	if not down or not btn or not (btn :: TextButton).Visible or t - lastPress < T.MASH_GAP then
		return
	end
	lastPress = t
	outUntil = math.max(outAt + T.MASH_MIN, outUntil - T.MASH_STEP)
	ArenaHud.ask("Mash", nil)
	local s = pop
	if s then
		s.Scale = 1.15
		TweenService:Create(s, TweenInfo.new(0.12, Enum.EasingStyle.Quad), { Scale = 1 }):Play()
	end
	ArenaFx.haptic(0.2, 30)
end

local function bar()
	local f = fill
	if not f or not down then
		return
	end
	local total = math.max(0.1, outUntil - outAt)
	f.Size = UDim2.fromScale(math.clamp((outUntil - os.clock()) / total, 0, 1), 1)
end

-- the server: you are down (wake = this down can still be got up from; t = its time in s)
function ArenaGetUp.down(a: { [string]: any })
	local g = hud
	if not g then
		return
	end
	if not down then
		hudWas = g.Enabled
	end
	down = true
	g.Enabled = false
	outAt = os.clock()
	outUntil = outAt + (tonumber(a.t) or T.OUT_TIME)
	local wake = a.wake == true
	if own then
		(own :: ScreenGui).Enabled = wake
	end
	if wake then
		ContextActionService:BindActionAtPriority("ArenaGetUp", function(_n, state)
			if state == Enum.UserInputState.Begin then
				press()
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 50, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
	end
end

-- back up, or a new body
function ArenaGetUp.up()
	if not down then
		return
	end
	down = false
	ContextActionService:UnbindAction("ArenaGetUp")
	if own then
		(own :: ScreenGui).Enabled = false
	end
	if hud then
		(hud :: ScreenGui).Enabled = hudWas
	end
end

function ArenaGetUp.start(gui: ScreenGui)
	hud = gui
	local g = Instance.new("ScreenGui")
	g.Name = "GetUp"
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.DisplayOrder = 55 -- (over the knocked-out eyes)
	g.Enabled = false
	g.Parent = gui.Parent
	own = g
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local padOnly = UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled
	local b = Instance.new("TextButton")
	b.Name = "GetUpButton"
	b.AnchorPoint = Vector2.new(0.5, 1)
	b.Position = UDim2.new(0.5, 0, 0.86, 0)
	b.Size = UDim2.fromOffset(if touch then 220 else 240, if touch then 86 else 78)
	b.BackgroundColor3 = T.GOLD
	b.AutoButtonColor = false
	b.Text = ""
	b.Parent = g
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.3, 0)
	c.Parent = b
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(10, 10, 12)
	st.Thickness = 4
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = b
	local s = Instance.new("UIScale")
	s.Parent = b
	pop = s
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, -16, 0.62, 0)
	l.Position = UDim2.new(0, 8, 0.08, 0)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.LuckiestGuy
	l.TextScaled = true
	l.TextColor3 = Color3.fromRGB(10, 10, 12)
	l.Text = "GET UP!"
	l.Parent = b
	local k = Instance.new("TextLabel")
	k.Size = UDim2.new(1, -16, 0.22, 0)
	k.Position = UDim2.new(0, 8, 0.68, 0)
	k.BackgroundTransparency = 1
	k.Font = Enum.Font.FredokaOne
	k.TextScaled = true
	k.TextColor3 = Color3.fromRGB(10, 10, 12)
	k.Text = if touch then "TAP FAST!" elseif padOnly then "SPAM \u{24B6}" else "SPAM SPACE / CLICK"
	k.Parent = b
	-- the time left before you get up by yourself
	local track = Instance.new("Frame")
	track.AnchorPoint = Vector2.new(0.5, 0)
	track.Position = UDim2.new(0.5, 0, 1, 8)
	track.Size = UDim2.new(1, 0, 0, 8)
	track.BackgroundColor3 = Color3.fromRGB(10, 10, 12)
	track.BackgroundTransparency = 0.3
	track.Parent = b
	local tc = Instance.new("UICorner")
	tc.CornerRadius = UDim.new(1, 0)
	tc.Parent = track
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.Parent = track
	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(1, 0)
	fc.Parent = f
	fill = f
	btn = b
	b.Activated:Connect(press)
	game:GetService("RunService").Heartbeat:Connect(bar)
	player.CharacterAdded:Connect(ArenaGetUp.up)
end

return ArenaGetUp
