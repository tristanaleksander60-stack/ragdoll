--!strict
-- FILMED (8 Dec, owner: "if you are filmed you see it, without the HUD, like the picture; right after it PAYBACK as
-- normal"; T.FILMED_VIEW). When you are FINISHED while a player records you with BONE CAM, the server names them in the
-- Finish event and this screen shows their footage instead of the replay: the camera at their head (their phone), on
-- your body, a little hand-held sway; "REC 00:21" top right (their recording time, counting on), a phone and
-- "FILMED BY <NAME>" bottom left; every ScreenGui of the game hidden (Roblox's own player list stays). It ends after
-- FILMED_VIEW.time s or the moment a new body comes; the respawn flight and its PAYBACK follow as always.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))

local ArenaFilmed = {}

local BIND = "ArenaFilmed"
local player = Players.LocalPlayer
local HEAVY = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
local YELLOW = Color3.fromRGB(255, 214, 40)
local INK = Color3.fromRGB(8, 8, 10)
local playing = 0

local function label(parent: Instance, text: string, pos: UDim2, size: UDim2, font: Font, color: Color3, anchor: Vector2): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.AnchorPoint = anchor
	t.Position = pos
	t.Size = size
	t.Text = text
	t.TextScaled = true
	t.FontFace = font
	t.TextColor3 = color
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.Parent = parent
	local st = Instance.new("UIStroke")
	st.Color = INK
	st.Thickness = 3
	st.LineJoinMode = Enum.LineJoinMode.Round
	st.Parent = t
	return t
end

local function overlay(name: string): (ScreenGui, TextLabel, Frame)
	local g = Instance.new("ScreenGui")
	g.Name = "ArenaFilmed"
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.DisplayOrder = 60
	pcall(function()
		(g :: any).ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	end)
	-- REC, top right: a red dot and the time
	local rec = Instance.new("Frame")
	rec.BackgroundTransparency = 1
	rec.AnchorPoint = Vector2.new(1, 0)
	rec.Position = UDim2.new(1, -24, 0, 18)
	rec.Size = UDim2.fromOffset(170, 40)
	rec.Parent = g
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0, 0.5)
	dot.Position = UDim2.fromScale(0, 0.5)
	dot.Size = UDim2.fromOffset(18, 18)
	dot.BackgroundColor3 = Color3.fromRGB(230, 30, 40)
	dot.Parent = rec
	local dc = Instance.new("UICorner")
	dc.CornerRadius = UDim.new(1, 0)
	dc.Parent = dot
	local time = label(rec, "REC 00:00", UDim2.new(0, 26, 0.5, 0), UDim2.new(1, -26, 1, 0), HEAVY, Color3.new(1, 1, 1), Vector2.new(0, 0.5))
	-- FILMED BY, bottom left: a phone with its red lens, the words, the name in yellow
	local by = Instance.new("Frame")
	by.BackgroundTransparency = 1
	by.AnchorPoint = Vector2.new(0, 1)
	by.Position = UDim2.new(0, 34, 1, -30)
	by.Size = UDim2.fromOffset(470, 96)
	by.Parent = g
	local phone = Instance.new("Frame")
	phone.Size = UDim2.fromOffset(52, 84)
	phone.Position = UDim2.fromOffset(0, 6)
	phone.Rotation = -8
	phone.BackgroundColor3 = Color3.fromRGB(235, 238, 245)
	phone.Parent = by
	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0, 10)
	pc.Parent = phone
	local ps = Instance.new("UIStroke")
	ps.Color = INK
	ps.Thickness = 3
	ps.Parent = phone
	local screen = Instance.new("Frame")
	screen.Position = UDim2.fromOffset(6, 8)
	screen.Size = UDim2.new(1, -12, 1, -16)
	screen.BackgroundColor3 = Color3.fromRGB(30, 50, 90)
	screen.Parent = phone
	local sc = Instance.new("UICorner")
	sc.CornerRadius = UDim.new(0, 6)
	sc.Parent = screen
	local lens = Instance.new("Frame")
	lens.AnchorPoint = Vector2.new(0.5, 0.5)
	lens.Position = UDim2.fromScale(0.5, 0.42)
	lens.Size = UDim2.fromOffset(16, 16)
	lens.BackgroundColor3 = Color3.fromRGB(230, 30, 40)
	lens.Parent = screen
	local lc = Instance.new("UICorner")
	lc.CornerRadius = UDim.new(1, 0)
	lc.Parent = lens
	label(by, "FILMED BY", UDim2.fromOffset(70, 4), UDim2.fromOffset(220, 40), HEAVY, Color3.new(1, 1, 1), Vector2.zero)
	label(by, string.upper(name), UDim2.fromOffset(66, 42), UDim2.fromOffset(400, 52), Font.fromEnum(Enum.Font.LuckiestGuy), YELLOW, Vector2.zero)
	g.Parent = player:WaitForChild("PlayerGui")
	return g, time, dot
end

-- Show `recorder`'s footage of your body; `name` is theirs, `recorded` the s they had filmed when you were finished.
function ArenaFilmed.play(recorder: Model, name: string, recorded: number)
	local cfg = (T :: any).FILMED_VIEW
	local me = player.Character
	local cam = workspace.CurrentCamera
	if not cfg or not me or not cam then
		return
	end
	playing += 1
	local mine = playing
	-- every game ScreenGui off (Roblox's own player list and top bar stay, as in the owner's picture)
	local off: { ScreenGui } = {}
	for _, g in player:WaitForChild("PlayerGui"):GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled and g.Name ~= "ArenaFilmed" then
			g.Enabled = false
			table.insert(off, g)
		end
	end
	-- the recorder's own head and arms would fill the lens: hidden on this screen while it runs
	local hiddenParts: { BasePart } = {}
	for _, d in recorder:GetDescendants() do
		if d:IsA("BasePart") and d.LocalTransparencyModifier < 1 then
			d.LocalTransparencyModifier = 1
			table.insert(hiddenParts, d)
		end
	end
	local g, timeLabel, dot = overlay(name)
	local oldType, oldFov = cam.CameraType, cam.FieldOfView
	local t0 = os.clock()
	local smooth: Vector3? = nil
	local done = false
	local conn: RBXScriptConnection? = nil
	local function finish()
		if done then
			return
		end
		done = true
		RunService:UnbindFromRenderStep(BIND)
		if conn then
			conn:Disconnect()
		end
		g:Destroy()
		for _, p in hiddenParts do
			if p.Parent then
				p.LocalTransparencyModifier = 0
			end
		end
		-- (a new body has its own UI and camera by now: give back only what this turned off)
		for _, sg in off do
			if sg.Parent then
				sg.Enabled = true
			end
		end
		if player.Character == me then
			cam.CameraType = oldType
			cam.FieldOfView = oldFov
		end
	end
	conn = player.CharacterAdded:Connect(finish)
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = cfg.fov
	RunService:BindToRenderStep(BIND, Enum.RenderPriority.Camera.Value + 6, function()
		local t = os.clock() - t0
		if mine ~= playing or t >= cfg.time or player.Character ~= me or not recorder.Parent then
			finish()
			return
		end
		local head = recorder:FindFirstChild("Head") :: BasePart?
		local body = (me:FindFirstChild("UpperTorso") or me:FindFirstChild("HumanoidRootPart")) :: BasePart? -- lihfolk-ignore: findfirstchild-chain (a cast; checked on the next line)
		if not head or not body then
			finish()
			return
		end
		local target = body.Position
		smooth = if smooth then (smooth :: Vector3):Lerp(target, 0.12) else target
		local eye = head.Position + Vector3.new(0, 0.15, 0)
		-- a hand-held phone: a slow small sway and a slight roll
		local sway = Vector3.new(math.sin(t * 1.7) * 0.08, math.sin(t * 2.3) * 0.06, 0)
		cam.CFrame = CFrame.lookAt(eye + sway, smooth :: Vector3) * CFrame.Angles(0, 0, math.sin(t * 1.3) * 0.02)
		local s = math.floor(recorded + t)
		timeLabel.Text = string.format("REC %02d:%02d", s // 60, s % 60)
		dot.BackgroundTransparency = if t % 1 < 0.6 then 0 else 1
	end)
end

return ArenaFilmed
