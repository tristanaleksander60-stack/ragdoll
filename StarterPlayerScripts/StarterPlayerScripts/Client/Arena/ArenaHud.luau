--!strict
-- RAGDOLL FIGHTS' HUD and controls on this screen (ARENA_SPEC 1, 2, 10, 15-17). Phone first.
--   HUD: HP (10 segments, a lag ghost, a white flash) and stamina bottom-left, the move hints, the rank pill (ROOKIE
--   countdown, then "LV 3 · BRAWLER"), cash top-middle, the FISTS button and the VIEW chip bottom-middle, the left menu
--   (slides out when squared up), toasts top-right, the lesson's big word, and the phone's fight buttons (they slide in
--   from the right when squared up) plus a RUN toggle.
--   Controls: PC LMB/RMB/Space/E/R/Q/1/Shift/V; pad R2/L2/A/B/X/Y/DPad Right/L3/R3; phone buttons. Every press plays
--   the move at once (prediction) and sends one intent; the server decides. A press in the last 150 ms of a move is
--   buffered. Squared up: strafing (the body faces the camera's look), walk 11 / run 18, no jump, an over-the-shoulder
--   camera, the mouse locked on PC; auto-face to the nearest fighter in reach; the phone's lunge step-in.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local T = require(Shared:WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaAnim = require(script.Parent:WaitForChild("ArenaAnim"))
local ArenaFx = require(script.Parent:WaitForChild("ArenaFx"))

local ArenaHud = {}

local player = Players.LocalPlayer
local TOUCH = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local PAD = UserInputService.GamepadEnabled

ArenaHud.ask = function(_kind: string, _arg: any?) end
ArenaHud.prefer = nil :: Model? -- PAYBACK's target (ArenaPayback sets it)
ArenaHud.rival = nil :: Model? -- the accepted SQUARE UP opponent (ArenaSocial sets it; PAYBACK wins over it)
ArenaHud.camRecording = false -- BONE CAM is recording (ArenaBoneCam sets it)
ArenaHud.controlsOpen = true -- the inline key list (H) is open
ArenaHud.onMenu = function(name: string)
	ArenaFx.banner(name .. " SOON", T.BONE, 0.8)
end

local gui: ScreenGui
local hpFill: Frame
local hpGhost: Frame
local stFill: Frame
local rankPill: TextLabel
local cashLabel: TextLabel
local hints: TextLabel
local fistsBtn: TextButton
local viewChip: TextButton
local menu: Frame
local fightPad: Frame
local runBtn: TextButton
local toastList: Frame
local lessonFrame: Frame
local lessonStep: TextLabel
local lessonWord: TextLabel
local lessonGlyph: TextLabel
local lessonProgress: TextLabel
local crosshair: Frame

-- local state (predicted; the server's attributes correct it)
local squared = false
local predictedAt = 0
local blocking = false
local blockPressedAt = 0
local running = false
local firstPerson = false
local busyUntil = 0
local stunUntil = 0
local lastDodge = -10
local combo = 0
local lastPunchEnd = -10
local queued: string? = nil
local stamina = T.STAMINA
local lastServerStamina = T.STAMINA
local spentAt = -10 -- when a press here last showed its stamina cost
local runSent = false -- the run state the server knows
local hp = T.HP
local ghostHp = T.HP
local level = 1
local rank = "ROOKIE"
local lastTargetModel: Model? = nil
local lastPvpModel: Model? = nil -- (the last real player you traded with: first in line for AIM.pvpSticky s)
local lastPvpAt = -1e9
local trackTarget: Model? = nil -- (first-person tracking keeps one target until it is no longer valid)
local boostUntil = 0
local lastTargetAt = 0
local inLesson = false
-- the lesson (patch 1): the step the server told us, its one allowed intent, the coach, first person
local lessonData: { [string]: any }? = nil
local lessonAllow: string? = nil
local lessonCoach: Model? = nil
local aimAtCoachUntil = 0
local normalFov = 70
local ARM_PARTS = { "LeftLowerArm", "LeftHand", "RightLowerArm", "RightHand", "Left Arm", "Right Arm" }

-- May this intent be used now? Outside the lesson: yes. In it: only the step's own (BlockOff always).
local function lessonAllows(kind: string): boolean
	if not inLesson then
		return true
	end
	if kind == "BlockOff" then
		return true
	end
	return lessonAllow == kind
end

-- "pc", "pad" or "phone" from the last input (so a controller or a phone never sees PC keys)
local function device(): string
	local last = UserInputService:GetLastInputType()
	if last == Enum.UserInputType.Touch then
		return "phone"
	elseif string.find(last.Name, "Gamepad") then
		return "pad"
	elseif last == Enum.UserInputType.Keyboard or string.find(last.Name, "Mouse") then
		return "pc"
	end
	return if TOUCH then "phone" elseif PAD and not UserInputService.KeyboardEnabled then "pad" else "pc"
end

------------------------------------------------------------------------------------------------
-- small UI helpers

local function corner(p: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(r, 0)
	c.Parent = p
end

local function stroke(p: Instance, color: Color3, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p
end

local function text(parent: Instance, t: string, size: UDim2, pos: UDim2, color: Color3?, font: Enum.Font?): TextLabel
	local l = Instance.new("TextLabel")
	l.Size = size
	l.Position = pos
	l.BackgroundTransparency = 1
	l.Font = font or Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.1
	l.Text = t
	l.Parent = parent
	return l
end

local function button(parent: Instance, label: string, px: number, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(px, px)
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.BackgroundColor3 = color
	b.BackgroundTransparency = 0.12
	b.AutoButtonColor = false
	b.Text = ""
	b.Parent = parent
	corner(b, 1)
	stroke(b, T.BONE, 3)
	-- the owner's round action button art (fightui 22) over the colour: its rim and gloss, the colour shows through
	local artId = (T.ART :: any).button
	if type(artId) == "number" and artId > 0 then
		local art = Instance.new("ImageLabel")
		art.Name = "Art"
		art.AnchorPoint = Vector2.new(0.5, 0.5)
		art.Position = UDim2.fromScale(0.5, 0.5)
		art.Size = UDim2.fromScale(1.12, 1.12)
		art.BackgroundTransparency = 1
		art.Image = "rbxassetid://" .. artId
		art.ImageTransparency = 0.45
		art.Parent = b
	end
	local l = text(b, label, UDim2.fromScale(0.84, 0.36), UDim2.fromScale(0.08, 0.32), Color3.new(1, 1, 1))
	l.Name = "Label"
	local scale = Instance.new("UIScale")
	scale.Parent = b
	b.MouseButton1Down:Connect(function()
		scale.Scale = 0.92
		b.BackgroundTransparency = 0
	end)
	local function up()
		scale.Scale = 1
		b.BackgroundTransparency = 0.12
	end
	b.MouseButton1Up:Connect(up)
	b.MouseLeave:Connect(up)
	return b
end

------------------------------------------------------------------------------------------------
-- character helpers

local function character(): Model?
	return player.Character
end

local function humanoid(): Humanoid?
	local c = character()
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function rootPart(): BasePart?
	local c = character()
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function isOut(): boolean
	local c = character()
	return c ~= nil and c:GetAttribute("Out") == true
end

local function flatLook(): Vector3
	local cam = workspace.CurrentCamera
	local l = if cam then cam.CFrame.LookVector else Vector3.new(0, 0, -1)
	local f = Vector3.new(l.X, 0, l.Z)
	return if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
end

local function fighters(): { Model }
	local out = {}
	for _, p in Players:GetPlayers() do
		if p ~= player and p.Character then
			table.insert(out, p.Character)
		end
	end
	local bots = workspace:FindFirstChild("ArenaBots")
	if bots then
		for _, b in bots:GetChildren() do
			if b:IsA("Model") then
				table.insert(out, b)
			end
		end
	end
	return out
end

-- AIM ASSIST (owner 1 Dec late; the one targeting path, ArenaTuning.AIM): the fighter an attack turns toward. Only
-- valid fighters (not OUT, not recording, not yourself), within this device's range and arc of where you look, with a
-- clear line (no wall between), ranked by how straight you face them (then distance). PAYBACK's target, the accepted
-- SQUARE UP rival and the last one you traded with (AIM.sticky s) come first while they are valid.
local aimRay = RaycastParams.new()
aimRay.FilterType = Enum.RaycastFilterType.Exclude

local function aimTune(): (number, number)
	local d = device()
	local a = T.AIM :: any
	return a.range[d] or a.range.pc, a.arc[d] or a.arc.pc
end

local function lineClear(from: Vector3, to: Vector3, target: Model): boolean
	local skip: { Instance } = { target }
	local me = character()
	if me then
		table.insert(skip, me)
	end
	local bots = workspace:FindFirstChild("ArenaBots")
	if bots then
		table.insert(skip, bots)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	aimRay.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(from, to - from, aimRay)
	return hit == nil
end

-- Is `m` a fighter you may aim at now? Returns its flat direction, distance and the facing (dot) if so.
local function aimable(m: Model?, root: BasePart, look: Vector3, range: number, cosArc: number): (Vector3?, number, number)
	if not m or not m.Parent or m == character() then
		return nil, 0, 0
	end
	if m:GetAttribute("Fighter") ~= true or m:GetAttribute("Out") == true or m:GetAttribute("Recording") == true then
		return nil, 0, 0
	end
	local r = m:FindFirstChild("HumanoidRootPart") -- lihfolk-ignore: findfirstchild-chain (checked next)
	if not r or not r:IsA("BasePart") then
		return nil, 0, 0
	end
	local to = r.Position - root.Position
	local flat = Vector3.new(to.X, 0, to.Z)
	local d = flat.Magnitude
	if d < 0.01 or d > range or math.abs(to.Y) > 6 then
		return nil, 0, 0
	end
	local dir = flat / d
	local dot = dir:Dot(look)
	if dot < cosArc and d > 2.5 then
		return nil, 0, 0
	end
	if not lineClear(root.Position + Vector3.new(0, 1, 0), r.Position + Vector3.new(0, 1, 0), m) then
		return nil, 0, 0
	end
	return dir, d, dot
end

local function autoTarget(): Model?
	local root = rootPart()
	if not root then
		return nil
	end
	local range, arc = aimTune()
	local cosArc = math.cos(math.rad(arc))
	-- (a phone has no camera aim while fighting: its body's facing counts)
	local look = if device() == "phone" then Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit else flatLook()
	-- your PvP opponent, PAYBACK's target, the SQUARE UP rival, then the one you were just trading with
	local recent = if lastTargetModel and os.clock() - lastTargetAt < (T.AIM :: any).sticky then lastTargetModel else nil
	local pvp = if lastPvpModel and os.clock() - lastPvpAt < (T.AIM :: any).pvpSticky then lastPvpModel else nil
	for _, pref in { pvp, ArenaHud.prefer, ArenaHud.rival, recent } do
		if pref and aimable(pref, root, look, range, cosArc) then
			return pref
		end
	end
	-- the one you face most squarely (distance breaks near-ties)
	local best, bestScore = nil, -math.huge
	for _, m in fighters() do
		local dir, d, dot = aimable(m, root, look, range, cosArc)
		if dir then
			local score = dot * 2 - d / range
			if score > bestScore then
				best, bestScore = m, score
			end
		end
	end
	return best
end

-- The attack's direction: from where you look toward the target, but turned at most AIM.turn degrees this press, so
-- a slight miss is corrected and a target behind you is never snapped to.
local function assistedAim(look: Vector3, target: Model?, root: BasePart): Vector3
	local r = target and target:FindFirstChild("HumanoidRootPart") -- lihfolk-ignore: findfirstchild-chain (checked next)
	if not r or not r:IsA("BasePart") then
		return look
	end
	local to = r.Position - root.Position
	local flat = Vector3.new(to.X, 0, to.Z)
	if flat.Magnitude < 0.05 then
		return look
	end
	local want = flat.Unit
	local angle = math.acos(math.clamp(look:Dot(want), -1, 1))
	local maxTurn = math.rad((T.AIM :: any).turn[device()] or (T.AIM :: any).turn.pc)
	if angle <= maxTurn then
		return want
	end
	-- rotate `look` toward `want` by maxTurn about the up axis
	local sign = if look:Cross(want).Y >= 0 then 1 else -1
	return (CFrame.Angles(0, sign * maxTurn, 0) * look).Unit
end

local function nearOutBody(): boolean
	local root = rootPart()
	if not root then
		return false
	end
	for _, m in fighters() do
		local r = m:FindFirstChild("HumanoidRootPart") :: BasePart? -- lihfolk-ignore: findfirstchild-chain (a cast; r is checked next)
		if r and m:GetAttribute("Out") == true and (r.Position - root.Position).Magnitude <= T.MOVES.Stomp.range + 1 then
			return true
		end
	end
	return false
end

------------------------------------------------------------------------------------------------
-- squared up / relaxed (predicted, corrected by the body's attribute)

local fistArt = type((T.ART :: any).fist) == "number" and (T.ART :: any).fist > 0 -- fightui 28 on the FISTS button
-- the left menu's place shown and hidden (squared up); the phone layout moves it (ArenaHud.build)
local MENU_IN = UDim2.new(0.02, 0, 0.3, 0)
local MENU_OUT = UDim2.new(0, -170, 0.3, 0)
-- the inline key list (H CONTROLS); set in ArenaHud.build, redrawn when the fists or the view change
local renderControls: () -> () = function() end

local function setSquaredLocal(on: boolean)
	squared = on
	predictedAt = os.clock()
	ArenaAnim.localSquared = on
	if not on then
		blocking = false
		ArenaAnim.localBlocking = false
	end
	-- the left menu slides out, the phone's fight buttons slide in
	TweenService:Create(menu, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = if on then MENU_OUT else MENU_IN }):Play()
	if fightPad then
		fightPad.Visible = true
		TweenService:Create(fightPad, TweenInfo.new(0.2, Enum.EasingStyle.Quad), { Position = if on then UDim2.new(1, 0, 1, 0) else UDim2.new(1, 380, 1, 0) }):Play()
	end
	local l = fistsBtn:FindFirstChild("Label") :: TextLabel?
	if l then
		l.Text = if fistArt then (if on then "UP" else "DOWN") elseif on then "\u{270A} UP" else "\u{270B} DOWN"
	end
	fistsBtn.BackgroundColor3 = if on then T.RED else Color3.fromRGB(60, 64, 74)
	renderControls()
end

------------------------------------------------------------------------------------------------
-- moves

local function moveFor(kind: string): string
	if kind == "Punch" then
		if nearOutBody() then
			return "Stomp"
		end
		local t = os.clock()
		combo = if t - lastPunchEnd <= T.COMBO_WINDOW then (combo % 3) + 1 else 1
		return "Punch" .. combo
	end
	return kind
end

local dash: (dir: Vector3, speed: number, seconds: number, up: number?) -> ()
------------------------------------------------------------------------------------------------
-- COOLDOWNS ON THE BUTTONS (2 Dec): each combat button gets a dark veil that drains from the bottom up over that
-- move's own lockout (ArenaTuning: a move's cd, or its startup + active + recovery; DODGE_COOLDOWN for DODGE), no
-- numbers. It starts on the press the screen accepts (the same checks the server makes), is moved by half the ping
-- to the server's clock, and is dropped if the server never confirms the move (no "Swing"/"Dodge" back in 0.6 s).
local cdVeils: { [string]: { Frame } } = {}
local cooling: { [string]: { a: number, b: number, sent: number, ok: boolean } } = {}

local function cdFor(kind: string, move: string?): number
	if kind == "Dodge" then
		return T.DODGE_COOLDOWN
	end
	local m = (T.MOVES :: any)[move or kind] or (T.MOVES :: any)[kind]
	if not m then
		return 0
	end
	return math.max(m.cd or 0, m.startup + m.active + m.recovery)
end

local function cdVeil(b: GuiObject, kind: string)
	local v = Instance.new("Frame")
	v.Name = "Cooldown"
	v.Size = UDim2.fromScale(1, 1)
	v.BackgroundColor3 = Color3.new(0, 0, 0)
	v.BackgroundTransparency = 0
	v.BorderSizePixel = 0
	v.ZIndex = b.ZIndex + 3
	v.Visible = false
	v.Active = false
	v.Parent = b
	corner(v, 1)
	local g = Instance.new("UIGradient")
	g.Rotation = 90 -- (top to bottom)
	g.Parent = v
	cdVeils[kind] = cdVeils[kind] or {}
	table.insert(cdVeils[kind], v)
end

local function cdStart(kind: string, move: string?)
	local dur = cdFor(kind, move)
	if dur <= 0.05 or not next(cdVeils) then
		return
	end
	local ping = 0
	pcall(function()
		ping = (Players.LocalPlayer :: any):GetNetworkPing()
	end)
	local t = os.clock()
	cooling[kind] = { a = t, b = t + dur + math.clamp(ping, 0, 0.3) * 0.5, sent = t, ok = false }
end

-- the server's word (ArenaClient's Swing/Dodge for your own body)
function ArenaHud.moveConfirmed(move: string)
	local kind = if string.sub(move, 1, 5) == "Punch" or move == "Stomp" then "Punch" else move
	local c = cooling[kind]
	if c then
		c.ok = true
	end
end

local function cdTick()
	local t = os.clock()
	for kind, veils in cdVeils do
		local c = cooling[kind]
		local rem = 0
		if c then
			if not c.ok and t - c.sent > 0.6 then
				cooling[kind] = nil -- (refused by the server: the button was never really locked)
			elseif t < c.b then
				rem = (c.b - t) / math.max(0.01, c.b - c.a)
			else
				cooling[kind] = nil
			end
		end
		for _, v in veils do
			if rem <= 0.001 then
				v.Visible = false
			else
				v.Visible = true
				local g = v:FindFirstChildOfClass("UIGradient")
				if g then
					-- dark (0.45) over the top `rem` of the button, clear under it: the veil sinks as it cools
					local e = math.clamp(rem, 0.002, 0.998)
					g.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.45),
						NumberSequenceKeypoint.new(e - 0.001, 0.45),
						NumberSequenceKeypoint.new(e, 1),
						NumberSequenceKeypoint.new(1, 1),
					})
				end
			end
		end
	end
end

local moveCds: { [string]: number } = {}

local function doAttack(kind: string)
	local c = character()
	local root = rootPart()
	-- (BONE CAM: a recorder cannot attack; the server refuses it too)
	if not c or not root or isOut() or os.clock() < stunUntil or not lessonAllows(kind) or ArenaHud.camRecording then
		return
	end
	local t = os.clock()
	if blocking then
		return
	end
	if t < busyUntil then
		if busyUntil - t <= T.INPUT_BUFFER then
			queued = kind
		end
		return
	end
	local need = (T.MOVES :: any)[kind] and (T.MOVES :: any)[kind].stamina or 0
	if need > 0 and stamina < need then
		ArenaFx.pop(root.Position + Vector3.new(0, 3, 0), "TIRED", T.CYAN, 0.7)
		return
	end
	-- a move's own cooldown (phase 2: HEAVY, GRAB, DROP KICK, TAUNT), predicted here, decided on the server
	local cd = (T.MOVES :: any)[kind] and (T.MOVES :: any)[kind].cd
	if cd then
		if (moveCds[kind] or 0) > t then
			return
		end
		moveCds[kind] = t + cd
	end
	if not squared then
		setSquaredLocal(true)
	end
	local move = moveFor(kind)
	local m = T.MOVES[move]
	busyUntil = t + m.startup + m.active + m.recovery
	cdStart(kind, move)
	boostUntil = os.clock() + (T.AIM :: any).boostTime
	if kind == "Punch" and move ~= "Stomp" then
		lastPunchEnd = busyUntil
	end
	stamina = math.max(0, stamina - m.stamina)
	spentAt = os.clock()
	-- AIM ASSIST: a gentle turn toward the target (at most AIM.turn degrees, smoothed over AIM.smooth s), then the
	-- phone's lunge
	local look = if device() == "phone" then Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit else flatLook()
	local target = autoTarget()
	local aim = assistedAim(look, target, root)
	if target then
		lastTargetModel = target
		lastTargetAt = os.clock()
		local from = root.CFrame
		local goal = CFrame.lookAt(root.Position, root.Position + aim)
		local t0 = os.clock()
		local smooth = (T.AIM :: any).smooth
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function()
			local k = math.clamp((os.clock() - t0) / smooth, 0, 1)
			if not root.Parent then
				conn:Disconnect()
				return
			end
			local turned = from:Lerp(goal, 1 - (1 - k) * (1 - k))
			root.CFrame = CFrame.new(root.Position) * (turned - turned.Position)
			if k >= 1 then
				conn:Disconnect()
			end
		end)
		local tr = target:FindFirstChild("HumanoidRootPart") :: BasePart? -- lihfolk-ignore: findfirstchild-chain (a cast; checked next)
		if tr and TOUCH and kind == "Punch" then
			local flat = Vector3.new(tr.Position.X - root.Position.X, 0, tr.Position.Z - root.Position.Z)
			if flat.Magnitude > 5.5 and flat.Magnitude <= 8 then
				root.AssemblyLinearVelocity = aim * 25 + Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
			end
		end
	end
	ArenaAnim.play(c, move)
	local big = kind == "Kick" or kind == "Slam" or kind == "Heavy" or kind == "DropKick" or kind == "Grab"
	if kind ~= "Taunt" then
		ArenaFx.sound("whoosh", root, 0.35, if big then 0.8 else 1.1)
	end
	if PAD or TOUCH then
		ArenaFx.haptic(if big then 0.6 else 0.25, if big then 120 else 60)
	end
	-- DROP KICK: the body flies forward on this screen (the server checks the reach as for every move)
	local lunge = (T.MOVES :: any)[kind] and (T.MOVES :: any)[kind].lunge
	if lunge then
		task.delay(0.12, dash, aim, lunge, 0.22, 8)
	end
	ArenaHud.ask(kind, aim)
end

function dash(dir: Vector3, speed: number, seconds: number, up: number?)
	local root = rootPart()
	if not root then
		return
	end
	local a = Instance.new("Attachment")
	a.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = a
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	lv.PrimaryTangentAxis = Vector3.new(1, 0, 0)
	lv.SecondaryTangentAxis = Vector3.new(0, 0, 1)
	lv.PlaneVelocity = Vector2.new(dir.X * speed, dir.Z * speed)
	lv.MaxForce = 1e5
	lv.Parent = root
	if up and up > 0 then
		root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, up, root.AssemblyLinearVelocity.Z)
	end
	task.delay(seconds, function()
		lv:Destroy()
		a:Destroy()
	end)
end

local function doDodge()
	local h = humanoid()
	local root = rootPart()
	local c = character()
	if not h or not root or not c or isOut() or os.clock() < stunUntil or not lessonAllows("Dodge") or ArenaHud.camRecording then
		return
	end
	local t = os.clock()
	if t - lastDodge < T.DODGE_COOLDOWN or stamina < T.DODGE_COST then
		return
	end
	lastDodge = t
	cdStart("Dodge")
	stamina -= T.DODGE_COST
	spentAt = os.clock()
	if not squared then
		setSquaredLocal(true)
	end
	-- the DUCK (owner 1 Dec late): the body drops where it stands; only a held stick adds a small shuffle that way,
	-- never the old 12-stud launch backwards
	local dir = h.MoveDirection
	dir = Vector3.new(dir.X, 0, dir.Z)
	if dir.Magnitude >= 0.1 and T.DODGE_DIST > 0 then
		dir = dir.Unit
		dash(dir, T.DODGE_DIST / T.DODGE_TIME, T.DODGE_TIME)
	else
		dir = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		dir = if dir.Magnitude > 0.01 then dir.Unit else Vector3.new(0, 0, -1)
		-- (stand still: no sliding on into the opponent)
		root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
	end
	ArenaAnim.play(c, "Dodge")
	ArenaFx.sound("whoosh", root, 0.3, 1.3)
	ArenaHud.ask("Dodge", dir)
end

local function setBlock(on: boolean)
	if on then
		if isOut() or not lessonAllows("BlockOn") or ArenaHud.camRecording then
			return
		end
		if not squared then
			setSquaredLocal(true)
		end
		blocking = true
		blockPressedAt = os.clock()
		ArenaAnim.localBlocking = true
		ArenaHud.ask("BlockOn", nil)
	else
		-- a phone tap still blocks TAP_BLOCK s (phones parry by tap)
		local held = os.clock() - blockPressedAt
		local function release()
			blocking = false
			ArenaAnim.localBlocking = false
			ArenaHud.ask("BlockOff", nil)
		end
		if held < T.TAP_BLOCK then
			task.delay(T.TAP_BLOCK - held, function()
				if os.clock() - blockPressedAt >= T.TAP_BLOCK - 0.01 then
					release()
				end
			end)
		else
			release()
		end
	end
end

local function toggleFists()
	-- (in the lesson: only FISTS UP in step 1, never down)
	if isOut() or (inLesson and (not lessonAllows("Fists") or squared)) then
		return
	end
	setSquaredLocal(not squared)
	ArenaHud.ask("Fists", nil)
end

local function toggleView()
	if inLesson then
		return -- the lesson stays in first person
	end
	firstPerson = not firstPerson
	player.CameraMinZoomDistance = 0.5
	player.CameraMaxZoomDistance = if firstPerson then 0.5 else 22
	if not firstPerson then
		task.defer(function()
			player.CameraMinZoomDistance = 10
			task.wait(0.1)
			player.CameraMinZoomDistance = 0.5
		end)
	end
	local l = viewChip:FindFirstChild("Label") :: TextLabel? -- lihfolk-ignore: findfirstchild-chain (a cast; l is checked next)
	if l then
		l.Text = if firstPerson then "1ST" else "3RD"
	end
	renderControls()
end

------------------------------------------------------------------------------------------------
-- input bindings

local function bind()
	local function act(name: string, fn: (Enum.UserInputState) -> Enum.ContextActionResult?, ...: any)
		ContextActionService:BindActionAtPriority("Arena" .. name, function(_n, state, _input)
			return fn(state) or Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, ...)
	end
	act("Punch", function(s)
		if s == Enum.UserInputState.Begin then
			doAttack("Punch")
		end
		return nil
	end, Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonR2)
	act("Block", function(s)
		if s == Enum.UserInputState.Begin then
			setBlock(true)
		elseif s == Enum.UserInputState.End or s == Enum.UserInputState.Cancel then
			setBlock(false)
		end
		return nil
	end, Enum.UserInputType.MouseButton2, Enum.KeyCode.ButtonL2)
	act("Dodge", function(s)
		if not squared then
			return Enum.ContextActionResult.Pass -- (relaxed: Space and A jump as normal)
		end
		if s == Enum.UserInputState.Begin then
			doDodge()
		end
		return nil
	end, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
	act("Kick", function(s)
		if s == Enum.UserInputState.Begin then
			doAttack("Kick")
		end
		return nil
	end, Enum.KeyCode.E, Enum.KeyCode.ButtonB)
	act("Elbow", function(s)
		if s == Enum.UserInputState.Begin then
			doAttack("Elbow")
		end
		return nil
	end, Enum.KeyCode.R, Enum.KeyCode.ButtonX)
	act("Slam", function(s)
		if s == Enum.UserInputState.Begin then
			doAttack("Slam")
		end
		return nil
	end, Enum.KeyCode.Q, Enum.KeyCode.ButtonY)
	act("Fists", function(s)
		if s == Enum.UserInputState.Begin then
			toggleFists()
		end
		return nil
	end, Enum.KeyCode.One, Enum.KeyCode.DPadRight)
	act("Run", function(s)
		if inLesson then
			running = false
			return nil
		end
		if s == Enum.UserInputState.Begin then
			running = if PAD and not UserInputService.KeyboardEnabled then not running else true
		elseif s == Enum.UserInputState.End and UserInputService.KeyboardEnabled then
			running = false
		end
		return nil
	end, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3)
	act("View", function(s)
		if s == Enum.UserInputState.Begin then
			toggleView()
		end
		return nil
	end, Enum.KeyCode.V, Enum.KeyCode.ButtonR3)
	-- phase 2: the advanced moves (PC G/X/F/T; pad R1/L1/DPad Left/DPad Down; the phone's MORE panel)
	for _, mv in { { "Heavy", Enum.KeyCode.G, Enum.KeyCode.ButtonR1 }, { "Grab", Enum.KeyCode.X, Enum.KeyCode.ButtonL1 }, { "DropKick", Enum.KeyCode.F, Enum.KeyCode.DPadLeft }, { "Taunt", Enum.KeyCode.T, Enum.KeyCode.DPadDown } } do
		act(mv[1] :: string, function(s)
			if s == Enum.UserInputState.Begin then
				doAttack(mv[1] :: string)
			end
			return nil
		end, mv[2], mv[3])
	end
	act("Party", function(s)
		if s == Enum.UserInputState.Begin and not inLesson then
			ArenaHud.onMenu("PARTY")
		end
		return nil
	end, Enum.KeyCode.P)
	-- H folds the inline key list open/shut (no window: owner 1 Dec, the SQUARE UP reference)
	act("Controls", function(s)
		if s == Enum.UserInputState.Begin and not inLesson then
			ArenaHud.controlsOpen = not ArenaHud.controlsOpen
			renderControls()
		end
		return nil
	end, Enum.KeyCode.H) -- (not the pad's Select: Roblox uses it to move through menus such as FIGHTERS)
	-- K hides the whole HUD (BONE CAM's own K wins while recording)
	act("HideUI", function(s)
		if ArenaHud.camRecording or inLesson then
			return Enum.ContextActionResult.Pass
		end
		if s == Enum.UserInputState.Begin then
			gui.Enabled = not gui.Enabled
		end
		return nil
	end, Enum.KeyCode.K)
end

------------------------------------------------------------------------------------------------
-- the HUD

local function bar(y: number, h: number, color: Color3): (Frame, Frame, Frame)
	local back = Instance.new("Frame")
	back.Position = UDim2.fromScale(0.04, y)
	back.Size = UDim2.fromScale(0.28, h)
	back.BackgroundColor3 = T.INK
	back.BackgroundTransparency = 0.2
	back.BorderSizePixel = 0
	back.Parent = gui
	corner(back, 0.3)
	stroke(back, Color3.new(0, 0, 0), 2)
	local ghost = Instance.new("Frame")
	ghost.Size = UDim2.fromScale(1, 1)
	ghost.BackgroundColor3 = Color3.new(1, 1, 1)
	ghost.BorderSizePixel = 0
	ghost.Parent = back
	corner(ghost, 0.3)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = back
	corner(fill, 0.3)
	for i = 1, 9 do
		local sep = Instance.new("Frame")
		sep.Size = UDim2.new(0, 2, 1, 0)
		sep.Position = UDim2.fromScale(i / 10, 0)
		sep.BackgroundColor3 = T.INK
		sep.BorderSizePixel = 0
		sep.ZIndex = 3
		sep.Parent = back
	end
	return back, fill, ghost
end

local function buildMenu()
	menu = Instance.new("Frame")
	menu.Name = "Menu"
	menu.Position = UDim2.new(0.02, 0, 0.3, 0)
	-- (2 Dec UI repair) two columns, three rows, every button the same size, corner and outline; the rows leave a
	-- 20 px gap so DAILY's READY badge sits above its button, never on it (ArenaMenus chipTick)
	menu.Size = UDim2.fromOffset(2 * 68 + 8, 3 * 68 + 2 * 20)
	menu.BackgroundTransparency = 1
	menu.Parent = gui
	local list = Instance.new("UIGridLayout")
	list.CellSize = UDim2.fromOffset(68, 68)
	list.CellPadding = UDim2.fromOffset(8, 20)
	list.FillDirectionMaxCells = 2
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = menu
	-- (phase 12: the owner's fightui icons when uploaded (ArenaTuning.ART), the emoji otherwise; SETTINGS at the end)
	for i, item in { { "SHOP", "\u{1F4B5}", "shop" }, { "BAG", "\u{1F392}", "bag" }, { "DAILY", "\u{1F381}", "daily" }, { "PARTY", "\u{1F465}", "party" }, { "THE PIT", "\u{1F94A}", "pit" }, { "SETTINGS", "\u{2699}", "settings" } } do
		local b = Instance.new("TextButton")
		b.Name = item[1]
		b.LayoutOrder = i
		b.Size = UDim2.fromOffset(68, 68)
		b.BackgroundColor3 = T.INK
		b.BackgroundTransparency = 0.15
		b.AutoButtonColor = true
		b.Text = ""
		b.Parent = menu
		corner(b, 0.22)
		stroke(b, T.BONE, 2)
		local id = (T.ART :: any)[item[3]]
		if type(id) == "number" and id > 0 then
			local img = Instance.new("ImageLabel")
			img.Size = UDim2.fromScale(0.56, 0.5)
			img.Position = UDim2.fromScale(0.22, 0.1)
			img.BackgroundTransparency = 1
			img.ScaleType = Enum.ScaleType.Fit
			img.Image = "rbxassetid://" .. id
			img.Parent = b
		else
			text(b, item[2], UDim2.fromScale(0.56, 0.5), UDim2.fromScale(0.22, 0.1))
		end
		-- (every button has its label, SETTINGS too, in the same place)
		text(b, item[1], UDim2.fromScale(0.86, 0.22), UDim2.fromScale(0.07, 0.68), T.BONE)
		local press = Instance.new("UIScale")
		press.Parent = b
		b.MouseButton1Down:Connect(function()
			press.Scale = 0.93
		end)
		b.MouseButton1Up:Connect(function()
			press.Scale = 1
		end)
		b.MouseLeave:Connect(function()
			press.Scale = 1
		end)
		b.Activated:Connect(function()
			ArenaFx.sound("click", nil, 0.4)
			ArenaHud.onMenu(item[1])
		end)
	end
end

local function buildFightPad()
	fightPad = Instance.new("Frame")
	fightPad.Name = "FightPad"
	fightPad.AnchorPoint = Vector2.new(1, 1)
	fightPad.Position = UDim2.new(1, 380, 1, 0)
	-- (2 Dec UI repair: the buttons were spread over the corner and touched the screen's edges) one compact arc
	-- round PUNCH for the right thumb, every button at least ~20 px inside the pad; MORE just above the arc and its
	-- panel (HEAVY, GRAB, DROP KICK, TAUNT) in the pad's free top-left corner
	fightPad.Size = UDim2.fromOffset(360, 336)
	fightPad.BackgroundTransparency = 1
	fightPad.Parent = gui
	local scale = Instance.new("UIScale")
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(800, 400)
	scale.Scale = if math.min(vp.X, vp.Y) > 700 then 1.15 else 1
	scale.Parent = fightPad
	-- PUNCH's centre 120 px from the right edge and 122 from the bottom (inside the 360 x 336 pad)
	local cx, cy = 240, 214
	local R = 108
	local function place(b: TextButton, deg: number, r: number?)
		local a = math.rad(deg)
		b.Position = UDim2.fromOffset(cx + math.cos(a) * (r or R), cy - math.sin(a) * (r or R))
	end
	local punch = button(fightPad, "PUNCH", if math.min(vp.X, vp.Y) > 700 then 124 else 116, T.RED)
	punch.Position = UDim2.fromOffset(cx, cy)
	cdVeil(punch, "Punch")
	punch.MouseButton1Down:Connect(function()
		doAttack("Punch")
	end)
	local KIND = { DODGE = "Dodge", SLAM = "Slam", ELBOW = "Elbow", KICK = "Kick" }
	local function small(label: string, deg: number, color: Color3): TextButton
		local b = button(fightPad, label, 68, color)
		place(b, deg)
		if KIND[label] then
			cdVeil(b, KIND[label])
		end
		return b
	end
	small("DODGE", 55, Color3.fromRGB(40, 150, 140)).MouseButton1Down:Connect(function()
		doDodge()
	end)
	small("SLAM", 95, Color3.fromRGB(150, 90, 30)).MouseButton1Down:Connect(function()
		doAttack("Slam")
	end)
	small("ELBOW", 135, Color3.fromRGB(70, 74, 86)).MouseButton1Down:Connect(function()
		doAttack("Elbow")
	end)
	small("KICK", 175, Color3.fromRGB(70, 74, 86)).MouseButton1Down:Connect(function()
		doAttack("Kick")
	end)
	local blockB = small("BLOCK", 215, Color3.fromRGB(40, 110, 170))
	blockB.MouseButton1Down:Connect(function()
		setBlock(true)
	end)
	blockB.MouseButton1Up:Connect(function()
		setBlock(false)
	end)
	blockB.MouseLeave:Connect(function()
		if blocking then
			setBlock(false)
		end
	end)
	local more = Instance.new("Frame")
	more.Name = "More"
	more.BackgroundTransparency = 1
	more.Size = UDim2.fromOffset(124, 124)
	more.Position = UDim2.fromOffset(4, 4)
	more.Visible = false
	more.Parent = fightPad
	for i, mv in { { "HEAVY", "Heavy", Color3.fromRGB(160, 60, 60) }, { "GRAB", "Grab", Color3.fromRGB(150, 90, 30) }, { "DROP KICK", "DropKick", Color3.fromRGB(70, 74, 86) }, { "TAUNT", "Taunt", Color3.fromRGB(110, 90, 30) } } do
		local b = button(more, mv[1] :: string, 56, mv[3] :: Color3)
		b.Position = UDim2.fromOffset(((i - 1) % 2) * 62 + 31, math.floor((i - 1) / 2) * 62 + 31)
		cdVeil(b, mv[2] :: string)
		b.MouseButton1Down:Connect(function()
			doAttack(mv[2] :: string)
		end)
	end
	local moreBtn = button(fightPad, "MORE", 56, Color3.fromRGB(50, 54, 64))
	place(moreBtn, 75, 182)
	moreBtn.Activated:Connect(function()
		more.Visible = not more.Visible
		local l = moreBtn:FindFirstChild("Label") :: TextLabel? -- lihfolk-ignore: findfirstchild-chain (a cast; l is checked next)
		if l then
			l.Text = if more.Visible then "LESS" else "MORE"
		end
	end)
	runBtn = button(gui, "RUN", 70, Color3.fromRGB(70, 74, 86))
	runBtn.Position = UDim2.new(0, 230, 1, -250)
	runBtn.Activated:Connect(function()
		running = not running
		runBtn.BackgroundColor3 = if running then T.CYAN else Color3.fromRGB(70, 74, 86)
	end)
end

local function buildLesson()
	lessonFrame = Instance.new("Frame")
	lessonFrame.Name = "Lesson"
	lessonFrame.AnchorPoint = Vector2.new(0.5, 0)
	-- (high and compact, so COACH BONES' head below it stays clear: Phase 1)
	lessonFrame.Position = UDim2.fromScale(0.5, 0.025)
	lessonFrame.Size = UDim2.fromScale(0.42, 0.16)
	lessonFrame.BackgroundTransparency = 1
	lessonFrame.Visible = false
	lessonFrame.Parent = gui
	-- one hierarchy: COACH BONES 4/8, the action, the one input, then (if any) PUNCH 1/3
	local step = text(lessonFrame, "", UDim2.fromScale(1, 0.15), UDim2.fromScale(0, 0), T.GOLD)
	step.Name = "Step"
	local word = text(lessonFrame, "", UDim2.fromScale(1, 0.42), UDim2.fromScale(0, 0.15), Color3.new(1, 1, 1))
	word.Name = "Word"
	local glyph = text(lessonFrame, "", UDim2.fromScale(0.6, 0.2), UDim2.fromScale(0.2, 0.6), T.INK)
	glyph.Name = "Glyph"
	local progress = text(lessonFrame, "", UDim2.fromScale(1, 0.14), UDim2.fromScale(0, 0.84), T.BONE)
	progress.Name = "Progress"
	lessonStep, lessonWord, lessonGlyph, lessonProgress = step, word, glyph, progress
	glyph.BackgroundColor3 = T.BONE
	glyph.BackgroundTransparency = 0
	glyph.TextStrokeTransparency = 1
	corner(glyph, 0.3)
	local skip = Instance.new("TextButton")
	skip.Name = "Skip"
	skip.AnchorPoint = Vector2.new(1, 0)
	skip.Position = UDim2.new(1, -16, 0, 70)
	skip.Size = UDim2.fromOffset(110, 44)
	skip.BackgroundColor3 = T.INK
	skip.TextColor3 = Color3.new(1, 1, 1)
	skip.Font = Enum.Font.FredokaOne
	skip.TextScaled = true
	skip.Text = "SKIP \u{23ED}"
	skip.Visible = false
	skip.Parent = gui
	corner(skip, 0.3)
	stroke(skip, T.BONE, 2)
	skip.Activated:Connect(function()
		ArenaHud.ask("Skip", nil)
		skip.Visible = false
	end)
end

------------------------------------------------------------------------------------------------
-- H CONTROLS (reference: SQUARE UP screenshots 3 and 4): the keyboard keys as key caps in compact rows above the HP
-- bar; H folds them down to one "[H] CONTROLS" line. Inline, never a window. Keyboard only (a pad keeps its one hint
-- line, a phone has its buttons). Scales with the screen width.

local controlsPanel: Frame? = nil

local function keyRow(parent: Instance, order: number): Frame
	local row = Instance.new("Frame")
	row.Name = "Row" .. order
	row.LayoutOrder = order
	row.BackgroundTransparency = 1
	row.AutomaticSize = Enum.AutomaticSize.XY
	row.Size = UDim2.new()
	row.Parent = parent
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.VerticalAlignment = Enum.VerticalAlignment.Center
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, 14)
	l.Parent = row
	return row
end

local function keyItem(row: Instance, order: number, key: string, what: string)
	local item = Instance.new("Frame")
	item.LayoutOrder = order
	item.BackgroundTransparency = 1
	item.AutomaticSize = Enum.AutomaticSize.XY
	item.Size = UDim2.new()
	item.Parent = row
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.VerticalAlignment = Enum.VerticalAlignment.Center
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, 6)
	l.Parent = item
	local cap = Instance.new("TextLabel")
	cap.LayoutOrder = 1
	cap.AutomaticSize = Enum.AutomaticSize.X
	cap.Size = UDim2.fromOffset(24, 24)
	cap.BackgroundColor3 = T.BONE
	cap.TextColor3 = T.INK
	cap.Font = Enum.Font.FredokaOne
	cap.TextSize = 15
	cap.Text = key
	cap.Parent = item
	corner(cap, 0.2)
	stroke(cap, T.INK, 2)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = cap
	local word = Instance.new("TextLabel")
	word.LayoutOrder = 2
	word.AutomaticSize = Enum.AutomaticSize.X
	word.Size = UDim2.fromOffset(0, 24)
	word.BackgroundTransparency = 1
	word.TextColor3 = Color3.new(1, 1, 1)
	word.TextStrokeColor3 = T.INK
	word.TextStrokeTransparency = 0
	word.Font = Enum.Font.FredokaOne
	word.TextSize = 17
	word.Text = what
	word.Parent = item
end

function renderControls()
	local p = controlsPanel
	if not p then
		return
	end
	for _, c in p:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	p.Visible = not inLesson and not TOUCH and UserInputService.KeyboardEnabled
	if not ArenaHud.controlsOpen then
		keyItem(keyRow(p, 1), 1, "H", "CONTROLS")
		return
	end
	local rows = {
		{ { "1", if squared then "FISTS AWAY" else "FISTS UP" }, { "V", if firstPerson then "THIRD PERSON" else "FIRST PERSON" }, { "G", "HEAVY" }, { "J", "BONE CAM" }, { "K", "HIDE UI" }, { "H", "CONTROLS" } },
		{ { "LMB", "PUNCH" }, { "RMB", "BLOCK / TAP PARRY" }, { "SPACE", "DODGE" }, { "E", "KICK" }, { "Q", "SLAM" } },
		{ { "R", "ELBOW" }, { "X", "GRAB" }, { "SHIFT", "RUN" }, { "F", "DROP KICK" }, { "T", "TAUNT" } },
	}
	for r, items in rows do
		local row = keyRow(p, r)
		for i, it in items do
			keyItem(row, i, it[1], it[2])
		end
	end
end

local function buildControls()
	local p = Instance.new("Frame")
	p.Name = "Controls"
	p.AnchorPoint = Vector2.new(0, 1)
	p.Position = UDim2.new(0.04, 0, 0.85, -6) -- (just above the rank pill and the HP bar)
	p.AutomaticSize = Enum.AutomaticSize.XY
	p.Size = UDim2.new()
	p.BackgroundTransparency = 1
	p.Parent = gui
	local l = Instance.new("UIListLayout")
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, 6)
	l.VerticalAlignment = Enum.VerticalAlignment.Bottom
	l.Parent = p
	-- responsive: full size from 1600 px wide, down to 70 %
	local sc = Instance.new("UIScale")
	sc.Parent = p
	local function fit()
		local cam = workspace.CurrentCamera
		local w = if cam then cam.ViewportSize.X else 1600
		sc.Scale = math.clamp(w / 1600, 0.7, 1)
	end
	fit()
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	controlsPanel = p
	renderControls()
end

function ArenaHud.build(): ScreenGui
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	end)
	gui = Instance.new("ScreenGui")
	gui.Name = "ArenaHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	-- (2 Dec: inside the device's safe area, so nothing sits under a notch or the home indicator)
	pcall(function()
		(gui :: any).ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	end)
	local hpBack, hf, hg = bar(0.9, 0.04, T.RED)
	hpFill, hpGhost = hf, hg
	local stBack, sf, sg = bar(0.945, 0.015, T.CYAN)
	stFill = sf
	sg.Visible = false
	rankPill = text(gui, "ROOKIE", UDim2.fromScale(0.2, 0.035), UDim2.fromScale(0.04, 0.855), T.GOLD)
	rankPill.TextXAlignment = Enum.TextXAlignment.Left
	hints = text(gui, "", UDim2.fromScale(0.3, 0.03), UDim2.fromScale(0.04, 0.82), T.BONE, Enum.Font.GothamBold)
	hints.TextXAlignment = Enum.TextXAlignment.Left
	-- (a keyboard gets the H CONTROLS key caps instead; this one line stays for a pad without a keyboard)
	hints.Visible = not TOUCH and not UserInputService.KeyboardEnabled
	hints.Text = "Y SLAM \u{00B7} X ELBOW \u{00B7} B KICK \u{00B7} R1 HEAVY \u{00B7} L1 GRAB \u{00B7} L2 BLOCK"
	buildControls()
	cashLabel = text(gui, "\u{1F4B5} $0", UDim2.fromScale(0.3, 0.07), UDim2.fromScale(0.35, 0.02), Color3.new(1, 1, 1))
	fistsBtn = button(gui, "\u{270B} DOWN", if TOUCH then 110 else 88, Color3.fromRGB(60, 64, 74))
	fistsBtn.Position = UDim2.fromScale(0.5, 0.9)
	fistsBtn.Activated:Connect(toggleFists)
	-- the owner's fist (fightui 28) above the word
	if fistArt then
		local icon = Instance.new("ImageLabel")
		icon.Name = "Fist"
		icon.AnchorPoint = Vector2.new(0.5, 0)
		icon.Position = UDim2.fromScale(0.5, 0.08)
		icon.Size = UDim2.fromScale(0.5, 0.5)
		icon.BackgroundTransparency = 1
		icon.Image = "rbxassetid://" .. (T.ART :: any).fist
		icon.Parent = fistsBtn
		local l = fistsBtn:FindFirstChild("Label") :: TextLabel? -- lihfolk-ignore: findfirstchild-chain (a cast; l is checked next)
		if l then
			l.Position = UDim2.fromScale(0.08, 0.58)
			l.Size = UDim2.fromScale(0.84, 0.28)
			l.Text = "DOWN"
		end
	end
	-- key caps at the lower right of the bottom-bar buttons (reference: SQUARE UP's [1] on the fist, [V], [J])
	local function keyCap(parent: Instance, key: string)
		if TOUCH then
			return
		end
		local chip = text(parent, key, UDim2.fromOffset(24, 24), UDim2.new(1, -16, 1, -16), T.INK)
		chip.Name = "KeyCap"
		chip.BackgroundColor3 = T.BONE
		chip.BackgroundTransparency = 0
		chip.TextStrokeTransparency = 1
		chip.ZIndex = 3
		corner(chip, 0.2)
		stroke(chip, T.INK, 2)
	end
	keyCap(fistsBtn, "1")
	viewChip = button(gui, "3RD", 54, T.INK)
	viewChip.Position = UDim2.new(0.5, if TOUCH then 96 else 84, 0.9, 0)
	viewChip.Activated:Connect(toggleView)
	keyCap(viewChip, "V")
	crosshair = Instance.new("Frame")
	crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshair.Position = UDim2.fromScale(0.5, 0.5)
	crosshair.Size = UDim2.fromOffset(6, 6)
	crosshair.BackgroundColor3 = Color3.new(1, 1, 1)
	crosshair.BorderSizePixel = 0
	crosshair.Visible = false
	crosshair.Parent = gui
	corner(crosshair, 1)
	stroke(crosshair, T.INK, 1.5) -- (a dark ring: readable on snow and sky)
	toastList = Instance.new("Frame")
	toastList.AnchorPoint = Vector2.new(1, 0)
	toastList.Position = UDim2.new(1, -16, 0.45, 0) -- (below the FIGHTERS list, which owns the top right: phase 12)
	toastList.Size = UDim2.fromOffset(360, 300)
	toastList.BackgroundTransparency = 1
	toastList.Parent = gui
	local tl = Instance.new("UIListLayout")
	tl.Padding = UDim.new(0, 6)
	tl.HorizontalAlignment = Enum.HorizontalAlignment.Right
	tl.Parent = toastList
	buildMenu()
	if TOUCH then
		buildFightPad()
		-- PHONE LAYOUT (owner 2 Dec: overlaps and clipping on phones). Scale/anchor positions, nothing at the very
		-- edge, the safe area above (ScreenInsets). Left: the menu as a 2-column grid at the top, the rank, HP and
		-- stamina at the bottom. Bottom middle-left: FISTS, with VIEW and RUN stacked above-left of it (the BONE
		-- CAM button sits left of FISTS, ArenaBoneCam). Right: the fight pad, scaled to the screen height, with
		-- MORE's 2x2 grid beside its top-left corner. Toasts top-centre (the right side belongs to the pad).
		hpBack.Position = UDim2.fromScale(0.03, 0.875)
		hpBack.Size = UDim2.fromScale(0.25, 0.04)
		stBack.Position = UDim2.fromScale(0.03, 0.925)
		stBack.Size = UDim2.fromScale(0.25, 0.018)
		rankPill.Position = UDim2.fromScale(0.03, 0.825)
		rankPill.Size = UDim2.fromScale(0.25, 0.04)
		fistsBtn.AnchorPoint = Vector2.new(0.5, 1)
		fistsBtn.Size = UDim2.fromOffset(78, 78)
		fistsBtn.Position = UDim2.new(0.44, 0, 0.97, 0)
		viewChip.AnchorPoint = Vector2.new(0.5, 1)
		viewChip.Size = UDim2.fromOffset(46, 46)
		viewChip.Position = UDim2.new(0.44, -70, 0.97, -60)
		if runBtn then
			runBtn.AnchorPoint = Vector2.new(0.5, 1)
			runBtn.Size = UDim2.fromOffset(54, 54)
			runBtn.Position = UDim2.new(0.44, 0, 0.97, -88)
		end
		toastList.AnchorPoint = Vector2.new(0.5, 0)
		toastList.Position = UDim2.new(0.5, 0, 0.11, 0)
		toastList.Size = UDim2.fromOffset(300, 200)
		local grid = menu:FindFirstChildOfClass("UIGridLayout")
		if grid then
			grid.CellSize = UDim2.fromOffset(56, 56)
			grid.CellPadding = UDim2.fromOffset(6, 18)
		end
		menu.Size = UDim2.fromOffset(2 * 56 + 6, 3 * 56 + 2 * 18)
		MENU_IN = UDim2.new(0.015, 0, 0.13, 0)
		MENU_OUT = UDim2.new(0, -140, 0.13, 0)
		menu.Position = MENU_IN
		local cam = workspace.CurrentCamera
		local sc = fightPad:FindFirstChildOfClass("UIScale")
		local function fit()
			local vp = if cam then cam.ViewportSize else Vector2.new(800, 400)
			if sc then
				sc.Scale = math.clamp(vp.Y / 430, 0.7, 1.1)
			end
		end
		fit()
		if cam then
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
		end
		-- (the MORE panel sits inside the pad's free top-left corner: buildFightPad)
	end
	buildLesson()
	setSquaredLocal(false)
	return gui
end

------------------------------------------------------------------------------------------------
-- server → HUD

function ArenaHud.isLesson(): boolean
	return inLesson
end

-- BONE CAM's phone is up (2 Dec): the HUD's own controls step aside so the viewfinder has the screen; only the HP
-- and stamina bars (and the rank) stay. Each element gets back exactly the visibility it had.
local phoneHidden: { [GuiObject]: boolean } = {}
function ArenaHud.phoneMode(on: boolean)
	local list: { GuiObject? } = { cashLabel, fistsBtn, viewChip, runBtn, menu, fightPad, toastList, hints, controlsPanel }
	local social = gui and gui:FindFirstChild("Fighters")
	if social and social:IsA("GuiObject") then
		table.insert(list, social)
	end
	if on then
		for _, g in list do
			if g and phoneHidden[g] == nil then
				phoneHidden[g] = g.Visible
				g.Visible = false
			end
		end
	else
		for g, was in phoneHidden do
			g.Visible = was
		end
		table.clear(phoneHidden)
	end
end

function ArenaHud.toast(textValue: string, color: string?)
	if inLesson then
		return -- (the lesson shows only its own instruction)
	end
	local l = text(toastList, textValue, UDim2.fromOffset(360, 34), UDim2.new(), if color then Color3.fromHex(color) else Color3.new(1, 1, 1))
	l.BackgroundColor3 = T.INK
	l.BackgroundTransparency = 0.25
	l.TextXAlignment = Enum.TextXAlignment.Right
	corner(l, 0.3)
	local pad = Instance.new("UIPadding")
	pad.PaddingRight = UDim.new(0, 10)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.Parent = l
	task.delay(4, function()
		TweenService:Create(l, TweenInfo.new(0.4), { TextTransparency = 1, BackgroundTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.wait(0.45)
		l:Destroy()
	end)
end

function ArenaHud.cash(n: number, why: string?)
	if inLesson then
		return
	end
	local l = text(gui, (if n >= 0 then "+$" else "-$") .. math.abs(n) .. (if why then "  " .. why else ""), UDim2.fromScale(0.3, 0.045), UDim2.fromScale(0.35, 0.09), if n >= 0 then Color3.fromRGB(110, 255, 120) else T.RED)
	TweenService:Create(l, TweenInfo.new(1.1), { Position = UDim2.fromScale(0.35, 0.05), TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(1.2, function()
		l:Destroy()
	end)
	if n > 0 then
		ArenaFx.sound("cash", nil, 0.4)
	end
end

function ArenaHud.setProfile(p: { [string]: any })
	level = tonumber(p.level) or level
	rank = tostring(p.rank or rank)
	cashLabel.Text = "\u{1F4B5} $" .. tostring(p.cash or 0)
	inLesson = p.lesson ~= true and inLesson
end

-- The far-away FINISH: the OUT coach is out of stomp reach, so walking is allowed and asked for first.
local function coachFar(): boolean
	local root = rootPart()
	local c = lessonCoach
	local r = c and c.Parent and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or not r then
		return false
	end
	return Vector3.new(r.Position.X - root.Position.X, 0, r.Position.Z - root.Position.Z).Magnitude > T.MOVES.Stomp.range
end

-- The step's word and its one input, in the words of the device in hand.
local function renderLesson()
	local d = lessonData
	if not d then
		return
	end
	local word = lessonWord
	local glyph = lessonGlyph
	local dev = device()
	if d.id == "Finish" and lessonCoach and lessonCoach:GetAttribute("Out") == true and coachFar() then
		word.Text = T.LESSON_MOVE.word
		glyph.Text = (T.LESSON_MOVE :: any)[dev]
	else
		word.Text = tostring(d.word)
		glyph.Text = tostring(d[dev] or d.pc)
	end
end

-- Everything that is not the lesson goes away while it runs (and comes back after); Roblox's top bar stays.
local function lessonLook()
	local on = inLesson
	menu.Visible = not on
	hints.Visible = not on and not TOUCH and not UserInputService.KeyboardEnabled
	renderControls()
	viewChip.Visible = not on
	cashLabel.Visible = not on
	rankPill.Visible = not on
	toastList.Visible = not on
	-- the FISTS button is the phone's step-1 input; otherwise hidden in the lesson
	fistsBtn.Visible = not on or (TOUCH and lessonAllow == "Fists")
	if runBtn then
		runBtn.Visible = not on
	end
	if fightPad then
		local btn = if lessonData then lessonData.btn else nil
		for _, b in fightPad:GetChildren() do
			if b:IsA("TextButton") then
				local l = b:FindFirstChild("Label") :: TextLabel?
				local mine = l ~= nil and l.Text == btn
				b.Visible = not on or mine
				local s = b:FindFirstChildOfClass("UIStroke")
				if s then
					s.Color = if on and mine then T.GOLD else T.BONE
					s.Thickness = if on and mine then 6 else 3
				end
			end
		end
	end
	local fs = fistsBtn:FindFirstChildOfClass("UIStroke")
	if fs then
		fs.Color = if on and lessonAllow == "Fists" then T.GOLD else T.BONE
		fs.Thickness = if on and lessonAllow == "Fists" then 6 else 3
	end
	pcall(function()
		-- (never Roblox's own list in this mode: ArenaSocial's FIGHTERS list replaces it)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	end)
end

-- True first person for the whole lesson (no VIEW, no zoom out); the normal camera after it.
local function lessonCamera(on: boolean)
	local cam = workspace.CurrentCamera
	if on then
		if player.CameraMode ~= Enum.CameraMode.LockFirstPerson and cam then
			normalFov = cam.FieldOfView
		end
		firstPerson = true
		player.CameraMode = Enum.CameraMode.LockFirstPerson
		if cam then
			cam.FieldOfView = T.LESSON_FOV
		end
	else
		firstPerson = false
		player.CameraMode = Enum.CameraMode.Classic
		player.CameraMaxZoomDistance = 22
		player.CameraMinZoomDistance = 10 -- (pushes the camera back out, then frees the zoom)
		task.delay(0.15, function()
			player.CameraMinZoomDistance = 0.5
		end)
		if cam then
			cam.FieldOfView = normalFov
		end
		local l = viewChip:FindFirstChild("Label") :: TextLabel?
		if l then
			l.Text = "3RD"
		end
	end
end

function ArenaHud.lesson(d: { [string]: any })
	local first = not inLesson
	inLesson = true
	lessonData = d
	lessonAllow = if type(d.allow) == "string" then d.allow else nil
	if typeof(d.coach) == "Instance" and (d.coach :: Instance):IsA("Model") then
		local coach = d.coach :: Model
		if coach ~= lessonCoach then
			aimAtCoachUntil = os.clock() + 0.5
		end
		lessonCoach = coach
		-- his nameplate, level and HP bar would sit on the instruction: hidden on this screen
		for _, g in coach:GetDescendants() do
			if g:IsA("BillboardGui") then
				g.Enabled = false
			end
		end
	end
	if first then
		queued = nil
		running = false
		lessonCamera(true)
		aimAtCoachUntil = os.clock() + 0.5
		-- fists up from the start (owner 1 Dec late; the server squares the student up too)
		if not squared then
			setSquaredLocal(true)
		end
	end
	lessonFrame.Visible = true
	local step = lessonStep
	local word = lessonWord
	local glyph = lessonGlyph
	local progress = lessonProgress
	step.Text = "COACH BONES \u{00B7} " .. tostring(d.step) .. "/" .. tostring(d.total)
	local need = tonumber(d.need) or 1
	progress.Text = if need > 1 then tostring(d.word) .. " " .. tostring(d.count or 0) .. "/" .. need else ""
	renderLesson()
	local skip = gui:FindFirstChild("Skip") :: TextButton?
	if skip then
		skip.Visible = d.skip == true
	end
	local scale = word:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = word
	scale.Scale = 1.4
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	if d.hint then
		-- 25 s without it: the input pulses gold (the step is never passed for you)
		glyph.BackgroundColor3 = T.GOLD
		TweenService:Create(glyph, TweenInfo.new(1.2), { BackgroundColor3 = T.BONE }):Play()
	end
	lessonLook()
end

function ArenaHud.lessonCount(count: number, need: number)
	local progress = lessonProgress
	local word = if lessonData then tostring(lessonData.word) else ""
	progress.Text = word .. " " .. count .. "/" .. need
	ArenaFx.sound("click", nil, 0.5)
end

function ArenaHud.lessonTick()
	local word = lessonWord
	word.Text = "\u{2713} " .. word.Text
	ArenaFx.sound("click", nil, 0.6, 1.3)
end

-- CLASS OVER (or SKIP): relaxed, fists down, no block, the normal camera, controls and HUD back.
function ArenaHud.lessonDone(skipped: boolean)
	inLesson = false
	lessonData = nil
	lessonAllow = nil
	lessonCoach = nil
	lessonFrame.Visible = false
	local skip = gui:FindFirstChild("Skip") :: TextButton?
	if skip then
		skip.Visible = false
	end
	queued = nil
	running = false
	if blocking then
		blocking = false
		ArenaAnim.localBlocking = false
		ArenaHud.ask("BlockOff", nil)
	end
	setSquaredLocal(false)
	lessonCamera(false)
	lessonLook()
	if not skipped then
		ArenaFx.banner("CLASS OVER", T.GOLD, 2.2)
		ArenaFx.sound("bell", nil, 0.6)
	end
end

-- The server's answer to our own body (knockback, hit, get-up).
function ArenaHud.knock(dv: Vector3, stun: number)
	local root = rootPart()
	if not root then
		return
	end
	stunUntil = math.max(stunUntil, os.clock() + stun)
	busyUntil = math.max(busyUntil, stunUntil)
	queued = nil
	local flat = Vector3.new(dv.X, 0, dv.Z)
	if flat.Magnitude > 0.5 then
		dash(flat.Unit, flat.Magnitude, 0.12, if dv.Y > 0 then dv.Y else nil)
	elseif dv.Y > 0 then
		root.AssemblyLinearVelocity += Vector3.new(0, dv.Y, 0)
	end
	if not squared then
		setSquaredLocal(true)
	end
end

function ArenaHud.getUp()
	local h = humanoid()
	if h then
		pcall(function()
			h:ChangeState(Enum.HumanoidStateType.GettingUp)
		end)
	end
	stunUntil = 0
	busyUntil = 0
end

function ArenaHud.traded(model: Model?)
	if model then
		lastTargetModel = model
		lastTargetAt = os.clock()
		if Players:GetPlayerFromCharacter(model) then
			lastPvpModel = model
			lastPvpAt = os.clock()
		end
	end
end

------------------------------------------------------------------------------------------------
-- FIRST-PERSON AIM TRACKING (2 Dec, phones first). While you are squared up and in first person, the view drifts
-- onto one target (the PvP opponent first, see autoTarget): a fraction of the gap each frame (AIM.track), never
-- faster than AIM.trackMax, nothing inside AIM.deadzone, stronger for a moment after a press. The target is kept
-- while it stays valid (a little more range and arc than picking it), so it never flicks between two fighters; a
-- wall between you drops it (aimable's line check). Your own camera input still turns freely on top.
local function aimTrack(dt: number)
	local cam = workspace.CurrentCamera
	local c = character()
	local root = rootPart()
	if not cam or not c or not root or not squared or isOut() or ArenaHud.camRecording then
		trackTarget = nil
		return
	end
	local head = c:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") or (cam.CFrame.Position - head.Position).Magnitude > 1.6 then
		trackTarget = nil -- (first person only; third person keeps the per-press assist)
		return
	end
	local range, arc = aimTune()
	local look = flatLook()
	if trackTarget then
		local keepCos = math.cos(math.rad(math.min(arc * 1.3, 89)))
		if not aimable(trackTarget, root, look, range * 1.25, keepCos) then
			trackTarget = nil
		end
	end
	if not trackTarget then
		trackTarget = autoTarget()
	end
	local tr = trackTarget and trackTarget:FindFirstChild("HumanoidRootPart")
	if not tr or not tr:IsA("BasePart") then
		return
	end
	local to = tr.Position - cam.CFrame.Position
	local flatTo = Vector3.new(to.X, 0, to.Z)
	if flatTo.Magnitude < 0.5 then
		return
	end
	flatTo = flatTo.Unit
	local err = math.atan2(look:Cross(flatTo).Y, look:Dot(flatTo))
	if math.abs(err) < math.rad((T.AIM :: any).deadzone) then
		return
	end
	local d = device()
	local rate = ((T.AIM :: any).track[d] or (T.AIM :: any).track.pc) * (if os.clock() < boostUntil then (T.AIM :: any).boost else 1)
	local maxStep = ((T.AIM :: any).trackMax[d] or (T.AIM :: any).trackMax.pc) * dt
	local turn = math.clamp(err * (1 - math.exp(-dt * rate)), -maxStep, maxStep)
	local cf = cam.CFrame
	cam.CFrame = CFrame.new(cf.Position) * CFrame.Angles(0, turn, 0) * (cf - cf.Position)
end


------------------------------------------------------------------------------------------------
-- every frame: the body, the camera, the bars

local function frame(dt: number)
	local c = character()
	local h = humanoid()
	local root = rootPart()
	if not c or not h or not root then
		return
	end
	-- the server's truth corrects the prediction (after 0.4 s of grace)
	local serverSquared = c:GetAttribute("Squared") == true
	if serverSquared ~= squared and os.clock() - predictedAt > 0.4 then
		setSquaredLocal(serverSquared)
	end
	local out = isOut()
	-- HP
	local newHp = tonumber(c:GetAttribute("HP")) or hp
	if newHp < hp then
		hpFill.BackgroundColor3 = Color3.new(1, 1, 1)
		TweenService:Create(hpFill, TweenInfo.new(0.2), { BackgroundColor3 = T.RED }):Play()
	end
	hp = newHp
	ghostHp = if ghostHp > hp then math.max(hp, ghostHp - 40 * dt) else hp
	hpFill.Size = UDim2.fromScale(math.clamp(hp / T.HP, 0, 1), 1)
	hpGhost.Size = UDim2.fromScale(math.clamp(ghostHp / T.HP, 0, 1), 1)
	-- stamina: the server's number is the only truth (it drains the run and the block and refills). A move or a
	-- dodge pressed here shows its cost at once; within 0.4 s the server's number takes over again. (Phase 1 fix:
	-- the run used to drain only here, so the bar stayed low whenever the server's number did not change.)
	local s = tonumber(c:GetAttribute("Stamina")) or lastServerStamina
	if s ~= lastServerStamina or os.clock() - spentAt > 0.4 then
		lastServerStamina = s
		stamina = s
	end
	if running and stamina <= 0 then
		running = false
	end
	local runNow = running and not out and not inLesson
	if runNow ~= runSent then
		runSent = runNow
		ArenaHud.ask("Run", runNow)
	end
	-- a block the server dropped (stamina empty) is dropped here too
	if blocking and stamina <= 0 and c:GetAttribute("Blocking") ~= true and os.clock() - blockPressedAt > 0.5 then
		blocking = false
		ArenaAnim.localBlocking = false
	end
	stFill.Size = UDim2.fromScale(math.clamp(stamina / T.STAMINA, 0, 1), 1)
	-- rank pill
	local rookieEnd = tonumber(player:GetAttribute("RookieEnd")) or 0
	local left = rookieEnd - workspace:GetServerTimeNow()
	if left > 0 and not inLesson then
		rankPill.Text = string.format("ROOKIE %d:%02d", math.floor(left / 60), math.floor(left % 60))
	else
		rankPill.Text = "LV " .. level .. " \u{00B7} " .. rank
	end
	if out then
		return
	end
	-- the buffered press
	if queued and os.clock() >= busyUntil then
		local k = queued :: string
		queued = nil
		doAttack(k)
	end
	-- speed, jump, facing
	local t = os.clock()
	local speed
	if t < stunUntil then
		speed = T.WALK_STUNNED
	elseif squared then
		speed = if running then T.RUN_SQUARED else T.WALK_SQUARED
		if blocking then
			speed *= T.BLOCK_SPEED
		end
	else
		speed = if running then T.RUN_RELAXED else T.WALK_RELAXED
	end
	if inLesson then
		-- no walking, running or jumping in the lesson, except walking to the OUT coach in FINISH
		running = false
		speed = if lessonData and lessonData.id == "Finish" and coachFar() then T.WALK_SQUARED else 0
	end
	h.WalkSpeed = speed
	h:SetStateEnabled(Enum.HumanoidStateType.Jumping, not squared and not inLesson)
	if squared then
		h.AutoRotate = false
		local look = flatLook()
		local cur = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		if cur.Magnitude > 0.01 then
			cur = cur.Unit
			local angle = math.acos(math.clamp(cur:Dot(look), -1, 1))
			local maxStep = math.rad(720) * dt
			local k = if angle > 1e-3 then math.min(1, maxStep / angle) else 1
			local dir = cur:Lerp(look, k)
			if dir.Magnitude > 0.01 then
				root.CFrame = CFrame.lookAt(root.Position, root.Position + dir.Unit)
			end
		end
	else
		h.AutoRotate = true
	end
	-- the over-the-shoulder camera when squared up
	local want = if inLesson then T.LESSON_CAMERA_OFFSET elseif squared and not firstPerson then T.CAMERA_OFFSET else Vector3.zero
	h.CameraOffset = h.CameraOffset:Lerp(want, math.min(1, dt * 10))
	crosshair.Visible = not TOUCH and ((squared and not firstPerson) or inLesson)
	if inLesson then
		-- first person can never slip back to third during the lesson
		if player.CameraMode ~= Enum.CameraMode.LockFirstPerson then
			lessonCamera(true)
		end
		-- (own arms and fists: ArenaViewmodel draws them now, so the real forearms stay hidden: no doubled arms)
		-- each lesson (and each new body in it) starts looking straight at COACH BONES
		local cam = workspace.CurrentCamera
		local coach = lessonCoach
		if os.clock() < aimAtCoachUntil and cam and coach then
			local r = coach:FindFirstChild("HumanoidRootPart")
			if r and r:IsA("BasePart") then
				cam.CFrame = CFrame.lookAt(cam.CFrame.Position, r.Position + Vector3.new(0, 1.2, 0))
			end
		end
		if lessonData and lessonData.id == "Finish" then
			renderLesson()
		end
	end
end

function ArenaHud.start()
	bind()
	-- (first-person tracking after the camera, before the viewmodel reads it at Camera + 5; the cooldown veils)
	RunService:BindToRenderStep("ArenaAimTrack", Enum.RenderPriority.Camera.Value + 2, function(dt)
		local ok, err = pcall(aimTrack, dt)
		if not ok then
			warn("[ArenaHud] aim " .. tostring(err))
		end
		cdTick()
	end)
	RunService:BindToRenderStep("ArenaBody", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local ok, err = pcall(frame, dt)
		if not ok then
			warn("[ArenaHud] " .. tostring(err))
		end
		if squared and not TOUCH and not isOut() then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		end
	end)
	player.CharacterAdded:Connect(function()
		busyUntil = 0
		stunUntil = 0
		queued = nil
		running = false
		hp = T.HP
		ghostHp = T.HP
		setSquaredLocal(false)
		ArenaAnim.localSquared = nil
		if inLesson then
			aimAtCoachUntil = os.clock() + 1
		end
	end)
	-- the lesson's prompt follows the device in hand (keyboard, controller, touch)
	UserInputService.LastInputTypeChanged:Connect(function()
		if inLesson then
			renderLesson()
		end
	end)
end

return ArenaHud
