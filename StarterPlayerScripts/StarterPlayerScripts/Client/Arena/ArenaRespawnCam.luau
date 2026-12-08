--!strict
-- RESPAWN CAMERA (2 Dec, owner: "when you respawn it should be like GTA: you see the whole map from above and it
-- cuts down in flashes to where you stand, so you can see where PAYBACK is"). After a real death (the old body went
-- while it was still OUT) the camera starts high over your spawn looking straight down, then
-- cuts closer in three hard steps with a white flash and a whoosh, drifting slowly while it holds, and hands the
-- camera back. (7 Dec, owner) With someone to PAY BACK it starts over THEM: T.PAYBACK_AIM s sinking towards the target from
-- above, then the first cut to high over your own spawn; their sign stays on top through all of it. Every join plays it once too (after the loading screen). The PAYBACK marker draws on top (AlwaysOnTop), so it shows from up there. Cheap: one render bind.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaFx = require(script.Parent:WaitForChild("ArenaFx"))
local ArenaPayback = require(script.Parent:WaitForChild("ArenaPayback"))
local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net")) :: any
local remote = Net.event(Net.Names.Arena)

-- (7 Dec, owner: "you cannot press any buttons or walk while you are in the air spawning") T.INTRO_LOCK: while the
-- intro flies no walking (the controls are off), no keys, pad buttons or clicks reach the game (a high sink action
-- and a see-through cover over every button); the server drops the intents too (ArenaMain)
local CAS = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local LOCK = "ArenaIntroLock"
local cover: ScreenGui? = nil
local function controls(): any
	-- (7 Dec playtest: this game has no PlayerModule (the engine runs the controls), and WaitForChild without a time
	-- waited forever: lockInput never got past here, so neither the lock nor the "Intro" message to the server ran)
	local ok, c = pcall(function()
		local ps = Players.LocalPlayer:FindFirstChild("PlayerScripts")
		local mod = ps and ps:FindFirstChild("PlayerModule")
		if not mod or not mod:IsA("ModuleScript") then
			return nil
		end
		local pm = require(mod) :: any
		return pm:GetControls()
	end)
	return if ok then c else nil
end
local lockToken = 0
local function lockInput(on: boolean)
	if not (T :: any).INTRO_LOCK then
		return
	end
	lockToken += 1
	if on then
		-- (never stuck: unlocked anyway after the longest intro)
		local mine = lockToken
		task.delay(((T :: any).INTRO_SHIELD_MAX or 10) + 2, function()
			if lockToken == mine then
				lockInput(false)
			end
		end)
	end
	local c = controls()
	if c then
		pcall(function()
			if on then
				c:Disable()
			else
				c:Enable()
			end
		end)
	end
	if on then
		CAS:BindActionAtPriority(LOCK, function()
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 1000, Enum.UserInputType.Keyboard, Enum.UserInputType.MouseButton1, Enum.UserInputType.MouseButton2, Enum.UserInputType.Gamepad1)
		GuiService.SelectedObject = nil
		if not cover then
			local g = Instance.new("ScreenGui")
			g.Name = "IntroLock"
			g.DisplayOrder = 1000
			g.IgnoreGuiInset = true
			g.ResetOnSpawn = false
			local b = Instance.new("TextButton")
			b.Size = UDim2.fromScale(1, 1)
			b.BackgroundTransparency = 1
			b.Text = ""
			b.AutoButtonColor = false
			b.Selectable = false
			b.Parent = g
			g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
			cover = g
		end
		(cover :: ScreenGui).Enabled = true
	else
		CAS:UnbindAction(LOCK)
		if cover then
			(cover :: ScreenGui).Enabled = false
		end
	end
end

-- (7 Dec, T.INTRO_SHIELD) tell the server the intro is flying (nobody can hit the body) or has landed
local function shield(on: boolean)
	lockInput(on)
	if (T :: any).INTRO_SHIELD then
		pcall(function()
			remote:FireServer("Intro", on)
		end)
	end
end

local ArenaRespawnCam = {}

local player = Players.LocalPlayer
local STEPS = { { h = 280, hold = 0.7 }, { h = 120, hold = 0.5 }, { h = 45, hold = 0.45 }, { h = 16, hold = 0.35 } }
local flash: Frame? = nil
local running = 0
local sign: Part? = nil -- over the one to pay back, while a flight runs

-- (8 Dec, owner: "a second before the spawn you see it from the ground, before the GTA spawn") T.SPAWN_HOLD: from the
-- moment a new body appears, the camera already sits at the flight's first shot (high above, the body hidden) until
-- play() takes over, so the 0.3 s+ of waits before the flight (the lesson check, the body's placing) never show the
-- engine's ground camera. If no flight comes (the lesson), the normal camera comes back. false = the old way.
local holdChar: Model? = nil
local function holdRelease(restore: boolean)
	local char = holdChar
	if not char then
		return
	end
	holdChar = nil
	RunService:UnbindFromRenderStep("ArenaRespawnHold")
	if restore then
		for _, d in char:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				(d :: any).LocalTransparencyModifier = 0
			end
		end
		local cam = workspace.CurrentCamera
		if cam then
			cam.CameraType = Enum.CameraType.Custom
			local hum = char:FindFirstChildOfClass("Humanoid")
			if hum then
				cam.CameraSubject = hum
			end
		end
	end
end
local function holdHigh(char: Model)
	if (T :: any).SPAWN_HOLD == false then
		return
	end
	holdChar = char
	local t0 = os.clock()
	RunService:UnbindFromRenderStep("ArenaRespawnHold")
	RunService:BindToRenderStep("ArenaRespawnHold", Enum.RenderPriority.Camera.Value + 1, function()
		if holdChar ~= char or not char.Parent or os.clock() - t0 > 20 then
			if holdChar == char then
				holdRelease(true) -- (a flight that never came: never leave the camera stuck up there)
			end
			return
		end
		local cam = workspace.CurrentCamera
		local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not cam or not root then
			return
		end
		cam.CameraType = Enum.CameraType.Scriptable
		local h = STEPS[1].h
		cam.CFrame = CFrame.lookAt(root.Position + Vector3.new(0, h, h * 0.02), root.Position)
		for _, d in char:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				(d :: any).LocalTransparencyModifier = 1
			end
		end
	end)
end

local function blink()
	local f = flash
	if not f then
		return
	end
	f.BackgroundTransparency = 0.15
	TweenService:Create(f, TweenInfo.new(0.18), { BackgroundTransparency = 1 }):Play()
	ArenaFx.sound("whoosh", nil, 0.35, 0.7)
end

-- the sign over the one to pay back, through the whole flight
local function aimSign(): (Part, UIScale)
	local p = Instance.new("Part")
	p.Name = "PaybackAim"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one
	local g = Instance.new("BillboardGui")
	g.Size = UDim2.fromOffset(190, 60)
	g.AlwaysOnTop = true
	g.LightInfluence = 0
	g.Adornee = p
	g.Parent = p
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale(0.5, 0.5)
	l.Size = UDim2.fromScale(0.8, 0.7)
	l.BackgroundColor3 = T.RED
	l.TextColor3 = Color3.new(1, 1, 1)
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.Text = "PAYBACK"
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.16, 0), UDim.new(0.16, 0)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0.08, 0), UDim.new(0.08, 0)
	pad.Parent = l
	l.Parent = g
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.4, 0)
	c.Parent = l
	local st = Instance.new("UIStroke")
	st.Color = T.INK
	st.Thickness = 3
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = l
	-- (8 Dec, owner's picture, T.PAYBACK_LOOK) the word alone: big red letters with a heavy black outline, no box
	if (T :: any).PAYBACK_LOOK then
		l.BackgroundTransparency = 1
		l.TextColor3 = (T :: any).PAYBACK_LOOK.color
		l.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		st.Thickness = (T :: any).PAYBACK_LOOK.outline
		pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 0), UDim.new(0, 0)
	end
	local s = Instance.new("UIScale")
	s.Parent = l
	p.Parent = workspace
	return p, s
end

local function play(char: Model)
	running += 1
	local me = running
	local root = char:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	local cam = workspace.CurrentCamera
	if not root or not cam or me ~= running then
		if holdChar == char then
			holdRelease(true)
		end
		return
	end
	task.wait(0.1) -- (the body is placed at its spawn first)
	shield(true)
	cam.CameraType = Enum.CameraType.Scriptable
	-- (2 Dec, owner: "you first see your arms and skin once you have landed from the GTA intro") your own body (and
	-- the first-person arms, ArenaViewmodel reads "IntroCam") stays hidden on this screen until the last cut
	player:SetAttribute("IntroCam", true)
	local function hideBody(on: boolean)
		for _, d in char:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				(d :: any).LocalTransparencyModifier = if on then 1 else 0
			end
		end
	end
	local t0 = os.clock()
	local step = 1
	local stepAt = t0
	local target = ArenaPayback.takeAim()
	local aiming = target ~= nil
	local pulse: UIScale? = nil
	local function unsign()
		if sign then
			(sign :: Part):Destroy()
			sign = nil
		end
	end
	unsign()
	if target then
		sign, pulse = aimSign()
	end
	blink()
	RunService:UnbindFromRenderStep("ArenaRespawnCam") -- (a flight still running: this one takes over)
	holdRelease(false) -- (T.SPAWN_HOLD: the flight takes the camera from here, in the same frame)
	RunService:BindToRenderStep("ArenaRespawnCam", Enum.RenderPriority.Camera.Value + 1, function()
		if me ~= running or not root.Parent then
			if me == running then
				RunService:UnbindFromRenderStep("ArenaRespawnCam")
				player:SetAttribute("IntroCam", nil)
				unsign()
				shield(false)
			end
			return
		end
		hideBody(step < #STEPS)
		if target and sign then
			local at = target();
			(sign :: Part).Position = at + Vector3.new(0, 4, 0);
			(pulse :: UIScale).Scale = 1 + 0.14 * math.sin((os.clock() - t0) * 9)
			if aiming then
				local k = (os.clock() - t0) / T.PAYBACK_AIM
				if k < 1 then
					-- from high up down towards them, nearly straight from above
					local e = 1 - (1 - k) * (1 - k)
					local h = 120 - 78 * e
					cam.CFrame = CFrame.lookAt(at + Vector3.new(0, h, h * 0.28), at)
					return
				end
				aiming = false
				stepAt = os.clock()
				blink()
			end
		end
		local s = STEPS[step]
		local held = os.clock() - stepAt
		if held >= s.hold then
			step += 1
			stepAt = os.clock()
			if step > #STEPS then
				RunService:UnbindFromRenderStep("ArenaRespawnCam")
				unsign()
				hideBody(false)
				player:SetAttribute("IntroCam", nil)
				shield(false)
				cam.CameraType = Enum.CameraType.Custom
				if hum then
					cam.CameraSubject = hum
				end
				blink()
				return
			end
			blink()
			s = STEPS[step]
			held = 0
		end
		-- straight down from high up, a little tilt and a slow turn the closer it gets
		local pos = root.Position
		local tilt = if step == #STEPS then 0.9 elseif step == 1 then 0.02 else 0.25
		local turn = (os.clock() - t0) * 0.15
		local back = Vector3.new(math.sin(turn), 0, math.cos(turn)) * (s.h * tilt)
		local drop = held * s.h * 0.08 -- (it sinks a touch while it holds)
		cam.CFrame = CFrame.lookAt(pos + back + Vector3.new(0, s.h - drop, 0), pos)
	end)
end

function ArenaRespawnCam.start(gui: ScreenGui)
	local g = Instance.new("ScreenGui")
	g.Name = "RespawnFlash"
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.DisplayOrder = 45
	pcall(function()
		(g :: any).ScreenInsets = Enum.ScreenInsets.None
	end)
	g.Parent = gui.Parent
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Active = false
	f.Parent = g
	flash = f
	-- (a real death: the old body was still OUT when it went; the server clears "WasKilled" too early to read here)
	local died = false
	player.CharacterRemoving:Connect(function(old)
		died = old:GetAttribute("Out") == true
	end)
	-- (2 Dec, owner: "you spawn with the GTA intro when you join, the 2nd time too, etc.") every join plays it once
	-- on your first body, after the loading screen (ReplicatedFirst/FirstCover sets "Loaded") has faded
	-- (7 Dec, T.INTRO_SHIELD, owner: "no drop from the sky in the tutorial, you are just there; only after it the GTA
	-- spawn") in the lesson (the server's "InLesson") no intro: it plays once on the first body after the lesson
	local useLesson = (T :: any).INTRO_SHIELD == true
	local afterLesson = false
	local function inLesson(): boolean
		if not useLesson then
			return false
		end
		local t0 = os.clock()
		while player:GetAttribute("InLesson") == nil and os.clock() - t0 < 8 do
			task.wait(0.1)
		end
		return player:GetAttribute("InLesson") == true
	end
	local joined = false
	local function join(char: Model)
		if joined then
			return
		end
		joined = true
		holdHigh(char)
		task.spawn(function()
			if inLesson() then
				afterLesson = true
				holdRelease(true)
				return
			end
			local t0 = os.clock()
			while player:GetAttribute("Loaded") ~= true and os.clock() - t0 < 15 do
				task.wait(0.1)
			end
			if char.Parent then
				play(char)
			else
				holdRelease(true)
			end
		end)
	end
	player.CharacterAdded:Connect(function(char)
		if not joined then
			join(char)
		elseif afterLesson or died then
			holdHigh(char)
			task.spawn(function()
				task.wait(0.2) -- (the server's "InLesson" for this body arrives first)
				if inLesson() then
					died = false
					holdRelease(true)
					return
				end
				afterLesson, died = false, false
				play(char)
			end)
		end
	end)
	if player.Character then
		join(player.Character)
	end
end

return ArenaRespawnCam
