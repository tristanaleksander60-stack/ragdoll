--!strict
-- Scan (RUN item 3, owner 29 Nov 2026: "press Scan, pick a ragdoll, see its bones; the menu gets smaller when you get
-- close; 1:1 like the leader"; Config.SCAN_V2). Replaces the X-RAY button (XRayToggle hands its key and chip here) and the
-- automatic body card (BodyCard stays shut under SCAN_V2).
--   * a round SCAN button (stethoscope) over the left column, beside REVIVE; key I / D-pad left; lit with a gold ring;
--   * in scan mode a tap or click on a ragdoll within 60 studs picks it (PokeController.scanHook: it is not a shot);
--   * only that body turns to glass with its skeleton (DummySkins.xrayOnly) and a soft light-blue outline;
--   * the card: title in the state's colour, a grey line, six rows (blood, a live heart trace, oxygen, pressure, pain,
--     shock), the Injuries / What happened tabs, a turning skeleton on the right (hurt parts orange, broken bones red),
--     "-" (title bar only), "x" (ends the scan) and a resize corner;
--   * it shrinks as you come close (1.0 at 25 studs, 0.75 at 6) and fits the screen between the left column and the
--     right-hand buttons, above the hotbar.
-- Phones: one body at a time, the figure turns at 15 fps, nothing runs while the card is minimised or shut.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Anatomy = require(Shared:WaitForChild("Anatomy")) :: any
local ScanVitals = require(Shared:WaitForChild("ScanVitals")) :: any

local Scan = {}

Scan.REACH = 60
Scan.W = 460
Scan.H = 300
Scan.FIG_W = 150
Scan.PHONE_FPS = 15

local player = Players.LocalPlayer
local FONT = "rbxasset://fonts/families/BuilderSans.json"
local PANEL = Color3.fromRGB(22, 23, 28)
local WHITE = Color3.fromRGB(240, 240, 244)
local GREY = Color3.fromRGB(165, 167, 175)
local TRACK = Color3.fromRGB(62, 63, 70)
local GOLD = Color3.fromRGB(255, 200, 60)
local GLASS = Color3.fromRGB(150, 205, 255)
local BONE = Color3.fromRGB(236, 230, 212)
local HURT = Color3.fromRGB(240, 110, 30)
local BROKEN = Color3.fromRGB(230, 60, 50)
local PURPLE = Color3.fromRGB(150, 110, 245)
local GREEN = Color3.fromRGB(80, 230, 120)
local BLUE = Color3.fromRGB(90, 170, 255)
local YELLOW = Color3.fromRGB(250, 200, 60)
local ORANGE = Color3.fromRGB(255, 140, 50)
local KIND_ICON: { [string]: { string } } = {
	shot = { "\u{2022}", "ff8c32" }, blow = { "\u{2022}", "f5c542" }, organ = { "\u{25CF}", "ff6e1e" },
	bone = { "\u{2726}", "f0e6c8" }, lost = { "\u{2716}", "ff5050" }, ok = { "\u{2714}", "6ee678" },
	ko = { "\u{2716}", "ff5050" }, fall = { "\u{2193}", "f5c542" },
}

local on = false
local body: Model? = nil
local minimised = false
local tab = "Injuries"
local userScale = 1

type Row = { name: TextLabel, fill: Frame?, value: TextLabel, trace: { Frame }? }
type Card = {
	gui: ScreenGui,
	card: Frame,
	scale: UIScale,
	title: TextLabel,
	sub: TextLabel,
	rows: { [string]: Row },
	body: Frame,
	tabs: { [string]: TextButton },
	list: Frame,
	vp: ViewportFrame,
	world: WorldModel,
	cam: Camera,
	fig: Model?,
	figFor: Model?,
	figKey: string,
}
local card: Card? = nil
local ring: UIStroke? = nil
local outline: Highlight? = nil

local function isTouch(): boolean
	local ok, v = pcall(function()
		return (require(script.Parent:WaitForChild("ViewMode")) :: any).isTouch()
	end)
	return ok and v == true
end

local function label(parent: Instance, name: string, x: number, y: number, w: number, h: number, size: number, colour: Color3, weight: Enum.FontWeight?, align: Enum.TextXAlignment?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromOffset(x, y)
	t.Size = UDim2.fromOffset(w, h)
	t.FontFace = Font.new(FONT, weight or Enum.FontWeight.Bold)
	t.TextSize = size
	t.TextColor3 = colour
	t.TextXAlignment = align or Enum.TextXAlignment.Left
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.Text = ""
	t.Parent = parent
	return t
end

local function frame(parent: Instance, name: string, x: number, y: number, w: number, h: number, colour: Color3, r: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = colour
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	if r then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, r)
		c.Parent = f
	end
	f.Parent = parent
	return f
end

local function smallButton(parent: Instance, name: string, text: string, x: number, colour: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.AutoButtonColor = true
	b.BackgroundColor3 = colour
	b.Position = UDim2.fromOffset(x, 8)
	b.Size = UDim2.fromOffset(28, 26)
	b.FontFace = Font.new(FONT, Enum.FontWeight.ExtraBold)
	b.TextSize = 20
	b.TextColor3 = WHITE
	b.Text = text
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = b
	b.Parent = parent
	return b
end

local setOn: (boolean) -> () = function() end
local pick: (Model?) -> () = function() end

local function build(): Card
	local gui = Instance.new("ScreenGui")
	gui.Name = "ScanCard"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 6
	gui.Enabled = false
	local c = frame(gui, "Card", 0, 0, Scan.W, Scan.H, PANEL, 10)
	c.BackgroundTransparency = 0.15
	c.ClipsDescendants = true
	local scale = Instance.new("UIScale")
	scale.Parent = c
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Transparency = 0.5
	stroke.Thickness = 1.5
	stroke.Parent = c
	local title = label(c, "Title", 12, 6, 300, 30, 26, ScanVitals.GREEN, Enum.FontWeight.ExtraBold)
	local sub = label(c, "Sub", 12, 35, 290, 16, 14, GREY, Enum.FontWeight.SemiBold)
	smallButton(c, "Min", "\u{2013}", Scan.W - 70, Color3.fromRGB(48, 49, 56)).Activated:Connect(function()
		minimised = not minimised
	end)
	smallButton(c, "Close", "\u{00D7}", Scan.W - 38, Color3.fromRGB(170, 30, 45)).Activated:Connect(function()
		setOn(false)
	end)
	-- Everything under the title bar (hidden when minimised).
	local bodyF = Instance.new("Frame")
	bodyF.Name = "Body"
	bodyF.BackgroundTransparency = 1
	bodyF.Size = UDim2.new(1, 0, 1, 0)
	bodyF.Parent = c
	local rows: { [string]: Row } = {}
	local spec = {
		{ "Blood", "\u{1F4A7}" }, { "Heart", "\u{2665}" }, { "Oxygen", "\u{1FAC1}" },
		{ "Pressure", "\u{25D4}" }, { "Pain", "\u{2737}" }, { "Shock", "\u{26A1}" },
	}
	for k, s in spec do
		local y = 56 + (k - 1) * 22
		label(bodyF, s[1] .. "Icon", 12, y, 18, 20, 14, WHITE, Enum.FontWeight.Bold, Enum.TextXAlignment.Center).Text = s[2]
		local n = label(bodyF, s[1] .. "Name", 34, y, 82, 20, 17, WHITE, Enum.FontWeight.Bold)
		n.Text = s[1]
		local value = label(bodyF, s[1] .. "Value", 214, y, 72, 20, 17, WHITE, Enum.FontWeight.Bold, Enum.TextXAlignment.Right)
		local row: Row = { name = n, value = value }
		if s[1] == "Heart" then
			local bars: { Frame } = {}
			for i = 1, 22 do
				local b = frame(bodyF, "Trace", 118 + (i - 1) * 4.2, y + 2, 2, 14, GREEN)
				b.AnchorPoint = Vector2.new(0, 1)
				b.Position = UDim2.fromOffset(118 + (i - 1) * 4.2, y + 17)
				bars[i] = b
			end
			row.trace = bars
		else
			local track = frame(bodyF, s[1] .. "Track", 118, y + 6, 90, 8, TRACK, 4)
			row.fill = frame(track, "Fill", 0, 0, 0, 8, PURPLE, 4)
		end
		rows[s[1]] = row
	end
	local tabs: { [string]: TextButton } = {}
	for k, name in { "Injuries", "What happened" } do
		local t = Instance.new("TextButton")
		t.Name = name
		t.AutoButtonColor = false
		t.Position = UDim2.fromOffset(12 + (k - 1) * 128, 192)
		t.Size = UDim2.fromOffset(124, 22)
		t.FontFace = Font.new(FONT, Enum.FontWeight.Bold)
		t.TextSize = 14
		t.Text = name
		local cc = Instance.new("UICorner")
		cc.CornerRadius = UDim.new(0, 5)
		cc.Parent = t
		t.Parent = bodyF
		t.Activated:Connect(function()
			tab = name
		end)
		tabs[name] = t
	end
	local list = Instance.new("Frame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromOffset(12, 220)
	list.Size = UDim2.fromOffset(270, 76)
	list.Parent = bodyF
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 2)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	-- The turning skeleton.
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Figure"
	vp.BackgroundTransparency = 1
	vp.Position = UDim2.fromOffset(Scan.W - Scan.FIG_W - 12, 40)
	vp.Size = UDim2.fromOffset(Scan.FIG_W, Scan.H - 52)
	vp.Ambient = Color3.fromRGB(200, 205, 215)
	vp.LightColor = Color3.fromRGB(255, 255, 255)
	vp.LightDirection = Vector3.new(-1, -1, -1)
	vp.Parent = bodyF
	local world = Instance.new("WorldModel")
	world.Parent = vp
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.Parent = vp
	vp.CurrentCamera = cam
	-- The resize corner: drag it to make the card bigger or smaller (0.7..1.4).
	local grip = Instance.new("TextButton")
	grip.Name = "Resize"
	grip.AutoButtonColor = false
	grip.BackgroundTransparency = 1
	grip.AnchorPoint = Vector2.new(1, 1)
	grip.Position = UDim2.new(1, -2, 1, -2)
	grip.Size = UDim2.fromOffset(22, 22)
	grip.FontFace = Font.new(FONT, Enum.FontWeight.Bold)
	grip.TextSize = 16
	grip.TextColor3 = GREY
	grip.Text = "\u{25E2}"
	grip.Parent = bodyF
	grip.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then
			return
		end
		local start = Vector2.new(input.Position.X, input.Position.Y)
		local from = userScale
		local moved: RBXScriptConnection? = nil
		local ended: RBXScriptConnection? = nil
		moved = UserInputService.InputChanged:Connect(function(m)
			if m.UserInputType == Enum.UserInputType.MouseMovement or m == input then
				local d = Vector2.new(m.Position.X, m.Position.Y) - start
				userScale = math.clamp(from + (d.X + d.Y) / 2 / (Scan.W * 0.6), 0.7, 1.4)
			end
		end)
		ended = UserInputService.InputEnded:Connect(function(e)
			if e == input or e.UserInputType == Enum.UserInputType.MouseButton1 then
				if moved then
					moved:Disconnect()
				end
				if ended then
					ended:Disconnect()
				end
			end
		end)
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	return {
		gui = gui, card = c, scale = scale, title = title, sub = sub, rows = rows, body = bodyF, tabs = tabs, list = list,
		vp = vp, world = world, cam = cam, fig = nil, figFor = nil, figKey = "",
	}
end

-- The rest pose of the body's R15 parts, from the rig attachments (the figure stands, whatever the body does).
local JOINTS = {
	{ "UpperTorso", "LowerTorso", "Waist" }, { "Head", "UpperTorso", "Neck" },
	{ "LeftUpperArm", "UpperTorso", "LeftShoulder" }, { "LeftLowerArm", "LeftUpperArm", "LeftElbow" }, { "LeftHand", "LeftLowerArm", "LeftWrist" },
	{ "RightUpperArm", "UpperTorso", "RightShoulder" }, { "RightLowerArm", "RightUpperArm", "RightElbow" }, { "RightHand", "RightLowerArm", "RightWrist" },
	{ "LeftUpperLeg", "LowerTorso", "LeftHip" }, { "LeftLowerLeg", "LeftUpperLeg", "LeftKnee" }, { "LeftFoot", "LeftLowerLeg", "LeftAnkle" },
	{ "RightUpperLeg", "LowerTorso", "RightHip" }, { "RightLowerLeg", "RightUpperLeg", "RightKnee" }, { "RightFoot", "RightLowerLeg", "RightAnkle" },
}

local function figPart(parent: Instance, size: Vector3, cf: CFrame, colour: Color3, alpha: number, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.CFrame = cf
	p.Color = colour
	p.Transparency = alpha
	p.Parent = parent
	return p
end

local function buildFigure(u: Card, m: Model, r: any)
	if u.fig then
		u.fig:Destroy()
	end
	local fig = Instance.new("Model")
	fig.Name = "Skeleton"
	local rest: { [string]: CFrame } = { LowerTorso = CFrame.new() }
	for _ = 1, 3 do
		for _, j in JOINTS do
			local part, parent, joint = m:FindFirstChild(j[1]), m:FindFirstChild(j[2]), j[3]
			if part and parent and rest[j[2]] and not rest[j[1]] then
				local a1 = part:FindFirstChild(joint .. "RigAttachment")
				local a0 = parent:FindFirstChild(joint .. "RigAttachment")
				if a0 and a1 and a0:IsA("Attachment") and a1:IsA("Attachment") then
					rest[j[1]] = rest[j[2]] * a0.CFrame * a1.CFrame:Inverse()
				end
			end
		end
	end
	for name, cf in rest do
		local part = m:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local s = part.Size
			local hurt = r.hurt[name] == true
			figPart(fig, s, cf, if hurt then HURT else GLASS, if hurt then 0.35 else 0.72)
			local stage = r.broken[name]
			local boneColour = if stage and stage >= 3 then BROKEN elseif stage then HURT else BONE
			if name == "Head" then
				figPart(fig, Vector3.new(s.X * 0.7, s.Y * 0.78, s.Z * 0.75), cf * CFrame.new(0, s.Y * 0.05, 0), boneColour, 0, Enum.PartType.Ball)
			elseif name == "UpperTorso" then
				figPart(fig, Vector3.new(0.18, s.Y * 0.95, 0.18), cf * CFrame.new(0, 0, s.Z * 0.3), boneColour, 0) -- (the spine)
				for k = 0, 4 do
					figPart(fig, Vector3.new(s.X * (0.8 - k * 0.06), 0.1, s.Z * 0.75), cf * CFrame.new(0, s.Y * (0.3 - k * 0.15), 0), boneColour, 0) -- (the ribs)
				end
				figPart(fig, Vector3.new(s.X * 0.85, 0.12, 0.14), cf * CFrame.new(0, s.Y * 0.44, -s.Z * 0.2), boneColour, 0) -- (the collarbones)
			elseif name == "LowerTorso" then
				figPart(fig, Vector3.new(s.X * 0.8, s.Y * 0.55, s.Z * 0.5), cf, boneColour, 0) -- (the pelvis)
			elseif string.find(name, "Hand") or string.find(name, "Foot") then
				figPart(fig, s * Vector3.new(0.6, 0.6, 0.6), cf, boneColour, 0)
			else
				figPart(fig, Vector3.new(math.min(s.X, s.Z) * 0.32, s.Y * 0.92, math.min(s.X, s.Z) * 0.32), cf, boneColour, 0)
				if stage and stage >= 2 then -- (a crack across the bone)
					figPart(fig, Vector3.new(math.min(s.X, s.Z) * 0.5, 0.08, math.min(s.X, s.Z) * 0.5), cf * CFrame.Angles(0, 0, 0.5), BROKEN, 0)
				end
			end
		end
	end
	fig.Parent = u.world
	u.fig = fig
	local box, size = fig:GetBoundingBox()
	local centre = box.Position
	fig.WorldPivot = CFrame.new(centre)
	fig:PivotTo(CFrame.new())
	local h = math.max(size.Y, 4)
	u.cam.CFrame = CFrame.lookAt(Vector3.new(0, 0, -h * 2.05), Vector3.zero)
end

local function lineOf(parent: Instance, k: number, l: any)
	local t = Instance.new("TextLabel")
	t.Name = "Line"
	t.LayoutOrder = k
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, 0, 0, 0)
	t.AutomaticSize = Enum.AutomaticSize.Y
	t.FontFace = Font.new(FONT, Enum.FontWeight.SemiBold)
	t.TextSize = 14
	t.TextColor3 = WHITE
	t.TextWrapped = true
	t.RichText = true
	t.TextXAlignment = Enum.TextXAlignment.Left
	local icon = KIND_ICON[l.kind] or KIND_ICON.ok
	t.Text = string.format('<font color="#%s">%s</font>  %s', icon[2], icon[1], l.text)
	t.Parent = parent
end

local lastListKey = ""
local function redraw(u: Card, m: Model)
	local wounds = Anatomy.parseWounds(m:GetAttribute("Wounds"))
	local function num(name: string, default: number): number
		local v = m:GetAttribute(name)
		return if type(v) == "number" then v else default
	end
	local function str(name: string): string?
		local v = m:GetAttribute(name)
		return if type(v) == "string" then v else nil
	end
	local r = ScanVitals.read({
		blood = num("Blood", 100), pulse = num("Pulse", 72), vital = str("Vital") or "Alive", wounds = wounds,
		bones = str("BoneStages"), severed = str("Severed"), mood = str("Mood"), state = str("RagdollState"),
		bleeding = m:GetAttribute("Bleeding") == true, gore = Config.GORE ~= false, now = Workspace:GetServerTimeNow(),
		diedAt = num("DiedAt", 0), deathCause = str("DeathCause"),
	})
	u.title.Text = r.title
	u.title.TextColor3 = r.colour
	u.sub.Text = r.sub
	local function bar(name: string, k: number, colour: Color3, value: string, bad: boolean)
		local row = u.rows[name]
		if row.fill then
			row.fill.Size = UDim2.fromScale(math.clamp(k, 0, 1), 1)
			row.fill.BackgroundColor3 = colour
		end
		row.value.Text = value
		row.name.TextColor3 = if bad then ORANGE else WHITE
		row.value.TextColor3 = if bad then ORANGE else WHITE
	end
	bar("Blood", r.blood / 100, PURPLE, string.format("%d%%", r.blood), r.blood < 100)
	bar("Oxygen", r.oxygen / 100, if r.oxygen < 90 then YELLOW else BLUE, string.format("%d%%", r.oxygen), r.oxygen < 90)
	local sys = tonumber(string.match(r.pressure, "^(%d+)")) or 120
	bar("Pressure", sys / 160, Color3.fromRGB(225, 225, 230), r.pressure, sys < 90 or sys > 140)
	bar("Pain", r.pain / 100, ORANGE, string.format("%d%%", r.pain), r.pain > 30)
	bar("Shock", if r.shock == "Severe" then 1 elseif r.shock == "Mild" then 0.5 else 0, ScanVitals.RED, r.shock, r.shock ~= "None")
	local heart = u.rows.Heart
	heart.value.Text = string.format("%d bpm", r.bpm)
	heart.value.TextColor3 = if r.bpm > 120 or r.bpm < 50 then ORANGE else GREEN
	heart.name.TextColor3 = if r.bpm > 120 or r.bpm < 50 then ORANGE else WHITE
	u.card:SetAttribute("Bpm", r.bpm)
	-- The tabs and the list (rebuilt only when the text changes).
	for name, t in u.tabs do
		local active = name == tab
		t.BackgroundColor3 = if active then WHITE else Color3.fromRGB(40, 41, 48)
		t.TextColor3 = if active then Color3.fromRGB(20, 20, 24) else WHITE
	end
	local lines = if tab == "Injuries" then r.injuries else r.happened
	local parts = { tab }
	for _, l in lines do
		table.insert(parts, l.text)
	end
	local key = table.concat(parts, "|")
	if key ~= lastListKey then
		lastListKey = key
		for _, ch in u.list:GetChildren() do
			if ch:IsA("TextLabel") then
				ch:Destroy()
			end
		end
		for k = 1, math.min(#lines, 5) do
			lineOf(u.list, k, lines[k])
		end
	end
	-- The figure: rebuilt when the hurt parts or the bones change.
	local fk = {}
	for name in r.hurt do
		table.insert(fk, name)
	end
	for name, s in r.broken do
		table.insert(fk, name .. s)
	end
	table.sort(fk)
	local figKey = table.concat(fk, ",")
	if u.figFor ~= m or u.figKey ~= figKey then
		u.figFor, u.figKey = m, figKey
		buildFigure(u, m, r)
	end
	-- Shrinks to its content: with "No injuries" (or nothing yet) the list room goes.
	local compact = #lines == 1 and (lines[1].kind == "ok")
	u.card:SetAttribute("Compact", compact)
end

-- Where the card sits and how big it is on this screen.
local function place(u: Card, m: Model)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local v = camera.ViewportSize
	local inset = game:GetService("GuiService"):GetGuiInset()
	local h = if minimised then 44 elseif u.card:GetAttribute("Compact") then 228 else Scan.H
	u.card.Size = UDim2.fromOffset(Scan.W, h)
	u.body.Visible = not minimised
	-- Left: right of the left column (the Shop tile's right edge, or its neighbour's), as in the leader's.
	local left = math.floor(v.X * 0.17)
	local pg = player:FindFirstChildOfClass("PlayerGui")
	local shop = pg and pg:FindFirstChild("Hud_Shop", true)
	if shop and shop:IsA("GuiObject") and shop.AbsoluteSize.X > 0 then
		left = math.max(left, math.floor(shop.AbsolutePosition.X + shop.AbsoluteSize.X * 2.15 + 8))
	end
	local top = math.floor(v.Y * 0.22) + inset.Y
	local phone = math.min(v.X, v.Y) <= 500
	local bottom = if phone then 80 else 112 -- (the hotbar)
	local roomW = v.X * 0.66 - left
	local roomH = v.Y + inset.Y - top - bottom
	local fit = math.clamp(math.min(roomW / Scan.W, roomH / Scan.H), 0.45, 1)
	local d = 25
	local chest = m:FindFirstChild("UpperTorso")
	if chest and chest:IsA("BasePart") then
		d = (chest.Position - camera.CFrame.Position).Magnitude
	end
	u.card.Position = UDim2.fromOffset(left, top)
	u.scale.Scale = fit * userScale * ScanVitals.distanceScale(d)
end

local function clear()
	body = nil
	minimised = false
	lastListKey = ""
	local u = card
	if u then
		u.gui.Enabled = false
		if u.fig then
			u.fig:Destroy()
			u.fig = nil
		end
		u.figFor, u.figKey = nil, ""
	end
	if outline then
		outline.Adornee = nil
		outline.Enabled = false
	end
	pcall(function()
		(require(script.Parent:WaitForChild("DummySkins")) :: any).xrayOnly(nil)
	end)
end

pick = function(m: Model?)
	if m == body then
		return
	end
	clear()
	if not m then
		return
	end
	body = m
	local u = card or build()
	card = u
	if not outline then
		local hl = Instance.new("Highlight")
		hl.Name = "ScanOutline"
		hl.FillTransparency = 1
		hl.OutlineColor = GLASS
		hl.OutlineTransparency = 0.25
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Parent = player:WaitForChild("PlayerGui")
		outline = hl
	end
	local hl = outline :: Highlight
	hl.Adornee = m
	hl.Enabled = true
	pcall(function()
		(require(script.Parent:WaitForChild("DummySkins")) :: any).xrayOnly(m)
	end)
	redraw(u, m)
	place(u, m)
	u.gui.Enabled = true
	local mine = m
	-- Texts 4 times a second; the trace and the turning figure on every frame (15 fps on a phone), none while minimised.
	task.spawn(function()
		while body == mine and on do
			if not mine.Parent then
				clear()
				return
			end
			if not minimised then
				redraw(u, mine)
			end
			place(u, mine)
			task.wait(0.25)
		end
	end)
	task.spawn(function()
		local step = if isTouch() then 1 / Scan.PHONE_FPS else 1 / 30
		local angle = 0
		while body == mine and on do
			local dt = task.wait(step)
			if not minimised and u.gui.Enabled then
				angle += dt * 0.6
				local fig = u.fig
				if fig then
					fig:PivotTo(CFrame.Angles(0, angle, 0))
				end
				local bpm = (u.card:GetAttribute("Bpm") :: number?) or 72
				local trace = u.rows.Heart.trace
				if trace then
					local t = os.clock()
					for i, b in trace do
						local k = if bpm > 0 then ScanVitals.trace(t * bpm / 60 - (#trace - i) * 0.045) else 0.05
						b.Size = UDim2.fromOffset(2, math.max(1, math.floor(15 * k)))
					end
				end
			end
		end
	end)
end

-- The ragdoll under a screen point (or the nearest one drawn within 50 px of it), within REACH.
local function bodyAt(at: Vector2): Model?
	local camera = Workspace.CurrentCamera
	local dummies = Workspace:FindFirstChild("Dummies")
	if not camera or not dummies then
		return nil
	end
	local ray = camera:ViewportPointToRay(at.X, at.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { dummies }
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * (Scan.REACH + 30), params)
	if hit then
		local m: Instance? = hit.Instance
		while m and m.Parent ~= dummies do
			m = m.Parent
		end
		if m and m:IsA("Model") and (m:GetPivot().Position - camera.CFrame.Position).Magnitude <= Scan.REACH + 4 then
			return m
		end
	end
	local best, bestD = nil :: Model?, 50
	for _, m in dummies:GetChildren() do
		local chest = m:IsA("Model") and m:FindFirstChild("UpperTorso")
		if chest and chest:IsA("BasePart") and (chest.Position - camera.CFrame.Position).Magnitude <= Scan.REACH then
			local p, seen = camera:WorldToViewportPoint(chest.Position)
			local d = (Vector2.new(p.X, p.Y) - at).Magnitude
			if seen and d < bestD then
				best, bestD = m, d
			end
		end
	end
	return best
end

function Scan.isOn(): boolean
	return on
end

function Scan.selected(): Model?
	return body
end

setOn = function(want: boolean)
	if want == on then
		return
	end
	on = want
	player:SetAttribute("XRayOn", on) -- (the old X-ray chip lights up)
	player:SetAttribute("Scanning", on)
	if ring then
		(ring :: UIStroke).Enabled = on
	end
	if not on then
		clear()
	else
		-- (SCAN_HINT, owner 1 Dec "when you press Scan, a small notice: tap a ragdoll to see its X-ray, so everyone gets
		-- it"): every time the scan turns on with nobody picked yet.
		if (Config :: any).SCAN_HINT and body == nil then
			pcall(function()
				local pad = string.sub(UserInputService:GetLastInputType().Name, 1, 7) == "Gamepad"
				local touch = UserInputService.TouchEnabled and not pad and not UserInputService.MouseEnabled
					or (require(script.Parent:WaitForChild("ViewMode")) :: any).isTouch()
				local text = if pad then "Aim at a ragdoll and press R2 to see its X-ray \u{1FA7B}"
					elseif touch then "Tap a ragdoll to see its X-ray \u{1FA7B}" else "Click a ragdoll to see its X-ray \u{1FA7B}"
				;(require(script.Parent:WaitForChild("Toast")) :: any).show(text)
			end)
		end
		pcall(function()
			local r = ReplicatedStorage:FindFirstChild("Remotes")
			local e = r and r:FindFirstChild("Session")
			if e and e:IsA("RemoteEvent") then
				e:FireServer("Xray", "toggle")
			end
		end)
	end
end

function Scan.toggle()
	setOn(not on)
end

-- PokeController asks first: in scan mode a tap or click on a ragdoll picks it (and is not a shot).
local function tryPick(at: Vector2): boolean
	if not on then
		return false
	end
	-- (owner 29 Nov: "you must be able to shoot with X-ray on": once a ragdoll is picked, a tap or click is a shot again; a
	-- new pick needs SCAN pressed again (or the card's x).)
	if body and (Config :: any).SCAN_SHOOT then
		return false
	end
	local m = bodyAt(at)
	if m then
		pick(m)
		return true
	end
	return false
end

local function makeButton()
	local g = Instance.new("ScreenGui")
	g.Name = "ScanButton"
	g.ResetOnSpawn = false
	g.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	g.DisplayOrder = 5
	local b = Instance.new("TextButton")
	b.Name = "Scan"
	b.Text = ""
	b.AutoButtonColor = false
	b.BackgroundColor3 = Color3.fromRGB(70, 72, 80)
	b.BackgroundTransparency = 0.2
	b.Size = UDim2.fromOffset(54, 54)
	b.Position = UDim2.fromOffset(12, 120)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = b
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = GOLD
	s.Thickness = 3
	s.Enabled = false
	s.Parent = b
	ring = s
	local icon = Instance.new("TextLabel")
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.new(0.5, 0, 0, 5)
	icon.Size = UDim2.fromOffset(26, 24)
	icon.TextScaled = true
	icon.Text = "\u{1FA7A}"
	icon.Parent = b
	local word = Instance.new("TextLabel")
	word.BackgroundTransparency = 1
	word.AnchorPoint = Vector2.new(0.5, 1)
	word.Position = UDim2.new(0.5, 0, 1, -5)
	word.Size = UDim2.new(1, 0, 0, 15)
	word.FontFace = Font.new(FONT, Enum.FontWeight.ExtraBold)
	word.TextSize = 14
	word.TextColor3 = WHITE
	word.TextStrokeTransparency = 0.6
	word.Text = "Scan"
	word.Parent = b
	b.Activated:Connect(Scan.toggle)
	b.Parent = g
	g.Parent = player:WaitForChild("PlayerGui")
	-- Placed over the left column's second tile (REVIVE sits over the first), measured each 0.25 s; hidden while a
	-- window is open or while building.
	task.spawn(function()
		local Controller: any = nil
		pcall(function()
			Controller = require(ReplicatedStorage:WaitForChild("LihFolkUI"):WaitForChild("LihFolkUIController"))
		end)
		while g.Parent do
			local pg = player:FindFirstChildOfClass("PlayerGui")
			local shop = pg and pg:FindFirstChild("Hud_Shop", true)
			if shop and shop:IsA("GuiObject") and shop.AbsoluteSize.X > 0 then
				local sp, ss = shop.AbsolutePosition, shop.AbsoluteSize
				local cx = sp.X + ss.X * 1.5 + 4
				local base = g.AbsolutePosition
				b.Position = UDim2.fromOffset(math.floor(cx - b.AbsoluteSize.X / 2 - base.X), math.floor(sp.Y - 6 - b.AbsoluteSize.Y - base.Y))
			end
			local busy = player:GetAttribute("Building") == true or (Controller ~= nil and Controller.getCurrent ~= nil and Controller.getCurrent() ~= nil)
			g.Enabled = not busy
			task.wait(0.25)
		end
	end)
end

function Scan.start()
	if not Config.SCAN_V2 then
		return
	end
	makeButton()
	local Poke = require(script.Parent:WaitForChild("PokeController")) :: any
	Poke.scanHook = tryPick
	local key = Enum.KeyCode.I
	pcall(function()
		local k = (require(Shared:WaitForChild("Keybinds")) :: any).key("XRay")
		if typeof(k) == "EnumItem" then
			key = k
		end
	end)
	ContextActionService:BindAction("ScanToggle", function(_, state)
		if state == Enum.UserInputState.Begin then
			Scan.toggle()
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, key, Enum.KeyCode.DPadLeft)
	-- A picked body that goes away (despawn, reset) ends its card; the scan mode stays.
	RunService.Heartbeat:Connect(function()
		local m = body
		if m and not m.Parent then
			clear()
		end
	end)
end

return Scan
