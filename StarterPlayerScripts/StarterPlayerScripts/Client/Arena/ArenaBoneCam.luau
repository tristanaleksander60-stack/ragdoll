--!strict
-- BONE CAM on this screen (ARENA_SPEC 8, V2 spec 4; the server scores in Systems/Arena/ArenaBoneCam).
--   Start/stop: J, the pad's DPad Up, or the phone's round camera button left of FISTS. The fists go down.
--   While recording: a dark frame round the screen; top centre "● REC 0:00"; top right an eye with the live views
--   and "+15 HEAVY HIT" popups; a big round red POST button on the right (posts now); at the bottom 1x / 2x / 3x
--   zoom chips (FOV 70 / 45 / 30, the mouse wheel steps them too) and HIDE UI (K) that hides everything but the REC.
--   The camera stays the player's own (free to move and turn). Every 0.5 s the look direction goes to the server.
--   POSTED card at the end: "POSTED · 1,240 VIEWS · +$13".
-- Never during the lesson.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaHud = require(script.Parent:WaitForChild("ArenaHud"))
local ArenaFx = require(script.Parent:WaitForChild("ArenaFx"))

local ArenaBoneCam = {}
ArenaBoneCam.ask = function(_kind: string, _arg: any?) end

local player = Players.LocalPlayer
local TOUCH = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local hudGui: ScreenGui
local camGui: ScreenGui
local chrome: Frame -- everything HIDE UI hides
local recPill: TextLabel
local viewsLabel: TextLabel
local popups: Frame
local zoomChips: { [string]: TextButton } = {}
local camBtn: TextButton? = nil

local recording = false
local asked = false
local startedAt = 0
local zoom = "1"
local hidden = false
local lastLook = 0
local normalFov = 70

local function corner(p: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(r, 0)
	c.Parent = p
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

local function setZoom(w: string)
	if not (T.CAM_FOV :: any)[w] then
		return
	end
	zoom = w
	local cam = workspace.CurrentCamera
	if cam and recording then
		TweenService:Create(cam, TweenInfo.new(0.15), { FieldOfView = (T.CAM_FOV :: any)[w] }):Play()
	end
	for k, b in zoomChips do
		b.BackgroundColor3 = if k == w then Color3.new(1, 1, 1) else T.INK
		local l = b:FindFirstChild("Label") :: TextLabel? -- lihfolk-ignore: findfirstchild-chain (checked on the next line)
		if l then
			l.TextColor3 = if k == w then T.INK else Color3.new(1, 1, 1)
		end
	end
	ArenaBoneCam.ask("CamZoom", w)
end

local function setHidden(on: boolean)
	hidden = on
	chrome.Visible = recording and not on
	hudGui.Enabled = not (recording and on)
end

local function toggle()
	if ArenaHud.isLesson() or asked then
		return
	end
	if recording then
		ArenaBoneCam.ask("CamStop", nil)
	else
		asked = true
		task.delay(1.5, function()
			asked = false
		end)
		ArenaBoneCam.ask("CamStart", nil)
	end
end

local function chip(parent: Instance, label: string, x: number, w: number): TextButton
	local b = Instance.new("TextButton")
	b.AnchorPoint = Vector2.new(0.5, 1)
	b.Position = UDim2.new(0.5, x, 1, -18)
	b.Size = UDim2.fromOffset(w, 40)
	b.BackgroundColor3 = T.INK
	b.BackgroundTransparency = 0.1
	b.Text = ""
	b.AutoButtonColor = true
	b.Parent = parent
	corner(b, 0.4)
	local l = text(b, label, UDim2.fromScale(0.8, 0.7), UDim2.fromScale(0.1, 0.15), Color3.new(1, 1, 1))
	l.Name = "Label"
	return b
end

local function build()
	camGui = Instance.new("ScreenGui")
	camGui.Name = "BoneCam"
	camGui.ResetOnSpawn = false
	camGui.IgnoreGuiInset = true
	camGui.DisplayOrder = 5
	camGui.Parent = player:WaitForChild("PlayerGui")
	chrome = Instance.new("Frame")
	chrome.Name = "Chrome"
	chrome.Size = UDim2.fromScale(1, 1)
	chrome.BackgroundTransparency = 1
	chrome.Visible = false
	chrome.Parent = camGui
	-- the camera frame: a dark rounded border
	local border = Instance.new("Frame")
	border.AnchorPoint = Vector2.new(0.5, 0.5)
	border.Position = UDim2.fromScale(0.5, 0.5)
	border.Size = UDim2.new(1, -24, 1, -24)
	border.BackgroundTransparency = 1
	border.Parent = chrome
	corner(border, 0.03)
	local bs = Instance.new("UIStroke")
	bs.Color = Color3.fromRGB(20, 20, 24)
	bs.Thickness = 6
	bs.Transparency = 0.25
	bs.Parent = border
	-- REC (stays when the UI is hidden: it sits outside the chrome)
	recPill = text(camGui, "\u{25CF} REC 0:00", UDim2.fromOffset(170, 40), UDim2.new(0.5, -85, 0, 46), Color3.new(1, 1, 1))
	recPill.BackgroundColor3 = Color3.fromRGB(200, 30, 40)
	recPill.BackgroundTransparency = 0.05
	recPill.Visible = false
	corner(recPill, 0.5)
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
	-- the eye and the views
	viewsLabel = text(chrome, "\u{1F441} 0", UDim2.fromOffset(200, 42), UDim2.new(1, -220, 0, 46), Color3.new(1, 1, 1))
	viewsLabel.TextXAlignment = Enum.TextXAlignment.Right
	popups = Instance.new("Frame")
	popups.AnchorPoint = Vector2.new(1, 0)
	popups.Position = UDim2.new(1, -20, 0, 94)
	popups.Size = UDim2.fromOffset(260, 200)
	popups.BackgroundTransparency = 1
	popups.Parent = chrome
	local pl = Instance.new("UIListLayout")
	pl.HorizontalAlignment = Enum.HorizontalAlignment.Right
	pl.Padding = UDim.new(0, 4)
	pl.Parent = popups
	-- POST
	local post = Instance.new("TextButton")
	post.AnchorPoint = Vector2.new(1, 0.5)
	post.Position = UDim2.new(1, -28, 0.45, 0)
	post.Size = UDim2.fromOffset(96, 96)
	post.BackgroundColor3 = Color3.fromRGB(225, 35, 45)
	post.Text = ""
	post.Parent = chrome
	corner(post, 1)
	local ps = Instance.new("UIStroke")
	ps.Color = Color3.new(1, 1, 1)
	ps.Thickness = 4
	ps.Parent = post
	text(post, "POST", UDim2.fromScale(0.8, 0.4), UDim2.fromScale(0.1, 0.3), Color3.new(1, 1, 1))
	post.Activated:Connect(function()
		if recording then
			ArenaBoneCam.ask("CamStop", nil)
		end
	end)
	-- zoom and HIDE UI
	for i, w in { "1", "2", "3" } do
		local b = chip(chrome, w .. "x", -150 + (i - 1) * 64, 56)
		zoomChips[w] = b
		b.Activated:Connect(function()
			setZoom(w)
		end)
	end
	local hide = chip(chrome, if TOUCH then "HIDE UI" else "HIDE UI [K]", 100, 130)
	hide.Activated:Connect(function()
		setHidden(true)
	end)
	-- the BONE CAM button in the bottom bar, left of FISTS, on every device (reference: SQUARE UP's phone button with
	-- its [J] key cap); it lives in the HUD, so K hides it with the rest
	do
		local size = if TOUCH then 72 else 64
		local b = Instance.new("TextButton")
		b.Name = "BoneCamButton"
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = UDim2.new(0.5, if TOUCH then -120 else -104, 0.9, 0)
		b.Size = UDim2.fromOffset(size, size)
		b.BackgroundColor3 = T.INK
		b.BackgroundTransparency = 0.1
		b.AutoButtonColor = true
		b.Text = ""
		b.Parent = hudGui
		corner(b, 1)
		local s = Instance.new("UIStroke")
		s.Color = T.BONE
		s.Thickness = 3
		s.Parent = b
		local ring = (T.ART :: any).button
		if type(ring) == "number" and ring > 0 then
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
			local cs = Instance.new("UIStroke")
			cs.Color = T.INK
			cs.Thickness = 2
			cs.Parent = cap
		end
		-- the owner's phone camera (fightui 29), the emoji only if it is missing
		local camArt = (T.ART :: any).camera
		if type(camArt) == "number" and camArt > 0 then
			local img = Instance.new("ImageLabel")
			img.Size = UDim2.fromScale(0.72, 0.72)
			img.Position = UDim2.fromScale(0.14, 0.14)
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
	local l = text(popups, "+" .. add .. " " .. label, UDim2.fromOffset(260, 30), UDim2.new(), T.GOLD)
	l.TextXAlignment = Enum.TextXAlignment.Right
	task.delay(1.6, function()
		TweenService:Create(l, TweenInfo.new(0.3), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.wait(0.35)
		l:Destroy()
	end)
end

local function postedCard(views: number, cash: number, lines: { any }?)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.45)
	local n = if lines then math.min(#lines, 5) else 0
	f.Size = UDim2.fromOffset(460, 110 + n * 22)
	-- the event breakdown (phase 6): the five biggest sources of the views
	for i = 1, n do
		local ln = (lines :: { any })[i]
		local row = text(f, tostring(ln.label) .. "  +" .. tostring(ln.n), UDim2.fromOffset(436, 20), UDim2.fromOffset(12, 104 + (i - 1) * 22), T.GOLD)
		row.TextXAlignment = Enum.TextXAlignment.Left
	end
	f.BackgroundColor3 = T.INK
	f.BackgroundTransparency = 0.05
	f.Parent = camGui
	corner(f, 0.2)
	local tile = Instance.new("TextLabel")
	tile.Position = UDim2.fromOffset(12, 12)
	tile.Size = UDim2.fromOffset(86, 86)
	tile.BackgroundColor3 = Color3.fromRGB(225, 35, 45)
	tile.Font = Enum.Font.FredokaOne
	tile.TextScaled = true
	tile.TextColor3 = Color3.new(1, 1, 1)
	tile.Text = "\u{2B06}"
	tile.Parent = f
	corner(tile, 0.25)
	text(f, "POSTED \u{00B7} " .. views .. " VIEWS", UDim2.fromOffset(340, 50), UDim2.fromOffset(110, 10), Color3.new(1, 1, 1))
	text(f, if cash > 0 then "+$" .. cash else "NO VIEWS: FILM A FIGHT", UDim2.fromOffset(340, 38), UDim2.fromOffset(110, 62), Color3.fromRGB(110, 255, 120))
	local sc = Instance.new("UIScale")
	sc.Scale = 0.6
	sc.Parent = f
	TweenService:Create(sc, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(2.8 + n * 0.4, function()
		f:Destroy()
	end)
end

local function begin()
	recording = true
	ArenaHud.camRecording = true
	asked = false
	startedAt = os.clock()
	local cam = workspace.CurrentCamera
	if cam then
		normalFov = cam.FieldOfView
	end
	viewsLabel.Text = "\u{1F441} 0"
	recPill.Visible = true
	setHidden(false)
	setZoom("1")
	-- the fists go down
	local c = player.Character
	if c and c:GetAttribute("Squared") == true then
		ArenaBoneCam.ask("Fists", nil)
	end
	ArenaFx.sound("click", nil, 0.5)
end

local function finish()
	recording = false
	ArenaHud.camRecording = false
	recPill.Visible = false
	setHidden(false)
	chrome.Visible = false
	local cam = workspace.CurrentCamera
	if cam then
		TweenService:Create(cam, TweenInfo.new(0.2), { FieldOfView = normalFov }):Play()
	end
end

-- server → BONE CAM
function ArenaBoneCam.handle(kind: string, a: { [string]: any })
	if kind == "CamOn" then
		begin()
	elseif kind == "CamDenied" then
		asked = false
	elseif kind == "CamScore" then
		viewsLabel.Text = "\u{1F441} " .. tostring(a.views or 0)
		popup(tonumber(a.add) or 0, tostring(a.label or ""))
	elseif kind == "CamPosted" then
		finish()
		postedCard(tonumber(a.views) or 0, tonumber(a.cash) or 0, if type(a.lines) == "table" then a.lines else nil)
		if (tonumber(a.cash) or 0) > 0 then
			ArenaFx.sound("cash", nil, 0.5)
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
		if not recording then
			return Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Begin then
			setHidden(not hidden)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.K)
	-- the mouse wheel steps the zoom while recording (and is the camera's own zoom otherwise)
	ContextActionService:BindActionAtPriority("ArenaBoneCamWheel", function(_n, state, input)
		if not recording or state ~= Enum.UserInputState.Change then
			return Enum.ContextActionResult.Pass
		end
		local step = if input.Position.Z > 0 then 1 else -1
		setZoom(tostring(math.clamp((tonumber(zoom) or 1) + step, 1, 3)))
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.UserInputType.MouseWheel)
	RunService.RenderStepped:Connect(function()
		if camBtn then
			camBtn.Visible = not ArenaHud.isLesson()
		end
		if not recording then
			return
		end
		local t = os.clock() - startedAt
		recPill.Text = string.format("\u{25CF} REC %d:%02d", math.floor(t / 60), math.floor(t % 60))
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
