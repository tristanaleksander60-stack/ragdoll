--!strict
-- RAGDOLL FIGHTS' BONE CAM (ARENA_SPEC 8, V2 spec 4). The server scores the recording, never the video: only
-- server-confirmed combat events count, and only those inside the recorder's view (within CAM_RANGE studs of their
-- head, inside the camera's frustum for the zoom in use, not behind a wall). The client tells only where it looks
-- (CamView, a unit vector, twice a second) and the zoom (CamZoom "1"/"2"/"3"). Points per event in
-- ArenaTuning.CAM_POINTS; a KO in view counts x CAM_CARD (its KO card); the fight intensity multiplier grows with the
-- events scored in the last CAM_INTENSITY_WINDOW s, so a wild fight is worth far more than a long quiet recording.
-- Stop (J again, POST, or CAM_MAX s): views / CAM_VIEWS_PER_CASH cash (rounded up), the record's `views` total.
-- One post per CAM_COOLDOWN s. ArenaMain chains the hooks (onLanded, onAvoided, onKO, onFinish) into here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaCombat = require(script.Parent:WaitForChild("ArenaCombat"))
local ArenaData = require(script.Parent:WaitForChild("ArenaData"))

local ArenaBoneCam = {}

-- (phase 6) RECORDING IMMUNITY: a recorder cannot hit or be hit (ArenaBoneCam.blocks, chained into
-- ArenaCombat.extraBlock by ArenaMain; attack/block/dodge refuse `f.recording` in ArenaCombat). A recording starts
-- only relaxed, on your feet, outside THE PIT and CAM_QUIET s after your last hit given or taken; the recorder stays
-- visible in the world. Each repeat of an event kind scores x CAM_DIMINISH less; every different kind adds
-- CAM_VARIETY_STEP to the intensity; the multiplier stays within 1.0x-3.0x. The post pays at most CAM_CASH_MAX.

type Fighter = ArenaCombat.Fighter
type Rec = {
	start: number, views: number, look: Vector3?, fov: number, recent: { number },
	counts: { [string]: number }, kinds: number, breakdown: { [string]: number },
}

local recs: { [Player]: Rec } = {}
local lastPost: { [Player]: number } = {}
local trades: { { t: number, pos: Vector3, a: Fighter, v: Fighter } } = {}
local lastBrawl = -100
local lastBelt: Fighter? = nil

local function now(): number
	return os.clock()
end

local function headOf(p: Player): BasePart?
	local c = p.Character
	local h = c and c:FindFirstChild("Head")
	return if h and h:IsA("BasePart") then h else nil
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

-- Is a world point in this recorder's shot?
local function inView(p: Player, r: Rec, pos: Vector3): boolean
	local head = headOf(p)
	local look = r.look
	if not head or not look then
		return false
	end
	local d = pos - head.Position
	local dist = d.Magnitude
	if dist > T.CAM_RANGE then
		return false
	end
	if dist > 2 then
		-- the frustum as a cone: half the vertical FOV widened to the screen's width
		local half = math.atan(math.tan(math.rad(r.fov) / 2) * T.CAM_ASPECT)
		if d.Unit:Dot(look) < math.cos(half) then
			return false
		end
		local skip = { p.Character :: Instance }
		local bots = workspace:FindFirstChild("ArenaBots")
		if bots then
			table.insert(skip, bots)
		end
		for _, q in Players:GetPlayers() do
			if q.Character then
				table.insert(skip, q.Character :: Instance)
			end
		end
		rayParams.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(head.Position, d, rayParams)
		if hit and (hit.Position - head.Position).Magnitude < dist - 2 then
			return false -- (a wall in the way)
		end
	end
	return true
end

-- A server-confirmed event at `pos`: every recorder who has it in view scores it.
function ArenaBoneCam.event(pos: Vector3, kind: string)
	local base = (T.CAM_POINTS :: any)[kind] :: number?
	if not base then
		return
	end
	local t = now()
	for p, r in recs do
		if p.Parent ~= Players or not inView(p, r, pos) then
			continue
		end
		local keep = {}
		for _, at in r.recent do
			if t - at <= T.CAM_INTENSITY_WINDOW then
				table.insert(keep, at)
			end
		end
		r.recent = keep
		-- variety: a new kind in this recording
		local seen = r.counts[kind] or 0
		if seen == 0 then
			r.kinds += 1
		end
		r.counts[kind] = seen + 1
		local mult = 1 + math.min(T.CAM_INTENSITY_MAX, #keep * T.CAM_INTENSITY_STEP + (r.kinds - 1) * T.CAM_VARIETY_STEP)
		if (T.CAM_KO_KINDS :: any)[kind] then
			mult *= T.CAM_CARD
		end
		mult = math.min(mult, 1 + T.CAM_INTENSITY_MAX) -- (1.0x-3.0x)
		-- diminishing returns for the same thing again and again
		local fresh = math.max(T.CAM_DIMINISH_MIN, T.CAM_DIMINISH ^ seen)
		table.insert(r.recent, t)
		local add = math.floor(base * mult * fresh + 0.5)
		if add <= 0 then
			continue
		end
		r.views += add
		local label = (T.CAM_LABELS :: any)[kind] or kind
		r.breakdown[label] = (r.breakdown[label] or 0) + add
		ArenaCombat.send(p, "CamScore", { views = r.views, add = add, label = label, x = math.floor(mult * 10) / 10 })
	end
end

local function anyRecording(): boolean
	return next(recs) ~= nil
end

-- 3+ different fighters trading blows in one spot within a few seconds: a BRAWL (once per 8 s)
local function brawlCheck(att: Fighter, vic: Fighter)
	local t = now()
	local pos = vic.root.Position
	local keep = {}
	for _, x in trades do
		if t - x.t <= T.CAM_BRAWL_WINDOW then
			table.insert(keep, x)
		end
	end
	table.insert(keep, { t = t, pos = pos, a = att, v = vic })
	trades = keep
	if t - lastBrawl < 8 then
		return
	end
	local seen: { [Fighter]: boolean } = {}
	local n = 0
	for _, x in trades do
		if (x.pos - pos).Magnitude <= T.CAM_BRAWL_RADIUS then
			for _, f in { x.a, x.v } do
				if not seen[f] then
					seen[f] = true
					n += 1
				end
			end
		end
	end
	if n >= T.CAM_BRAWL_FIGHTERS then
		lastBrawl = t
		ArenaBoneCam.event(pos, "brawl")
	end
end

------------------------------------------------------------------------------------------------
-- hooks (ArenaMain chains them)

local HEAVY = { Punch3 = true, Kick = true, Elbow = true, Slam = true, Heavy = true, DropKick = true, Grab = true }

function ArenaBoneCam.onLanded(att: Fighter, vic: Fighter, move: string, blocked: boolean, parried: boolean)
	if vic.coachOf or att.coachOf then
		return
	end
	if anyRecording() then
		local pos = vic.root.Position
		if parried then
			ArenaBoneCam.event(pos, "parry")
		elseif not blocked then
			ArenaBoneCam.event(pos, if HEAVY[move] then "heavy" else "hit")
			if move == "Punch3" then
				ArenaBoneCam.event(pos, "combo")
			end
		end
	end
	if not blocked then
		brawlCheck(att, vic)
	end
end

function ArenaBoneCam.onAvoided(_att: Fighter, vic: Fighter, _move: string, how: string)
	if how == "dodge" and anyRecording() and not vic.coachOf and not vic.student then
		ArenaBoneCam.event(vic.root.Position, "dodge")
	end
end

function ArenaBoneCam.onKO(_att: Fighter?, vic: Fighter, move: string)
	local holder = ArenaCombat.beltHolder()
	local beltMoved = holder ~= nil and holder ~= lastBelt
	lastBelt = holder
	if vic.coachOf or not anyRecording() then
		return
	end
	local pos = vic.root.Position
	ArenaBoneCam.event(pos, if move == "Slam" or move == "Grab" then "slamko" else "ko")
	if beltMoved then
		ArenaBoneCam.event(pos, "belt")
	end
end

function ArenaBoneCam.onFinish(_att: Fighter, vic: Fighter)
	if not vic.coachOf and anyRecording() then
		ArenaBoneCam.event(vic.root.Position, "finish")
	end
end

function ArenaBoneCam.onWall(_att: Fighter, vic: Fighter, pos: Vector3)
	if not vic.coachOf and anyRecording() then
		ArenaBoneCam.event(pos, "wall")
	end
end

-- RECORDING IMMUNITY: "" = this hit is allowed, else why not
function ArenaBoneCam.blocks(att: Fighter, vic: Fighter): string
	if att.recording or vic.recording then
		return "REC"
	end
	return ""
end

local stop: (p: Player) -> ()

local function setRecording(p: Player, on: boolean)
	local f = ArenaCombat.ofPlayer(p)
	if f then
		f.recording = on
		if on then
			f.blocking = false
			f.running = false
		end
		f.model:SetAttribute("Recording", on)
		-- (2 Dec) the phone's screen shows REC and a red "REC" sits over the nameplate, for everyone, only while
		-- recording; never just because the phone is out
		local phone = f.model:FindFirstChild("ArenaPhone")
		local screen = phone and phone:FindFirstChild("Screen", true)
		local recUi = screen and screen:FindFirstChild("Rec", true)
		if recUi and recUi:IsA("GuiObject") then
			recUi.Visible = on
		end
		local head = f.model:FindFirstChild("Head")
		local old = head and head:FindFirstChild("RecTag")
		if old then
			old:Destroy()
		end
		-- (2 Dec, owner: "make it clearer to the others") a red outline round the whole body while filming
		local oldHl = f.model:FindFirstChild("RecOutline")
		if oldHl then
			oldHl:Destroy()
		end
		-- (2 Dec, owner: no red body any more; the phone in the hand, aimed where you look, says it)
		-- the phone's red light and the white camera lamp, on while filming
		local led = phone and phone:FindFirstChild("RecLight")
		if led and led:IsA("BasePart") then
			led.Transparency = if on then 0 else 1
			local glow = led:FindFirstChildOfClass("PointLight")
			if glow then
				glow.Enabled = on
			end
		end
		local lens = phone and phone:FindFirstChild("Lens")
		local lamp = lens and lens:FindFirstChildOfClass("SpotLight")
		if lamp then
			lamp.Enabled = on
		end
		if on and head then
			-- big, seen through walls, from far: "● REC  FILMING"
			local g = Instance.new("BillboardGui")
			g.Name = "RecTag"
			g.Size = UDim2.new(4.2, 40, 1.1, 14)
			g.StudsOffset = Vector3.new(0, 4.6, 0)
			g.MaxDistance = 220
			g.LightInfluence = 0
			g.AlwaysOnTop = true
			local l = Instance.new("TextLabel")
			l.Size = UDim2.fromScale(1, 1)
			l.BackgroundColor3 = Color3.fromRGB(220, 24, 36)
			l.TextColor3 = Color3.new(1, 1, 1)
			l.Font = Enum.Font.LuckiestGuy
			l.TextScaled = true
			l.Text = "\u{25CF} REC \u{00B7} FILMING"
			l.Parent = g
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0.3, 0)
			c.Parent = l
			local s = Instance.new("UIStroke")
			s.Color = Color3.new(1, 1, 1)
			s.Thickness = 3
			s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			s.Parent = l
			local pad = Instance.new("UIPadding")
			pad.PaddingLeft = UDim.new(0.06, 0)
			pad.PaddingRight = UDim.new(0.06, 0)
			pad.Parent = l
			g.Parent = head
			-- the tag and the light pulse (one tween each, replicated)
			TweenService:Create(l, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { BackgroundTransparency = 0.35 }):Play()
			if led and led:IsA("BasePart") then
				TweenService:Create(led, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.7 }):Play()
			end
		end
		-- the small phone chip (phone out, not filming) gives way to REC
		local chip = head and head:FindFirstChild("PhoneTag")
		if chip and chip:IsA("BillboardGui") then
			chip.Enabled = not on
		end
	end
end

------------------------------------------------------------------------------------------------
-- the phone in the world (2 Dec): PHONE STORED -> PHONE EQUIPPED (the avatar holds a smartphone up; everyone sees it,
-- the "PhoneOut" attribute poses the arm on every screen) -> RECORDING (REC on its screen and over the nameplate).

local function phonePart(m: Instance, name: string, size: Vector3, color: Color3, mat: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = mat
	p.Massless = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = m
	return p
end

local GRIP = CFrame.new(0, -0.35, -0.12) * CFrame.Angles(math.rad(-90), 0, 0) -- upright in the palm, screen to the face

local function makePhone(f: Fighter): Model?
	local hand = f.model:FindFirstChild("RightHand") or f.model:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") then
		return nil
	end
	local m = Instance.new("Model")
	m.Name = "ArenaPhone"
	-- (2 Dec, owner) a bigger phone, so others see it from afar
	local body = phonePart(m, "Body", Vector3.new(0.84, 1.66, 0.12), Color3.fromRGB(26, 28, 34), Enum.Material.SmoothPlastic)
	body.CFrame = hand.CFrame * GRIP
	local screen = phonePart(m, "Screen", Vector3.new(0.74, 1.5, 0.02), Color3.fromRGB(40, 60, 80), Enum.Material.Glass)
	screen.CFrame = body.CFrame * CFrame.new(0, 0, 0.07)
	local lens = phonePart(m, "Lens", Vector3.new(0.05, 0.22, 0.22), Color3.fromRGB(10, 10, 12), Enum.Material.Glass)
	lens.Shape = Enum.PartType.Cylinder
	lens.CFrame = body.CFrame * CFrame.new(-0.22, 0.6, -0.07) * CFrame.Angles(0, math.rad(90), 0)
	-- the white camera lamp (on while filming) and the red recording light on the back
	local lamp = Instance.new("SpotLight")
	lamp.Face = Enum.NormalId.Right -- (the cylinder's axis points out of the phone's back)
	lamp.Brightness = 3
	lamp.Range = 16
	lamp.Angle = 50
	lamp.Enabled = false
	lamp.Parent = lens
	local led = phonePart(m, "RecLight", Vector3.new(0.14, 0.14, 0.04), Color3.fromRGB(255, 30, 40), Enum.Material.Neon)
	led.Shape = Enum.PartType.Ball
	led.CFrame = body.CFrame * CFrame.new(0.22, 0.6, -0.08)
	led.Transparency = 1
	local ledGlow = Instance.new("PointLight")
	ledGlow.Color = Color3.fromRGB(255, 40, 50)
	ledGlow.Range = 6
	ledGlow.Brightness = 2
	ledGlow.Enabled = false
	ledGlow.Parent = led
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.PixelsPerStud = 120
	gui.LightInfluence = 0
	gui.Parent = screen
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(28, 44, 62)
	bg.Parent = gui
	local rec = Instance.new("TextLabel")
	rec.Name = "Rec"
	rec.AnchorPoint = Vector2.new(0.5, 0)
	rec.Position = UDim2.fromScale(0.5, 0.06)
	rec.Size = UDim2.fromScale(0.8, 0.16)
	rec.BackgroundColor3 = Color3.fromRGB(205, 28, 40)
	rec.TextColor3 = Color3.new(1, 1, 1)
	rec.Font = Enum.Font.FredokaOne
	rec.TextScaled = true
	rec.Text = "\u{25CF} REC"
	rec.Visible = false
	rec.Parent = bg
	for _, p in { screen, lens, led } do
		local w = Instance.new("WeldConstraint")
		w.Part0 = body
		w.Part1 = p
		w.Parent = p
	end
	local grip = Instance.new("Weld")
	grip.Name = "Grip"
	grip.Part0 = hand
	grip.Part1 = body
	grip.C0 = GRIP
	grip.Parent = body
	m.PrimaryPart = body
	m.Parent = f.model
	return m
end

local function phoneOut(p: Player, on: boolean)
	local f = ArenaCombat.ofPlayer(p)
	if not f then
		return
	end
	local old = f.model:FindFirstChild("ArenaPhone")
	if on then
		if f.state ~= "Ready" or f.pit or f.student then
			ArenaCombat.send(p, "Toast", { text = "NOT NOW", color = "9AA0AA" })
			ArenaCombat.send(p, "PhoneOff", {})
			return
		end
		if f.squared then
			ArenaCombat.setSquared(f, false) -- (the fists go down to hold the phone)
		end
		if not old then
			makePhone(f)
		end
		f.model:SetAttribute("PhoneOut", true)
		-- (2 Dec, owner) a phone chip over the head while the phone is out, so others see it before REC
		local head = f.model:FindFirstChild("Head")
		if head and not head:FindFirstChild("PhoneTag") then
			local g = Instance.new("BillboardGui")
			g.Name = "PhoneTag"
			g.Size = UDim2.new(1.4, 22, 1.4, 22)
			g.StudsOffset = Vector3.new(0, 4.6, 0)
			g.MaxDistance = 120
			g.LightInfluence = 0
			local l = Instance.new("TextLabel")
			l.Size = UDim2.fromScale(1, 1)
			l.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
			l.TextScaled = true
			l.Font = Enum.Font.FredokaOne
			l.TextColor3 = Color3.new(1, 1, 1)
			l.Text = "\u{1F4F1}"
			l.Parent = g
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(1, 0)
			c.Parent = l
			local s = Instance.new("UIStroke")
			s.Color = Color3.new(1, 1, 1)
			s.Thickness = 2
			s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			s.Parent = l
			g.Parent = head
		end
		ArenaCombat.send(p, "PhoneOn", { cooldown = math.max(0, math.ceil(T.CAM_COOLDOWN - (now() - (lastPost[p] or -1e9)))) })
	else
		if recs[p] then
			stop(p)
		end
		if old then
			old:Destroy()
		end
		local head = f.model:FindFirstChild("Head")
		local tag = head and head:FindFirstChild("PhoneTag")
		if tag then
			tag:Destroy()
		end
		f.model:SetAttribute("PhoneOut", nil)
		ArenaCombat.send(p, "PhoneOff", {})
	end
end

------------------------------------------------------------------------------------------------
-- the recorder's intents

function stop(p: Player)
	local r = recs[p]
	if not r then
		return
	end
	recs[p] = nil
	setRecording(p, false)
	lastPost[p] = now()
	local views = math.floor(r.views)
	local cash = if views > 0 then math.min(T.CAM_CASH_MAX, math.ceil(views / T.CAM_VIEWS_PER_CASH)) else 0
	if views > 0 then
		ArenaData.edit(p, function(rec)
			rec.views += views
		end)
	end
	if cash > 0 then
		ArenaCombat.reward(p, cash, 0, "BONE CAM")
	end
	local lines = {}
	for label, n in r.breakdown do
		table.insert(lines, { label = label, n = n })
	end
	table.sort(lines, function(a, b)
		return a.n > b.n
	end)
	ArenaCombat.send(p, "CamPosted", { views = views, cash = cash, lines = lines })
	ArenaCombat.event(p, "ArenaBoneCam", views, nil)
	-- (2 Dec, owner) posting ends it: the phone goes away by itself
	local f = ArenaCombat.ofPlayer(p)
	if f and f.model:FindFirstChild("ArenaPhone") then
		phoneOut(p, false)
	end
end

local function start(p: Player)
	if recs[p] then
		return
	end
	local wait = T.CAM_COOLDOWN - (now() - (lastPost[p] or -1e9))
	if wait > 0 then
		ArenaCombat.send(p, "CamDenied", { wait = math.ceil(wait) })
		return
	end
	-- only relaxed, on your feet, not in THE PIT, CAM_QUIET s after your last hit given or taken (no escape from a fight)
	local f = ArenaCombat.ofPlayer(p)
	local t = now()
	local why = if not f then "NOT READY"
		elseif f.state ~= "Ready" then "GET UP FIRST"
		elseif f.pit then "NOT IN THE PIT"
		elseif f.squared then "PUT YOUR FISTS DOWN FIRST"
		-- (2 Dec, owner: no wait, only a few seconds after you hit someone or were hit)
		elseif t - f.lastDamageAt < T.CAM_QUIET or t - ((f :: any).lastLandedAt or -1e9) < T.CAM_QUIET or t - f.lastHitAt < T.CAM_QUIET then "WAIT " .. T.CAM_QUIET .. "s AFTER A HIT"
		else ""
	if why ~= "" then
		ArenaCombat.send(p, "Toast", { text = why, color = "9AA0AA" })
		ArenaCombat.send(p, "CamDenied", { why = why })
		return
	end
	-- (the phone comes out first if it is still in the pocket)
	if not (f :: Fighter).model:FindFirstChild("ArenaPhone") then
		phoneOut(p, true)
	end
	local head = headOf(p)
	recs[p] = {
		start = now(), views = 0, look = if head then head.CFrame.LookVector else nil,
		fov = T.CAM_FOV["1"], recent = {}, counts = {}, kinds = 0, breakdown = {},
	}
	setRecording(p, true)
	ArenaCombat.send(p, "CamOn", { max = T.CAM_MAX })
end

function ArenaBoneCam.start(extra: { [string]: (Player, any) -> () })
	-- (8 Dec, owner: "you must see it if you are filmed", T.FILMED_VIEW) the nearest recorder (not the one finished)
	-- with the body in their shot: { c = their character, n = their name, t = s recorded so far }, or nil
	(ArenaCombat :: any).filmedBy = function(vic: Fighter): { c: Model, n: string, t: number }?
		if not (T :: any).FILMED_VIEW then
			return nil
		end
		local pos = vic.root.Position
		local best: Player?, bestD, bestR: Rec? = nil, math.huge, nil
		for p, r in recs do
			if p ~= vic.player and p.Parent == Players and p.Character and inView(p, r, pos) then
				local head = headOf(p)
				local d = if head then (head.Position - pos).Magnitude else math.huge
				if d < bestD then
					best, bestD, bestR = p, d, r
				end
			end
		end
		if not best or not bestR then
			return nil
		end
		return { c = (best :: Player).Character :: Model, n = (best :: Player).Name, t = now() - (bestR :: Rec).start }
	end
	extra.CamStart = function(p)
		start(p)
	end
	extra.CamStop = function(p)
		stop(p)
	end
	extra.Phone = function(p, on)
		-- (2 Dec, owner) taking the phone out IS recording; putting it away stops and posts
		if on == true then
			start(p)
			if not recs[p] then
				phoneOut(p, false) -- (refused, e.g. right after a hit: the phone stays in the pocket)
			end
		else
			phoneOut(p, false)
		end
	end
	extra.CamView = function(p, look)
		local r = recs[p]
		if r and typeof(look) == "Vector3" then
			r.look = look
		end
		-- (2 Dec, owner) the phone tilts up and down with where you look, so others see what you film
		local f = ArenaCombat.ofPlayer(p)
		local ph = f and f.model:FindFirstChild("ArenaPhone")
		local body = ph and ph:FindFirstChild("Body")
		local grip = body and body:FindFirstChild("Grip") :: Weld?
		if grip and typeof(look) == "Vector3" then
			local pitch = math.asin(math.clamp(look.Y, -0.8, 0.8))
			grip.C0 = GRIP * CFrame.Angles(-pitch, 0, 0)
		end
	end
	extra.CamZoom = function(p, w)
		local r = recs[p]
		local fov = if type(w) == "string" then (T.CAM_FOV :: any)[w] else nil
		if r and fov then
			r.fov = fov
		end
	end
	Players.PlayerRemoving:Connect(function(p)
		recs[p] = nil
		lastPost[p] = nil
	end)
	-- the 60 s cap
	task.spawn(function()
		while true do
			task.wait(0.5)
			local t = now()
			for p, r in recs do
				-- (a new body, a knock-out or THE PIT ends the recording: the flag lives on the fighter)
				local f = ArenaCombat.ofPlayer(p)
				if t - r.start >= T.CAM_MAX or not f or not f.recording or f.state ~= "Ready" then
					stop(p)
				end
			end
			-- the phone goes away on a KO, a fight (fists up), THE PIT or a lost body
			for _, q in Players:GetPlayers() do
				local f = ArenaCombat.ofPlayer(q)
				if f and f.model:GetAttribute("PhoneOut") and (f.state ~= "Ready" or f.squared or f.pit) and not recs[q] then
					phoneOut(q, false)
				end
			end
		end
	end)
end

return ArenaBoneCam
