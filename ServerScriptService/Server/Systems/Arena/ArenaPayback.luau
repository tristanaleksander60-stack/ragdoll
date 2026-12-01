--!strict
-- RAGDOLL FIGHTS' PAYBACK · RUN IT BACK (V2 spec 3). When player A knocks player B out, B gets one objective once
-- they stand again (get-up or a new body, within PAYBACK_WAIT s): "RUN IT BACK · FINISH A FOR +$50" for
-- PAYBACK_TIME s. Finishing A (the stomp on A while A is OUT) pays PAYBACK_CASH on top of the normal finish reward
-- (no double cash), tells B "PAYBACK COMPLETE" and the server "B GOT PAYBACK ON A". One objective per victim at a
-- time; a victim/attacker pair gets a new one only after PAYBACK_PAIR_COOLDOWN s (no farming); never for a KO
-- without a player attacker, a self-KO, the lesson or a bot; cancelled when the target leaves.
-- ArenaMain chains the hooks (onKO, onFinish).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaCombat = require(script.Parent:WaitForChild("ArenaCombat"))

local ArenaPayback = {}

type Fighter = ArenaCombat.Fighter
type Objective = { target: Player, untilT: number }

local active: { [Player]: Objective } = {}
local waiting: { [Player]: Player } = {} -- victim -> attacker, until the victim stands again
local pairAt: { [string]: number } = {}

ArenaPayback.onClaim = nil :: ((pos: Vector3) -> ())? -- BONE CAM scores it

local function now(): number
	return os.clock()
end

local function pairKey(victim: Player, attacker: Player): string
	return victim.UserId .. ":" .. attacker.UserId
end

local function nameOf(p: Player): string
	local f = ArenaCombat.ofPlayer(p)
	return if f then f.name else p.DisplayName
end

local function open(victim: Player, attacker: Player)
	if victim.Parent ~= Players or attacker.Parent ~= Players then
		return
	end
	pairAt[pairKey(victim, attacker)] = now()
	active[victim] = { target = attacker, untilT = now() + T.PAYBACK_TIME }
	ArenaCombat.send(victim, "Payback", { id = attacker.UserId, name = nameOf(attacker), cash = T.PAYBACK_CASH, t = T.PAYBACK_TIME })
end

function ArenaPayback.onKO(att: Fighter?, vic: Fighter, _move: string)
	if not att or not att.player or not vic.player or att == vic or vic.coachOf or vic.student or att.student then
		return
	end
	local victim, attacker = vic.player :: Player, att.player :: Player
	if victim == attacker then
		return
	end
	local o = active[victim]
	if o and o.target == attacker and now() < o.untilT then
		return -- (already chasing them)
	end
	local last = pairAt[pairKey(victim, attacker)]
	if last and now() - last < T.PAYBACK_PAIR_COOLDOWN then
		return
	end
	waiting[victim] = attacker
	-- the objective opens once the victim stands again (got up, or a new body after a finish)
	task.spawn(function()
		local t0 = now()
		task.wait(1)
		while now() - t0 < T.PAYBACK_WAIT and waiting[victim] == attacker and victim.Parent == Players do
			local f = ArenaCombat.ofPlayer(victim)
			if f and f.state == "Ready" then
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
	if not att.player or not vic.player then
		return
	end
	local p = att.player :: Player
	local o = active[p]
	if not o or o.target ~= vic.player then
		return
	end
	active[p] = nil
	if now() > o.untilT then
		ArenaCombat.send(p, "PaybackEnd", {})
		return
	end
	pairAt[pairKey(p, vic.player :: Player)] = now()
	ArenaCombat.reward(p, T.PAYBACK_CASH, 0, "PAYBACK")
	ArenaCombat.send(p, "PaybackDone", { cash = T.PAYBACK_CASH, name = vic.name })
	ArenaCombat.broadcast("Toast", { text = att.name .. " GOT PAYBACK ON " .. vic.name .. " \u{1F501}", color = "FFC83D" })
	ArenaCombat.event(p, "ArenaPayback", T.PAYBACK_CASH, nil)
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
