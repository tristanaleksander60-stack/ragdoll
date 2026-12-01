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
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaData = require(script.Parent:WaitForChild("ArenaData"))
local ArenaCombat = require(script.Parent:WaitForChild("ArenaCombat"))

local ArenaShop = {}

local vip: { [Player]: boolean } = {}
local joinedAt: { [Player]: number } = {}
local claimed: { [Player]: number } = {}
local inGroup: { [Player]: boolean } = {}

local function owned(r: any, kind: string): { [string]: boolean }
	return if kind == "glove" then r.gloves else r.kofx
end

-- The hands in the equipped gloves' look (server-side, so every screen sees them).
function ArenaShop.dress(player: Player, character: Model?)
	local c = character or player.Character
	local r = ArenaData.get(player)
	if not c or not r then
		return
	end
	local g = T.GLOVE_BY_ID[r.glove] or T.GLOVE_BY_ID.Tape
	for _, name in { "LeftHand", "RightHand" } do
		local hand = c:FindFirstChild(name)
		if hand and hand:IsA("BasePart") then
			hand.Color = g.color
			hand.Material = g.material
			local old = hand:FindFirstChild("GloveGlow")
			if old then
				old:Destroy()
			end
			if g.glow then
				local light = Instance.new("PointLight")
				light.Name = "GloveGlow"
				light.Color = g.color
				light.Range = 4
				light.Brightness = 1.5
				light.Parent = hand
			end
		end
	end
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
		else
			rec.fx = item.id
		end
	end)
	ArenaShop.dress(player)
	push(player)
end

------------------------------------------------------------------------------------------------
-- daily

local function giftState(player: Player): { [string]: any }
	local played = os.clock() - (joinedAt[player] or os.clock())
	local i = (claimed[player] or 0) + 1
	local gift = T.GIFTS[i]
	return {
		index = i,
		total = #T.GIFTS,
		left = if gift then math.max(0, gift.at * 60 - played) else -1,
		label = if gift then gift.label else "",
		group = T.GROUP_ID ~= 0,
		groupDone = (ArenaData.get(player) or {} :: any).group == true,
		vip = vip[player] == true,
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
	inGroup[player] = ok and yes == true
	return inGroup[player] == true
end

function ArenaShop.group(player: Player)
	local r = ArenaData.get(player)
	if T.GROUP_ID == 0 or not r or r.group then
		return
	end
	if checkGroup(player) then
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
		ArenaShop.group(p)
	end
	extra.Code = ArenaShop.code
	extra.Advent = function(p)
		sendDaily(p)
	end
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
