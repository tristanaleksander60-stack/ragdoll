--!strict
-- WHAT THE MENUS SHOW (7 Dec, T.MENU2; the look is ArenaMenuKit). SHOP and BAG are each one long page: the tabs jump to
-- their section and follow your scrolling, as in SQUARE UP. DAILY's tabs are pages. Every tap only asks the server
-- (Buy / Equip / Claim / Login / Advent / Group / Code) or opens Roblox's own purchase window.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Arena = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena")
local T = require(Arena:WaitForChild("ArenaTuning"))
local GloveBuilder = require(Arena:WaitForChild("GloveBuilder"))
local Kit = require(script.Parent:WaitForChild("ArenaMenuKit"))

local Pages = {}

local player = Players.LocalPlayer
local ROBUX = "\u{E002} "

export type Ctx = {
	profile: { [string]: any },
	daily: { [string]: any },
	left: number, -- seconds to the next playtime gift (below 0 = all opened)
	ask: (string, any?) -> (),
	ownedOf: (string) -> any,
	inUse: (any) -> boolean,
	preview: (any) -> (),
	art: (string?) -> string?,
	open: (string, string?, { Kit.Tab }?, string?, ((string) -> ())?) -> Kit.Win,
	redraw: () -> (),
}

type Entry = { card: Kit.Card, shape: string? }
type Section = { name: string, entries: { Entry } }

local picked: { [string]: string } = { SHOP = "ONE LIFE", BAG = "STYLES", DAILY = "STREAK" }

-- one long page of sections, three columns; the tabs jump and follow
local function sectionPage(ctx: Ctx, name: string, tabs: { Kit.Tab }, list: { Section })
	local at: { { name: string, y: number } } = {}
	local win: Kit.Win
	local jumping = 0
	win = ctx.open(name, nil, tabs, picked[name], function(tab: string)
		for _, s in at do
			if s.name == tab then
				picked[name] = tab
				jumping = os.clock() + 0.35
				win.mark(tab)
				win.jump(s.y - 4)
			end
		end
	end)
	local body = win.body
	local y = 4
	for _, s in list do
		table.insert(at, { name = s.name, y = y })
		Kit.text(body, s.name, 19, UDim2.fromOffset(400, 26), UDim2.fromOffset(8, y + 4), { left = true, edge = 2.5 })
		y += 48
		local col = 0
		for _, e in s.entries do
			local span = if e.shape == "wide" then 2 else 1
			if col + span > 3 then
				col = 0
				y += Kit.CARD_H + 16
			end
			Kit.card(body, 4 + col * (Kit.CARD_W + Kit.GAP), y, e.card, e.shape)
			col += span
		end
		y += Kit.CARD_H + 18
	end
	local foot = Instance.new("Frame")
	foot.BackgroundTransparency = 1
	foot.Position = UDim2.fromOffset(0, y)
	foot.Size = UDim2.fromOffset(1, 6)
	foot.Parent = body
	body:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		if os.clock() < jumping then
			return
		end
		local now = (body.CanvasPosition.Y / win.scale) + 60
		local best = at[1] and at[1].name
		for _, s in at do
			if s.y <= now then
				best = s.name
			end
		end
		if body.CanvasPosition.Y + body.AbsoluteWindowSize.Y >= body.AbsoluteCanvasSize.Y - 4 and #at > 0 then
			best = at[#at].name
		end
		if best and best ~= picked[name] then
			picked[name] = best
			win.mark(best)
		end
	end)
end

------------------------------------------------------------------------------------------------
-- BAG: styles, hands, KO effects and traits for cash; what you own says EQUIP / EQUIPPED; last what you bought

local function itemCard(ctx: Ctx, item: any): Kit.Card
	local mine = ctx.ownedOf(item.kind)
	local owns = (type(mine) == "table" and mine[item.id] == true) or (item.kind == "style" and item.price == 0)
	local using = ctx.inUse(item)
	local plate, text
	-- (8 Dec, T.GLOVE_LADDER) a glove above your level shows the level it needs and cannot be bought yet
	local need = (T :: any).gloveLevel and (T :: any).gloveLevel(item)
	local locked = not owns and need ~= nil and (tonumber(ctx.profile.level) or 1) < need
	if locked then
		plate, text = "grey", "LEVEL " .. tostring(need)
	elseif using then
		plate, text = "grey", if item.kind == "perk" then "TAKE OFF" else "EQUIPPED"
	elseif owns then
		plate, text = "blue", "EQUIP"
	elseif item.price < 0 then
		plate, text = "grey", if item.price == -1 then "JOIN THE GROUP" else "SHOP"
	else
		plate, text = if (tonumber(ctx.profile.cash) or 0) >= item.price then "bright" else "gold", Kit.cashText(item.price)
	end
	local press: (() -> ())? = nil
	if owns and (not using or item.kind == "perk") then
		press = function()
			ctx.ask("Equip", T.shopKey(item))
		end
	elseif not owns and item.price >= 0 and not locked then
		press = function()
			ctx.ask("Buy", T.shopKey(item))
		end
	end
	return {
		frame = tostring(item.rarity),
		name = string.upper(item.name),
		by = if item.kind == "style" then string.upper(tostring(item.special)) else nil,
		line = if item.kind == "glove" then nil else item.line,
		image = item.id,
		asset = if item.kind == "fx" then ctx.art(item.id) else nil,
		draw = if item.kind == "glove"
			then function(p: GuiObject)
				GloveBuilder.icon(p, item)
			end
			else nil,
		plate = plate,
		plateText = text,
		press = press,
		look = function()
			ctx.preview(item)
		end,
	}
end

local function bought(ctx: Ctx): { Entry }
	local out: { Entry } = {}
	local function add(frame: string, image: string?, name: string, line: string, state: string, draw: ((GuiObject) -> ())?)
		table.insert(out, { card = { frame = frame, name = name, line = line, image = image, draw = draw, plate = if state == "ON" then "green" else "grey", plateText = state } })
	end
	local c = player.Character
	local life = c and c:GetAttribute("OneLife")
	for _, it in T.ONE_LIFE do
		if life == it.key then
			add("steel", it.key, it.name, it.line, "ON")
		end
	end
	if ctx.daily.vip == true then
		add("epic", "crown", "VIP", "x1.5 cash on everything", "OWNED")
	end
	local mine = if type(ctx.daily.passes) == "table" then ctx.daily.passes else {}
	for _, pass in T.PASSES do
		if mine[pass.key] == true and pass.key ~= "Diamond" then -- (the Diamond gloves show under HANDS)
			add(if pass.key == "DoubleCash" then "legendary" else "rare", if pass.key == "DoubleCash" then "cash3" else "dice", pass.name, pass.line, "OWNED")
		end
	end
	if ctx.daily.starter == true then
		add("rare", "gift", "STARTER PACK", Kit.cashText(T.STARTER.cash) .. " + Boxer + Red", "BOUGHT")
	end
	return out
end

function Pages.bag(ctx: Ctx)
	local list: { Section } = {}
	for _, s in { { "STYLES", "style" }, { "HANDS", "glove" }, { "KO FX", "fx" }, { "TRAITS", "perk" } } do
		local entries: { Entry } = {}
		for _, item in T.SHOP do
			if item.kind == s[2] then
				local mine = ctx.ownedOf(item.kind)
				if item.price >= 0 or (type(mine) == "table" and mine[item.id] == true) then
					table.insert(entries, { card = itemCard(ctx, item) })
				end
			end
		end
		table.insert(list, { name = s[1], entries = entries })
	end
	local tabs: { Kit.Tab } = {
		{ name = "STYLES", asset = ctx.art("fist") }, { name = "HANDS", icon = "PerkPower" }, { name = "KO FX", icon = "PerkCrit" }, { name = "TRAITS", icon = "dice" },
	}
	local b = bought(ctx)
	if #b > 0 then
		table.insert(list, { name = "BOUGHT", entries = b })
		table.insert(tabs, { name = "BOUGHT", icon = "crown" })
	end
	if picked.BAG == "BOUGHT" and #b == 0 then
		picked.BAG = "STYLES"
	end
	sectionPage(ctx, "BAG", tabs, list)
end

------------------------------------------------------------------------------------------------
-- SHOP: Robux only (a card whose id is 0 is not sold yet)

function Pages.shop(ctx: Ctx)
	local daily = ctx.daily
	local function sell(card: Kit.Card, robux: number, id: number, owned: boolean, isPass: boolean): Kit.Card
		if owned then
			card.plate, card.plateText = "grey", "OWNED"
		elseif id == 0 then
			card.plate, card.plateText = "grey", "SOON"
		else
			card.plate, card.plateText = "green", ROBUX .. robux
			card.press = function()
				if isPass then
					MarketplaceService:PromptGamePassPurchase(player, id)
				else
					MarketplaceService:PromptProductPurchase(player, id)
				end
			end
		end
		return card
	end
	local life: { Entry } = {}
	for i, it in T.ONE_LIFE do
		local big = i == 1
		table.insert(life, {
			shape = if big then "wide" else nil,
			card = sell({ frame = "steel", name = it.name, by = if big then "STREET ONLY." else nil, line = if big then "+60% punch, until you are finished." else it.line, tag = "ONE LIFE", image = it.key, plate = "green", plateText = "" }, it.robux, it.id, false, false),
		})
	end
	local passes: { Entry } = {}
	local mine = if type(daily.passes) == "table" then daily.passes else {}
	if not daily.starter then
		local st = T.STARTER
		table.insert(passes, { shape = "wide", card = sell({ frame = "gold", name = "STARTER PACK", by = "ONLY ONCE", line = Kit.cashText(st.cash) .. ", the Boxer style and red gloves.", tag = "BEST DEAL", image = "gift", plate = "green", plateText = "" }, st.robux, st.id, false, false) })
	end
	table.insert(passes, { card = sell({ frame = "epic", name = "VIP", line = "x1.5 cash on everything", image = "crown", plate = "green", plateText = "" }, 149, T.VIP_PASS, daily.vip == true, true) })
	for _, pass in T.PASSES do
		local item: any = nil
		if pass.key == "Diamond" then
			for _, s in T.SHOP do
				if s.id == "Diamond" then
					item = s
				end
			end
		end
		table.insert(passes, {
			card = sell({
				frame = if pass.key == "DoubleCash" then "legendary" elseif pass.key == "Diamond" then "epic" else "rare",
				name = pass.name,
				line = if pass.key == "DoubleCash" then "Double cash, for good" elseif pass.key == "Diamond" then "They sparkle. Robux only." else "3 traits on instead of 2",
				tag = if pass.key == "DoubleCash" then "POPULAR" else nil,
				image = if pass.key == "DoubleCash" then "cash3" else "dice",
				draw = if item
					then function(p: GuiObject)
						GloveBuilder.icon(p, item)
					end
					else nil,
				plate = "green",
				plateText = "",
			}, pass.robux, pass.id, mine[pass.key] == true, true),
		})
	end
	local cash: { Entry } = {}
	local frames = { "common", "rare", "epic", "gold" }
	for i, pk in T.CASH_PACKS do
		local big = i == #T.CASH_PACKS
		table.insert(cash, {
			shape = if big then "wide" else nil,
			card = sell({ frame = frames[i] or "epic", name = Kit.cashText(pk.cash), line = if big then "The biggest pile" else nil, tag = pk.tag, image = "cash" .. math.min(i, 4), plate = "green", plateText = "" }, pk.robux, pk.id, false, false),
		})
	end
	sectionPage(ctx, "SHOP", { { name = "ONE LIFE", icon = "Knuckles" }, { name = "PASSES", icon = "crown" }, { name = "CASH", icon = "cash1" } }, {
		{ name = "ONE LIFE", entries = life }, { name = "PASSES", entries = passes }, { name = "CASH", entries = cash },
	})
end

------------------------------------------------------------------------------------------------
-- DAILY: STREAK (seven days), PLAYTIME (the gifts of this visit), ADVENT (1-25 December), TEAM (the group, codes)

local clock: ((number) -> ())? = nil -- paints "2:56" on the open page
local function mmss(s: number): string
	s = math.max(0, math.ceil(s))
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end
-- every second from ArenaMenus; false = nothing to paint here
function Pages.tick(left: number)
	if clock then
		clock(left)
	end
end

function Pages.daily(ctx: Ctx)
	local d = ctx.daily
	clock = nil
	local door = tonumber(d.adventDay) or 0
	local giftReady = (tonumber(d.left) or 0) >= 0 and ctx.left <= 0
	local tabs: { Kit.Tab } = {
		{ name = "STREAK", icon = "calendar", alert = d.loginReady == true },
		{ name = "PLAYTIME", icon = "gift", alert = giftReady },
	}
	if door > 0 then
		table.insert(tabs, { name = "ADVENT", icon = "ticket", alert = not d.adventDone })
	elseif picked.DAILY == "ADVENT" then
		picked.DAILY = "STREAK"
	end
	table.insert(tabs, { name = "TEAM", icon = "trophy" })
	local tab = picked.DAILY
	local titles = { STREAK = "DAILY STREAK", PLAYTIME = "PLAYTIME", ADVENT = "ADVENT", TEAM = "STREET TEAM" } :: { [string]: string }
	local win = ctx.open("DAILY", titles[tab], tabs, tab, function(t: string)
		picked.DAILY = t
		ctx.redraw()
	end)
	local body = win.body
	local W4 = Kit.CARD_W * 0.66 + 12
	local X0, H4 = 46, Kit.CARD_H * 0.66 + 12
	if tab == "STREAK" then
		local rewards = if type(d.loginRewards) == "table" then d.loginRewards else T.LOGIN_REWARDS
		local streak = tonumber(d.loginStreak) or 1
		for i, cash in rewards do
			local got = i < streak or (i == streak and not d.loginReady)
			local now = i == streak and d.loginReady == true
			local last = i == #rewards
			Kit.card(body, X0 + ((i - 1) % 4) * W4, 6 + math.floor((i - 1) / 4) * H4, {
				frame = if last then "gold" elseif i >= 5 then "rare" else "common",
				name = Kit.cashText(cash),
				image = if last then "cash4" elseif i >= 4 then "cash2" else "cash1",
				dim = got,
				plate = if got then "grey" elseif now then "green" else "grey",
				plateText = if got then "CLAIMED" elseif now then "CLAIM" else "DAY " .. i,
				press = if now
					then function()
						ctx.ask("Login", nil)
					end
					else nil,
			}, if last then "smallwide" else "small")
		end
	elseif tab == "PLAYTIME" then
		local index = tonumber(d.index) or 1
		local all = (tonumber(d.left) or 0) < 0
		local note = Kit.text(win.body.Parent :: Instance, "", 15, UDim2.fromOffset(220, 24), UDim2.new(1, -310, 0, 82), { right = true, color = Kit.GOLD })
		for i, g in T.GIFTS do
			local got = all or i < index
			local now = not all and i == index
			local last = i == #T.GIFTS
			local card = Kit.card(body, X0 + ((i - 1) % 4) * W4, 6 + math.floor((i - 1) / 4) * H4, {
				frame = if last then "gold" elseif g.item then "rare" else "common",
				name = if g.item then string.upper(g.label) else g.label,
				image = if g.item == "BoneBurst" then "PerkCrit" elseif g.item then "PerkPower" elseif i >= 4 then "cash2" else "cash1",
				dim = got,
				plate = if got then "grey" elseif now and giftReady then "green" else "grey",
				plateText = if got then "CLAIMED" elseif now then (if giftReady then "CLAIM" else mmss(ctx.left)) else g.at .. " MIN",
				press = if now and giftReady
					then function()
						ctx.ask("Claim", nil)
					end
					else nil,
			}, if last then "smallwide" else "small")
			if now and not giftReady then
				local l = card:FindFirstChild("Label", true) :: TextLabel?
				clock = function(left: number)
					note.Text = "Next gift in " .. mmss(left)
					if l then
						l.Text = mmss(left)
						l.TextColor3 = Kit.GOLD
					end
				end
				Pages.tick(ctx.left)
			end
		end
		if all then
			note.Text = "All opened today"
		end
	elseif tab == "ADVENT" then
		Kit.card(body, 110, 20, {
			frame = "gold", name = Kit.cashText(d.adventCash or 0), by = "DOOR " .. door, line = "A new door every day until the 25th.", image = "gift",
			plate = if d.adventDone then "grey" else "green", plateText = if d.adventDone then "OPENED" else "OPEN", dim = d.adventDone == true,
			press = if d.adventDone then nil else function()
				ctx.ask("Advent", nil)
			end,
		}, "wide")
	else
		local l = Instance.new("UIListLayout")
		l.Padding = UDim.new(0, 13)
		l.HorizontalAlignment = Enum.HorizontalAlignment.Center
		l.SortOrder = Enum.SortOrder.LayoutOrder
		l.Parent = body
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, 8)
		pad.Parent = body
		if d.group then
			local r = Kit.row(body, 1, 78)
			GloveBuilder.icon((function(): GuiObject
				local p = Kit.pic(r, "", UDim2.fromOffset(62, 62), UDim2.fromOffset(20, 8))
				return p
			end)(), (function(): any
				for _, s in T.SHOP do
					if s.id == "Candy" then
						return s
					end
				end
				return T.SHOP[1]
			end)())
			Kit.text(r, "JOIN THE GROUP", 19, UDim2.new(1, -270, 0, 24), UDim2.fromOffset(92, 14), { left = true })
			Kit.text(r, "FREE CANDY CANE GLOVES + $500", 14, UDim2.new(1, -270, 0, 18), UDim2.fromOffset(92, 42), { left = true, color = Kit.GOLD })
			if d.groupDone then
				Kit.plate(r, "grey", "JOINED", 138, 46, UDim2.new(1, -160, 0, 16))
			else
				Kit.plate(r, "green", "JOIN", 138, 46, UDim2.new(1, -160, 0, 16), function()
					-- (the prompt yields until it closes; the server then checks the membership and pays once)
					pcall(function()
						game:GetService("GroupService"):PromptJoinAsync(T.GROUP_ID)
					end)
					ctx.ask("Group", nil)
				end)
			end
		end
		local r = Kit.row(body, 2, 78)
		Kit.pic(r, Kit.image("ticket"), UDim2.fromOffset(56, 56), UDim2.fromOffset(22, 11))
		local box = Instance.new("TextBox")
		box.Name = "Code"
		box.Position = UDim2.fromOffset(92, 17)
		box.Size = UDim2.new(1, -270, 0, 44)
		box.BackgroundColor3 = Color3.fromRGB(10, 11, 14)
		box.TextColor3 = Color3.new(1, 1, 1)
		box.PlaceholderColor3 = Color3.fromRGB(128, 132, 144)
		box.PlaceholderText = "ENTER CODE"
		box.FontFace = Kit.HEAVY
		box.TextSize = 18
		box.ClearTextOnFocus = false
		box.Text = ""
		box.Parent = r
		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(0, 6)
		bc.Parent = box
		Kit.plate(r, "blue", "REDEEM", 138, 46, UDim2.new(1, -160, 0, 16), function()
			local code = string.gsub(box.Text, "[^%w]", "")
			if #code > 0 and #code <= 32 then
				ctx.ask("Code", string.upper(code))
			end
			box.Text = ""
		end)
	end
end

return Pages
