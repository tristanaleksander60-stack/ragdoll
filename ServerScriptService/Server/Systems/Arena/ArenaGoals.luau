--!strict
-- THE VISIT'S GOALS (2 Dec, polish 4, minutes 3-10): one short goal at a time (ArenaTuning.GOALS), always shown on
-- the player's screen with its reward; done pays the cash with a banner and the next goal starts at 0. Starts after
-- the FIRST FIGHT (the record's `firstKo`). After the list it starts over with `need` and `cash` times the round.
-- Fed by ArenaCombat.onGoal (clean hits, KOs, slams, finishers, the KO streak). Kept for this visit only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaCombat = require(script.Parent:WaitForChild("ArenaCombat"))
local ArenaData = require(script.Parent:WaitForChild("ArenaData"))

local ArenaGoals = {}

type State = { i: number, round: number, have: number }
local state: { [Player]: State } = {}

local function current(s: State): (any, number, number)
	local g = T.GOALS[s.i]
	return g, g.need * s.round, g.cash * s.round
end

local function send(p: Player)
	local s = state[p]
	if not s then
		ArenaCombat.send(p, "Goal", { on = false })
		return
	end
	local g, need, cash = current(s)
	ArenaCombat.send(p, "Goal", { on = true, text = string.format(g.text, need), have = math.min(s.have, need), need = need, cash = cash })
end

local function begin(p: Player)
	if state[p] then
		return
	end
	local r = ArenaData.get(p)
	if r and r.firstKo then
		state[p] = { i = 1, round = 1, have = 0 }
		send(p)
	end
end

local function progress(p: Player, kind: string, n: number)
	local s = state[p]
	if not s then
		begin(p) -- (the first real KO turns the goals on; that KO does not count for them)
		return
	end
	local g, need, cash = current(s)
	if g.kind ~= kind then
		return
	end
	local before = s.have
	s.have = if kind == "streak" then math.max(s.have, n) else s.have + n
	if s.have == before then
		return
	end
	if s.have >= need then
		ArenaCombat.reward(p, cash, T.XP_KO, "GOAL")
		ArenaCombat.send(p, "Toast", { text = "GOAL DONE: " .. string.format(g.text, need) .. "  +$" .. cash, color = "FFC83D", big = true })
		s.i += 1
		if s.i > #T.GOALS then
			s.i = 1
			s.round += 1
		end
		s.have = 0
	end
	send(p)
end

function ArenaGoals.start()
	ArenaCombat.onGoal = progress
	local function joined(p: Player)
		local t0 = os.clock()
		while p.Parent == Players and not ArenaData.get(p) and os.clock() - t0 < 30 do
			task.wait(1)
		end
		if p.Parent == Players then
			begin(p)
		end
	end
	Players.PlayerAdded:Connect(function(p)
		task.spawn(joined, p)
	end)
	for _, p in Players:GetPlayers() do
		task.spawn(joined, p)
	end
	Players.PlayerRemoving:Connect(function(p)
		state[p] = nil
	end)
end

-- (a respawned HUD asks again; the client's HUD survives respawns, this is only for a late client)
function ArenaGoals.resend(p: Player)
	send(p)
end

return ArenaGoals
