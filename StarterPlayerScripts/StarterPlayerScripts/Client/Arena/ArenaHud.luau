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
local ArenaViewmodel = require(script.Parent:WaitForChild("ArenaViewmodel"))
local ArenaMenus = require(script.Parent:WaitForChild("ArenaMenus"))
local ArenaFeed = require(script.Parent:WaitForChild("ArenaFeed"))
local ArenaPit = require(script.Parent:WaitForChild("ArenaPit"))
local ArenaSigns = require(script.Parent:WaitForChild("ArenaSigns"))

local ArenaHud = {}

local player = Players.LocalPlayer
-- (2 Dec: Studio's device emulator reports a keyboard too: there a touch screen counts as a phone, so the phone
-- layout can be tested in Studio)
local TOUCH = UserInputService.TouchEnabled and (not UserInputService.MouseEnabled or game:GetService("RunService"):IsStudio())
local PAD = UserInputService.GamepadEnabled

ArenaHud.ask = function(_kind: string, _arg: any?) end
ArenaHud.prefer = nil :: Model? -- PAYBACK's target (ArenaPayback sets it)
ArenaHud.rival = nil :: Model? -- the accepted SQUARE UP opponent (ArenaSocial sets it; PAYBACK wins over it)
ArenaHud.camRecording = false -- BONE CAM is recording (ArenaBoneCam sets it)
ArenaHud.controlsOpen = false -- the inline key list (H) is open (2 Dec, owner: only the main 6 until H)
ArenaHud.onMenu = function(name: string)
	ArenaFx.banner(name .. " SOON", T.BONE, 0.8)
end

local gui: ScreenGui
local hpFill: Frame
local hpGhost: Frame
local stFill: Frame
local runFill: Frame? = nil -- (T.VITALS_LOOK + T.RUN_STAMINA: the thin green run bar)
local stColour = T.CYAN -- (the fight stamina's colour; yellow under T.VITALS_LOOK)
local rankPill: TextLabel
local cashLabel: TextLabel
local paintChip: () -> () = function() end -- (set further down: the one NEXT-GOAL bar)
local goalChip: TextButton? = nil -- (2 Dec night) NEXT GLOVE: the cheapest glove you do not own, a cash bar toward it
local hints: TextLabel
local fistsBtn: TextButton
local viewChip: TextButton
local menu: Frame
local menuFolded = false -- (T.MENU_FOLD: the side menu folded away by its arrow)
local menuArrow: TextButton? = nil
local fightPad: Frame
local smallBtns: { [string]: TextButton } = {} -- (3 Dec) the phone fight buttons by label, for ArenaHud.nudge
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
local blockHeld = false -- (3 Dec) the block button / key is down right now (the server may still be raising it)
local running = false
local firstPerson = false
local phoneUp = false -- (BONE CAM's phone is out: the cash and the next goal stay hidden, ArenaHud.phoneMode)
-- (2 Dec, STYLE SPECIALS) the HEAVY button and key list say your style's special
local heavyBtn: TextButton? = nil
local specialName = "HAYMAKER"
-- (2 Dec, owner: "first person is ONLY possible with the fists up") lowering the fists goes back to third person
-- (and the zoom cannot reach first person then); raising them again returns to first person if you were in it
local wantFirst = false
local toggleViewRef: (() -> ())? = nil
local busyUntil = 0
local stunUntil = 0
local holdUntil = 0 -- (SLAM2) you are lifting and smashing someone: you stand still, facing them
local lastDodge = -10
local combo = 0
local lastHand = "R" -- (2 Dec) the hand of the last punch: the next one is the other
local moveCds: { [string]: number } = {} -- a move's own cooldown, predicted (HEAVY, KICK, SLAM, the hook...)
local lastPunchEnd = -10
local queued: string? = nil
local stamina = T.STAMINA
local lastServerStamina = T.STAMINA
local spentAt = -10 -- when a press here last showed its stamina cost
local runSent = false -- the run state the server knows
local hp = T.HP
local ghostHp = T.HP
local shownHp = T.HP -- (T.HP_BAR_CLEAN: the red's shown level, sliding to hp)
local lowPulseNext, lowPulseUntil = 0, 0 -- (T.LOW_HP: the occasional heavier blur when hit while low)
local lowBlur: BlurEffect? = nil
local lastLowAt = os.clock()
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
local coachAim: Vector3? = nil -- where the lesson's locked view points (it glides after him)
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
	-- (7 Dec) no input yet: a TV console is a pad even with a keyboard plugged in
	return if TOUCH then "phone" elseif game:GetService("GuiService"):IsTenFootInterface() or (PAD and not UserInputService.KeyboardEnabled) then "pad" else "pc"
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
	-- (7 Dec, owner: no text) the move's picture instead of its word; the hidden Label keeps the button's name
	local sign = if ArenaSigns.on then ArenaSigns.MOVE[label] else nil
	if sign then
		l.Visible = false
		if label == "PUNCH" and type((T.ART :: any).fist) == "number" then
			local img = Instance.new("ImageLabel")
			img.Name = "Sign"
			img.AnchorPoint = Vector2.new(0.5, 0.5)
			img.Position = UDim2.fromScale(0.5, 0.5)
			img.Size = UDim2.fromScale(1.05, 1.05) -- (the art has a wide empty margin)
			img.BackgroundTransparency = 1
			img.ScaleType = Enum.ScaleType.Fit
			img.Image = "rbxassetid://" .. (T.ART :: any).fist
			img.Parent = b
		else
			local i = text(b, sign, UDim2.fromScale(0.6, 0.6), UDim2.fromScale(0.2, 0.2))
			i.Name = "Sign"
			i.TextStrokeTransparency = 1
		end
	end
	local scale = Instance.new("UIScale")
	scale.Parent = b
	b.MouseButton1Down:Connect(function()
		scale.Scale = 0.92
		if not b:GetAttribute("Clear") then
			b.BackgroundTransparency = 0
		end
	end)
	local function up()
		scale.Scale = 1
		if not b:GetAttribute("Clear") then
			b.BackgroundTransparency = 0.12
		end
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

-- (7 Dec, OPTIMISE 5) built at most every T.AIM_LIST_EVERY s and shared (aim assist asked for it several times a frame);
-- read only, every user checks the model is still there
local fightersList: { Model }? = nil
local fightersAt = -1
local function fighters(): { Model }
	local every = (T :: any).AIM_LIST_EVERY or 0
	if fightersList and os.clock() - fightersAt < every then
		return fightersList :: { Model }
	end
	local out = {}
	fightersList = out
	fightersAt = os.clock()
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

-- (7 Dec, T.AIM_3P) the camera is out of the head: third person gets its own (wider) arc, turn and follow
local function aimThird(): boolean
	if not (T :: any).AIM_3P then
		return false
	end
	local cam = workspace.CurrentCamera
	local c = character()
	local head = c and c:FindFirstChild("Head")
	return cam ~= nil and head ~= nil and head:IsA("BasePart") and (cam.CFrame.Position - head.Position).Magnitude > 1.6
end

local function aimTune(): (number, number)
	local d = device()
	local a = T.AIM :: any
	local arcs = if aimThird() and a.arc3p then a.arc3p else a.arc
	return a.range[d] or a.range.pc, arcs[d] or arcs.pc
end

-- (7 Dec, OPTIMISE 5) the skip list (every body) is set at most every T.AIM_LIST_EVERY s, not for every ray; a bot model is
-- inside ArenaBots and every player's body is in it, so the target is always skipped
local skipAt = -1
local function lineClear(from: Vector3, to: Vector3, target: Model): boolean
	local every = (T :: any).AIM_LIST_EVERY or 0
	if every <= 0 or os.clock() - skipAt >= every then
		skipAt = os.clock()
		local skip: { Instance } = {}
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
	end
	if target.Parent ~= workspace:FindFirstChild("ArenaBots") and not Players:GetPlayerFromCharacter(target) then
		-- (neither a bot nor a player: skip it on this ray alone)
		local keep = aimRay.FilterDescendantsInstances
		aimRay:AddToFilter(target)
		local hit = workspace:Raycast(from, to - from, aimRay)
		aimRay.FilterDescendantsInstances = keep
		return hit == nil
	end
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

local behindTarget: Model? = nil -- (AIM.behind) the last pick came from all round you: turn fully to it
local function autoTarget(): Model?
	behindTarget = nil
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
	-- nobody in front: on a phone, the nearest fighter close by anywhere round you (behind too)
	local behind = ((T.AIM :: any).behind or {})[device()] or 0
	if not best and behind > 0 then
		local bestD = math.huge
		for _, m in fighters() do
			local dir, d = aimable(m, root, look, behind, -1.01)
			if dir and d < bestD then
				best, bestD = m, d
			end
		end
		behindTarget = best
	end
	return best
end

-- CROSSHAIR TARGET (2 Dec, owner): the fighter whose body is nearest the middle of the screen (the crosshair), in
-- this device's reach, on screen, with a clear line. Re-picked 10 times a second.
local chTarget: Model? = nil
local chAt = 0
local function crosshairTarget(root: BasePart): Model?
	local t = os.clock()
	if t - chAt < 0.1 then
		return if chTarget and chTarget.Parent and chTarget:GetAttribute("Out") ~= true then chTarget else nil
	end
	chAt = t
	chTarget = nil
	local cam = workspace.CurrentCamera
	if not cam then
		return nil
	end
	local range = aimTune()
	local mid = cam.ViewportSize / 2
	local maxPx = cam.ViewportSize.X * 0.35
	local best, bestPx = nil, math.huge
	for _, m in fighters() do
		local r = m:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r and m:GetAttribute("Fighter") == true and m:GetAttribute("Out") ~= true and m:GetAttribute("Recording") ~= true then
			local to = r.Position - root.Position
			if Vector3.new(to.X, 0, to.Z).Magnitude <= range * 1.3 and math.abs(to.Y) <= 6 then
				local sp, onScreen = cam:WorldToViewportPoint(r.Position + Vector3.new(0, 1, 0))
				if onScreen then
					local px = (Vector2.new(sp.X, sp.Y) - mid).Magnitude
					if px < maxPx and px < bestPx and lineClear(root.Position + Vector3.new(0, 1, 0), r.Position + Vector3.new(0, 1, 0), m) then
						best, bestPx = m, px
					end
				end
			end
		end
	end
	chTarget = best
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
	local turns = if aimThird() and (T.AIM :: any).turn3p then (T.AIM :: any).turn3p else (T.AIM :: any).turn
	local maxTurn = math.rad(turns[device()] or turns.pc)
	if angle <= maxTurn or (target ~= nil and target == behindTarget) then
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
		if r and m:GetAttribute("Out") == true and (m:GetAttribute("Done") ~= true or (T :: any).STOMP_UNTIL_GONE) and (r.Position - root.Position).Magnitude <= T.MOVES.Stomp.range + 1 then
			return true
		end
	end
	return false
end

-- (8 Dec, T.STOMP_HEAD) the nearest body lying OUT within stomp reach, or nil
local function nearestOutModel(): Model?
	local root = rootPart()
	if not root then
		return nil
	end
	local best: Model?, bestD = nil, T.MOVES.Stomp.range + 1
	for _, m in fighters() do
		local r = m:FindFirstChild("HumanoidRootPart") :: BasePart? -- lihfolk-ignore: findfirstchild-chain (a cast; r is checked next)
		if r and m:GetAttribute("Out") == true and (m:GetAttribute("Done") ~= true or (T :: any).STOMP_UNTIL_GONE) then
			local d = (r.Position - root.Position).Magnitude
			if d <= bestD then
				best, bestD = m, d
			end
		end
	end
	return best
end

------------------------------------------------------------------------------------------------
-- squared up / relaxed (predicted, corrected by the body's attribute)

local fistArt = type((T.ART :: any).fist) == "number" and (T.ART :: any).fist > 0 -- fightui 28 on the FISTS button
-- the left menu's place shown and hidden (squared up); the phone layout moves it (ArenaHud.build)
local MENU_IN = UDim2.new(0.02, 0, 0.3, 0)
local MENU_OUT = UDim2.new(0, -170, 0.3, 0)
-- the inline key list (H CONTROLS); set in ArenaHud.build, redrawn when the fists or the view change
local renderControls: () -> () = function() end
-- the phone layout (ArenaHud.build, TOUCH): re-placed when the fists go up or down and when the screen changes
local phoneLayout: (() -> ())? = nil
local gear: TextButton? = nil -- (phones: SETTINGS as a gear top right)

-- (2 Dec, owner) the first FISTS UP (outside the lesson, once a visit) goes to first person by itself, whatever
-- raised the fists: the 1 key / FISTS button, a right-click block, a punch or any move, or being hit (owner 2 Dec:
-- "right-click gives fists up, so that must go to first person too")
local autoFirstPerson: () -> () = function() end
local autoFirstDone = false

local function setSquaredLocal(on: boolean)
	local was = squared
	squared = on
	predictedAt = os.clock()
	ArenaAnim.localSquared = on
	if not on then
		blocking = false
		ArenaAnim.localBlocking = false
	end
	-- the left menu slides out, the phone's fight buttons slide in
	TweenService:Create(menu, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = if on or menuFolded then MENU_OUT else MENU_IN }):Play()
	if menuArrow then
		menuArrow.Visible = not on and menu.Visible
	end
	if fightPad then
		fightPad.Visible = true
		-- (phones: the pad is the whole screen, so it slides one screen-width out)
		TweenService:Create(fightPad, TweenInfo.new(0.2, Enum.EasingStyle.Quad), { Position = if on then UDim2.new(1, 0, 1, 0) elseif phoneLayout then UDim2.new(2, 0, 1, 0) else UDim2.new(1, 380, 1, 0) }):Play()
	end
	if phoneLayout then
		phoneLayout()
	end
	-- (2 Dec, owner) no BONE CAM with the fists up: its button goes away on every device
	local bone = gui and gui:FindFirstChild("BoneCamButton") :: GuiObject?
	if bone and not inLesson then
		bone.Visible = not on
	end
	local l = fistsBtn:FindFirstChild("Label") :: TextLabel?
	if l then
		-- (2 Dec, owner: no "DOWN" / "UP" words: the fist icon says it)
		l.Text = if fistArt then "" elseif on then "\u{270A}" else "\u{270B}"
	end
	fistsBtn.BackgroundColor3 = if on then T.RED else Color3.fromRGB(60, 64, 74)
	-- (no disc behind the fist any more: raised fists show as a red tint and a slightly bigger fist)
	local fistIcon = fistsBtn:FindFirstChild("Fist") :: ImageLabel?
	if fistIcon then
		fistIcon.ImageColor3 = if on then Color3.fromRGB(255, 150, 150) else Color3.new(1, 1, 1)
		fistIcon.Size = UDim2.fromScale(if on then 1.4 else 1.25, if on then 1.4 else 1.25)
	end
	renderControls()
	pcall(paintChip) -- (the next-goal bar hides with the fists up)
	-- (7 Dec, owner: "the eye must not show when the fists are not up") VIEW only works with the fists up
	if not inLesson then
		viewChip.Visible = on
	end
	if not inLesson and toggleViewRef then
		local tv = toggleViewRef
		if not on and was and firstPerson then
			task.defer(function()
				tv()
				wantFirst = true
			end)
		elseif on and not was and wantFirst and not firstPerson and (T :: any).FIRST_PERSON_REMEMBER ~= false then
			task.defer(tv)
		end
	end
	if on and not was and not inLesson and not autoFirstDone then
		autoFirstDone = true
		task.defer(autoFirstPerson) -- (deferred: it is set further down, after toggleView)
	end
end

-- (3 Dec, FIRST FIGHT TIPS) flash a phone fight button gold three times ("KICK", "DODGE", ...)
function ArenaHud.nudge(label: string)
	local b = smallBtns[label]
	if not b then
		return
	end
	local base = b.BackgroundColor3
	task.spawn(function()
		for _ = 1, 3 do
			if not b.Parent then
				return
			end
			b.BackgroundColor3 = T.GOLD
			TweenService:Create(b, TweenInfo.new(0.45), { BackgroundColor3 = base }):Play()
			task.wait(0.55)
		end
	end)
end

-- (7 Dec, owner, T.CLICK_NO_FISTS) a mouse click with the fists down no longer raises them: the FISTS button
-- shakes and flashes gold instead, so you see where to press to fight
local shakeUntil = 0
local tapAt, tapPos = 0, Vector3.zero -- (a phone's tap on the open screen, T.CLICK_NO_FISTS)
local function shakeFists()
	local b = fistsBtn
	local t = os.clock()
	if not b or not b.Parent or t < shakeUntil then
		return
	end
	shakeUntil = t + 0.6
	local base = b.BackgroundColor3
	local sc = b:FindFirstChild("Shake") :: UIScale?
	if not sc then
		local s = Instance.new("UIScale")
		s.Name = "Shake"
		s.Parent = b
		sc = s
	end
	local uis = sc :: UIScale
	ArenaFx.haptic(0.15, 40)
	task.spawn(function()
		b.BackgroundColor3 = T.GOLD
		uis.Scale = 1.15
		TweenService:Create(uis, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		TweenService:Create(b, TweenInfo.new(0.5), { BackgroundColor3 = base }):Play()
		for _, r in { -12, 10, -8, 6, -3, 0 } do
			if not b.Parent then
				return
			end
			b.Rotation = r
			task.wait(0.05)
		end
	end)
end

function ArenaHud.isSquared(): boolean
	return squared
end

------------------------------------------------------------------------------------------------
-- moves

local function moveFor(kind: string): string
	if kind == "Punch" then
		if nearOutBody() then
			return "Stomp"
		end
		-- (2 Dec, owner) every punch swaps hands: left jab, right cross, left hook, right cross, left hook...
		local t = os.clock()
		local inCombo = t - lastPunchEnd <= T.COMBO_WINDOW
		if lastHand == "L" then
			combo = 2
		else
			-- (the hook only in a fast combo and off its own cooldown, as the server decides)
			combo = if inCombo and combo == 2 and (moveCds.Punch3 or 0) <= t then 3 else 1
		end
		lastHand = if combo == 2 then "R" else "L"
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
local CooldownWipe = require(script.Parent:WaitForChild("CooldownWipe"))
local cdVeils: { [string]: { (number) -> () } } = {}
-- (2 Dec, owner: "see the delays on the keys on a computer too") the same clock wipe on the key caps of the PC key
-- list; rebuilt with the list, so kept apart from the buttons' veils
local keyVeils: { [string]: { (number) -> () } } = {}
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
	-- (2 Dec, owner) a clock wipe on the button, no numbers (CooldownWipe)
	cdVeils[kind] = cdVeils[kind] or {}
	table.insert(cdVeils[kind], CooldownWipe.attach(b, 1))
end

local function cdStart(kind: string, move: string?)
	local dur = cdFor(kind, move)
	if dur <= 0.05 or (not next(cdVeils) and not next(keyVeils)) then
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
	local rems: { [string]: number } = {}
	for kind, c in cooling do
		if not c.ok and t - c.sent > 0.6 then
			cooling[kind] = nil -- (refused by the server: the button was never really locked)
		elseif t < c.b then
			rems[kind] = (c.b - t) / math.max(0.01, c.b - c.a)
		else
			cooling[kind] = nil
		end
	end
	for _, set in { cdVeils, keyVeils } do
		for kind, veils in set do
			for _, f in veils do
				f(rems[kind] or 0)
			end
		end
	end
end

-- (moveCds is declared at the top, beside `combo`)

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
	-- (2 Dec, owner) every attack button stomps someone lying OUT next to you (the server does the same)
	if kind ~= "Punch" and kind ~= "Taunt" and kind ~= "Charge" and nearOutBody() then
		kind = "Punch"
	end
	-- (7 Dec, T.SLAM_NEEDS_FISTS, owner: "only SLAM with your fists up, not just by the key") with the fists down a
	-- SLAM / GRAB does nothing (the server refuses it too); the FISTS button pulses to show the way
	local nf = (T :: any).SLAM_NEEDS_FISTS
	if nf and nf[kind] and not squared and not inLesson then
		ArenaFx.haptic(0.2, 40)
		local sc = fistsBtn:FindFirstChildOfClass("UIScale")
		if sc then
			sc.Scale = 1.25
			TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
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
		-- (7 Dec, owner: no text) too tired: the stamina bar itself flashes red
		stFill.BackgroundColor3 = T.RED
		TweenService:Create(stFill, TweenInfo.new(0.5), { BackgroundColor3 = stColour }):Play()
		ArenaFx.haptic(0.2, 40)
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
	if move ~= kind and (m :: any).cd then
		moveCds[move] = t + (m :: any).cd -- (the hook's own cooldown, predicted)
	end
	-- (2 Dec) the first-person kick toward the striking hand
	;(ArenaHud :: any).feelKick(if move == "Punch2" or move == "Elbow" or move == "Heavy" or move == "Kick" then "R" else "L", move == "Heavy" or move == "Kick" or move == "Slam")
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
	-- (8 Dec, owner: "a punch near someone KO'd stomps toward their head", T.STOMP_HEAD) a stomp turns you to the head of
	-- the nearest body lying OUT and steps you up beside it when it is further than STOMP_HEAD.near studs
	local stompOn: Model? = nil
	local sh = (T :: any).STOMP_HEAD
	if sh and kind ~= "Taunt" and kind ~= "Charge" then
		stompOn = nearestOutModel()
		local head = stompOn and stompOn:FindFirstChild("Head") :: BasePart? -- lihfolk-ignore: findfirstchild-chain (a cast; checked next)
		if stompOn and head then
			local flatTo = Vector3.new(head.Position.X - root.Position.X, 0, head.Position.Z - root.Position.Z)
			if flatTo.Magnitude > 0.05 then
				aim = flatTo.Unit
			end
			target = stompOn
			if flatTo.Magnitude > sh.near then
				dash(aim, math.min(sh.speed, (flatTo.Magnitude - sh.near) / sh.time + 4), sh.time)
			end
		else
			stompOn = nil
		end
	end
	-- GRAB ASSIST (owner 2 Dec night: slams were hard to land on a phone): a SLAM or GRAB locks on to the nearest
	-- fighter in front (wider and a little further than a strike), turns you fully to them and lunges you in when
	-- they stand just past your reach
	local grabMove = (T.MOVES :: any)[kind]
	if (kind == "Slam" or kind == "Grab") and grabMove then
		local seek = grabMove.range + (T :: any).GRAB_SEEK
		local cosArc = math.cos(math.rad((T :: any).GRAB_ARC))
		local best: Model?, bestD = nil, math.huge
		for _, f in fighters() do
			local dir, d = aimable(f, root, look, seek, cosArc)
			if dir and d < bestD then
				best, bestD = f, d
			end
		end
		if best then
			target = best
			local br = best:FindFirstChild("HumanoidRootPart") :: BasePart? -- lihfolk-ignore: findfirstchild-chain (a cast; checked next)
			if br then
				local flatTo = Vector3.new(br.Position.X - root.Position.X, 0, br.Position.Z - root.Position.Z)
				if flatTo.Magnitude > 0.05 then
					aim = flatTo.Unit
				end
				if bestD > grabMove.range - 0.5 then
					dash(aim, (T :: any).GRAB_LUNGE, (T :: any).GRAB_LUNGE_TIME)
				end
			end
		end
	end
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
		if tr and TOUCH and kind == "Punch" and not stompOn then
			local flat = Vector3.new(tr.Position.X - root.Position.X, 0, tr.Position.Z - root.Position.Z)
			if flat.Magnitude > 5.5 and flat.Magnitude <= 8 then
				root.AssemblyLinearVelocity = aim * 25 + Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
			end
		end
	end
	ArenaAnim.play(c, move)
	ArenaViewmodel.swing(move, m.startup) -- (2 Dec night) the first-person view throws itself with the strike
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
	blockHeld = on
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
				if not blockHeld and os.clock() - blockPressedAt >= T.TAP_BLOCK - 0.01 then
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

-- (2 Dec playtest, owner: "low CCU, fix the biggest holes") the lesson starts with the fists already up, so a new
-- player never learns the FISTS button, and on the street a phone shows no PUNCH and no bot comes until it is pressed.
-- The FIRST FIGHT raises them by itself when you walk up to the marked fighter (ArenaGuide). (The "FIGHT!" tip on the
-- fists button near a fighter is gone again: owner 2 Dec, "remove the FIGHT that comes up when you walk past one".)
function ArenaHud.fistsUp()
	-- (2 Dec, owner's screenshot: "when you come near someone while recording, the controls come up") never while
	-- BONE CAM's phone is out or recording
	local c = player.Character
	if c and (c:GetAttribute("Recording") == true or c:FindFirstChild("ArenaPhone") ~= nil) then
		return
	end
	if not squared then
		toggleFists()
	end
end

-- (2 Dec, owner) the view button blinks gold after the automatic switch to first person, until it is pressed
local viewBlinkUntil = 0
local function blinkView(seconds: number)
	viewBlinkUntil = os.clock() + seconds
	task.spawn(function()
		local s = viewChip:FindFirstChildOfClass("UIStroke")
		local sc = viewChip:FindFirstChildOfClass("UIScale")
		-- (7 Dec, owner: "the eye vibrates") gold on and off every 0.35 s, and a phone-like buzz: a fast wiggle for
		-- 0.4 s in every 1.1 s
		local t0 = os.clock()
		while os.clock() < viewBlinkUntil and viewChip.Parent do
			local t = os.clock() - t0
			local on = math.floor(t / 0.35) % 2 == 0
			if s then
				s.Color = if on then T.GOLD else T.BONE
				s.Thickness = if on then 5 else 3
			end
			viewChip.BackgroundColor3 = if on then Color3.fromRGB(150, 110, 20) else T.INK
			if sc then
				sc.Scale = if on then 1.15 else 1
			end
			viewChip.Rotation = if t % 1.1 < 0.4 then math.sin(t * 60) * 12 else 0
			task.wait()
		end
		viewChip.Rotation = 0
		if s then
			s.Color = T.BONE
			s.Thickness = 3
		end
		viewChip.BackgroundColor3 = T.INK
		if sc then
			sc.Scale = 1
		end
	end)
end

-- (2 Dec, owner: "you must be in first person in your FIRST FIGHT; you still are not") while the FIRST FIGHT goal is
-- on (lesson done, no real KO yet: the profile's lesson and firstKo), raised fists always mean first person, checked
-- every frame, until the player picks a view themselves (V / R3 / the VIEW button)
local firstFight = false
local viewChosen = false

local function toggleView()
	if inLesson then
		return -- the lesson stays in first person
	end
	if not firstPerson and not squared then
		return -- (first person only with the fists up)
	end
	viewBlinkUntil = 0 -- (found it: stop blinking)
	firstPerson = not firstPerson
	wantFirst = firstPerson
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
		-- (2 Dec) the button names where it takes you: 3RD in first person, 1ST in third
		l.Text = if firstPerson then "3RD" else "1ST"
	end
	renderControls()
end
toggleViewRef = toggleView
-- (7 Dec, owner: "no first person the first time you fight; the eye vibrates until you press it the first time")
-- with FIRST_PERSON_AUTO off, the VIEW button (the eye) blinks and buzzes from the first FISTS UP of a visit until it
-- is pressed (toggleView ends it); the view stays in third person. Replaces the calm-only blink that also switched
-- the view to first person.
local function viewHint()
	if firstPerson then
		return
	end
	local secs = tonumber((T :: any).VIEW_HINT_BLINK) or 0
	blinkView(if secs > 0 then secs else math.huge)
end
autoFirstPerson = function()
	if (T :: any).FIRST_PERSON_AUTO == false then
		if not inLesson then
			viewHint()
		end
		return
	end
	if firstPerson or inLesson then
		return
	end
	toggleView()
	blinkView(10)
end

------------------------------------------------------------------------------------------------
-- input bindings

-- the menus' keys (PC): also shown as key caps on the menu tiles and in H CONTROLS
local MENU_KEYS = {
	{ "SHOP", Enum.KeyCode.M, "M" }, { "BAG", Enum.KeyCode.B, "B" }, { "DAILY", Enum.KeyCode.N, "N" },
	{ "PARTY", Enum.KeyCode.P, "P" }, { "THE PIT", Enum.KeyCode.U, "U" }, { "SETTINGS", Enum.KeyCode.L, "L" },
}

-- PAD: SELECT with the fists down jumps onto the menu tiles (SHOP first), SELECT again leaves them; REMATCH, GET
-- BACKUP and the lesson's SKIP keep SELECT while they show
local GuiService = game:GetService("GuiService")
UserInputService.InputBegan:Connect(function(input, processed)
	if input.KeyCode ~= Enum.KeyCode.ButtonSelect or processed or squared or inLesson or not menu then
		return
	end
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if pg and (pg:FindFirstChild("Rematch", true) or pg:FindFirstChild("GetBackup")) then
		return
	end
	local sel = GuiService.SelectedObject
	if sel and sel:IsDescendantOf(menu) then
		GuiService.SelectedObject = nil
	else
		GuiService.SelectedObject = menu:FindFirstChild("SHOP") :: GuiObject?
	end
end)

-- CHARGED PUNCH (7 Dec, T.CHARGE, owner: "hold the punch button and the arm pulls back further and further"): a quick
-- press is the normal punch, sent when let go; held past CHARGE_TAP s the server starts the charge (ChargeOn) and
-- letting go throws it (Charge). In the lesson every press still punches at once.
local chargePress = 0
local charging = false
local function punchDown()
	if inLesson or not (T :: any).CHARGE then
		doAttack("Punch")
		return
	end
	local my = os.clock()
	chargePress = my
	charging = false
	task.delay((T :: any).CHARGE_TAP or 0.18, function()
		if chargePress ~= my or charging then
			return
		end
		local t = os.clock()
		if character() and not isOut() and t >= stunUntil and t >= busyUntil and not blocking and not ArenaHud.camRecording then
			charging = true
			ArenaFx.haptic(0.1, 30)
			ArenaHud.ask("ChargeOn", nil)
		end
	end)
end
local function punchUp()
	if chargePress == 0 then
		return
	end
	local was = charging
	chargePress, charging = 0, false
	if not was then
		doAttack("Punch")
		return
	end
	local before = busyUntil
	doAttack("Charge")
	if busyUntil == before and queued ~= "Charge" then
		ArenaHud.ask("Charge", flatLook()) -- (refused here: the server still ends its charge)
	end
end

local function bind()
	local function act(name: string, fn: (Enum.UserInputState, InputObject) -> Enum.ContextActionResult?, ...: any)
		ContextActionService:BindActionAtPriority("Arena" .. name, function(_n, state, input)
			return fn(state, input) or Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, ...)
	end
	-- (3 Dec, owner: "when you press in the menus you must not punch") a mouse click on a menu, a button or any
	-- panel goes to the menu only; it punches only on the open world
	local function overGui(): boolean
		if ArenaMenus.anyOpen() or ArenaMenus.overlay or ArenaMenus.offerOpen then
			return true
		end
		-- (3 Dec fix: the locked mouse sits on the crosshair in the middle; a locked mouse always punches)
		if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
			return false
		end
		local pg = player:FindFirstChildOfClass("PlayerGui")
		if not pg then
			return false
		end
		local m = UserInputService:GetMouseLocation()
		local inset = GuiService:GetGuiInset()
		for _, at in { m - inset, m } do
			for _, o in pg:GetGuiObjectsAtPosition(at.X, at.Y) do
				if (o:IsA("GuiButton") and o.Active) or o:IsA("TextBox") then
					return true
				end
			end
		end
		return false
	end
	ContextActionService:BindActionAtPriority("ArenaPunch", function(_n, state, input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 and overGui() then
			return Enum.ContextActionResult.Pass
		end
		-- (7 Dec, T.CLICK_NO_FISTS) fists down: a click, or a tap on the open screen of a phone, only shakes the FISTS
		-- button (a phone's tap: on lifting a short touch, so turning the camera with a swipe never shakes it)
		local kind = input.UserInputType
		if (T :: any).CLICK_NO_FISTS and not squared and chargePress == 0 and (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch) then
			if kind == Enum.UserInputType.MouseButton1 and state == Enum.UserInputState.Begin and not isOut() then
				shakeFists()
			elseif kind == Enum.UserInputType.Touch then
				if state == Enum.UserInputState.Begin then
					tapAt = os.clock()
					tapPos = input.Position
				elseif state == Enum.UserInputState.End and os.clock() - tapAt < 0.3 and (input.Position - tapPos).Magnitude < 20 and not isOut() then
					shakeFists()
				end
			end
			return Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Begin then
			punchDown()
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			punchUp()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonR2)
	act("Block", function(s, input)
		-- (7 Dec, T.CLICK_NO_FISTS) fists down: a right click shakes the FISTS button and turns the camera as normal
		if (T :: any).CLICK_NO_FISTS and input.UserInputType == Enum.UserInputType.MouseButton2 and not squared and not blockHeld then
			if s == Enum.UserInputState.Begin and not isOut() then
				shakeFists()
			end
			return Enum.ContextActionResult.Pass
		end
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
			viewChosen = true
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
	-- (2 Dec, owner: every menu on a key, PC) SHOP M, BAG B, DAILY N, PARTY P, THE PIT U, SETTINGS L
	for _, mk in MENU_KEYS do
		act("Menu" .. mk[1], function(s)
			if s == Enum.UserInputState.Begin and not inLesson then
				ArenaHud.onMenu(mk[1])
			end
			return nil
		end, mk[2])
	end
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

-- (8 Dec, owner: "the same system and 1:1 like the picture: the bottom is the run, the middle the fight, the top HP",
-- T.VITALS_LOOK; replaces the two loose bars, HP over a thin cyan stamina) one dark framed panel holding three bars:
-- HP in chunky red segments, the fight stamina (moves, block, dodge) in yellow segments, the run (T.RUN_STAMINA) as a
-- thin green line.
local function vbar(parent: Instance, y: number, h: number, colour: Color3, segs: number): (Frame, Frame)
	local back = Instance.new("Frame")
	back.Position = UDim2.fromScale(0.02, y)
	back.Size = UDim2.fromScale(0.96, h)
	back.BackgroundColor3 = Color3.fromRGB(26, 20, 20)
	back.BorderSizePixel = 0
	back.ClipsDescendants = true
	back.Parent = parent
	corner(back, 0.12)
	local ghost = Instance.new("Frame")
	ghost.Size = UDim2.fromScale(1, 1)
	ghost.BackgroundColor3 = Color3.new(1, 1, 1)
	ghost.BorderSizePixel = 0
	ghost.Visible = false
	ghost.Parent = back
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = colour
	fill.BorderSizePixel = 0
	fill.ZIndex = 2
	fill.Parent = back
	-- the picture's chunky look: lit on top, darker at the bottom, a thin bright line along the top
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 150))
	g.Parent = fill
	local hi = Instance.new("Frame")
	hi.Size = UDim2.new(1, 0, 0, 2)
	hi.BackgroundColor3 = Color3.new(1, 1, 1)
	hi.BackgroundTransparency = 0.6
	hi.BorderSizePixel = 0
	hi.Parent = fill
	for i = 1, segs - 1 do
		local sep = Instance.new("Frame")
		sep.AnchorPoint = Vector2.new(0.5, 0)
		sep.Size = UDim2.new(0, 3, 1, 0)
		sep.Position = UDim2.fromScale(i / segs, 0)
		sep.BackgroundColor3 = Color3.fromRGB(16, 12, 12)
		sep.BorderSizePixel = 0
		sep.ZIndex = 3
		sep.Parent = back
	end
	return fill, ghost
end

local function vitals(): (Frame, Frame, Frame, Frame)
	local v = (T :: any).VITALS_LOOK
	local panel = Instance.new("Frame")
	panel.Name = "Vitals"
	panel.Position = UDim2.fromScale(0.04, 0.892)
	panel.Size = UDim2.fromScale(0.28, 0.078)
	panel.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
	panel.BackgroundTransparency = 0.05
	panel.BorderSizePixel = 0
	panel.Parent = gui
	corner(panel, 0.08)
	stroke(panel, Color3.fromRGB(70, 76, 90), 2)
	local hf, hg = vbar(panel, 0.1, 0.46, v.hp, v.hpSegs)
	local sf = vbar(panel, 0.62, 0.2, v.fight, v.fightSegs)
	local rf = vbar(panel, 0.86, 0.08, v.run, 1)
	return hf, hg, sf, rf
end

-- (7 Dec, T.HP_BAR_CLEAN replaces sizing the fill) the fill stays full size (round ends kept) and a UIGradient cuts
-- it at `frac` in a straight line; `tip` adds a light edge so the end reads as the bar's level, not a cut
local function cleanFill(f: Frame, frac: number, tip: boolean)
	frac = math.clamp(frac, 0, 1)
	f.Size = UDim2.fromScale(1, 1)
	local g = f:FindFirstChild("Cut") :: UIGradient?
	if not g then
		local ng = Instance.new("UIGradient")
		ng.Name = "Cut"
		ng.Parent = f
		g = ng
	end
	local gg = g :: UIGradient
	local edge = f:FindFirstChild("Tip") :: Frame?
	if tip and not edge then
		local e = Instance.new("Frame")
		e.Name = "Tip"
		e.AnchorPoint = Vector2.new(1, 0)
		e.Size = UDim2.new(0, 3, 1, 0)
		e.BackgroundColor3 = Color3.new(1, 1, 1)
		e.BackgroundTransparency = 0.45
		e.BorderSizePixel = 0
		e.ZIndex = 2
		e.Parent = f
		edge = e
	end
	if edge then
		edge.Visible = frac > 0.01 and frac < 0.995
		edge.Position = UDim2.fromScale(frac, 0)
	end
	if frac >= 0.999 then
		gg.Transparency = NumberSequence.new(0)
	elseif frac <= 0.001 then
		gg.Transparency = NumberSequence.new(1)
	else
		local a = math.max(0.0005, frac - 0.0005)
		gg.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(a, 0),
			NumberSequenceKeypoint.new(math.min(0.9995, frac + 0.0005), 1),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
end

local function buildMenu()
	menu = Instance.new("Frame")
	menu.Name = "Menu"
	menu.Position = UDim2.new(0.02, 0, 0.3, 0)
	-- (2 Dec UI repair) two columns, three rows, every button the same size, corner and outline; the rows leave a
	-- 20 px gap so DAILY's READY badge sits above its button, never on it (ArenaMenus chipTick)
	-- (2 Dec, owner: "remove the black behind the icons and make them a bit bigger so they show on a computer")
	-- 78 px cells, no dark tile or outline: the icon itself is the button
	menu.Size = UDim2.fromOffset(2 * 78 + 8, 3 * 78 + 2 * 20)
	menu.BackgroundTransparency = 1
	menu.Parent = gui
	local list = Instance.new("UIGridLayout")
	list.CellSize = UDim2.fromOffset(78, 78)
	list.CellPadding = UDim2.fromOffset(8, 20)
	list.FillDirectionMaxCells = 2
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = menu
	-- (phase 12: the owner's fightui icons when uploaded (ArenaTuning.ART), the emoji otherwise; SETTINGS at the end)
	for i, item in { { "SHOP", "\u{1F4B5}", "shop" }, { "BAG", "\u{1F392}", "bag" }, { "DAILY", "\u{1F381}", "daily" }, { "PARTY", "\u{1F465}", "party" }, { "THE PIT", "\u{1F94A}", "pit" }, { "SETTINGS", "\u{2699}", "settings" } } do
		local b = Instance.new("TextButton")
		b.Name = item[1]
		b.LayoutOrder = i
		b.Size = UDim2.fromOffset(78, 78)
		b.BackgroundColor3 = T.INK
		b.BackgroundTransparency = 1
		b.AutoButtonColor = false
		b.Text = ""
		b.Parent = menu
		corner(b, 0.22)
		local id = (T.ART :: any)[item[3]]
		if type(id) == "number" and id > 0 then
			local img = Instance.new("ImageLabel")
			img.Size = if ArenaSigns.on then UDim2.fromScale(1, 1) else UDim2.fromScale(0.96, 0.8)
			img.Position = if ArenaSigns.on then UDim2.new() else UDim2.fromScale(0.02, -0.08)
			img.BackgroundTransparency = 1
			img.ScaleType = Enum.ScaleType.Fit
			img.Image = "rbxassetid://" .. id
			img.Parent = b
		else
			text(b, item[2], UDim2.fromScale(0.56, 0.5), UDim2.fromScale(0.22, 0.1))
		end
		-- (every button has its label, SETTINGS too, in the same place)
		-- (7 Dec, owner: no text) the picture alone, bigger
		if not ArenaSigns.on then
			text(b, item[1], UDim2.fromScale(0.86, 0.22), UDim2.fromScale(0.07, 0.68), T.BONE)
		end
		-- (2 Dec) its key, top right, on a keyboard (MENU_KEYS)
		if not TOUCH then
			for _, mk in MENU_KEYS do
				if mk[1] == item[1] then
					local cap = text(b, mk[3], UDim2.fromOffset(20, 20), UDim2.new(1, -14, 0, -6), T.INK)
					cap.Name = "KeyCap"
					cap.BackgroundColor3 = T.BONE
					cap.BackgroundTransparency = 0
					cap.TextStrokeTransparency = 1
					cap.ZIndex = 3
					corner(cap, 0.2)
					stroke(cap, T.INK, 2)
				end
			end
		end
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
		-- (2 Dec, session time by device: a pad had no way into SHOP / BAG / DAILY ...) the stick moves over the
		-- tiles once SELECT has picked one (below), A opens it, B leaves
		b.Selectable = true
		-- (2 Dec, owner: a "(!)" on THE PIT when someone searches for a fight) the server counts who waits
		-- (ReplicatedStorage "PitWaiting"); the badge shows when anyone but you waits, and pulses
		if item[1] == "THE PIT" then
			local function refresh()
				local waiting = tonumber(ReplicatedStorage:GetAttribute("PitWaiting")) or 0
				local others = waiting - (if ArenaPit.queuedNow() then 1 else 0)
				ArenaMenus.alert(b, others > 0)
			end
			-- (a badge must never break the HUD: a failure here once stopped every key and click from binding)
			local function safeRefresh()
				local ok, err = pcall(refresh)
				if not ok then
					warn("[ArenaHud] pit badge " .. tostring(err))
				end
			end
			ReplicatedStorage:GetAttributeChangedSignal("PitWaiting"):Connect(safeRefresh)
			ArenaPit.onInfo = safeRefresh
			safeRefresh()
		end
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
		punchDown()
	end)
	-- (7 Dec, T.CHARGE) let go, also when the finger slid off the button
	punch.MouseButton1Up:Connect(punchUp)
	punch.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			punchUp()
		end
	end)
	local KIND = { DODGE = "Dodge", SLAM = "Slam", ELBOW = "Elbow", KICK = "Kick" }
	local function small(label: string, deg: number, color: Color3): TextButton
		local b = button(fightPad, label, 68, color)
		smallBtns[label] = b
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
	-- (3 Dec, owner: "block must work while you hold it") the block follows the FINGER that pressed it, not the
	-- button: it used to let go when the thumb slid a little off the button (MouseLeave) or when another button was
	-- pressed with a second finger (MouseButton1Up). Now only that finger lifting ends it; a mouse click on the
	-- button ends on the mouse button's release.
	local blockTouch: InputObject? = nil
	blockB.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			blockTouch = input
			setBlock(true)
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
			setBlock(true)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if blockTouch and input == blockTouch then
			blockTouch = nil
			setBlock(false)
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 and not blockTouch and blockHeld then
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
		if mv[2] == "Heavy" then
			heavyBtn = b -- (its label names your style's special, ArenaHud.setProfile)
		end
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
			local sg = moreBtn:FindFirstChild("Sign") :: TextLabel?
			if sg then
				sg.Text = ArenaSigns.MOVE[l.Text]
			end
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
	if ArenaSigns.on then
		-- (7 Dec, owner: no text) the computer's input is a mouse whose button blinks (a click) or stays lit (hold)
		for _, side in { "L", "R" } do
			local ms = ArenaSigns.mouse(lessonFrame, side, 54)
			ms.Name = "Mouse" .. side
			ms.AnchorPoint = Vector2.new(0.5, 0)
			ms.Position = UDim2.new(0.5, 0, 0.6, 0)
			ms.Visible = false
			local press = ms:FindFirstChild("Press") :: Frame
			TweenService:Create(press, if side == "L" then TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut, -1, true) else TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, -1, false, 1.6), { BackgroundColor3 = if side == "L" then T.BONE else T.GOLD }):Play()
		end
	end
	local progress = text(lessonFrame, "", UDim2.fromScale(1, 0.14), UDim2.fromScale(0, 0.84), T.BONE)
	progress.Name = "Progress"
	lessonStep, lessonWord, lessonGlyph, lessonProgress = step, word, glyph, progress
	glyph.BackgroundColor3 = T.BONE
	glyph.BackgroundTransparency = 0
	glyph.TextStrokeTransparency = 1
	corner(glyph, 0.3)
	local skip = Instance.new("TextButton")
	skip.Name = "Skip"
	-- (7 Dec playtest: the Roblox player list opens over the top right and hid SKIP) top left, under the Roblox buttons
	skip.AnchorPoint = Vector2.new(0, 0)
	skip.Position = UDim2.new(0, 16, 0, 70)
	skip.Size = UDim2.fromOffset(if TOUCH then 110 else 190, 44)
	skip.BackgroundColor3 = T.INK
	skip.TextColor3 = Color3.new(1, 1, 1)
	skip.Font = Enum.Font.FredokaOne
	skip.TextScaled = true
	-- (2 Dec, session time by device: the lesson locks the mouse in first person, so a computer could never click
	-- SKIP, and a pad had no way to it at all) BACKSPACE on a keyboard, SELECT on a pad; the key is on the button
	skip.Text = if ArenaSigns.on then (if TOUCH then "\u{23ED}" elseif PAD and not UserInputService.KeyboardEnabled then "\u{23ED} \u{29C9}" else "\u{23ED} BACKSPACE") elseif TOUCH then "SKIP \u{23ED}" elseif PAD and not UserInputService.KeyboardEnabled then "SKIP \u{29C9}" else "SKIP [BACKSPACE]"
	skip.Visible = false
	skip.Parent = gui
	corner(skip, 0.3)
	stroke(skip, T.BONE, 2)
	skip.Activated:Connect(function()
		ArenaHud.ask("Skip", nil)
		skip.Visible = false
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not skip.Visible then
			return
		end
		if input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.ButtonSelect then
			ArenaHud.ask("Skip", nil)
			skip.Visible = false
		end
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

-- (the key list's moves that have a wait; their caps get the clock wipe)
local KEY_KIND = { PUNCH = "Punch", DODGE = "Dodge", KICK = "Kick", SLAM = "Slam", ELBOW = "Elbow", HEAVY = "Heavy", GRAB = "Grab", ["DROP KICK"] = "DropKick", TAUNT = "Taunt" }
-- (2 Dec, the owner's key pictures: art/ui/hud, cap + word in one image) "KEY|WORD" -> { image id, width / height,
-- the cap's share of the width (the cooldown wipe sits over it) }; a row with no picture keeps the drawn cap
local KEY_ART: { [string]: { number } } = {
	["E|KICK"] = { 140420629454033, 227 / 102, 0.515 },
	["Q|SLAM"] = { 72336979032419, 239 / 102, 0.49 },
	["R|ELBOW"] = { 139216524560392, 272 / 102, 0.43 },
	["X|GRAB"] = { 105597622360871, 239 / 102, 0.49 },
	["SHIFT|RUN"] = { 77330706972942, 221 / 102, 0.557 },
	["F|DROP KICK"] = { 105220356973970, 347 / 102, 0.337 },
	["T|TAUNT"] = { 127890283203272, 261 / 102, 0.448 },
	["1|FISTS AWAY"] = { 106089406416722, 364 / 102, 0.321 },
	["V|THIRD PERSON"] = { 79215775508093, 419 / 102, 0.279 },
	["G|HEAVY"] = { 95939592645378, 262 / 102, 0.447 },
	["H|CONTROLS"] = { 107734450889244, 340 / 102, 0.344 },
	["LMB|PUNCH"] = { 110102612063782, 216 / 88, 0.306 },
	["RMB|BLOCK / TAP PARRY"] = { 127491779336732, 454 / 88, 0.145 },
	["SPACE|DODGE"] = { 80885075364897, 276 / 102, 0.446 },
}
local KEY_ART_H = 30

local function keyItem(row: Instance, order: number, key: string, what: string)
	-- (7 Dec, owner: no text) the key and the move's picture (the owner's key art has the word painted in it)
	local art = if ArenaSigns.on then nil else KEY_ART[key .. "|" .. what]
	if art then
		local img = Instance.new("ImageLabel")
		img.LayoutOrder = order
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromOffset(math.floor(KEY_ART_H * art[2]), KEY_ART_H)
		img.ScaleType = Enum.ScaleType.Fit
		img.Image = "rbxassetid://" .. art[1]
		img.Parent = row
		local kind = KEY_KIND[what]
		if kind then
			local capBox = Instance.new("Frame")
			capBox.BackgroundTransparency = 1
			capBox.Size = UDim2.new(art[3] * 0.94, 0, 0.84, 0)
			capBox.Position = UDim2.fromScale(art[3] * 0.03, 0.04)
			capBox.Parent = img
			corner(capBox, 0.2)
			keyVeils[kind] = keyVeils[kind] or {}
			table.insert(keyVeils[kind], CooldownWipe.attach(capBox, 0.2, 0.25))
		end
		return
	end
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
	-- (2 Dec, owner: "the key must not grow") a fixed width from the text: with AutomaticSize the cooldown veil
	-- inside it fed back into the width and SPACE stretched across the screen
	local tw = game:GetService("TextService"):GetTextSize(key, 15, Enum.Font.FredokaOne, Vector2.new(400, 24)).X
	cap.Size = UDim2.fromOffset(math.max(24, math.ceil(tw) + 12), 24)
	cap.BackgroundColor3 = T.BONE
	cap.TextColor3 = T.INK
	cap.Font = Enum.Font.FredokaOne
	cap.TextSize = 15
	cap.Text = key
	cap.Parent = item
	corner(cap, 0.2)
	stroke(cap, T.INK, 2)
	if ArenaSigns.on and (key == "LMB" or key == "RMB") then
		-- a mouse with the button lit up
		cap.Text = ""
		cap.BackgroundTransparency = 1
		cap.Size = UDim2.fromOffset(24, 26)
		local cs = cap:FindFirstChildOfClass("UIStroke")
		if cs then
			cs.Enabled = false
		end
		local ms = ArenaSigns.mouse(cap, if key == "LMB" then "L" else "R", 26)
		ms.Position = UDim2.fromOffset(3, 0)
	end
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
	word.Text = if ArenaSigns.on then ArenaSigns.KEY[key] or "" else what
	word.TextSize = if ArenaSigns.on then 22 else 17
	-- (8 Dec, owner: "remove the emojis, write what it does in the same font as the notices on the right") T.KEY_WORDS:
	-- the move's word in the feed's font (ArenaFeed: Montserrat Heavy, white, a round dark outline); the key list is
	-- computer-only (renderControls). Replaces the emoji under NO_TEXT here. false = the emoji again.
	if (T :: any).KEY_WORDS then
		word.Text = what
		word.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
		word.TextSize = 16
		word.TextStrokeTransparency = 1
		local ws = Instance.new("UIStroke")
		ws.Color = Color3.fromRGB(8, 8, 10)
		ws.Thickness = 2
		ws.LineJoinMode = Enum.LineJoinMode.Round
		ws.Parent = word
	end
	word.Parent = item
	local kind = KEY_KIND[what]
	if kind then
		keyVeils[kind] = keyVeils[kind] or {}
		table.insert(keyVeils[kind], CooldownWipe.attach(cap, 0.2, 0.25))
	end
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
	table.clear(keyVeils)
	p.Visible = not inLesson and not TOUCH and UserInputService.KeyboardEnabled
	if not ArenaHud.controlsOpen and (T :: any).CONTROLS_LOOK then
		-- (8 Dec, owner's picture: "only those controls visible, placed exactly the same way", T.CONTROLS_LOOK; replaces
		-- the six main keys below) H CONTROLS on its own small line, and under it SLAM, ELBOW and KICK spread wide
		local a = keyRow(p, 1)
		keyItem(a, 1, "H", "CONTROLS")
		local b = keyRow(p, 2)
		local bl = b:FindFirstChildOfClass("UIListLayout")
		if bl then
			bl.Padding = UDim.new(0, (T :: any).CONTROLS_LOOK.gap)
		end
		local bs = Instance.new("UIScale") -- (the picture's move keys are bigger than the H line)
		bs.Scale = (T :: any).CONTROLS_LOOK.scale
		bs.Parent = b
		keyItem(b, 1, "Q", "SLAM")
		keyItem(b, 2, "R", "ELBOW")
		keyItem(b, 3, "E", "KICK")
		return
	end
	if not ArenaHud.controlsOpen then
		-- (2 Dec, owner: "only the most important 5-6 keys out; H brings the rest") on two short rows
		local a = keyRow(p, 1)
		keyItem(a, 1, "1", if squared then "FISTS AWAY" else "FISTS UP")
		keyItem(a, 2, "LMB", "PUNCH")
		keyItem(a, 3, "RMB", "BLOCK / TAP PARRY")
		local b = keyRow(p, 2)
		keyItem(b, 1, "SPACE", "DODGE")
		keyItem(b, 2, "G", specialName)
		keyItem(b, 3, "H", "CONTROLS")
		return
	end
	local rows = {
		{ { "1", if squared then "FISTS AWAY" else "FISTS UP" }, { "V", if firstPerson then "THIRD PERSON" else "FIRST PERSON" }, { "G", specialName }, { "J", "BONE CAM" }, { "K", "HIDE UI" }, { "H", "CONTROLS" } },
		{ { "LMB", "PUNCH" }, { "RMB", "BLOCK / TAP PARRY" }, { "SPACE", "DODGE" }, { "E", "KICK" }, { "Q", "SLAM" } },
		{ { "R", "ELBOW" }, { "X", "GRAB" }, { "SHIFT", "RUN" }, { "F", "DROP KICK" }, { "T", "TAUNT" } },
		{ { "M", "SHOP" }, { "B", "BAG" }, { "N", "DAILY" }, { "P", "PARTY" }, { "U", "THE PIT" }, { "L", "SETTINGS" } },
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
	if (T :: any).VITALS_LOOK then
		local hf, hg, sf, rf = vitals()
		hpFill, hpGhost, stFill = hf, hg, sf
		runFill = if (T :: any).RUN_STAMINA then rf else nil
		stColour = (T :: any).VITALS_LOOK.fight
	else
		local hpBack, hf, hg = bar(0.9, 0.04, T.RED)
		hpFill, hpGhost = hf, hg
		local stBack, sf, sg = bar(0.945, 0.015, T.CYAN)
		stFill = sf
		sg.Visible = false
	end
	rankPill = text(gui, if ArenaSigns.on then "\u{1F6E1}" else "ROOKIE", UDim2.fromScale(0.2, 0.035), UDim2.fromScale(0.04, 0.855), T.GOLD)
	rankPill.TextXAlignment = Enum.TextXAlignment.Left
	hints = text(gui, "", UDim2.fromScale(0.3, 0.03), UDim2.fromScale(0.04, 0.82), T.BONE, Enum.Font.GothamBold)
	hints.TextXAlignment = Enum.TextXAlignment.Left
	-- (a keyboard gets the H CONTROLS key caps instead; this one line stays for a pad without a keyboard)
	hints.Visible = not TOUCH and not UserInputService.KeyboardEnabled
	hints.Text = if ArenaSigns.on
		then "R2 \u{1F44A}  L2 \u{1F6E1}  A \u{1F4A8}  B \u{1F9B5}  Y \u{1F4A5}  X \u{1F4AA}  R1 \u{26A1}  L1 \u{270B}"
		else "Y SLAM \u{00B7} X ELBOW \u{00B7} B KICK \u{00B7} R1 HEAVY \u{00B7} L1 GRAB \u{00B7} L2 BLOCK"
	buildControls()
	cashLabel = text(gui, "\u{1F4B5} $0", UDim2.fromScale(0.3, 0.07), UDim2.fromScale(0.35, 0.02), Color3.new(1, 1, 1))
	-- NEXT GLOVE (owner 2 Dec night: "something to grind for"): a slim bar under the cash, filled by your cash toward
	-- the cheapest glove you do not own yet; full = it turns gold and says BUY. Tap = the SHOP.
	do
		local g = Instance.new("TextButton")
		g.Name = "GoalChip"
		g.Size = UDim2.new(0.24, 0, 0, if TOUCH then 26 else 24)
		g.Position = UDim2.new(0.38, 0, 0.09, 0)
		g.BackgroundColor3 = Color3.fromRGB(20, 22, 30)
		g.BackgroundTransparency = 0.25
		g.AutoButtonColor = true
		g.Text = ""
		g.Visible = false
		g.Parent = gui
		local cr = Instance.new("UICorner")
		cr.CornerRadius = UDim.new(1, 0)
		cr.Parent = g
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundColor3 = T.CYAN
		fill.BorderSizePixel = 0
		fill.Parent = g
		local fc = Instance.new("UICorner")
		fc.CornerRadius = UDim.new(1, 0)
		fc.Parent = fill
		local l = text(g, "", UDim2.new(1, -12, 1, -4), UDim2.fromOffset(6, 2), Color3.new(1, 1, 1))
		l.Name = "Label"
		l.ZIndex = 3
		g.Activated:Connect(function()
			ArenaHud.onMenu("BAG") -- (the cash shop: 2 Dec, the BAG sells for cash)
		end)
		goalChip = g
		-- (fists, the lesson and the phone hide it: repaint twice a second)
		task.spawn(function()
			while g.Parent do
				task.wait(0.5)
				pcall(paintChip)
			end
		end)
	end
	fistsBtn = button(gui, "\u{270B} DOWN", if TOUCH then 110 else 88, Color3.fromRGB(60, 64, 74))
	fistsBtn.Position = UDim2.fromScale(0.5, 0.9)
	fistsBtn.Activated:Connect(toggleFists)
	-- the owner's fist (fightui 28) above the word
	if fistArt then
		local icon = Instance.new("ImageLabel")
		icon.Name = "Fist"
		icon.AnchorPoint = Vector2.new(0.5, 0)
		icon.Position = UDim2.fromScale(0.5, 0.17) -- (centred: no word under it any more)
		icon.Size = UDim2.fromScale(0.66, 0.66)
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
	viewChip = button(gui, "1ST", 54, T.INK) -- (it names where it takes you)
	viewChip.Position = UDim2.new(0.5, if TOUCH then 96 else 84, 0.9, 0)
	viewChip.Visible = false -- (7 Dec: shown with the fists up, setSquaredLocal)
	viewChip.Activated:Connect(function()
		viewChosen = true
		toggleView()
	end)
	keyCap(viewChip, "V")
	-- (2 Dec, owner: "remove the black behind all the icons and make them a bit bigger") FISTS and VIEW lose their
	-- dark disc, rim and outline; the fist art fills the button (FISTS UP shows as a red glow round the fist)
	for _, rb in { fistsBtn, viewChip } do
		rb:SetAttribute("Clear", true)
		rb.BackgroundTransparency = 1
		rb.AutoButtonColor = false
		local art = rb:FindFirstChild("Art") :: ImageLabel?
		if art then
			art.Visible = false
		end
		for _, s in rb:GetChildren() do
			if s:IsA("UIStroke") then
				s.Enabled = false
			end
		end
	end
	-- (2 Dec, owner: "the fist in the right place, not off to the side") the fist art has a wide empty margin, so
	-- it is drawn larger to fill the button, and the [1] cap sits on its lower right like J's and V's
	local fistIcon = fistsBtn:FindFirstChild("Fist") :: ImageLabel?
	if fistIcon then
		fistIcon.AnchorPoint = Vector2.new(0.5, 0.5)
		fistIcon.Position = UDim2.fromScale(0.5, 0.5)
		fistIcon.Size = UDim2.fromScale(1.25, 1.25)
	end
	local fistCap = fistsBtn:FindFirstChild("KeyCap") :: TextLabel?
	if fistCap then
		fistCap.Position = UDim2.new(0.78, -12, 0.78, -12)
		fistCap.ZIndex = 4
	end
	local viewLabel = viewChip:FindFirstChild("Label") :: TextLabel?
	if viewLabel then
		viewLabel.Size = UDim2.fromScale(1, 0.5)
		viewLabel.Position = UDim2.fromScale(0, 0.25)
	end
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
	-- (8 Dec, owner's picture: "add an arrow that folds the menus in", T.MENU_FOLD) a dark rounded tab with a white
	-- chevron beside the side menu: < folds the menu out to the left, > brings it back. It rides the menu's edge, hides
	-- with the fists up (the menu is out then anyway) and in the lesson.
	local mf = (T :: any).MENU_FOLD
	if mf then
		local ar = Instance.new("TextButton")
		ar.Name = "MenuArrow"
		ar.AnchorPoint = Vector2.new(0, 0.5)
		ar.Size = UDim2.fromOffset(mf.w, mf.h)
		ar.BackgroundColor3 = Color3.fromRGB(22, 28, 44)
		ar.AutoButtonColor = false
		ar.Text = "<"
		ar.TextColor3 = Color3.new(1, 1, 1)
		ar.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
		ar.TextSize = mf.text
		ar.ZIndex = 5
		ar.Parent = gui
		corner(ar, 0.45)
		stroke(ar, Color3.fromRGB(8, 10, 16), 2)
		local function follow()
			local p0, s0 = menu.AbsolutePosition, menu.AbsoluteSize
			local inset = gui.AbsolutePosition
			ar.Position = UDim2.fromOffset(math.max(4, p0.X - inset.X + s0.X + mf.gap), p0.Y - inset.Y + s0.Y * mf.at)
		end
		menu:GetPropertyChangedSignal("AbsolutePosition"):Connect(follow)
		menu:GetPropertyChangedSignal("AbsoluteSize"):Connect(follow)
		menu:GetPropertyChangedSignal("Visible"):Connect(function()
			ar.Visible = menu.Visible and not squared
		end)
		follow()
		ar.Activated:Connect(function()
			menuFolded = not menuFolded
			ar.Text = if menuFolded then ">" else "<"
			ArenaFx.sound("click", nil, 0.4)
			TweenService:Create(menu, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = if squared or menuFolded then MENU_OUT else MENU_IN }):Play()
		end)
		menuArrow = ar
	end
	if TOUCH then
		buildFightPad()
		-- PHONE LAYOUT (owner 2 Dec: overlaps and clipping on phones). Scale/anchor positions, nothing at the very
		-- edge, the safe area above (ScreenInsets). Left: the menu as a 2-column grid at the top, the rank, HP and
		-- stamina at the bottom. Bottom middle-left: FISTS, with VIEW and RUN stacked above-left of it (the BONE
		-- CAM button sits left of FISTS, ArenaBoneCam). Right: the fight pad, scaled to the screen height, with
		-- MORE's 2x2 grid beside its top-left corner. Toasts top-centre (the right side belongs to the pad).
		-- PHONE LAYOUT v2 (owner 2 Dec, from SQUARE UP's phone screenshots): every place is a share of the screen,
		-- every size a share of its height (H).
		--   fists DOWN: the menu as one column on the left; HP + stamina bottom middle-left; BONE CAM's phone
		--     bottom middle; one big FISTS button bottom right.
		--   fists UP: the menu slides out; PUNCH big in the bottom-right corner, BLOCK left of it, DODGE above
		--     between them, KICK above PUNCH, SLAM top left of the cluster; VIEW (eye) and a small FISTS (glove)
		--     bottom middle where the phone was. ELBOW and MORE sit small at the cluster's left edge.
		-- SETTINGS as a gear top right (SQUARE UP's place for it)
		local gearBtn = Instance.new("TextButton")
		gearBtn.Name = "Gear"
		gearBtn.AnchorPoint = Vector2.new(1, 0)
		gearBtn.Position = UDim2.new(1, -10, 0, 8)
		gearBtn.Size = UDim2.fromOffset(40, 40)
		gearBtn.BackgroundColor3 = T.INK
		gearBtn.BackgroundTransparency = 0.15
		gearBtn.Text = ""
		gearBtn.Parent = gui
		corner(gearBtn, 0.25)
		stroke(gearBtn, T.BONE, 2)
		local gArt = (T.ART :: any).settings
		if type(gArt) == "number" and gArt > 0 then
			local img = Instance.new("ImageLabel")
			img.BackgroundTransparency = 1
			img.Size = UDim2.fromScale(0.72, 0.72)
			img.Position = UDim2.fromScale(0.14, 0.14)
			img.ScaleType = Enum.ScaleType.Fit
			img.Image = "rbxassetid://" .. gArt
			img.Parent = gearBtn
		else
			text(gearBtn, "\u{2699}", UDim2.fromScale(0.7, 0.7), UDim2.fromScale(0.15, 0.15))
		end
		gearBtn.Activated:Connect(function()
			ArenaFx.sound("click", nil, 0.4)
			ArenaHud.onMenu("SETTINGS")
		end)
		gear = gearBtn
		fightPad.AnchorPoint = Vector2.new(1, 1)
		fightPad.Size = UDim2.fromScale(1, 1)
		fightPad.Position = UDim2.new(2, 0, 1, 0)
		local padScale = fightPad:FindFirstChildOfClass("UIScale")
		if padScale then
			padScale:Destroy()
		end
		local padBtn: { [string]: TextButton } = {}
		for _, b in fightPad:GetChildren() do
			local l = b:IsA("TextButton") and b:FindFirstChild("Label") :: TextLabel?
			if l then
				padBtn[if l.Text == "LESS" then "MORE" else l.Text] = b :: TextButton
			end
		end
		local morePanel = fightPad:FindFirstChild("More") :: Frame?
		local PAD = { -- label = { x, y, size (share of H) }
			PUNCH = { 0.845, 0.80, 0.29 }, BLOCK = { 0.718, 0.80, 0.19 }, DODGE = { 0.762, 0.59, 0.19 },
			KICK = { 0.857, 0.52, 0.19 }, SLAM = { 0.706, 0.40, 0.165 }, ELBOW = { 0.632, 0.60, 0.13 }, MORE = { 0.618, 0.42, 0.10 },
		}
		toastList.AnchorPoint = Vector2.new(0.5, 0)
		toastList.Position = UDim2.new(0.5, 0, 0.11, 0)
		toastList.Size = UDim2.fromOffset(300, 200)
		local grid = menu:FindFirstChildOfClass("UIGridLayout")
		if grid then
			-- (2 Dec, owner: "not in one long line, 3 and 3 like on the computer") two columns, three rows, SETTINGS in it
			grid.FillDirectionMaxCells = 2
			grid.HorizontalAlignment = Enum.HorizontalAlignment.Left
		end
		-- (2 Dec playtest: the column ran down to 0.82 of the screen, under the ROOKIE pill and into the stick's corner)
		-- (2 Dec, owner: "move the menus further left so they take less of the screen") the HUD already sits inside the
		-- device's safe area (DeviceSafeInsets), so the grid goes right to its left edge
		MENU_IN = UDim2.fromScale(0.008, 0.12)
		MENU_OUT = UDim2.new(0, -200, 0.12, 0)
		menu.Position = MENU_IN
		-- (2 Dec, owner: "all controls on phone/tablet further right, off the middle of the screen") the whole fight
		-- cluster slides right by `shove` px, as far as PUNCH and KICK can go with a small gap to the right edge
		local shove = 0
		local function sq(g: GuiObject, x: number, y: number, f: number, H: number)
			g.AnchorPoint = Vector2.new(0.5, 0.5)
			g.Position = UDim2.new(x, shove, y, 0)
			g.Size = UDim2.fromOffset(math.floor(H * f), math.floor(H * f))
		end
		phoneLayout = function()
			-- (2 Dec: on the very first frame the ScreenGui may not know its size yet: the camera's then)
			local H = gui.AbsoluteSize.Y
			if H < 200 and workspace.CurrentCamera then
				H = workspace.CurrentCamera.ViewportSize.Y
			end
			H = math.clamp(H, 200, 1100)
			local W = gui.AbsoluteSize.X
			if W < 300 and workspace.CurrentCamera then
				W = workspace.CurrentCamera.ViewportSize.X
			end
			local gapR = H * 0.035
			shove = 0
			shove = math.max(0, math.floor(math.min(W * (1 - PAD.PUNCH[1]) - H * PAD.PUNCH[3] / 2, W * (1 - PAD.KICK[1]) - H * PAD.KICK[3] / 2) - gapR))
			-- bottom bars (both states)
			-- (2 Dec, owner: "the life further left") the bars start at the left edge, off the middle
			hpBack.Position = UDim2.fromScale(0.03, 0.855)
			hpBack.Size = UDim2.fromScale(0.27, 0.06)
			stBack.Position = UDim2.fromScale(0.03, 0.925)
			stBack.Size = UDim2.fromScale(0.27, 0.03)
			rankPill.Position = UDim2.fromScale(0.03, 0.795)
			rankPill.Size = UDim2.fromScale(0.27, 0.05)
			-- the left menu: 2 x 3 like the computer's (owner 2 Dec), SETTINGS as its sixth tile (the gear top right is
			-- off), from 0.12 down to about 0.68 of the screen: clear of the ROOKIE pill and the stick's corner
			local cell = math.floor(H * 0.135)
			local gapX = math.floor(H * 0.02)
			local gapY = math.floor(H * 0.045)
			if grid then
				grid.CellSize = UDim2.fromOffset(cell, cell)
				grid.CellPadding = UDim2.fromOffset(gapX, gapY)
			end
			menu.Size = UDim2.fromOffset(2 * cell + gapX, 3 * cell + 2 * gapY)
			local set = menu:FindFirstChild("SETTINGS") :: GuiObject?
			if set then
				set.Visible = true
			end
			if gear then
				gear.Visible = false
			end
			-- the fight cluster
			for label, p in PAD do
				local b = padBtn[label]
				if b then
					sq(b, p[1], p[2], p[3], H)
				end
			end
			if morePanel then
				morePanel.AnchorPoint = Vector2.new(1, 0.5)
				morePanel.Position = UDim2.new(0.618, shove - math.floor(H * 0.07), 0.42, 0)
			end
			local bone = gui:FindFirstChild("BoneCamButton") :: GuiObject?
			if squared then
				-- (2 Dec, owner: "make the fist bigger and 3RD smaller")
				sq(viewChip, 0.555, 0.885, 0.085, H)
				sq(fistsBtn, 0.627, 0.86, 0.165, H) -- (clear of BLOCK on its right)
				if runBtn then
					sq(runBtn, 0.570, 0.715, 0.11, H) -- (2 Dec: above VIEW, off the HP / stamina bars)
				end
			else
				-- (2 Dec, owner) the phone sits just left of Roblox's own JUMP button (never over it), FISTS
				-- right beside the phone; both on the jump button's line. Roblox's jump: 70 px on a small screen
				-- (its left edge 95 px from the right, its middle 55 px up), 120 px otherwise (170 px, 150 px up).
				local vp = if workspace.CurrentCamera then workspace.CurrentCamera.ViewportSize else Vector2.new(800, 400)
				local smallScreen = math.min(vp.X, vp.Y) <= 500
				local jumpLeft = if smallScreen then 95 else 170
				local jumpMid = if smallScreen then 55 else 150
				local ps = math.floor(H * 0.14)
				local fs = math.floor(H * 0.18)
				local phoneX = jumpLeft + 18 + ps / 2
				local fistX = jumpLeft + 18 + ps + 10 + fs / 2
				fistsBtn.AnchorPoint = Vector2.new(0.5, 0.5)
				fistsBtn.Size = UDim2.fromOffset(fs, fs)
				fistsBtn.Position = UDim2.new(1, -fistX, 1, -jumpMid)
				if bone then
					bone.AnchorPoint = Vector2.new(0.5, 0.5)
					bone.Size = UDim2.fromOffset(ps, ps)
					bone.Position = UDim2.new(1, -phoneX, 1, -jumpMid)
				end
			end
			if not inLesson then
				viewChip.Visible = squared
				if runBtn then
					runBtn.Visible = squared
				end
			end
			local phoneOut = player.Character ~= nil and (player.Character :: Model):GetAttribute("PhoneOut") == true
			if bone and not phoneOut then
				bone.Visible = not squared and not inLesson
			end
		end
		local cam = workspace.CurrentCamera
		if cam then
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
				task.defer(phoneLayout :: any)
		-- (2 Dec, owner: "too big the first time, before you press anything") re-place once the screen's real size
		-- is known, and twice more while the HUD settles
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			task.defer(phoneLayout :: any)
		end)
		task.delay(0.5, phoneLayout :: any)
		task.delay(2, phoneLayout :: any)
			end)
		end
		-- (BONE CAM's button is made after the HUD: place it once it is there)
		gui.ChildAdded:Connect(function(c)
			if c.Name == "BoneCamButton" then
				task.defer(phoneLayout :: any)
			end
		end)
		task.defer(phoneLayout :: any)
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
	phoneUp = on
	ArenaFeed.visible(not on)
	local list: { GuiObject? } = { cashLabel, goalChip, fistsBtn, viewChip, runBtn, menu, fightPad, toastList, hints, controlsPanel, gear }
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

-- THEMED NOTICES (3 Dec, owner: "every notification on the screen in our theme, not an AI-slop look, and never in
-- the way"). One look for every toast, the same as the menu windows (ArenaMenus.frame): a dark panel with a thick
-- black outline, LuckiestGuy capitals, a short colour bar on its left for what kind it is; a "big" one (your own
-- goal, a purchase, a ring fight) is the gold strip with black letters. No emoji. Small, at the right edge under
-- the FIGHTERS list, at most 2 at a time, 3 s each. With your fists up, or knocked out on a phone, nothing shows:
-- the newest 3 wait and come when you relax (anything older than NOTICE_KEEP s is dropped).
local NOTICE_BG = Color3.fromRGB(30, 31, 36)
local NOTICE_KEEP = 10
local waiting: { { text: string, color: Color3, big: boolean, at: number } } = {}
local flushing = false

local function plain(s: string): string
	local out = {}
	for _, c in utf8.codes(s) do
		if c < 0x2190 then
			table.insert(out, utf8.char(c))
		end
	end
	local t = table.concat(out)
	t = (string.gsub(t, "%s%s+", " "))
	t = (string.gsub(t, "^%s+", ""))
	t = (string.gsub(t, "%s+$", ""))
	return string.upper(t)
end

local function showNotice(e: { text: string, color: Color3, big: boolean, at: number })
	local shown = {}
	for _, c in toastList:GetChildren() do
		if c:IsA("Frame") then
			table.insert(shown, c)
		end
	end
	if #shown >= 2 then
		shown[1]:Destroy()
	end
	local f = Instance.new("Frame")
	f.Name = "Notice"
	f.AutomaticSize = Enum.AutomaticSize.X
	f.Size = UDim2.fromOffset(0, 28)
	f.BackgroundColor3 = if e.big then T.GOLD else NOTICE_BG
	f.Parent = toastList
	corner(f, 0.25)
	local st = Instance.new("UIStroke")
	st.Color = T.INK
	st.Thickness = 3
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = f
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, if e.big then 10 else 16)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = f
	if not e.big then
		local bar = Instance.new("Frame")
		bar.Name = "Kind"
		bar.Size = UDim2.new(0, 4, 1, -10)
		bar.Position = UDim2.new(0, -10, 0, 5)
		bar.BackgroundColor3 = e.color
		bar.BorderSizePixel = 0
		bar.Parent = f
	end
	local l = Instance.new("TextLabel")
	l.AutomaticSize = Enum.AutomaticSize.X
	l.Size = UDim2.fromScale(0, 1)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.LuckiestGuy
	l.TextSize = 17
	l.TextColor3 = if e.big then T.INK else Color3.new(1, 1, 1)
	l.Text = e.text
	l.Parent = f
	local sc = Instance.new("UIScale")
	sc.Scale = 0.85
	sc.Parent = f
	TweenService:Create(sc, TweenInfo.new(0.15, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(3, function()
		if not f.Parent then
			return
		end
		local fade = TweenInfo.new(0.35)
		TweenService:Create(f, fade, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(l, fade, { TextTransparency = 1 }):Play()
		TweenService:Create(st, fade, { Transparency = 1 }):Play()
		local bar = f:FindFirstChild("Kind")
		if bar and bar:IsA("Frame") then
			TweenService:Create(bar, fade, { BackgroundTransparency = 1 }):Play()
		end
		task.wait(0.4)
		f:Destroy()
	end)
end

local function quiet(): boolean
	return inLesson or ArenaFx.quietKO() or squared or phoneUp
end

function ArenaHud.toast(textValue: string, color: string?, big: boolean?)
	if inLesson then
		return -- (the lesson shows only its own instruction)
	end
	-- (7 Dec, owner) NOT ENOUGH CASH in the middle of the screen, above the menus (the corner news was hidden behind them)
	if string.find(string.upper(textValue), "NOT ENOUGH CASH", 1, true) then
		cashLabel.TextColor3 = T.RED
		TweenService:Create(cashLabel, TweenInfo.new(0.9), { TextColor3 = Color3.new(1, 1, 1) }):Play()
		ArenaFx.center(textValue, T.RED, 1.6)
		ArenaFx.sound("click", nil, 0.5, 0.7)
		return
	end
	-- (7 Dec, owner: notices in words again, like SQUARE UP) the news at the top right, also while you fight
	if ArenaFeed.on then
		if string.find(string.upper(textValue), "NOT ENOUGH CASH", 1, true) then
			cashLabel.TextColor3 = T.RED
			TweenService:Create(cashLabel, TweenInfo.new(0.9), { TextColor3 = Color3.new(1, 1, 1) }):Play()
		end
		ArenaFeed.say(textValue, color)
		return
	end
	-- (7 Dec, owner: no text) one picture for what is about you, nothing for the rest (ArenaSigns.notice)
	local said = if ArenaSigns.on then ArenaSigns.notice(textValue, color) else plain(textValue)
	if ArenaSigns.on and string.find(string.upper(textValue), "NOT ENOUGH CASH", 1, true) then
		cashLabel.TextColor3 = T.RED
		TweenService:Create(cashLabel, TweenInfo.new(0.9), { TextColor3 = Color3.new(1, 1, 1) }):Play()
	end
	local e = { text = said, color = if color then Color3.fromHex(color) else T.GOLD, big = big == true, at = os.clock() }
	if e.text == "" then
		return
	end
	if not quiet() then
		showNotice(e)
		return
	end
	table.insert(waiting, e)
	if #waiting > 3 then
		table.remove(waiting, 1)
	end
	if flushing then
		return
	end
	flushing = true
	task.spawn(function()
		while #waiting > 0 do
			task.wait(0.5)
			if not quiet() then
				local n = 0
				for _, w in waiting do
					if os.clock() - w.at <= NOTICE_KEEP and n < 2 then
						n += 1
						showNotice(w)
					end
				end
				table.clear(waiting)
			end
		end
		flushing = false
	end)
end

function ArenaHud.cash(n: number, why: string?)
	if inLesson then
		return
	end
	local l = text(gui, (if n >= 0 then "+$" else "-$") .. math.abs(n) .. (if why and not ArenaSigns.on then "  " .. plain(why) else ""), UDim2.fromScale(0.3, 0.04), UDim2.fromScale(0.35, 0.09), if n >= 0 then Color3.fromRGB(110, 255, 120) else T.RED)
	-- (3 Dec: the theme's letters, a black outline)
	l.Font = Enum.Font.LuckiestGuy
	l.TextStrokeTransparency = 1
	local cst = Instance.new("UIStroke")
	cst.Color = T.INK
	cst.Thickness = 2.5
	cst.Parent = l
	TweenService:Create(cst, TweenInfo.new(1.1), { Transparency = 1 }):Play()
	TweenService:Create(l, TweenInfo.new(1.1), { Position = UDim2.fromScale(0.35, 0.05), TextTransparency = 1 }):Play()
	task.delay(1.2, function()
		l:Destroy()
	end)
	if n > 0 then
		ArenaFx.sound("cash", nil, 0.4)
	end
end

-- ONE NEXT-GOAL BAR (2 Dec, owner: "remove the extra LAND 15 HITS and put it in the same progress line as the
-- street gloves, so all your next goals are in one place"): the bar under the cash shows, in this order, the FIRST
-- FIGHT (until the first real KO), else the visit's goal (ArenaGoals) with its progress; with no goal it shows the
-- next glove's cash bar.
local glove: { text: string, k: number, color: Color3, buy: boolean }? = nil
local visitGoal: { [string]: any } = { on = false }
paintChip = function()
	local chip = goalChip
	if not chip then
		return
	end
	local fill = chip:FindFirstChild("Fill") :: Frame
	local label = chip:FindFirstChild("Label") :: TextLabel
	local text, k, color
	local g = glove
	-- (3 Dec, owner: "this one [LAND 15 HITS] is still there") the visit's goal is off the bar (GOAL_BAR_VISIT);
	-- ArenaGoals still counts it and pays it with its banner
	local visitOn = visitGoal.on == true and (T :: any).GOAL_BAR_VISIT == true
	local goalOn = firstFight or visitOn
	-- (7 Dec, owner: "it changes between the two without me doing anything") one goal at a time, never by the clock:
	-- the first fight until its KO, then the next glove. Gloves you can afford meanwhile show as the (!) on BAG.
	local showGlove = g ~= nil and not goalOn
	if showGlove and g then
		text, k, color = g.text, g.k, g.color
	elseif firstFight then
		text, k, color = (if ArenaSigns.on then "\u{1F44A} \u{27A1} \u{1F4AB}  +$" else "FIRST FIGHT: KO A FIGHTER \u{00B7} +$") .. T.FIRST_KO_CASH, 0, T.GOLD
	elseif visitOn then
		local have, need = tonumber(visitGoal.have) or 0, math.max(1, tonumber(visitGoal.need) or 1)
		text = tostring(visitGoal.text) .. "  " .. have .. "/" .. need .. " \u{00B7} +$" .. tostring(visitGoal.cash)
		k, color = math.clamp(have / need, 0, 1), T.GOLD
	end
	-- (2 Dec, owner: "only the tutorial text in the tutorial, not the next goal") hidden for the whole lesson
	-- (2 Dec, owner: "the next goal only shows when your fists are not up")
	-- (2 Dec, owner: "your cash and next goal must hide too when the phone is out")
	chip.Visible = text ~= nil and not inLesson and not squared and not phoneUp
	if text then
		if label.Text ~= text then
			label.Text = text
		end
		fill.BackgroundColor3 = color
		local want = UDim2.fromScale(math.max(k, 0.06), 1)
		if fill.Size ~= want then
			TweenService:Create(fill, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Size = want }):Play()
		end
	end
end

-- the visit's goal from the server (ArenaGoals "Goal": on, text, have, need, cash)
function ArenaHud.setGoal(g: { [string]: any })
	visitGoal = g
	paintChip()
end

function ArenaHud.setProfile(p: { [string]: any })
	local st = T.SHOP_BY_ID[tostring(p.style or "Street")]
	specialName = if st and st.special then tostring(st.special) else "HAYMAKER"
	local hb = heavyBtn
	local hl = hb and hb:FindFirstChild("Label")
	if hl and hl:IsA("TextLabel") then
		hl.Text = specialName
	end
	firstFight = p.lesson == true and p.firstKo == false
	level = tonumber(p.level) or level
	rank = tostring(p.rank or rank)
	cashLabel.Text = "\u{1F4B5} $" .. tostring(p.cash or 0)
	inLesson = p.lesson ~= true and inLesson
	local chip = goalChip
	if chip then
		local owned = (p.gloves or {}) :: { [string]: any }
		-- (3 Dec, owner: "the Street gloves goal does not change when you upgrade") the next glove is the cheapest one
		-- ABOVE the best you own (or wear), not the cheapest one you skipped
		local best = 0
		for _, item in T.SHOP do
			if item.kind == "glove" and (owned[item.id] or item.id == p.glove) and item.price > best then
				best = item.price
			end
		end
		-- (7 Dec, owner: "the next goal must show the best new goals") the BEST glove above yours you can afford now;
		-- with none affordable, the cheapest one above yours to save for (was always the cheapest, often long affordable)
		local nextG: any = nil
		local cashNow = tonumber(p.cash) or 0
		local bestBuy: any = nil
		for _, item in T.SHOP do
			if item.kind == "glove" and item.price > best and not owned[item.id] then
				-- (8 Dec, T.GLOVE_LADDER) a glove above your level is a goal to save for, never BUY NOW
				local need = (T :: any).gloveLevel and (T :: any).gloveLevel(item)
				local open = need == nil or level >= need
				if open and item.price <= cashNow and (not bestBuy or item.price > bestBuy.price) then
					bestBuy = item
				end
				if not nextG or item.price < nextG.price then
					nextG = item
				end
			end
		end
		if bestBuy then
			nextG = bestBuy
		end
		glove = nil
		if nextG then
			local cash = tonumber(p.cash) or 0
			local k = math.clamp(cash / nextG.price, 0, 1)
			local need = (T :: any).gloveLevel and (T :: any).gloveLevel(nextG)
			if need and level < need then
				k = math.min(k, 0.99) -- (8 Dec, T.GLOVE_LADDER: not before its level)
			end
			glove = {
				text = if ArenaSigns.on then (if k >= 1 then "\u{1F392} \u{27A1} \u{1F94A}" else "\u{1F94A}  $" .. math.floor(cash) .. " / $" .. nextG.price) elseif k >= 1 then (string.upper(nextG.name) .. " GLOVES \u{00B7} BUY NOW!") else ("NEXT: " .. string.upper(nextG.name) .. "  $" .. math.floor(cash) .. " / $" .. nextG.price),
				k = k,
				color = if k >= 1 then T.GOLD else (T.RARITY[nextG.rarity] or T.CYAN),
				buy = k >= 1,
			}
		end
		-- (8 Dec, owner: "make the next goal fit the new tape etc.", T.GLOVE_LADDER) while the ladder is still ahead the
		-- goal is its next step by LEVEL: TAPE at 2, PRO TAPE at 4, then BOXING GLOVES at 6; the bar fills with your
		-- levels toward it (not with cash). After that, the cash goals as before.
		local lad = (T :: any).GLOVE_LADDER
		if lad then
			local lvName, lvNeed = nil, 0
			for _, id in lad.steps do
				local g = T.GLOVE_BY_ID[id]
				if g and not owned[id] and g.level and level < g.level then
					lvName, lvNeed = string.upper(g.name), g.level
					break
				end
			end
			if not lvName and level < lad.gloves then
				lvName, lvNeed = "BOXING GLOVES", lad.gloves
			end
			if lvName then
				local k = math.clamp((level - 1 + (tonumber(p.progress) or 0)) / math.max(1, lvNeed - 1), 0, 0.99)
				glove = {
					text = if ArenaSigns.on then ("\u{1F94A} LV " .. level .. " / " .. lvNeed) else ("NEXT: " .. lvName .. " AT LEVEL " .. lvNeed .. "  \u{00B7}  LV " .. level),
					k = k,
					color = T.CYAN,
					buy = false,
				}
			end
		end
		-- (2 Dec, owner: "the same (!) when you can afford your first new gloves, on BAG") only while you still
		-- have just the starter gloves
		local nOwned = 0
		for id in owned do
			local g = T.GLOVE_BY_ID[id]
			if not (g and (g.style == "bare" or g.style == "wrap")) then
				nOwned += 1 -- (8 Dec, T.GLOVE_LADDER: fists and wraps do not count; Tape was the one starter)
			end
		end
		nOwned += 1
		local menuF = gui:FindFirstChild("Menu")
		local bagTile = menuF and menuF:FindFirstChild("BAG") :: GuiObject? -- lihfolk-ignore: findfirstchild-chain (nil-safe `and`)
		if bagTile then
			local first = glove ~= nil and glove.buy == true and nOwned <= 1
			ArenaMenus.alert(bagTile, first)
			if not inLesson then
				-- (7 Dec, T.NEXT_FOE_KOS) the first gloves after the first KO: a hand taps BAG until they are bought
				ArenaSigns.hand(if first and not firstFight and (T :: any).NEXT_FOE_KOS > 0 then bagTile else nil)
			end
		end
		paintChip()
	end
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
	if ArenaSigns.on then
		-- (7 Dec, owner: no text) the move's picture on top; under it the input itself: a computer sees the mouse, a pad
		-- its button, a phone a hand on the real button (lessonLook). The way to walk is an arrow over the coach.
		local walk = word.Text == T.LESSON_MOVE.word
		word.Text = ArenaSigns.MOVE[word.Text] or ""
		local hold = d.allow == "BlockOn"
		-- (7 Dec, owner: "on a computer it shows the wrong button") only PUNCH and BLOCK are mouse buttons; any other
		-- step (the SLAM) shows its own key, Q on a computer and Y on a pad, from the step's pc / pad text
		local onMouse = d.allow == "Punch" or hold
		local function key(s: any, fallback: string): string
			local k = if type(s) == "string" then string.match(s, "^%[%s*(.-)%s*%]$") else nil
			return k or fallback
		end
		for _, side in { "L", "R" } do
			local ms = lessonFrame:FindFirstChild("Mouse" .. side) :: Frame?
			if ms then
				ms.Visible = dev == "pc" and not walk and onMouse and (side == "R") == hold
			end
		end
		glyph.Visible = (dev == "pad") or (dev == "pc" and (walk or not onMouse))
		glyph.Text = if walk then (if dev == "pad" then "\u{1F579}" else "W A S D")
			elseif not onMouse then key(if dev == "pad" then d.pad else d.pc, "?")
			elseif hold then "L2"
			else "R2"
		ArenaSigns.arrow(if d.id == "Finish" then lessonCoach else nil)
	end
end

-- Everything that is not the lesson goes away while it runs (and comes back after); Roblox's top bar stays.
local function lessonLook()
	local on = inLesson
	if not on then
		ArenaSigns.hand(nil)
		ArenaSigns.arrow(nil)
	end
	menu.Visible = not on
	hints.Visible = not on and not TOUCH and not UserInputService.KeyboardEnabled
	renderControls()
	viewChip.Visible = not on and squared -- (7 Dec: the eye only with the fists up)
	cashLabel.Visible = not on and not phoneUp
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
				if on and mine then
					ArenaSigns.hand(b, btn == "BLOCK")
				end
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
	if phoneLayout then
		phoneLayout() -- (phones: VIEW, RUN and the phone button follow the fists again)
	end
	pcall(function()
		-- (2 Dec, owner: "TAB on a computer shows the leaderboard") Roblox's own list (Level, Cash) on PC and pad; never on a
		-- phone (the FIGHTERS list stays hidden, ArenaSocial)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, not TOUCH)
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
			l.Text = "1ST" -- (back in third person: the button offers first)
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
	step.Text = if ArenaSigns.on then ArenaSigns.dots(tonumber(d.step) or 1, tonumber(d.total) or 3) else "COACH BONES \u{00B7} " .. tostring(d.step) .. "/" .. tostring(d.total)
	local need = tonumber(d.need) or 1
	progress.Text = if need > 1 and ArenaSigns.on then "" elseif need > 1 then tostring(d.word) .. " " .. tostring(d.count or 0) .. "/" .. need else ""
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
	if ArenaSigns.on then
		-- (the mouse stands where the count was: the count goes on the top line's dots)
		lessonStep.Text = ArenaSigns.dots(count, need)
	else
		progress.Text = word .. " " .. count .. "/" .. need
	end
	ArenaFx.sound("click", nil, 0.5)
end

function ArenaHud.lessonTick()
	local word = lessonWord
	word.Text = if ArenaSigns.on then "\u{2705}" else "\u{2713} " .. word.Text
	ArenaFx.sound("click", nil, 0.6, 1.3)
end

-- CLASS OVER (or SKIP): relaxed, fists down, no block, the normal camera, controls and HUD back.
function ArenaHud.lessonDone(skipped: boolean)
	inLesson = false
	lessonData = nil
	lessonAllow = nil
	lessonCoach = nil
	coachAim = nil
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
		-- (7 Dec, T.CLASS_OVER_BANNER, owner: "remove the check mark after the tutorial") the CLASS OVER banner (a big
		-- check mark with the no-text signs) is off; the bell stays
		if (T :: any).CLASS_OVER_BANNER ~= false then
			ArenaFx.banner("CLASS OVER", T.GOLD, 2.2)
		end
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

-- SLAM2: your grab caught: `seconds` in which you neither walk, turn nor strike
function ArenaHud.hold(seconds: number)
	holdUntil = os.clock() + seconds
	busyUntil = math.max(busyUntil, holdUntil)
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
local lastYaw: number? = nil -- (SLOWDOWN) the view's yaw as this left it last frame
local function aimTrack(dt: number)
	local cam = workspace.CurrentCamera
	local c = character()
	local root = rootPart()
	if not cam or not c or not root or not squared or isOut() or ArenaHud.camRecording or (inLesson and T.LESSON_LOOK_LOCK) then
		trackTarget = nil
		lastYaw = nil
		return
	end
	local head = c:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		trackTarget = nil
		return
	end
	-- (7 Dec, T.AIM_3P replaces "first person only; third person keeps the per-press assist") third person follows
	-- too, softer (track3p), turning the view round the camera's focus instead of the eye
	local third = (cam.CFrame.Position - head.Position).Magnitude > 1.6
	if third and (not (T :: any).AIM_3P or cam.CameraType == Enum.CameraType.Scriptable) then
		trackTarget = nil
		return
	end
	local pivot = if third then cam.Focus.Position else cam.CFrame.Position
	local function spin(a: number)
		local cf0 = cam.CFrame
		cam.CFrame = CFrame.new(pivot) * CFrame.Angles(0, a, 0) * CFrame.new(-pivot) * cf0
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
		-- (2 Dec, owner) the one nearest your crosshair first, so the view and your body lock onto the same fighter
		trackTarget = crosshairTarget(root) or autoTarget()
		if trackTarget ~= nil and trackTarget == behindTarget then
			trackTarget = nil -- (the view never swings round to someone behind you; only a strike turns you)
		end
	end
	local tr = trackTarget and trackTarget:FindFirstChild("HumanoidRootPart")
	local function yawOf(cf: CFrame): number
		local lv = cf.LookVector
		return math.atan2(-lv.X, -lv.Z)
	end
	if not tr or not tr:IsA("BasePart") then
		lastYaw = yawOf(cam.CFrame)
		return
	end
	local to = tr.Position - (if third then root.Position else cam.CFrame.Position)
	local flatTo = Vector3.new(to.X, 0, to.Z)
	if flatTo.Magnitude < 0.5 then
		lastYaw = yawOf(cam.CFrame)
		return
	end
	flatTo = flatTo.Unit
	local err = math.atan2(look:Cross(flatTo).Y, look:Dot(flatTo))
	local d = device()
	local A = T.AIM :: any
	-- SLOWDOWN: near the target, part of this frame's own turning is held back
	local slow = (A.slow and A.slow[d]) or 0
	if slow > 0 and lastYaw and math.abs(err) < math.rad(A.slowArc or 9) then
		local dy = yawOf(cam.CFrame) - (lastYaw :: number)
		dy = (dy + math.pi) % (2 * math.pi) - math.pi
		spin(-dy * slow)
	end
	lastYaw = yawOf(cam.CFrame)
	if math.abs(err) < math.rad(A.deadzone) then
		return
	end
	-- ROTATIONAL assist: on a pad only while you or the target move (touch always; a mouse never: track 0)
	if A.trackMoving and A.trackMoving[d] then
		local h = humanoid()
		local moving = (h and h.MoveDirection.Magnitude > 0.1) or tr.AssemblyLinearVelocity.Magnitude > 2
		if not moving then
			return
		end
	end
	local tracks = if third and A.track3p then A.track3p else A.track
	local maxes = if third and A.trackMax3p then A.trackMax3p else A.trackMax
	local rate = (tracks[d] or tracks.pc) * (if os.clock() < boostUntil then A.boost else 1)
	local maxStep = (maxes[d] or maxes.pc) * dt
	if rate <= 0 or maxStep <= 0 then
		return
	end
	local turn = math.clamp(err * (1 - math.exp(-dt * rate)), -maxStep, maxStep)
	spin(turn)
	lastYaw = yawOf(cam.CFrame)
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
	if firstFight and squared and not firstPerson and not inLesson and not viewChosen and (T :: any).FIRST_PERSON_AUTO ~= false then
		toggleView()
	end
	-- fists down: the zoom stops short of first person
	-- (7 Dec, owner: "PlayStation is zoomed all the way in") a controller cannot zoom out like a mouse wheel or a pinch:
	-- there the camera never comes nearer than T.PAD_CAM_MIN with the fists down
	local relaxMin = if device() == "pad" then ((T :: any).PAD_CAM_MIN or 12) else 6
	if not squared and not inLesson and player.CameraMinZoomDistance < relaxMin then
		player.CameraMinZoomDistance = relaxMin
	end
	local out = isOut()
	-- HP
	local newHp = tonumber(c:GetAttribute("HP")) or hp
	if newHp < hp then
		hpFill.BackgroundColor3 = Color3.new(1, 1, 1)
		TweenService:Create(hpFill, TweenInfo.new(0.2), { BackgroundColor3 = if (T :: any).VITALS_LOOK then (T :: any).VITALS_LOOK.hp else T.RED }):Play()
		-- (7 Dec, T.LOW_HP) hit while low: now and then (not every hit) a short heavier blur
		local low = (T :: any).LOW_HP
		if low and newHp > 0 and newHp / T.HP < low.at and os.clock() >= lowPulseNext and math.random() < low.pulseChance then
			lowPulseNext = os.clock() + low.pulseGap
			lowPulseUntil = os.clock() + low.pulseTime
		end
	end
	hp = newHp
	ghostHp = if ghostHp > hp then math.max(hp, ghostHp - 40 * dt) else hp
	if (T :: any).HP_BAR_CLEAN then
		-- (7 Dec, owner: "the red must not just cut off like that on a phone") the red slides down and ends in a
		-- straight edge with a light tip, the bar's round ends kept (it was a rounded blob cut mid-segment)
		shownHp += (hp - shownHp) * math.min(1, dt * 14)
		if math.abs(hp - shownHp) < 0.05 then
			shownHp = hp
		end
		cleanFill(hpFill, shownHp / T.HP, true)
		cleanFill(hpGhost, ghostHp / T.HP, false)
	else
		hpFill.Size = UDim2.fromScale(math.clamp(hp / T.HP, 0, 1), 1)
		hpGhost.Size = UDim2.fromScale(math.clamp(ghostHp / T.HP, 0, 1), 1)
	end
	-- stamina: the server's number is the only truth (it drains the run and the block and refills). A move or a
	-- dodge pressed here shows its cost at once; within 0.4 s the server's number takes over again. (Phase 1 fix:
	-- the run used to drain only here, so the bar stayed low whenever the server's number did not change.)
	local s = tonumber(c:GetAttribute("Stamina")) or lastServerStamina
	if s ~= lastServerStamina or os.clock() - spentAt > 0.4 then
		lastServerStamina = s
		stamina = s
	end
	-- (8 Dec, T.RUN_STAMINA) the run has its own bar: an empty run bar stops the run, the fight stamina does not
	local rs = (T :: any).RUN_STAMINA
	local runLeft = if rs then (tonumber(c:GetAttribute("Run")) or rs.max) else stamina
	if running and runLeft <= 0 then
		running = false
	end
	if runFill and rs then
		runFill.Size = UDim2.fromScale(math.clamp(runLeft / rs.max, 0, 1), 1)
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
	elseif blockHeld and not blocking and c:GetAttribute("Blocking") == true then
		-- (3 Dec) still held: the server raised it again (it waits out a swing, a stun or an empty bar)
		blocking = true
		ArenaAnim.localBlocking = true
	end
	stFill.Size = UDim2.fromScale(math.clamp(stamina / T.STAMINA, 0, 1), 1)
	-- rank pill
	local rookieEnd = tonumber(player:GetAttribute("RookieEnd")) or 0
	local left = rookieEnd - workspace:GetServerTimeNow()
	if left > 0 and not inLesson then
		rankPill.Text = if ArenaSigns.on then "\u{1F6E1}" else "ROOKIE \u{00B7} PROTECTED" -- (2 Dec: until your first hit on a real player, no timer)
	else
		rankPill.Text = if ArenaSigns.on then "\u{2B50} " .. level else "LV " .. level .. " \u{00B7} " .. rank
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
	local holding = t < holdUntil
	if holding then
		speed = 0
	end
	-- (7 Dec, owner, T.LOW_HP) low on HP: a little slower and a little blurred (more the lower), back to normal above it
	local low = (T :: any).LOW_HP
	local lowK = 0
	if low and not inLesson and not isOut() and hp > 0 and hp / T.HP < low.at then
		lowK = 1 - (hp / T.HP) / low.at
		speed *= low.speed
	end
	if low then
		local cam = workspace.CurrentCamera
		local size = low.blur * lowK + (if t < lowPulseUntil and lowK > 0 then low.pulse else 0)
		if size > 0.05 and cam then
			local b = lowBlur
			if not b or b.Parent ~= cam then
				local nb = Instance.new("BlurEffect")
				nb.Name = "LowHpBlur"
				nb.Size = 0
				nb.Parent = cam
				lowBlur = nb
				b = nb
			end
			local bb = b :: BlurEffect
			bb.Enabled = true
			bb.Size += (size - bb.Size) * math.min(1, (os.clock() - lastLowAt) * 8)
		elseif lowBlur then
			(lowBlur :: BlurEffect).Size = 0;
			(lowBlur :: BlurEffect).Enabled = false
		end
		lastLowAt = os.clock()
	end
	h.WalkSpeed = speed
	h:SetStateEnabled(Enum.HumanoidStateType.Jumping, not squared and not inLesson)
	if holding then
		h.AutoRotate = false -- (the camera is on the side shot: it must not turn the body)
	elseif squared then
		h.AutoRotate = false
		-- (2 Dec, owner) aim assist turns your body to the fighter nearest your crosshair; where you look otherwise
		local look = flatLook()
		local ct = crosshairTarget(root)
		local cr = ct and ct:FindFirstChild("HumanoidRootPart") :: BasePart?
		if cr then
			local to = Vector3.new(cr.Position.X - root.Position.X, 0, cr.Position.Z - root.Position.Z)
			if to.Magnitude > 0.5 then
				look = to.Unit
			end
		end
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
	-- (2 Dec, owner) the DUCK: the eye sinks with the body, so the punch visibly passes over you (first person too)
	local ducking = os.clock() - lastDodge < T.DUCK_CAM_TIME
	if ducking then
		want -= Vector3.new(0, T.DUCK_CAM_DROP, 0)
	end
	h.CameraOffset = h.CameraOffset:Lerp(want, math.min(1, dt * (if ducking then 22 else 10)))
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
		if (T.LESSON_LOOK_LOCK or os.clock() < aimAtCoachUntil) and cam and coach and coach.Parent and cam.CameraType ~= Enum.CameraType.Scriptable then
			-- (his chest, also when he lies there: the root stays behind in a loose body)
			local r = coach:FindFirstChild("UpperTorso") or coach:FindFirstChild("HumanoidRootPart")
			if r and r:IsA("BasePart") then
				local eye = cam.CFrame.Position
				local to = r.Position + Vector3.new(0, if coach:GetAttribute("Out") == true then 0 else 0.6, 0)
				-- (7 Dec, owner: "the slam looks odd in the tutorial, maybe the lock") in the SLAM step the view holds still
				-- once he is grabbed, instead of swinging up over your head and down to your feet with his chest
				if coachAim and lessonData and lessonData.id == "Slam" and coach:GetAttribute("Out") == true then
					to = coachAim
				end
				local was = coachAim or (eye + cam.CFrame.LookVector * (to - eye).Magnitude)
				local aim = was:Lerp(to, 1 - math.exp(-dt * 14))
				coachAim = aim
				local d = aim - eye
				local flat = Vector3.new(d.X, 0, d.Z)
				if flat.Magnitude > 0.2 then
					-- (never straight down when he lies at your feet: the view would spin)
					cam.CFrame = CFrame.lookAt(eye, eye + flat + Vector3.new(0, math.clamp(d.Y, -flat.Magnitude * 2.2, flat.Magnitude * 2.2), 0))
				end
			end
		else
			coachAim = nil
		end
		if lessonData and lessonData.id == "Finish" then
			renderLesson()
		end
	end
end

-- FIRST-PERSON FEEL (2 Dec, owner: "feel every step, every head turn, every punch; look like you tryhard"). Only in
-- first person. Applied on top of the camera after it is placed (Camera + 3) and taken off again before the camera
-- module reads it next frame (Camera - 1), so nothing builds up:
--   steps   the eye dips on every footfall and sways side to side with the stride (faster when running)
--   turns   the view leans into a fast head turn
--   punches each punch kicks the view toward the punching hand and down, then springs back
local feelApplied: CFrame? = nil
local stepPhase = 0
local leanRoll = 0
local lastYaw: number? = nil
local kick = { yaw = 0, pitch = 0, roll = 0 }
local function feelKick(hand: string, heavy: boolean)
	local s = if hand == "L" then -1 else 1
	local k = if heavy then 1.7 else 1
	kick.yaw = math.rad(2.2) * s * k
	kick.pitch = math.rad(-1.6) * k
	kick.roll = math.rad(2.4) * s * k
end
ArenaHud.feelKick = feelKick
local function feelApply(dt: number)
	local cam = workspace.CurrentCamera
	local c = character()
	local root = rootPart()
	local head = c and c:FindFirstChild("Head") :: BasePart?
	if not cam or not root or not head or isOut() or (cam.CFrame.Position - head.Position).Magnitude > 1.6 or cam.CameraType == Enum.CameraType.Scriptable then
		lastYaw = nil
		return
	end
	-- steps
	local v = root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local moving = math.clamp(speed / 16, 0, 1.4)
	stepPhase += dt * (4 + speed * 0.42)
	local amp = moving
	local bobY = -math.abs(math.sin(stepPhase)) * 0.16 * amp
	local bobX = math.sin(stepPhase) * 0.07 * amp
	local stepRoll = math.sin(stepPhase) * math.rad(0.9) * amp
	-- turns: lean into the yaw rate
	local look = cam.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local rate = 0
	if lastYaw then
		local d = (yaw - lastYaw + math.pi) % (2 * math.pi) - math.pi
		rate = d / math.max(dt, 1 / 240)
	end
	lastYaw = yaw
	local want = math.clamp(-rate * 0.012, -math.rad(4), math.rad(4))
	leanRoll += (want - leanRoll) * math.min(1, dt * 10)
	-- punches: a spring back to rest
	local back = math.exp(-dt * 14)
	kick.yaw *= back
	kick.pitch *= back
	kick.roll *= back
	local cf = CFrame.new(bobX, bobY, 0) * CFrame.Angles(kick.pitch, kick.yaw, stepRoll + leanRoll + kick.roll)
	cam.CFrame = cam.CFrame * cf
	feelApplied = cf
end

function ArenaHud.start()
	bind()
	RunService:BindToRenderStep("ArenaFeelUndo", Enum.RenderPriority.Camera.Value - 1, function()
		local cam = workspace.CurrentCamera
		if feelApplied and cam then
			cam.CFrame = cam.CFrame * (feelApplied :: CFrame):Inverse()
		end
		feelApplied = nil
	end)
	RunService:BindToRenderStep("ArenaFeel", Enum.RenderPriority.Camera.Value + 3, function(dt)
		pcall(feelApply, dt)
	end)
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
			-- (a menu window open: the mouse stays free to click it)
			UserInputService.MouseBehavior = if ArenaMenus.anyOpen() or ArenaMenus.overlay or ArenaMenus.offerOpen then Enum.MouseBehavior.Default else Enum.MouseBehavior.LockCenter
		elseif not TOUCH and not squared then
			-- (3 Dec, owner: "on a computer the mouse is free while your fists are down") the lock above was never
			-- undone when the fists went down; relaxed, the mouse is always free (hold RMB to turn the camera).
			-- (3 Dec, owner: "no free mouse while recording, you cannot turn the phone") with the phone up the mouse
			-- turns the camera again, unless a menu window is open
			local menu = ArenaMenus.anyOpen() or ArenaMenus.overlay or ArenaMenus.offerOpen
			-- (7 Dec, owner: "turn the camera with right click when the fists are down") forcing Default every frame
			-- undid the camera's own lock while RMB is held, so the drag never turned it: held RMB keeps the mouse still
			local rmb = (T :: any).CLICK_NO_FISTS and not menu and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
			UserInputService.MouseBehavior = if ArenaHud.camRecording and not menu then Enum.MouseBehavior.LockCenter
				elseif rmb then Enum.MouseBehavior.LockCurrentPosition
				else Enum.MouseBehavior.Default
		end
	end)
	player.CharacterAdded:Connect(function()
		busyUntil = 0
		stunUntil = 0
		queued = nil
		running = false
		hp = T.HP
		ghostHp = T.HP
		shownHp = T.HP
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
