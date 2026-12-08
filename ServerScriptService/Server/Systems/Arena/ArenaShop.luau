--!strict
-- RAGDOLL FIGHTS' shop, bag and daily (ARENA_SPEC 5.6, 11-13). Cash only buys looks; Robux only the VIP pass.
--   SHOP/BAG: GLOVES (the hands' colour and material) and KO FX (played at the victim on your KOs). Buy = the server
--   checks the price and the cash, then owns and equips it. Equip = only what you own.
--   VIP (the existing VIP pass): x1.5 cash on everything earned.
--   DAILY: playtime gifts at 2, 5, 10, 15, 25 min of this visit (cash, then a glove, then a KO FX), claimed by a tap;
--   the group card (hidden while ArenaTuning.GROUP_ID is 0: JOIN THE GROUP, FREE CANDY GLOVES + $500, once);
--   CODES: RAGDOLLFIGHTS $500, BONES $250, GROUPFIGHT $1,000 for group members (each once per account).
-- Likes and favourites are never rewarded.
-- THE ROBUX SHOP (2 Dec): CASH PACKS and the STARTER PACK are developer products through Purchases (the game's one
-- ProcessReceipt: an order is saved, then delivered here once the buyer's record is loaded, then completed); 2x CASH,
-- DIAMOND GLOVES and +1 TRAIT SLOT are game passes (checked on join and on a purchase). Ids live in ArenaTuning.

local MarketplaceService = game:GetService("MarketplaceService")
local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local GloveBuilder = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("GloveBuilder"))
local ArenaData = require(script.Parent:WaitForChild("ArenaData"))
local ArenaCombat = require(script.Parent:WaitForChild("ArenaCombat"))
local Purchases = require(script.Parent.Parent:WaitForChild("Purchases"))

local ArenaShop = {}
ArenaShop.giveLife = nil :: ((player: Player, key: string) -> ())? -- (3 Dec: a ONE LIFE item from a secret code; set in start)

local vip: { [Player]: boolean } = {}
local passes: { [Player]: { [string]: boolean } } = {} -- (ROBUX SHOP) the T.PASSES this player owns

local function hasPass(player: Player, key: string): boolean
	local p = passes[player]
	return p ~= nil and p[key] == true
end

-- traits on at once: PERK_SLOTS, one more with the +1 TRAIT SLOT pass
local function slots(player: Player): number
	return T.PERK_SLOTS + (if hasPass(player, "ExtraTrait") then 1 else 0)
end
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

-- TRAITS YOU CAN SEE (3 Dec, owner: "traits too, everything must be visible on the body"). Each trait switched on
-- puts its own mark on the body, built here on the server so every screen sees it (no asset ids: plain parts and
-- Roblox's own particle):
--   HEAVY HANDS  red embers rising off both fists
--   LUCKY SHOT   gold glitter round both fists
--   KNOCKDOWN    purple shock puffs at the feet
--   IRON GUARD   steel bracers on both forearms
--   LAST STAND   a glowing red core in the chest
--   QUICK HEAL   green motes drifting up round the body
local TRAIT_TAG = "TraitFx"
local function emitter(part: BasePart?, offset: Vector3, color: Color3, rate: number, speed: number, size: number, life: number, spread: number)
	if not part then
		return
	end
	local a = Instance.new("Attachment")
	a.Name = TRAIT_TAG
	a.Position = offset
	a.Parent = part
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(color)
	e.LightEmission = 0.8
	e.Rate = rate
	e.Speed = NumberRange.new(speed * 0.6, speed)
	e.Lifetime = NumberRange.new(life * 0.6, life)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.SpreadAngle = Vector2.new(spread, spread)
	e.EmissionDirection = Enum.NormalId.Top
	e.Acceleration = Vector3.new(0, 2, 0)
	e.Parent = a
end
local function weldTo(part: BasePart?, name: string, size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material, shape: Enum.PartType?): BasePart?
	if not part then
		return nil
	end
	local p = Instance.new("Part")
	p.Name = TRAIT_TAG
	p.Size = size
	p.Color = color
	p.Material = mat
	if shape then
		p.Shape = shape
	end
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.CFrame = part.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = part
	w.Part1 = p
	w.Parent = p
	p.Parent = part
	return p
end
local function traitsDress(c: Model, on: { [string]: boolean })
	for _, d in c:GetDescendants() do
		if d.Name == TRAIT_TAG then
			d:Destroy()
		end
	end
	local function bp(name: string): BasePart?
		local x = c:FindFirstChild(name)
		return if x and x:IsA("BasePart") then x else nil
	end
	if on.PerkPower then
		for _, h in { bp("RightHand"), bp("LeftHand") } do
			emitter(h, Vector3.zero, Color3.fromRGB(255, 70, 40), 12, 4, 0.45, 0.7, 25)
		end
	end
	if on.PerkCrit then
		for _, h in { bp("RightHand"), bp("LeftHand") } do
			emitter(h, Vector3.zero, Color3.fromRGB(255, 205, 60), 8, 1.5, 0.3, 0.9, 180)
		end
	end
	if on.PerkKnock then
		for _, f in { bp("RightFoot"), bp("LeftFoot") } do
			emitter(f, Vector3.zero, Color3.fromRGB(170, 90, 255), 6, 3, 0.7, 0.5, 70)
		end
	end
	if on.PerkGuard then
		for _, arm in { bp("RightLowerArm"), bp("LeftLowerArm") } do
			if arm then
				weldTo(arm, "Bracer", Vector3.new(arm.Size.X * 1.3, arm.Size.Y * 0.62, arm.Size.Z * 1.3), CFrame.new(0, -arm.Size.Y * 0.08, 0), Color3.fromRGB(150, 165, 185), Enum.Material.DiamondPlate)
			end
		end
	end
	if on.PerkSurvive then
		local ut = bp("UpperTorso") or bp("Torso")
		if ut then
			local core = weldTo(ut, "Core", Vector3.new(0.7, 0.7, 0.7), CFrame.new(0, ut.Size.Y * 0.12, -ut.Size.Z / 2 - 0.12), Color3.fromRGB(255, 40, 60), Enum.Material.Neon, Enum.PartType.Ball)
			if core then
				local l = Instance.new("PointLight")
				l.Color = Color3.fromRGB(255, 40, 60)
				l.Range = 7
				l.Brightness = 2
				l.Parent = core
			end
		end
	end
	if on.PerkRecover then
		emitter(bp("UpperTorso") or bp("Torso"), Vector3.zero, Color3.fromRGB(90, 255, 120), 6, 1.2, 0.35, 1.6, 180)
	end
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
	pcall(traitsDress, f.model, r.perkOn) -- (3 Dec: the traits on the body)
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
	local item = (T :: any).shopItem(id)
	local r = ArenaData.get(player)
	if not item or not r or item.price < 0 then
		return
	end
	local mine = owned(r, item.kind)
	if mine[item.id] then
		ArenaShop.equip(player, id)
		return
	end
	-- (8 Dec, T.GLOVE_LADDER) wraps come by themselves and boxing gloves wait for their level
	local need = (T :: any).gloveLevel and (T :: any).gloveLevel(item)
	if need and T.level(r.xp) < need then
		ArenaCombat.send(player, "Toast", { text = "REACH LEVEL " .. need .. " FOR " .. string.upper(item.name), color = "FF3B3B" })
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
			if perkCount(rec) < slots(player) then
				rec.perkOn[item.id] = true
			end
		else
			rec.fx = item.id
		end
	end)
	ArenaCombat.send(player, "Cash", { n = -item.price, why = item.name })
	if ArenaCombat.onCash then
		(ArenaCombat.onCash :: any)(player, -item.price)
	end
	ArenaCombat.send(player, "Toast", { text = "YOU GOT " .. string.upper(item.name), color = "FFC83D" })
	ArenaCombat.event(player, "ArenaBuy", item.price, item.id)
	ArenaShop.dress(player)
	push(player)
end

-- (7 Dec, economy #1) a glove for free: owned and put on, with a big NEW GLOVES! notice (the first KO's gift)
function ArenaShop.give(player: Player, id: string, quiet: boolean?)
	local g = T.GLOVE_BY_ID[id]
	local r = ArenaData.get(player)
	if not g or not r then
		return
	end
	ArenaData.edit(player, function(rec)
		rec.gloves[id] = true
		local ladder = (T :: any).GLOVE_LADDER
		local onStep = ladder ~= nil and (rec.glove == ladder.start or table.find(ladder.steps, rec.glove) ~= nil)
		if rec.glove == nil or rec.glove == "Tape" or onStep then
			rec.glove = id -- (gloves you already wear stay on)
		end
	end)
	ArenaShop.dress(player)
	push(player)
	if not quiet then -- (8 Dec: the welcome gift says it in a small note of its own, T.WELCOME_GIFT)
		ArenaCombat.send(player, "NewGloves", { id = id, name = string.upper(g.name) })
	end
end

-- (8 Dec, owner: "first you upgrade from fist, to tape, to better tape", T.GLOVE_LADDER) every wrap whose level you
-- have reached and do not own yet is given and put on (ArenaShop.give: only over fists or an older wrap), one notice each
function ArenaShop.ladder(player: Player)
	local ladder = (T :: any).GLOVE_LADDER
	local r = ArenaData.get(player)
	if not ladder or not r then
		return
	end
	local lv = T.level(r.xp)
	for _, id in ladder.steps do
		local g = T.GLOVE_BY_ID[id]
		if g and not r.gloves[id] and lv >= (g.level or 1) then
			ArenaShop.give(player, id)
		end
	end
end

function ArenaShop.equip(player: Player, id: any)
	if type(id) ~= "string" then
		return
	end
	local item = (T :: any).shopItem(id)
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
			elseif perkCount(rec) < slots(player) then
				rec.perkOn[item.id] = true
			else
				ArenaCombat.send(player, "Toast", { text = "ONLY " .. slots(player) .. " PERKS AT ONCE", color = "9AA0AA" })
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
		passes = table.clone(passes[player] or {}), starter = rec ~= nil and rec.starter == true, slots = slots(player),
		loginReady = ready, loginStreak = if ready then nextStreak else login.streak, loginRewards = T.LOGIN_REWARDS,
		adventDay = door, adventDone = door > 0 and rec ~= nil and rec.advent[tostring(door)] == true,
		adventCash = if door == T.ADVENT_LAST then T.ADVENT_BIG else T.ADVENT_CASH + 20 * door,
	}
end

local function sendDaily(player: Player)
	local s = giftState(player)
	-- (8 Dec, T.TREE_GIFT) the tree's gift pile reads these: today's door and whether it is open already
	player:SetAttribute("AdventDoor", s.adventDay)
	player:SetAttribute("AdventDone", s.adventDone)
	ArenaCombat.send(player, "Daily", s)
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
	-- (3 Dec, owner: a secret code for THE BAT for one life) a code with `life` gives that ONE LIFE item free
	if c.life and ArenaShop.giveLife then
		(ArenaShop.giveLife :: any)(player, c.life)
	end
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
	ArenaCombat.onLevel = ArenaShop.ladder -- (8 Dec, T.GLOVE_LADDER) a new level may bring the next wrap
	-- (8 Dec, T.TREE_GIFT) the gift pile under the Christmas tree opens the same door (one try a second a player)
	local CollectionService = game:GetService("CollectionService")
	local treeTry: { [Player]: number } = {}
	local function hook(anchor: Instance)
		local pp = anchor:FindFirstChildOfClass("ProximityPrompt")
		if pp then
			pp.Triggered:Connect(function(p: Player)
				local t = os.clock()
				if t - (treeTry[p] or -10) < 1 then
					return
				end
				treeTry[p] = t
				ArenaShop.advent(p)
			end)
		end
	end
	for _, a in CollectionService:GetTagged("TreeGift") do
		hook(a)
	end
	CollectionService:GetInstanceAddedSignal("TreeGift"):Connect(hook)
	Players.PlayerRemoving:Connect(function(p)
		treeTry[p] = nil
	end)
	extra.Login = function(p)
		ArenaShop.login(p)
	end
	extra.Setting = ArenaShop.setting
	-- (7 Dec, economy #1, T.FIRST_KO_GLOVES) the first KO's free gloves
	ArenaCombat.giveGlove = ArenaShop.give
	ArenaCombat.cashMult = function(player: Player): number
		return (if vip[player] then T.VIP_CASH else 1) * (if hasPass(player, "DoubleCash") then T.DOUBLE_CASH else 1)
	end
	-- ROBUX SHOP: a pass's own goods (DIAMOND GLOVES: the glove is added to the record once it is loaded)
	local function grantPass(player: Player, pass: any)
		passes[player] = passes[player] or {}
		;(passes[player] :: any)[pass.key] = true
		if pass.glove then
			task.spawn(function()
				local t0 = os.clock()
				while player.Parent == Players and not ArenaData.isLoaded(player) and os.clock() - t0 < 60 do
					task.wait(1)
				end
				local r = ArenaData.get(player)
				if r and not r.gloves[pass.glove] then
					ArenaData.edit(player, function(rec)
						rec.gloves[pass.glove] = true
					end)
					push(player)
				end
			end)
		end
	end
	local function checkPasses(player: Player)
		for _, pass in T.PASSES do
			if pass.id ~= 0 then
				local ok, has = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.id)
				end)
				if ok and has then
					grantPass(player, pass)
				end
			end
		end
	end
	-- ROBUX SHOP: the developer products. A delivery waits (at most 30 s) for the buyer's record; without it the
	-- order is handed back and the buyer's next server delivers it.
	local function deliver(player: Player, key: string, purchaseId: string)
		local t0 = os.clock()
		while player.Parent == Players and not ArenaData.isLoaded(player) and os.clock() - t0 < 30 do
			task.wait(1)
		end
		if player.Parent ~= Players or not ArenaData.isLoaded(player) then
			Purchases.release(player.UserId, { purchaseId })
			return
		end
		local cash, gotText = 0, ""
		if key == T.STARTER.key then
			cash = T.STARTER.cash
			ArenaData.edit(player, function(rec)
				rec.cash += cash
				rec.starter = true
				rec.styles[T.STARTER.style] = true
				rec.gloves[T.STARTER.glove] = true
			end)
			gotText = "STARTER PACK: +$" .. cash .. ", BOXER STYLE, RED GLOVES"
		else
			for _, pk in T.CASH_PACKS do
				if pk.key == key then
					cash = pk.cash
				end
			end
			ArenaData.edit(player, function(rec)
				rec.cash += cash
			end)
			gotText = "+$" .. cash .. " CASH \u{2014} THANK YOU!"
		end
		ArenaCombat.send(player, "Cash", { n = cash, why = "ROBUX" })
		ArenaCombat.send(player, "Toast", { text = gotText, color = "FFC83D", big = true })
		ArenaCombat.profile(player)
		push(player)
		sendDaily(player)
		Purchases.complete(player.UserId, purchaseId)
	end
	-- ONE LIFE: the item goes on the body you have now (or your next one if you have none); a prop on the hands
	-- so everyone sees it; it ends with that body
	local pendingLife: { [Player]: any } = {}
	local function prop(c: Model, name: string, size: Vector3, color: Color3, mat: Enum.Material, handName: string, off: CFrame, shape: Enum.PartType?): Part?
		local hand = c:FindFirstChild(handName)
		if not hand or not hand:IsA("BasePart") then
			return nil
		end
		local p = Instance.new("Part")
		p.Name = "OneLife_" .. name
		p.Size = size
		p.Color = color
		p.Material = mat
		if shape then
			p.Shape = shape
		end
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CFrame = hand.CFrame * off
		local w = Instance.new("WeldConstraint")
		w.Part0 = hand
		w.Part1 = p
		w.Parent = p
		p.Parent = c
		return p
	end
	local function applyLife(player: Player, item: any): boolean
		local f = ArenaCombat.ofPlayer(player)
		if not f or not f.model.Parent then
			return false
		end
		f.oneLife = item
		f.model:SetAttribute("OneLife", item.key)
		local c = f.model
		-- (2 Dec, owner: "everything in the shop must look great in game") BRASS KNUCKLES: a gold bar with four rings over
		-- each fist and a warm glow; THE BAT: a knob, a red-taped handle and a fat barrel with a rounded end
		local Y90 = CFrame.Angles(0, 0, math.rad(90))
		local gold = Color3.fromHex("FFC83D")
		if item.key == "Knuckles" then
			for _, h in { "RightHand", "LeftHand" } do
				local bar = prop(c, "Knuckles", Vector3.new(1.0, 0.2, 0.26), gold, Enum.Material.Foil, h, CFrame.new(0, -0.12, -0.52))
				for k = -1.5, 1.5 do
					prop(c, "KnuckleRing", Vector3.new(0.3, 0.3, 0.3), gold, Enum.Material.Foil, h, CFrame.new(k * 0.25, -0.32, -0.6), Enum.PartType.Ball)
				end
				if bar then
					local glow = Instance.new("PointLight")
					glow.Color = gold
					glow.Range = 5
					glow.Brightness = 1.2
					glow.Parent = bar
				end
			end
		elseif item.key == "Bat" then
			prop(c, "BatKnob", Vector3.new(0.5, 0.5, 0.5), Color3.fromHex("8A5A2B"), Enum.Material.Wood, "RightHand", CFrame.new(0, 0.38, 0), Enum.PartType.Ball)
			prop(c, "BatGrip", Vector3.new(1.5, 0.36, 0.36), Color3.fromHex("C0392B"), Enum.Material.Fabric, "RightHand", CFrame.new(0, -0.4, 0) * Y90, Enum.PartType.Cylinder)
			prop(c, "BatNeck", Vector3.new(0.6, 0.44, 0.44), Color3.fromHex("C08848"), Enum.Material.Wood, "RightHand", CFrame.new(0, -1.35, 0) * Y90, Enum.PartType.Cylinder)
			prop(c, "Bat", Vector3.new(2.3, 0.66, 0.66), Color3.fromHex("C08848"), Enum.Material.Wood, "RightHand", CFrame.new(0, -2.6, 0) * Y90, Enum.PartType.Cylinder)
			prop(c, "BatEnd", Vector3.new(0.66, 0.66, 0.66), Color3.fromHex("C08848"), Enum.Material.Wood, "RightHand", CFrame.new(0, -3.75, 0), Enum.PartType.Ball)
			prop(c, "BatBand", Vector3.new(0.12, 0.68, 0.68), Color3.fromHex("1E1E24"), Enum.Material.SmoothPlastic, "RightHand", CFrame.new(0, -1.75, 0) * Y90, Enum.PartType.Cylinder)
		end
		ArenaCombat.send(player, "Toast", { text = item.name .. " ON \u{00B7} THIS LIFE" .. (if f.pit then " (NOT IN THE PIT)" else ""), color = "FFC83D", big = true })
		return true
	end
	local prevSpawn = ArenaCombat.onSpawn
	ArenaCombat.onSpawn = function(player: Player, character: Model)
		if prevSpawn then
			prevSpawn(player, character)
		end
		local item = pendingLife[player]
		if item then
			task.delay(0.5, function()
				if pendingLife[player] == item and applyLife(player, item) then
					pendingLife[player] = nil
				end
			end)
		end
	end
	for _, item in T.ONE_LIFE do
		local it = item
		Purchases.register("Arena:Life_" .. it.key, it.id, function(player: Player, order: any)
			task.spawn(function()
				local f = ArenaCombat.ofPlayer(player)
				if not (f and f.state ~= "Down" and applyLife(player, it)) then
					pendingLife[player] = it -- (no body now: the next one gets it)
					ArenaCombat.send(player, "Toast", { text = it.name .. " READY FOR YOUR NEXT LIFE", color = "FFC83D" })
				end
				Purchases.complete(player.UserId, order.p)
			end)
		end)
	end
	Players.PlayerRemoving:Connect(function(p)
		pendingLife[p] = nil
	end)
	-- a ONE LIFE item without a purchase (a secret code): on this body, or the next one if you are down
	ArenaShop.giveLife = function(player: Player, key: string)
		for _, it in T.ONE_LIFE do
			if it.key == key then
				local f = ArenaCombat.ofPlayer(player)
				if not (f and f.state ~= "Down" and applyLife(player, it)) then
					pendingLife[player] = it
					ArenaCombat.send(player, "Toast", { text = it.name .. " READY FOR YOUR NEXT LIFE", color = "FFC83D" })
				end
				return
			end
		end
	end
	local products = { T.STARTER }
	for _, pk in T.CASH_PACKS do
		table.insert(products, pk)
	end
	for _, pk in products do
		local key = pk.key
		Purchases.register("Arena:" .. key, pk.id, function(player: Player, order: any)
			task.spawn(deliver, player, key, order.p) -- (onOrder must not yield)
		end)
	end
	ArenaCombat.fxOf = function(player: Player): string?
		local r = ArenaData.get(player)
		return r and r.fx or nil
	end
	ArenaCombat.onSpawn = function(player: Player, character: Model)
		ArenaShop.dress(player, character)
		-- (7 Dec, owner: "the gloves must be on the hands, not buggy", T.GLOVE_GUARD) the avatar's look can load after
		-- the gloves and swap a hand part: the gloves stayed welded to the old hand and floated. A new hand gets them
		-- again, and a check a few seconds in puts them back if any glove lost its hand
		if (T :: any).GLOVE_GUARD then
			local again = false
			local function redress()
				if again or character.Parent == nil then
					return
				end
				again = true
				task.delay(0.2, function()
					again = false
					if character.Parent and player.Character == character then
						ArenaShop.dress(player, character)
					end
				end)
			end
			character.ChildAdded:Connect(function(ch)
				if ch.Name == "LeftHand" or ch.Name == "RightHand" then
					redress()
				end
			end)
			for _, after in { 1.5, 4 } do
				task.delay(after, function()
					for _, name in { "LeftHand", "RightHand" } do
						local hand = character:FindFirstChild(name)
						local glove = character:FindFirstChild("Glove" .. name)
						local pad = glove and glove:FindFirstChildWhichIsA("BasePart")
						local w = pad and pad:FindFirstChildOfClass("Weld")
						if hand and (not glove or not w or w.Part0 ~= hand) then
							redress()
						end
					end
				end)
			end
		end
	end
	local function joined(player: Player)
		joinedAt[player] = os.clock()
		task.spawn(function()
			local ok, has = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, T.VIP_PASS)
			end)
			vip[player] = ok and has == true
			checkPasses(player)
			checkGroup(player)
			sendDaily(player)
			-- (8 Dec, T.GLOVE_LADDER) wraps earned on an older server (or before the ladder) arrive on joining
			for _ = 1, 30 do
				if ArenaData.get(player) or not player.Parent then
					break
				end
				task.wait(1)
			end
			if player.Parent then
				ArenaShop.ladder(player)
			end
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
		for _, pass in T.PASSES do
			if bought and pass.id ~= 0 and passId == pass.id then
				grantPass(player, pass)
				ArenaCombat.send(player, "Toast", { text = pass.name .. " UNLOCKED!", color = "FFC83D", big = true })
				sendDaily(player)
				push(player)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		vip[p] = nil
		passes[p] = nil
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
