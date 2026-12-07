--!strict
-- RAGDOLL FIGHTS' PAYBACK · RUN IT BACK (V2 spec 3). When player A knocks player B out, B gets one objective once
-- they stand again (get-up or a new body, within PAYBACK_WAIT s): "PAYBACK +$620 · FINISH A" for
-- PAYBACK_TIME s. Finishing A (the stomp on A while A is OUT) pays T.payback(B's level) on top of the normal finish reward
-- (no double cash), tells B "PAYBACK COMPLETE" and the server "B GOT PAYBACK ON A". One objective per victim at a
-- time; a victim/attacker pair gets a new one only after PAYBACK_PAIR_COOLDOWN s (no farming); never for a self-KO or
-- the lesson; cancelled when the target leaves.
-- (7 Dec, owner) A STREET BOT is a target too (T.PAYBACK_BOTS, less money, PAYBACK_BOT_COOLDOWN): it is known by its
-- name, so the same bot in a new body is still the one. And just before a new body the victim is told where the
-- target is ("PaybackAim"): the respawn camera starts there.
-- ArenaMain chains the hooks (onKO, onFinish).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaCombat = require(script.Parent:WaitForChild("ArenaCombat"))

local ArenaPayback = {}

type Fighter = ArenaCombat.Fighter
type Target = Player | string -- (a string = a street bot, its body's name)
type Objective = { target: Target, untilT: number, cash: number }

local active: { [Player]: Objective } = {}
local waiting: { [Player]: Target } = {} -- victim -> attacker, until the victim stands again
local pairAt: { [string]: number } = {}

ArenaPayback.onClaim = nil :: ((pos: Vector3) -> ())? -- BONE CAM scores it

local function now(): number
	return os.clock()
end

local function pairKey(victim: Player, attacker: Target): string
	return victim.UserId .. ":" .. (if type(attacker) == "string" then attacker else tostring((attacker :: Player).UserId))
end

-- who this fighter is as a target; nil = never one (the lesson's coach, the PIT's own bots)
local function targetOf(f: Fighter): Target?
	if f.player then
		return f.player
	end
	local b = f.bot :: any
	if not T.PAYBACK_BOTS or not b or f.coachOf or b.coach or b.pitFor then
		return nil
	end
	return f.model.Name
end

-- the target's body right now (nil between two bodies)
local function bodyOf(t: Target): Fighter?
	if type(t) ~= "string" then
		return ArenaCombat.ofPlayer(t :: Player)
	end
	for _, f in ArenaCombat.fighters do
		if f.bot and f.model.Name == t and f.model.Parent then
			return f
		end
	end
	return nil
end

local function nameOf(p: Player): string
	local f = ArenaCombat.ofPlayer(p)
	return if f then f.name else p.DisplayName
end

local function open(victim: Player, attacker: Target)
	if victim.Parent ~= Players then
		return
	end
	-- (the sum on the sign is the sum that is paid, also when they level up on the way)
	local me = ArenaCombat.ofPlayer(victim)
	local cash = T.payback(if me then me.level else 1, type(attacker) == "string")
	if type(attacker) == "string" then
		active[victim] = { target = attacker, untilT = now() + T.PAYBACK_TIME, cash = cash }
		ArenaCombat.send(victim, "Payback", { id = 0, bot = attacker, name = attacker, cash = cash, t = T.PAYBACK_TIME })
		return
	end
	local p = attacker :: Player
	if p.Parent ~= Players then
		return
	end
	pairAt[pairKey(victim, p)] = now()
	active[victim] = { target = p, untilT = now() + T.PAYBACK_TIME, cash = cash }
	ArenaCombat.send(victim, "Payback", { id = p.UserId, name = nameOf(p), cash = cash, t = T.PAYBACK_TIME })
end

-- a new body comes: where the one to pay back is now
function ArenaPayback.beforeRespawn(victim: Player)
	local o = active[victim]
	local t = waiting[victim] or (if o and now() < o.untilT then o.target else nil)
	local f = t and bodyOf(t)
	if t and f then
		ArenaCombat.send(victim, "PaybackAim", { p = f.root.Position, id = if type(t) == "string" then 0 else (t :: Player).UserId, bot = if type(t) == "string" then t else nil })
	end
end

function ArenaPayback.onKO(att: Fighter?, vic: Fighter, _move: string)
	if not att or not vic.player or att == vic or vic.coachOf or vic.student or att.student then
		return
	end
	local victim, attacker = vic.player :: Player, targetOf(att) :: any
	if not attacker or victim == attacker then
		return
	end
	local o = active[victim]
	if o and o.target == attacker and now() < o.untilT then
		return -- (already chasing them)
	end
	local last = pairAt[pairKey(victim, attacker)]
	if last and now() - last < (if type(attacker) == "string" then T.PAYBACK_BOT_COOLDOWN else T.PAYBACK_PAIR_COOLDOWN) then
		return
	end
	waiting[victim] = attacker
	-- the objective opens once the victim stands again (got up, or a new body after a finish)
	-- (7 Dec, owner, T.PAYBACK_ON_DEATH: "not when you get up after a KO, only when you die") only a new body opens it
	local koBody = vic.model
	local onDeath = (T :: any).PAYBACK_ON_DEATH == true
	task.spawn(function()
		local t0 = now()
		task.wait(1)
		while now() - t0 < T.PAYBACK_WAIT and waiting[victim] == attacker and victim.Parent == Players do
			local f = ArenaCombat.ofPlayer(victim)
			if onDeath and f and f.state == "Ready" and f.model == koBody then
				-- (review fix) they got up from the KO without dying: no PAYBACK for this one at all (it used to stay
				-- open PAYBACK_WAIT s, so a death by anything else in that time still opened it)
				if waiting[victim] == attacker then
					waiting[victim] = nil
				end
				return
			end
			if f and f.state == "Ready" and (not onDeath or f.model ~= koBody) then
				waiting[victim] = nil
				open(victim, attacker)
				return
			end
			task.wait(0.25)
		end
		if waiting[victim] == attacker then
			waiting[victim] = nil
		end
	end)
end

function ArenaPayback.onFinish(att: Fighter, vic: Fighter)
	if not att.player then
		return
	end
	local p = att.player :: Player
	local o = active[p]
	if not o or o.target ~= targetOf(vic) then
		return
	end
	active[p] = nil
	if now() > o.untilT then
		ArenaCombat.send(p, "PaybackEnd", {})
		return
	end
	if not vic.player then
		-- (a bot: the money and the sign, no notice to the whole server)
		pairAt[pairKey(p, vic.model.Name)] = now()
		ArenaCombat.reward(p, o.cash, 0, "PAYBACK")
		ArenaCombat.send(p, "PaybackDone", { cash = o.cash, name = vic.name })
		ArenaCombat.event(p, "ArenaPayback", o.cash, nil)
		return
	end
	pairAt[pairKey(p, vic.player :: Player)] = now()
	ArenaCombat.reward(p, o.cash, 0, "PAYBACK")
	ArenaCombat.send(p, "PaybackDone", { cash = o.cash, name = vic.name })
	ArenaCombat.broadcast("Toast", { text = att.name .. " GOT PAYBACK ON " .. vic.name .. " \u{1F501}", color = "FFC83D" })
	ArenaCombat.event(p, "ArenaPayback", o.cash, nil)
	if ArenaPayback.onClaim then
		(ArenaPayback.onClaim :: any)(vic.root.Position)
	end
end

function ArenaPayback.start()
	Players.PlayerRemoving:Connect(function(p)
		active[p] = nil
		waiting[p] = nil
		for q, o in active do
			if o.target == p then
				active[q] = nil
				ArenaCombat.send(q, "PaybackEnd", {})
			end
		end
		for q, a in waiting do
			if a == p then
				waiting[q] = nil
			end
		end
	end)
	-- expired objectives are dropped (the client's own timer hides the banner and the marker)
	task.spawn(function()
		while true do
			task.wait(5)
			local t = now()
			for q, o in active do
				if t > o.untilT then
					active[q] = nil
					ArenaCombat.send(q, "PaybackEnd", {})
				end
			end
		end
	end)
end

return ArenaPayback
