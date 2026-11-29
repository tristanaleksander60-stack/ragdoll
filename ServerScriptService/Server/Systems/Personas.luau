--!strict
-- P1 SPREAD OUT + PERSONALITIES, part 1 (owner: "nogle bliver tiltrukket af skud, andre bliver bange og løber, nogle
-- prøver at være the hero"; docs/ALWAYS3.md; Config.PERSONAS): every ragdoll gets a Persona when it appears:
--   CURIOUS 35%  a shot or hit nearby (60 studs; a break or big landing 90): it stops, walks to 12-18 studs from it,
--                looks, says "Whoa!" / "Do it again!", and goes back to its day after 10-15 s;
--   SCARED  30%  a short scream ("Aaah!", "Not again!") and it RUNS (the lab's panic run: PanicFrom / PanicUntil);
--   HERO    15%  runs to the hurt body nearest the event ("Leave him alone!", "Stop!") and stands by it 8 s;
--   CHILL   20%  a shrug line now and then ("Every day...") and goes on.
-- A reacting body is held with Watch = "React" (the lab's roam leaves it alone) and released after. Only free bodies
-- react (no role, machine, TRY, grab, mood, greeter), each at most once every REST s, and at most MAX_PER moment.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Personas = {}
local FILM_PHONE = (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any).FILM_PHONE == true

Personas.SHARES = { { "Curious", 35 }, { "Scared", 30 }, { "Hero", 15 }, { "Chill", 20 } }
Personas.REST = 18
Personas.MAX_PER = 4
Personas.LINES = {
	Curious = { "Whoa!", "Do it again!", "What was that?", "Cool!", "I gotta see this!", "Again! Again!" },
	Scared = { "Aaah!", "Not again!", "Run!", "Mommy!", "Nope nope nope!", "Help!" },
	Hero = { "Leave him alone!", "Stop!", "I've got you!", "Hang in there!", "Back off!", "I'm here!" },
	Chill = { "Every day...", "Meh.", "Whatever.", "Not my problem.", "Cool cool cool.", "Yawn." },
}

local lastAt: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local lastLine: { [Model]: string } = setmetatable({}, { __mode = "k" }) :: any

local function pick(): string
	local r = math.random(1, 100)
	for _, s in Personas.SHARES do
		r -= s[2]
		if r <= 0 then
			return s[1]
		end
	end
	return "Chill"
end

local function say(m: Model, kind: string)
	local list = Personas.LINES[kind]
	if not list then
		return
	end
	local line = list[math.random(1, #list)]
	if line == lastLine[m] then
		line = list[(table.find(list, line) or 0) % #list + 1]
	end
	lastLine[m] = line
	m:SetAttribute("MoodSay", line)
	task.delay(2.5, function()
		if m.Parent and m:GetAttribute("MoodSay") == line then
			m:SetAttribute("MoodSay", nil)
		end
	end)
end

local function free(m: Model): boolean
	local st = m:GetAttribute("RagdollState")
	local vital = m:GetAttribute("Vital")
	return (st == nil or st == "Standing" or st == "Walking") and vital ~= "Dead" and vital ~= "Unconscious"
		and m:GetAttribute("Watch") == nil and m:GetAttribute("Role3") == nil and m:GetAttribute("TryFor") == nil
		and m:GetAttribute("CommandedBy") == nil and m:GetAttribute("InMachine") == nil and m:GetAttribute("Held") ~= true
		and m:GetAttribute("Mood") == nil and m:GetAttribute("Greeter") == nil and m:GetAttribute("Bowling") == nil
end

local function release(m: Model, after: number)
	task.delay(after, function()
		if m.Parent then
			m:SetAttribute("Filming", nil)
		end
		if m.Parent and m:GetAttribute("Watch") == "React" then
			m:SetAttribute("Watch", nil)
			m:SetAttribute("Home", nil)
			m:SetAttribute("HomeLook", nil)
			m:SetAttribute("Pace", nil)
		end
	end)
end

local function hurtNear(at: Vector3, dummies: Instance): Model?
	local best, bestD = nil :: Model?, 30
	for _, v in dummies:GetChildren() do
		local pe = v:FindFirstChild("LowerTorso")
		if v:IsA("Model") and pe and pe:IsA("BasePart") then
			local st = v:GetAttribute("RagdollState")
			if st == "Ragdoll" or st == "Out" or v:GetAttribute("Vital") == "Unconscious" then
				local d = (pe.Position - at).Magnitude
				if d < bestD then
					best, bestD = v, d
				end
			end
		end
	end
	return best
end

-- (HERO_DRAG, NEXT WORK 6 "the hero drag": a HERO walked to a hurt body and stood by it; now, when it reaches a body that
-- is down (not dead), its right hand takes the body's chest (a ball joint) and it walks 10 studs away from the danger
-- with the body in tow, then lets go. One drag per body.)
local function heroDrag(hero: Model, victim: Model, danger: Vector3)
	if victim:GetAttribute("HeroDragged") then
		return
	end
	victim:SetAttribute("HeroDragged", true)
	task.spawn(function()
		local t0 = os.clock()
		local hand = hero:FindFirstChild("RightHand")
		local chest = victim:FindFirstChild("UpperTorso")
		if not (hand and hand:IsA("BasePart") and chest and chest:IsA("BasePart")) then
			return
		end
		while os.clock() - t0 < 6 do
			task.wait(0.2)
			if not hero.Parent or not victim.Parent or victim:GetAttribute("Vital") == "Dead" then
				return
			end
			if (hand.Position - chest.Position).Magnitude < 3.6 then
				break
			end
		end
		local st = victim:GetAttribute("RagdollState")
		if os.clock() - t0 >= 6 or not (st == "Ragdoll" or st == "Out") or victim:GetAttribute("Held") == true or victim:GetAttribute("InMachine") ~= nil then
			return
		end
		local a0 = Instance.new("Attachment")
		a0.Name = "HeroDragHand"
		a0.Parent = hand
		local a1 = Instance.new("Attachment")
		a1.Name = "HeroDragChest"
		a1.Position = Vector3.new(0, chest.Size.Y * 0.35, 0)
		a1.Parent = chest
		local joint = Instance.new("BallSocketConstraint")
		joint.Name = "HeroDrag"
		joint.Attachment0 = a0
		joint.Attachment1 = a1
		joint.Parent = hand
		local away = Vector3.new(chest.Position.X - danger.X, 0, chest.Position.Z - danger.Z)
		away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
		local goal = chest.Position + away * 10
		hero:SetAttribute("Watch", "React")
		hero:SetAttribute("Home", goal)
		hero:SetAttribute("HomeLook", goal + away * 5)
		hero:SetAttribute("Pace", 1.2)
		hero:SetAttribute("Dragging", victim.Name)
		local t1 = os.clock()
		while os.clock() - t1 < 7 and hero.Parent and victim.Parent and victim:GetAttribute("Held") ~= true do
			local hp = hero:FindFirstChild("LowerTorso")
			if hp and hp:IsA("BasePart") and (Vector3.new(hp.Position.X, 0, hp.Position.Z) - Vector3.new(goal.X, 0, goal.Z)).Magnitude < 2 then
				break
			end
			task.wait(0.2)
		end
		joint:Destroy()
		a0:Destroy()
		a1:Destroy()
		if hero.Parent then
			hero:SetAttribute("Dragging", nil)
		end
	end)
end

-- (P1 rest, Config.SCARED_HIDE: after its panic run a SCARED ragdoll hides: it finds the nearest solid thing at
-- least 3 high and 2 wide within 22 studs (a tree, a crate, a wall, a machine), walks round to its far side from the
-- noise, crouches there and peeks out (the Peek mood, leaning out one side then the other) for 5 s, then goes on.)
local SCARED_HIDE = (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")) :: any).SCARED_HIDE == true
local hideParams = OverlapParams.new()
hideParams.FilterType = Enum.RaycastFilterType.Exclude
local function hide(m: Model, from: Vector3)
	local pe = m:FindFirstChild("LowerTorso")
	if not (m.Parent and pe and pe:IsA("BasePart")) or not free(m) then
		return
	end
	local dummies = Workspace:FindFirstChild("Dummies")
	hideParams.FilterDescendantsInstances = { dummies :: Instance, Workspace:FindFirstChild("Vehicles") :: Instance }
	local best: BasePart? = nil
	local bestD = math.huge
	for _, p in Workspace:GetPartBoundsInRadius(pe.Position, 22, hideParams) do
		-- (HIDE_TALL_COVER: a bench, a lamp post or a sign was taken as cover, so the ragdoll stood behind a bench peeking
		-- over it. Real cover is taller than its head and at least 1.5 studs thick both ways, and never a bench.)
		local tall = (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")) :: any).HIDE_TALL_COVER == true
		local coverOk = not tall or (p.Position.Y + p.Size.Y / 2 >= pe.Position.Y + 2.8 and math.min(p.Size.X, p.Size.Z) >= 1.5
			and not (p.Parent and string.find(string.lower(p.Parent.Name .. p.Name), "bench", 1, true)))
		if coverOk and p.Anchored and p.CanCollide and p.Size.Y >= 3 and math.max(p.Size.X, p.Size.Z) >= 2 and math.max(p.Size.X, p.Size.Z) <= 30
			and p.Position.Y - p.Size.Y / 2 < pe.Position.Y + 1 then
			local d = (p.Position - pe.Position).Magnitude
			if d < bestD then
				best, bestD = p, d
			end
		end
	end
	if not best then
		return
	end
	local away = Vector3.new(best.Position.X - from.X, 0, best.Position.Z - from.Z)
	if away.Magnitude < 0.1 then
		return
	end
	local reach = math.max(best.Size.X, best.Size.Z) / 2 + 1.8
	local spot = Vector3.new(best.Position.X, pe.Position.Y, best.Position.Z) + away.Unit * reach
	m:SetAttribute("Watch", "React")
	m:SetAttribute("Home", spot)
	m:SetAttribute("HomeLook", from)
	m:SetAttribute("Pace", 1.6)
	task.delay(math.clamp((spot - pe.Position).Magnitude / 9, 1, 4), function()
		if m.Parent and m:GetAttribute("Watch") == "React" and m:GetAttribute("Mood") == nil then
			m:SetAttribute("Mood", "Peek")
			task.delay(5, function()
				if m.Parent and m:GetAttribute("Mood") == "Peek" then
					m:SetAttribute("Mood", nil)
				end
			end)
		end
	end)
	release(m, 9)
end

local busyUntil = 0
local function heard(kind: string, at: Vector3, dummies: Instance)
	local now = os.clock()
	if now < busyUntil then
		return
	end
	busyUntil = now + 0.5
	local reach = if kind == "Break" or kind == "Land" then 90 else 60
	local n = 0
	for _, m in dummies:GetChildren() do
		if n >= Personas.MAX_PER then
			break
		end
		local pe = m:FindFirstChild("LowerTorso")
		if not (m:IsA("Model") and pe and pe:IsA("BasePart")) then
			continue
		end
		local d = (pe.Position - at).Magnitude
		if d > reach or d < 3 or now - (lastAt[m] or -math.huge) < Personas.REST or not free(m) then
			continue
		end
		local persona = m:GetAttribute("Persona")
		if persona == "Curious" then
			lastAt[m] = now
			n += 1
			local away = Vector3.new(pe.Position.X - at.X, 0, pe.Position.Z - at.Z)
			local dir = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
			local stand = at + dir * math.random(12, 18)
			m:SetAttribute("Watch", "React")
			m:SetAttribute("Home", Vector3.new(stand.X, pe.Position.Y, stand.Z))
			m:SetAttribute("HomeLook", at)
			m:SetAttribute("Pace", 1.3)
			if FILM_PHONE and math.random() < 0.5 then
				-- (P1 rest: half the curious ones get their phone out and film it, Client/DummyLife filmLayer)
				m:SetAttribute("Filming", true)
			end
			say(m, "Curious")
			release(m, math.random(10, 15))
		elseif persona == "Scared" then
			lastAt[m] = now
			n += 1
			say(m, "Scared")
			m:SetAttribute("PanicFrom", at)
			local panic = 4 + math.random() * 2
			m:SetAttribute("PanicUntil", Workspace:GetServerTimeNow() + panic)
			if SCARED_HIDE then
				task.delay(panic + 0.2, hide, m, at)
			end
		elseif persona == "Hero" then
			local victim = hurtNear(at, dummies)
			local vp = victim and victim:FindFirstChild("LowerTorso")
			if victim and victim ~= m and vp and vp:IsA("BasePart") then
				lastAt[m] = now
				n += 1
				local side = Vector3.new(pe.Position.X - vp.Position.X, 0, pe.Position.Z - vp.Position.Z)
				local stand = vp.Position + (if side.Magnitude > 0.1 then side.Unit else Vector3.xAxis) * 2.5
				m:SetAttribute("Watch", "React")
				m:SetAttribute("Home", stand)
				m:SetAttribute("HomeLook", vp.Position)
				m:SetAttribute("Pace", 1.8)
				say(m, "Hero")
				release(m, 8)
				if (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any).HERO_DRAG then
					heroDrag(m, victim, at)
				end
			end
		elseif persona == "Chill" and math.random() < 0.3 then
			lastAt[m] = now
			say(m, "Chill")
		end
	end
end

function Personas.start()
	local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
	-- (4.3 clean-up 28 Nov: PERSONAS is always on; its off path is gone)
	task.spawn(function()
		local dummies = Workspace:WaitForChild("Dummies", 120)
		if not dummies then
			return
		end
		local function give(m: Instance)
			if m:IsA("Model") and m:GetAttribute("Persona") == nil then
				m:SetAttribute("Persona", pick())
			end
		end
		for _, m in dummies:GetChildren() do
			give(m)
		end
		dummies.ChildAdded:Connect(give)
		local okFx, Fx = pcall(function()
			return require(script.Parent:WaitForChild("FxService")) :: any
		end)
		if okFx and Fx then
			Fx.onMoment(function(kind: string, at: Vector3, speed: number, _toy: string, _who: number)
				if kind == "Shot" or kind == "Hit" or kind == "Break" or (kind == "Land" and speed >= 60) then
					heard(kind, at, dummies)
				end
			end)
		end
	end)
end

Personas.heroDrag = heroDrag -- (tests: stage a drag without waiting for a hero to react)

return Personas
