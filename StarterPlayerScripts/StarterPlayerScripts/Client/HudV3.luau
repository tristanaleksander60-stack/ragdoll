--!strict
-- LOOK_V3 (19 Nov 2026, the owner: the HUD of the big ragdoll games, "down to the smallest
-- detail"). One quiet style for every piece: dark glass squares with a white picture and one word.
--   left, bottom:   SHOP, WEAPONS, LAB (big squares, stacked)
--   right, top:     MAPS and MENU (two squares side by side)
--   bottom left:    the keys as plain chips ("F Ragdoll  X Revive  Z Slow-mo  V View"), with a keyboard
--   top bar right:  a gift (REWARDS) and the "Next: <weapon> 2/3" pill with a thin bar
-- The old pieces step aside while it is on (HudPlus's big WEAPONS, deal and sandbox column, the
-- level badge, the chaos meter, the event packs, the kit's launcher column, and RAGDOLL off a touch
-- screen): they ask HudV3.active(). A phone keeps the round 5 HUD (its touch buttons are measured
-- by LayoutCheck); the windows are the same everywhere.
-- The LAB window (new) holds the sandbox controls the column had: slow-mo, first person, revive
-- all, reset, build mode and the lab view.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Client = script.Parent
local HudGate = require(Client:WaitForChild("HudGate"))
local HudPlus = require(Client:WaitForChild("HudPlus"))
local ViewMode = require(Client:WaitForChild("ViewMode"))

local KitStyle = require(Client:WaitForChild("KitStyle"))
local PREMIUM = (Config :: any).UI_PREMIUM == true
local ORANGE = Color3.fromRGB(255, 122, 47)

local HudV3 = {}

HudV3.CARD = Vector2.new(84, 84) -- px at a 1080 px tall screen
HudV3.GAP = 6
HudV3.giftHook = nil :: (() -> boolean)? -- (AUDIT 27 Nov 2: Client/AdventCalendar; true = it took the tap)
HudV3.openRewards = nil :: (() -> ())?
HudV3.MARGIN = 12
HudV3.GLASS = Color3.fromRGB(18, 18, 22)
HudV3.GLASS_ALPHA = 0.22
HudV3.CHIPS_H = 44
HudV3.DOCK = 6 -- px of the nav dock round its squares (24 Nov 2026 layout)
-- (UI audit 21 Nov 2026: Shop and Lab only; WEAPONS is the bar's own slab, one button, not two.)
-- (SOLO_BUTTON, owner 29 Nov: "no singleplayer portal in multiplayer; a singleplayer button there instead": on the multiplayer
-- place a SOLO square sits under ONLINE and takes you to a server of your own.)
local SOLO_HERE = (Config :: any).SOLO_BUTTON == true and ((Config :: any).MULTI_PLACE or 0) ~= 0 and (game.PlaceId == (Config :: any).MULTI_PLACE
	or ((Config :: any).OPEN_LAB == true and game.PlaceId == (Config :: any).START_PLACE and game.PrivateServerId == "")) -- (OPEN_LAB: the start place is shared too)
local LEFT_N = #require(script.Parent:WaitForChild("HudV3Layout")).LEFT + (if (Config :: any).MP_ICON then 1 else 0) + (if SOLO_HERE then 1 else 0) -- (F11: the Multiplayer square is in the same dock)

local player = Players.LocalPlayer

-- On for this screen now: LOOK_V3 and not a phone (HudGate).
HudV3.active = HudGate.active

local gui: ScreenGui? = nil
local topGui: ScreenGui? = nil
local scaleObj: UIScale? = nil
local nextLabel: TextLabel? = nil
local upright = false -- (an upright phone's short Next pill)
local nextCount: TextLabel? = nil
local nextFill: Frame? = nil
local chips: Frame? = nil
-- Audit area 1: the first-visit flow (FirstVisit) holds parts back until it reveals them.
local leftCol: Frame? = nil
local rightCol: Frame? = nil
local leftList: UIListLayout? = nil -- (V8-0.9: a row on touch, a column off it)
-- (V9-0f: the GOD square only for an owner of the pass or during the trial: GodMode.launcherShown.)
local function godShown(): boolean
	local ok, shown = pcall(function()
		return (require(script.Parent:WaitForChild("GodMode")) :: any).launcherShown()
	end)
	return ok and shown == true
end
local held: { [string]: boolean } = {}
function HudV3.hold(name: string, on: boolean)
	held[name] = if on then true else nil
end

local function corner(parent: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = parent
end

-- UI_3D: a square that lifts towards the pointer and sinks when pressed (a 3 px drop, its shadow
-- shrinks), springing back. Only position and a shadow: cheap on every device.
local function depth(button: GuiButton, shadow: Frame)
	-- lihfolk-ignore: findfirstchild-chain (cast only; nil-checked on the next line)
	local face = button:FindFirstChild("Face") :: Frame?
	if not face then
		return
	end
	local info = TweenInfo.new(0.12, Enum.EasingStyle.Quad)
	local function to(y: number, s: number)
		TweenService:Create(face, info, { Position = UDim2.fromOffset(0, y) }):Play()
		TweenService:Create(shadow, info, { BackgroundTransparency = s }):Play()
	end
	button.MouseEnter:Connect(function()
		to(-2, 0.55)
	end)
	button.MouseLeave:Connect(function()
		to(0, 0.7)
	end)
	button.MouseButton1Down:Connect(function()
		to(3, 0.9)
	end)
	button.MouseButton1Up:Connect(function()
		to(-2, 0.55)
	end)
end

-- (UI audit 21 Nov 2026: a square tapped while a window is open switches to its window in one tap;
-- the kit's dimmer used to eat that tap and only close. LihFolkUIController.passThrough asks here.)
local tapActions: { [GuiObject]: () -> () } = {}
local tapWindows: { [GuiObject]: string } = {} -- (the window a square opens: a tap on the open one only closes)
local CARD_WINDOWS: { [string]: string } = { Shop = "Events", God = "God", Lab = "Lab", Maps = "Maps", Menu = "Menu" }

-- (WEAPON_WIGGLE, owner 28 Nov: "make WEAPONS wiggle when you unlock a new weapon, on the phone and all": the Weapons
-- square swings side to side in short bursts until it is opened, at most 20 s)
local weaponsCardRef: GuiObject? = nil
local weaponsWiggleUntil = 0
local function wiggleWeapons()
	if not (Config :: any).WEAPON_WIGGLE then
		return
	end
	local first = os.clock() >= weaponsWiggleUntil
	weaponsWiggleUntil = os.clock() + 20
	if not first then
		return
	end
	task.spawn(function()
		while os.clock() < weaponsWiggleUntil do
			local b = weaponsCardRef
			if not (b and b.Parent) then
				break
			end
			for _, a in { 14, -12, 9, -6, 3, 0 } do
				TweenService:Create(b, TweenInfo.new(0.09, Enum.EasingStyle.Sine), { Rotation = a }):Play()
				task.wait(0.09)
			end
			task.wait(1.6)
		end
		local b = weaponsCardRef
		if b then
			b.Rotation = 0
		end
	end)
end

local function card(name: string, word: string, icon: string, parent: Instance, onActivated: () -> ()): TextButton
	local Icons = require(ReplicatedStorage:WaitForChild("LihFolkUI"):WaitForChild("LihFolkUIIcons"))
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = ""
	b.AutoButtonColor = false
	b.BackgroundTransparency = 1
	b.Size = UDim2.fromOffset(HudV3.CARD.X, HudV3.CARD.Y)
	local shadow = Instance.new("Frame")
	shadow.Name = "Shadow"
	shadow.Size = UDim2.fromScale(1, 1)
	shadow.Position = UDim2.fromOffset(0, 4)
	shadow.BackgroundColor3 = Color3.new(0, 0, 0)
	shadow.BackgroundTransparency = 0.7
	shadow.BorderSizePixel = 0
	corner(shadow, 8)
	shadow.Parent = b
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.Size = UDim2.fromScale(1, 1)
	face.BackgroundColor3 = HudV3.GLASS
	face.BackgroundTransparency = HudV3.GLASS_ALPHA
	face.BorderSizePixel = 0
	corner(face, 8)
	face.Parent = b
	if KitStyle.glass(face, 10) then
		-- (24 Nov 2026 layout: the squares share one dock; a square lights up only under the pointer.)
		face.BackgroundTransparency = 1
		shadow.Visible = false
		KitStyle.hoverEdge(b, face:FindFirstChildOfClass("UIStroke"))
		b.MouseEnter:Connect(function()
			face.BackgroundTransparency = 0.5
		end)
		b.MouseLeave:Connect(function()
			face.BackgroundTransparency = 1
		end)
	end
	local shadowRound = shadow:FindFirstChildOfClass("UICorner")
	if PREMIUM and shadowRound then
		shadowRound.CornerRadius = UDim.new(0, 14)
	end
	local pic = Icons.make(icon, UDim2.fromOffset(42, 42), Color3.new(1, 1, 1))
	pic.AnchorPoint = Vector2.new(0.5, 0)
	pic.Position = UDim2.new(0.5, 0, 0, 12)
	pic.Parent = face
	local label = Instance.new("TextLabel")
	label.Name = "Word"
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, 0, 1, -6)
	label.Size = UDim2.new(1, -4, 0, 22)
	label.Font = Enum.Font.BuilderSansBold
	label.TextSize = 19
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = word
	label.Parent = face
	if Config.UI_3D then
		depth(b, shadow)
	end
	b.Activated:Connect(onActivated)
	tapActions[b] = onActivated
	tapWindows[b] = CARD_WINDOWS[name]
	b.Parent = parent
	return b
end

local function chip(parent: Instance, key: string, word: string, order: number, icon: string?)
	local f = Instance.new("Frame")
	f.Name = "Chip_" .. word
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromOffset(0, 40)
	f.AutomaticSize = Enum.AutomaticSize.X
	f.LayoutOrder = order
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 8)
	list.Parent = f
	local k = Instance.new("TextLabel")
	k.Name = "Key"
	k.Size = UDim2.fromOffset(36, 36)
	k.BackgroundColor3 = Color3.fromRGB(40, 40, 46)
	k.BackgroundTransparency = 0.1
	k.Font = Enum.Font.BuilderSansBold
	k.TextSize = 22
	k.TextColor3 = Color3.new(1, 1, 1)
	k.Text = key
	corner(k, 6)
	k.Parent = f
	-- (21 Nov 2026, Config.ICON_SIGNS: the key and a drawn picture of what it does, no word.)
	if icon and (Config :: any).ICON_SIGNS then
		local Icons = require(ReplicatedStorage:WaitForChild("LihFolkUI"):WaitForChild("LihFolkUIIcons")) :: any
		if Icons.has(icon) then
			local pic = Icons.make(icon, UDim2.fromOffset(38, 38))
			pic.Name = "Picture"
			pic.Parent = f
			f.Parent = parent
			return
		end
	end
	local w = Instance.new("TextLabel")
	w.Name = "Word"
	w.BackgroundTransparency = 1
	w.Size = UDim2.fromOffset(0, 36)
	w.AutomaticSize = Enum.AutomaticSize.X
	w.Font = Enum.Font.BuilderSansBold
	w.TextSize = 26
	w.TextColor3 = Color3.new(1, 1, 1)
	w.Text = word
	w.Parent = f
	f.Parent = parent
end

local function keyOf(id: string): string?
	local Keybinds = require(Shared:WaitForChild("Keybinds"))
	local badge = Keybinds.badgeOf(id)
	return if badge ~= "" then badge else nil
end

local function drawChips()
	local c = chips
	if not c then
		return
	end
	for _, child in c:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local order = 0
	-- (UI audit 21 Nov 2026: Lab view joins the keys; its top-right button only shows as WALK, the way
	-- back, so the PC top right is the gift and the next weapon.)
	-- (22 Nov 2026, owner: the eye chip is first person, V; lab view keeps its C key without a chip.)
	-- Three keys only: 1st person and revive all are in the LAB window and KEYS; five chips ran
	-- into the help line on a small window.
-- (F13, owner 26 Nov 2026: the time-dial chip becomes REVIVE ALL, a heart, that wakes every knocked-out ragdoll in
	-- your lab; a click on it does it too. F21: an X-RAY chip on its key (Keybinds XRay, I), lit while X-ray is on.)
	local cfg = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
	local reviveChip = cfg.REVIVE_CHIP == true
	local rows = { { "Ragdoll", "Ragdoll", "hud_ragdoll" }, { "FirstPerson", "1st person", "eye" } }
	if cfg.XRAY_CHIP then
		table.insert(rows, { "XRay", "X-ray", nil })
	end
	table.insert(rows, if reviveChip then { "ReviveAll", "Revive all", "heart" } else { "SlowMo", if cfg.TIME_DIAL then "Time" else "Slow-mo", "hud_slowmo" })
	for _, pair in rows do
		local key = keyOf(pair[1])
		if key then
			order += 1
			chip(c, key, pair[2], order, pair[3])
		end
	end
	-- (F20: the click area sits on the fixed-size key square, never a scale-sized child of the auto-sized row: that
	-- stretched the whole row across the screen.)
	local function tappable(name: string, act: () -> ())
		local row = c:FindFirstChild(name)
		local k = row and row:FindFirstChild("Key")
		if k and k:IsA("GuiObject") then
			local tap = Instance.new("TextButton")
			tap.Name = "Tap"
			tap.Text = ""
			tap.BackgroundTransparency = 1
			tap.Size = UDim2.fromScale(1, 1)
			tap.ZIndex = 10
			tap.Parent = k
			tap.Activated:Connect(function()
				pcall(act)
			end)
		end
	end
	if reviveChip then
		tappable("Chip_Revive all", function()
			(require(script.Parent:WaitForChild("HudPlus")) :: any).sandbox("Revive")
		end)
	end
	if cfg.XRAY_CHIP then
		tappable("Chip_X-ray", function()
			(require(script.Parent:WaitForChild("XRayToggle")) :: any).toggle()
		end)
		local row = c:FindFirstChild("Chip_X-ray")
		local k = row and row:FindFirstChild("Key")
		if k and k:IsA("GuiObject") then
			local base = k.BackgroundColor3
			local function lit()
				k.BackgroundColor3 = if Players.LocalPlayer:GetAttribute("XRayOn") == true then Color3.fromRGB(70, 150, 255) else base
			end
			Players.LocalPlayer:GetAttributeChangedSignal("XRayOn"):Connect(lit)
			lit()
		end
	end
end

-- The top bar's pill: "Next: <weapon>   2/3" and a thin bar under it.
local function buildTop(onRewards: () -> ())
	local Icons = require(ReplicatedStorage:WaitForChild("LihFolkUI"):WaitForChild("LihFolkUIIcons"))
	local g = Instance.new("ScreenGui")
	g.Name = "HudV3Top"
	g.ResetOnSpawn = false
	g.ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets
	g.DisplayOrder = 6
	local row = Instance.new("Frame")
	row.Name = "Row"
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(1, 0.5)
	row.Position = UDim2.new(1, -8, 0.5, 0)
	row.Size = UDim2.fromOffset(260, 44)
	row.Parent = g
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 8)
	list.Parent = row
	local gift = Instance.new("ImageButton")
	gift.Name = "Gift"
	gift.LayoutOrder = 1
	gift.Size = UDim2.fromOffset(44, 44)
	gift.BackgroundColor3 = HudV3.GLASS
	gift.BackgroundTransparency = 0.1
	gift.AutoButtonColor = true
	corner(gift, 22)
	KitStyle.hoverEdge(gift, KitStyle.glass(gift, 22))
	local gp = Icons.make(if Icons.has("present") then "present" else "gift", UDim2.fromOffset(28, 28), Color3.new(1, 1, 1))
	gp.AnchorPoint = Vector2.new(0.5, 0.5)
	gp.Position = UDim2.fromScale(0.5, 0.5)
	gp.Parent = gift
	-- (V8-0.9: the play-gift clock lives here under HudV3, where the WEAPONS tile that carried it is
	-- hidden; GiftClock writes it. Hidden while there is no clock.)
	local clock = Instance.new("TextLabel")
	clock.Name = "Clock"
	clock.AnchorPoint = Vector2.new(0.5, 0)
	clock.Position = UDim2.new(0.5, 0, 1, -8)
	clock.Size = UDim2.fromOffset(64, 20) -- (AUDIT 25: 15 px text on phones)
	clock.BackgroundColor3 = Color3.fromRGB(255, 200, 60)
	clock.TextColor3 = Color3.fromRGB(40, 28, 6)
	clock.Font = if PREMIUM then Enum.Font.BuilderSansExtraBold else Enum.Font.GothamBlack
	clock.TextSize = 15
	clock.Text = ""
	clock.Visible = false
	corner(clock, 8)
	clock.Parent = gift
	-- (V11 A1, owner: "a ! on the gift to claim eggs"): with an egg waiting the gift wears a red "!" and a tap opens
	-- the egg; otherwise it opens Rewards. Its counter (IconCount "Rewards") is what waits there.
	-- (24 Nov 2026, owner: the gift always opens Rewards; RewardsUI then opens a waiting egg over it.)
	local function onGift()
		-- (AUDIT 27 Nov 2: in December a waiting advent door opens the calendar first: Client/AdventCalendar)
		local hook = HudV3.giftHook
		if hook and hook() then
			return
		end
		onRewards()
	end
	HudV3.openRewards = onRewards
	local giftCount = require(script.Parent:WaitForChild("IconCount")) :: any
	giftCount.attach("Rewards", gift)
	gift.Activated:Connect(onGift)
	-- (23 Nov 2026, owner: a key for the gift: Keybinds "Rewards", J; RewardsUI calls this. Its chip, on a keyboard only.)
	HudV3.onGift = onGift
	local giftKey = Instance.new("TextLabel")
	giftKey.Name = "Key"
	giftKey.AnchorPoint = Vector2.new(0.5, 0.5)
	giftKey.Position = UDim2.new(0, 4, 0, 4)
	giftKey.Size = UDim2.fromOffset(18, 18)
	giftKey.BackgroundColor3 = Color3.fromRGB(12, 13, 17)
	giftKey.BackgroundTransparency = 0.1
	giftKey.TextColor3 = Color3.new(1, 1, 1)
	giftKey.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
	giftKey.TextSize = 12
	giftKey.ZIndex = 5
	corner(giftKey, 5)
	giftKey.Parent = gift
	local KeybindsG = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Keybinds")) :: any
	local function drawGiftKey()
		giftKey.Text = KeybindsG.labelOf("Rewards")
		giftKey.Visible = ViewMode.showKeys() -- (F70)
	end
	KeybindsG.onChanged(drawGiftKey)
	ViewMode.onChanged(drawGiftKey) -- (F70: redrawn when the device or the view changes)
	game:GetService("UserInputService"):GetPropertyChangedSignal("KeyboardEnabled"):Connect(drawGiftKey)
	game:GetService("UserInputService"):GetPropertyChangedSignal("TouchEnabled"):Connect(drawGiftKey)
	drawGiftKey()
	tapActions[gift] = onGift
	tapWindows[gift] = "Rewards"
	-- (22 Nov 2026, owner: the gift next to the Next pill, on the same line): just right of the centred pill.
	gift.AnchorPoint = Vector2.new(0, 0.5)
	gift.Position = UDim2.new(0.5, 108, 0.5, 4) -- (a little under the top bar line, with the pill and 2X)
	local giftScale = Instance.new("UIScale") -- (22 Nov 2026: the same size as the pill and the 2X icon)
	giftScale.Scale = 1
	giftScale.Parent = gift
	gift.Parent = g
	gift:SetAttribute("KitBase", 1) -- (its UIScale at rest)
	KitStyle.press(gift)
	-- (V10 phase 2, owner: "the gift wiggles back and forth now and then to catch the eye"): every 6-9 s its icon
	-- shakes for a moment (a rotation on the icon only, so its place in the bar never moves).
	task.spawn(function()
		while gift.Parent do
			task.wait(6 + math.random() * 3)
			if gp.Parent and gift.Visible then
				for i = 1, 8 do
					gp.Rotation = (if i % 2 == 0 then -1 else 1) * (16 - i * 1.8)
					task.wait(0.05)
				end
				gp.Rotation = 0
			end
		end
	end)
	local pill = Instance.new("Frame")
	pill.Name = "Next"
	pill.LayoutOrder = 2
	pill.Size = UDim2.fromOffset(200, 44)
	pill.BackgroundColor3 = HudV3.GLASS
	pill.BackgroundTransparency = 0.1
	corner(pill, 22)
	local pillEdge = KitStyle.glass(pill, 22)
	-- (22 Nov 2026, owner: "bigger and better placed"): its own layer, centred just under the top bar,
	-- 1.4 times the size, so the next weapon is in view without covering the middle of the screen.
	-- It shows and hides with the top bar.
	-- (Then, owner: "on the same line as the gift"): back in the top bar, at the gift's height, in the
	-- middle, a little bigger than the bar's buttons.
	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = pill
	pill.AnchorPoint = Vector2.new(0.5, 0.5)
	pill.Position = UDim2.new(0.5, 0, 0.5, 4)
	pill.Parent = g
	-- (22 Nov 2026, owner: "in line with the hotbar"): the top bar's layer starts right of Roblox's own buttons,
	-- so its middle is right of the screen's; the pill and the gift move by the difference (the hotbar is
	-- centred on the screen). DoubleEventChip does the same for the 2X.
	local trophy: GuiObject? = nil
	local function recentre()
		local camera = workspace.CurrentCamera
		if not camera or g.AbsoluteSize.X <= 0 then
			return
		end
		local shift = math.floor(camera.ViewportSize.X / 2 - (g.AbsolutePosition.X + g.AbsoluteSize.X / 2))
		-- (24 Nov 2026 layout: one row, 2X | Next | gift. An upright phone: across the room right of Roblox's buttons.)
		upright = camera.ViewportSize.X < camera.ViewportSize.Y and camera.ViewportSize.X <= 500
		if upright then
			local wide = math.clamp(g.AbsoluteSize.X - 112, 90, 200)
			pill.Size = UDim2.fromOffset(wide, 44)
			pill.Position = UDim2.new(0, 56 + wide / 2, 0.5, 4)
			gift.Position = UDim2.new(1, -48, 0.5, 4)
		else
			pill.Size = UDim2.fromOffset(200, 44)
			pill.Position = UDim2.new(0.5, shift, 0.5, 4)
			gift.Position = UDim2.new(0.5, 108 + shift, 0.5, 4)
		end
		if trophy and nextLabel then
			trophy.Visible = not upright
			nextLabel.Position = UDim2.fromOffset(if upright then 14 else 40, 6)
			nextLabel.Size = UDim2.new(1, if upright then -70 else -96, 0, 22)
		end
	end
	g:GetPropertyChangedSignal("AbsoluteSize"):Connect(recentre)
	g:GetPropertyChangedSignal("AbsolutePosition"):Connect(recentre)
	task.defer(recentre)
	-- (V8-0.3: tapping the next goal opens WEAPONS, where it waits.)
	local tap = Instance.new("TextButton")
	tap.Name = "Tap"
	tap.Text = ""
	tap.BackgroundTransparency = 1
	tap.Size = UDim2.fromScale(1, 1)
	tap.ZIndex = 5
	tap.Parent = pill
	KitStyle.hoverEdge(tap, pillEdge)
	tap.Activated:Connect(function()
		local open = (require(Client:WaitForChild("PokeController")) :: any).openCatalog
		if type(open) == "function" then
			open()
		end
	end)
	local crown = Icons.make("crown", UDim2.fromOffset(22, 22), Color3.new(1, 1, 1))
	crown.AnchorPoint = Vector2.new(0, 0.5)
	crown.Position = UDim2.new(0, 12, 0.5, -3)
	crown.Parent = pill
	trophy = crown
	local t = Instance.new("TextLabel")
	t.Name = "Title"
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromOffset(40, 6)
	t.Size = UDim2.new(1, -96, 0, 22)
	t.Font = Enum.Font.BuilderSansBold
	t.TextSize = 15
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.TextColor3 = Color3.new(1, 1, 1)
	t.Text = "Next"
	t.Parent = pill
	nextLabel = t
	local n = Instance.new("TextLabel")
	n.Name = "Count"
	n.BackgroundTransparency = 1
	n.AnchorPoint = Vector2.new(1, 0)
	n.Position = UDim2.new(1, -14, 0, 6)
	n.Size = UDim2.fromOffset(52, 22)
	n.Font = Enum.Font.BuilderSansBold
	n.TextSize = 15
	n.TextXAlignment = Enum.TextXAlignment.Right
	n.TextColor3 = Color3.new(1, 1, 1)
	n.Text = ""
	n.Parent = pill
	nextCount = n
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.Position = UDim2.new(0, 40, 1, -12)
	track.Size = UDim2.new(1, -54, 0, if PREMIUM then 5 else 3)
	track.BackgroundColor3 = Color3.fromRGB(70, 70, 78)
	track.BorderSizePixel = 0
	corner(track, 2)
	track.Parent = pill
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = if PREMIUM then ORANGE else Color3.fromRGB(80, 210, 110)
	fill.BorderSizePixel = 0
	corner(fill, 2)
	fill.Parent = track
	nextFill = fill
	g.Parent = player:WaitForChild("PlayerGui")
	topGui = g
end

local nextGoalId: string? = nil -- (V9-3b: the goal the bar showed last, and how full)
local nextFrac = 0
local momentUntil = 0 -- (NOW 4: a minute moment holds the pill until then)
local lastTakedowns_: number = 0

-- The pill's numbers: kills since the last exciting unlock, out of the step to the next one.
function HudV3.drawNext(takedowns: number)
	lastTakedowns_ = takedowns
	if os.clock() < momentUntil then
		return
	end
	local owned: { [string]: boolean } = {}
	local raw = player:GetAttribute("Owned")
	if type(raw) == "string" then
		for id in string.gmatch(raw, "[^,]+") do
			owned[id] = true
		end
	end
	local toy, from = HudPlus.goalOf(takedowns, owned)
	local t, n, fill = nextLabel, nextCount, nextFill
	if not (t and n and fill) then
		return
	end
	if toy then
		local need = math.max(1, toy.unlockAt - from)
		local have = math.clamp(takedowns - from, 0, need)
		t.Text = if upright then toy.short else "Next: " .. toy.short
		-- (NOW 1.4, 26 Nov 2026: one short live goal, "Next: Bow  3 KOs", the bar shows how far.)
		n.Text = if (Config :: any).NEXT_TOTALS then string.format("%d / %d KOs", takedowns, toy.unlockAt) -- (NEXT_TOTALS, owner 28 Nov: your KOs in all / what the next one needs in all)
			elseif (Config :: any).GOAL_LINE then string.format("%d KO%s", need - have, if need - have == 1 then "" else "s") else string.format("%d / %d", have, need)
		TweenService:Create(fill, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(have / need, 1) }):Play()
		-- (V9-3b: the longer gaps never feel empty: a soft tick and a glint when the bar passes half
		-- way and 90 %, for the same goal, going up.)
		local frac = have / need
		if nextGoalId == toy.id then
			-- (A big jump past both marks at once: one tick, the higher one.)
			local crossed: number? = nil
			for _, mark in { 0.5, 0.9 } do
				if nextFrac < mark and frac >= mark and frac < 1 then
					crossed = mark
				end
			end
			if crossed then
				local mark = crossed :: number
				pcall(function()
					(require(ReplicatedStorage:WaitForChild("LihFolkUI"):WaitForChild("LihFolkUIComponents")) :: any).playSound("tick", if mark >= 0.9 then 1.35 else 1.15)
				end)
				fill.BackgroundColor3 = if PREMIUM then Color3.fromRGB(255, 225, 190) else Color3.fromRGB(190, 255, 200)
				TweenService:Create(fill, TweenInfo.new(0.5), { BackgroundColor3 = if PREMIUM then ORANGE else Color3.fromRGB(80, 210, 110) }):Play()
			end
		end
		nextGoalId, nextFrac = toy.id, frac
	else
		t.Text = if (Config :: any).GOAL_LINE then "All weapons!" else "Every weapon is yours"
		n.Text = if (Config :: any).GOAL_LINE then string.format("%d KOs", takedowns) else ""
		fill.Size = UDim2.fromScale(1, 1)
	end
end

-- NOW 4 (owner, 26 Nov 2026: one goal line carries the minute moments): the pill says `text` for
-- `seconds`, then the next weapon again. Client/MinuteMoments.
function HudV3.moment(text: string, seconds: number)
	local t, n = nextLabel, nextCount
	if not (t and n) then
		return
	end
	momentUntil = os.clock() + seconds
	t.Text = text
	n.Text = ""
	task.delay(seconds + 0.05, function()
		if os.clock() >= momentUntil then
			HudV3.drawNext(lastTakedowns_)
		end
	end)
end

-- The LAB window: the sandbox controls as rows (a picture, a name, a line, a button on the right).
local function buildLab()
	local UI = ReplicatedStorage:WaitForChild("LihFolkUI")
	local C = require(UI:WaitForChild("LihFolkUIComponents"))
	local Controller = require(UI:WaitForChild("LihFolkUIController"))
	local Theme = require(UI:WaitForChild("LihFolkUITheme"))
	local Icons = require(UI:WaitForChild("LihFolkUIIcons"))
	local FirstPerson = require(Client:WaitForChild("FirstPerson"))
	local BuildController = require(Client:WaitForChild("BuildController"))
	local window = C.Window({ name = "Lab", title = "Lab", theme = "settings", icon = "sandbox", size = Vector2.new(640, 600) })
	local W = 150
	local function row(order: number, label: string, line: string, icon: string, button: string, role: string, go: () -> ()): any
		local cardObj = C.Card({ name = "Lab_" .. label, size = UDim2.new(1, 0, 0, 78), layout = "none", padding = Theme.Space.md, layoutOrder = order })
		local content = cardObj.content
		local picture = Icons.make(icon, UDim2.fromOffset(40, 40))
		picture.AnchorPoint = Vector2.new(0, 0.5)
		picture.Position = UDim2.fromScale(0, 0.5)
		picture.Parent = content
		local left = 40 + Theme.Space.md
		local textW = -(left + W + Theme.Space.lg)
		C.Text("small", label, { name = "Label", align = Enum.TextXAlignment.Left, size = UDim2.new(1, textW, 0, 26), position = UDim2.new(0, left, 0, 2), parent = content } :: any)
		C.Text("caption", line, { name = "Description", color = (Theme.Palette :: any).textLow, align = Enum.TextXAlignment.Left, size = UDim2.new(1, textW, 0, 20), position = UDim2.new(0, left, 1, -2), anchor = Vector2.new(0, 1), parent = content } :: any)
		local b = C.Button({ text = button, role = role :: any, size = UDim2.fromOffset(W, 46), parent = content, onActivated = go })
		b.root.AnchorPoint = Vector2.new(1, 0.5)
		b.root.Position = UDim2.fromScale(1, 0.5)
		cardObj.root.Parent = window.body
		return b, cardObj
	end
	local function keyed(id: string, line: string): string
		local k = if ViewMode.showKeys() then keyOf(id) else nil -- (AUDIT 27 Nov 26: no key letters on touch screens)
		return if k then line .. "  (" .. k .. ")" else line
	end
	local timeDial = (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any).TIME_DIAL
	local slowB, slowCard = row(1, if timeDial then "Time" else "Slow-mo", keyed("SlowMo", if timeDial then "Faster or slower time round you" else "A slow-motion bubble over your lab"), "motion", if timeDial then "START" else "SLOW", "info", function()
		if timeDial then
			(require(script.Parent:WaitForChild("TimeDial")) :: any).quick(nil) -- (AUDIT 28: START/STOP right here)
		else
			HudPlus.sandbox("SlowMo")
		end
	end)
	if timeDial then
		-- (AUDIT 28: three speed chips right in the LAB row, not 4 taps through 3 windows)
		local TimeDial = require(script.Parent:WaitForChild("TimeDial")) :: any
		slowCard.root.Size = UDim2.new(1, 0, 0, 116)
		local desc = slowCard.content:FindFirstChild("Description", true)
		if desc and desc:IsA("GuiObject") then
			desc.AnchorPoint = Vector2.new(0, 0)
			desc.Position = UDim2.new(0, 40 + Theme.Space.md, 0, 30) -- (under the title; the chips take the bottom)
		end
		local chips = Instance.new("Frame")
		chips.Name = "Chips"
		chips.BackgroundTransparency = 1
		chips.AnchorPoint = Vector2.new(1, 1)
		chips.Position = UDim2.fromScale(1, 1)
		chips.Size = UDim2.new(1, 0, 0, 34)
		chips.Parent = slowCard.content
		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Horizontal
		list.HorizontalAlignment = Enum.HorizontalAlignment.Right
		list.Padding = UDim.new(0, 6)
		list.Parent = chips
		-- (owner 27 Nov late: "stuck på 2x": the 2x chip was ALWAYS orange, so it looked chosen. Now only the speed that is
		-- really on is lit (blue slow, orange fast), the rest are grey; 1x is there to go back to normal.)
		local chipOf: { [number]: any } = {}
		local function lightChips()
			local on = TimeDial.speed()
			for sp, c in chipOf do
				c.setRole(if on == sp then (if sp > 1 then "accent" else "info") else "neutral")
			end
		end
		for i, sp in { 0.25, 0.5, 1, 2 } do
			local c = C.Button({ text = (if sp < 1 then tostring(sp) else string.format("%d", sp)) .. "x", role = "neutral", size = UDim2.fromOffset(58, 32), parent = chips, onActivated = function()
				TimeDial.quick(sp)
			end })
			c.root.LayoutOrder = i
			chipOf[sp] = c
		end
		slowB.root.Position = UDim2.new(1, 0, 0, 4)
		slowB.root.AnchorPoint = Vector2.new(1, 0)
		Players.LocalPlayer:GetAttributeChangedSignal("TimeScale"):Connect(function()
			slowB.setText(if TimeDial.isOn() then "STOP" else "START")
			lightChips()
		end)
		lightChips()
	end
	local fp = row(2, "First person", keyed("FirstPerson", "See the weapon in your hands"), "eye", "OFF", "neutral", function()
		FirstPerson.toggle()
	end)
	FirstPerson.onChanged(function(on: boolean)
		fp.setText(if on then "ON" else "OFF")
		fp.setRole(if on then "go" else "neutral")
	end)
	row(3, "Revive all", keyed("ReviveAll", "Every dummy in your lab stands up again"), "heart", "REVIVE", "go", function()
		HudPlus.sandbox("Revive")
	end)
	row(4, "Reset the lab", "Clear the props and put the dummies back", "shake", "RESET", "danger", function()
		HudPlus.sandbox("Reset")
	end)
	row(5, "Build mode", "Place ramps, walls and machines", "sandbox", "BUILD", "info", function()
		Controller.closeAll()
		BuildController.toggle()
	end)
	local view = row(6, "Lab view", "Fly the camera over your lab", "camera", "OFF", "neutral", function()
		Controller.closeAll()
		ViewMode.set(if ViewMode.isLab() then "Player" else "Lab")
	end)
	ViewMode.onChanged(function()
		view.setText(if ViewMode.isLab() then "ON" else "OFF")
		view.setRole(if ViewMode.isLab() then "go" else "neutral")
	end)
	Controller.register(window)
end

local hidden = false
-- What the old HUD shows is set by its own modules (they ask HudV3.active()); the kit's launcher
-- column and the RAGDOLL pad are not, so they are kept off here.
local function step()
	local on = HudV3.active()
	local g, tg = gui, topGui
	if g then
		g.Enabled = on
	end
	if tg then
		-- (V8-0.3: phones keep the round 5 HUD, but get the "Next: Rocket 2/3" pill from the first
		-- second, in the top bar's own strip (clear of every control below it); no gift button there.)
		local phonePill = Config.V8_START_BAR and not on
			and (require(Client:WaitForChild("HudSlots")) :: any).context(ViewMode.isTouch(), ViewMode.isLab()).phone == true
		tg.Enabled = (on and not held.Top) or phonePill
		local giftButton = tg:FindFirstChild("Gift", true)
		if giftButton and giftButton:IsA("GuiObject") then
			-- (NOW 1.5: no gift on a phone at all: it is claimed from MENU > REWARDS. PhoneQuiet.)
			giftButton.Visible = Config.PHONE_GIFT_TIMER or not (require(Client:WaitForChild("PhoneQuiet")) :: any).on() -- (STAY_LONGER 1: back on phones, quietly: its clock, a gold dot, no red !) (V11 A1: a phone sees the gift while an egg waits)
		end
	end
	local UI = ReplicatedStorage:WaitForChild("LihFolkUI")
	local Controller = require(UI:WaitForChild("LihFolkUIController"))
	-- (Only ever hidden here; given back once when HudV3 goes off. Their own modules decide the rest.)
	local layer = Controller.getGui()
	local column = layer and layer:FindFirstChild("Launcher")
	local pg = player:FindFirstChild("PlayerGui")
	local pad = pg and pg:FindFirstChild("BodyPad")
	if on then
		if column and column:IsA("GuiObject") then
			column.Visible = false
		end
		if pad and pad:IsA("ScreenGui") and not ViewMode.isTouch() then
			pad.Enabled = false
		end
	elseif hidden then
		if column and column:IsA("GuiObject") then
			column.Visible = true
		end
		if pad and pad:IsA("ScreenGui") then
			pad.Enabled = true
		end
	end
	local c = chips
	if c then
		-- (V8-0.2: no keyboard keys on screen while a pad is the last input.)
		local padLast = Config.V8_FIRST_HIT and string.sub(UserInputService:GetLastInputType().Name, 1, 7) == "Gamepad"
		c.Visible = on and ViewMode.showKeys() and not held.Chips and not padLast
	end
	if leftCol then
		-- (Audit area 1: a newcomer keeps WEAPONS from the first second, research spec 0-5 s; Shop
		-- and Lab wait for the reveal.)
		for _, child in leftCol:GetChildren() do
			if child:IsA("GuiObject") and child.Name ~= "Weapons" then
				child.Visible = not held.Left and (child.Name ~= "God" or godShown())
			end
		end
	end
	if leftCol then
		leftCol.Visible = not held.Left
	end
	if rightCol then
		rightCol.Visible = not held.Right
	end
	local s = scaleObj
	if s then
		local h = (Workspace.CurrentCamera :: Camera).ViewportSize.Y
		s.Scale = math.clamp(h / 1080, 0.72, 1.1)
	end
	-- (V8-0.9, the day-2 tablet: on touch the squares leave the move thumb's zone and RAGDOLL;
	-- HudV3Layout is the rule, LayoutCheck checks it.)
	local touch = ViewMode.isTouch()
	local l, r, ll = leftCol, rightCol, leftList
	if l and r and ll and s then
		local k = s.Scale
		if touch then
			local HudSlots = require(Client:WaitForChild("HudSlots")) :: any
			local Layout = require(Client:WaitForChild("HudV3Layout")) :: any
			local screen = (Workspace.CurrentCamera :: Camera).ViewportSize
			local ok, at, size = pcall(HudSlots.rect, "Ragdoll", HudSlots.context(true, ViewMode.isLab()), screen)
			local bottom = if ok and at and size then at.Y + size.Y else nil
			-- (On a narrow tablet the row shrinks a little to end left of the toast lane.)
			local okT, centre, tw = pcall(HudSlots.toastBox, screen, HudSlots.context(true, ViewMode.isLab()))
			-- lihfolk-ignore: findfirstchild-chain (stored and nil-checked on the next line)
			local row = l:FindFirstChild("RowScale") :: UIScale?
			if not row then
				local u = Instance.new("UIScale")
				u.Name = "RowScale"
				u.Parent = l
				row = u
			end
			;(row :: UIScale).Scale = Layout.rowScale(screen, if okT and centre and tw then centre - tw / 2 else nil)
			l.AnchorPoint = Vector2.zero
			l.Position = UDim2.fromOffset(HudV3.MARGIN, HudV3.MARGIN)
			local n = #Layout.LEFT
			l.Size = UDim2.fromOffset(n * HudV3.CARD.X + (n - 1) * HudV3.GAP + 2 * HudV3.DOCK, HudV3.CARD.Y + 2 * HudV3.DOCK)
			ll.FillDirection = Enum.FillDirection.Horizontal
			ll.VerticalAlignment = Enum.VerticalAlignment.Top
			r.Position = UDim2.new(1, -HudV3.MARGIN, 0, Layout.rightTop(screen, bottom) / k)
		else
			local row = l:FindFirstChild("RowScale")
			if row and row:IsA("UIScale") then
				row.Scale = 1
			end
			-- (24 Nov 2026 layout: the nav dock in the middle of the left edge.)
			l.AnchorPoint = Vector2.new(0, 0.5)
			l.Position = UDim2.new(0, HudV3.MARGIN, 0.5, 0)
			l.Size = UDim2.fromOffset(HudV3.CARD.X + 2 * HudV3.DOCK, LEFT_N * HudV3.CARD.Y + (LEFT_N - 1) * HudV3.GAP + 2 * HudV3.DOCK)
			ll.FillDirection = Enum.FillDirection.Vertical
			ll.VerticalAlignment = Enum.VerticalAlignment.Bottom
			r.Position = UDim2.new(1, -HudV3.MARGIN, 0, 150)
		end
	end
	if on ~= hidden then
		hidden = on
	end
end

function HudV3.start()
	if not Config.LOOK_V3 then
		return
	end
	local UI = ReplicatedStorage:WaitForChild("LihFolkUI")
	local Controller = require(UI:WaitForChild("LihFolkUIController"))
	local PokeController = require(Client:WaitForChild("PokeController"))
	-- (UI audit 21 Nov 2026: a tap on a square under the dimmer opens that square's window at once.)
	Controller.passThrough = function(at: Vector2, was: string?)
		local g = gui
		local pg = player:FindFirstChildOfClass("PlayerGui")
		if not (pg and g and g.Enabled) then
			return
		end
		for _, hit in pg:GetGuiObjectsAtPosition(at.X, at.Y) do
			local node: Instance? = hit
			while node and not node:IsA("LayerCollector") do
				local act = tapActions[node :: GuiObject]
				if act then
					if tapWindows[node :: GuiObject] ~= was then
						task.defer(act)
					end
					return
				end
				node = node.Parent
			end
		end
	end
	local ProgressUI = require(Client:WaitForChild("ProgressUI"))
	buildLab()
	local g = Instance.new("ScreenGui")
	g.Name = "HudV3"
	g.ResetOnSpawn = false
	g.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	g.DisplayOrder = 5
	local root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = g
	local s = Instance.new("UIScale")
	s.Parent = root
	scaleObj = s
	-- (A UIScale on a full-screen frame scales from its top-left: the pieces anchor in scaled space,
	-- so the frame is sized up by 1/scale to keep the right and bottom edges where they belong.)
	RunService.RenderStepped:Connect(function()
		local k = s.Scale
		root.Size = UDim2.fromScale(1 / k, 1 / k)
	end)
	local left = Instance.new("Frame")
	left.Name = "Left"
	left.BackgroundTransparency = 1
	left.AnchorPoint = Vector2.new(0, 1)
	left.Position = UDim2.new(0, HudV3.MARGIN, 1, -(HudV3.MARGIN + HudV3.CHIPS_H + 8))
	left.Size = UDim2.fromOffset(HudV3.CARD.X, LEFT_N * HudV3.CARD.Y + (LEFT_N - 1) * HudV3.GAP)
	left.Parent = root
	leftCol = left
	KitStyle.glass(left, 16)
	local dock = Instance.new("UIPadding")
	dock.PaddingLeft, dock.PaddingRight = UDim.new(0, HudV3.DOCK), UDim.new(0, HudV3.DOCK)
	dock.PaddingTop, dock.PaddingBottom = UDim.new(0, HudV3.DOCK), UDim.new(0, HudV3.DOCK)
	dock.Parent = left
	local ll = Instance.new("UIListLayout")
	ll.Padding = UDim.new(0, HudV3.GAP)
	ll.SortOrder = Enum.SortOrder.LayoutOrder
	ll.VerticalAlignment = Enum.VerticalAlignment.Bottom
	ll.Parent = left
	leftList = ll
	card("Shop", "Shop", "shop", left, function()
		Controller.toggle("Events")
	end).LayoutOrder = 1
	-- (22 Nov 2026, owner: "remove MAPS, put More where God was, remove God"): More is the left column's
	-- middle square now; no God square and no Maps square (the Map Board in the world still travels).
	local gearGui: ScreenGui? = nil
	if (Config :: any).NAV_WEAPONS then
		-- F63 (owner: "Skift More til Våben-menuen, altså den røde mappe med T keybinded"; Config.NAV_WEAPONS): the left
		-- column's middle square is WEAPONS (the red toolbox, key T: it opens the weapons menu as the hotbar's toolbox did;
		-- that slot is off the hotbar now), and MORE moves to a round gear in the top bar, right of Roblox's own buttons
		-- (key 9 stays).
		local wcard = card("Weapons", "Weapons", "toolbox", left, function()
			weaponsWiggleUntil = 0 -- (WEAPON_WIGGLE: opened, so it stops)
			local open = (require(Client:WaitForChild("PokeController")) :: any).openCatalog
			if type(open) == "function" then
				open()
			end
		end)
		wcard.LayoutOrder = 2
		weaponsCardRef = wcard
		local gg = Instance.new("ScreenGui")
		gg.Name = "MoreGear"
		gg.ResetOnSpawn = false
		gg.ScreenInsets = Enum.ScreenInsets.None
		gg.DisplayOrder = 6
		local gear = card("Menu", "More", "settings", gg, function()
			Controller.toggle("Menu")
		end)
		gear.AnchorPoint = Vector2.new(0, 0.5)
		local gs = Instance.new("UIScale")
		gs.Scale = 50 / HudV3.CARD.Y
		gs.Parent = gear
		local GuiService = game:GetService("GuiService")
		local function place()
			local inset = GuiService.TopbarInset
			gear.Position = UDim2.fromOffset(inset.Min.X + 60, (inset.Min.Y + inset.Max.Y) / 2)
		end
		GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(place)
		place()
		-- (MORE_GEAR_PC_ONLY: on a phone or tablet the left stack already has Menu, so the extra round "More" gear in the
		-- top bar is a second way to the same window: it shows on a computer only)
		if (Config :: any).MORE_GEAR_PC_ONLY then
			local UIS = game:GetService("UserInputService")
			local function show()
				gg.Enabled = not (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TouchFirst")) :: any).get()
			end
			show()
			UIS:GetPropertyChangedSignal("KeyboardEnabled"):Connect(show)
			UIS:GetPropertyChangedSignal("TouchEnabled"):Connect(show)
			;(require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TouchFirst")) :: any).onChange(show)
		end
		gg.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		gearGui = gg
	else
		card("Menu", if Config.V8_FIRST_HIT then "More" else "Menu", "settings", left, function()
			Controller.toggle("Menu")
		end).LayoutOrder = 2
	end
	local function findCard(name: string): Instance?
		return left:FindFirstChild(name) or (if gearGui then gearGui:FindFirstChild(name) else nil)
	end
	-- (21 Nov 2026: GOD MODE, create life: GodMode's window.)
	if false and Config.GOD_PASS and Config.DUMMY_TYPES then
		local godCard = card("God", "God", "god", left, function()
			Controller.toggle("God")
		end)
		godCard.LayoutOrder = 2
		-- (V9-0f, owner 21 Nov 2026: "not visible to everyone, just in the shop like the other passes":
		-- the square shows only for an owner of the pass, and during the free trial with its countdown.)
		task.spawn(function()
			local GodMode = require(script.Parent:WaitForChild("GodMode")) :: any
			local word = godCard:FindFirstChild("Word", true)
			while godCard.Parent do
				godCard.Visible = GodMode.launcherShown() and not held.Left
				if word and word:IsA("TextLabel") then
					local untilAt = Players.LocalPlayer:GetAttribute("GodTrialUntil")
					local left = if type(untilAt) == "number" and Players.LocalPlayer:GetAttribute("God") ~= true then math.ceil(untilAt - workspace:GetServerTimeNow()) else 0
					word.Text = if left > 0 then string.format("%d:%02d", left // 60, left % 60) else "God"
				end
				task.wait(1)
			end
		end)
	end
	card("Lab", "Lab", "sandbox", left, function()
		Controller.toggle("Lab")
	end).LayoutOrder = 3
	-- (Owner, 26 Nov 2026: "bare lav det til et ikon i stedet for": the Multiplayer window from a square under Lab, the
	-- portal in the world hidden behind Config.MP_PORTAL. The word shrinks to fit the square.)
	if Config.MP_ICON then
		local mp = card("Multi", "ONLINE", "friends", left, function() -- (AUDIT 25: a short word that stays readable on a phone)
			(require(script.Parent:WaitForChild("PortalUI")) :: any).openHub()
		end)
		mp.LayoutOrder = 4
		if SOLO_HERE then
			card("Solo", "SOLO", "map", left, function()
				(require(script.Parent:WaitForChild("PortalUI")) :: any).goSolo()
			end).LayoutOrder = 5
		end
		-- (F11: a drawn two-people icon in the style of the cart, gear and crate, not the emoji picture.)
		local face = mp:FindFirstChild("Face")
		if face then
			for _, c in face:GetChildren() do
				if c:IsA("GuiObject") and c.Name ~= "Word" and c.Size == UDim2.fromOffset(42, 42) then
					c:Destroy()
				end
			end
			local icon = Instance.new("Frame")
			icon.Name = "PeopleIcon"
			icon.BackgroundTransparency = 1
			icon.AnchorPoint = Vector2.new(0.5, 0)
			icon.Position = UDim2.new(0.5, 0, 0, 12)
			icon.Size = UDim2.fromOffset(42, 42)
			icon.ClipsDescendants = true
			icon.Parent = face
			local function person(x: number, s: number, color: Color3, z: number)
				local head = Instance.new("Frame")
				head.AnchorPoint = Vector2.new(0.5, 0)
				head.Position = UDim2.fromOffset(x, 6 + (1 - s) * 10)
				head.Size = UDim2.fromOffset(14 * s, 14 * s)
				head.BackgroundColor3 = color
				head.ZIndex = z
				corner(head, 99)
				local hs = Instance.new("UIStroke")
				hs.Color = Color3.fromRGB(30, 32, 40)
				hs.Thickness = 2
				hs.Parent = head
				head.Parent = icon
				local body = Instance.new("Frame")
				body.AnchorPoint = Vector2.new(0.5, 0)
				body.Position = UDim2.fromOffset(x, 6 + (1 - s) * 10 + 15 * s)
				body.Size = UDim2.fromOffset(24 * s, 22 * s)
				body.BackgroundColor3 = color
				body.ZIndex = z
				corner(body, 10)
				local bs = hs:Clone()
				bs.Parent = body
				body.Parent = icon
			end
			person(28, 0.85, Color3.fromRGB(150, 196, 255), 2)
			person(16, 1, Color3.fromRGB(236, 238, 242), 3)
		end
		local word = mp:FindFirstChild("Word", true)
		if word and word:IsA("TextLabel") then
			word.TextScaled = true
			local cap = Instance.new("UITextSizeConstraint")
			cap.MaxTextSize = 19
			cap.Parent = word
		end
	end
	-- (V10 phase 2, owner: "keybinds for Shop, More, Lab"): they had keys (Keybinds Shop, MenuWindow, LabWindow);
	-- now each square shows its key in a small chip in its corner (not on touch screens).
	if not ViewMode.isTouch() then
		local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds")) :: any
		-- (V10, owner: "the keys for Shop, More, Lab open nothing"): each square answers its own key here, the same
		-- as a click on it (a text box being typed in keeps its keys).
		local UIS = game:GetService("UserInputService")
		UIS.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.Keyboard or UIS:GetFocusedTextBox() or Keybinds.capturing then
				return
			end
			for cardName, keyId in { Shop = "Shop", Menu = "MenuWindow", Lab = "LabWindow", Multi = "MultiWindow" } do
				local okK, code = pcall(Keybinds.key, keyId)
				local c = findCard(cardName)
				if okK and code == input.KeyCode and c and tapActions[c :: GuiObject] then
					tapActions[c :: GuiObject]()
					return
				end
			end
		end)
		local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds")) :: any
		for cardName, keyId in { Shop = "Shop", Menu = "MenuWindow", Lab = "LabWindow", Multi = "MultiWindow", Weapons = "Catalog" } do -- (F63: WEAPONS shows T; its key is answered by PokeController)
			local c = findCard(cardName)
			if c then
				local chip = Instance.new("TextLabel")
				chip.Name = "KeyChip"
				chip.Size = UDim2.fromOffset(24, 22)
				chip.Position = UDim2.fromOffset(4, 4)
				chip.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
				chip.BackgroundTransparency = 0.15
				chip.TextColor3 = Color3.new(1, 1, 1)
				chip.Font = if PREMIUM then Enum.Font.BuilderSansExtraBold else Enum.Font.GothamBlack
				chip.TextSize = 13
				chip.ZIndex = 5
				local ok, text = pcall(Keybinds.badgeOf, keyId) -- (the key, not the action's name)
				chip.Text = if ok and type(text) == "string" then text else ""
				local r = Instance.new("UICorner")
				r.CornerRadius = UDim.new(0, 6)
				r.Parent = chip
				chip.Parent = c
			end
		end
	end
	local right = Instance.new("Frame")
	right.Name = "Right"
	right.BackgroundTransparency = 1
	right.AnchorPoint = Vector2.new(1, 0)
	right.Position = UDim2.new(1, -HudV3.MARGIN, 0, 150)
	right.Size = UDim2.fromOffset(2 * HudV3.CARD.X + HudV3.GAP, HudV3.CARD.Y)
	right.Parent = root
	rightCol = right
	local rl = Instance.new("UIListLayout")
	rl.FillDirection = Enum.FillDirection.Horizontal
	rl.HorizontalAlignment = Enum.HorizontalAlignment.Right
	rl.Padding = UDim.new(0, HudV3.GAP)
	rl.SortOrder = Enum.SortOrder.LayoutOrder
	rl.Parent = right
	-- (22 Nov 2026: Maps and More left this column: More is on the left, Maps is gone.)
	local c = Instance.new("Frame")
	c.Name = "Chips"
	c.AnchorPoint = Vector2.new(0, 1)
	c.Position = UDim2.new(0, HudV3.MARGIN, 1, -HudV3.MARGIN)
	c.Size = UDim2.fromOffset(0, HudV3.CHIPS_H)
	c.AutomaticSize = Enum.AutomaticSize.X
	c.BackgroundColor3 = HudV3.GLASS
	c.BackgroundTransparency = 0.35
	corner(c, 8)
	KitStyle.glass(c)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 14)
	pad.Parent = c
	local cl = Instance.new("UIListLayout")
	cl.FillDirection = Enum.FillDirection.Horizontal
	cl.VerticalAlignment = Enum.VerticalAlignment.Center
	cl.SortOrder = Enum.SortOrder.LayoutOrder
	cl.Padding = UDim.new(0, 18)
	cl.Parent = c
	c.Parent = root
	chips = c
	local small = Instance.new("UIScale") -- (24 Nov 2026 layout: the keys are a quiet footnote)
	small.Scale = 0.85
	small.Parent = c
	drawChips()
	require(Shared:WaitForChild("Keybinds")).onChanged(drawChips)
	g.Parent = player:WaitForChild("PlayerGui")
	gui = g
	buildTop(function()
		Controller.toggle("Rewards")
	end)
	local lastTakedowns = 0
	ProgressUI.onState(function(state: any)
		lastTakedowns = state.takedowns or 0
		HudV3.drawNext(lastTakedowns)
	end)
	local function ownedCount(): number
		local raw = player:GetAttribute("Owned")
		local n = 0
		if type(raw) == "string" then
			for _ in string.gmatch(raw, "[^,]+") do
				n += 1
			end
		end
		return n
	end
	local ownedBefore = ownedCount()
	player:GetAttributeChangedSignal("Owned"):Connect(function()
		HudV3.drawNext(lastTakedowns)
		local now = ownedCount()
		if now > ownedBefore then
			wiggleWeapons() -- (WEAPON_WIGGLE: a new weapon)
		end
		ownedBefore = now
	end)
	-- (24 Nov 2026, owner: REVIVE ALL on a phone, out of the way: a small button beside SHOP and MENU in the top left.)
	local rg = Instance.new("ScreenGui")
	rg.Name = "PhoneRevive"
	rg.ResetOnSpawn = false
	rg.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	rg.DisplayOrder = 5
	rg.Enabled = false
	local rb = Instance.new("TextButton")
	rb.Name = "Revive"
	rb.Text = ""
	rb.AutoButtonColor = false
	rb.BackgroundColor3 = HudV3.GLASS
	rb.Position = UDim2.fromOffset(142, 66)
	rb.Size = UDim2.fromOffset(52, 50)
	KitStyle.hoverEdge(rb, KitStyle.glass(rb, 12))
	KitStyle.press(rb)
	local ri = (require(UI:WaitForChild("LihFolkUIIcons")) :: any).make("heart", UDim2.fromOffset(26, 26))
	ri.AnchorPoint = Vector2.new(0.5, 0)
	ri.Position = UDim2.new(0.5, 0, 0, 5)
	ri.Parent = rb
	local rw = Instance.new("TextLabel")
	rw.BackgroundTransparency = 1
	rw.AnchorPoint = Vector2.new(0.5, 1)
	rw.Position = UDim2.new(0.5, 0, 1, -3)
	rw.Size = UDim2.new(1, 0, 0, 14)
	rw.Font = Enum.Font.BuilderSansBold
	rw.TextSize = 12
	rw.TextColor3 = Color3.new(1, 1, 1)
	rw.Text = "REVIVE"
	rw.Parent = rb
	rb.Activated:Connect(function()
		HudPlus.sandbox("Revive")
	end)
	rb.Parent = rg
	rg.Parent = player:WaitForChild("PlayerGui")
	task.spawn(function()
		local HudSlots = require(Client:WaitForChild("HudSlots")) :: any
		while true do
			local touch = ViewMode.isTouch()
			-- (NOW 1.5: under PhoneQuiet REVIVE shows only while some of your dummies are down.)
			local needed = true
			if (require(Client:WaitForChild("PhoneQuiet")) :: any).on() then
				needed = false
				local folder = workspace:FindFirstChild("Dummies")
				if folder then
					for _, m in folder:GetChildren() do
						if m:GetAttribute("Vital") == "Dead" then
							needed = true
							break
						end
					end
				end
			end
			-- (REVIVE_OVER_SHOP: centred over the Shop and Weapon buttons, right above them, measured from where they really
			-- are on this screen, so it fits every phone; it falls back to its old spot if they are not found)
			if (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")) :: any).REVIVE_OVER_SHOP then
				local pgui = player:FindFirstChild("PlayerGui")
				local shop = pgui and pgui:FindFirstChild("Hud_Shop", true)
				if shop and shop:IsA("GuiObject") and shop.AbsoluteSize.X > 0 then
					local sp, ss = shop.AbsolutePosition, shop.AbsoluteSize
					-- the button right of Shop on the same row (Weapon)
					local right: GuiObject? = nil
					for _, d in pgui:GetDescendants() do
						if d:IsA("GuiButton") and d ~= shop and d.Visible and d.AbsoluteSize.X > 20 and math.abs(d.AbsolutePosition.Y - sp.Y) < 8
							and d.AbsolutePosition.X > sp.X + 4 and d.AbsolutePosition.X < sp.X + ss.X * 2.2 and not d:IsDescendantOf(rg) then
							if not right or d.AbsolutePosition.X < right.AbsolutePosition.X then
								right = d
							end
						end
					end
					local left = sp.X
					local width = if right then (right.AbsolutePosition.X + right.AbsoluteSize.X) - sp.X else ss.X
					if (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")) :: any).SCAN_V2 then
						width = ss.X -- (RUN item 3: REVIVE over Shop, SCAN over the tile beside it, as in the leader's)
					end
					local cx = left + width / 2
					local top = sp.Y - 6 - rb.AbsoluteSize.Y
					local base = rg.AbsolutePosition
					rb.AnchorPoint = Vector2.zero
					rb.Position = UDim2.fromOffset(math.floor(cx - rb.AbsoluteSize.X / 2 - base.X), math.floor(top - base.Y))
				end
			end
			rg.Enabled = touch and HudSlots.context(touch, ViewMode.isLab()).phone == true and not held.Left
				and player:GetAttribute("Building") ~= true and Controller.getCurrent() == nil
				and needed
			task.wait(0.25)
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 then
			return
		end
		acc = 0
		step()
	end)
	step()
end

-- Tests / LayoutCheck.
function HudV3.guiForTest(): (ScreenGui?, ScreenGui?)
	return gui, topGui
end

return HudV3
