--!strict
-- Ragdoll Sled Crash's shop (owner spec 4 and 6): sled tiers for coins, cosmetic passes (Gold, Crystal, Christmas: a
-- sled look + a skeleton skin each) and two products (Hospital: instantly back on a sled; Replay FX x10). Products go
-- through Purchases (the game's one ProcessReceipt): an order is delivered once, its purchase id kept in the rider's
-- record (paid), then completed. Ids 0 (not created yet): Studio grants on the button as a test, live servers refuse.
-- Also the advent calendar's doors (Christmas layer).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sled = Shared:WaitForChild("Sled")
local SledConfig = require(Sled:WaitForChild("SledConfig"))
local SledItems = require(Sled:WaitForChild("SledItems"))
local Advent = require(Shared:WaitForChild("Advent"))

local Systems = script.Parent.Parent
local Purchases = require(Systems:WaitForChild("Purchases")) :: any
local SledData = require(script.Parent:WaitForChild("SledData"))
local SledAnalytics = require(script.Parent:WaitForChild("SledAnalytics"))

local SledStore = {}

local passesOwned: { [Player]: { [string]: boolean } } = {}
local studio = RunService:IsStudio()

SledStore.send = nil :: ((Player, string, any) -> ())?
SledStore.hospital = nil :: ((Player) -> boolean)? -- set by SledRounds: true when it put the rider back on a sled

local function tell(player: Player, kind: string, arg: any)
	local s = SledStore.send
	if s then
		s(player, kind, arg)
	end
end

local passByKey: { [string]: SledItems.Pass } = {}
for _, p in SledItems.PASSES do
	passByKey[p.key] = p
end
local productByKey: { [string]: SledItems.Product } = {}
for _, p in SledItems.PRODUCTS do
	productByKey[p.key] = p
end

function SledStore.ownsPass(player: Player, key: string): boolean
	local owned = passesOwned[player]
	return owned ~= nil and owned[key] == true
end

-- What a rider may use: from the record (advent gifts, coins) or a pass.
local function hasLook(player: Player, r: SledData.Record, id: string): boolean
	local look = SledItems.lookById[id]
	return look ~= nil and (r.looks[id] == true or (look.pass ~= nil and SledStore.ownsPass(player, look.pass)) or id == "Plain")
end
local function hasSkin(player: Player, r: SledData.Record, id: string): boolean
	local skin = SledItems.skinById[id]
	return skin ~= nil and (r.skins[id] == true or (skin.pass ~= nil and SledStore.ownsPass(player, skin.pass)) or id == "Classic")
end

-- The rider's profile as the client sees it.
function SledStore.view(player: Player): { [string]: any }?
	local r = SledData.get(player)
	if not r then
		return nil
	end
	local looks, skins = {}, {}
	for _, l in SledItems.LOOKS do
		if hasLook(player, r, l.id) then
			looks[l.id] = true
		end
	end
	for _, s in SledItems.SKINS do
		if hasSkin(player, r, s.id) then
			skins[s.id] = true
		end
	end
	local album = {}
	for id in r.album do
		table.insert(album, id)
	end
	local doorsOpen = 0
	for _ in r.advent do
		doorsOpen += 1
	end
	local today = Advent.dayOf(os.time())
	return {
		coins = r.coins,
		tiers = r.tiers,
		tier = r.tier,
		looks = looks,
		look = if hasLook(player, r, r.look) then r.look else "Plain",
		skins = skins,
		skin = if hasSkin(player, r, r.skin) then r.skin else "Classic",
		album = album,
		fx = r.fx,
		passes = passesOwned[player] or {},
		stats = r.stats,
		advent = { open = doorsOpen, today = today, canOpen = SledConfig.XMAS and today ~= nil and doorsOpen < 24 and not r.adventDay[tostring(today)] },
		shopLive = { passes = SledItems.PASSES[1].id ~= 0 or studio, products = SledItems.PRODUCTS[1].id ~= 0 or studio },
	}
end

function SledStore.push(player: Player)
	local v = SledStore.view(player)
	if v then
		tell(player, "Profile", v)
	end
end

-- The sled a rider gets: tier numbers plus look and skin.
function SledStore.ride(player: Player): (SledItems.Tier, SledItems.Look, SledItems.Skin)
	local r = SledData.get(player)
	local tier = SledItems.tierById[if r then r.tier else "Wood"] or SledItems.TIERS[1]
	local look = SledItems.LOOKS[1]
	local skin = SledItems.SKINS[1]
	if r then
		if hasLook(player, r, r.look) then
			look = SledItems.lookById[r.look]
		end
		if hasSkin(player, r, r.skin) then
			skin = SledItems.skinById[r.skin]
		end
	end
	return tier, look, skin
end

local function deliverProduct(player: Player, key: string)
	if key == "SledHospital" then
		local h = SledStore.hospital
		if not (h and h(player)) then
			-- (the button only shows on the autopsy card; bought while riding, it heals at once after the next crash)
			tell(player, "Toast", "Hospital: you are already on a sled. Saved for your next crash!")
			player:SetAttribute("SledHospitalSaved", true)
		else
			tell(player, "Toast", "HOSPITAL: all patched up!")
		end
	elseif key == "SledReplayFx" then
		SledData.edit(player, function(r)
			r.fx = math.min(r.fx + 10, 9999)
		end)
		tell(player, "Toast", "+10 Replay FX")
	end
	SledAnalytics.step(player, "Purchase")
	SledAnalytics.event(player, "SledPurchase", 1, key)
	SledStore.push(player)
end

local function registerProducts()
	for _, p in SledItems.PRODUCTS do
		Purchases.register(p.key, p.id, function(player: Player, order: any)
			local r = SledData.get(player)
			if not r then
				error("record not loaded yet") -- released: delivered when the record is there (Purchases retries)
			end
			if not r.paid[order.p] then
				local n = 0
				for _ in r.paid do
					n += 1
				end
				if n >= 60 then
					r.paid = {} -- (Purchases keeps its own seen list; this only guards a re-delivery after a crash)
				end
				r.paid[order.p] = true
				deliverProduct(player, p.key)
			end
			task.spawn(Purchases.complete, player.UserId, order.p)
		end)
	end
end

local function checkPasses(player: Player)
	local owned = passesOwned[player] or {}
	passesOwned[player] = owned
	for _, p in SledItems.PASSES do
		if p.id ~= 0 then
			local ok, has = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, p.id)
			end)
			if ok and has then
				owned[p.key] = true
			end
		end
	end
	SledStore.push(player)
end

function SledStore.buy(player: Player, key: string)
	local pass = passByKey[key]
	if pass then
		if SledStore.ownsPass(player, key) then
			return
		end
		if pass.id ~= 0 then
			MarketplaceService:PromptGamePassPurchase(player, pass.id)
		elseif studio then
			local owned = passesOwned[player] or {}
			passesOwned[player] = owned
			owned[key] = true -- Studio test: the pass is not created yet
			tell(player, "Toast", "(Studio) " .. pass.name .. " granted for this test")
			SledStore.push(player)
		else
			tell(player, "Toast", "Coming soon!")
		end
		return
	end
	local product = productByKey[key]
	if product then
		if product.id ~= 0 then
			MarketplaceService:PromptProductPurchase(player, product.id)
		elseif studio then
			tell(player, "Toast", "(Studio) " .. product.name .. " delivered as a test")
			deliverProduct(player, key)
		else
			tell(player, "Toast", "Coming soon!")
		end
	end
end

function SledStore.buyTier(player: Player, id: string)
	local tier = SledItems.tierById[id]
	if not tier then
		return
	end
	local ok = false
	SledData.edit(player, function(r)
		if r.tiers[id] then
			r.tier = id
			ok = true
		elseif r.coins >= tier.price then
			r.coins -= tier.price
			r.tiers[id] = true
			r.tier = id
			ok = true
		end
	end)
	tell(player, "Toast", if ok then tier.name .. " is yours. Next ride!" else "Not enough coins: break more bones!")
	SledStore.push(player)
end

function SledStore.equip(player: Player, kind: string, id: string)
	SledData.edit(player, function(r)
		if kind == "tier" and r.tiers[id] then
			r.tier = id
		elseif kind == "look" and hasLook(player, r, id) then
			r.look = id
		elseif kind == "skin" and hasSkin(player, r, id) then
			r.skin = id
		end
	end)
	SledStore.push(player)
end

-- Christmas layer: today's door (one door per December day 1-24; a missed day can be caught up one a day).
function SledStore.openAdvent(player: Player)
	if not SledConfig.XMAS then
		return
	end
	local today = Advent.dayOf(os.time())
	if not today then
		tell(player, "Toast", "The calendar opens on 1 December")
		return
	end
	local text: string? = nil
	SledData.edit(player, function(r)
		if r.adventDay[tostring(today)] then
			return
		end
		local door: number? = nil
		for d = 1, math.min(today, 24) do
			if not r.advent[tostring(d)] then
				door = d
				break
			end
		end
		if not door then
			return
		end
		local gift = SledItems.ADVENT[door]
		r.advent[tostring(door)] = true
		r.adventDay[tostring(today)] = true
		if gift.coins then
			r.coins += gift.coins
		end
		if gift.fx then
			r.fx += gift.fx
		end
		if gift.look then
			r.looks[gift.look] = true
		end
		if gift.skin then
			r.skins[gift.skin] = true
		end
		text = string.format("Door %d: %s", door, gift.text)
	end)
	if text then
		tell(player, "Advent", text)
	else
		tell(player, "Toast", "Come back tomorrow for the next door!")
	end
	SledStore.push(player)
end

function SledStore.start()
	if not SledConfig.SHOP then
		return
	end
	registerProducts()
	Players.PlayerAdded:Connect(function(p)
		task.spawn(checkPasses, p)
	end)
	for _, p in Players:GetPlayers() do
		task.spawn(checkPasses, p)
	end
	Players.PlayerRemoving:Connect(function(p)
		passesOwned[p] = nil
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, bought: boolean)
		if not bought then
			return
		end
		for _, p in SledItems.PASSES do
			if p.id == passId and p.id ~= 0 then
				passesOwned[player] = passesOwned[player] or {}
				passesOwned[player][p.key] = true
				tell(player, "Toast", p.name .. ": " .. p.gives .. "!")
				SledAnalytics.step(player, "Purchase")
				SledAnalytics.event(player, "SledPurchase", 1, p.key)
				SledStore.push(player)
			end
		end
	end)
end

return SledStore
