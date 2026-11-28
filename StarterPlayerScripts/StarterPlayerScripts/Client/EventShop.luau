--!strict
-- The Events shop and the event banner, built with the LihFolk UI kit (Ink and Candy; vault:
-- "LihFolk UI Design System"). The shop lists every server event with its real Robux price from
-- Roblox; buying asks the server, which opens the purchase prompt (or, in Studio, while an event
-- is not on sale yet, runs it as a test). The banner shows the running event to everyone: who set
-- it off and how long is left.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Events = require(Shared:WaitForChild("Events"))
local Config = require(Shared:WaitForChild("Config"))

local UI = ReplicatedStorage:WaitForChild("LihFolkUI")
local Theme = require(UI:WaitForChild("LihFolkUITheme"))
local Icons = require(UI:WaitForChild("LihFolkUIIcons"))
local C = require(UI:WaitForChild("LihFolkUIComponents"))
local Controller = require(UI:WaitForChild("LihFolkUIController"))

local Client = script.Parent
local FxController = require(Client:WaitForChild("FxController"))
local Toast = require(Client:WaitForChild("Toast"))
local Notify = require(Client:WaitForChild("Notify")) :: any -- V6-1
local ScheduleUI = require(Client:WaitForChild("ScheduleUI"))
local RobuxPrice = require(Client:WaitForChild("RobuxPrice"))
local HudSlots = require(Client:WaitForChild("HudSlots"))
local KitStyle = require(Client:WaitForChild("KitStyle"))

local player = Players.LocalPlayer
local SP = Theme.Space
local CARD = Vector2.new(220, 236)
local PRESS_LOCK = 1.2 -- s a shop button waits after a tap (no double prompts)
local WARN = Color3.fromRGB(255, 120, 100)

local EventShop = {}

type State = { id: string?, by: string?, source: string?, endsAt: number, queued: number }

local buyRemote: RemoteEvent
local state: State = { id = nil, by = nil, source = nil, endsAt = 0, queued = 0 }
-- ready: the button can be pressed at all (a price is known, or a Studio test); locked: just tapped.
-- why: what a tap that cannot buy says ("soon": no product yet; "asking": the price is on its
-- way; "failed": Roblox did not answer, asked again on the tap and when the shop opens).
type Entry = { button: any, ready: boolean, locked: boolean, why: string?, ask: (() -> ())? }
local buttons: { [string]: Entry } = {}
local queueLabel: TextLabel? = nil

------------------------------------------------------------------------------------------------
-- The shop window


-- The Robux packs on the right of the HUD (round 2, N5): the first events, each a card with its
-- picture, its name and its real price, tapped to buy it (the same path as the shop's button).
local packs: { [string]: { card: TextButton, price: TextLabel } } = {}
local packsGui: ScreenGui? = nil
local packsAfterFirstMinute = false -- (a new player's first minute is for the first shot only)

local function refreshButtons()
	local full = state.queued >= Events.MAX_QUEUE
	for _, event in Events.list do
		local entry = buttons[event.id]
		if entry then
			local can = not full and entry.ready and not entry.locked
			entry.button.setEnabled(can)
			local pack = packs[event.id]
			if pack then
				pack.card.AutoButtonColor = can
				pack.card.BackgroundTransparency = if can then 0.12 else 0.35
				pack.price.TextTransparency = if can then 0 else 0.4
			end
		end
	end
	local label = queueLabel
	if label then
		label.Text = if full
			then "The event queue is full. Try again in a moment."
			elseif state.queued > 0 then string.format("%d event%s waiting to go off.", state.queued, if state.queued == 1 then "" else "s")
			else "Your event happens where you are, and the whole server sees your name on its banner."
	end
end

-- Phase I: the passes, at the top of the same shop (MoneyService decides; this only asks).
local Shop = require(Shared:WaitForChild("Shop"))
local moneyRemote: RemoteEvent? = nil
local passButtons: { [string]: any } = {}
local isOwner = false
local adminButton: any = nil
local adminWatch: RBXScriptConnection? = nil -- (21 Nov: IsAdmin while here)
local shopHud: any = nil
local shopClockSeen = false -- (COUNTDOWN_SEEN: the shop was opened while its clock ran)
local freeEnds = 0 -- server time free ULTRA runs to (0: not running)
local passBlurbs: { [string]: TextLabel } = {}
local buyLockedUntil = 0
local BUY_LOCK = 3 -- s a BUY waits after a tap (Roblox's purchase window is on its way)

local godTry: any = nil -- (V9-0f: GOD MODE's TRY 60 s button)
local function refreshPasses()
	for key, button in passButtons do
		local pass = Shop.byKey[key]
		local mine = player:GetAttribute(key) == true
		if key == "God" and mine then
			-- (Yours: OPEN brings up the GOD MODE window.)
			button.setRole("go")
			button.setText("OPEN")
			button.setEnabled(true)
		else
			button.setRole(if mine then "done" else "premium")
			button.setText(if mine then "OWNED" elseif pass.id ~= 0 then "BUY" elseif RunService:IsStudio() then "TEST" else "SOON")
			button.setEnabled(not mine and (pass.id ~= 0 or RunService:IsStudio()) and os.clock() >= buyLockedUntil)
		end
	end
	local try = godTry
	if try then
		local GodRules = require(Shared:WaitForChild("GodRules")) :: any
		local state, left = GodRules.trialState(player:GetAttribute("GodTrialUntil"), workspace:GetServerTimeNow())
		try.root.Visible = player:GetAttribute("God") ~= true
		try.setText(if state == "running" then string.format("%d:%02d", left // 60, left % 60) elseif state == "used" then "TRIED" else "TRY 60 s")
		try.setEnabled(state == "try")
	end
end

-- Release 0.20.0: the OFFERS (Shop.OFFERS, sold by the server's OfferService; what each gives:
-- Shared\Offers). A card shows once its id is pasted into Shop.OFFERS; id 0 is hidden on a live
-- server and shows as TEST in Studio (a tap there grants it for testing). Products show Roblox's own
-- price (RobuxPrice); passes say BUY, and OWNED from the server's Offer_<key> attribute.
local offerButtons: { [string]: any } = {}
local offerRemote: RemoteEvent? = nil
local offerLockedUntil = 0
-- UI v2: each offer's drawn picture (DrawnIcons names).
local OFFER_ICONS: { [string]: string } = {
	EntryPack = "gift",
	AllMelee = "tool_Punch",
	AllExplosives = "tool_TNT",
	DoubleBolts = "star",
	VipLab = "crown",
	EventsPass = "event_MegaBomb",
	Everything = "toolbox",
}

local function refreshOffers()
	for key, button in offerButtons do
		local offer: any = nil
		for _, o in Shop.OFFERS do
			if o.key == key then
				offer = o
			end
		end
		if offer then
			local mine = offer.kind == "pass" and player:GetAttribute("Offer_" .. key) == true
			button.setRole(if mine then "done" else "premium")
			if KitStyle.V2 then
				-- (UI v2: OWNED with a tick, BUY with the Robux mark: never colour alone.)
				button.setIcon(if mine then "check" else "robux")
				local mark = button.root:FindFirstChild("Icon_robux", true)
				if mark and mark:IsA("ImageLabel") then
					mark.ImageColor3 = Theme.Palette.ink
				end
			end
			if mine then
				button.setText("OWNED")
			elseif offer.id == 0 then
				button.setText("TEST")
			elseif offer.kind == "pass" then
				button.setText("BUY")
			end
			button.setEnabled(not mine and os.clock() >= offerLockedUntil)
		end
	end
end

local function buildOffers(window: any)
	local studio = RunService:IsStudio()
	local anyShown = false
	for _, offer in Shop.OFFERS do
		if offer.id ~= 0 or studio then
			anyShown = true
		end
	end
	local header = C.SectionHeader("OFFERS", "shop", -6, window.body)
	local grid = Instance.new("Frame")
	grid.Name = "Offers"
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.fromScale(1, 0)
	grid.AutomaticSize = Enum.AutomaticSize.Y
	grid.LayoutOrder = -5
	C.Grid(grid, Vector2.new(CARD.X, if KitStyle.V2 then 272 else 200), SP.md) -- (UI v2: room for the picture)
	grid.Parent = window.body
	header.Visible = anyShown
	grid.Visible = anyShown
	offerRemote = Net.event(Net.Names.Offers)
	;(offerRemote :: RemoteEvent).OnClientEvent:Connect(function(kind: unknown, text: unknown)
		if kind == "Refused" and type(text) == "string" then
			Toast.show(text)
		end
	end)
	for index, offer in Shop.OFFERS do
		local card = C.Card({ name = "Offer_" .. offer.key, gap = SP.xs, layoutOrder = index, parent = grid })
		card.root.Visible = offer.id ~= 0 or studio
		if KitStyle.V2 then
			-- (UI v2: a drawn picture for what it gives, and the best value marked in gold.)
			local pic = Icons.make(OFFER_ICONS[offer.key] or "gift", UDim2.fromOffset(52, 52))
			pic.LayoutOrder = -1
			pic.Parent = card.content
			if offer.key == "Everything" then
				card.setFeatured(true)
				C.Pill("BEST VALUE", { role = "premium", layoutOrder = 0, parent = card.content :: Instance })
			end
		end
		C.Text("title", offer.name, { scaled = true, size = UDim2.new(1, 0, 0, 34), layoutOrder = 1, parent = card.content })
		C.Text("body", offer.gives, { wrap = true, size = UDim2.new(1, 0, 0, 56), layoutOrder = 2, parent = card.content })
		local key = offer.key
		local button = C.Button({
			text = if offer.id == 0 then "TEST" elseif offer.kind == "pass" then "BUY" else "...",
			role = "premium",
			size = UDim2.new(1, 0, 0, Theme.Size.buttonH),
			layoutOrder = 3,
			parent = card.content,
			onActivated = function()
				local r = offerRemote
				if r and os.clock() >= offerLockedUntil then
					offerLockedUntil = os.clock() + BUY_LOCK
					refreshOffers()
					task.delay(BUY_LOCK, refreshOffers)
					r:FireServer("Buy", key)
				end
			end,
		})
		offerButtons[key] = button
		if offer.kind == "product" and offer.id ~= 0 then
			RobuxPrice.get(offer.id, function(robux: number?)
				button.setText(if robux then "R$ " .. RobuxPrice.text(robux) else "BUY")
			end)
		end
		player:GetAttributeChangedSignal("Offer_" .. key):Connect(refreshOffers)
	end
	refreshOffers()
end

local function buildPasses(window: any)
	C.SectionHeader("PASSES", "shop", -4, window.body)
	local grid = Instance.new("Frame")
	grid.Name = "Passes"
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.fromScale(1, 0)
	grid.AutomaticSize = Enum.AutomaticSize.Y
	grid.LayoutOrder = -3
	C.Grid(grid, Vector2.new(CARD.X, 268), SP.md)
	grid.Parent = window.body
	for index, pass in Shop.PASSES do
		local card = C.Card({ name = pass.key, featured = index == 1, gap = SP.xs, layoutOrder = index, parent = grid })
		card.root.Visible = pass.id ~= 0 or RunService:IsStudio() -- (phase 0: no "SOON" card)
		local title = C.Text("title", pass.name, { scaled = true, size = UDim2.new(1, 0, 0, 34), layoutOrder = 1, parent = card.content })
		title.TextColor3 = Color3.fromHex(pass.color)
		passBlurbs[pass.key] = C.Text("body", pass.blurb, { wrap = true, size = UDim2.new(1, 0, 0, 40), layoutOrder = 2, parent = card.content })
		local perks = C.Text("caption", "\u{2022} " .. table.concat(pass.perks, "\n\u{2022} "), {
			color = Theme.Palette.textMid,
			wrap = true,
			size = UDim2.new(1, 0, 0, 92),
			layoutOrder = 3,
			parent = card.content,
		})
		perks.TextXAlignment = Enum.TextXAlignment.Left
		local key = pass.key
		-- (V9-0f: GOD MODE's card has TRY 60 s beside BUY, and BUY turns OPEN once it is yours.)
		local buttonParent: Instance = card.content
		local buySize = UDim2.new(1, 0, 0, Theme.Size.buttonH)
		if key == "God" then
			local row = Instance.new("Frame")
			row.Name = "Buttons"
			row.BackgroundTransparency = 1
			row.Size = UDim2.new(1, 0, 0, Theme.Size.buttonH)
			row.LayoutOrder = 4
			local rl = Instance.new("UIListLayout")
			rl.FillDirection = Enum.FillDirection.Horizontal
			rl.Padding = UDim.new(0, 8)
			rl.SortOrder = Enum.SortOrder.LayoutOrder
			rl.Parent = row
			row.Parent = card.content
			buttonParent = row
			buySize = UDim2.new(0.56, -4, 1, 0)
			godTry = C.Button({
				text = "TRY 60 s",
				role = "info",
				size = UDim2.new(0.44, -4, 1, 0),
				layoutOrder = 1,
				parent = row,
				onActivated = function()
					(require(script.Parent:WaitForChild("GodMode")) :: any).tryIt()
				end,
			})
		end
		passButtons[key] = C.Button({
			text = "BUY",
			role = "premium",
			size = buySize,
			layoutOrder = if key == "God" then 2 else 4,
			parent = buttonParent,
			onActivated = function()
				if key == "God" and player:GetAttribute("God") == true then
					Controller.open("God")
					return
				end
				local r = moneyRemote
				if r and os.clock() >= buyLockedUntil then
					-- (One tap is one ask: the button rests while Roblox's purchase window opens.)
					buyLockedUntil = os.clock() + BUY_LOCK
					refreshPasses()
					task.delay(BUY_LOCK, refreshPasses)
					r:FireServer("Buy", key)
				end
			end,
		})
	end
	C.SectionHeader("SERVER EVENTS", "shop", -2, window.body)
	-- The owner's own button: start any event free for everyone (MoneyService checks it is them).
	adminButton = C.Button({
		text = "ADMIN EVENTS",
		role = "danger",
		size = UDim2.new(1, 0, 0, Theme.Size.buttonH),
		layoutOrder = -1, -- (under its SERVER EVENTS header, above the queue line and the events)
		parent = window.body,
		onActivated = function()
			Controller.open(if (Config :: any).ADMIN_V2 then "AdminV2" else "Admin")
		end,
	})
	adminButton.root.Visible = false
	refreshPasses()
	for _, pass in Shop.PASSES do
		player:GetAttributeChangedSignal(pass.key):Connect(refreshPasses)
	end
	-- (V9-0f: the GOD MODE TRY button counts down while the trial runs, and the shop is open.)
	player:GetAttributeChangedSignal("GodTrialUntil"):Connect(refreshPasses)
	task.spawn(function()
		while true do
			task.wait(1)
			if godTry and Controller.isOpen("Events") then
				refreshPasses()
			end
		end
	end)
end

-- One tap on a pack: what the shop's button does (the server opens Roblox's own purchase prompt).
local function buy(eventId: string)
	local entry = buttons[eventId]
	if not entry or entry.locked then
		return
	end
	if not entry.ready then
		if entry.why == "asking" then
			Toast.show("Getting the price from Roblox. One moment!")
		elseif entry.why == "failed" then
			Toast.show("Roblox didn't send the price. Trying again...")
			local event = Events.byId[eventId]
			if event then
				RobuxPrice.forget(event.productId) -- (a tap really asks again)
			end
			local again = entry.ask
			if again then
				again()
			end
		else
			Toast.show("Not on sale yet. Soon!")
		end
		return
	end
	if state.queued >= Events.MAX_QUEUE then
		Toast.show("The event queue is full. Try again in a moment.")
		return
	end
	entry.locked = true
	refreshButtons()
	buyRemote:FireServer(eventId)
	task.delay(PRESS_LOCK, function()
		entry.locked = false
		refreshButtons()
	end)
end

-- When the packs show (LayoutCheck reads this rule too).
function EventShop.packsShown(phone: boolean, afterFirstMinute: boolean, building: boolean, streamer: boolean): boolean
	return not phone and afterFirstMinute and not building and not streamer
end

local function placePacks()
	local gui = packsGui
	if not gui then
		return
	end
	local column = gui:FindFirstChild("Packs") :: Frame?
	if column then
		HudSlots.apply(column, "Packs", HudSlots.context(false, false))
	end
	-- Off a phone (a phone has them in MENU's shop), not in a new player's first minute (as
	-- WEAPONS and SANDBOX), not while building (its tools have that edge) and not while Streamer
	-- Mode's gift guide is there.
	gui.Enabled = not require(script.Parent:WaitForChild("HudGate")).active() and EventShop.packsShown(HudSlots.context(false, false).phone, packsAfterFirstMinute, player:GetAttribute("Building") == true, player:GetAttribute("Streamer") == true)
end

local function buildPacks()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Packs"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- the same frame as the kit (HudSlots)
	local column = Instance.new("Frame")
	column.Name = "Packs"
	column.BackgroundTransparency = 1
	column.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, HudSlots.PACK_GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = column
	local studio = RunService:IsStudio()
	for _, event in Events.list do
		-- Each event's picture (its emoji on its shape, LihFolkUIIcons), as in the shop.
		if not Icons.Fallbacks[event.icon] then
			Icons.Fallbacks[event.icon] = { glyph = if (Config :: any).UI_CLEAN then string.upper(string.match(event.name, "^%S+") or event.name) else event.glyph, shape = "square", color = Color3.fromHex(event.color) } -- (rounded squares, as the HUD's; v4 D2: a word, not an emoji)
		end
	end
	for index = 1, math.min(HudSlots.PACKS, #Events.list) do
		local event = Events.list[index]
		local eventId = event.id
		local card = Instance.new("TextButton")
		card.Name = eventId
		card.Text = ""
		card.Size = UDim2.fromOffset(HudSlots.PACK.X, HudSlots.PACK.Y)
		card.BackgroundColor3 = Theme.Palette.dusk
		card.BackgroundTransparency = 0.12
		card.LayoutOrder = index
		card.Parent = column
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, Theme.Radius.card)
		corner.Parent = card
		local stroke = Instance.new("UIStroke")
		stroke.Color = Theme.Palette.ink
		stroke.Thickness = Theme.Stroke.panel
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = card
		-- Its own colour down the left edge.
		local edge = Instance.new("Frame")
		edge.Name = "Edge"
		edge.BorderSizePixel = 0
		edge.BackgroundColor3 = Color3.fromHex(event.color)
		edge.Position = UDim2.fromOffset(0, 8)
		edge.Size = UDim2.new(0, 3, 1, -16)
		edge.Parent = card
		local icon = Icons.make(event.icon, UDim2.fromOffset(36, 36))
		icon.AnchorPoint = Vector2.new(0, 0.5)
		icon.Position = UDim2.new(0, 10, 0.5, 0)
		icon.Parent = card
		local name = C.Text("small", event.name, {
			name = "Name",
			scaled = true,
			align = Enum.TextXAlignment.Left,
			size = UDim2.new(1, -(50 + 64), 0, 20),
			position = UDim2.new(0, 50, 0.5, 0),
			anchor = Vector2.new(0, 0.5),
			parent = card,
		})
		local nameFit = name:FindFirstChildOfClass("UITextSizeConstraint")
		if nameFit then
			nameFit.MaxTextSize = 15
			nameFit.MinTextSize = 11
		end
		-- The price: Roblox's Robux mark and the real price (from Roblox, never typed in here).
		local pill = Instance.new("Frame")
		pill.Name = "Price"
		pill.AnchorPoint = Vector2.new(1, 0.5)
		pill.Position = UDim2.new(1, -8, 0.5, 0)
		pill.Size = UDim2.fromOffset(56, 28)
		pill.BackgroundColor3 = Theme.Roles.premium.bottom -- (Robux is gold everywhere: the shop, the catalog's BUY)
		pill.Parent = card
		local pillCorner = Instance.new("UICorner")
		pillCorner.CornerRadius = UDim.new(0, 6)
		pillCorner.Parent = pill
		local pillStroke = Instance.new("UIStroke")
		pillStroke.Color = Theme.Palette.ink
		pillStroke.Thickness = 1.5
		pillStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		pillStroke.Parent = pill
		local robux = Icons.make("robux", UDim2.fromOffset(16, 16))
		if robux:IsA("ImageLabel") then
			robux.ImageColor3 = Theme.Palette.ink -- (the kit's mark is pale: tinted dark so it reads, as on BUY)
		end
		robux.AnchorPoint = Vector2.new(0, 0.5)
		robux.Position = UDim2.new(0, 5, 0.5, 0)
		robux.Parent = pill
		local forSale = event.productId ~= 0
		card.Visible = forSale or studio -- (phase 0: no "SOON" card for a product not made yet)
		local price = C.Text("small", if forSale then "..." elseif studio then "TEST" else "SOON", {
			name = "Amount",
			scaled = true,
			size = UDim2.new(1, -25, 1, -6),
			position = UDim2.new(0, 22, 0.5, 0),
			anchor = Vector2.new(0, 0.5),
			parent = pill,
		})
		price.TextColor3 = Theme.Palette.ink
		local priceStroke = price:FindFirstChildOfClass("UIStroke")
		if priceStroke then
			priceStroke.Enabled = false
		end
		local priceFit = price:FindFirstChildOfClass("UITextSizeConstraint")
		if priceFit then
			priceFit.MaxTextSize = 15
			priceFit.MinTextSize = 10
		end
		card.Activated:Connect(function()
			buy(eventId)
		end)
		packs[eventId] = { card = card, price = price }
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	packsGui = gui
	HudSlots.watch(placePacks)
	player:GetAttributeChangedSignal("Building"):Connect(placePacks)
	player:GetAttributeChangedSignal("Streamer"):Connect(placePacks)
	task.spawn(function()
		local Onboarding = require(Client:WaitForChild("OnboardingController")) :: any
		Onboarding.whenFree(function()
			packsAfterFirstMinute = true
			placePacks()
		end)
	end)
end

-- V9-0i (Config.SHOP_V9): the store laid out by Client/ShopV9 (tabs, 3D cards, the detail view, the
-- celebration). Buying goes through the same paths as below; this hands them over as its api.
local ShopV9: any = nil
local function buildShopV9()
	ShopV9 = require(Client:WaitForChild("ShopV9")) :: any
	local window = C.Window({ name = "Events", title = "Shop", theme = "shop", icon = "shop", size = ShopV9.SIZE, scroll = false, bodyLayout = "none" })
	local studio = RunService:IsStudio()
	offerRemote = Net.event(Net.Names.Offers)
	;(offerRemote :: RemoteEvent).OnClientEvent:Connect(function(kind: unknown, text: unknown)
		if kind == "Refused" and type(text) == "string" then
			Toast.show(text)
		elseif kind == "Got" and type(text) == "string" then
			ShopV9.celebrate(text)
		end
	end)
	ShopV9.build(window, {
		buyPass = function(key: string)
			local r = moneyRemote
			if r and os.clock() >= buyLockedUntil then
				buyLockedUntil = os.clock() + BUY_LOCK
				r:FireServer("Buy", key)
			end
		end,
		buyOffer = function(key: string)
			local r = offerRemote
			if r and os.clock() >= offerLockedUntil then
				offerLockedUntil = os.clock() + BUY_LOCK
				r:FireServer("Buy", key)
			end
		end,
		buyEvent = function(eventId: string)
			buy(eventId)
		end,
		eventEntry = function(eventId: string, setText: (string) -> (), setEnabled: (boolean) -> ())
			local event = Events.byId[eventId]
			if not event then
				return
			end
			-- (V9-0i review: an event on two cards, FEATURED and EVENTS: one entry, every card follows it.)
			local existing = buttons[eventId] :: any
			if existing and existing.fans then
				table.insert(existing.fans, { setText = setText, setEnabled = setEnabled })
				setText(existing.shown)
				setEnabled(existing.ready and not existing.locked)
				return
			end
			local forSale = event.productId ~= 0
			local fans = { { setText = setText, setEnabled = setEnabled } }
			local entry: any = nil
			local function allText(text: string)
				entry.shown = text
				for _, f in fans do
					f.setText(text)
				end
			end
			entry = {
				button = { setEnabled = function(on: boolean)
					for _, f in fans do
						f.setEnabled(on)
					end
				end },
				ready = studio and not forSale,
				locked = false,
				why = if forSale then "asking" elseif studio then nil else "soon",
				fans = fans,
				shown = "...",
			}
			buttons[eventId] = entry
			allText(if forSale then "..." elseif studio then "TEST" else "SOON")
			if forSale then
				local function ask()
					if entry.why == "asking" and entry.ask then
						return
					end
					entry.why = "asking"
					allText("...")
					RobuxPrice.get(event.productId, function(robux: number?)
						allText(RobuxPrice.text(robux))
						local p = packs[eventId]
						if p then
							p.price.Text = RobuxPrice.text(robux)
						end
						entry.ready = robux ~= nil
						entry.why = if robux then nil else "failed"
						refreshButtons()
					end)
				end
				ask()
				entry.ask = ask
			end
		end,
		eventsExtras = function(page: Frame)
			queueLabel = C.Text("caption", "", { color = Theme.Palette.textMid, wrap = true, size = UDim2.new(1, 0, 0, 24), layoutOrder = 1, parent = page })
			local showLabel = C.Text("caption", ScheduleUI.line(), { color = Theme.Palette.gold, wrap = true, size = UDim2.new(1, 0, 0, 24), layoutOrder = 2, parent = page })
			task.spawn(function()
				while showLabel.Parent do
					if window.root.Visible then
						showLabel.Text = ScheduleUI.line()
					end
					task.wait(1)
				end
			end)
			adminButton = C.Button({
				text = "ADMIN EVENTS",
				role = "danger",
				size = UDim2.new(1, 0, 0, Theme.Size.buttonH),
				layoutOrder = 3,
				parent = page,
				onActivated = function()
					Controller.open(if (Config :: any).ADMIN_V2 then "AdminV2" else "Admin")
				end,
			})
			adminButton.root.Visible = isOwner
		end,
		tryGod = function()
			(require(script.Parent:WaitForChild("GodMode")) :: any).tryIt()
		end,
		tryItem = function(key: string)
			local r = offerRemote
			if r then
				r:FireServer("Try", key)
			end
		end,
	})
	Controller.register(window)
	Controller.onChanged(function(name: string, open: boolean)
		if name == "Events" and open then
			for _, entry in buttons do
				local again = entry.ask
				if entry.why == "failed" and again then
					again()
				end
			end
		end
	end)
	shopHud = Controller.addHudButton({ window = "Events", label = "Shop", icon = "shop", theme = "shop", layoutOrder = 1 })
	refreshButtons()
end

local function buildShop()
	if (Config :: any).SHOP_V9 then
		buildShopV9()
		return
	end
	local window = C.Window({ name = "Events", title = "Shop", theme = "shop", icon = "shop" })
	-- (V9-0t: "Have a code?" opens the CODES window: codes from the game page.)
	C.Button({
		name = "HaveCode",
		text = "HAVE A CODE?",
		role = "info",
		size = UDim2.new(0, 220, 0, 44),
		layoutOrder = -20,
		parent = window.body,
		onActivated = function()
			Controller.open("Codes")
		end,
	})
	buildOffers(window) -- (release 0.20.0)
	buildPasses(window)
	queueLabel = C.Text("caption", "", {
		color = Theme.Palette.textMid,
		wrap = true,
		size = UDim2.new(1, 0, 0, 24),
		layoutOrder = 0,
		parent = window.body,
	})
	-- The weekly ADMIN SHOW, counted down (round 3, M9: ScheduleUI), in gold.
	local showLabel = C.Text("caption", "", { color = Theme.Palette.gold, wrap = true, size = UDim2.new(1, 0, 0, 24), layoutOrder = 1, parent = window.body })
	task.spawn(function()
		while true do
			if showLabel.Parent and window.root.Visible then
				showLabel.Text = ScheduleUI.line()
			end
			task.wait(1)
		end
	end)
	showLabel.Text = ScheduleUI.line()
	local grid = Instance.new("Frame")
	grid.Name = "Grid"
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.fromScale(1, 0)
	grid.AutomaticSize = Enum.AutomaticSize.Y
	grid.LayoutOrder = 2
	C.Grid(grid, CARD, SP.md)
	grid.Parent = window.body

	local studio = RunService:IsStudio()
	for _, event in Events.list do
		-- Each event's picture (its emoji on its shape, LihFolkUIIcons) until painted art exists.
		if not Icons.Fallbacks[event.icon] then
			Icons.Fallbacks[event.icon] = { glyph = if (Config :: any).UI_CLEAN then string.upper(string.match(event.name, "^%S+") or event.name) else event.glyph, shape = "square", color = Color3.fromHex(event.color) } -- (rounded squares, as the HUD's; v4 D2: a word, not an emoji)
		end
	end
	for index, event in Events.list do
		local card = C.Card({ name = event.id, featured = index == 1, gap = SP.xs, layoutOrder = index, parent = grid })
		local iconSlot = Instance.new("Frame")
		iconSlot.Name = "IconSlot"
		iconSlot.BackgroundTransparency = 1
		iconSlot.Size = UDim2.new(1, 0, 0, 68)
		iconSlot.LayoutOrder = 1
		iconSlot.Parent = card.content
		if index == 1 then
			C.Pill("FAN FAVOURITE", {
				role = "premium",
				anchor = Vector2.new(0.5, 0.5),
				position = UDim2.new(0.5, 0, 0, 2),
				zIndex = 6,
				parent = card.root,
			})
		end
		local icon = Icons.make(event.icon, UDim2.fromScale(1, 1))
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.ZIndex = 2
		icon.Parent = iconSlot
		C.Text("title", event.name, { scaled = true, size = UDim2.new(1, 0, 0, 30), layoutOrder = 2, parent = card.content })
		C.Text("caption", event.blurb, {
			color = Theme.Palette.textMid,
			wrap = true,
			size = UDim2.new(1, 0, 0, 38),
			layoutOrder = 3,
			parent = card.content,
		})
		local forSale = event.productId ~= 0
		card.root.Visible = forSale or studio -- (phase 0: no "SOON" card for a product not made yet)
		local eventId = event.id
		local price = C.CurrencyButton({
			price = if forSale then "..." elseif studio then "TEST" else "SOON",
			currency = "robux",
			size = UDim2.new(1, 0, 0, Theme.Size.buttonH),
			layoutOrder = 4,
			parent = card.content,
			onActivated = function()
				local entry = buttons[eventId]
				if not entry or entry.locked then
					return
				end
				entry.locked = true
				refreshButtons()
				buyRemote:FireServer(eventId)
				task.delay(PRESS_LOCK, function()
					entry.locked = false
					refreshButtons()
				end)
			end,
		})
		local entry: Entry = { button = price.button, ready = studio and not forSale, locked = false, why = if forSale then "asking" elseif studio then nil else "soon" }
		buttons[eventId] = entry
		if forSale then
			-- Never a number typed in here; no price, no button. (Asked again after a failure: on a
			-- tap, and whenever the shop opens.)
			local function ask()
				if entry.why == "asking" and entry.ask then
					return -- (already on its way)
				end
				entry.why = "asking"
				price.setPrice("...")
				local pack = packs[eventId]
				if pack then
					pack.price.Text = "..."
				end
				RobuxPrice.get(event.productId, function(robux: number?)
					price.setPrice(if robux then robux else RobuxPrice.text(nil))
					local p = packs[eventId]
					if p then
						p.price.Text = RobuxPrice.text(robux)
					end
					entry.ready = robux ~= nil
					entry.why = if robux then nil else "failed"
					refreshButtons()
				end)
			end
			ask()
			entry.ask = ask
		end
		if index == 1 then
			window.defaultSelection = price.button.hit
		end
	end
	Controller.register(window)
	-- Opening the shop asks Roblox again for any price it failed to send.
	Controller.onChanged(function(name: string, open: boolean)
		if name == "Events" and open then
			for _, entry in buttons do
				local again = entry.ask
				if entry.why == "failed" and again then
					again()
				end
			end
		end
	end)
	shopHud = Controller.addHudButton({ window = "Events", label = "Shop", icon = "shop", theme = "shop", layoutOrder = 1 })
	refreshButtons()
end

------------------------------------------------------------------------------------------------
-- The banner

local banner: Frame? = nil
local bannerTitle: TextLabel? = nil
local bannerBy: TextLabel? = nil
local bar: any = nil
local shownId: string? = nil
local shownSeconds = -1
local bannerGui: ScreenGui? = nil
local bannerScale: UIScale? = nil

-- V7-5 (Config.BANNER_V7): the event banner as a short premium card. The event's own picture,
-- its name in big type, a quiet "Sent by <name>" line and a thin countdown line; after
-- BANNER_CHIP_AFTER seconds it shrinks into a small chip (picture, name, the same line) so the
-- screen is free for the action. UI v2 tokens, gentle easing, one drop shadow.

local DrawnIcons = require(Shared:WaitForChild("DrawnIcons")) :: any
local V7 = { full = Vector2.new(392, 80), chip = Vector2.new(214, 44) }
local v7card: Frame? = nil
local v7shadow: Frame? = nil
local v7pic: ImageLabel? = nil
local v7title: TextLabel? = nil
local v7by: TextLabel? = nil
local v7fill: Frame? = nil
local v7mode = 0 -- 0 full .. 1 chip (tweened)
local v7modeValue: NumberValue? = nil

local function v7layout()
	local card, pic, title, by = v7card, v7pic, v7title, v7by
	if not (card and pic and title and by) then
		return
	end
	local t = v7mode
	local size = V7.full:Lerp(V7.chip, t)
	local holder = banner
	if holder then
		holder.Size = UDim2.fromOffset(size.X, size.Y)
	end
	card.Size = UDim2.fromOffset(size.X, size.Y)
	if v7shadow then
		v7shadow.Size = card.Size
	end
	local p = 64 + (30 - 64) * t
	pic.Size = UDim2.fromOffset(p, p)
	pic.Position = UDim2.fromOffset(8 - t, (size.Y - 4 - p) / 2)
	local left = pic.Position.X.Offset + p + 10
	by.TextTransparency = math.clamp(t * 2, 0, 1)
	by.Visible = t < 0.5
	by.Position = UDim2.fromOffset(left, 12)
	by.Size = UDim2.new(1, -left - 12, 0, 18)
	local titleH = 30 + (20 - 30) * t
	title.Size = UDim2.new(1, -left - 12, 0, titleH)
	title.Position = UDim2.fromOffset(left, (1 - t) * 31 + t * ((size.Y - 4 - titleH) / 2))
	title.TextSize = titleH
end

local function buildBannerV7()
	local gui = Instance.new("ScreenGui")
	gui.Name = "EventBanner"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 30
	gui.Parent = player:WaitForChild("PlayerGui")
	bannerGui = gui

	local holder = Instance.new("Frame")
	holder.Name = "Banner"
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.new(0.5, 0, 0, 8)
	holder.Size = UDim2.fromOffset(V7.full.X, V7.full.Y)
	holder.BackgroundTransparency = 1
	holder.Visible = false
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	bannerScale = scale
	local function fit()
		-- (As wide as the toast lane allows: it shares the lane between the top corners.)
		local _, laneWidth = HudSlots.toastBox(gui.AbsoluteSize, HudSlots.context(false, false))
		scale.Scale = math.min(1, laneWidth / V7.full.X)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	local radius = UDim.new(0, (Theme.Radius :: any).card or 14)
	local shadowTok = (Theme :: any).Shadow or {}
	local shadow = Instance.new("Frame")
	shadow.Name = "Shadow"
	shadow.Position = UDim2.fromOffset(0, shadowTok.offset or 5)
	shadow.BackgroundColor3 = shadowTok.color or Theme.Palette.ink
	shadow.BackgroundTransparency = shadowTok.transparency or 0.55
	shadow.BorderSizePixel = 0
	local sc = Instance.new("UICorner")
	sc.CornerRadius = radius
	sc.Parent = shadow
	shadow.Parent = holder
	v7shadow = shadow

	local Pa = Theme.Palette :: any
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.BackgroundColor3 = Pa.dusk
	card.BorderSizePixel = 0
	card.ClipsDescendants = true
	local cc = Instance.new("UICorner")
	cc.CornerRadius = radius
	cc.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Color = Pa.accent or Pa.gold
	stroke.Thickness = 1.5
	stroke.Transparency = 0.35
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = card
	card.Parent = holder
	v7card = card

	local pic = Instance.new("ImageLabel")
	pic.Name = "Picture"
	pic.BackgroundColor3 = Pa.duskRaised
	pic.ScaleType = Enum.ScaleType.Crop
	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0, 10)
	pc.Parent = pic
	pic.Parent = card
	v7pic = pic

	local by = Instance.new("TextLabel")
	by.Name = "By"
	by.BackgroundTransparency = 1
	by.FontFace = Theme.Fonts.bodySemi
	by.TextSize = 15
	by.TextColor3 = Pa.textMid or Color3.fromRGB(220, 228, 245)
	by.TextXAlignment = Enum.TextXAlignment.Left
	by.TextTruncate = Enum.TextTruncate.AtEnd
	by.Parent = card
	v7by = by

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.FontFace = Theme.Fonts.display
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.Parent = card
	v7title = title

	-- The countdown: a thin line along the bottom edge, emptying smoothly.
	local track = Instance.new("Frame")
	track.Name = "Countdown"
	track.AnchorPoint = Vector2.new(0, 1)
	track.Position = UDim2.new(0, 0, 1, 0)
	track.Size = UDim2.new(1, 0, 0, 4)
	track.BackgroundColor3 = Pa.ink
	track.BackgroundTransparency = 0.4
	track.BorderSizePixel = 0
	track.Parent = card
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Pa.accent or Pa.gold
	fill.BorderSizePixel = 0
	fill.Parent = track
	v7fill = fill

	local mv = Instance.new("NumberValue")
	mv.Changed:Connect(function(v: number)
		v7mode = v
		v7layout()
	end)
	v7modeValue = mv
	holder.Parent = gui
	banner = holder
	v7layout()
end

-- Where the card sits: the toast lane (HudSlots.toastBox, measured clear of every control on
-- every screen by LayoutCheck), centred, at the lane's top.
local function v7lane(): (number, number)
	local gui = bannerGui
	if not gui then
		return 0, 10
	end
	local centre, _, boxTop = HudSlots.toastBox(gui.AbsoluteSize, HudSlots.context(false, false))
	return centre, boxTop or 10
end

local v7modeTween: Tween? = nil
local v7showToken = 0 -- (each banner showing its own: an old chip timer never shrinks a new one)
local function setModeV7(target: number, seconds: number)
	local mv = v7modeValue
	if not mv then
		return
	end
	-- (One mode tween at a time: a new event never inherits the last one's shrink.)
	if v7modeTween then
		v7modeTween:Cancel()
		v7modeTween = nil
	end
	if seconds <= 0 then
		mv.Value = target
		return
	end
	local tw = TweenService:Create(mv, TweenInfo.new(seconds, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut), { Value = target })
	v7modeTween = tw
	tw:Play()
end

local function showBannerV7()
	local holder = banner
	if not holder then
		return
	end
	local id = state.id
	local event = if id then Events.byId[id] else nil
	if (require(Client:WaitForChild("PhoneQuiet")) :: any).on() then
		event = nil -- (NOW 1.5: no server event card on a phone)
	end
	if not event then
		if shownId then
			shownId = nil
			Toast.hold("EventCard", false)
			local out = TweenService:Create(holder, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.In), {
				Position = UDim2.new(holder.Position.X.Scale, holder.Position.X.Offset, 0, -110),
			})
			out:Play()
			out.Completed:Once(function()
				if not shownId then
					holder.Visible = false
				end
			end)
		end
		return
	end
	if shownId ~= id then
		shownId = id
		shownSeconds = -1
		local by = string.gsub(state.by or "", "^@", "")
		;(v7title :: TextLabel).Text = event.name
		;(v7by :: TextLabel).Text = if by == "" then "A surprise for everyone"
			elseif state.source == "TikTok" then "A gift from " .. by
			else "Sent by " .. by
		;(v7pic :: ImageLabel).Image = DrawnIcons.ASSETS["event_" .. (id :: string)] or ""
		setModeV7(0, 0)
		holder.Visible = true
		holder.AnchorPoint = Vector2.new(0.5, 0)
		local laneX, laneTop = v7lane()
		holder.Position = UDim2.fromOffset(laneX, -110)
		TweenService:Create(holder, TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
			Position = UDim2.fromOffset(laneX, laneTop),
		}):Play()
		-- (Toasts wait while the full card is up; then the chip gives way to each toast.)
		Toast.hold("EventCard", true)
		local camera = Workspace.CurrentCamera
		if camera then
			FxController.localEvent("Event", camera.CFrame.Position, 0, "")
		end
		v7showToken += 1
		local myToken = v7showToken
		task.delay((Config :: any).BANNER_CHIP_AFTER or 3, function()
			if shownId ~= nil and v7showToken == myToken then
				setModeV7(1, 0.5)
				Toast.hold("EventCard", false)
			end
		end)
	end
end

local function tickBannerV7()
	local fill = v7fill
	if not shownId or not fill then
		return
	end
	local event = Events.byId[shownId]
	if not event then
		return
	end
	local left = state.endsAt - Workspace:GetServerTimeNow()
	fill.Size = UDim2.fromScale(math.clamp(left / event.duration, 0, 1), 1)
	-- (The card and chip give way to whatever else has the lane: a toast, the nuke warning, a game
	-- bar, the view card, the first-visit line; they come back after.)
	local card = v7card
	if card then
		local away = Toast.isShowing() or Toast.isHeld("Nuke") or Toast.isHeld("GameBar") or Toast.isHeld("card")
			or Toast.topY() > select(2, v7lane()) + 1 -- (a horde bar or the first-visit line has the lane top)
		card.Visible = not away
		if v7shadow then
			v7shadow.Visible = not away
		end
	end
end

local function buildBanner()
	if (Config :: any).BANNER_V7 then
		return buildBannerV7()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "EventBanner"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 30
	gui.Parent = player:WaitForChild("PlayerGui")
	bannerGui = gui

	local holder = Instance.new("Frame")
	holder.Name = "Banner"
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.new(0.5, 0, 0, 8)
	holder.Size = UDim2.fromOffset(420, 104)
	holder.BackgroundColor3 = Theme.Palette.dusk
	holder.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 18)
	corner.Parent = holder
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.Palette.ink
	stroke.Thickness = 4
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = holder
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, SP.sm)
	pad.PaddingBottom = UDim.new(0, SP.sm)
	pad.PaddingLeft = UDim.new(0, SP.md)
	pad.PaddingRight = UDim.new(0, SP.md)
	pad.Parent = holder
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Padding = UDim.new(0, SP.xs)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = holder
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	bannerScale = scale
	-- Phones: never wider than the screen allows.
	local function fit()
		local width = gui.AbsoluteSize.X
		scale.Scale = math.clamp((width - 24) / 420, 0.6, 1)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	bannerBy = C.Text("small", "", { color = Theme.Palette.gold, size = UDim2.new(1, 0, 0, 22), scaled = true, layoutOrder = 1, parent = holder })
	bannerTitle = C.Text("display", "", { size = UDim2.new(1, 0, 0, 36), scaled = true, layoutOrder = 2, parent = holder })
	bar = C.ProgressBar({ value = 1, role = "premium", size = UDim2.new(1, 0, 0, 18), layoutOrder = 3, parent = holder })
	holder.Parent = gui
	banner = holder
end

local function showBanner()
	if (Config :: any).BANNER_V7 then
		return showBannerV7()
	end
	local holder = banner
	if not holder then
		return
	end
	local id = state.id
	local event = if id then Events.byId[id] else nil
	if not event then
		if shownId then
			-- The event is over: the banner slides back up.
			shownId = nil
			local out = TweenService:Create(holder, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
				Position = UDim2.new(0.5, 0, 0, -120),
			})
			out:Play()
			out.Completed:Once(function()
				if not shownId then
					holder.Visible = false
				end
			end)
		end
		return
	end
	if shownId ~= id then
		shownId = id
		shownSeconds = -1
		;(bannerTitle :: TextLabel).Text = string.upper(event.name) .. "!"
		local by = state.by or "Someone"
		;(bannerBy :: TextLabel).Text = if state.source == "TikTok"
			then string.upper(by) .. " SENT A GIFT"
			else string.upper(by) .. " SENT"
		holder.Visible = true
		-- Pop in from the top.
		holder.Position = UDim2.new(0.5, 0, 0, -120)
		TweenService:Create(holder, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, 0, 0, 8),
		}):Play()
		local camera = Workspace.CurrentCamera
		if camera then
			FxController.localEvent("Event", camera.CFrame.Position, 0, "")
		end
	end
end

local function tickBanner()
	if (Config :: any).BANNER_V7 then
		return tickBannerV7()
	end
	if not shownId or not bar then
		return
	end
	local event = Events.byId[shownId]
	local left = state.endsAt - Workspace:GetServerTimeNow()
	local seconds = math.max(0, math.ceil(left))
	if seconds ~= shownSeconds then
		-- Once a second: the bar steps with the count (no work on the other frames).
		shownSeconds = seconds
		bar.setValue(math.clamp(seconds / event.duration, 0, 1))
		bar.setText(seconds .. "s")
	end
end

-- Where a toast must sit to clear the banner (screen Y), while one is showing.
local function belowBanner(): number
	local gui = bannerGui
	local holder = banner
	if not (gui and holder and shownId and holder.Visible) then
		return 0
	end
	local scale = if bannerScale then bannerScale.Scale else 1
	if (Config :: any).BANNER_V7 then
		return 0 -- (the card shares the toast lane: toasts wait for it, then the chip gives way to them)
	end
	return gui.AbsolutePosition.Y + 8 + 104 * scale + 8
end

-- What's New: the newest entry, once per version (MoneyService asks; GOT IT tells it seen).
local function buildWhatsNew()
	local entry = Shop.WHATS_NEW[1]
	if not entry then
		return
	end
	local window = C.Window({ name = "WhatsNew", title = "What's New", theme = "rebirth", icon = "star", size = Vector2.new(520, 460) })
	C.Text("title", "Version " .. entry.version, { scaled = true, size = UDim2.new(1, 0, 0, 30), layoutOrder = 0, parent = window.body })
	for i, line in entry.lines do
		C.Text("body", "\u{2022} " .. line, { autoY = true, align = Enum.TextXAlignment.Left, layoutOrder = i, parent = window.body })
	end
	local ok = C.Button({
		text = "GOT IT",
		role = "go",
		size = UDim2.new(1, 0, 0, Theme.Size.buttonH),
		layoutOrder = 100,
		parent = window.body,
		onActivated = function()
			Controller.toggle("WhatsNew")
		end,
	})
	window.defaultSelection = ok.hit
	Controller.register(window)
	-- V9-NOW 14 (owner, 21 Nov 2026: "What's New closes by itself after 3 s"): it closes Config.WHATS_NEW_AUTO_CLOSE s
	-- after it opens; a key or a tap outside it closes it sooner; a tap or a scroll inside it stops the clock (they
	-- are reading), then it waits for GOT IT, the X or a tap outside. Still once per version (SeenNew).
	local UserInputService = game:GetService("UserInputService")
	local openToken = 0
	local held = false
	local function inside(at: Vector3): boolean
		local p, s = window.panel.AbsolutePosition, window.panel.AbsoluteSize
		local y = at.Y + game:GetService("GuiService"):GetGuiInset().Y
		return at.X >= p.X and at.X <= p.X + s.X and y >= p.Y and y <= p.Y + s.Y
	end
	local function closeIt()
		if Controller.isOpen("WhatsNew") then
			Controller.close("WhatsNew")
		end
	end
	UserInputService.InputBegan:Connect(function(input)
		if not Controller.isOpen("WhatsNew") then
			return
		end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			if inside(input.Position) then
				held = true
			else
				closeIt()
			end
		elseif t == Enum.UserInputType.Keyboard or string.find(t.Name, "Gamepad", 1, true) then
			if not held then
				task.defer(closeIt) -- (after the key's own handling: the kit's B/Esc may close it already)
			end
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if Controller.isOpen("WhatsNew") and input.UserInputType == Enum.UserInputType.MouseWheel and inside(input.Position) then
			held = true
		end
	end)
	Controller.onChanged(function(name, open)
		if name == "WhatsNew" and open then
			openToken += 1
			held = false
			local mine = openToken
			task.delay((Config :: any).WHATS_NEW_AUTO_CLOSE or 3, function()
				if mine == openToken and not held then
					closeIt()
				end
			end)
		end
		if name == "WhatsNew" and not open and moneyRemote then
			(moneyRemote :: RemoteEvent):FireServer("SeenNew")
		end
	end)
end

-- The owner's admin events: every server event, free, for everyone (checked on the server).
local buildAdmin: () -> ()
-- The admin menu's button: built once, the first time it is allowed; hidden again when admin is
-- taken away (player attribute IsAdmin, Admins on the server).
local adminBuilt = false
local function showAdmin(on: boolean)
	local b = adminButton
	if not b then
		return
	end
	if on and not adminBuilt then
		adminBuilt = true
		buildAdmin()
		if (Config :: any).ADMIN_V2 then
			require(Client:WaitForChild("AdminPanel")).build() -- V6-2: the tabbed menu
		end
	end
	b.root.Visible = on
	if not on and (Controller.isOpen("Admin") or Controller.isOpen("AdminV2")) then
		Controller.closeAll()
	end
end

function buildAdmin()
	local window = C.Window({ name = "Admin", title = "Admin", theme = "settings", icon = "crown", size = Vector2.new(560, 620) })
	-- Round 3, M7: the Christmas theme's switch (AdminService checks it is the owner; kept for every
	-- server): AUTO follows the dates (on until 6 January, then 1 December - 6 January), ON, OFF.
	C.SectionHeader("CHRISTMAS THEME", "settings", -5, window.body)
	-- Three choices side by side, the one in force lit (green); a line says whether it is on now.
	local admin = Net.event(Net.Names.Admin)
	local themeMode = "auto"
	local themeOn = false
	local row = C.Row({ height = Theme.Size.buttonH, gap = Theme.Space.sm, layoutOrder = -4, parent = window.body })
	local layout = row:FindFirstChildOfClass("UIListLayout")
	if layout then
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	end
	local choices: { [string]: any } = {}
	for i, m in { "auto", "on", "off" } do
		choices[m] = C.Button({
			text = string.upper(m),
			role = "neutral",
			size = UDim2.new(1 / 3, -Theme.Space.sm, 0, Theme.Size.buttonH),
			layoutOrder = i,
			parent = row,
			onActivated = function()
				admin:FireServer("Theme", m) -- (the lit one again: kept for every server again)
			end,
		})
	end
	-- Round 4: ALL WEAPONS FOR EVERYONE HERE, while the owner is in this server (AdminService; nothing
	-- is kept: it ends when the owner leaves or taps OFF). Everyone here is told why.
	local PARTY_ORDER = -60 -- (first in the window)
	C.SectionHeader("ALL WEAPONS FOR EVERYONE HERE", "settings", PARTY_ORDER, window.body)
	local partyRow = C.Row({ height = Theme.Size.buttonH, gap = Theme.Space.sm, layoutOrder = PARTY_ORDER + 1, parent = window.body })
	local partyButtons: { [boolean]: any } = {}
	for i, on in { true, false } do
		partyButtons[on] = C.Button({
			text = if on then "ON" else "OFF",
			role = "neutral",
			size = UDim2.new(1 / 2, -Theme.Space.sm, 0, Theme.Size.buttonH),
			layoutOrder = i,
			parent = partyRow,
			onActivated = function()
				admin:FireServer("AllWeapons", on)
			end,
		})
	end
	local partyLabel = C.Text("caption", "", { color = Theme.Palette.textMid, wrap = true, size = UDim2.new(1, 0, 0, 30), layoutOrder = PARTY_ORDER + 2, parent = window.body })
	local function drawParty()
		local on = Workspace:GetAttribute("OwnerParty") == true
		partyButtons[true].setRole(if on then "go" else "neutral")
		partyButtons[false].setRole(if on then "neutral" else "go")
		partyLabel.Text = if on
			then "ON: everyone in this server has every weapon while you are here. Nothing is kept."
			else "Off. ON gives everyone here every weapon while you are in the server, and tells them why."
	end
	Workspace:GetAttributeChangedSignal("OwnerParty"):Connect(drawParty)
	drawParty()
	local nowLabel = C.Text("body", "", { size = UDim2.new(1, 0, 0, 22), layoutOrder = -3, parent = window.body })
	local function drawTheme()
		for m, button in choices do
			button.setRole(if m == themeMode then "go" else "neutral")
		end
		nowLabel.Text = if themeOn then "Christmas is ON here now" else "Christmas is OFF here now"
	end
	-- (What every screen is told, so it is right whatever changed it: these buttons, another server,
	-- or the date.)
	local function readTheme()
		local m = Workspace:GetAttribute("ChristmasMode")
		if m == "auto" or m == "on" or m == "off" then
			themeMode = m
		end
		themeOn = Workspace:GetAttribute("Christmas") == true
		drawTheme()
	end
	Workspace:GetAttributeChangedSignal("ChristmasMode"):Connect(readTheme)
	Workspace:GetAttributeChangedSignal("Christmas"):Connect(readTheme)
	C.Text("caption", "AUTO: on until 6 January, then every year 1 December - 6 January. ON and OFF: always, until you change it.", { color = Theme.Palette.textMid, wrap = true, size = UDim2.new(1, 0, 0, 30), layoutOrder = -2, parent = window.body })
	-- Round 3, M9: the launch. The passes' fun (ULTRA's no-wait, VIP's faster eggs) free for
	-- everyone for a while; MoneyService keeps it for every server.
	C.SectionHeader("LAUNCH: FREE PASSES", "settings", -20, window.body)
	local launchRow = C.Row({ height = Theme.Size.buttonH, gap = Theme.Space.sm, layoutOrder = -19, parent = window.body })
	-- (Like the theme row: OFF is lit while the passes are not free; while they are, the line under
	-- the row says until when, in gold, and a day button sets a new end from now.)
	local launchOff
	for i, days in { 0, 3, 7, 14 } do
		local button = C.Button({
			text = if days == 0 then "OFF" else days .. " DAYS",
			role = "neutral",
			size = UDim2.new(1 / 4, -Theme.Space.sm, 0, Theme.Size.buttonH),
			layoutOrder = i,
			parent = launchRow,
			onActivated = function()
				admin:FireServer("FreePasses", days)
			end,
		})
		if days == 0 then
			launchOff = button
		end
	end
	local launchLabel = C.Text("body", "", { size = UDim2.new(1, 0, 0, 22), layoutOrder = -18, parent = window.body })
	local function drawLaunch()
		local untilAt = Workspace:GetAttribute("PassesFreeUntil")
		local on = type(untilAt) == "number" and untilAt > Workspace:GetServerTimeNow()
		launchLabel.Text = if on
			then "ON: free for everyone until " .. tostring(os.date("%a %d %b %H:%M", untilAt))
			else "Off: the passes are for those who buy them"
		launchLabel.TextColor3 = if on then Color3.fromRGB(255, 205, 70) else Theme.Palette.textHi
		if launchOff then
			launchOff.setRole(if on then "neutral" else "go")
		end
	end
	Workspace:GetAttributeChangedSignal("PassesFreeUntil"):Connect(drawLaunch)
	drawLaunch()
	-- (A launch that runs out on its own changes no attribute: the row looks again every few seconds
	-- while the window is open.)
	task.spawn(function()
		while window.root.Parent do
			task.wait(5)
			if window.root.Visible then
				drawLaunch()
			end
		end
	end)
	-- Round 3, M8: TROLL A PLAYER. Pick someone here, then what happens to them (AdminService checks
	-- it is the owner and runs it; everything wears off and never touches their things).
	local TROLL_ORDER = -40 -- (first in the window: above the theme and the free events)
	C.SectionHeader("TROLL A PLAYER", "settings", TROLL_ORDER, window.body)
	C.Text("caption", "Pick a player, then what happens. All of it wears off by itself and never touches their stuff.", { color = Theme.Palette.textMid, wrap = true, size = UDim2.new(1, 0, 0, 24), layoutOrder = TROLL_ORDER + 1, parent = window.body })
	local function gridFrame(name: string, order: number, cellH: number): Frame
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.BackgroundTransparency = 1
		frame.Size = UDim2.fromScale(1, 0)
		frame.AutomaticSize = Enum.AutomaticSize.Y
		frame.LayoutOrder = order
		frame.Parent = window.body
		local layout = C.Grid(frame, Vector2.new(100, cellH), Theme.Space.sm)
		layout.CellSize = UDim2.new(0.5, -Theme.Space.sm, 0, cellH) -- (two a row at any window width)
		return frame
	end
	-- The players: two a row, at most PLAYER_ROWS rows tall (more scroll inside), so the actions
	-- stay in view under them however full the server is.
	local PLAYER_ROWS, PLAYER_H = 2, 48
	local playersFrame = Instance.new("ScrollingFrame")
	playersFrame.Name = "TrollPlayers"
	playersFrame.BackgroundTransparency = 1
	playersFrame.BorderSizePixel = 0
	playersFrame.Size = UDim2.new(1, 0, 0, PLAYER_H)
	playersFrame.CanvasSize = UDim2.new()
	playersFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	playersFrame.ScrollingDirection = Enum.ScrollingDirection.Y
	playersFrame.ScrollBarThickness = 6
	playersFrame.LayoutOrder = TROLL_ORDER + 2
	playersFrame.Parent = window.body
	local playerLayout = C.Grid(playersFrame, Vector2.new(100, PLAYER_H), Theme.Space.sm)
	playerLayout.CellSize = UDim2.new(0.5, -Theme.Space.sm - 4, 0, PLAYER_H)
	local actionsFrame = gridFrame("TrollActions", TROLL_ORDER + 3, Theme.Size.buttonH)
	local logLabel = C.Text("caption", "", { color = Theme.Palette.textMid, wrap = true, size = UDim2.new(1, 0, 0, 0), layoutOrder = TROLL_ORDER + 4, parent = window.body })
	logLabel.AutomaticSize = Enum.AutomaticSize.Y
	local target: number? = nil
	local playerButtons: { [number]: any } = {}
	local actionButtons: { any } = {}
	local function drawTargets()
		for id, button in playerButtons do
			button.setRole(if id == target then "go" else "neutral")
		end
		for _, button in actionButtons do
			button.setRole(if target then "danger" else "neutral")
		end
	end
	local TROLLS = {
		{ id = "Ragdoll", name = "RAGDOLL" }, { id = "Fling", name = "FLING" },
		{ id = "Freeze", name = "FREEZE 5S" }, { id = "Spin", name = "SPIN" },
		{ id = "Small", name = "TINY" }, { id = "Giant", name = "GIANT" },
		{ id = "Launch", name = "SKY LAUNCH" }, { id = "Rain", name = "DUMMY RAIN" },
		{ id = "Chase", name = "NPC CHASE" }, { id = "Present", name = "PRESENT" },
	}
	for i, t in TROLLS do
		actionButtons[i] = C.Button({
			text = t.name,
			role = "neutral",
			size = UDim2.fromOffset(100, Theme.Size.buttonH),
			layoutOrder = i,
			parent = actionsFrame,
			onActivated = function()
				if target then
					admin:FireServer("Troll", { target = target, action = t.id })
				else
					Toast.show("Pick a player first")
				end
			end,
		})
	end
	-- SPECTATE (10 Nov 2026): the camera follows the picked player (Spectate; NEXT and STOP on its
	-- bar). The window closes so the view is clear.
	C.Button({
		text = "\u{1F441} SPECTATE",
		role = "go",
		size = UDim2.fromOffset(100, Theme.Size.buttonH),
		layoutOrder = #TROLLS + 1,
		parent = actionsFrame,
		onActivated = function()
			local who = if target then Players:GetPlayerByUserId(target) else nil
			if who then
				Controller.closeAll()
				require(script.Parent:WaitForChild("Spectate")).watch(who)
			else
				Toast.show("Pick a player first")
			end
		end,
	})
	local function drawPlayers(list: { any })
		local seen: { [number]: boolean } = {}
		for i, entry in list do
			local id = tonumber(entry.id)
			if id and type(entry.name) == "string" then
				seen[id] = true
				local button = playerButtons[id]
				if not button then
					local userId = id
					-- (The name the game shows, and the user name when it differs: two players with
					-- the same display name are never one button.)
					local user = if type(entry.user) == "string" and entry.user ~= entry.name then " (@" .. entry.user .. ")" else ""
					button = C.Button({
						text = entry.name .. user,
						role = "neutral",
						size = UDim2.fromOffset(100, 48),
						parent = playersFrame,
						onActivated = function()
							target = if target == userId then nil else userId
							drawTargets()
						end,
					})
					playerButtons[id] = button
				end
				button.root.LayoutOrder = i
			end
		end
		for id, button in playerButtons do
			if not seen[id] then
				button.root:Destroy()
				playerButtons[id] = nil
				if target == id then
					target = nil
				end
			end
		end
		local count = 0
		for _ in playerButtons do
			count += 1
		end
		local rows = math.clamp(math.ceil(count / 2), 1, PLAYER_ROWS)
		playersFrame.Size = UDim2.new(1, 0, 0, rows * PLAYER_H + (rows - 1) * Theme.Space.sm)
		drawTargets()
	end
	admin.OnClientEvent:Connect(function(kind: unknown, data: unknown)
		if kind == "Notice" and type(data) == "string" then
			Toast.show(data, Color3.fromRGB(255, 110, 110))
		elseif kind == "State" and type(data) == "table" then
			local d = data :: any
			if type(d.players) == "table" then
				drawPlayers(d.players)
			end
			if type(d.log) == "table" then
				local shown = {}
				for i, line in d.log do
					if type(line) == "string" then
						table.insert(shown, line)
					end
				end
				logLabel.Text = if #shown > 0 then "RECENT: " .. table.concat(shown, "  ·  ") else ""
			end
		end
	end)
	admin:FireServer("Hello")
	readTheme()
	C.SectionHeader("FREE EVENTS", "settings", -1, window.body)
	C.Text("caption", "Starts the event for everyone in this server, free. Owner only.", { color = Theme.Palette.textMid, wrap = true, size = UDim2.new(1, 0, 0, 24), layoutOrder = 0, parent = window.body })
	for index, event in Events.list do
		local id = event.id
		C.Button({
			text = string.upper(event.name),
			role = "danger",
			size = UDim2.new(1, 0, 0, Theme.Size.buttonH),
			layoutOrder = index,
			parent = window.body,
			onActivated = function()
				if moneyRemote then
					(moneyRemote :: RemoteEvent):FireServer("Admin", id)
				end
			end,
		})
	end
	Controller.register(window)
end

function EventShop.start()
	buyRemote = Net.event(Net.Names.EventBuy)
	Controller.start()
	buildPacks()
	buildShop()
	buildBanner()
	buildWhatsNew()
	moneyRemote = Net.event(Net.Names.Money)
	local money = moneyRemote :: RemoteEvent
	money.OnClientEvent:Connect(function(kind: unknown, data: unknown)
		local d = if type(data) == "table" then data :: any else {}
		if kind == "Hello" then
			-- (21 Nov: the owner and the admins the owner made; the server checks every action.)
			isOwner = d.owner == true or d.admin == true
			showAdmin(isOwner)
			if not adminWatch then
				-- (Made admin, or no longer, while here: the button follows at once.)
				local lp = Players.LocalPlayer
				adminWatch = lp:GetAttributeChangedSignal("IsAdmin"):Connect(function()
					isOwner = lp:GetAttribute("IsAdmin") == true
					showAdmin(isOwner)
				end)
			end
		elseif kind == "Owned" then
			local pass = Shop.byKey[tostring(d.key)]
			-- (V9-0i: the SHOP's card bursts and says YOURS!; otherwise the thank-you line. Never both.)
			if not (ShopV9 and ShopV9.celebrate(tostring(d.key))) then
				Toast.show(string.format("%s is yours! Thank you!", if pass then pass.name else "It"), Color3.fromRGB(255, 210, 74))
			end
			refreshPasses()
		elseif kind == "Free" then
			freeEnds = tonumber(d.ends) or (Workspace:GetServerTimeNow() + (tonumber(d.seconds) or 180))
			local seconds = tonumber(d.seconds) or 180
			Toast.show(if d.fresh == false
				then string.format("Free ULTRA carries on: %d:%02d left!", seconds // 60, seconds % 60)
				else string.format("5 MINUTES GIFT: FREE ULTRA for %d minutes! No waiting: spam away!", math.floor(seconds / 60)), Color3.fromRGB(255, 160, 60))
		elseif kind == "FreeOver" then
			freeEnds = 0
			Notify.say("info", "Your free ULTRA is over. Get it to keep the speed!", Color3.fromRGB(255, 160, 60))
		elseif kind == "Notice" and type(d.text) == "string" then
			Toast.show(d.text)
		elseif kind == "WhatsNew" and (require(Client:WaitForChild("PhoneQuiet")) :: any).on() then
			-- (NOW 1.5: What's New never opens by itself on a phone; it is in MENU.)
		elseif kind == "WhatsNew" then
			-- (V6-1: What's New waits its turn like every big pop-up.)
			task.spawn(function()
				-- (It waits its turn, and again while another window is up: never dropped.)
				while true do
					Notify.waitBig("WhatsNew")
					if Controller.isOpen("WhatsNew") then
						Notify.releaseBig("WhatsNew")
						break
					end
					if Controller.getCurrent() == nil then
						Controller.open("WhatsNew")
						break
					end
					Notify.releaseBig("WhatsNew")
					task.wait(2)
				end
			end)
		elseif kind == "Admin" then
			Toast.show(string.format(if d.queued then "ADMIN ABUSE! %s queued %s for everyone!" else "ADMIN ABUSE! %s started %s for everyone!", tostring(d.by), tostring(d.event)), Color3.fromRGB(255, 110, 110), belowBanner)
		elseif kind == "Refused" and type(d.text) == "string" then
			Toast.show(d.text)
		end
	end)
	money:FireServer("Hello")
	-- Free ULTRA's clock: on the Shop launcher (MENU on a phone) and on the ULTRA card, once a
	-- second while it runs, so everyone sees how much is left of what the pass would keep.
	local shown = -1
	if (Config :: any).COUNTDOWN_SEEN then
		pcall(function()
			Controller.onChanged(function(name: string, isOpen: boolean)
				if isOpen and name == "Events" and freeEnds > Workspace:GetServerTimeNow() then
					shopClockSeen = true
					shown = -1 -- (redraw now)
				end
			end)
		end)
	end
	RunService.Heartbeat:Connect(function()
		local left = if freeEnds > 0 and player:GetAttribute("Ultra") ~= true then math.max(0, math.ceil(freeEnds - Workspace:GetServerTimeNow())) else 0
		if left == shown then
			return
		end
		shown = left
		local clock = string.format("%d:%02d", left // 60, left % 60)
		-- (A gold pill on the launcher: the launcher keeps its name, the clock reads at 15 px.)
		-- (COUNTDOWN_SEEN, owner 28 Nov: once the shop was opened while this clock runs, the pill goes away for good this
		-- countdown; the card inside still shows it)
		if shopHud then
			shopHud.setTag(if left > 0 and not shopClockSeen then clock else nil)
		end
		local blurb = passBlurbs.Ultra
		local launchUntil = Workspace:GetAttribute("PassesFreeUntil")
		local launch = type(launchUntil) == "number" and launchUntil > Workspace:GetServerTimeNow()
		if blurb then
			blurb.Text = if launch then "FREE for everyone until " .. tostring(os.date("%a %d %b", launchUntil)) .. "! Keep it:"
				elseif left > 0 then "FREE for " .. clock .. " more! Keep it:"
				else Shop.byKey.Ultra.blurb
		end
	end)
	Net.event(Net.Names.EventState).OnClientEvent:Connect(function(incoming: unknown)
		if type(incoming) ~= "table" then
			return
		end
		local s = incoming :: { [string]: any }
		state = {
			id = if type(s.id) == "string" then s.id else nil,
			by = if type(s.by) == "string" then s.by else nil,
			source = if type(s.source) == "string" then s.source else nil,
			endsAt = if type(s.endsAt) == "number" then s.endsAt else 0,
			queued = if type(s.queued) == "number" then s.queued else 0,
		}
		refreshButtons()
		showBanner()
	end)
	-- What happened to your own event: queued, next, or the queue was full.
	Net.event(Net.Names.EventNotice).OnClientEvent:Connect(function(text: unknown, kind: unknown)
		if type(text) == "string" then
			Toast.show(text, if kind == "warn" then WARN else nil, belowBanner)
		end
		-- (V9-0i: "bought:<id>", an event this player just paid for: its card bursts.)
		local bought = if type(kind) == "string" then string.match(kind, "^bought:(.+)$") else nil
		if bought and ShopV9 then
			ShopV9.celebrate(bought)
		end
	end)
	RunService.Heartbeat:Connect(tickBanner)
end

return EventShop
