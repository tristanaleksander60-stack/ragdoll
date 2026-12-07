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
-- (3 Dec, COME BACK TOMORROW) set by ArenaMain to ArenaShop.login: claims today's login reward if it is not claimed
ArenaGoals.claimLogin = nil :: ((Player) -> ())?

type State = { i: number, round: number, have: number }
local state: { [Player]: State } = {}
-- (3 Dec, NEXT STEP) this visit's KOs and which offers were sent (GROWTH_PLAN #3)
local visitKos: { [Player]: number } = {}
local lost: { [Player]: boolean } = {} -- (STARTER PACK) knocked out once this visit
local offered: { [Player]: { [string]: any } } = {}

-- the cheapest glove the player does not own and can pay for now (nil = none)
local function affordableGlove(r: any): any
	local best = nil
	for _, it in T.SHOP do
		if it.kind == "glove" and it.price > 0 and it.price <= (r.cash or 0) and not (r.gloves and r.gloves[it.id]) then
			if not best or it.price < best.price then
				best = it
			end
		end
	end
	return best
end

-- NEXT STEP (3 Dec, GROWTH_PLAN #3: minutes 2-10): the card that offers the next thing once, at its moment:
-- "gloves" right after the first real KO (lesson + first KO cash buys the first pair) and whenever a goal pays
-- enough for a new pair (OFFER_GLOVES_MAX a visit); "pit" after the visit's PIT_OFFER_KOS-th KO for a player who
-- never fought in THE PIT
-- (3 Dec, owner: "the starter and gloves cards came again and again") a card with the same offer (key) is shown
-- once per OFFER_AGAIN s, across visits and servers (the saved record's `offers`)
local function shownLately(r: any, key: string): boolean
	r.offers = r.offers or {}
	local at = r.offers[key]
	return type(at) == "number" and os.time() - at < (T :: any).OFFER_AGAIN
end
local function markShown(r: any, key: string)
	r.offers = r.offers or {}
	r.offers[key] = os.time()
end

local function offer(p: Player, kind: string)
	local r = ArenaData.get(p)
	if p.Parent ~= Players or not r or not (T :: any).NEXT_STEP then
		return
	end
	local o = offered[p]
	if not o then
		o = { gloveN = 0 }
		offered[p] = o
	end
	if kind == "tomorrow" then
		-- COME BACK TOMORROW (GROWTH_PLAN #4): today's login reward is claimed for them here (most never open
		-- DAILY), then the card shows tomorrow's; the client turns the button into the notification opt-in when
		-- Roblox allows the prompt (13+, not prompted in 30 days)
		if o.tomorrow then
			return
		end
		o.tomorrow = true
		local claim = ArenaGoals.claimLogin
		if claim then
			pcall(claim, p)
		end
		if not (T :: any).OFFER_CARDS then
			return -- (7 Dec, owner: no cards; the day's reward is still claimed for them)
		end
		local streak = (r.login and r.login.streak) or 0
		local day = (streak % #T.LOGIN_REWARDS) + 1
		ArenaCombat.send(p, "Offer", { kind = "tomorrow", title = "\u{1F4C5} COME BACK TOMORROW", line = "DAY " .. day .. " REWARD: $" .. T.LOGIN_REWARDS[day] .. " \u{00B7} keep your streak", go = "GOT IT", notify = true })
		return
	end
	if kind == "firstShop" then
		-- (7 Dec, T.FIRST_KO_SHOP_CARD, owner: "nobody opens the shop"; 4 of 241 visits) one card, once per player ever,
		-- right after the first KO: you can afford gloves now, the button opens the SHOP (it buys nothing by itself)
		if type(r.offers) == "table" and r.offers.firstShop ~= nil then
			return
		end
		markShown(r, "firstShop")
		local g = affordableGlove(r)
		ArenaCombat.send(p, "Offer", { kind = "shop", title = "\u{1F94A} NEW GLOVES UNLOCKED", line = if g then (string.upper(g.name) .. " \u{00B7} $" .. g.price .. " \u{00B7} you can buy them now") else "Spend your cash in the SHOP", go = "OPEN SHOP" })
		return
	end
	-- (7 Dec, owner: "remove this pop-up [NEW GLOVES] and the one with the starter pack") no card ever comes up by itself;
	-- the glove bar under the cash and the red (!) on BAG show it, the STARTER PACK stays in the SHOP
	if not (T :: any).OFFER_CARDS then
		return
	end
	if kind == "starter" then
		-- STARTER PACK (3 Dec, GROWTH_PLAN #5: 0 Robux in 3 days, nobody saw the shop): offered once a visit, to a
		-- player who has not bought it, after their first loss (STARTER_OFFER_DELAY s, when they are up again) or
		-- their STARTER_OFFER_KOS-th KO, whichever comes first. The button opens Roblox's own purchase prompt.
		if o.starter or r.starter or not (T :: any).STARTER_OFFER or shownLately(r, "starter") then
			return
		end
		o.starter = true
		markShown(r, "starter")
		local st = T.STARTER
		ArenaCombat.send(p, "Offer", { kind = "starter", id = st.id, title = "\u{1F381} STARTER PACK", line = "$" .. st.cash .. " + BOXER + RED GLOVES \u{00B7} once only", go = "GET IT \u{00B7} R$" .. st.robux })
		return
	end
	if kind == "pit" then
		if o.pit or (r.rWins or 0) + (r.rLosses or 0) > 0 or shownLately(r, "pit") then
			return
		end
		o.pit = true
		markShown(r, "pit")
		ArenaCombat.send(p, "Offer", { kind = "pit", title = "\u{1F94A} READY FOR THE PIT?", line = "1v1, best of 3. A fight is always found.", go = "FIGHT 1v1" })
		return
	end
	local g = affordableGlove(r)
	if not g or o.gloveN >= (T :: any).OFFER_GLOVES_MAX or shownLately(r, "g_" .. g.id) then
		return
	end
	o.gloveN += 1
	markShown(r, "g_" .. g.id)
	ArenaCombat.send(p, "Offer", { kind = "gloves", id = g.id, title = "\u{1F94A} NEW GLOVES: " .. string.upper(g.name), line = g.line .. " \u{00B7} $" .. g.price, go = "BUY + WEAR" })
end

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
	if kind == "kos" then
		visitKos[p] = (visitKos[p] or 0) + n
		if visitKos[p] == (T :: any).PIT_OFFER_KOS then
			task.delay(2.5, offer, p, "pit")
		elseif visitKos[p] == (T :: any).STARTER_OFFER_KOS then
			task.delay(2.5, offer, p, "starter")
		end
	end
	local s = state[p]
	if not s then
		begin(p) -- (the first real KO turns the goals on; that KO does not count for them)
		if state[p] then
			task.delay(2.5, offer, p, if (T :: any).FIRST_KO_SHOP_CARD then "firstShop" else "gloves") -- (the FIRST KO bonus has just been paid)
		end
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
		local o = offered[p]
		if not o then
			o = { gloveN = 0 }
			offered[p] = o
		end
		o.goals = (o.goals or 0) + 1
		-- (the visit's TOMORROW_AFTER_GOALS-th goal: the COME BACK TOMORROW card instead of a gloves card)
		if o.goals == (T :: any).TOMORROW_AFTER_GOALS then
			task.delay(2, offer, p, "tomorrow")
		else
			task.delay(2, offer, p, "gloves")
		end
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
		visitKos[p] = nil
		offered[p] = nil
		lost[p] = nil
	end)
end

-- (3 Dec, STARTER PACK) a player was knocked out (ArenaMain's onKO chain; not in THE PIT): the first loss of the
-- visit offers the STARTER PACK once they are up again
function ArenaGoals.onKnockedOut(vic: any)
	local p = vic and vic.player
	if not p or vic.student or lost[p] then
		return
	end
	lost[p] = true
	task.delay((T :: any).STARTER_OFFER_DELAY, offer, p, "starter")
end

-- (a respawned HUD asks again; the client's HUD survives respawns, this is only for a late client)
function ArenaGoals.resend(p: Player)
	send(p)
end

return ArenaGoals
