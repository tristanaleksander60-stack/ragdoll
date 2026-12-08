--!strict
-- GET UP (2 Dec, owner: "when you are knocked out there is no HUD on your screen, only a GET UP button you have to
-- spam to get up before you are stomped"). The server's "Downed" turns the whole HUD off; when this down can still
-- be got up from, one big GET UP button sits low in the middle with a bar of the time left. Every press (tap, click,
-- SPACE, or A on a pad) sends "Mash" (the server takes ArenaTuning.MASH_STEP off the time down) and pops the button.
-- The last down of a life shows no button: you stay down. Back up or a new body: the HUD comes back.
-- STOMP x3 (2 Dec, owner): every stomp you take before the third is a moment of its own on your screen: a red
-- flash, a hard shake, a heavy thud, a buzz, the big "STOMPED 1/3" over the button and the button jolting.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaHud = require(script.Parent:WaitForChild("ArenaHud"))
local ArenaFx = require(script.Parent:WaitForChild("ArenaFx"))
local ArenaSigns = require(script.Parent:WaitForChild("ArenaSigns"))

local ArenaGetUp = {}

local player = Players.LocalPlayer
local hud: ScreenGui? = nil
local down = false
local own: ScreenGui? = nil
local btn: TextButton? = nil
local fill: Frame? = nil
local pop: UIScale? = nil
local outAt = 0
local outUntil = 0
local lastPress = 0
local flash: Frame? = nil
local word: TextLabel? = nil
-- (3 Dec, owner: "the second time you are knocked out the screen must say WASTED, not STOMPED 2/3") the last down
-- of a life (no GET UP) shows a big WASTED that stays; the stomps on it still flash and shake but leave the word
local final = false
local WORD_SIZE = UDim2.new(0.8, 0, 0.12, 0)
local WORD_AT = UDim2.new(0.5, 0, 0.62, 0)
local WASTED_SIZE = UDim2.new(0.9, 0, 0.22, 0)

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
	down = true
	g.Enabled = false
	g:SetAttribute("Down", true) -- (ArenaStompCam leaves it off while you are down)
	outAt = os.clock()
	outUntil = outAt + (tonumber(a.t) or T.OUT_TIME)
	local wake = a.wake == true
	if own then
		(own :: ScreenGui).Enabled = true -- (the stomp moments show on the last down too)
	end
	local auto = (T :: any).AUTO_GETUP ~= nil -- (8 Dec: you get up by yourself, no button and no key)
	if btn then
		(btn :: TextButton).Visible = wake and not auto
	end
	final = a.last == true
	local w0 = word
	if w0 then
		if final then
			w0.Text = if ArenaSigns.on then "\u{1F480}" else "WASTED"
			w0.Size = WASTED_SIZE
			if (T :: any).KO2 then
				w0.Position = UDim2.fromScale(0.5, 0.24) -- (over the body in the KO picture, not on it)
			end
			w0.TextTransparency = 1
			TweenService:Create(w0, TweenInfo.new(0.35), { TextTransparency = 0 }):Play()
			local sc = w0:FindFirstChildOfClass("UIScale")
			if sc then
				sc.Scale = 1.6
				TweenService:Create(sc, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			end
		else
			w0.Size = WORD_SIZE
			w0.Position = WORD_AT
			w0.TextTransparency = 1
		end
	end
	if wake and not auto then
		ContextActionService:BindActionAtPriority("ArenaGetUp", function(_n, state)
			if state == Enum.UserInputState.Begin then
				press()
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 50, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
	end
end

-- a stomp on you that did not finish you yet (n of need; by = who); hold = the seconds it added to your time down
function ArenaGetUp.stomped(n: number, need: number, by: string?, hold: number)
	if not down then
		return
	end
	outUntil = math.min(outAt + T.OUT_TIME + hold * need, outUntil + hold)
	local f = flash
	if f then
		f.BackgroundTransparency = 0.25
		TweenService:Create(f, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 }):Play()
	end
	local w = word
	if w and final then
		-- (the last down: WASTED stays, the stomp only jolts it)
		local sc = w:FindFirstChildOfClass("UIScale")
		if sc then
			sc.Scale = 1.25
			TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
		w = nil
	end
	if w then
		local said = if ArenaSigns.on then ArenaSigns.dots(n, need) else "STOMPED " .. n .. "/" .. need .. "!"
		w.Text = said
		w.TextTransparency = 0
		local sc = w:FindFirstChildOfClass("UIScale")
		if sc then
			sc.Scale = 1.8
			TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
		task.delay(1.2, function()
			if word == w and w.Text == said then
				TweenService:Create(w, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
			end
		end)
	end
	local b = btn
	if b and b.Visible then
		local home = b.Position
		task.spawn(function()
			for i = 1, 6 do
				b.Position = home + UDim2.fromOffset(if i % 2 == 0 then -10 else 10, if i % 3 == 0 then 6 else -4)
				task.wait(0.03)
			end
			b.Position = home
		end)
	end
	ArenaFx.shake(0.55 + 0.15 * n, 0.35)
	ArenaFx.haptic(1, 220)
	ArenaFx.sound("heavy", nil, 1, 0.55 - 0.05 * n)
	task.delay(0.06, ArenaFx.sound, "body", nil, 0.8, 0.5)
end

-- you were finished: there is no getting up any more, the button goes
function ArenaGetUp.finished()
	if btn then
		(btn :: TextButton).Visible = false
	end
	if (T :: any).REPLAY and own then
		(own :: ScreenGui).Enabled = false -- (the replay has the screen)
	end
	ContextActionService:UnbindAction("ArenaGetUp")
end

-- back up, or a new body
function ArenaGetUp.up()
	if not down then
		return
	end
	down = false
	final = false
	if word then
		(word :: TextLabel).TextTransparency = 1
	end
	ContextActionService:UnbindAction("ArenaGetUp")
	if own then
		(own :: ScreenGui).Enabled = false
	end
	-- (3 Dec, owner: "my HUD vanished on the phone after a KO") it used to come back as it was when you went down,
	-- and a stomp shot (ArenaStompCam) hides it, so a KO during one left it off for good. Now it always comes back,
	-- unless a stomp shot is still running (that one turns it back on at its end).
	if hud then
		(hud :: ScreenGui):SetAttribute("Down", nil);
		(hud :: ScreenGui).Enabled = player:GetAttribute("StompCam") ~= true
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
	-- the stomp moments: a red flash over the whole screen and the big word over the button
	local fl = Instance.new("Frame")
	fl.Size = UDim2.fromScale(1, 1)
	fl.BackgroundColor3 = Color3.fromRGB(200, 0, 20)
	fl.BackgroundTransparency = 1
	fl.BorderSizePixel = 0
	fl.Active = false
	fl.Parent = g
	flash = fl
	local sw = Instance.new("TextLabel")
	sw.AnchorPoint = Vector2.new(0.5, 1)
	sw.Position = WORD_AT
	sw.Size = WORD_SIZE
	sw.BackgroundTransparency = 1
	sw.Font = Enum.Font.LuckiestGuy
	sw.TextScaled = true
	sw.TextColor3 = Color3.fromRGB(255, 60, 60)
	sw.TextTransparency = 1
	sw.Text = ""
	sw.Parent = g
	local sws = Instance.new("UIStroke")
	sws.Color = Color3.new(0, 0, 0)
	sws.Thickness = 4
	sws.Parent = sw
	local swc = Instance.new("UIScale")
	swc.Parent = sw
	word = sw
	local touch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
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
	l.Text = if ArenaSigns.on then "\u{2B06}" else "GET UP!"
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
	if ArenaSigns.on then
		-- (7 Dec, owner: no text) the arrow says UP; a hand taps the button fast on a phone, the key is pressed fast on
		-- a computer or a pad, so the eye sees "again and again"
		if touch then
			k.Visible = false
			l.Size = UDim2.new(1, -16, 0.84, 0)
			ArenaSigns.tapper(b)
		else
			l.Size = UDim2.new(1, -16, 0.5, 0)
			k.Text = if padOnly then "\u{24B6}" else "SPACE"
			k.AnchorPoint = Vector2.new(0.5, 0.5)
			k.Size = UDim2.new(0.5, 0, 0.3, 0)
			k.Position = UDim2.fromScale(0.5, 0.76)
			k.BackgroundTransparency = 0
			k.BackgroundColor3 = T.BONE
			local kc = Instance.new("UICorner")
			kc.CornerRadius = UDim.new(0.25, 0)
			kc.Parent = k
			TweenService:Create(k, TweenInfo.new(0.13, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut, -1, true), { Position = UDim2.fromScale(0.5, 0.83), BackgroundColor3 = Color3.fromRGB(190, 184, 170) }):Play()
		end
	end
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
