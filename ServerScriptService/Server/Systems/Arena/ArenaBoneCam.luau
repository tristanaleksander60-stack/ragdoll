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

local function setRecording(p: Player, on: boolean)
	local f = ArenaCombat.ofPlayer(p)
	if f then
		f.recording = on
		if on then
			f.blocking = false
			f.running = false
		end
		f.model:SetAttribute("Recording", on)
	end
end

------------------------------------------------------------------------------------------------
-- the recorder's intents

local function stop(p: Player)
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
end

local function start(p: Player)
	if recs[p] then
		return
	end
	local wait = T.CAM_COOLDOWN - (now() - (lastPost[p] or -1e9))
	if wait > 0 then
		ArenaCombat.send(p, "Toast", { text = "BONE CAM READY IN " .. math.ceil(wait) .. "s", color = "9AA0AA" })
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
		elseif t - f.lastDamageAt < T.CAM_QUIET or t - f.lastActive < T.CAM_QUIET or t - f.lastHitAt < T.CAM_QUIET then "WAIT " .. T.CAM_QUIET .. "s AFTER A FIGHT"
		else ""
	if why ~= "" then
		ArenaCombat.send(p, "Toast", { text = why, color = "9AA0AA" })
		ArenaCombat.send(p, "CamDenied", { why = why })
		return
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
	extra.CamStart = function(p)
		start(p)
	end
	extra.CamStop = function(p)
		stop(p)
	end
	extra.CamView = function(p, look)
		local r = recs[p]
		if r and typeof(look) == "Vector3" then
			r.look = look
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
		end
	end)
end

return ArenaBoneCam
