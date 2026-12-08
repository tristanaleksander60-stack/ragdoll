--!strict
-- RAGDOLL FIGHTS on this screen (Config.ARENA: Client/Main starts only this). Wires the Arena remote to the HUD and
-- controls (ArenaHud), the moves (ArenaAnim) and the feel (ArenaFx), and lets it snow round the camera.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local T = require(Shared:WaitForChild("Arena"):WaitForChild("ArenaTuning"))

local ArenaHud = require(script.Parent:WaitForChild("ArenaHud"))
local ArenaAnim = require(script.Parent:WaitForChild("ArenaAnim"))
local ArenaFx = require(script.Parent:WaitForChild("ArenaFx"))
local ArenaMenus = require(script.Parent:WaitForChild("ArenaMenus"))
local ArenaFeed = require(script.Parent:WaitForChild("ArenaFeed"))
local ArenaFilmed = require(script.Parent:WaitForChild("ArenaFilmed"))
local ArenaPayback = require(script.Parent:WaitForChild("ArenaPayback"))
local ArenaBoneCam = require(script.Parent:WaitForChild("ArenaBoneCam"))
local ArenaSocial = require(script.Parent:WaitForChild("ArenaSocial"))
local ArenaPit = require(script.Parent:WaitForChild("ArenaPit"))
local ArenaGuide = require(script.Parent:WaitForChild("ArenaGuide"))
local ArenaFoe = require(script.Parent:WaitForChild("ArenaFoe"))
local ArenaEyes = require(script.Parent:WaitForChild("ArenaEyes"))
local ArenaRocked = require(script.Parent:WaitForChild("ArenaRocked"))
local ArenaTagScale = require(script.Parent:WaitForChild("ArenaTagScale"))
local ArenaRespawnCam = require(script.Parent:WaitForChild("ArenaRespawnCam"))
local ArenaGetUp = require(script.Parent:WaitForChild("ArenaGetUp"))
local ArenaCalm = require(script.Parent:WaitForChild("ArenaCalm"))
local ArenaLikeAsk = require(script.Parent:WaitForChild("ArenaLikeAsk"))
local ArenaStompCam = require(script.Parent:WaitForChild("ArenaStompCam"))
local ArenaSlamGrip = require(script.Parent:WaitForChild("ArenaSlamGrip"))
local ArenaSlamCam = require(script.Parent:WaitForChild("ArenaSlamCam"))
local ArenaKoLook = require(script.Parent:WaitForChild("ArenaKoLook"))
local ArenaReplay = require(script.Parent:WaitForChild("ArenaReplay"))
local ArenaViewmodel = require(script.Parent:WaitForChild("ArenaViewmodel"))

local ArenaClient = {}

local player = Players.LocalPlayer
local myFinishers = 0 -- (3 Dec) saved finishers from Profile, +1 on each of your own FINISHED (STOMP 1/3 only before)
ArenaClient.handlers = {} :: { [string]: (any) -> () } -- shop, daily (blocks 5-6) add theirs
local lastSwingAt = -1e9 -- (OFFER_CALM) when your own last strike was confirmed by the server

-- SLAM CAM (2 Dec, owner): when you slam someone or get slammed, the camera cuts to a close side shot of the two
-- (from the slammer's side, a little low) for the lift and the impact, then hands back (first person too)
local SLAM_CAM_TIME = 1.35
local slamCamToken = 0
local function slamCam(att: Model?, vic: Model?)
	local camera = workspace.CurrentCamera
	local ar = att and att:FindFirstChild("HumanoidRootPart") :: BasePart?
	local vr = vic and vic:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not camera or not ar or not vr then
		return
	end
	slamCamToken += 1
	local token = slamCamToken
	local side = ar.CFrame.RightVector
	local was = camera.CameraType
	camera.CameraType = Enum.CameraType.Scriptable
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		if token ~= slamCamToken or t > SLAM_CAM_TIME or not ar.Parent or not vr.Parent then
			conn:Disconnect()
			if token == slamCamToken then
				camera.CameraType = if was == Enum.CameraType.Scriptable then Enum.CameraType.Custom else was
			end
			return
		end
		local mid = (ar.Position + vr.Position) / 2
		local dist = 8 - math.min(t, 0.8) * 1.5 -- a slow push in
		local eye = mid + side * dist + Vector3.new(0, 1.2, 0)
		camera.CFrame = CFrame.lookAt(eye, mid + Vector3.new(0, 0.4, 0))
		-- (first person hides your own body: show it in this shot)
		local me = player.Character
		if me then
			for _, d in me:GetDescendants() do
				if d:IsA("BasePart") or d:IsA("Decal") then
					(d :: any).LocalTransparencyModifier = 0
				end
			end
		end
	end)
end

-- Snowfall (owner 2 Dec): three particle layers that follow the camera, no Parts per flake. Far: many tiny, slow,
-- faint flakes over a wide box; mid: the main fall with a sideways drift; near: a few big soft flakes just in front.
-- Phones get about 40 % of the particles.
local SNOW_LAYERS = {
	{ name = "SnowFar", box = Vector3.new(260, 1, 260), up = 60, rate = 110, life = { 8, 11 }, speed = { 4, 6 }, size = { 0.12, 0.2 }, alpha = 0.35, drift = 2.5 },
	{ name = "SnowMid", box = Vector3.new(110, 1, 110), up = 34, rate = 70, life = { 5, 7 }, speed = { 5, 8 }, size = { 0.25, 0.4 }, alpha = 0.15, drift = 4 },
	{ name = "SnowNear", box = Vector3.new(26, 1, 26), up = 14, rate = 6, life = { 2.5, 3.5 }, speed = { 3, 5 }, size = { 0.6, 0.9 }, alpha = 0.25, drift = 1.5, ahead = 9 },
}

local function snow()
	local phone = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	local parts = {}
	for _, L in SNOW_LAYERS do
		local part = Instance.new("Part")
		part.Name = L.name
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Transparency = 1
		part.Size = L.box
		local e = Instance.new("ParticleEmitter")
		e.Rate = math.floor(L.rate * (if phone then 0.4 else 1) + 0.5)
		e.Lifetime = NumberRange.new(L.life[1], L.life[2])
		e.Speed = NumberRange.new(L.speed[1], L.speed[2])
		e.EmissionDirection = Enum.NormalId.Bottom
		e.SpreadAngle = Vector2.new(12, 12)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, L.size[1]), NumberSequenceKeypoint.new(1, L.size[2]) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, L.alpha), NumberSequenceKeypoint.new(0.85, L.alpha), NumberSequenceKeypoint.new(1, 1) })
		e.Color = ColorSequence.new(Color3.fromRGB(250, 252, 255))
		e.LightEmission = 0.15
		e.LightInfluence = 0.6
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-40, 40)
		-- a sideways drift that changes slowly (the wind)
		e.Acceleration = Vector3.new(L.drift, 0, L.drift * 0.4)
		e.Drag = 0.6
		e.Parent = part
		part.Parent = workspace.CurrentCamera
		table.insert(parts, { part = part, L = L, e = e })
	end
	local t0 = os.clock()
	local lastGust = -1
	RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local pos = cam.CFrame.Position
		local look = cam.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zero
		local w = os.clock() - t0
		for _, p in parts do
			local ahead = (p.L :: any).ahead or 0
			p.part.CFrame = CFrame.new(pos + flat * ahead + Vector3.new(0, p.L.up, 0))
		end
		-- the wind turns slowly
		-- (3 Dec, PERF: once every 2 s, not every frame of a quarter second)
		local step = math.floor(w * 4)
		if step % 8 == 0 and step ~= lastGust then
			lastGust = step
			local gust = math.sin(w * 0.23) * 1.6
			for _, p in parts do
				p.e.Acceleration = Vector3.new(p.L.drift + gust, 0, p.L.drift * 0.4 - gust * 0.5)
			end
		end
	end)
end

local function rootOf(m: any): BasePart?
	if typeof(m) == "Instance" and m:IsA("Model") then
		return m:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	return nil
end

-- RICO's FIGHT ME (patch 1): a small speech bubble on his head, in the world, only on this screen. ~180x55 px at
-- 1080p (scaled to the screen), a tail down to him, above his own nameplate; it fades as you come within 14 studs
-- and goes when you square up, he is OUT, or after `t` s.
local function fightMe(model: Model, seconds: number)
	local head = model:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return
	end
	local old = pg:FindFirstChild("FightMeBubble")
	if old then
		old:Destroy()
	end
	local cam = workspace.CurrentCamera
	local k = math.clamp((if cam then cam.ViewportSize.Y else 1080) / 1080, 0.6, 1.2)
	local g = Instance.new("BillboardGui")
	g.Name = "FightMeBubble"
	g.Adornee = head
	g.Size = UDim2.fromOffset(math.floor(180 * k), math.floor(55 * k) + 12)
	g.StudsOffset = Vector3.new(0, 3.9, 0) -- (just above his nameplate, which ends 3.6 up)
	g.SizeOffset = Vector2.new(0, 0.5) -- the tail's tip sits on that point at any distance
	g.MaxDistance = 120
	g.AlwaysOnTop = false
	g.ResetOnSpawn = false
	local box = Instance.new("TextLabel")
	box.Size = UDim2.new(1, 0, 1, -12)
	box.BackgroundColor3 = Color3.new(1, 1, 1)
	box.TextColor3 = T.INK
	box.Font = Enum.Font.FredokaOne
	box.TextScaled = true
	box.Text = "FIGHT ME!"
	box.ZIndex = 2
	box.Parent = g
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.12, 0)
	pad.PaddingBottom = UDim.new(0.12, 0)
	pad.Parent = box
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.35, 0)
	c.Parent = box
	local s = Instance.new("UIStroke")
	s.Color = T.INK
	s.Thickness = 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = box
	-- the tail: a turned square under the box, pointing down at RICO
	local tail = Instance.new("Frame")
	tail.AnchorPoint = Vector2.new(0.5, 0.5)
	tail.Position = UDim2.new(0.5, 0, 1, -14)
	tail.Size = UDim2.fromOffset(14, 14)
	tail.Rotation = 45
	tail.BackgroundColor3 = Color3.new(1, 1, 1)
	tail.BorderSizePixel = 0
	tail.ZIndex = 1
	tail.Parent = g
	local ts = Instance.new("UIStroke")
	ts.Color = T.INK
	ts.Thickness = 2
	ts.Parent = tail
	g.Parent = pg
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local me = player.Character
		local myRoot = rootOf(me)
		local r = rootOf(model)
		local gone = not model.Parent or model:GetAttribute("Out") == true or os.clock() - t0 > seconds
			or (me ~= nil and me:GetAttribute("Squared") == true)
		if gone or not r then
			conn:Disconnect()
			g:Destroy()
			return
		end
		local d = if myRoot then (myRoot.Position - (r :: BasePart).Position).Magnitude else 99
		local a = math.clamp((d - 8) / 6, 0, 1) -- 1 = solid (14+ studs), 0 = gone (8 studs)
		box.BackgroundTransparency = 1 - a
		box.TextTransparency = 1 - a
		s.Transparency = 1 - a
		tail.BackgroundTransparency = 1 - a
		ts.Transparency = 1 - a
	end)
end

local HEAVY = { Punch3 = 1, Kick = 1, Elbow = 0.6, Slam = 1, Parry = 0.3, Heavy = 1.4, DropKick = 1.3, Grab = 0.8 }

local PITCH = { Punch1 = 1.12, Punch2 = 1.02, Punch3 = 0.92, Elbow = 0.96, Kick = 0.88, Slam = 0.9, Heavy = 1, DropKick = 0.95, Grab = 1 }

-- SAY STOPS ON A HIT (8 Dec, owner: "the speech bubble must stop as soon as he is hit", T.SAY_STOP_ON_HIT). Roblox's
-- own bubble cannot be taken away, so the NPC's line hangs on an invisible anchored part kept at its head; the first
-- hit, slam or KO on that NPC destroys the part (the bubble goes with it) and no more lines show for that body.
local sayAnchors: { [Model]: BasePart } = setmetatable({}, { __mode = "k" }) :: any
local hushed: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function hush(m: any)
	if not (T :: any).SAY_STOP_ON_HIT or typeof(m) ~= "Instance" or not (m :: Instance):IsA("Model") then
		return
	end
	hushed[m] = true
	local a = sayAnchors[m]
	if a then
		sayAnchors[m] = nil
		a:Destroy()
	end
end
local function sayAnchor(m: Model, head: BasePart): BasePart
	local a = sayAnchors[m]
	if a and a.Parent then
		return a
	end
	local p = Instance.new("Part")
	p.Name = "SayAnchor"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = head.CFrame
	p.Parent = workspace
	sayAnchors[m] = p
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		if not p.Parent or not head.Parent then
			conn:Disconnect()
			if p.Parent then
				p:Destroy()
			end
			return
		end
		p.CFrame = head.CFrame
	end)
	return p
end

local function onHit(d: { [string]: any })
	local me = player.Character
	local att, vic = d.a :: Model?, d.v :: Model?
	local move = tostring(d.m)
	local heavy = (HEAVY :: any)[move] or 0
	local pos = typeof(d.p) == "Vector3" and d.p or (rootOf(vic) and (rootOf(vic) :: BasePart).Position) or Vector3.zero
	-- (owner 2 Dec night: "you must see that you hit where you aim") your own landed hit: the spark, ring and dust go
	-- where your view's centre meets the victim's body (head, chest, belly), not the middle of their root; if your
	-- view misses the body, the body point nearest your aim line
	if att == me and vic and vic:IsA("Model") then
		local cam = workspace.CurrentCamera
		if cam then
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = { vic }
			local o, look = cam.CFrame.Position, cam.CFrame.LookVector
			local hit = workspace:Raycast(o, look * 14, params)
			if hit then
				pos = hit.Position
			else
				local best, bestD = nil :: Vector3?, math.huge
				for _, bp in vic:GetChildren() do
					if bp:IsA("BasePart") and bp.Transparency < 1 then
						local t = math.clamp((bp.Position - o):Dot(look), 0, 14)
						local dd = ((o + look * t) - bp.Position).Magnitude
						if dd < bestD then
							best, bestD = bp.Position, dd
						end
					end
				end
				if best and bestD < 3 then
					pos = best
				end
			end
		end
	end
	-- (2 Dec: the KO card shows every spot you hit, or were hit, and how often)
	if not d.b and not d.parry and vic and vic:IsA("Model") and (att == me or vic == me) then
		ArenaFx.noteHit(vic, pos, if heavy >= 1 then 2 else 1)
	end
	local dir = if typeof(d.d) == "Vector3" then d.d else Vector3.new(0, 0, -1)
	local vroot = rootOf(vic)
	if d.parry then
		ArenaFx.sound("parry", vroot, 0.7)
		ArenaFx.spark(pos, true, T.CYAN)
		ArenaAnim.play(att, "Parry")
		if vic == me then
			ArenaFx.shake(0.25, 0.2)
		end
		return
	end
	ArenaAnim.hitStop(att, move)
	ArenaAnim.hitStop(vic, move)
	-- COUNTER! (the server caught them in their wind-up; its "COUNTER!" pop comes on its own): a longer freeze, a gold
	-- burst, a sharp crack over the hit, a harder shake for the two in it
	if d.c == true then
		ArenaAnim.hitStop(att, "Slam")
		ArenaAnim.hitStop(vic, "Slam")
		ArenaFx.spark(pos, true, T.GOLD)
		ArenaFx.sound("heavy", rootOf(vic), 0.6, 1.25)
		if att == me then
			task.delay(0.06, ArenaFx.shake, 0.4, 0.18)
		elseif vic == me then
			ArenaFx.haptic(0.7, 120)
		end
	end
	if not d.b then
		ArenaAnim.hit(vic, dir, heavy, move)
		if (T :: any).HIT2 and move == "DropKick" and (att == me or vic == me) then
			ArenaFx.dark(0.35)
		end
	end
	-- a HEAVY/DROP KICK sounds deeper and lands bigger than a KICK (phase 2)
	-- (2 Dec sound pass, the game's own sounds only) each strike its own pitch (jab bright, cross, hook and kick
	-- lower, heavies deepest), a low body thud under every clean heavy, a dull muffled knock on a block
	local pitch = (PITCH :: any)[move] or 1
	-- (owner 2 Dec night: "hits sound like shots") your own hits and hits on you play 2D (close and crisp, no
	-- 3D echo), everyone else's at the victim; the crack is shaped down (ArenaTuning.SOUND_SHAPE) and a licensed body
	-- thud sits under every clean hit, so a punch reads as a fist into a body
	local near = att == me or vic == me
	local at: Instance? = if near then nil else vroot
	ArenaFx.sound(if heavy >= 1 then "heavy" else "punch", at, if d.b then 0.3 elseif heavy > 1 then 0.8 else 0.55, if d.b then 1.2 * pitch elseif heavy > 1 then 0.75 * pitch else 0.92 * pitch)
	if not d.b and (T :: any).HIT_BODY_LAYER then
		ArenaFx.sound("body", at, if heavy >= 1 then 0.8 else 0.6, if heavy >= 1 then 0.85 else 1)
	end
	if not d.b and heavy >= 1 then
		ArenaFx.sound("slam", at, if heavy > 1 then 0.45 else 0.3, 1.35)
	elseif d.b then
		ArenaFx.sound("punch", at, 0.22, 0.7)
	end
	ArenaFx.spark(pos, heavy >= 1, if d.b then T.CYAN else nil)
	if heavy > 1 and not d.b then
		ArenaFx.dustRing(pos - Vector3.new(0, 2.5, 0))
	end
	-- (2 Dec combat pass) the directional camera impact, only on this confirmed hit (never on a swing that missed);
	-- light hits small, heavy hits bigger, a blocked hit half
	if (att == me or vic == me) and not d.parry then
		ArenaFoe.hit(att, vic, d.b == true) -- (the foe bar and the hit counter)
		ArenaViewmodel.impact(dir, (if d.b then 0.5 else 1) * math.max(heavy, 0.3), att == me)
	end
	local hf = (T :: any).HIT_FEEL
	if att == me and hf and not d.b then
		-- (7 Dec, T.HIT_FEEL, owner: "you must feel every punch and kick") your own clean hit lands at once: the shake
		-- on the same frame as the sound (was 0.05-0.08 s late), a firmer light hit, and a short rumble on a pad/phone
		ArenaFx.shake(if heavy > 1 then 0.5 elseif heavy >= 1 then 0.35 else hf.shake, 0.15)
		ArenaFx.haptic(if heavy >= 1 then 0.7 else hf.haptic, if heavy >= 1 then 110 else 60)
		ArenaHud.traded(vic)
	elseif att == me then
		task.delay(if heavy >= 1 then 0.08 else 0.05, ArenaFx.shake, if heavy > 1 then 0.45 elseif heavy >= 1 then 0.3 else 0.12, 0.15)
		ArenaHud.traded(vic)
	elseif vic == me then
		task.delay(0.05, ArenaFx.shake, 0.15 + 0.25 * heavy, 0.2)
		ArenaFx.hurt(if d.b then 0.3 else 0.6 + 0.4 * heavy)
		ArenaFx.haptic(0.4, 80)
		ArenaHud.traded(att)
	end
end

function ArenaClient.start()
	local remote = Net.event(Net.Names.Arena)
	local gui = ArenaHud.build()
	ArenaHud.ask = function(kind: string, arg: any?)
		remote:FireServer(kind, arg)
	end
	ArenaFx.start(gui)
	ArenaMenus.start(gui)
	ArenaPayback.start(gui)
	ArenaBoneCam.start(gui)
	ArenaBoneCam.ask = ArenaHud.ask
	ArenaMenus.ask = ArenaHud.ask
	ArenaSocial.ask = ArenaHud.ask
	ArenaPit.ask = ArenaHud.ask
	ArenaSocial.start(gui)
	ArenaPit.start(gui)
	-- (the extras must never stop the fight's own input from binding below: each starts on its own)
	for name, start in { ArenaGuide = ArenaGuide.start, ArenaFoe = ArenaFoe.start, ArenaRocked = ArenaRocked.start, ArenaTagScale = ArenaTagScale.start, ArenaRespawnCam = ArenaRespawnCam.start, ArenaGetUp = ArenaGetUp.start, ArenaKoLook = ArenaKoLook.start, ArenaReplay = ArenaReplay.start, ArenaCalm = ArenaCalm.start, ArenaLikeAsk = ArenaLikeAsk.start } :: { [string]: (ScreenGui) -> () } do
		local ok, err = pcall(start, gui)
		if not ok then
			warn("[ArenaClient] " .. name .. " " .. tostring(err))
		end
	end
	ArenaHud.onMenu = ArenaMenus.open
	ArenaAnim.start()
	ArenaViewmodel.start()
	ArenaHud.start()
	if T.TREE_GIFT then
		require(script.Parent:WaitForChild("ArenaTreeGift")).start() -- (8 Dec) the sign over the gift pile under the tree
	end
	local h = ArenaClient.handlers
	h.Profile = function(a)
		if type(a.finishers) == "number" then
			myFinishers = math.max(myFinishers, a.finishers)
		end
		ArenaHud.setProfile(a)
		ArenaMenus.setProfile(a)
		ArenaGuide.setProfile(a)
	end
	h.Cash = function(a)
		ArenaHud.cash(tonumber(a.n) or 0, a.why)
	end
	-- (7 Dec, owner: "the STARTER PACK and buy-next-gloves cards only once you have not been in a fight for 3 s") these
	-- cards wait until T.OFFER_CALM s have gone by with no swing of yours, no hit on you and you on your feet; a newer
	-- card replaces a waiting one, and one still waiting after 5 minutes is dropped
	local CALM_KINDS = { starter = true, gloves = true, shop = true }
	local offerToken = 0
	h.Offer = function(a)
		if (T :: any).SHOP_CARDS_OFF and type(a) == "table" and CALM_KINDS[a.kind] then
			return -- (8 Dec, T.SHOP_CARDS_OFF: no STARTER PACK / NEW GLOVES / OPEN SHOP card)
		end
		offerToken += 1
		local calm = (T :: any).OFFER_CALM or 0
		if calm <= 0 or type(a) ~= "table" or not CALM_KINDS[a.kind] then
			ArenaMenus.offer(a)
			return
		end
		local mine = offerToken
		task.spawn(function()
			local quietSince = os.clock()
			local lastHp: number? = nil
			local gaveUp = os.clock() + 300
			while offerToken == mine and os.clock() < gaveUp do
				local c = player.Character
				local hp = c and tonumber(c:GetAttribute("HP"))
				if not c or c:GetAttribute("Out") == true or (hp and lastHp and hp < lastHp) or os.clock() - lastSwingAt < calm then
					quietSince = os.clock()
				end
				lastHp = hp
				if os.clock() - quietSince >= calm then
					ArenaMenus.offer(a)
					return
				end
				task.wait(0.1)
			end
		end)
	end
	h.Goal = function(a)
		ArenaGuide.setGoal(a)
		ArenaHud.setGoal(a)
	end
	-- (7 Dec, economy #1 / #2) big gold notices in the middle: one after the other, never on top of each other
	local centerFree = 0
	local function bigGold(text: string, seconds: number)
		local t = os.clock()
		local at = math.max(t, centerFree)
		centerFree = at + seconds
		task.delay(at - t, function()
			ArenaFx.center(text, Color3.fromHex("FFC83D"), seconds)
			centerFree = math.max(centerFree, os.clock() + seconds)
			ArenaFx.sound("bell", nil, 0.5, 1.2)
			ArenaFx.sound("cash", nil, 0.7)
		end)
	end
	h.NewGloves = function(a)
		bigGold("NEW GLOVES! " .. tostring(a.name), 3)
	end
	h.LevelUp = function(a)
		local lv = tonumber(a.lv) or 0
		if a.big == true then
			bigGold("LEVEL " .. lv .. "! " .. tostring(a.rank) .. " RANK", 3.5)
		else
			bigGold("LEVEL " .. lv .. "!", 2.2)
		end
	end
	h.Toast = function(a)
		-- (3 Dec: a big one is the gold notice, not a banner over the middle of the screen)
		ArenaHud.toast(tostring(a.text), a.color, a.big == true)
	end
	h.Pop = function(a)
		if typeof(a.p) == "Vector3" then
			ArenaFx.pop(a.p, tostring(a.t), Color3.fromHex(tostring(a.c or "FFFFFF")), 0.9)
		end
	end
	h.Swing = function(a)
		if a.a == player.Character then
			lastSwingAt = os.clock()
			ArenaFeed.fight() -- (T.FEED_HOLD)
			ArenaHud.moveConfirmed(tostring(a.m))
		end
		if a.a ~= player.Character then
			if a.m == "Stomp" then
				ArenaSlamCam.foot(a.a) -- (a foot over you: the KO camera sinks to the ground)
			end
			ArenaAnim.play(a.a, tostring(a.m))
			local r = rootOf(a.a)
			if r and a.m ~= "Taunt" then
				local big = a.m == "Kick" or a.m == "Heavy" or a.m == "DropKick" or a.m == "Grab"
				ArenaFx.sound("whoosh", r, 0.25, if big then 0.8 else 1.1)
			end
			-- (2 Dec, fight polish 3) the heavy moves glow while they wind up, so you see them coming and can duck
			local mv = (T.MOVES :: any)[tostring(a.m)]
			if mv and (a.m == "Heavy" or a.m == "Kick" or a.m == "DropKick" or a.m == "Slam" or a.m == "Grab") and typeof(a.a) == "Instance" then
				ArenaFx.telegraph(a.a :: Model, mv.startup)
			end
		end
	end
	h.Windup = function(a)
		ArenaAnim.windup(a.a, tonumber(a.t) or 0.6)
		local r = rootOf(a.a)
		if r then
			ArenaFx.pop(r.Position + Vector3.new(0, 5, 0), "!", T.GOLD, 1.3)
		end
	end
	h.Dodge = function(a)
		if a.a == player.Character then
			ArenaFeed.fight() -- (T.FEED_HOLD)
			ArenaHud.moveConfirmed("Dodge")
		end
		if a.a ~= player.Character then
			ArenaAnim.play(a.a, "Dodge")
		end
	end
	h.Hit = function(d)
		hush(d.v) -- (T.SAY_STOP_ON_HIT)
		if d.a == player.Character or d.v == player.Character then
			ArenaFeed.fight() -- (T.FEED_HOLD)
		end
		onHit(d)
	end
	-- (3 Dec) a SLAM or GRAB is coming at you: DODGE flashes, and "DODGE!" pops over the one grabbing
	h.Incoming = function(a)
		ArenaHud.nudge("DODGE")
		local r = rootOf(a.a)
		if r then
			local UIS = game:GetService("UserInputService")
			local key = if UIS.TouchEnabled and not UIS.MouseEnabled then "" elseif UIS.GamepadEnabled and not UIS.KeyboardEnabled then " [A]" else " [SPACE]"
			ArenaFx.pop(r.Position + Vector3.new(0, 5, 0), "DODGE!" .. key, T.CYAN, 1.3)
		end
		ArenaFx.haptic(0.4, 60)
	end
	h.Knock = function(a)
		if typeof(a.dv) == "Vector3" then
			ArenaHud.knock(a.dv, tonumber(a.stun) or 0.2)
		end
	end
	h.KO = function(a)
		hush(a.v) -- (T.SAY_STOP_ON_HIT)
		if a.a == player.Character or a.v == player.Character then
			ArenaFeed.fight() -- (T.FEED_HOLD)
		end
		if a.v ~= nil and a.v == Players.LocalPlayer.Character then
			ArenaMenus.close() -- (an open menu hides the HUD, and GET UP is in it)
			if (T :: any).KO2 then
				ArenaKoLook.ko()
				ArenaSlamCam.knocked()
			else
				pcall(ArenaEyes.knockedOut) -- (your eyes shut and open again on the ground)
			end
			ArenaReplay.ko(a.a, tostring(a.m))
			ArenaFx.setKnocked(true)
		elseif (T :: any).KO2 and a.a ~= nil and a.a == player.Character then
			ArenaKoLook.impact(T.KO_IMPACT_ATT)
		end
		if (T :: any).KO2 then
			ArenaSlamCam.eyes(a.v, true)
			local r = rootOf(a.v)
			if r then
				ArenaFx.spark(r.Position, true, Color3.new(1, 1, 1)) -- (white sparks at the blow)
			end
		end
		ArenaFx.ko(a)
		ArenaFoe.ko(a.v)
		if type(a.fx) == "string" and a.fx ~= "Stars" then
			ArenaMenus.koFx(a.fx, a.v)
		end
	end
	h.Daily = function(a)
		ArenaMenus.setDaily(a)
	end
	-- GET BACKUP (2 Dec): after your first respawn, invite a friend for cash (ArenaBackupUI)
	h.Backup = function(a)
		require(script.Parent:WaitForChild("ArenaBackupUI")).show(a)
	end
	h.Slam = function(a)
		hush(a.v) -- (T.SAY_STOP_ON_HIT)
		if a.a == player.Character or a.v == player.Character then
			ArenaFeed.fight() -- (T.FEED_HOLD)
		end
		local me = player.Character
		if (T :: any).SLAM2 and a.g ~= true then
			-- SLAM2 (7 Dec): the lift starts for everyone now that it caught; both fighters see it from the low side
			ArenaAnim.play(a.a, "SlamLift")
			-- (7 Dec, T.SLAM_HIP) the slammer's hands on the hips the whole way up and down
			pcall(ArenaSlamGrip.grip, a.a, a.v, T.SLAM_RISE + T.SLAM_DROP + 0.05)
			if me ~= nil and a.a == me then
				ArenaHud.hold(T.SLAM_RISE + T.SLAM_DROP + T.SLAM_KNEEL)
			end
			-- (7 Dec, owner: "only the one being slammed sees it in third person, except in the tutorial",
			-- T.SLAM_CAM_VICTIM; replaces the side shot on both fighters' screens) the slammer keeps first person
			local cut = a.v == me or (a.a == me and (not (T :: any).SLAM_CAM_VICTIM or ArenaHud.isLesson()))
			if me ~= nil and cut then
				ArenaSlamCam.slam(a.a, a.v)
			end
			local vr = rootOf(a.v)
			if vr then
				ArenaFx.sound("whoosh", vr, 0.4, 0.85)
				task.delay(T.SLAM_RISE, ArenaFx.sound, "whoosh", vr, 0.6, 0.6)
			end
			return
		end
		if a.a ~= player.Character then
			ArenaAnim.play(a.a, if a.g == true then "Grab" else "Slam")
		end
		-- (2 Dec, owner) the side shot is the SLAMMED one's view; the slammer keeps their own camera (except in the
		-- tutorial, where it shows what a slam does)
		if me ~= nil and (a.v == me or (a.a == me and ArenaHud.isLesson())) and typeof(a.a) == "Instance" and typeof(a.v) == "Instance" then
			slamCam(a.a, a.v)
		end
		local r = rootOf(a.v)
		if r then
			ArenaFx.sound("whoosh", r, 0.5, 0.7)
		end
	end
	-- HIT2: a DROP KICK put someone on the floor: the thud and dust when the body comes down; your own body from above
	h.Floored = function(a)
		if a.v ~= nil and a.v == player.Character then
			ArenaSlamCam.floored()
		end
		task.delay(0.4, function()
			local r = rootOf(a.v)
			if r then
				ArenaFx.dustRing(r.Position + Vector3.new(0, 1.8, 0)) -- (the ring is drawn under a standing root)
				ArenaFx.sound("body", r, 0.7, 0.75)
			end
		end)
	end
	h.SlamLand = function(a)
		if typeof(a.p) ~= "Vector3" then
			return
		end
		-- THE SLAM (V2 spec 2): the impact scaled to who you are (ArenaFx), a hit-stop for the two in it, and the
		-- server-wide notice top right when a player was in it
		ArenaFx.slamLand(a)
		local me = player.Character
		if me ~= nil and (a.a == me or a.v == me) then
			ArenaAnim.hitStop(a.a, "Slam")
			ArenaAnim.hitStop(a.v, "Slam")
			if typeof(a.v) == "Instance" and (a.v :: Instance):IsA("Model") then
				ArenaFx.noteSlam(a.v :: Model) -- (the KO card shows the smashed back)
			end
		end
		if a.pl and not a.small then
			ArenaHud.toast(string.upper(tostring(a.an or "")) .. " SLAMMED " .. string.upper(tostring(a.vn or "")) .. "!", if a.ko then "FF3B3B" else "FFC83D")
		end
	end
	-- WALL BOUNCE (server-confirmed): a thud and dust where the body hit the wall, a shake if it was close
	h.Wall = function(a)
		if typeof(a.p) ~= "Vector3" then
			return
		end
		ArenaFx.dustRing(a.p)
		ArenaFx.spark(a.p, true, nil)
		ArenaFx.sound("heavy", rootOf(a.v), 0.7, 0.6)
		ArenaFx.pop(a.p + Vector3.new(0, 2, 0), "WALL!", T.GOLD, 1.1)
		local myRoot = rootOf(player.Character)
		if myRoot and (myRoot.Position - a.p).Magnitude < 30 then
			ArenaFx.shake(0.2, 0.15)
		end
	end
	h.Finish = function(a)
		local r = rootOf(a.v)
		if r then
			ArenaFx.sound("heavy", r, 0.9, 0.7)
			ArenaFx.dustRing(r.Position)
			pcall(ArenaFx.groundCrack, r.Position, a.v)
			ArenaFx.pop(r.Position + Vector3.new(0, 4, 0), "FINISHED", T.GOLD, 1.4)
		end
		local me = player.Character
		if a.a == me then
			myFinishers += 1
			ArenaFx.banner("FINISHED!", T.GOLD, 1.2)
			ArenaLikeAsk.happy("finish") -- (T.LIKE_ASK: a happy moment)
			ArenaFx.shake(0.4, 0.2)
			pcall(ArenaStompCam.play, a.v, true) -- (first person: see it in third, no HUD)
			ArenaKoLook.impact(T.FINISH_IMPACT)
		elseif a.v == me then
			-- (8 Dec, T.FILMED_VIEW) someone filmed it with BONE CAM: their footage instead of the replay, no HUD and no
			-- banner; the respawn and its PAYBACK come after it as always
			local filmed = (T :: any).FILMED_VIEW and typeof(a.fc) == "Instance" and (a.fc :: Instance):IsA("Model")
			if not filmed then
				ArenaKoLook.finished()
			end
			ArenaSlamCam.finished()
			ArenaGetUp.finished()
			ArenaCalm.finished()
			if filmed then
				pcall(ArenaFilmed.play, a.fc, tostring(a.fb or ""), tonumber(a.ft) or 0)
			else
				ArenaReplay.finished(a.a)
			end
			ArenaFx.shake(0.6, 0.3)
			ArenaFx.haptic(1, 220)
			if ArenaFeed.on then
				ArenaFeed.say(tostring(a.an or "") .. " FINISHED YOU")
			end
			if not filmed then
				ArenaFx.banner("FINISHED BY " .. string.upper(tostring(a.an or "")), T.RED, 1.4)
			end
		end
	end
	-- STOMP x3 (2 Dec, owner): a stomp that did not finish yet: a thud, dust and "STOMP 1/3" over the body for
	-- everyone; the one stomping gets a jolt; the one on the ground gets the big moment (ArenaGetUp.stomped)
	h.Stomp = function(a)
		if a.a == player.Character or a.v == player.Character then
			ArenaFeed.fight() -- (T.FEED_HOLD: stomping someone, or being stomped)
		end
		local r = rootOf(a.v)
		-- (8 Dec, T.STOMP_HEAD) the thud and the dust at the head, where the foot comes down
		local hd = (T :: any).STOMP_HEAD and typeof(a.v) == "Instance" and (a.v :: Instance):FindFirstChild("Head")
		if hd and hd:IsA("BasePart") then
			r = hd :: any
		end
		local n, need = tonumber(a.n) or 1, tonumber(a.need) or T.STOMPS_TO_FINISH
		local slammed = need == 0 -- (SLAM STOMP, 3 Dec: a stomp on someone lying from a slam, not a finish count)
		if r then
			pcall(ArenaFx.cashBurst, r.Position, a.v) -- (8 Dec, T.STOMP_CASH_FX: dollars fly out of every stomp)
		end
		if a.after then
			-- (8 Dec, T.STOMP_UNTIL_GONE) a stomp on a finished body: thud and dust, no words, nothing on the one down
			if r then
				ArenaFx.sound("heavy", r, 0.8, 0.75)
				ArenaFx.dustRing(r.Position)
			end
			if a.a == player.Character then
				ArenaFx.shake(0.25, 0.15)
				ArenaFx.haptic(0.5, 60)
			end
			return
		end
		if r then
			ArenaFx.sound("heavy", r, 0.8, 0.75)
			ArenaFx.dustRing(r.Position)
			-- (3 Dec, owner: "remove STOMP 1/3; only until you have stomped one out") the count over the body teaches
			-- the 3 stomps; once you have finished someone (saved `finishers`) it is gone, the thud and dust stay
			local learn = not (T :: any).STOMP_COUNT_LEARN or myFinishers < 1
			if slammed then
				ArenaFx.pop(r.Position + Vector3.new(0, 4, 0), "STOMP!", T.RED, 1.2)
			elseif learn then
				ArenaFx.pop(r.Position + Vector3.new(0, 4, 0), "STOMP " .. n .. "/" .. need, T.RED, 1.1 + 0.15 * n)
			end
		end
		local me = player.Character
		if a.a == me then
			ArenaFx.shake(0.25, 0.15)
			ArenaFx.haptic(0.5, 60)
			pcall(ArenaStompCam.play, a.v, false)
		elseif a.v == me and slammed then
			ArenaFx.shake(0.35, 0.2)
		elseif a.v == me then
			pcall(ArenaGetUp.stomped, n, need, a.an, T.STOMP_HOLD)
		end
	end
	-- SECOND WIND coming (the server rolled it at the KO): "GETTING UP!" over the body for everyone (finish him
	-- now), and for the one on the ground their eyes blink back open
	-- PERFECT DUCK: the striker hangs in their whiffed strike for a beat (everyone sees it); the one who ducked gets
	-- the slow-motion look and a whoosh; the striker a small jolt
	h.Perfect = function(a)
		local me = Players.LocalPlayer.Character
		if typeof(a.a) == "Instance" and (a.a :: Instance):IsA("Model") then
			ArenaAnim.freeze(a.a :: Model, math.min(tonumber(a.t) or 0.45, 0.35))
		end
		if me ~= nil and a.v == me then
			pcall(ArenaFx.slowmo)
			ArenaFx.sound("whoosh", nil, 0.7, 0.8)
		elseif me ~= nil and a.a == me then
			ArenaFx.shake(0.2, 0.2)
		end
	end
	h.Stirring = function(a)
		local r = rootOf(a.v)
		if r then
			ArenaFx.pop(r.Position + Vector3.new(0, 3, 0), "GETTING UP!", T.CYAN, 1)
		end
		if not (T :: any).KO2 and a.v ~= nil and a.v == Players.LocalPlayer.Character then
			pcall(ArenaEyes.knockedOut)
		end
	end
	h.GetUp = function(a)
		if a == nil then
			ArenaHud.getUp()
			return
		end
		if a.v ~= nil and a.v == Players.LocalPlayer.Character then
			ArenaFx.setKnocked(false)
			ArenaGetUp.up() -- (the HUD comes back)
		end
		ArenaSlamCam.eyes(a.v, false)
		if typeof(a.v) == "Instance" then
			ArenaFx.blink(a.v, tonumber(a.t) or 1.5)
			ArenaAnim.play(a.v, "GetUp")
		end
	end
	h.Lesson = function(a)
		ArenaMenus.close() -- (no SHOP/BAG/DAILY during the lesson)
		ArenaHud.lesson(a)
	end
	-- GET UP: you are down; the HUD goes and (when you can still get up) the GET UP button comes
	h.Downed = function(a)
		ArenaGetUp.down(a)
	end
	h.Payback = function(a)
		ArenaPayback.open(a)
	end
	h.PaybackAim = function(a)
		ArenaPayback.aim(a)
	end
	h.PaybackDone = function(a)
		ArenaPayback.done(a)
		ArenaLikeAsk.happy("payback")
	end
	h.PaybackEnd = function(_a)
		ArenaPayback.stop()
	end
	for _, k in { "CamOn", "CamDenied", "CamScore", "CamPosted", "PhoneOn", "PhoneOff" } do
		h[k] = function(a)
			ArenaBoneCam.handle(k, a)
		end
	end
	for _, k in { "Card", "Invite", "InviteGone", "Rival", "PartyState" } do
		h[k] = function(a)
			ArenaSocial.handle(k, a)
		end
	end
	for _, k in { "PitInfo", "Board", "PitVote", "PitVotes", "PitRound", "PitFight", "PitRoundEnd", "PitResult", "PitEnd" } do
		h[k] = function(a)
			ArenaPit.handle(k, a)
		end
	end
	-- (2 Dec) an NPC line in Roblox's own bubble chat (TextChatService), over the NPC's head, as any player's chat
	h.Say = function(a)
		local m = a.a
		if typeof(m) ~= "Instance" or not (m :: Instance):IsA("Model") or type(a.t) ~= "string" then
			return
		end
		local head = (m :: Model):FindFirstChild("Head")
		if not head then
			return
		end
		if hushed[m :: Model] then
			return -- (T.SAY_STOP_ON_HIT: he was hit; no more lines from this body)
		end
		pcall(function()
			local tcs = game:GetService("TextChatService")
			local cfg = tcs:FindFirstChildOfClass("BubbleChatConfiguration")
			if cfg and not cfg.Enabled then
				cfg.Enabled = true
			end
			local on: Instance = head
			if (T :: any).SAY_STOP_ON_HIT and head:IsA("BasePart") then
				on = sayAnchor(m :: Model, head)
			end
			tcs:DisplayBubble(on :: any, a.t)
		end)
	end
	h.FightMe = function(a)
		if typeof(a.a) == "Instance" and (a.a :: Instance):IsA("Model") then
			fightMe(a.a :: Model, tonumber(a.t) or 20)
		end
	end
	h.LessonCount = function(a)
		ArenaHud.lessonCount(tonumber(a.count) or 0, tonumber(a.need) or 1)
	end
	h.LessonTick = function(_a)
		ArenaHud.lessonTick()
	end
	h.LessonDone = function(a)
		ArenaHud.lessonDone(a.skipped == true)
	end
	remote.OnClientEvent:Connect(function(kind: unknown, arg: any)
		if type(kind) ~= "string" then
			return
		end
		local fn = h[kind]
		if fn then
			local ok, err = pcall(fn, if type(arg) == "table" then arg else arg)
			if not ok then
				warn("[ArenaClient] " .. kind .. ": " .. tostring(err))
			end
		end
	end)
	player.CharacterAdded:Connect(function(character)
		local cam = workspace.CurrentCamera
		local hum = character:WaitForChild("Humanoid", 10)
		if cam and hum then
			cam.CameraType = Enum.CameraType.Custom
			cam.CameraSubject = hum :: Humanoid
		end
	end)
	snow()
	pcall(function()
		require(script.Parent:WaitForChild("ColdBreath")).start() -- (2 Dec) a cold puff from every mouth nearby
	end)
	pcall(function()
		require(script.Parent:WaitForChild("MobilePerf")).start() -- (2 Dec) phones: fewer lamps lit, no bloom, shorter tags
	end)
	-- (2 Dec, owner) knocked OUT: your world drains to grey while you lie there, the colour comes back with you
	-- (KO2: ArenaKoLook does it, and only for a KO: on the floor with life left you keep your colours)
	if not (T :: any).KO2 then
		local TweenService = game:GetService("TweenService")
		local grey = Instance.new("ColorCorrectionEffect")
		grey.Name = "OutGrey"
		grey.Enabled = true
		grey.Parent = game:GetService("Lighting")
		local was = false
		RunService.Heartbeat:Connect(function()
			local c = player.Character
			local out = c ~= nil and c:GetAttribute("Out") == true and c:GetAttribute("Fighter") == true
			if out ~= was then
				was = out
				TweenService:Create(grey, TweenInfo.new(if out then 0.6 else 0.35), {
					Saturation = if out then -1 else 0,
					Contrast = if out then 0.15 else 0,
					Brightness = if out then -0.06 else 0,
				}):Play()
			end
		end)
	end
	-- (3 Dec) the device, for the visit row (ArenaVisits): touch / pad / pc
	local UIS = game:GetService("UserInputService")
	remote:FireServer("Hello", if UIS.TouchEnabled and not UIS.MouseEnabled then "touch" elseif UIS.GamepadEnabled and not UIS.KeyboardEnabled then "pad" else "pc")
	-- (3 Dec, PERF for the visit row) at 45 s and then every 60 s: "<fps>_<memory MB>_<boot s>_<shop opens>", fps
	-- averaged over the last 5 s, boot = the game's run time when this script said Hello (load + loading screen)
	local boot = math.floor(time())
	task.spawn(function()
		local Stats = game:GetService("Stats")
		local RS = game:GetService("RunService")
		task.wait(40)
		while player.Parent do
			local frames, t0 = 0, os.clock()
			local conn = RS.RenderStepped:Connect(function()
				frames += 1
			end)
			task.wait(5)
			conn:Disconnect()
			local fps = math.floor(frames / math.max(os.clock() - t0, 0.1) + 0.5)
			local mem = math.floor(Stats:GetTotalMemoryUsageMb())
			local shops = tonumber(player:GetAttribute("ShopOpens")) or 0
			-- (7 Dec, OPTIMISE 1) the data this screen receives now (Stats.DataReceiveKbps as Roblox gives it), the
			-- row's `net`; 0 if a game script may not read it
			local okNet, kbps = pcall(function()
				return (Stats :: any).DataReceiveKbps :: number
			end)
			local net = if okNet and type(kbps) == "number" then math.floor(kbps + 0.5) else 0
			remote:FireServer("Perf", string.format("%d_%d_%d_%d_%d", math.clamp(fps, 0, 999), math.clamp(mem, 0, 99999), math.clamp(boot, 0, 9999), math.clamp(shops, 0, 999), math.clamp(net, 0, 99999)))
			task.wait(55)
		end
	end)
end

return ArenaClient
