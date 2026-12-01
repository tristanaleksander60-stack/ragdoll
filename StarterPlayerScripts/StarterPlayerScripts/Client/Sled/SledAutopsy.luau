--!strict
-- The autopsy (owner spec 3): after every crash a short slow-motion X-ray replay of your own ragdoll in which each bone
-- glows red the moment it broke, then the report card (bones broken, worst injury, a funny cause of death, points).
-- The card is built to be screenshotted on a phone: one clean panel, the game's name and your name on it.
-- Your screen records your own body (it simulates it) for the crash's recording window; the bones come from the
-- server ("Bone" while it happens, "Autopsy" with the whole report). Kid-friendly: skeletons and X-ray only.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Sled = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sled")
local SledConfig = require(Sled:WaitForChild("SledConfig"))
local SledBones = require(Sled:WaitForChild("SledBones"))
local SledItems = require(Sled:WaitForChild("SledItems"))

local SledAutopsy = {}

local player = Players.LocalPlayer
local FONT = Enum.Font.FredokaOne
local SPEED = 0.4 -- replay speed
local MAX_REPLAY = 5.5 -- s of screen time at most

type RecFrame = { t: number, cfs: { CFrame } }
type Recording = { t0: number, parts: { BasePart }, ids: { string }, frames: { RecFrame }, done: boolean }

local recording: Recording? = nil
local recConn: RBXScriptConnection? = nil
local gui: ScreenGui
local card: Frame? = nil
local replaying = false
local againConn: RBXScriptConnection? = nil

SledAutopsy.onAgain = nil :: (() -> ())?
SledAutopsy.onHospital = nil :: (() -> ())?
SledAutopsy.hospitalLive = false

local function label(parent: Instance, text: string, height: number, color: Color3?, font: Enum.Font?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(1, 0, 0, height)
	l.Font = font or FONT
	l.TextScaled = true
	l.TextWrapped = true
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.Text = text
	l.Parent = parent
	return l
end

local function stopRecording()
	if recConn then
		recConn:Disconnect()
		recConn = nil
	end
	if recording then
		recording.done = true
	end
end

-- Thrown off: limp, keep the sled's speed, the camera follows the body, and the recording starts.
function SledAutopsy.crash(data: { [string]: any })
	local character = player.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
		humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	end
	local launch = if typeof(data.launch) == "Vector3" then data.launch else Vector3.zero
	local parts, ids = {}, {}
	for _, p in character:GetChildren() do
		if p:IsA("BasePart") then
			p.AssemblyLinearVelocity = launch
			p.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 8
			local id = SledBones.partOf(p.Name)
			if id and p.Name ~= "HumanoidRootPart" then
				table.insert(parts, p)
				table.insert(ids, id)
			end
		end
	end
	local camera = workspace.CurrentCamera
	local chest = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	if camera and chest and chest:IsA("BasePart") then
		camera.CameraSubject = chest
	end
	stopRecording()
	local rec: Recording = { t0 = os.clock(), parts = parts, ids = ids, frames = {}, done = false }
	recording = rec
	local last = -1
	recConn = RunService.Heartbeat:Connect(function()
		local t = os.clock() - rec.t0
		if t > SledConfig.RECORD_TIME + 0.3 then
			stopRecording()
			return
		end
		if t - last >= 1 / 30 then
			last = t
			local cfs = table.create(#parts)
			for i, p in parts do
				cfs[i] = p.CFrame
			end
			table.insert(rec.frames, { t = t, cfs = cfs })
		end
	end)
	SledAutopsy.showHospital(true)
end

local hospitalButton: TextButton? = nil
function SledAutopsy.showHospital(on: boolean)
	if hospitalButton then
		hospitalButton.Visible = on and SledAutopsy.hospitalLive
	end
end

local function cframeAt(rec: Recording, t: number): { CFrame }?
	local frames = rec.frames
	if #frames == 0 then
		return nil
	end
	if t <= frames[1].t then
		return frames[1].cfs
	end
	for i = 2, #frames do
		local b = frames[i]
		if b.t >= t then
			local a = frames[i - 1]
			local k = (t - a.t) / math.max(b.t - a.t, 1e-3)
			local out = table.create(#a.cfs)
			for j, cf in a.cfs do
				out[j] = cf:Lerp(b.cfs[j], k)
			end
			return out
		end
	end
	return frames[#frames].cfs
end

local function replay(report: { [string]: any }, after: () -> ())
	local rec = recording
	if not rec or #rec.frames < 3 then
		after()
		return
	end
	stopRecording()
	replaying = true
	local skin = SledItems.skinById[tostring(report.skin)] or SledItems.SKINS[1]
	local fx = report.fx == true
	local events = if type(report.bones) == "table" then report.bones else {}
	local lastT = 0
	for _, e in events do
		lastT = math.max(lastT, tonumber(e.t) or 0)
	end
	local endT = math.clamp(lastT + 1.2, 1.5, rec.frames[#rec.frames].t)
	local speed = math.max(SPEED, endT / MAX_REPLAY)

	-- the X-ray ghost: a blue see-through body with the skeleton inside
	local folder = Instance.new("Folder")
	folder.Name = "XrayReplay"
	local bones: { [number]: BasePart } = {}
	local flesh: { [number]: BasePart } = {}
	for i, p in rec.parts do
		local f = Instance.new("Part")
		f.Anchored = true
		f.CanCollide = false
		f.CanQuery = false
		f.CanTouch = false
		f.CastShadow = false
		f.Size = p.Size
		f.Material = Enum.Material.ForceField
		f.Color = Color3.fromRGB(90, 170, 255)
		f.Parent = folder
		flesh[i] = f
		local b = Instance.new("Part")
		b.Anchored = true
		b.CanCollide = false
		b.CanQuery = false
		b.CanTouch = false
		b.CastShadow = false
		b.Material = Enum.Material.SmoothPlastic
		b.Color = skin.bone
		if rec.ids[i] == "Head" then
			b.Shape = Enum.PartType.Ball
			b.Size = Vector3.one * math.min(p.Size.X, p.Size.Y) * 0.8
		else
			b.Size = Vector3.new(math.max(p.Size.X * 0.3, 0.25), p.Size.Y * 0.9, math.max(p.Size.Z * 0.3, 0.25))
		end
		b.Parent = folder
		bones[i] = b
	end
	folder.Parent = workspace
	local character = player.Character
	if character then
		for _, d in character:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				(d :: any).LocalTransparencyModifier = 1
			end
		end
	end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "XrayTint"
	cc.Brightness = -0.12
	cc.Contrast = 0.25
	cc.Saturation = -0.7
	cc.TintColor = Color3.fromRGB(170, 205, 255)
	cc.Parent = Lighting
	local camera = workspace.CurrentCamera
	local oldType = camera.CameraType
	camera.CameraType = Enum.CameraType.Scriptable
	local confetti: ParticleEmitter? = nil
	if fx then
		local holder = Instance.new("Attachment")
		holder.Parent = workspace.Terrain
		local e = Instance.new("ParticleEmitter")
		e.Rate = 60
		e.Lifetime = NumberRange.new(1.5, 2.5)
		e.Speed = NumberRange.new(12, 22)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Size = NumberSequence.new(0.5)
		e.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 60, 60)),
			ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 220, 60)),
			ColorSequenceKeypoint.new(0.66, Color3.fromRGB(60, 220, 120)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(80, 140, 255)),
		})
		e.Parent = holder
		confetti = e
	end
	local byPart: { [string]: { number } } = {}
	for i, id in rec.ids do
		byPart[id] = byPart[id] or {}
		table.insert(byPart[id], i)
	end
	local shown: { [number]: boolean } = {}
	local skip = Instance.new("TextButton")
	skip.BackgroundTransparency = 1
	skip.Size = UDim2.fromScale(1, 1)
	skip.Text = ""
	skip.Parent = gui
	local title = label(gui, "X-RAY REPLAY", 36, Color3.fromRGB(200, 230, 255))
	title.Position = UDim2.new(0, 0, 0, 16)
	local hint = label(gui, "tap to skip", 20, Color3.fromRGB(200, 220, 240))
	hint.Position = UDim2.new(0, 0, 1, -40)
	local start = os.clock()
	local angle = 0
	local finished = false
	local conn: RBXScriptConnection
	local function finish()
		if finished then
			return
		end
		finished = true
		conn:Disconnect()
		replaying = false
		skip:Destroy()
		title:Destroy()
		hint:Destroy()
		folder:Destroy()
		cc:Destroy()
		if confetti and confetti.Parent then
			(confetti.Parent :: Instance):Destroy()
		end
		camera.CameraType = if oldType == Enum.CameraType.Scriptable then Enum.CameraType.Custom else oldType
		if player.Character then
			for _, d in player.Character:GetDescendants() do
				if d:IsA("BasePart") or d:IsA("Decal") then
					(d :: any).LocalTransparencyModifier = 0
				end
			end
		end
		after()
	end
	skip.Activated:Connect(finish)
	conn = RunService.RenderStepped:Connect(function(dt)
		local rt = (os.clock() - start) * speed
		if rt > endT then
			finish()
			return
		end
		local cfs = cframeAt(rec, rt)
		if not cfs then
			return
		end
		local centre = Vector3.zero
		for i, cf in cfs do
			flesh[i].CFrame = cf
			bones[i].CFrame = cf
			centre += cf.Position
		end
		centre /= #cfs
		for k, e in events do
			if not shown[k] and rt >= (tonumber(e.t) or 0) then
				shown[k] = true
				local part = string.match(tostring(e.id), "^(%w+)/")
				for _, i in byPart[part or ""] or {} do
					local b = bones[i]
					b.Color = Color3.fromRGB(255, 40, 40)
					b.Material = Enum.Material.Neon
					local bb = Instance.new("BillboardGui")
					bb.Size = UDim2.fromOffset(160, 30)
					bb.StudsOffset = Vector3.new(0, 1.5, 0)
					bb.AlwaysOnTop = true
					local t = label(bb, "CRACK! " .. SledBones.label(tostring(e.id)), 30, Color3.fromRGB(255, 90, 90))
					t.TextStrokeTransparency = 0.2
					bb.Parent = b
					task.delay(1.6, function()
						bb:Destroy()
					end)
					break
				end
			end
		end
		if fx then
			local hue = (os.clock() * 0.6) % 1
			for i, b in bones do
				if b.Material ~= Enum.Material.Neon then
					b.Color = Color3.fromHSV((hue + i / 15) % 1, 0.7, 1)
				end
			end
			if confetti and confetti.Parent then
				(confetti.Parent :: Attachment).WorldPosition = centre
			end
		end
		angle += dt * 0.6
		camera.CFrame = CFrame.lookAt(centre + Vector3.new(math.cos(angle) * 12, 5, math.sin(angle) * 12), centre)
	end)
end

local function button(parent: Instance, text: string, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0.48, 0, 1, 0)
	b.BackgroundColor3 = color
	b.Font = FONT
	b.TextScaled = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = text
	b.AutoButtonColor = true
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 12)
	c.Parent = b
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, 8)
	p.PaddingBottom = UDim.new(0, 8)
	p.Parent = b
	b.Parent = parent
	return b
end

function SledAutopsy.closeCard()
	if againConn then
		againConn:Disconnect()
		againConn = nil
	end
	if card then
		card:Destroy()
		card = nil
	end
	SledAutopsy.showHospital(false)
end

local function showCard(report: { [string]: any })
	SledAutopsy.closeCard()
	local f = Instance.new("Frame")
	f.Name = "AutopsyCard"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.new(0.92, 0, 0, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.BackgroundColor3 = Color3.fromRGB(18, 26, 44)
	f.BackgroundTransparency = 0.04
	local max = Instance.new("UISizeConstraint")
	max.MaxSize = Vector2.new(540, 2000)
	max.Parent = f
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 18)
	corner.Parent = f
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(120, 190, 255)
	stroke.Thickness = 3
	stroke.Parent = f
	local pad = Instance.new("UIPadding")
	for _, k in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
		(pad :: any)[k] = UDim.new(0, 12)
	end
	pad.Parent = f
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 4)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = f
	local scale = Instance.new("UIScale")
	local vp = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.clamp(vp.Y / 430, 0.62, 1)
	scale.Parent = f

	local count = tonumber(report.count) or 0
	label(f, "\u{1FA7B} AUTOPSY REPORT", 34, Color3.fromRGB(255, 110, 110))
	label(f, SledConfig.TITLE .. "  \u{00B7}  " .. player.DisplayName, 16, Color3.fromRGB(150, 180, 220), Enum.Font.GothamMedium)
	label(f, string.format("%d BONE%s BROKEN", count, if count == 1 then "" else "S"), 46, Color3.new(1, 1, 1))
	label(f, string.format("of %d  \u{00B7}  impact %d studs/s  \u{00B7}  hit: %s", tonumber(report.total) or SledBones.TOTAL, tonumber(report.impact) or 0, tostring(report.hit or "?")), 18, Color3.fromRGB(170, 190, 220), Enum.Font.GothamMedium)
	label(f, "WORST INJURY: " .. tostring(report.worst or ""), 24, Color3.fromRGB(255, 200, 80))
	label(f, "Cause of death: " .. tostring(report.cause or ""), 38, Color3.fromRGB(220, 230, 255), Enum.Font.GothamBold)
	local names = {}
	if type(report.bones) == "table" then
		for i, e in report.bones do
			if i > 7 then
				table.insert(names, string.format("+%d more", #report.bones - 7))
				break
			end
			table.insert(names, SledBones.label(tostring(e.id)))
		end
	end
	if #names > 0 then
		label(f, table.concat(names, ", "), 30, Color3.fromRGB(255, 140, 140), Enum.Font.GothamMedium)
	end
	local p = if type(report.points) == "table" then report.points else {}
	local parts = { string.format("Bones +%d", tonumber(p.bones) or 0) }
	if (tonumber(p.chain) or 0) > 0 then
		table.insert(parts, string.format("Chain x%d +%d", tonumber(p.chains) or 0, tonumber(p.chain) or 0))
	end
	if (tonumber(p.style) or 0) > 0 then
		table.insert(parts, string.format("Style +%d", tonumber(p.style) or 0))
	end
	label(f, table.concat(parts, "  \u{00B7}  ") .. string.format("  =  %d pts   +%d coins", tonumber(p.total) or 0, tonumber(report.coins) or 0), 24, Color3.fromRGB(140, 255, 170))
	local album = string.format("Album: %d/%d bones", tonumber(report.album) or 0, SledBones.TOTAL)
	if type(report.unlocked) == "table" and #report.unlocked > 0 then
		album ..= "   NEW: " .. table.concat(report.unlocked, ", ") .. " complete!"
	elseif (tonumber(report.newBones) or 0) > 0 then
		album ..= string.format("   (+%d new)", tonumber(report.newBones) or 0)
	end
	label(f, album, 20, Color3.fromRGB(200, 210, 255), Enum.Font.GothamMedium)

	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 52)
	local rl = Instance.new("UIListLayout")
	rl.FillDirection = Enum.FillDirection.Horizontal
	rl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rl.Padding = UDim.new(0.04, 0)
	rl.Parent = row
	row.Parent = f
	local again = button(row, "RIDE AGAIN", Color3.fromRGB(50, 160, 80))
	again.Activated:Connect(function()
		local cb = SledAutopsy.onAgain
		if cb then
			cb()
		end
	end)
	if SledAutopsy.hospitalLive then
		local h = button(row, "\u{1F3E5} HOSPITAL", Color3.fromRGB(200, 60, 70))
		h.Activated:Connect(function()
			local cb = SledAutopsy.onHospital
			if cb then
				cb()
			end
		end)
	end
	local respawnAt = tonumber(report.respawnAt) or 0
	againConn = RunService.Heartbeat:Connect(function()
		local left = math.ceil(respawnAt - workspace:GetServerTimeNow())
		again.Text = if left > 0 then string.format("RIDE AGAIN (%d)", left) else "RIDE AGAIN"
		again.BackgroundColor3 = if left > 0 then Color3.fromRGB(70, 90, 80) else Color3.fromRGB(50, 160, 80)
	end)
	f.Parent = gui
	card = f
	scale.Scale *= 0.85
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = scale.Scale / 0.85 }):Play()
end

function SledAutopsy.report(report: { [string]: any })
	SledAutopsy.showHospital(false)
	replay(report, function()
		if player:GetAttribute("SledMode") == "Crashed" then -- (not when the server already put you back on a sled)
			showCard(report)
		end
	end)
end

function SledAutopsy.isBusy(): boolean
	return replaying or card ~= nil
end

function SledAutopsy.start(parent: ScreenGui)
	gui = Instance.new("ScreenGui")
	gui.Name = "SledAutopsy"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.Parent = parent.Parent
	local h = Instance.new("TextButton")
	h.Name = "Hospital"
	h.AnchorPoint = Vector2.new(1, 0)
	h.Position = UDim2.new(1, -12, 0, 70)
	h.Size = UDim2.fromOffset(190, 46)
	h.BackgroundColor3 = Color3.fromRGB(200, 60, 70)
	h.Font = FONT
	h.TextScaled = true
	h.TextColor3 = Color3.new(1, 1, 1)
	h.Text = "\u{1F3E5} HOSPITAL: ride now"
	h.Visible = false
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 12)
	c.Parent = h
	h.Parent = gui
	h.Activated:Connect(function()
		local cb = SledAutopsy.onHospital
		if cb then
			cb()
		end
	end)
	hospitalButton = h
	player.CharacterAdded:Connect(function()
		stopRecording()
		recording = nil
		SledAutopsy.closeCard()
	end)
end

return SledAutopsy
