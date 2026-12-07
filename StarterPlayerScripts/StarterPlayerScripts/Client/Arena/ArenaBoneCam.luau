--!strict
-- BONE CAM on this screen (ARENA_SPEC 8, V2 spec 4, owner 2 Dec; the server scores and owns the phone:
-- Systems/Arena/ArenaBoneCam). Three states, the server's word for each:
--   PHONE STORED: only the round phone button left of FISTS (J, the pad's DPad Up) shows.
--   PHONE EQUIPPED ("PhoneOn"): your avatar holds a smartphone up for everyone to see; your camera locks to first
--     person (the old camera comes back when the phone goes away); the screen becomes the phone's viewfinder: corner
--     brackets, a slim top bar (BONE CAM, the time, the battery), the 1x / 2x / 3x zoom on the right, HIDE UI, and a big
--     red REC button at the bottom (or click / R2 anywhere). No REC indicator yet: nothing is being recorded.
--   RECORDING ("CamOn"): a blinking "REC 0:12 / 1:00" pill top left, the live views with "+15 HEAVY HIT" popups top
--     right, the REC button turns into a big POST button (or click / R2 again), the frame glows red. REC shows on the
--     phone's own screen and over your nameplate for everyone (server). POST (or 60 s) posts: the POSTED card with
--     the views, the five best sources and the cash; the phone stays out.
--   J again puts the phone away (and posts a running recording). A KO, fists up, THE PIT or a new body put it away
--   too (server), and this screen follows ("PhoneOff"), the camera back to how it was.
-- The camera stays the player's own to move and turn; every 0.5 s the look direction goes to the server. Never in
-- the lesson.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaHud = require(script.Parent:WaitForChild("ArenaHud"))
local ArenaFx = require(script.Parent:WaitForChild("ArenaFx"))
local CooldownWipe = require(script.Parent:WaitForChild("CooldownWipe"))
local camWipe: ((number) -> ())? = nil

local ArenaBoneCam = {}
ArenaBoneCam.ask = function(_kind: string, _arg: any?) end

local player = Players.LocalPlayer
local TOUCH = UserInputService.TouchEnabled and (not UserInputService.MouseEnabled or RunService:IsStudio()) -- (Studio's emulator: see ArenaHud)
local RED = Color3.fromRGB(226, 32, 44)
local SIGNS = (T :: any).NO_TEXT ~= false -- (7 Dec, owner: pictures, not words)

local hudGui: ScreenGui
local camGui: ScreenGui
local chrome: Frame -- the viewfinder (everything HIDE UI hides)
local frameGlow: UIStroke
local recPill: Frame
local recDot: Frame
local recTime: TextLabel
local viewsLabel: TextLabel
local popups: Frame
local shoot: TextButton -- REC, then POST
local shootLabel: TextLabel
local shootSub: TextLabel
local clockLabel: TextLabel
local zoomChips: { [string]: TextButton } = {}
local camBtn: TextButton? = nil

local phoneOn = false
local recording = false
local asked = false
local startedAt = 0
local zoom = "1"
local hidden = false
local lastLook = 0
local normalFov = 70
local saved: { mode: Enum.CameraMode, min: number, max: number }? = nil
local cooldownUntil = 0

local function corner(p: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(r, 0)
	c.Parent = p
end

local function outline(p: Instance, color: Color3, th: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = th
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p
	return s
end

local function text(parent: Instance, t: string, size: UDim2, pos: UDim2, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.Size = size
	l.Position = pos
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.Text = t
	l.TextColor3 = color
	l.TextStrokeTransparency = 0.2
	l.Parent = parent
	return l
end

-- a button that dips when pressed (feedback on every device)
local function pressable(b: GuiButton)
	local sc = Instance.new("UIScale")
	sc.Parent = b
	b.MouseButton1Down:Connect(function()
		TweenService:Create(sc, TweenInfo.new(0.06), { Scale = 0.92 }):Play()
	end)
	local function up()
		TweenService:Create(sc, TweenInfo.new(0.12, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	b.MouseButton1Up:Connect(up)
	b.MouseLeave:Connect(up)
end

------------------------------------------------------------------------------------------------
-- the camera: locked first person while the phone is out, the old camera back after

local function lockCamera(on: boolean)
	local cam = workspace.CurrentCamera
	if on then
		if not saved then
			saved = { mode = player.CameraMode, min = player.CameraMinZoomDistance, max = player.CameraMaxZoomDistance }
			if cam then
				normalFov = cam.FieldOfView
			end
		end
		player.CameraMode = Enum.CameraMode.LockFirstPerson
	elseif saved then
		local s = saved
		saved = nil
		player.CameraMode = s.mode
		player.CameraMaxZoomDistance = s.max
		if s.mode ~= Enum.CameraMode.LockFirstPerson and s.max > 1 then
			-- (push the camera back out to where it was, then free the zoom)
			player.CameraMinZoomDistance = math.min(10, s.max)
			task.delay(0.15, function()
				player.CameraMinZoomDistance = s.min
			end)
		else
			player.CameraMinZoomDistance = s.min
		end
		if cam then
			TweenService:Create(cam, TweenInfo.new(0.2), { FieldOfView = normalFov }):Play()
		end
	end
end

local function setZoom(w: string)
	if not (T.CAM_FOV :: any)[w] then
		return
	end
	zoom = w
	local cam = workspace.CurrentCamera
	if cam and phoneOn then
		-- (7 Dec, owner: "less zoom on phones while recording, so you see clearly") a phone films wider (CAM_FOV_TOUCH)
		local fovs = if TOUCH and (T :: any).CAM_FOV_TOUCH then (T :: any).CAM_FOV_TOUCH else T.CAM_FOV
		TweenService:Create(cam, TweenInfo.new(0.15), { FieldOfView = fovs[w] or (T.CAM_FOV :: any)[w] }):Play()
	end
	for k, b in zoomChips do
		local on = k == w
		TweenService:Create(b, TweenInfo.new(0.12), { BackgroundColor3 = if on then Color3.new(1, 1, 1) else T.INK, Size = if on then UDim2.fromOffset(48, 48) else UDim2.fromOffset(42, 42) }):Play()
		local l = b:FindFirstChild("Label") :: TextLabel? -- lihfolk-ignore: findfirstchild-chain (checked on the next line)
		if l then
			l.TextColor3 = if on then T.INK else Color3.new(1, 1, 1)
		end
	end
	if recording then
		ArenaBoneCam.ask("CamZoom", w)
	end
end

local showChip: GuiObject? = nil -- (2 Dec, owner) the one way back from HIDE UI, shown only while hidden
local function setHidden(on: boolean)
	hidden = on
	chrome.Visible = phoneOn and not on
	hudGui.Enabled = not (phoneOn and on)
	if showChip then
		showChip.Visible = phoneOn and on
	end
	-- (the REC pill stays while hidden so you always know you are recording)
	recPill.Visible = recording
end

local function refreshShoot()
	if recording then
		shoot.BackgroundColor3 = Color3.new(1, 1, 1)
		shootLabel.Text = if SIGNS then "\u{2B06}" else "POST"
		shootLabel.TextColor3 = RED
		shootSub.Text = if SIGNS then "" elseif TOUCH then "TAP TO POST" else "CLICK TO POST"
		frameGlow.Color = RED
		frameGlow.Transparency = 0.5
	else
		shoot.BackgroundColor3 = RED
		shootLabel.Text = if SIGNS then "\u{25CF}" else "REC"
		shootLabel.TextColor3 = Color3.new(1, 1, 1)
		-- (2 Dec, owner: no "READY IN" text: the wait drains on the phone button itself)
		shootSub.Text = if SIGNS then "" elseif TOUCH then "TAP TO RECORD" else "CLICK TO RECORD"
		frameGlow.Color = Color3.new(1, 1, 1)
		frameGlow.Transparency = 0.75
	end
end

-- REC / POST
local function shootPressed()
	if not phoneOn or asked then
		return
	end
	asked = true
	task.delay(0.8, function()
		asked = false
	end)
	ArenaFx.sound("click", nil, 0.6)
	ArenaBoneCam.ask(if recording then "CamStop" else "CamStart", nil)
end

-- J / the round button: phone out or away
local function toggle()
	if ArenaHud.isLesson() then
		return
	end
	-- (2 Dec, owner) no recording with the fists up (only putting a phone away still works)
	local me = player.Character
	if not phoneOn and (ArenaHud.isSquared() or (me ~= nil and me:GetAttribute("Squared") == true)) then
		return
	end
	-- (2 Dec, owner) locked while the clock wipe runs
	if not phoneOn and os.clock() < cooldownUntil then
		return
	end
	ArenaFx.sound("click", nil, 0.5)
	ArenaBoneCam.ask("Phone", not phoneOn)
end

local function chip(parent: Instance, label: string, size: UDim2, pos: UDim2, anchor: Vector2): TextButton
	local b = Instance.new("TextButton")
	b.AnchorPoint = anchor
	b.Position = pos
	b.Size = size
	b.BackgroundColor3 = T.INK
	b.BackgroundTransparency = 0.15
	b.Text = ""
	b.AutoButtonColor = false
	b.Parent = parent
	corner(b, 0.5)
	outline(b, Color3.new(1, 1, 1), 2)
	local l = text(b, label, UDim2.fromScale(0.8, 0.6), UDim2.fromScale(0.1, 0.2), Color3.new(1, 1, 1))
	l.Name = "Label"
	pressable(b)
	return b
end

-- one L-shaped corner bracket of the viewfinder
local function bracket(parent: Instance, ax: number, ay: number)
	local len, th = 30, 3
	for _, horiz in { true, false } do
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(ax, ay)
		f.Position = UDim2.new(ax, if ax == 0 then 22 else -22, ay, if ay == 0 then 22 else -22)
		f.Size = if horiz then UDim2.fromOffset(len, th) else UDim2.fromOffset(th, len)
		f.BackgroundColor3 = Color3.new(1, 1, 1)
		f.BorderSizePixel = 0
		f.Parent = parent
		corner(f, 1)
	end
end

local function build()
	camGui = Instance.new("ScreenGui")
	camGui.Name = "BoneCam"
	camGui.ResetOnSpawn = false
	camGui.IgnoreGuiInset = true
	camGui.DisplayOrder = 5
	-- (2 Dec: inside the device's safe area; no notch or home indicator over the controls)
	pcall(function()
		(camGui :: any).ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	end)
	camGui.Parent = player:WaitForChild("PlayerGui")
	chrome = Instance.new("Frame")
	chrome.Name = "Viewfinder"
	chrome.Size = UDim2.fromScale(1, 1)
	chrome.BackgroundTransparency = 1
	chrome.Visible = false
	chrome.Parent = camGui
	-- (2 Dec: no UIScale on the whole viewfinder: it scaled from the top-left corner and pushed everything anchored
	-- to the right off the screen; the touch sizes are set per control instead)
	-- the screen edge: a thin rounded frame that glows red while recording
	-- (2 Dec, owner: "an outline like a phone") a black phone body round the whole view: a thick rounded bezel, a
	-- camera notch at the top, the volume and power buttons on its sides
	local bezel = Instance.new("Frame")
	bezel.Name = "PhoneBezel"
	bezel.AnchorPoint = Vector2.new(0.5, 0.5)
	bezel.Position = UDim2.fromScale(0.5, 0.5)
	bezel.Size = UDim2.new(1, -10, 1, -10)
	bezel.BackgroundTransparency = 1
	bezel.Parent = chrome
	corner(bezel, 0.07)
	local bs = outline(bezel, Color3.fromRGB(14, 14, 18), 12)
	bs.Transparency = 0
	local rim = Instance.new("Frame") -- (a thin metal rim outside the black)
	rim.AnchorPoint = Vector2.new(0.5, 0.5)
	rim.Position = UDim2.fromScale(0.5, 0.5)
	rim.Size = UDim2.new(1, 14, 1, 14)
	rim.BackgroundTransparency = 1
	rim.Parent = bezel
	corner(rim, 0.075)
	outline(rim, Color3.fromRGB(120, 124, 134), 2)
	local notch = Instance.new("Frame")
	notch.AnchorPoint = Vector2.new(0.5, 0)
	notch.Position = UDim2.new(0.5, 0, 0, -2)
	notch.Size = UDim2.fromOffset(110, 20)
	notch.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
	notch.Parent = bezel
	corner(notch, 0.5)
	local lens = Instance.new("Frame")
	lens.AnchorPoint = Vector2.new(0.5, 0.5)
	lens.Position = UDim2.fromScale(0.72, 0.5)
	lens.Size = UDim2.fromOffset(9, 9)
	lens.BackgroundColor3 = Color3.fromRGB(40, 50, 80)
	lens.Parent = notch
	corner(lens, 1)
	for _, side in { { 0, 0.3, 46 }, { 0, 0.45, 46 }, { 1, 0.36, 70 } } do
		local btn = Instance.new("Frame")
		btn.AnchorPoint = Vector2.new(0.5, 0.5)
		btn.Position = UDim2.new(side[1], if side[1] == 0 then -7 else 7, side[2], 0)
		btn.Size = UDim2.fromOffset(5, side[3])
		btn.BackgroundColor3 = Color3.fromRGB(90, 94, 104)
		btn.Parent = bezel
		corner(btn, 0.5)
	end
	local edge = Instance.new("Frame")
	edge.AnchorPoint = Vector2.new(0.5, 0.5)
	edge.Position = UDim2.fromScale(0.5, 0.5)
	edge.Size = UDim2.new(1, -34, 1, -34)
	edge.BackgroundTransparency = 1
	edge.Parent = chrome
	corner(edge, 0.04)
	frameGlow = outline(edge, Color3.new(1, 1, 1), 2)
	frameGlow.Transparency = 0.75
	for _, a in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
		bracket(chrome, a[1], a[2])
	end
	-- the focus mark in the middle
	local focus = Instance.new("Frame")
	focus.AnchorPoint = Vector2.new(0.5, 0.5)
	focus.Position = UDim2.fromScale(0.5, 0.5)
	focus.Size = UDim2.fromOffset(64, 64)
	focus.BackgroundTransparency = 1
	focus.Parent = chrome
	corner(focus, 1)
	local fs = outline(focus, Color3.new(1, 1, 1), 2)
	fs.Transparency = 0.4
	-- the top bar: BONE CAM, the clock, the battery
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 12)
	bar.Size = UDim2.fromOffset(260, 30)
	bar.BackgroundColor3 = T.INK
	bar.BackgroundTransparency = 0.25
	bar.Parent = chrome
	corner(bar, 0.5)
	local title = text(bar, if SIGNS then "\u{1F9B4}" else "\u{1F9B4} BONE CAM", UDim2.new(0.5, 0, 0.7, 0), UDim2.fromScale(0.05, 0.15), Color3.new(1, 1, 1))
	title.TextXAlignment = Enum.TextXAlignment.Left
	clockLabel = text(bar, "", UDim2.new(0.25, 0, 0.6, 0), UDim2.fromScale(0.52, 0.2), Color3.fromRGB(200, 205, 215))
	local bat = Instance.new("Frame")
	bat.Position = UDim2.new(1, -46, 0.3, 0)
	bat.Size = UDim2.fromOffset(30, 14)
	bat.BackgroundTransparency = 1
	bat.Parent = bar
	outline(bat, Color3.new(1, 1, 1), 2)
	corner(bat, 0.25)
	local cell = Instance.new("Frame")
	cell.Position = UDim2.fromOffset(3, 3)
	cell.Size = UDim2.new(0.72, -4, 1, -6)
	cell.BackgroundColor3 = Color3.fromRGB(110, 255, 120)
	cell.BorderSizePixel = 0
	cell.Parent = bat
	-- REC pill, top left (outside the viewfinder, so it stays when the UI is hidden); compact (2 Dec): the
	-- RECORDING time of this clip / the 1:00 cap, apart from the phone's clock in the top bar
	recPill = Instance.new("Frame")
	recPill.Position = UDim2.fromOffset(16, 12)
	recPill.Size = UDim2.fromOffset(156, 30)
	recPill.BackgroundColor3 = T.INK
	recPill.BackgroundTransparency = 0.15
	recPill.Visible = false
	recPill.Parent = camGui
	corner(recPill, 0.5)
	outline(recPill, RED, 2)
	recDot = Instance.new("Frame")
	recDot.AnchorPoint = Vector2.new(0, 0.5)
	recDot.Position = UDim2.new(0, 10, 0.5, 0)
	recDot.Size = UDim2.fromOffset(12, 12)
	recDot.BackgroundColor3 = RED
	recDot.Parent = recPill
	corner(recDot, 1)
	local recWord = text(recPill, if SIGNS then "" else "REC", UDim2.fromOffset(36, 20), UDim2.fromOffset(28, 5), Color3.new(1, 1, 1))
	recWord.TextXAlignment = Enum.TextXAlignment.Left
	recTime = text(recPill, "0:00 / 1:00", UDim2.fromOffset(84, 18), UDim2.fromOffset(66, 6), Color3.fromRGB(220, 224, 230))
	recTime.TextXAlignment = Enum.TextXAlignment.Left
	-- tapping REC brings a hidden UI back (phones have no K)
	local unhide = Instance.new("TextButton")
	unhide.Size = UDim2.fromScale(1, 1)
	unhide.BackgroundTransparency = 1
	unhide.Text = ""
	unhide.Parent = recPill
	unhide.Activated:Connect(function()
		if hidden then
			setHidden(false)
		end
	end)
	-- the live views, top right, and the score popups under them
	local views = Instance.new("Frame")
	views.AnchorPoint = Vector2.new(1, 0)
	views.Position = UDim2.new(1, -16, 0, 12)
	views.Size = UDim2.fromOffset(150, 30)
	views.BackgroundColor3 = T.INK
	views.BackgroundTransparency = 0.15
	views.Parent = chrome
	corner(views, 0.5)
	outline(views, Color3.new(1, 1, 1), 2)
	viewsLabel = text(views, if SIGNS then "\u{1F441} 0" else "\u{1F441} 0 LIVE", UDim2.new(1, -20, 0.7, 0), UDim2.fromScale(0.05, 0.15), Color3.new(1, 1, 1))
	viewsLabel.TextXAlignment = Enum.TextXAlignment.Right
	popups = Instance.new("Frame")
	popups.AnchorPoint = Vector2.new(1, 0)
	popups.Position = UDim2.new(1, -16, 0, 50)
	popups.Size = UDim2.fromOffset(240, 180)
	popups.BackgroundTransparency = 1
	popups.Parent = chrome
	local pl = Instance.new("UIListLayout")
	pl.HorizontalAlignment = Enum.HorizontalAlignment.Right
	pl.Padding = UDim.new(0, 4)
	pl.Parent = popups
	-- REC / POST: the big round button in its own corner, bottom right (2 Dec: it covered the other controls in the
	-- middle; the HUD's own buttons step aside while the phone is up, ArenaHud.phoneMode)
	shoot = Instance.new("TextButton")
	shoot.AnchorPoint = Vector2.new(1, 1)
	shoot.Position = UDim2.new(1, -28, 1, -40)
	shoot.Size = UDim2.fromOffset(if TOUCH then 96 else 84, if TOUCH then 96 else 84)
	shoot.BackgroundColor3 = RED
	shoot.AutoButtonColor = false
	shoot.Text = ""
	shoot.Parent = chrome
	corner(shoot, 1)
	outline(shoot, Color3.new(1, 1, 1), 4)
	pressable(shoot)
	shootLabel = text(shoot, if SIGNS then "\u{25CF}" else "REC", UDim2.fromScale(0.74, 0.38), UDim2.fromScale(0.13, 0.31), Color3.new(1, 1, 1))
	shootSub = text(chrome, "", UDim2.fromOffset(150, 18), UDim2.new(1, -170, 1, -30), Color3.new(1, 1, 1))
	shootSub.TextXAlignment = Enum.TextXAlignment.Right
	shoot.Activated:Connect(shootPressed)
	-- the zoom, a column on the right
	for i, w in { "3", "2", "1" } do
		local b = chip(chrome, w .. "x", UDim2.fromOffset(42, 42), UDim2.new(1, -48, 0.42, (i - 2) * 54), Vector2.new(0.5, 0.5))
		zoomChips[w] = b
		b.Activated:Connect(function()
			setZoom(w)
		end)
	end
	-- HIDE UI top left under the REC pill (2 Dec: away from the HP bars), PUT AWAY at the bottom centre, fully inside
	local hide = chip(chrome, if TOUCH then "HIDE UI" else "HIDE UI [K]", UDim2.fromOffset(if TOUCH then 110 else 128, 32), UDim2.fromOffset(16, 50), Vector2.new(0, 0))
	hide.Activated:Connect(function()
		setHidden(true)
	end)
	-- SHOW UI: a faint chip in the same place, outside the hidden viewfinder
	local show = chip(camGui, if TOUCH then "SHOW UI" else "SHOW UI [K]", UDim2.fromOffset(if TOUCH then 110 else 128, 32), UDim2.fromOffset(16, 50), Vector2.new(0, 0))
	show.BackgroundTransparency = 0.55
	show.Visible = false
	show.Activated:Connect(function()
		setHidden(false)
	end)
	showChip = show
	local away = chip(chrome, if TOUCH then "PUT AWAY" else "PUT AWAY [J]", UDim2.fromOffset(if TOUCH then 130 else 150, 38), UDim2.new(0.5, 0, 1, -16), Vector2.new(0.5, 1))
	away.Activated:Connect(toggle)
	-- the BONE CAM button in the bottom bar, left of FISTS, on every device (reference: SQUARE UP's phone button with
	-- its [J] key cap); it lives in the HUD, so K hides it with the rest
	do
		local size = if TOUCH then 72 else 64
		local b = Instance.new("TextButton")
		b.Name = "BoneCamButton"
		b.AnchorPoint = if TOUCH then Vector2.new(0.5, 1) else Vector2.new(0.5, 0.5)
		-- (2 Dec, phones: left of the phone layout's FISTS with a clear gap, inside the safe bottom)
		b.Position = if TOUCH then UDim2.new(0.44, -70, 0.97, 0) else UDim2.new(0.5, -104, 0.9, 0)
		b.Size = UDim2.fromOffset(if TOUCH then 52 else size, if TOUCH then 52 else size)
		-- (2 Dec, owner: "remove the black behind all the icons, a bit bigger"): no dark disc, rim or outline
		b.BackgroundColor3 = T.INK
		b.BackgroundTransparency = 1
		b.AutoButtonColor = false
		b.Text = ""
		b.Parent = hudGui
		corner(b, 1)
		local ring = (T.ART :: any).button
		if false and type(ring) == "number" and ring > 0 then
			local r = Instance.new("ImageLabel")
			r.AnchorPoint = Vector2.new(0.5, 0.5)
			r.Position = UDim2.fromScale(0.5, 0.5)
			r.Size = UDim2.fromScale(1.12, 1.12)
			r.BackgroundTransparency = 1
			r.Image = "rbxassetid://" .. ring
			r.ImageTransparency = 0.2
			r.Parent = b
		end
		if not TOUCH then
			-- the [J] key cap at the lower right, like the [1] on FISTS
			local cap = text(b, "J", UDim2.fromOffset(22, 22), UDim2.new(1, -16, 1, -16), T.INK)
			cap.Name = "KeyCap"
			cap.BackgroundTransparency = 0
			cap.BackgroundColor3 = T.BONE
			cap.TextStrokeTransparency = 1
			cap.ZIndex = 3
			local cc = Instance.new("UICorner")
			cc.CornerRadius = UDim.new(0, 4)
			cc.Parent = cap
			outline(cap, T.INK, 2)
		end
		-- the owner's phone camera (fightui 29), the emoji only if it is missing
		local camArt = (T.ART :: any).camera
		if type(camArt) == "number" and camArt > 0 then
			local img = Instance.new("ImageLabel")
			img.Size = UDim2.fromScale(1.05, 1.05)
			img.Position = UDim2.fromScale(-0.025, -0.025)
			img.BackgroundTransparency = 1
			img.Image = "rbxassetid://" .. camArt
			img.Parent = b
		else
			text(b, "\u{1F3A5}", UDim2.fromScale(0.7, 0.7), UDim2.fromScale(0.15, 0.15), Color3.new(1, 1, 1))
		end
		b.Activated:Connect(toggle)
		camBtn = b
	end
end

local function popup(add: number, label: string)
	-- (2 Dec, owner: no "+7 HIT", just the viewers it brought)
	local l = text(popups, "+" .. add .. (if SIGNS then " \u{1F441}" else " VIEWERS"), UDim2.fromOffset(280, 30), UDim2.new(), T.GOLD)
	local _ = label
	l.TextXAlignment = Enum.TextXAlignment.Right
	local sc = Instance.new("UIScale")
	sc.Scale = 1.3
	sc.Parent = l
	TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(1.6, function()
		TweenService:Create(l, TweenInfo.new(0.3), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.wait(0.35)
		l:Destroy()
	end)
end

local function postedCard(views: number, cash: number, lines: { any }?)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.42)
	local n = if lines and not SIGNS then math.min(#lines, 5) else 0
	f.Size = UDim2.fromOffset(460, 110 + n * 22)
	f.BackgroundColor3 = T.INK
	f.BackgroundTransparency = 0.05
	f.Parent = camGui
	corner(f, 0.12)
	outline(f, Color3.new(1, 1, 1), 3)
	-- the event breakdown (phase 6): the five biggest sources of the views
	for i = 1, n do
		local ln = (lines :: { any })[i]
		local row = text(f, tostring(ln.label) .. "  +" .. tostring(ln.n), UDim2.fromOffset(436, 20), UDim2.fromOffset(12, 104 + (i - 1) * 22), T.GOLD)
		row.TextXAlignment = Enum.TextXAlignment.Left
	end
	local tile = Instance.new("TextLabel")
	tile.Position = UDim2.fromOffset(12, 12)
	tile.Size = UDim2.fromOffset(86, 86)
	tile.BackgroundColor3 = RED
	tile.Font = Enum.Font.FredokaOne
	tile.TextScaled = true
	tile.TextColor3 = Color3.new(1, 1, 1)
	tile.Text = "\u{2B06}"
	tile.Parent = f
	corner(tile, 0.25)
	text(f, if SIGNS then "\u{1F441} " .. views else "POSTED \u{00B7} " .. views .. " VIEWS", UDim2.fromOffset(340, 50), UDim2.fromOffset(110, 10), Color3.new(1, 1, 1))
	text(f, if cash > 0 then "+$" .. cash elseif SIGNS then "\u{1F4F1} \u{27A1} \u{1F44A}" else "NO VIEWS: FILM A FIGHT", UDim2.fromOffset(340, 38), UDim2.fromOffset(110, 62), Color3.fromRGB(110, 255, 120))
	local sc = Instance.new("UIScale")
	sc.Scale = 0.6
	sc.Parent = f
	TweenService:Create(sc, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(2.8 + n * 0.4, function()
		f:Destroy()
	end)
end

-- (2 Dec, owner: "ask subtly for a like after the player recorded their first fight") once a visit, after the
-- first post that filmed a real fight (views > 0), when the POSTED card is gone: a small pill low on the screen that
-- fades in and out by itself. A plain ask, no reward (Roblox rules), no button, nothing to close.
local likeAsked = false
local function likeAsk()
	if likeAsked or SIGNS then -- (7 Dec, owner: no texts on the screen)
		return
	end
	likeAsked = true
	local l = Instance.new("TextLabel")
	l.Name = "LikeAsk"
	l.AnchorPoint = Vector2.new(0.5, 1)
	l.Position = UDim2.new(0.5, 0, 0.8, 0)
	l.Size = UDim2.fromOffset(360, 34)
	l.BackgroundColor3 = T.INK
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextTransparency = 1
	l.Text = "\u{1F44D} Nice clip! If you like the game, a like helps us a lot"
	l.Parent = camGui
	corner(l, 0.5)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.PaddingLeft = UDim.new(0, 14)
	pad.PaddingRight = UDim.new(0, 14)
	pad.Parent = l
	local cam = workspace.CurrentCamera
	local sc = Instance.new("UIScale")
	sc.Scale = math.clamp((if cam then cam.ViewportSize.X else 1280) * 0.8 / 360, 0.6, 1)
	sc.Parent = l
	TweenService:Create(l, TweenInfo.new(0.5), { BackgroundTransparency = 0.3, TextTransparency = 0 }):Play()
	task.delay(5.5, function()
		TweenService:Create(l, TweenInfo.new(0.6), { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
		task.delay(0.7, function()
			l:Destroy()
		end)
	end)
end

------------------------------------------------------------------------------------------------
-- state changes (the server's word)

-- click / R2 anywhere on the screen = REC / POST while the phone is out (and never a punch)
local function bindShoot(on: boolean)
	if on then
		ContextActionService:BindActionAtPriority("ArenaPhoneShoot", function(_n, state)
			if state == Enum.UserInputState.Begin then
				shootPressed()
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 10, Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonR2)
	else
		ContextActionService:UnbindAction("ArenaPhoneShoot")
	end
end

local function phoneUp(cooldown: number)
	phoneOn = true
	ArenaHud.camRecording = true -- (no punching, blocking or dodging with the phone up)
	ArenaHud.phoneMode(true)
	cooldownUntil = os.clock() + (cooldown or 0)
	lockCamera(true)
	setHidden(false)
	setZoom("1")
	bindShoot(true)
	refreshShoot()
	-- the viewfinder slides in
	chrome.Position = UDim2.fromScale(0, 0.04)
	TweenService:Create(chrome, TweenInfo.new(0.22, Enum.EasingStyle.Quad), { Position = UDim2.fromScale(0, 0) }):Play()
end

-- (3 Dec, owner: "you must not see your hands while recording") your own body, gloves included, is hidden on your
-- screen while the phone is up (the others still see you holding it); each part's own look comes back after
local bodyHidden: { [Instance]: number } = {}
local function showBody()
	for d, v in bodyHidden do
		if d.Parent then
			(d :: any).LocalTransparencyModifier = v
		end
	end
	table.clear(bodyHidden)
end

local function phoneDown()
	phoneOn = false
	showBody()
	recording = false
	ArenaHud.camRecording = false
	ArenaHud.phoneMode(false)
	bindShoot(false)
	recPill.Visible = false
	setHidden(false)
	chrome.Visible = false
	lockCamera(false)
end

local function begin()
	recording = true
	asked = false
	startedAt = os.clock()
	viewsLabel.Text = if SIGNS then "\u{1F441} 0" else "\u{1F441} 0 LIVE"
	recPill.Visible = true
	refreshShoot()
	ArenaBoneCam.ask("CamZoom", zoom) -- (the server scores with the zoom you film at)
	ArenaFx.sound("click", nil, 0.5)
end

local function finish()
	recording = false
	recPill.Visible = false
	cooldownUntil = os.clock() + T.CAM_COOLDOWN
	refreshShoot()
end

-- server -> BONE CAM
function ArenaBoneCam.handle(kind: string, a: { [string]: any })
	if kind == "PhoneOn" then
		phoneUp(tonumber(a.cooldown) or 0)
	elseif kind == "PhoneOff" then
		if phoneOn then
			phoneDown()
		end
	elseif kind == "CamOn" then
		if not phoneOn then
			phoneUp(0)
		end
		begin()
	elseif kind == "CamDenied" then
		asked = false
		if tonumber(a.wait) then
			cooldownUntil = os.clock() + (tonumber(a.wait) :: number)
		end
		refreshShoot()
	elseif kind == "CamScore" then
		viewsLabel.Text = "\u{1F441} " .. tostring(a.views or 0) .. (if SIGNS then "" else " LIVE")
		popup(tonumber(a.add) or 0, tostring(a.label or ""))
	elseif kind == "CamPosted" then
		finish()
		postedCard(tonumber(a.views) or 0, tonumber(a.cash) or 0, if type(a.lines) == "table" then a.lines else nil)
		if (tonumber(a.cash) or 0) > 0 then
			ArenaFx.sound("cash", nil, 0.5)
		end
		if (tonumber(a.views) or 0) > 0 and not likeAsked then
			local n = if type(a.lines) == "table" then math.min(#a.lines, 5) else 0
			task.delay(2.8 + n * 0.4 + 0.6, likeAsk) -- (after the POSTED card)
		end
	end
end

function ArenaBoneCam.start(hud: ScreenGui)
	hudGui = hud
	build()
	ContextActionService:BindActionAtPriority("ArenaBoneCam", function(_n, state)
		if state == Enum.UserInputState.Begin then
			toggle()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.J, Enum.KeyCode.DPadUp)
	ContextActionService:BindActionAtPriority("ArenaBoneCamHide", function(_n, state)
		if not phoneOn then
			return Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Begin then
			setHidden(not hidden)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.K)
	-- the mouse wheel steps the zoom while the phone is out (and is the camera's own zoom otherwise)
	ContextActionService:BindActionAtPriority("ArenaBoneCamWheel", function(_n, state, input)
		if not phoneOn or state ~= Enum.UserInputState.Change then
			return Enum.ContextActionResult.Pass
		end
		local step = if input.Position.Z > 0 then 1 else -1
		setZoom(tostring(math.clamp((tonumber(zoom) or 1) + step, 1, 3)))
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.UserInputType.MouseWheel)
	-- a new body: the phone is gone (the server puts it away too)
	player.CharacterAdded:Connect(function()
		if phoneOn then
			phoneDown()
		end
	end)
	local blink = 0
	RunService.RenderStepped:Connect(function(dt)
		if camBtn then
			-- (2 Dec, owner) never with the fists up
			camBtn.Visible = not ArenaHud.isLesson() and not phoneOn and not ArenaHud.isSquared()
			-- the cooldown on the icon: a clock wipe while BONE CAM recharges (CooldownWipe, no numbers)
			if not camWipe then
				camWipe = CooldownWipe.attach(camBtn, 1)
			end
			local left = math.max(0, cooldownUntil - os.clock());
			(camWipe :: any)(left / math.max(T.CAM_COOLDOWN, 1))
		end
		if not phoneOn then
			return
		end
		-- (2 Dec) your own phone, its lamp, its light and the red REC outline are for the OTHERS: on your screen they
		-- would sit right in front of the first-person camera and wash it white
		local me = player.Character
		if me then
			local ph = me:FindFirstChild("ArenaPhone")
			if ph then
				for _, d in ph:GetDescendants() do
					if d:IsA("BasePart") then
						d.LocalTransparencyModifier = 1
					elseif d:IsA("Light") then
						d.Enabled = false
					elseif d:IsA("SurfaceGui") then
						d.Enabled = false
					end
				end
			end
			local hl = me:FindFirstChild("RecOutline")
			if hl and hl:IsA("Highlight") then
				hl.Enabled = false
			end
			for _, d in me:GetDescendants() do
				if d:IsA("BasePart") or d:IsA("Decal") then
					if bodyHidden[d] == nil then
						bodyHidden[d] = (d :: any).LocalTransparencyModifier
					end
					(d :: any).LocalTransparencyModifier = 1
				end
			end
		end
		-- (the phone's clock: the time of day, not the recording time, which is the REC pill's)
		clockLabel.Text = "\u{1F552} " .. (os.date("%H:%M") :: string)
		if not recording then
			if math.floor(os.clock() * 2) ~= math.floor((os.clock() - dt) * 2) then
				refreshShoot() -- (the cooldown count)
			end
			return
		end
		local t = os.clock() - startedAt
		recTime.Text = string.format("%d:%02d / %d:%02d", math.floor(t / 60), math.floor(t % 60), math.floor(T.CAM_MAX / 60), T.CAM_MAX % 60)
		blink += dt
		recDot.BackgroundTransparency = if math.floor(blink * 2) % 2 == 0 then 0 else 0.7
		local cam = workspace.CurrentCamera
		if cam and os.clock() - lastLook >= 0.5 then
			lastLook = os.clock()
			ArenaBoneCam.ask("CamView", cam.CFrame.LookVector)
		end
		if t > T.CAM_MAX + 1.5 then
			finish() -- (the server posts at CAM_MAX; this only cleans up if its answer is lost)
		end
	end)
end

return ArenaBoneCam
