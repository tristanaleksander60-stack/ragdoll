--!strict
-- Boots RAGDOLL FIGHTS (Config.ARENA; Server/Main calls this instead of the lab game's systems). Owns the one remote
-- of the mode, "Arena" (Net): a client sends only intents, (kind, arg) with kind in ArenaTuning.INTENTS and arg a
-- unit Vector3, a short word or nothing, at most 15 a second (a token bucket per player). Nothing a client sends is
-- ever a hit, a damage, cash or a position.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local T = require(Shared:WaitForChild("Arena"):WaitForChild("ArenaTuning"))

local ArenaWorld = require(script.Parent:WaitForChild("ArenaWorld"))
local ArenaData = require(script.Parent:WaitForChild("ArenaData"))
local ArenaCombat = require(script.Parent:WaitForChild("ArenaCombat"))
local ArenaBots = require(script.Parent:WaitForChild("ArenaBots"))
local ArenaLesson = require(script.Parent:WaitForChild("ArenaLesson"))
local ArenaVisits = require(script.Parent:WaitForChild("ArenaVisits"))
local ArenaMerge = require(script.Parent:WaitForChild("ArenaMerge"))
local ArenaNotify = require(script.Parent:WaitForChild("ArenaNotify"))
local ArenaShop = require(script.Parent:WaitForChild("ArenaShop"))
local ArenaPayback = require(script.Parent:WaitForChild("ArenaPayback"))
local ArenaBoneCam = require(script.Parent:WaitForChild("ArenaBoneCam"))
local ArenaSocial = require(script.Parent:WaitForChild("ArenaSocial"))
local ArenaPit = require(script.Parent:WaitForChild("ArenaPit"))
local ArenaBoard = require(script.Parent:WaitForChild("ArenaBoard"))
local ArenaGoals = require(script.Parent:WaitForChild("ArenaGoals"))
local ArenaRing = require(script.Parent:WaitForChild("ArenaRing"))
local ArenaBackup = require(script.Parent:WaitForChild("ArenaBackup"))

local ArenaMain = {}

local BURST = 20

local buckets: { [Player]: { tokens: number, at: number } } = {}
local function allowed(player: Player): boolean
	local b = buckets[player]
	local t = os.clock()
	if not b then
		b = { tokens = BURST, at = t }
		buckets[player] = b
	end
	b.tokens = math.min(BURST, b.tokens + (t - b.at) * T.INTENT_RATE)
	b.at = t
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

local function cleanArg(x: unknown): any
	if typeof(x) == "Vector3" then
		local v = x :: Vector3
		if v == v and v.Magnitude > 0.5 and v.Magnitude < 1.5 then
			return v.Unit
		end
		return nil
	elseif type(x) == "string" then
		if #x > 0 and #x <= 32 and not string.find(x, "[^%w_]") then
			return x
		end
		return nil
	elseif type(x) == "boolean" then
		return x
	end
	return nil
end

-- Hooks are chained here, so the lesson, the bots, PAYBACK and BONE CAM all hear every hit.
local function wire()
	ArenaCombat.filter = ArenaLesson.filter
	ArenaCombat.onSquared = ArenaLesson.onSquared
	ArenaCombat.onLanded = function(att, vic, move, blocked, parried)
		(att :: any).lastLandedAt = os.clock() -- (BONE CAM waits a few seconds after a hit you landed)
		-- (2 Dec, owner) a rookie is protected only until their first hit lands on a real player
		if att.player and vic.player and att.rookieUntil > 0 then
			att.rookieUntil = 1e-3 -- (ArenaCombat's tick ends it and refreshes the tag)
			att.player:SetAttribute("RookieEnd", 0)
		end
		ArenaBots.onLanded(att, vic)
		ArenaLesson.onLanded(att, vic, move, blocked, parried)
		ArenaBoneCam.onLanded(att, vic, move, blocked, parried)
	end
	ArenaCombat.onAvoided = function(att, vic, move, how)
		ArenaLesson.onAvoided(att, vic, move, how)
		ArenaBoneCam.onAvoided(att, vic, move, how)
	end
	ArenaCombat.onFinish = function(att, vic)
		ArenaLesson.onFinish(att, vic)
		ArenaPayback.onFinish(att, vic)
		ArenaBoneCam.onFinish(att, vic)
	end
	ArenaCombat.onKO = function(att, vic, move)
		if vic.pit then
			ArenaPit.onKO(att, vic) -- (a ranked KO: no PAYBACK, no BONE CAM, no street rivalry)
			return
		end
		ArenaPayback.onKO(att, vic, move)
		ArenaBoneCam.onKO(att, vic, move)
		ArenaSocial.onKO(att, vic)
		ArenaGoals.onKnockedOut(vic) -- (3 Dec: the first loss of a visit offers the STARTER PACK)
		ArenaRing.onKO(att, vic) -- (3 Dec: THE BOXING RING ends at its first KO)
	end
	ArenaPayback.onClaim = function(pos)
		ArenaBoneCam.event(pos, "payback")
	end
	ArenaCombat.beforeRespawn = ArenaPayback.beforeRespawn
	ArenaCombat.onWall = ArenaBoneCam.onWall
	-- who may hit whom, beyond the combat's own rules: BONE CAM immunity, THE PIT, PARTY friends
	ArenaCombat.extraBlock = function(att, vic)
		local why = ArenaBoneCam.blocks(att, vic)
		if why == "" then
			why = ArenaPit.blocks(att, vic)
		end
		if why == "" then
			why = ArenaSocial.blocks(att, vic)
		end
		if why == "" then
			why = ArenaRing.blocks(att, vic)
		end
		return why
	end
	ArenaCombat.onAttack = ArenaBots.onAttack
	ArenaCombat.onPvp = ArenaBots.dropPvp
	ArenaCombat.placeSpawn = ArenaLesson.placeSpawn
end

ArenaMain.extra = {} :: { [string]: (Player, any) -> () } -- shop, daily, codes (blocks 5-6) add their intents here

function ArenaMain.start()
	workspace:SetAttribute("RagdollFights", true)
	local remote = Net.event(Net.Names.Arena)
	ArenaCombat.send = function(player: Player, kind: string, arg: any)
		if player.Parent == Players then
			remote:FireClient(player, kind, arg)
		end
	end
	-- (3 Dec, LAG-FREE AT 20) the fight's own effects go to the players near them and to the two in it (T.NET_RANGE)
	local NEAR = { Swing = true, Windup = true, Dodge = true, Hit = true, Pop = true, Wall = true, Stomp = true, Stirring = true, GetUp = true, Perfect = true, Slam = true, Finish = true, Floored = true }
	local function spot(v: any): Vector3?
		if typeof(v) == "Vector3" then
			return v
		end
		if typeof(v) == "Instance" and v:IsA("Model") then
			local r = v:FindFirstChild("HumanoidRootPart")
			if r and r:IsA("BasePart") then
				return r.Position
			end
		end
		return nil
	end
	ArenaCombat.broadcast = function(kind: string, arg: any)
		local range = (T :: any).NET_RANGE
		local at = if range and NEAR[kind] and type(arg) == "table" then (spot(arg.p) or spot(arg.v) or spot(arg.a)) else nil
		if not at then
			remote:FireAllClients(kind, arg)
			return
		end
		for _, p in Players:GetPlayers() do
			local c = p.Character
			local r = c and c:FindFirstChild("HumanoidRootPart")
			if not r or not r:IsA("BasePart") or c == arg.a or c == arg.v or (r.Position - at).Magnitude <= range then
				remote:FireClient(p, kind, arg)
			end
		end
	end
	local points = ArenaWorld.build()
	wire()
	ArenaData.changed = nil
	ArenaData.start()
	ArenaCombat.start(points)
	ArenaLesson.start(points)
	task.spawn(ArenaBots.start, points)
	ArenaShop.start(ArenaMain.extra)
	ArenaPayback.start()
	ArenaBoneCam.start(ArenaMain.extra)
	ArenaSocial.start(ArenaMain.extra)
	ArenaPit.start(ArenaMain.extra, points.center + Vector3.new(0, 0, 900))
	ArenaBoard.start()
	ArenaGoals.claimLogin = ArenaShop.login
	ArenaGoals.start()
	-- (3 Dec) THE BOXING RING in the crossing south-west of the plaza
	ArenaCombat.koMult = ArenaRing.koMult
	ArenaRing.start()
	ArenaBackup.start() -- (2 Dec) GET BACKUP: the invite card after the first respawn, cash per friend who joins
	ArenaMain.extra.Board = function(p)
		ArenaBoard.send(p)
	end
	ArenaMain.extra.Mash = function(p)
		ArenaCombat.mash(p)
	end
	-- chained hooks set by the modules above: a new body goes back into its Pit match; a new season's reward
	local shopSpawn = ArenaCombat.onSpawn
	ArenaCombat.onSpawn = function(player, character)
		if shopSpawn then
			shopSpawn(player, character)
		end
		ArenaPit.onSpawn(player, character)
	end
	local ready = ArenaData.ready
	ArenaData.ready = function(player)
		if ready then
			ready(player)
		end
		ArenaPit.onReady(player)
		-- (7 Dec, owner: "make OUT COLD work") its id was never set, so nobody got it: anyone with a KO gets it on joining
		local r = ArenaData.get(player)
		if r and (r.kos or 0) > 0 then
			ArenaCombat.badge(player, "OUT_COLD")
		end
	end
	-- (3 Dec) one row per visit (ArenaVisits_v1): Session_v1 was never written in Arena mode
	ArenaVisits.start()
	if (T :: any).VISIT_CASH then
		ArenaCombat.onCash = ArenaVisits.cash -- (7 Dec, economy #5) cash earned / spent per visit row
	end
	-- (3 Dec) small servers send their free players to the fullest server of the same build (ArenaMerge)
	ArenaMerge.start()
	-- (3 Dec) COME BACK TOMORROW: one experience notification when tomorrow's login reward opens (ArenaNotify)
	ArenaNotify.start()

	remote.OnServerEvent:Connect(function(player: Player, kind: unknown, arg: unknown)
		if type(kind) ~= "string" or not T.INTENTS[kind] or not allowed(player) then
			return
		end
		local a = cleanArg(arg)
		if kind == "Perf" then
			ArenaVisits.perf(player, a)
			return
		elseif kind == "Hello" then
			ArenaVisits.device(player, a)
			ArenaCombat.profile(player)
			return
		elseif kind == "Skip" then
			ArenaLesson.skip(player)
			return
		elseif kind == "Intro" then
			-- (7 Dec, T.INTRO_SHIELD) nobody can hit you while the GTA intro flies down to your body: i-frames from
			-- the start (true) to the end (false), at most INTRO_SHIELD_MAX s and once per body, never in the lesson
			local f = ArenaCombat.ofPlayer(player)
			if (T :: any).INTRO_SHIELD and f and f.model == player.Character and player:GetAttribute("InLesson") ~= true then
				local fa = f :: any
				local t = os.clock()
				if a == true and fa.introBody ~= f.model then
					fa.introBody = f.model
					fa.introUntil = t + ((T :: any).INTRO_SHIELD_MAX or 10)
					f.iframesUntil = math.max(f.iframesUntil, fa.introUntil)
				elseif a == false and fa.introUntil and fa.introUntil > t then
					if f.iframesUntil <= fa.introUntil then
						f.iframesUntil = t + 0.5 -- (a breath after landing)
					end
					fa.introUntil = nil
				end
			end
			return
		end
		-- (7 Dec, T.INTRO_LOCK) while the intro flies down to the body, nothing you send is used
		if (T :: any).INTRO_LOCK then
			local f = ArenaCombat.ofPlayer(player)
			local until_ = f and (f :: any).introUntil
			if until_ and until_ > os.clock() then
				return
			end
		end
		-- the lesson's strict gate: only the step's own action (no menus, no other moves)
		if not ArenaLesson.allows(player, kind) then
			return
		end
		local handler = ArenaMain.extra[kind]
		if handler then
			handler(player, a)
			return
		end
		ArenaCombat.intent(player, kind, a)
	end)
	Players.PlayerRemoving:Connect(function(p)
		buckets[p] = nil
	end)
end

return ArenaMain
