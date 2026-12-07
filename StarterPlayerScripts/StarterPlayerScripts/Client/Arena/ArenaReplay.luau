--!strict
-- THE REPLAY (7 Dec, T.REPLAY, the owner's reference SQUARE UP, docs/SQUAREUP_PLAN.md part C). While someone is close, this
-- screen remembers the last KEEP s of your own body and the two nearest fighters (where every limb was, REC_HZ times a
-- second). When you are FINISHED it shows what happened on local copies, where it happened, before the map camera:
--   blur    strong, gone after 0.35 s, with a whoosh; a small red dot blinks (recording); no HUD
--   A       the last second before your KO at normal speed, from the side
--   B       at the blow the camera jumps close and time almost stops; the part that was hit glows yellow
--   C       the foot comes
--   D       a white flash and a still in black and white, the hurt part in yellow
-- then your body from above (ArenaSlamCam's shot runs underneath) until the new one. Tap or press to skip: the server
-- gives the new body at once. The real bodies are hidden on this screen meanwhile and nothing is sent.
-- Cheap: recording is 30-45 positions 20-30 times a second, only near a fight; the copies have no physics and no shadow;
-- a phone under LOW_FPS gets no blur.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaFx = require(script.Parent:WaitForChild("ArenaFx"))
local ArenaHud = require(script.Parent:WaitForChild("ArenaHud"))
local ArenaKoLook = require(script.Parent:WaitForChild("ArenaKoLook"))
local ArenaSlamCam = require(script.Parent:WaitForChild("ArenaSlamCam"))

local ArenaReplay = {}

local BIND = "ArenaReplay"
local KEEP = 7
local RANGE = 18 -- studs: who is remembered
local LOW_FPS = 40
local A, B, C, D = 1.1, 0.75, 0.65, 0.65 -- s of each part on the screen
local B_REAL = 0.1 -- s of the fight that part B stretches
local SKIP_AFTER = 1 -- s (you were mashing GET UP: those presses must not skip it)
local YELLOW = Color3.fromRGB(255, 214, 40)

local BODY = {
	"Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
}
local STRUCK = { Kick = "UpperTorso", DropKick = "UpperTorso", Slam = "UpperTorso", Grab = "UpperTorso", Stomp = "UpperTorso" } :: { [string]: string }

type Track = { model: Model, parts: { BasePart }, times: { number }, poses: { { CFrame } } }
type Copy = { model: Model, track: Track, parts: { BasePart }, body: number, owner: { number }, off: { CFrame } }

local player = Players.LocalPlayer
local phone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local HZ = if phone then 20 else 30
local tracks: { [Model]: Track } = {}
local playing = false
local mark: { at: number, att: Model?, move: string, char: Model }? = nil
local fps = 60
local gui: ScreenGui? = nil
local dot: Frame? = nil
local skipSign: TextLabel? = nil
local white: Frame? = nil
local glass: ViewportFrame? = nil
local blur: BlurEffect? = nil

------------------------------------------------------------------------------------------------
-- remembering

local function rootOf(m: Model?): BasePart?
	local r = m and m:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local function trackOf(m: Model): Track?
	local t = tracks[m]
	if t then
		return t
	end
	local parts = {}
	for _, n in BODY do
		local p = m:FindFirstChild(n)
		if not p or not p:IsA("BasePart") then
			return nil -- (not a full R15 body)
		end
		table.insert(parts, p)
	end
	t = { model = m, parts = parts, times = {}, poses = {} }
	tracks[m] = t :: Track
	return t
end

local function sample(tr: Track, now: number)
	local pose = table.create(#BODY) :: { CFrame }
	for i, p in tr.parts do
		pose[i] = p.CFrame
	end
	table.insert(tr.times, now)
	table.insert(tr.poses, pose)
	while tr.times[1] < now - KEEP do
		table.remove(tr.times, 1)
		table.remove(tr.poses, 1)
	end
end

local near: { Model } = {}
local function pickNear(me: Model, root: BasePart)
	local found: { { m: Model, d: number } } = {}
	local function try(m: Instance?)
		if m and m ~= me and m:IsA("Model") then
			local r = rootOf(m)
			if r then
				local d = (r.Position - root.Position).Magnitude
				if d <= RANGE then
					table.insert(found, { m = m, d = d })
				end
			end
		end
	end
	for _, p in Players:GetPlayers() do
		try(p.Character)
	end
	local bots = workspace:FindFirstChild("ArenaBots")
	if bots then
		for _, b in bots:GetChildren() do
			try(b)
		end
	end
	table.sort(found, function(a, b)
		return a.d < b.d
	end)
	table.clear(near)
	for i = 1, math.min(2, #found) do
		near[i] = found[i].m
	end
	-- (the one who knocked you out stays in the picture)
	local k = mark
	if k and k.char == me and k.att and k.att.Parent and not table.find(near, k.att) then
		table.insert(near, k.att)
	end
end

local lastRec, lastPick = 0, 0
local function record(dt: number)
	fps += (1 / math.max(dt, 1e-3) - fps) * math.min(1, dt)
	if playing then
		return
	end
	local now = os.clock()
	if now - lastRec < 1 / HZ - 0.002 then
		return
	end
	lastRec = now
	local me = player.Character
	local root = rootOf(me)
	if not me or not root then
		return
	end
	if now - lastPick >= 0.25 then
		lastPick = now
		local k = mark
		if k and (k.char ~= me or (now - k.at > 1 and me:GetAttribute("Out") ~= true)) then
			mark = nil -- (up again: that KO is over)
		end
		pickNear(me, root)
		for m, tr in tracks do
			if not m.Parent or now - (tr.times[#tr.times] or now) > KEEP then
				tracks[m] = nil
			end
		end
	end
	if #near == 0 then
		return
	end
	local mine = trackOf(me)
	if not mine then
		return
	end
	sample(mine, now)
	for _, m in near do
		local tr = if m.Parent then trackOf(m) else nil
		if tr then
			sample(tr, now)
		end
	end
end

-- where `tr` was at `t` (between the two nearest memories)
local function poseAt(tr: Track, t: number, out: { CFrame })
	local times = tr.times
	local lo, hi = 1, #times
	while lo < hi do
		local mid = math.floor((lo + hi + 1) / 2)
		if times[mid] <= t then
			lo = mid
		else
			hi = mid - 1
		end
	end
	local a, b = tr.poses[lo], tr.poses[math.min(lo + 1, #times)]
	local t0, t1 = times[lo], times[math.min(lo + 1, #times)]
	local k = if t1 > t0 then math.clamp((t - t0) / (t1 - t0), 0, 1) else 0
	for i = 1, #BODY do
		out[i] = a[i]:Lerp(b[i], k)
	end
end

local function covers(tr: Track?, t: number): boolean
	return tr ~= nil and #tr.times > 4 and tr.times[1] <= t and tr.times[#tr.times] >= t - 0.3
end

------------------------------------------------------------------------------------------------
-- the copies

local function makeCopy(tr: Track): Copy?
	local m = tr.model
	local was = m.Archivable
	m.Archivable = true
	local c = m:Clone()
	m.Archivable = was
	if not c then
		return nil
	end
	local parts: { BasePart } = {}
	local index: { [Instance]: number } = {}
	for i, n in BODY do
		local p = c:FindFirstChild(n)
		if not p or not p:IsA("BasePart") then
			c:Destroy()
			return nil
		end
		parts[i] = p
		index[p] = i
	end
	-- hair, gloves, clothes: each one follows the limb it is welded to
	local links: { { a: BasePart, b: BasePart } } = {}
	local extras: { BasePart } = {}
	for _, d in c:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("WeldConstraint") then
			local a, b = (d :: any).Part0, (d :: any).Part1
			if a and b then
				table.insert(links, { a = a, b = b })
			end
		elseif d:IsA("RigidConstraint") and d.Attachment0 and d.Attachment1 then
			local a, b = (d.Attachment0 :: Attachment).Parent, (d.Attachment1 :: Attachment).Parent
			if a and b and a:IsA("BasePart") and b:IsA("BasePart") then
				table.insert(links, { a = a, b = b })
			end
		elseif d:IsA("BasePart") and not index[d] then
			table.insert(extras, d)
		end
	end
	local limb: { [Instance]: number } = table.clone(index)
	for _ = 1, 6 do
		local more = false
		for _, l in links do
			if limb[l.a] and not limb[l.b] then
				limb[l.b] = limb[l.a]
				more = true
			elseif limb[l.b] and not limb[l.a] then
				limb[l.a] = limb[l.b]
				more = true
			end
		end
		if not more then
			break
		end
	end
	local owner: { number }, off: { CFrame } = {}, {}
	for _, p in extras do
		local i = if p.Name == "HumanoidRootPart" then 3 else limb[p]
		if i then
			table.insert(parts, p)
			table.insert(owner, i)
			table.insert(off, if p.Name == "HumanoidRootPart" then CFrame.identity else parts[i].CFrame:ToObjectSpace(p.CFrame))
		else
			p:Destroy()
		end
	end
	for _, d in c:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			d.LocalTransparencyModifier = 0
		elseif d:IsA("Decal") then
			(d :: any).LocalTransparencyModifier = 0
		elseif d:IsA("Humanoid") then
			d.RequiresNeck = false
			d.BreakJointsOnDeath = false
			d.EvaluateStateMachine = false
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			d.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		elseif d:IsA("LuaSourceContainer") or d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("WeldConstraint") or d:IsA("NoCollisionConstraint")
			or d:IsA("BillboardGui") or d:IsA("Highlight") or d:IsA("Sound") or d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Animator") then
			d:Destroy()
		end
	end
	for _, tag in CollectionService:GetTags(c) do
		CollectionService:RemoveTag(c, tag)
	end
	for name in c:GetAttributes() do
		c:SetAttribute(name, nil) -- (nobody's target, nobody's name plate)
	end
	c.Name = "ReplayBody"
	return { model = c, track = tr, parts = parts, body = #BODY, owner = owner, off = off }
end

local scratch: { CFrame } = {}
local function place(c: Copy, t: number)
	poseAt(c.track, t, scratch)
	for i, n in c.owner do
		scratch[c.body + i] = scratch[n] * c.off[i]
	end
	for i = #c.parts + 1, #scratch do
		scratch[i] = nil :: any
	end
	workspace:BulkMoveTo(c.parts, scratch, Enum.BulkMoveMode.FireCFrameChanged)
end

------------------------------------------------------------------------------------------------
-- the real bodies are out of sight meanwhile (this screen only)

type Hidden = { parts: { Instance }, guis: { LayerCollector } }
local function hide(models: { Model }): Hidden
	local h: Hidden = { parts = {}, guis = {} }
	for _, m in models do
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				table.insert(h.parts, d)
			elseif d:IsA("BillboardGui") and d.Enabled then
				d.Enabled = false
				table.insert(h.guis, d)
			end
		end
	end
	return h
end
local function show(h: Hidden)
	for _, d in h.parts do
		(d :: any).LocalTransparencyModifier = 0
	end
	for _, g in h.guis do
		if g.Parent then
			g.Enabled = true
		end
	end
end

------------------------------------------------------------------------------------------------
-- the show

local wall = RaycastParams.new()
wall.FilterType = Enum.RaycastFilterType.Exclude
local function clear(from: Vector3, to: Vector3): Vector3
	local hit = workspace:Raycast(from, to - from, wall)
	return if hit then hit.Position + hit.Normal * 0.4 else to
end
local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.2 then f.Unit else Vector3.new(0, 0, -1)
end
-- across the line from `a` to `b`, on the side with the most room
local function sideOf(a: Vector3, b: Vector3, reach: number): (Vector3, Vector3)
	local line = flat(b - a)
	local s = line:Cross(Vector3.yAxis)
	local mid = (a + b) / 2
	local function room(d: Vector3): number
		local hit = workspace:Raycast(mid, d * reach, wall)
		return if hit then hit.Distance else reach
	end
	return if room(s) >= room(-s) then s else -s, line
end

local function thud(deep: number)
	ArenaFx.sound("slam", nil, 0.9, deep, true)
	ArenaFx.sound("heavy", nil, 0.7, deep * 0.9, true)
end

local function run(finisher: Model, finishAt: number): boolean
	local me = player.Character
	local cam = workspace.CurrentCamera
	local g = gui
	if not me or not cam or not g then
		return false
	end
	local mine = tracks[me]
	if not covers(mine, finishAt - 0.2) then
		return false
	end
	local my = mine :: Track
	local k = mark
	local ko = if k and k.char == me and k.att then k else nil
	local koTrack = if ko then tracks[ko.att :: Model] else nil
	if ko and not (covers(koTrack, ko.at - 0.4) and covers(my, ko.at - 0.4)) then
		ko, koTrack = nil, nil
	end
	local finTrack = tracks[finisher]
	if not covers(finTrack, finishAt - 0.2) then
		finTrack = nil
	end
	if not ko and not finTrack then
		return false
	end
	-- the copies: you, the one who knocked you out and (if it was another) the one who finished you
	local copies: { [Track]: Copy } = {}
	for _, tr in { my, koTrack :: any, finTrack :: any } :: { Track } do
		if tr and not copies[tr] then
			local c = makeCopy(tr)
			if c then
				copies[tr] = c
			end
		end
	end
	local self = copies[my]
	if not self then
		for _, c in copies do
			c.model:Destroy()
		end
		return false
	end
	local real: { Model } = {}
	for tr in copies do
		table.insert(real, tr.model)
	end
	local skip: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	local bots = workspace:FindFirstChild("ArenaBots")
	if bots then
		table.insert(skip, bots)
	end
	wall.FilterDescendantsInstances = skip
	playing = true
	local folder = Instance.new("Folder")
	folder.Name = "ArenaReplay"
	folder.Parent = workspace
	self.model.Parent = folder
	ArenaSlamCam.eyes(self.model, ko == nil)

	local function chest(tr: Track, t: number): Vector3
		poseAt(tr, t, scratch)
		return scratch[2].Position
	end
	local tKo = if ko then ko.at else finishAt
	local hurtName = if ko then STRUCK[ko.move] or "Head" else "UpperTorso"
	local hurt = self.model:FindFirstChild(hurtName) :: BasePart
	-- the cameras: across the blow, and across the stomp
	local side1, line1 = Vector3.xAxis, Vector3.zAxis
	if koTrack then
		side1, line1 = sideOf(chest(koTrack, tKo), chest(my, tKo), 8.5)
	end
	local bodyAt = chest(my, finishAt)
	local side2 = side1
	if finTrack then
		side2 = sideOf(chest(finTrack, finishAt), bodyAt, 6.5)
	end

	-- the hurt part in yellow over the picture (a ViewportFrame: the black and white does not reach it)
	local v = glass :: ViewportFrame
	v:ClearAllChildren()
	local vcam = Instance.new("Camera")
	vcam.Parent = v
	v.CurrentCamera = vcam
	local lit = hurt:Clone()
	for _, d in lit:GetDescendants() do
		if not d:IsA("DataModelMesh") then
			d:Destroy()
		end
	end
	if lit:IsA("MeshPart") then
		pcall(function()
			lit.TextureID = ""
		end)
	end
	lit.Color = YELLOW
	lit.Material = Enum.Material.Neon
	lit.Transparency = 0
	lit.Parent = v
	v.ImageTransparency = 1
	v.Visible = true

	ArenaKoLook.replay();
	(dot :: Frame).Visible = true;
	(skipSign :: TextLabel).Visible = false
	g.Enabled = true
	ArenaFx.sound("whoosh", nil, 0.7, 0.6, true)
	local bl: BlurEffect? = nil
	if not (phone and fps < LOW_FPS) then
		if not blur or not (blur :: BlurEffect).Parent then
			blur = Instance.new("BlurEffect");
			(blur :: BlurEffect).Name = "ReplayBlur";
			(blur :: BlurEffect).Parent = cam
		end
		bl = blur
		local b = bl :: BlurEffect
		b.Size = if phone then 18 else 26
		b.Enabled = true
		TweenService:Create(b, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = 0 }):Play()
	end

	local hidden = hide(real)
	local t0 = os.clock()
	local aLen, bLen = if ko then A else 0, if ko then B else 0
	local total = aLen + bLen + (if finTrack then C + D else D)
	local cLen = if finTrack then C else 0
	local part = ""
	local skipped = false
	local over = false
	local pressed: RBXScriptConnection? = nil

	local function stop()
		if over then
			return
		end
		over = true
		RunService:UnbindFromRenderStep(BIND)
		if pressed then
			pressed:Disconnect()
		end
		g.Enabled = false
		v.Visible = false
		v:ClearAllChildren()
		if bl then
			bl.Enabled = false
		end
		folder:Destroy()
		for _, c in copies do
			c.model:Destroy()
		end
		show(hidden)
		table.clear(tracks)
		mark = nil
		playing = false
		if player.Character == me then
			ArenaKoLook.grey()
		end
		if skipped then
			ArenaHud.ask("SkipReplay", nil)
		end
	end
	pressed = UserInputService.InputBegan:Connect(function(input)
		if os.clock() - t0 < SKIP_AFTER then
			return
		end
		local u = input.UserInputType
		if u == Enum.UserInputType.Touch or u == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
			skipped = true
			stop()
		end
	end)

	local function only(tr: Track?)
		for other, c in copies do
			c.model.Parent = if other == my or other == tr then folder else nil
		end
	end
	local function enter(name: string)
		if part == name then
			return
		end
		part = name
		if name == "A" then
			only(koTrack)
		elseif name == "B" then
			ArenaSlamCam.eyes(self.model, true)
			thud(0.5)
			TweenService:Create(v, TweenInfo.new(0.12), { ImageTransparency = 0.3 }):Play()
		elseif name == "C" then
			only(finTrack)
			v.ImageTransparency = 1
			ArenaFx.sound("whoosh", nil, 0.5, 0.8, true)
		elseif name == "D" then
			only(finTrack)
			ArenaKoLook.still()
			v.ImageTransparency = 0.15
			thud(0.45)
			ArenaFx.sound("crack", nil, 0.5, 0.8, true)
			local w = white :: Frame
			w.BackgroundTransparency = 1 - 0.9 * math.clamp(ArenaFx.settings.flashes, 0, 1)
			TweenService:Create(w, TweenInfo.new(0.12), { BackgroundTransparency = 1 }):Play()
		end
	end

	local function frame()
		local t = os.clock() - t0
		if t >= total or player.Character ~= me then
			stop()
			return
		end
		for _, d in hidden.parts do
			(d :: any).LocalTransparencyModifier = 1
		end
		local src: number
		local cf: CFrame
		if t < aLen then
			enter("A")
			src = tKo - aLen + t
			for _, c in copies do
				if c.model.Parent then
					place(c, src)
				end
			end
			local mid = (chest(my, src) + chest(koTrack :: Track, src)) / 2
			local eye = mid + side1 * (8.5 - t * 0.6) + line1 * (t - 0.6) + Vector3.new(0, 0.8, 0)
			cf = CFrame.lookAt(clear(mid, eye), mid)
		elseif t < aLen + bLen then
			enter("B")
			local k2 = (t - aLen) / bLen
			src = tKo + B_REAL * k2
			for _, c in copies do
				if c.model.Parent then
					place(c, src)
				end
			end
			local at = hurt.Position
			cf = CFrame.lookAt(clear(at, at + side1 * (4.2 - 0.6 * k2) - line1 * 0.8 + Vector3.new(0, 0.6, 0)), at)
		else
			local tc = t - aLen - bLen
			local still = tc >= cLen
			enter(if still then "D" else "C")
			local from = math.max(if ko then tKo + B_REAL else 0, finishAt - 0.6)
			src = if still then finishAt else from + (finishAt - from) * (tc / cLen)
			for _, c in copies do
				if c.model.Parent then
					place(c, src)
				end
			end
			local at = bodyAt + Vector3.new(0, 1.1, 0)
			cf = CFrame.lookAt(clear(at, bodyAt + side2 * (if still then 5.4 else 6.5 - tc * 0.6) + Vector3.new(0, 0.7, 0)), at)
		end
		cam.CFrame = cf
		vcam.CFrame = cf
		vcam.FieldOfView = cam.FieldOfView
		lit.CFrame = hurt.CFrame;
		(dot :: Frame).BackgroundTransparency = if t % 0.8 < 0.5 then 0 else 1;
		(skipSign :: TextLabel).Visible = t >= SKIP_AFTER
	end
	RunService:BindToRenderStep(BIND, Enum.RenderPriority.Camera.Value + 5, function()
		local ok, err = pcall(frame)
		if not ok then
			warn("[ArenaReplay] " .. tostring(err))
			stop()
		end
	end)
	return true
end

-- You were knocked out by `att` with `move`: the moment part B shows.
function ArenaReplay.ko(att: any, move: string)
	local me = player.Character
	if me then
		mark = { at = os.clock(), att = if typeof(att) == "Instance" and att:IsA("Model") then att else nil, move = move, char = me }
	end
end

-- You were finished by `att`.
function ArenaReplay.finished(att: any)
	if not gui or playing then
		return
	end
	local at = os.clock()
	local me = player.Character
	task.delay(T.FINISH_IMPACT, function()
		if player.Character ~= me then
			return
		end
		local ok, shown = false, false
		if typeof(att) == "Instance" and att:IsA("Model") then
			ok, shown = pcall(run, att, at)
			if not ok then
				warn("[ArenaReplay] " .. tostring(shown))
				playing = false
				local left = workspace:FindFirstChild("ArenaReplay")
				if left then
					left:Destroy()
				end
				if gui then
					(gui :: ScreenGui).Enabled = false
				end
				if blur then
					(blur :: BlurEffect).Enabled = false
				end
				ArenaKoLook.grey()
			end
		end
		if not (ok and shown) then
			-- (nothing to show: no waiting for it either)
			task.wait(1)
			if player.Character == me then
				ArenaHud.ask("SkipReplay", nil)
			end
		end
	end)
end

function ArenaReplay.start(hud: ScreenGui)
	if not (T :: any).REPLAY then
		return
	end
	local g = Instance.new("ScreenGui")
	g.Name = "Replay"
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.DisplayOrder = 56
	g.Enabled = false
	pcall(function()
		(g :: any).ScreenInsets = Enum.ScreenInsets.None
	end)
	local v = Instance.new("ViewportFrame")
	v.Size = UDim2.fromScale(1, 1)
	v.BackgroundTransparency = 1
	v.Ambient = Color3.new(1, 1, 1)
	v.LightColor = Color3.new(1, 1, 1)
	v.ImageTransparency = 1
	v.Active = false
	v.Parent = g
	glass = v
	local w = Instance.new("Frame")
	w.Size = UDim2.fromScale(1, 1)
	w.BackgroundColor3 = Color3.new(1, 1, 1)
	w.BackgroundTransparency = 1
	w.BorderSizePixel = 0
	w.Active = false
	w.ZIndex = 2
	w.Parent = g
	white = w
	-- the red dot: this is a recording (no word)
	local d = Instance.new("Frame")
	d.AnchorPoint = Vector2.new(0.5, 0.5)
	d.Position = UDim2.fromScale(0.09, 0.11)
	d.Size = UDim2.fromOffset(16, 16)
	d.BackgroundColor3 = Color3.fromRGB(255, 45, 45)
	d.BorderSizePixel = 0
	d.ZIndex = 3
	d.Parent = g
	local dc = Instance.new("UICorner")
	dc.CornerRadius = UDim.new(1, 0)
	dc.Parent = d
	dot = d
	local s = Instance.new("TextLabel")
	s.AnchorPoint = Vector2.new(1, 1)
	s.Position = UDim2.fromScale(0.95, 0.93)
	s.Size = UDim2.fromOffset(44, 44)
	s.BackgroundTransparency = 1
	s.TextScaled = true
	s.Text = "\u{23ED}"
	s.TextColor3 = Color3.new(1, 1, 1)
	s.TextTransparency = 0.3
	s.ZIndex = 3
	s.Visible = false
	s.Parent = g
	skipSign = s
	g.Parent = hud.Parent
	gui = g
	RunService.Heartbeat:Connect(record)
end

return ArenaReplay
