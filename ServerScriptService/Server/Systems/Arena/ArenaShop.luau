--!strict
-- RAGDOLL FIGHTS' shop, bag and daily (ARENA_SPEC 5.6, 11-13). Cash only buys looks; Robux only the VIP pass.
--   SHOP/BAG: GLOVES (the hands' colour and material) and KO FX (played at the victim on your KOs). Buy = the server
--   checks the price and the cash, then owns and equips it. Equip = only what you own.
--   VIP (the existing VIP pass): x1.5 cash on everything earned.
--   DAILY: playtime gifts at 2, 5, 10, 15, 25 min of this visit (cash, then a glove, then a KO FX), claimed by a tap;
--   the group card (hidden while ArenaTuning.GROUP_ID is 0: JOIN THE GROUP, FREE CANDY GLOVES + $500, once);
--   CODES: RAGDOLLFIGHTS $500, BONES $250, GROUPFIGHT $1,000 for group members (each once per account).
-- Likes and favourites are never rewarded.

local MarketplaceService = game:GetService("MarketplaceService")
local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local GloveBuilder = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("GloveBuilder"))
local ArenaData = require(script.Parent:WaitForChild("ArenaData"))
local ArenaCombat = require(script.Parent:WaitForChild("ArenaCombat"))

local ArenaShop = {}

local vip: { [Player]: boolean } = {}
local joinedAt: { [Player]: number } = {}
local claimed: { [Player]: number } = {}
local inGroup: { [Player]: boolean } = {}

local function owned(r: any, kind: string): { [string]: boolean }
	return if kind == "glove" then r.gloves elseif kind == "style" then r.styles elseif kind == "perk" then r.perks else r.kofx
end

local function perkCount(rec: any): number
	local n = 0
	for _ in rec.perkOn do
		n += 1
	end
	return n
end

-- The fighting style and the perks switched on, as the fighter's mods (ArenaCombat reads them); the style also
-- goes on the body as the "Style" attribute (every screen poses the stance from it).
function ArenaShop.applyMods(player: Player)
	local r = ArenaData.get(player)
	local f = ArenaCombat.ofPlayer(player)
	if not r or not f then
		return
	end
	local style = T.SHOP_BY_ID[r.style]
	local mods: { [string]: any } = {}
	for k, v in (if style then style.mods else {}) do
		mods[k] = v
	end
	mods.special = if style then style.special else "HAYMAKER"
	for id in r.perkOn do
		local item = T.SHOP_BY_ID[id]
		if item and item.perk then
			for k, v in item.perk do
				if type(v) == "number" and (k == "punch" or k == "kick" or k == "heavy" or k == "guard" or k == "stam") then
					mods[k] = (mods[k] or 1) * v
				else
					mods[k] = v
				end
			end
		end
	end
	f.mods = mods
	f.model:SetAttribute("Style", r.style)
end

-- The hands in the equipped gloves' look (server-side, so every screen sees them).
function ArenaShop.dress(player: Player, character: Model?)
	local c = character or player.Character
	local r = ArenaData.get(player)
	if not c or not r then
		return
	end
	ArenaShop.applyMods(player)
	local g = T.GLOVE_BY_ID[r.glove] or T.GLOVE_BY_ID.Tape
	-- (owner 2 Dec night) a real 3D boxing glove (or hand tape) on both hands, with its aura and light: one shared
	-- builder, so the server's gloves, your first-person view and the shop previews are the same model
	GloveBuilder.dress(c, g, true)
end

local function push(player: Player)
	ArenaCombat.profile(player)
end

function ArenaShop.buy(player: Player, id: any)
	if type(id) ~= "string" then
		return
	end
	local item = T.SHOP_BY_ID[id]
	local r = ArenaData.get(player)
	if not item or not r or item.price < 0 then
		return
	end
	local mine = owned(r, item.kind)
	if mine[item.id] then
		ArenaShop.equip(player, id)
		return
	end
	if r.cash < item.price then
		ArenaCombat.send(player, "Toast", { text = "NOT ENOUGH CASH ($" .. item.price .. ")", color = "FF3B3B" })
		return
	end
	ArenaData.edit(player, function(rec)
		rec.cash -= item.price
		owned(rec, item.kind)[item.id] = true
		if item.kind == "glove" then
			rec.glove = item.id
		elseif item.kind == "style" then
			rec.style = item.id
		elseif item.kind == "perk" then
			if perkCount(rec) < T.PERK_SLOTS then
				rec.perkOn[item.id] = true
			end
		else
			rec.fx = item.id
		end
	end)
	ArenaCombat.send(player, "Cash", { n = -item.price, why = item.name })
	ArenaCombat.send(player, "Toast", { text = "YOU GOT " .. string.upper(item.name), color = "FFC83D" })
	ArenaCombat.event(player, "ArenaBuy", item.price, item.id)
	ArenaShop.dress(player)
	push(player)
end

function ArenaShop.equip(player: Player, id: any)
	if type(id) ~= "string" then
		return
	end
	local item = T.SHOP_BY_ID[id]
	local r = ArenaData.get(player)
	if not item or not r or not owned(r, item.kind)[item.id] then
		return
	end
	ArenaData.edit(player, function(rec)
		if item.kind == "glove" then
			rec.glove = item.id
		elseif item.kind == "style" then
			rec.style = item.id
		elseif item.kind == "perk" then
			-- a perk toggles (at most PERK_SLOTS on)
			if rec.perkOn[item.id] then
				rec.perkOn[item.id] = nil
			elseif perkCount(rec) < T.PERK_SLOTS then
				rec.perkOn[item.id] = true
			else
				ArenaCombat.send(player, "Toast", { text = "ONLY " .. T.PERK_SLOTS .. " PERKS AT ONCE", color = "9AA0AA" })
			end
		else
			rec.fx = item.id
		end
	end)
	ArenaShop.dress(player)
	push(player)
end

------------------------------------------------------------------------------------------------
-- daily

local function today(): number
	return math.floor(os.time() / 86400)
end

-- The advent door open today (December 1-25, UTC), or 0.
local function adventDay(): number
	local d = os.date("!*t")
	return if d.month == T.ADVENT_MONTH and d.day <= T.ADVENT_LAST then d.day else 0
end

local function giftState(player: Player): { [string]: any }
	local played = os.clock() - (joinedAt[player] or os.clock())
	local i = (claimed[player] or 0) + 1
	local gift = T.GIFTS[i]
	local rec = ArenaData.get(player)
	local login = if rec then rec.login else { day = 0, streak = 0 }
	local ready = login.day ~= today()
	local nextStreak = if login.day == today() - 1 then (login.streak % #T.LOGIN_REWARDS) + 1 elseif ready then 1 else login.streak
	local door = adventDay()
	return {
		index = i,
		total = #T.GIFTS,
		left = if gift then math.max(0, gift.at * 60 - played) else -1,
		label = if gift then gift.label else "",
		group = T.GROUP_ID ~= 0,
		groupDone = (ArenaData.get(player) or {} :: any).group == true,
		vip = vip[player] == true,
		loginReady = ready, loginStreak = if ready then nextStreak else login.streak, loginRewards = T.LOGIN_REWARDS,
		adventDay = door, adventDone = door > 0 and rec ~= nil and rec.advent[tostring(door)] == true,
		adventCash = if door == T.ADVENT_LAST then T.ADVENT_BIG else T.ADVENT_CASH + 20 * door,
	}
end

local function sendDaily(player: Player)
	ArenaCombat.send(player, "Daily", giftState(player))
end

function ArenaShop.claim(player: Player)
	local s = giftState(player)
	local gift = T.GIFTS[s.index]
	if not gift or s.left > 0 then
		return
	end
	claimed[player] = s.index
	local r = ArenaData.get(player)
	if gift.item and r then
		local item = T.SHOP_BY_ID[gift.item]
		if item and not owned(r, item.kind)[item.id] then
			ArenaData.edit(player, function(rec)
				owned(rec, item.kind)[item.id] = true
			end)
			ArenaCombat.send(player, "Toast", { text = "GIFT: " .. string.upper(item.name), color = "FFC83D" })
		else
			ArenaCombat.reward(player, gift.cash, 0, "GIFT")
		end
	else
		ArenaCombat.reward(player, gift.cash, 0, "GIFT")
	end
	push(player)
	sendDaily(player)
end

local function checkGroup(player: Player): boolean
	if T.GROUP_ID == 0 then
		return false
	end
	local ok, yes = pcall(function()
		return player:IsInGroupAsync(T.GROUP_ID)
	end)
	local member = ok and yes == true
	if not member then
		-- (2 Dec: the membership check can be cached from the join, so a player who joins the community mid-visit
		-- would still read "no"; the group list is asked fresh)
		pcall(function()
			for _, g in GroupService:GetGroupsAsync(player.UserId) do
				if g.Id == T.GROUP_ID then
					member = true
				end
			end
		end)
	end
	inGroup[player] = member
	return member
end

-- The daily login streak (phase 9): one claim per UTC day; a missed day starts again at day 1; day 7 is the
-- milestone (LOGIN_MILESTONE_ITEM, or cash if owned) and the streak wraps.
function ArenaShop.login(player: Player)
	local r = ArenaData.get(player)
	if not r or r.login.day == today() then
		return
	end
	local streak = if r.login.day == today() - 1 then (r.login.streak % #T.LOGIN_REWARDS) + 1 else 1
	ArenaData.edit(player, function(rec)
		rec.login = { day = today(), streak = streak }
	end)
	ArenaCombat.reward(player, T.LOGIN_REWARDS[streak], 0, "DAY " .. streak)
	if streak == #T.LOGIN_REWARDS then
		local item = T.SHOP_BY_ID[T.LOGIN_MILESTONE_ITEM]
		if item and not owned(r, item.kind)[item.id] then
			ArenaData.edit(player, function(rec)
				owned(rec, item.kind)[item.id] = true
			end)
			ArenaCombat.send(player, "Toast", { text = "7-DAY STREAK: " .. string.upper(item.name), color = "FFC83D", big = true })
		else
			ArenaCombat.reward(player, 1000, 0, "7-DAY STREAK")
		end
	end
	push(player)
	sendDaily(player)
end

-- The advent calendar (phase 9): today's door, once.
function ArenaShop.advent(player: Player)
	local r = ArenaData.get(player)
	local door = adventDay()
	if not r or door == 0 or r.advent[tostring(door)] then
		sendDaily(player)
		return
	end
	ArenaData.edit(player, function(rec)
		rec.advent[tostring(door)] = true
	end)
	ArenaCombat.reward(player, if door == T.ADVENT_LAST then T.ADVENT_BIG else T.ADVENT_CASH + 20 * door, 0, "DOOR " .. door)
	push(player)
	sendDaily(player)
end

-- A saved setting: "shake_50" sets settings.shake = 50 (only the keys in ArenaTuning.SETTINGS, clamped).
function ArenaShop.setting(player: Player, word: any)
	if type(word) ~= "string" then
		return
	end
	local key, value = string.match(word, "^(%a+)_(%d+)$")
	local s = key and (T.SETTINGS :: any)[key]
	if not s then
		return
	end
	ArenaData.edit(player, function(rec)
		rec.settings[key :: string] = math.clamp(tonumber(value) or s.default, s.min, s.max)
	end)
end

local groupAskedAt: { [Player]: number } = {}
function ArenaShop.group(player: Player, asked: boolean?)
	local r = ArenaData.get(player)
	if T.GROUP_ID == 0 or not r or r.group then
		return
	end
	-- (one web check per player per 3 s at most: the JOIN button may be tapped again and again)
	local t = os.clock()
	if t - (groupAskedAt[player] or -math.huge) < 3 then
		return
	end
	groupAskedAt[player] = t
	if not checkGroup(player) then
		if asked then
			ArenaCombat.send(player, "Toast", { text = "JOIN THE COMMUNITY, THEN TAP JOIN AGAIN", color = "9AA0AA" })
		end
		return
	end
	do
		ArenaData.edit(player, function(rec)
			rec.group = true
			rec.gloves.Candy = true
			rec.glove = "Candy"
		end)
		ArenaCombat.reward(player, 500, 0, "GROUP")
		ArenaCombat.send(player, "Toast", { text = "THANKS FOR JOINING! CANDY GLOVES \u{1F36C}", color = "FFC83D" })
		ArenaShop.dress(player)
		push(player)
		sendDaily(player)
	end
end

function ArenaShop.code(player: Player, code: any)
	if type(code) ~= "string" then
		return
	end
	local key = string.upper(code)
	local c = T.CODES[key]
	local r = ArenaData.get(player)
	if not c or not r then
		ArenaCombat.send(player, "Toast", { text = "THAT CODE DOES NOT WORK", color = "FF3B3B" })
		return
	end
	if r.codes[key] then
		ArenaCombat.send(player, "Toast", { text = "CODE ALREADY USED", color = "9AA0AA" })
		return
	end
	if c.group and not (T.GROUP_ID ~= 0 and (inGroup[player] or checkGroup(player))) then
		ArenaCombat.send(player, "Toast", { text = "JOIN THE GROUP FOR THIS CODE", color = "9AA0AA" })
		return
	end
	ArenaData.edit(player, function(rec)
		rec.codes[key] = true
	end)
	ArenaCombat.reward(player, c.cash, 0, key)
end

------------------------------------------------------------------------------------------------

function ArenaShop.start(extra: { [string]: (Player, any) -> () })
	extra.Buy = ArenaShop.buy
	extra.Equip = ArenaShop.equip
	extra.Claim = function(p)
		ArenaShop.claim(p)
	end
	extra.Group = function(p)
		ArenaShop.group(p, true)
	end
	-- (2 Dec) a player already in the community (joined on the website) gets the reward on joining the game too
	local function groupOnJoin(p: Player)
		local t0 = os.clock()
		while p.Parent == Players and not ArenaData.get(p) and os.clock() - t0 < 30 do
			task.wait(1)
		end
		if p.Parent == Players then
			ArenaShop.group(p)
		end
	end
	Players.PlayerAdded:Connect(function(p)
		task.spawn(groupOnJoin, p)
	end)
	for _, p in Players:GetPlayers() do
		task.spawn(groupOnJoin, p)
	end
	extra.Code = ArenaShop.code
	extra.Advent = function(p)
		ArenaShop.advent(p)
	end
	extra.Login = function(p)
		ArenaShop.login(p)
	end
	extra.Setting = ArenaShop.setting
	ArenaCombat.cashMult = function(player: Player): number
		return if vip[player] then T.VIP_CASH else 1
	end
	ArenaCombat.fxOf = function(player: Player): string?
		local r = ArenaData.get(player)
		return r and r.fx or nil
	end
	ArenaCombat.onSpawn = function(player: Player, character: Model)
		ArenaShop.dress(player, character)
	end
	local function joined(player: Player)
		joinedAt[player] = os.clock()
		task.spawn(function()
			local ok, has = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, T.VIP_PASS)
			end)
			vip[player] = ok and has == true
			checkGroup(player)
			sendDaily(player)
		end)
	end
	Players.PlayerAdded:Connect(joined)
	for _, p in Players:GetPlayers() do
		joined(p)
	end
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, bought: boolean)
		if bought and passId == T.VIP_PASS then
			vip[player] = true
			ArenaCombat.send(player, "Toast", { text = "VIP: x1.5 CASH \u{2B50}", color = "FFC83D" })
			sendDaily(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		vip[p] = nil
		joinedAt[p] = nil
		claimed[p] = nil
		inGroup[p] = nil
		groupAskedAt[p] = nil
	end)
	-- the gift timer: a nudge when the next gift is ready
	task.spawn(function()
		while true do
			task.wait(5)
			for _, p in Players:GetPlayers() do
				local s = giftState(p)
				if s.left == 0 and s.index <= s.total then
					sendDaily(p)
				end
			end
		end
	end)
end

return ArenaShop
