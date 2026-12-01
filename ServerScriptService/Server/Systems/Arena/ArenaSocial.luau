--!strict
-- RAGDOLL FIGHTS' social layer (master spec phases 7 and 11), all decided here on the server.
--   PLAYER CARD ("Who", a UserId): the avatar, name, level, career rank and Pit tier of another player.
--   SQUARE UP (phase 7, apart from PARTY): a direct challenge. ACCEPT/DECLINE, INVITE_TIME s to answer, at most
--     INVITE_RATE invites per 30 s and INVITE_COOLDOWN s between two invites to the same player, never yourself.
--     On ACCEPT both are told, both square up where they stand (no teleport, no hit), and each is the other's
--     preferred target (the client's auto-face) until one KOs the other, one leaves, or RIVAL_TIME s pass. The pair
--     ignores the rookie shield (they agreed to fight); nothing else changes, so no one is protected by it.
--   PARTY (phase 11): up to PARTY_MAX players, a leader, invites with ACCEPT/DECLINE, leave, kick (leader), the leader
--     passes on when they leave, and members cannot hit each other while PARTY_PROTECT is on.
-- Intents (ArenaMain.extra): Who, Invite, Answer ("<id>_1"/"<id>_0"), Party, PartyAnswer, PartyLeave, PartyKick.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaCombat = require(script.Parent:WaitForChild("ArenaCombat"))
local ArenaData = require(script.Parent:WaitForChild("ArenaData"))

local ArenaSocial = {}

type Fighter = ArenaCombat.Fighter
type Invite = { id: string, from: Player, to: Player, kind: string, at: number }
type Party = { leader: Player, members: { Player } }

local RIVAL_TIME = 180

local invites: { [string]: Invite } = {}
local sent: { [Player]: { number } } = {} -- invite times (rate limit)
local lastPair: { [string]: number } = {} -- "from_to_kind" -> time
local rivals: { [Player]: { other: Player, untilAt: number } } = {}
local partyOf: { [Player]: Party } = {}
local nextId = 0

local function now(): number
	return os.clock()
end

local function toast(p: Player, text: string, color: string?)
	ArenaCombat.send(p, "Toast", { text = text, color = color or "9AA0AA" })
end

local function playerById(uid: any): Player?
	local n = tonumber(uid)
	if not n then
		return nil
	end
	local p = Players:GetPlayerByUserId(n)
	return if p and p.Parent == Players then p else nil
end

local function rateOk(p: Player): boolean
	local t = now()
	local keep = {}
	for _, at in sent[p] or {} do
		if t - at < 30 then
			table.insert(keep, at)
		end
	end
	sent[p] = keep
	if #keep >= T.INVITE_RATE then
		return false
	end
	table.insert(keep, t)
	return true
end

------------------------------------------------------------------------------------------------
-- the player card

function ArenaSocial.who(p: Player, uid: any)
	local q = playerById(uid)
	if not q then
		return
	end
	local r = ArenaData.get(q)
	local level = if r then T.level(r.xp) else 1
	local mine = partyOf[p]
	ArenaCombat.send(p, "Card", {
		uid = q.UserId, name = q.DisplayName, user = q.Name, level = level, rank = T.rank(level),
		tier = if r then T.tier(r.rp) else "STREET", kos = if r then r.kos else 0,
		self = q == p, inParty = mine ~= nil and table.find(mine.members, q) ~= nil,
		rival = rivals[p] ~= nil and rivals[p].other == q,
	})
end

------------------------------------------------------------------------------------------------
-- invites (both kinds)

local function canInvite(p: Player, q: Player?, kind: string): string
	if not q then
		return "PLAYER NOT FOUND"
	elseif q == p then
		return "YOU CANNOT INVITE YOURSELF"
	end
	local fq = ArenaCombat.ofPlayer(q)
	local fp = ArenaCombat.ofPlayer(p)
	if (fp and (fp.student or fp.pit)) or (fq and (fq.student or fq.pit)) then
		return "NOT NOW"
	end
	local key = p.UserId .. "_" .. q.UserId .. "_" .. kind
	if now() - (lastPair[key] or -1e9) < T.INVITE_COOLDOWN then
		return "WAIT A MOMENT"
	end
	for _, inv in invites do
		if inv.from == p and inv.to == q and inv.kind == kind then
			return "ALREADY INVITED"
		end
	end
	if not rateOk(p) then
		return "TOO MANY INVITES"
	end
	lastPair[key] = now()
	return ""
end

local function send(p: Player, q: Player, kind: string)
	nextId += 1
	local id = tostring(nextId)
	local inv: Invite = { id = id, from = p, to = q, kind = kind, at = now() }
	invites[id] = inv
	local r = ArenaData.get(p)
	ArenaCombat.send(q, "Invite", {
		id = id, kind = kind, from = p.DisplayName, uid = p.UserId,
		level = if r then T.level(r.xp) else 1, t = T.INVITE_TIME,
	})
	toast(p, (if kind == "party" then "PARTY INVITE SENT TO " else "SQUARE UP SENT TO ") .. string.upper(q.DisplayName), "4FE3FF")
	task.delay(T.INVITE_TIME, function()
		if invites[id] == inv then
			invites[id] = nil
			if p.Parent == Players then
				toast(p, string.upper(q.DisplayName) .. " DID NOT ANSWER")
			end
			if q.Parent == Players then
				ArenaCombat.send(q, "InviteGone", { id = id })
			end
		end
	end)
end

function ArenaSocial.invite(p: Player, uid: any)
	local q = playerById(uid)
	local why = canInvite(p, q, "fight")
	if why ~= "" then
		toast(p, why)
		return
	end
	send(p, q :: Player, "fight")
end

------------------------------------------------------------------------------------------------
-- SQUARE UP rivals

local function clearRival(p: Player)
	local r = rivals[p]
	if r then
		rivals[p] = nil
		if rivals[r.other] and rivals[r.other].other == p then
			rivals[r.other] = nil
			if r.other.Parent == Players then
				ArenaCombat.send(r.other, "Rival", { m = false })
			end
		end
		if p.Parent == Players then
			ArenaCombat.send(p, "Rival", { m = false })
		end
	end
end

local function startFight(a: Player, b: Player)
	local fa, fb = ArenaCombat.ofPlayer(a), ArenaCombat.ofPlayer(b)
	if not fa or not fb or fa.state ~= "Ready" or fb.state ~= "Ready" or fa.recording or fb.recording then
		toast(a, "THE FIGHT COULD NOT START")
		toast(b, "THE FIGHT COULD NOT START")
		return
	end
	clearRival(a)
	clearRival(b)
	local untilAt = now() + RIVAL_TIME
	rivals[a] = { other = b, untilAt = untilAt }
	rivals[b] = { other = a, untilAt = untilAt }
	ArenaCombat.setSquared(fa, true)
	ArenaCombat.setSquared(fb, true)
	for _, x in { { a, b, fb }, { b, a, fa } } do
		ArenaCombat.send(x[1] :: Player, "Rival", { m = (x[3] :: Fighter).model, name = (x[2] :: Player).DisplayName })
		ArenaCombat.send(x[1] :: Player, "Toast", { text = "SQUARE UP: " .. string.upper((x[2] :: Player).DisplayName) .. "!", color = "FFC83D", big = true })
	end
end

function ArenaSocial.isRival(a: Fighter, b: Fighter): boolean
	local pa, pb = a.player, b.player
	if not pa or not pb then
		return false
	end
	local r = rivals[pa :: Player]
	return r ~= nil and r.other == pb and r.untilAt > now()
end

-- a KO between the two settles it
function ArenaSocial.onKO(att: Fighter?, vic: Fighter)
	if att and att.player and vic.player and ArenaSocial.isRival(att, vic) then
		local a, v = att.player :: Player, vic.player :: Player
		clearRival(a)
		ArenaCombat.broadcast("Toast", { text = string.upper(a.DisplayName) .. " WON THE SQUARE UP VS " .. string.upper(v.DisplayName), color = "FFC83D" })
	end
end

------------------------------------------------------------------------------------------------
-- PARTY

local function partyState(party: Party?)
	if not party then
		return
	end
	local list = {}
	for _, m in party.members do
		local r = ArenaData.get(m)
		table.insert(list, { uid = m.UserId, name = m.DisplayName, level = if r then T.level(r.xp) else 1, leader = m == party.leader })
	end
	for _, m in party.members do
		ArenaCombat.send(m, "PartyState", { members = list, leader = party.leader.UserId, max = T.PARTY_MAX })
	end
end

local function leaveParty(p: Player, why: string?)
	local party = partyOf[p]
	if not party then
		return
	end
	partyOf[p] = nil
	local i = table.find(party.members, p)
	if i then
		table.remove(party.members, i)
	end
	if p.Parent == Players then
		ArenaCombat.send(p, "PartyState", { members = {}, leader = 0, max = T.PARTY_MAX })
		toast(p, why or "YOU LEFT THE PARTY")
	end
	if #party.members <= 1 then
		-- a party of one is no party
		for _, m in party.members do
			partyOf[m] = nil
			ArenaCombat.send(m, "PartyState", { members = {}, leader = 0, max = T.PARTY_MAX })
			toast(m, "THE PARTY ENDED")
		end
		return
	end
	if party.leader == p then
		party.leader = party.members[1]
		toast(party.leader, "YOU LEAD THE PARTY NOW", "FFC83D")
	end
	for _, m in party.members do
		toast(m, string.upper(p.DisplayName) .. " LEFT THE PARTY")
	end
	partyState(party)
end

function ArenaSocial.partyInvite(p: Player, uid: any)
	local q = playerById(uid)
	local mine = partyOf[p]
	if mine and mine.leader ~= p then
		toast(p, "ONLY THE LEADER CAN INVITE")
		return
	end
	if mine and #mine.members >= T.PARTY_MAX then
		toast(p, "THE PARTY IS FULL (" .. T.PARTY_MAX .. ")")
		return
	end
	if q and partyOf[q] then
		toast(p, "ALREADY IN A PARTY")
		return
	end
	local why = canInvite(p, q, "party")
	if why ~= "" then
		toast(p, why)
		return
	end
	send(p, q :: Player, "party")
end

local function joinParty(from: Player, q: Player)
	if partyOf[q] then
		toast(q, "LEAVE YOUR PARTY FIRST")
		return
	end
	local party = partyOf[from]
	if party and party.leader ~= from then
		toast(q, "THAT INVITE IS OLD")
		return
	end
	if not party then
		party = { leader = from, members = { from } }
		partyOf[from] = party
	end
	local pp = party :: Party
	if #pp.members >= T.PARTY_MAX then
		toast(q, "THE PARTY IS FULL")
		return
	end
	table.insert(pp.members, q)
	partyOf[q] = pp
	for _, m in pp.members do
		toast(m, string.upper(q.DisplayName) .. " JOINED THE PARTY", "4FE3FF")
	end
	partyState(pp)
end

function ArenaSocial.partyKick(p: Player, uid: any)
	local q = playerById(uid)
	local party = partyOf[p]
	if not q or not party or party.leader ~= p or q == p or partyOf[q] ~= party then
		return
	end
	leaveParty(q, "YOU WERE REMOVED FROM THE PARTY")
end

function ArenaSocial.sameParty(a: Player, b: Player): boolean
	local pa = partyOf[a]
	return pa ~= nil and pa == partyOf[b]
end

-- PARTY protection: "" = the hit is allowed
function ArenaSocial.blocks(att: Fighter, vic: Fighter): string
	if T.PARTY_PROTECT and att.player and vic.player and not att.pit and ArenaSocial.sameParty(att.player :: Player, vic.player :: Player) then
		return "PARTY"
	end
	return ""
end

function ArenaSocial.partyOf(p: Player): { Player }?
	local party = partyOf[p]
	return if party then party.members else nil
end

------------------------------------------------------------------------------------------------
-- answers

local function answer(p: Player, word: any, kind: string)
	if type(word) ~= "string" then
		return
	end
	local id, yes = string.match(word, "^(%d+)_([01])$")
	local inv = id and invites[id]
	if not inv or inv.to ~= p or inv.kind ~= kind then
		return
	end
	invites[id :: string] = nil
	local from = inv.from
	if from.Parent ~= Players then
		toast(p, "THEY LEFT")
		return
	end
	if yes ~= "1" then
		toast(from, string.upper(p.DisplayName) .. " DECLINED", "9AA0AA")
		return
	end
	if kind == "fight" then
		startFight(from, p)
	else
		joinParty(from, p)
	end
end

function ArenaSocial.start(extra: { [string]: (Player, any) -> () })
	extra.Who = ArenaSocial.who
	extra.Invite = ArenaSocial.invite
	extra.Answer = function(p, a)
		answer(p, a, "fight")
	end
	extra.Party = ArenaSocial.partyInvite
	extra.PartyAnswer = function(p, a)
		answer(p, a, "party")
	end
	extra.PartyLeave = function(p)
		leaveParty(p, nil)
	end
	extra.PartyKick = ArenaSocial.partyKick
	ArenaCombat.isRival = ArenaSocial.isRival
	Players.PlayerRemoving:Connect(function(p)
		leaveParty(p, nil)
		clearRival(p)
		sent[p] = nil
		for id, inv in invites do
			if inv.from == p or inv.to == p then
				invites[id] = nil
				local other = if inv.from == p then inv.to else inv.from
				if other.Parent == Players and inv.to == other then
					ArenaCombat.send(other, "InviteGone", { id = id })
				end
			end
		end
	end)
	-- rivals time out
	task.spawn(function()
		while true do
			task.wait(5)
			local t = now()
			for p, r in rivals do
				if r.untilAt <= t then
					clearRival(p)
				end
			end
		end
	end)
end

return ArenaSocial
