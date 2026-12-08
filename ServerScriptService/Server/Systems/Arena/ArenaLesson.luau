--!strict
-- RAGDOLL FIGHTS' lesson (ARENA_SPEC 5.1): COACH BONES (our character: a big rig, grey, "[60] COACH BONES") teaches
-- each new player in their own slot of the lesson yard, one big word at a time: FISTS UP, PUNCH x3, BLOCK 2 of his
-- slow punches, DODGE his kick, KICK, ELBOW, SLAM, FINISH him while he is OUT. Each step is done only by doing it
-- for real (a landed, unblocked hit; a real block; a real dodge; a completed slam; a stomp on the OUT coach), and
-- the step's one allowed intent (ArenaTuning LESSON_STEPS.allow) is the only one let through (ArenaMain asks
-- `allows`). After 25 s (GUIDE_FAST) the instruction only repeats as a hint; a SKIP button shows after step 3. The
-- coach stands at the step's distance in front of the student, never goes OUT except in the FINISH step, and his
-- hits on the student do 2 damage and never take them under 30 HP. At the end: CLASS OVER, the badge SCHOOLED,
-- +$50, the record's `lesson` flag, the student relaxed, a fresh body on the block, and RICO's FIGHT ME.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaCombat = require(script.Parent:WaitForChild("ArenaCombat"))
local ArenaBots = require(script.Parent:WaitForChild("ArenaBots"))
local ArenaData = require(script.Parent:WaitForChild("ArenaData"))
local ArenaVisits = require(script.Parent:WaitForChild("ArenaVisits"))

local ArenaLesson = {}

type Fighter = ArenaCombat.Fighter
type Lesson = {
	player: Player,
	slot: number,
	step: number,
	count: number,
	stepAt: number,
	coach: Fighter?,
	nextMove: number,
	koDone: boolean,
	ended: boolean,
	kickFrom: number, -- DODGE step: from the wind-up's start ...
	kickTo: number, -- ... to LESSON_DUCK_SLACK s after the strike, any duck counts
	pressed: boolean, -- (LESSON_ANSWER) BLOCK was pressed in this step: it stays up until his punch has landed on it
	letGo: boolean, -- ... and the button was let go before that
	filmer: Model?, -- (2 Dec) the kid filming the lesson
}

local lessons: { [Player]: Lesson } = {}
local points: any = nil

local function now(): number
	return os.clock()
end

local function freeSlot(): number
	local used = {}
	for _, l in lessons do
		used[l.slot] = true
	end
	for i = 1, #points.lessonSlots do
		if not used[i] then
			return i
		end
	end
	return math.random(1, #points.lessonSlots)
end

local function tell(l: Lesson, hint: boolean?)
	local s = T.LESSON_STEPS[l.step]
	if not s then
		return
	end
	ArenaCombat.send(l.player, "Lesson", {
		step = l.step, total = #T.LESSON_STEPS, id = s.id, word = s.word, allow = s.allow, btn = s.btn,
		pc = s.pc, pad = s.pad, phone = s.phone, need = (s :: any).need or 1, count = l.count,
		skip = l.step > T.LESSON_SKIP_AFTER, hint = hint == true, coach = if l.coach then l.coach.model else nil,
	})
end

local function studentOf(l: Lesson): Fighter?
	return ArenaCombat.ofPlayer(l.player)
end

local function done(l: Lesson, skipped: boolean)
	if l.ended then
		return
	end
	l.ended = true
	local p = l.player
	-- the student leaves relaxed: fists down, no block (the fresh body on the block starts relaxed too)
	local sf = studentOf(l)
	if sf then
		ArenaCombat.setBlock(sf, false)
		ArenaCombat.setSquared(sf, false)
	end
	ArenaData.edit(p, function(r)
		r.lesson = true
	end)
	ArenaCombat.send(p, "LessonDone", { skipped = skipped })
	if not skipped then
		ArenaCombat.badge(p, "SCHOOLED")
		ArenaCombat.reward(p, T.LESSON_CASH, 0, "CLASS OVER")
	end
	ArenaCombat.step(p, "LessonDone")
	ArenaVisits.mark(p, "tLesson")
	-- (8 Dec, owner: "a small thank you for joining gift with a quiet notice: the first tape free after the tutorial",
	-- T.WELCOME_GIFT) once the yard is left, the gloves go on and a small note shows in the corner news (once: only
	-- while the player has not got them yet)
	local wg = (T :: any).WELCOME_GIFT
	if wg then
		task.delay(((T :: any).LESSON_LEAVE or 2.6) + wg.after, function()
			local r = ArenaData.get(p)
			if p.Parent and r and not r.gloves[wg.glove] then
				require(script.Parent:WaitForChild("ArenaShop")).give(p, wg.glove, true)
				ArenaCombat.send(p, "Toast", { text = wg.text, color = wg.color })
			end
		end)
	end
	-- (7 Dec, owner: "2-3 seconds after the tutorial before you are teleported", T.LESSON_LEAVE; replaces the 2.6 s
	-- wait) the yard is left at once; CLASS OVER shows on the block
	task.delay(if skipped then 0.3 else ((T :: any).LESSON_LEAVE or 2.6), function()
		local coach = l.coach
		if coach then
			ArenaCombat.unregister(coach)
			coach.model:Destroy()
		end
		if l.filmer then
			(l.filmer :: Model):Destroy()
			l.filmer = nil
		end
		lessons[p] = nil
		if p.Parent ~= Players then
			return
		end
		p:SetAttribute("InLesson", false) -- (7 Dec: the next body plays the GTA intro)
		ArenaCombat.toBlock(p)
		-- (FIRST FIGHT BOT, 3 Dec) an easy bot walks up and starts the first real fight at once
		task.delay((T :: any).FIRST_FIGHT_DELAY or 3, function()
			if p.Parent == Players then
				ArenaBots.firstFight(p, function(): boolean
					local r = ArenaData.get(p)
					return r == nil or r.firstKo == true
				end)
			end
		end)
	end)
end

-- the coach's one clean hit, straight at the student
local function strike(l: Lesson, move: string): boolean
	local coach, student = l.coach, studentOf(l)
	if not coach or not student or l.ended or coach.state ~= "Ready" then
		return false
	end
	coach.lastPunchEnd = -10 -- (always a jab, never a combo)
	local d = Vector3.new(student.root.Position.X - coach.root.Position.X, 0, student.root.Position.Z - coach.root.Position.Z)
	return ArenaCombat.attack(coach, move, if d.Magnitude > 0.1 then d.Unit else coach.root.CFrame.LookVector)
end

local function advance(l: Lesson)
	if l.letGo then
		-- (the button was let go while he swung: the arms come down now)
		local f = studentOf(l)
		task.delay(0.35, function()
			if f and f.model.Parent then
				ArenaCombat.setBlock(f, false)
			end
		end)
	end
	l.pressed = false
	l.letGo = false
	ArenaCombat.send(l.player, "LessonTick", { step = l.step })
	l.step += 1
	l.count = 0
	l.stepAt = now()
	l.nextMove = now() + 1.2
	l.koDone = false
	if l.step > #T.LESSON_STEPS then
		-- (7 Dec, SLAM end) the slam lands, then a moment to see him lie there before the camera goes back to third
		local last = T.LESSON_STEPS[#T.LESSON_STEPS]
		if last.id == "Slam" then
			task.delay(1.2, function()
				done(l, false)
			end)
		else
			done(l, false)
		end
		return
	end
	tell(l)
end

local function lessonOf(f: Fighter?): Lesson?
	if not f then
		return nil
	end
	for _, l in lessons do
		if l.coach == f or (f.player == l.player) then
			return l
		end
	end
	return nil
end

local function stepId(l: Lesson): string
	local s = T.LESSON_STEPS[l.step]
	return if s then s.id else ""
end

-- THE FILMER (2 Dec, owner: "an NPC filming during the tutorial, so it feels like your first fight"): a player-looking
-- kid off to the side of the two fighters, phone held up at them, a red REC light and a REC tag over his head. Not a
-- fighter (no plate, nobody can hit or aim at him); gone with the lesson.
local FILMER = { name = "FILMER", tag = "kxng.films", level = 1, skin = "8D5A3B", top = "222222", legs = "222222", pkg = "man",
	look = { faceTex = 0, wear = { { 12805077075, "Hat" }, { 16094950806, "Jacket" }, { 132593147932829, "Pants" }, { 12555145356, "Neck" } } },
	body = { h = 0.97, w = 0.96, d = 0.96, head = 1, type = 0, prop = 0 } }
local function filmerPart(m: Instance, name: string, size: Vector3, color: Color3, mat: Enum.Material): Part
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
local function spawnFilmer(l: Lesson)
	local slot = points.lessonSlots[l.slot]
	local a, b = slot.player.Position, slot.coach.Position
	local mid = (a + b) / 2
	local along = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	along = if along.Magnitude > 0.1 then along.Unit else Vector3.new(0, 0, -1)
	-- (2 Dec, owner: four lessons side by side must not clash) the slots are 18 studs apart: every filmer stands
	-- 5 studs to the SAME side of his own pair and a little behind the student, inside his own lane, never in the next one
	local side = Vector3.new(1, 0, 0)
	if math.abs(along.X) > 0.7 then
		side = Vector3.new(0, 0, 1)
	end
	local at = mid + side * 5 - along * 3
	local ok, rig = pcall(ArenaBots.makeRig, FILMER, CFrame.lookAt(at, Vector3.new(mid.X, at.Y, mid.Z)))
	if not ok or not rig then
		return
	end
	local model = rig :: Model
	model.Name = "LessonFilmer"
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = true
	end
	-- (nobody bumps into him, nothing hits him)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	local h = model:FindFirstChildOfClass("Humanoid")
	if h then
		h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	-- the right arm up and forward, the elbow bent: the phone in front of his face
	-- (Motor6D rigs: the joint's C0; Avatar Joint Upgrade rigs: the AnimationConstraint's Transform)
	local function bend(partName: string, jointName: string, rot: CFrame)
		local p = model:FindFirstChild(partName)
		local j = p and p:FindFirstChild(jointName)
		if j and j:IsA("Motor6D") then
			j.C0 = j.C0 * rot
		elseif j and j:IsA("AnimationConstraint") then
			pcall(function()
				(j :: any).Transform = rot
			end)
		end
	end
	-- (2 Dec, owner: the phone points AT the fight, not up in the air) the arm straight out in front at eye level,
	-- the elbow only a little bent, so the phone sits ahead of his face aimed at the two fighters
	bend("RightUpperArm", "RightShoulder", CFrame.Angles(math.rad(92), math.rad(-12), 0))
	bend("RightLowerArm", "RightElbow", CFrame.Angles(math.rad(18), 0, 0))
	bend("Head", "Neck", CFrame.Angles(math.rad(-6), 0, 0))
	local hand = model:FindFirstChild("RightHand") :: BasePart?
	if hand then
		local ph = Instance.new("Model")
		ph.Name = "FilmerPhone"
		local body = filmerPart(ph, "Body", Vector3.new(0.84, 1.66, 0.12), Color3.fromRGB(26, 28, 34), Enum.Material.SmoothPlastic)
		body.CFrame = hand.CFrame * CFrame.new(0, -0.35, -0.12) * CFrame.Angles(math.rad(-90), 0, 0)
		local led = filmerPart(ph, "RecLight", Vector3.new(0.14, 0.14, 0.04), Color3.fromRGB(255, 30, 40), Enum.Material.Neon)
		led.Shape = Enum.PartType.Ball
		led.CFrame = body.CFrame * CFrame.new(0.22, 0.6, -0.08)
		local glow = Instance.new("PointLight")
		glow.Color = Color3.fromRGB(255, 40, 50)
		glow.Range = 5
		glow.Brightness = 2
		glow.Parent = led
		local w1 = Instance.new("WeldConstraint")
		w1.Part0 = hand
		w1.Part1 = body
		w1.Parent = body
		local w2 = Instance.new("WeldConstraint")
		w2.Part0 = body
		w2.Part1 = led
		w2.Parent = led
		ph.Parent = model
		TweenService:Create(led, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.8 }):Play()
	end
	local head = model:FindFirstChild("Head")
	if head then
		local g = Instance.new("BillboardGui")
		g.Name = "RecTag"
		g.Size = UDim2.fromOffset(120, 30)
		g.SizeOffset = Vector2.new(0, 0.5)
		g.StudsOffset = Vector3.new(0, 1.3, 0)
		g.MaxDistance = 80
		g.LightInfluence = 0
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundColor3 = Color3.fromRGB(220, 24, 36)
		t.TextColor3 = Color3.new(1, 1, 1)
		t.Font = Enum.Font.LuckiestGuy
		t.TextScaled = true
		t.Text = "\u{25CF} REC"
		t.Parent = g
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.3, 0)
		c.Parent = t
		g.Parent = head
	end
	l.filmer = model
end

local function spawnCoach(l: Lesson)
	local slot = points.lessonSlots[l.slot]
	local f = ArenaBots.spawnBot(T.COACH, slot.coach, { coach = true, lessonOut = true })
	l.coach = f
	if not l.filmer or not (l.filmer :: Model).Parent then
		pcall(spawnFilmer, l)
	end
end

-- ArenaCombat.placeSpawn: a player whose lesson is not done is put in a yard slot (true), else nothing (false).
function ArenaLesson.placeSpawn(player: Player, character: Model): boolean
	local t0 = now()
	while not ArenaData.get(player) and now() - t0 < 6 and player.Parent == Players do
		task.wait(0.2)
	end
	local r = ArenaData.get(player)
	if not r or r.lesson then
		player:SetAttribute("InLesson", false) -- (7 Dec: the client's GTA intro waits for this)
		return false
	end
	local l = lessons[player]
	if not l then
		l = { player = player, slot = freeSlot(), step = 1, count = 0, stepAt = now(), coach = nil, nextMove = 0, koDone = false, ended = false, kickFrom = 0, kickTo = 0, pressed = false, letGo = false }
		lessons[player] = l
		ArenaCombat.step(player, "Joined") -- (a new player: logs Joined first if the join-time check has not yet)
		ArenaCombat.step(player, "LessonStart")
	end
	local lesson = l :: Lesson
	if lesson.ended then
		player:SetAttribute("InLesson", false)
		return false
	end
	player:SetAttribute("InLesson", true) -- (7 Dec: no GTA intro in the lesson)
	character:PivotTo(points.lessonSlots[lesson.slot].player)
	if not lesson.coach or not lesson.coach.model.Parent then
		spawnCoach(lesson)
	end
	task.delay(0.5, tell, lesson)
	return true
end

-- The strict gate (ArenaMain, before any intent is used): a player in the lesson may only send the step's one
-- intent; FISTS only puts the fists up (never down); BlockOff is always fine. Menus, run and the rest are dropped.
function ArenaLesson.allows(player: Player, kind: string): boolean
	local l = lessons[player]
	if not l or l.ended then
		return true
	end
	if kind == "BlockOff" then
		if l.pressed then
			l.letGo = true -- (a tap is enough: the block stays up until he has hit it)
			return false
		end
		return true
	end
	local s = T.LESSON_STEPS[l.step]
	if not s or kind ~= s.allow then
		return false
	end
	if T.LESSON_ANSWER and kind == "BlockOn" and s.id == "Block" then
		if not l.pressed then
			l.nextMove = now()
		end
		l.pressed = true
		l.letGo = false
	end
	if kind == "Fists" then
		local f = ArenaCombat.ofPlayer(player)
		return f ~= nil and not f.squared
	end
	-- DUCK HIS KICK: any duck from the wind-up's "!" until just after the strike counts (no frame-perfect timing);
	-- the duck's i-frames are stretched over the kick so it visibly misses, and the step passes then
	if kind == "Dodge" and s.id == "Dodge" then
		local t = now()
		local f = ArenaCombat.ofPlayer(player)
		if T.LESSON_ANSWER and f and t > l.kickTo and strike(l, "Kick") then
			l.kickFrom = t
			l.kickTo = t + T.MOVES.Kick.startup + T.LESSON_DUCK_SLACK
		end
		if f and t >= l.kickFrom and t <= l.kickTo then
			local kickTo = l.kickTo
			task.defer(function()
				f.iframesUntil = math.max(f.iframesUntil, kickTo)
			end)
			task.delay(math.max(0.35, kickTo - t), function()
				if not l.ended and stepId(l) == "Dodge" then
					advance(l)
				end
			end)
		end
	end
	return true
end

function ArenaLesson.skip(player: Player)
	local l = lessons[player]
	if l and l.step > T.LESSON_SKIP_AFTER then
		done(l, true)
	end
end

------------------------------------------------------------------------------------------------
-- hooks from ArenaCombat (ArenaMain chains them)

function ArenaLesson.filter(att: Fighter, vic: Fighter, _move: string, dmg: number): number
	if vic.coachOf or ((vic.bot :: any) and (vic.bot :: any).coach) then
		return 0
	end
	if att.coachOf or ((att.bot :: any) and (att.bot :: any).coach) then
		return math.max(0, math.min(2, vic.hp - 30))
	end
	return dmg
end

function ArenaLesson.onSquared(f: Fighter)
	local l = if f.player then lessons[f.player :: Player] else nil
	if l and not l.ended and stepId(l) == "Fists" then
		advance(l)
	end
end

function ArenaLesson.onLanded(att: Fighter, vic: Fighter, move: string, blocked: boolean, parried: boolean)
	local l = lessonOf(att) or lessonOf(vic)
	if not l or l.ended then
		return
	end
	local id = stepId(l)
	local fromStudent = att.player == l.player
	if fromStudent then
		-- only clean hits on the coach count (not blocked, not parried)
		if vic ~= l.coach or blocked or parried then
			return
		end
		local need = (T.LESSON_STEPS[l.step] :: any).need or 1
		if id == "Punch" and string.sub(move, 1, 5) == "Punch" then
			l.count += 1
			ArenaCombat.send(l.player, "LessonCount", { count = l.count, need = need })
			if l.count >= need then
				advance(l)
			end
		elseif (id == "Kick" and move == "Kick") or (id == "Elbow" and move == "Elbow") or (id == "Slam" and move == "Slam") then
			advance(l)
		end
	elseif id == "Block" and att == l.coach and (blocked or parried) then
		local need = (T.LESSON_STEPS[l.step] :: any).need or 1
		l.count += 1
		ArenaCombat.send(l.player, "LessonCount", { count = l.count, need = need })
		if l.count >= need then
			advance(l)
		end
	end
end

function ArenaLesson.onAvoided(att: Fighter, vic: Fighter, move: string, how: string)
	local l = lessonOf(vic)
	if l and not l.ended and att == l.coach and stepId(l) == "Dodge" and move == "Kick" and how == "dodge" then
		advance(l)
	end
end

function ArenaLesson.onFinish(att: Fighter, vic: Fighter)
	local l = lessonOf(vic)
	if l and not l.ended and vic == l.coach and att.player == l.player then
		advance(l)
	end
end

------------------------------------------------------------------------------------------------
-- the coach's own moves, per step

local function coachTick(l: Lesson)
	local coach = l.coach
	local student = studentOf(l)
	if not coach or not coach.model.Parent or not student or l.ended then
		return
	end
	if coach.coachOf ~= student then
		coach.coachOf = student
		student.student = true
	end
	-- the student's fists are up for the whole lesson (owner 1 Dec late: no FISTS step)
	if not student.squared and student.state == "Ready" then
		ArenaCombat.setSquared(student, true)
	end
	local t = now()
	if t - l.stepAt > T.LESSON_STEP_SKIP then
		-- GUIDE_FAST: never passes a step, only repeats the instruction as a hint
		l.stepAt = t
		tell(l, true)
	end
	local id = stepId(l)
	if coach.state ~= "Ready" then
		return
	end
	local cpos, spos = coach.root.Position, student.root.Position
	local to = Vector3.new(spos.X - cpos.X, 0, spos.Z - cpos.Z)
	local dist = to.Magnitude
	local dir = if dist > 0.01 then to / dist else Vector3.new(0, 0, 1)
	ArenaBots.face(coach, spos)
	local h = coach.humanoid
	h.WalkSpeed = 10
	-- stand at this step's distance, straight in front of the student (the slot's own line)
	local slot = points.lessonSlots[l.slot]
	local fwd = slot.coach.Position - slot.player.Position
	fwd = Vector3.new(fwd.X, 0, fwd.Z)
	fwd = if fwd.Magnitude > 0.1 then fwd.Unit else -dir
	local s = T.LESSON_STEPS[l.step]
	local want = spos + fwd * (if s then s.dist else 4)
	if Vector3.new(want.X - cpos.X, 0, want.Z - cpos.Z).Magnitude > 1 then
		h:MoveTo(Vector3.new(want.X, cpos.Y, want.Z))
	end
	if id == "Fists" then
		ArenaCombat.setSquared(coach, false)
		return
	end
	if not coach.squared then
		ArenaCombat.setSquared(coach, true)
	end
	if T.LESSON_ANSWER and (id == "Block" or id == "Dodge") then
		if l.pressed and student.state == "Ready" then
			if not student.blocking then
				ArenaCombat.setBlock(student, true) -- (pressed while the own punch still ran: it goes up as soon as it can)
			end
			if student.blocking and t >= l.nextMove and dist < 6.5 and strike(l, "Punch") then
				l.nextMove = t + 1 -- (again only if this one missed)
			end
		end
	elseif id == "Block" or id == "Dodge" then
		if t >= l.nextMove and dist < 6.5 then
			local move = if id == "Block" then "Punch" else "Kick"
			local windup = if id == "Block" then T.LESSON_WINDUP_PUNCH else T.LESSON_WINDUP_KICK
			l.nextMove = t + windup + 2.2
			if id == "Dodge" then
				l.kickFrom = t
				l.kickTo = t + windup + T.MOVES.Kick.startup + T.LESSON_DUCK_SLACK
			end
			ArenaCombat.broadcast("Windup", { a = coach.model, m = move, t = windup })
			task.delay(windup, function()
				if stepId(l) == id then
					strike(l, move)
				end
			end)
		end
	elseif id == "Slam" then
		-- (7 Dec, T.LESSON_SLAM_END) he waits on 1 HP, so the student's slam is the KO
		coach.hp = math.min(coach.hp, 1)
	elseif id == "Finish" then
		-- he drops where he stands (no launch), inside stomp reach
		if not l.koDone and t >= l.nextMove and dist < T.MOVES.Stomp.range then
			l.koDone = true
			coach.hp = 1
			ArenaCombat.knockOut(nil, coach, "Punch3", Vector3.zero)
		end
	end
end

function ArenaLesson.start(pts: any)
	points = pts
	Players.PlayerRemoving:Connect(function(p)
		local l = lessons[p]
		if l then
			l.ended = true
			local coach = l.coach
			if coach then
				ArenaCombat.unregister(coach)
				coach.model:Destroy()
			end
			lessons[p] = nil
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.1)
			for _, l in lessons do
				local ok, err = pcall(coachTick, l)
				if not ok then
					warn("[ArenaLesson] " .. tostring(err))
				end
				-- the coach got up in the FINISH step without being finished: down again in a moment
				if l.koDone and l.coach and l.coach.state == "Ready" and stepId(l) == "Finish" then
					l.koDone = false
					l.nextMove = now() + 1
				end
			end
		end
	end)
end

return ArenaLesson
