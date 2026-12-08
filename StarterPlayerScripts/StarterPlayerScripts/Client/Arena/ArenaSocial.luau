--!strict
-- RAGDOLL FIGHTS' social screens (master spec phases 7 and 11). The server decides everything (Server ArenaSocial).
--   FIGHTERS list (top right, replaces Roblox's player list in this mode): every player with level and rank; your
--     party in cyan, your SQUARE UP opponent in gold. Click/tap a row (a controller selects it with the D-pad and A)
--     for the PLAYER CARD: avatar, name, level, rank, Pit tier, SQUARE UP and INVITE TO PARTY, a FRIEND tag.
--   Invites: a card with ACCEPT / DECLINE and the INVITE_TIME s countdown (fight and party alike).
--   PARTY window (the PARTY button, P): members, the leader's crown, KICK (leader), LEAVE.
--   The accepted opponent becomes ArenaHud.rival (the auto-face's preferred target) with a VS marker on them.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaFx = require(script.Parent:WaitForChild("ArenaFx"))
local ArenaTagScale = require(script.Parent:WaitForChild("ArenaTagScale"))
local ArenaHud = require(script.Parent:WaitForChild("ArenaHud"))
local ArenaMenus = require(script.Parent:WaitForChild("ArenaMenus"))

local ArenaSocial = {}

local player = Players.LocalPlayer
ArenaSocial.ask = function(_kind: string, _arg: any?) end

local gui: ScreenGui
local list: Frame
local cardFrame: Frame? = nil
local party: { members: { any }, leader: number } = { members = {}, leader = 0 }
local rivalModel: Model? = nil
local rivalMarker: BillboardGui? = nil
local invitesShown: { [string]: Frame } = {}

local function inParty(uid: number): boolean
	for _, m in party.members do
		if m.uid == uid then
			return true
		end
	end
	return false
end

------------------------------------------------------------------------------------------------
-- the FIGHTERS list

local function rowFor(p: Player, order: number)
	local ui = ArenaMenus.ui
	local c = p.Character
	local level = (c and c:GetAttribute("Level")) or 1
	local b = Instance.new("TextButton")
	b.Name = tostring(p.UserId)
	b.LayoutOrder = order
	b.Size = UDim2.new(1, 0, 0, 26)
	b.BackgroundColor3 = T.INK
	b.BackgroundTransparency = 0.25
	b.AutoButtonColor = true
	b.Selectable = true
	b.Text = ""
	b.Parent = list
	ui.corner(b, 6)
	local color = if rivalModel ~= nil and rivalModel == c then T.GOLD elseif inParty(p.UserId) then T.CYAN elseif p == player then T.BONE else Color3.new(1, 1, 1)
	local lv = ui.label(b, tostring(level), UDim2.fromOffset(26, 20), UDim2.fromOffset(4, 3), T.INK)
	lv.BackgroundTransparency = 0
	lv.BackgroundColor3 = T.GOLD
	ui.corner(lv, 4)
	local name = ui.label(b, p.DisplayName .. "  \u{00B7} " .. T.rank(tonumber(level) or 1), UDim2.new(1, -40, 0, 18), UDim2.fromOffset(36, 4), color, Enum.Font.GothamBold)
	name.TextXAlignment = Enum.TextXAlignment.Left
	b.Activated:Connect(function()
		ArenaFx.sound("click", nil, 0.4)
		ArenaSocial.ask("Who", tostring(p.UserId))
	end)
end

local function redrawList()
	if not list then
		return
	end
	for _, ch in list:GetChildren() do
		if ch:IsA("GuiButton") then
			ch:Destroy()
		end
	end
	local ps = Players:GetPlayers()
	table.sort(ps, function(a, b)
		local la = (a.Character and a.Character:GetAttribute("Level")) or 0
		local lb = (b.Character and b.Character:GetAttribute("Level")) or 0
		return (tonumber(la) or 0) > (tonumber(lb) or 0)
	end)
	for i, p in ps do
		rowFor(p, i)
	end
end


-- (2 Dec, owner: "no UI too big on any device") a fixed-size panel shrinks to fit the screen (never grows)
local function fitScale(f: GuiObject, w: number, h: number, maxW: number, maxH: number): number
	local cam = workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local k = math.clamp(math.min(vp.X * maxW / w, vp.Y * maxH / h), 0.45, 1)
	local sc = Instance.new("UIScale")
	sc.Scale = k
	sc.Parent = f
	return k
end
local function buildList()
	list = Instance.new("Frame")
	list.Name = "Fighters"
	list.AnchorPoint = Vector2.new(1, 0)
	list.Position = UDim2.new(1, -10, 0, 8)
	list.Size = UDim2.fromOffset(220, 0)
	list.AutomaticSize = Enum.AutomaticSize.Y
	list.BackgroundTransparency = 1
	list.Visible = false -- (2 Dec, owner: no FIGHTERS list on screen; kept hidden so the rest still works)
	list.Parent = gui
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, 3)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = list
	local head = ArenaMenus.ui.label(list, "FIGHTERS", UDim2.new(1, 0, 0, 18), UDim2.new(), T.BONE)
	head.LayoutOrder = -1
	-- (2 Dec, owner) Roblox's own list stays on for TAB on a computer (ArenaHud decides it)
end

------------------------------------------------------------------------------------------------
-- the PLAYER CARD

local function closeCard()
	if cardFrame then
		cardFrame:Destroy()
		cardFrame = nil
	end
end

local function showCard(a: { [string]: any })
	closeCard()
	local ui = ArenaMenus.ui
	local f = Instance.new("Frame")
	f.Name = "PlayerCard"
	f.AnchorPoint = Vector2.new(1, 0)
	f.Position = UDim2.new(1, -240, 0, 10)
	f.Size = UDim2.fromOffset(250, 300)
	fitScale(f, 250, 300, 0.4, 0.7)
	f.BackgroundColor3 = T.INK
	f.ZIndex = 50
	f.Parent = ArenaMenus.top(gui)
	ui.corner(f, 14)
	ui.stroke(f, T.BONE, 3)
	cardFrame = f
	local pic = Instance.new("ImageLabel")
	pic.Size = UDim2.fromOffset(96, 96)
	pic.Position = UDim2.new(0.5, -48, 0, 12)
	pic.BackgroundColor3 = Color3.fromRGB(40, 44, 56)
	pic.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(tonumber(a.uid) or 0) .. "&w=150&h=150"
	pic.ZIndex = 51
	pic.Parent = f
	ui.corner(pic, 48)
	local nm = ui.label(f, tostring(a.name), UDim2.new(1, -20, 0, 28), UDim2.fromOffset(10, 114), T.BONE)
	nm.ZIndex = 51
	local sub = ui.label(f, "@" .. tostring(a.user) .. "  \u{00B7}  LV " .. tostring(a.level) .. " " .. tostring(a.rank), UDim2.new(1, -20, 0, 18), UDim2.fromOffset(10, 144), T.CYAN, Enum.Font.GothamBold)
	sub.ZIndex = 51
	local tier = ui.label(f, "PIT: " .. tostring(a.tier) .. "  \u{00B7}  KOs " .. tostring(a.kos), UDim2.new(1, -20, 0, 16), UDim2.fromOffset(10, 164), T.GOLD, Enum.Font.GothamBold)
	tier.ZIndex = 51
	local uid = tonumber(a.uid) or 0
	local isFriend = false
	pcall(function()
		isFriend = uid ~= player.UserId and player:IsFriendsWith(uid)
	end)
	if isFriend then
		local fr = ui.label(f, "FRIEND", UDim2.fromOffset(70, 18), UDim2.fromOffset(10, 10), T.INK)
		fr.BackgroundTransparency = 0
		fr.BackgroundColor3 = Color3.fromRGB(110, 255, 120)
		fr.ZIndex = 52
		ui.corner(fr, 6)
	end
	local x = ui.btn(f, "X", UDim2.fromOffset(32, 32), UDim2.new(1, -40, 0, 8), Color3.fromHex("C8323A"), closeCard)
	x.ZIndex = 52
	if a.self then
		local me = ui.label(f, "THAT'S YOU", UDim2.new(1, -20, 0, 30), UDim2.fromOffset(10, 200), Color3.fromRGB(150, 155, 165))
		me.ZIndex = 51
		return
	end
	local sq = ui.btn(f, if a.rival then "SQUARED UP" else "SQUARE UP", UDim2.new(1, -24, 0, 40), UDim2.fromOffset(12, 192), if a.rival then Color3.fromRGB(90, 94, 104) else T.RED, function()
		if not a.rival then
			ArenaSocial.ask("Invite", tostring(uid))
			closeCard()
		end
	end)
	sq.ZIndex = 52
	local pt = ui.btn(f, if a.inParty then "IN YOUR PARTY" else "INVITE TO PARTY", UDim2.new(1, -24, 0, 40), UDim2.fromOffset(12, 242), if a.inParty then Color3.fromRGB(90, 94, 104) else Color3.fromRGB(40, 110, 170), function()
		if not a.inParty then
			ArenaSocial.ask("Party", tostring(uid))
			closeCard()
		end
	end)
	pt.ZIndex = 52
	-- (a controller lands on SQUARE UP)
	if game:GetService("UserInputService"):GetLastInputType().Name:find("Gamepad") then
		pcall(function()
			GuiService.SelectedObject = sq
		end)
	end
end

------------------------------------------------------------------------------------------------
-- invites

-- RUN IT BACK (8 Dec, owner's picture, T.REMATCH_LOOK): a rematch invite is no card but words over the street, top
-- middle: "RUN IT BACK" big in yellow, "<NAME> WANTS A REMATCH" in white, and under it a round glove, the Y key and
-- ACCEPT in yellow. Y on a computer, Y on a pad, or a tap on the row accepts; it goes by itself after the invite time.
local REMATCH_ACTION = "ArenaRematchAccept"
local function rematchInvite(a: { [string]: any })
	local id = tostring(a.id)
	local INK = Color3.fromRGB(8, 8, 10)
	local YELLOW = Color3.fromRGB(255, 205, 64)
	local f = Instance.new("Frame")
	f.Name = "Invite" .. id
	f.AnchorPoint = Vector2.new(0.5, 0)
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromOffset(640, 170)
	local k = fitScale(f, 640, 170, 0.9, 0.3)
	f.Position = UDim2.new(0.5, 0, 0, math.floor(96 * k))
	f.ZIndex = 55
	f.Parent = ArenaMenus.top(gui)
	invitesShown[id] = f
	local function words(text: string, y: number, h: number, font: Font, color: Color3, stroke: number, x: number?, w: number?, left: boolean?): TextLabel
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromOffset(x or 0, y)
		t.Size = UDim2.fromOffset(w or 640, h)
		t.Text = text
		t.TextScaled = true
		t.FontFace = font
		t.TextColor3 = color
		t.TextXAlignment = if left then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
		t.ZIndex = 56
		t.Parent = f
		local st = Instance.new("UIStroke")
		st.Color = INK
		st.Thickness = stroke
		st.LineJoinMode = Enum.LineJoinMode.Round
		st.Parent = t
		return t
	end
	local heavy = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
	words("RUN IT BACK", 0, 62, Font.new("rbxasset://fonts/families/LuckiestGuy.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic), YELLOW, 4)
	words(string.upper(tostring(a.from)) .. " WANTS A REMATCH", 64, 36, heavy, Color3.new(1, 1, 1), 3)
	-- the row: a round glove badge, the key, ACCEPT; one button over all of it (a tap on a phone)
	local row = Instance.new("TextButton")
	row.Text = ""
	row.BackgroundTransparency = 1
	row.AutoButtonColor = false
	row.AnchorPoint = Vector2.new(0.5, 0)
	row.Position = UDim2.new(0.5, 0, 0, 110)
	row.Size = UDim2.fromOffset(240, 52)
	row.ZIndex = 57
	row.Parent = f
	local badge = Instance.new("ImageLabel")
	badge.Size = UDim2.fromOffset(50, 50)
	badge.BackgroundColor3 = Color3.fromRGB(34, 38, 52)
	badge.Image = "rbxassetid://" .. tostring((T.ART :: any).Red or T.ART.fist)
	badge.ScaleType = Enum.ScaleType.Fit
	badge.ZIndex = 58
	badge.Parent = row
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(1, 0)
	bc.Parent = badge
	local bs = Instance.new("UIStroke")
	bs.Color = Color3.fromRGB(150, 156, 170)
	bs.Thickness = 3
	bs.Parent = badge
	local cap = Instance.new("TextLabel")
	cap.Position = UDim2.fromOffset(36, 22)
	cap.Size = UDim2.fromOffset(32, 30)
	cap.BackgroundColor3 = Color3.fromRGB(240, 232, 210)
	cap.TextColor3 = INK
	cap.Text = "Y"
	cap.TextScaled = true
	cap.FontFace = heavy
	cap.ZIndex = 59
	cap.Parent = row
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(0.2, 0)
	cc.Parent = cap
	local cs = Instance.new("UIStroke")
	cs.Color = INK
	cs.Thickness = 2
	cs.Parent = cap
	local acc = words("ACCEPT", 0, 38, heavy, YELLOW, 3, 0, 160, true)
	acc.Parent = row
	acc.Position = UDim2.fromOffset(78, 10)
	acc.ZIndex = 58
	local answered = false
	local function gone()
		invitesShown[id] = nil
		pcall(function()
			game:GetService("ContextActionService"):UnbindAction(REMATCH_ACTION)
		end)
		f:Destroy()
	end
	local function accept()
		if answered then
			return
		end
		answered = true
		ArenaSocial.ask("RematchAnswer", id .. "_1")
		ArenaFx.sound("click", nil, 0.7)
		gone()
	end
	row.Activated:Connect(accept)
	game:GetService("ContextActionService"):BindActionAtPriority(REMATCH_ACTION, function(_, state)
		if state == Enum.UserInputState.Begin then
			accept()
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, 3000, Enum.KeyCode.Y, Enum.KeyCode.ButtonY)
	ArenaFx.sound("click", nil, 0.6)
	local total = tonumber(a.t) or T.INVITE_TIME
	task.delay(total, function()
		if f.Parent and not answered then
			gone()
		end
	end)
end

local function invite(a: { [string]: any })
	if a.kind == "rematch" and (T :: any).REMATCH_LOOK then
		rematchInvite(a)
		return
	end
	local id = tostring(a.id)
	local ui = ArenaMenus.ui
	local f = Instance.new("Frame")
	f.Name = "Invite" .. id
	f.AnchorPoint = Vector2.new(0.5, 0)
	local shown = 0
	for _ in invitesShown do
		shown += 1
	end
	f.Size = UDim2.fromOffset(380, 88)
	local k = fitScale(f, 380, 88, 0.8, 0.2)
	f.Position = UDim2.new(0.5, 0, 0, math.floor((110 + shown * 96) * k))
	f.BackgroundColor3 = T.INK
	f.ZIndex = 55
	f.Parent = ArenaMenus.top(gui)
	ui.corner(f, 14)
	ui.stroke(f, if a.kind == "party" then T.CYAN elseif a.kind == "rematch" then T.RED else T.GOLD, 3)
	invitesShown[id] = f
	local pic = Instance.new("ImageLabel")
	pic.Size = UDim2.fromOffset(64, 64)
	pic.Position = UDim2.fromOffset(12, 12)
	pic.BackgroundColor3 = Color3.fromRGB(40, 44, 56)
	pic.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(tonumber(a.uid) or 0) .. "&w=150&h=150"
	pic.ZIndex = 56
	pic.Parent = f
	ui.corner(pic, 32)
	local head = ui.label(f, if a.kind == "party" then "PARTY INVITE" elseif a.kind == "rematch" then "REMATCH?" else "SQUARE UP?", UDim2.fromOffset(170, 24), UDim2.fromOffset(86, 8), if a.kind == "party" then T.CYAN else T.GOLD)
	head.ZIndex = 56
	head.TextXAlignment = Enum.TextXAlignment.Left
	local who = ui.label(f, tostring(a.from) .. (if (T :: any).NO_TEXT ~= false then "  \u{2B50} " else " \u{00B7} LV ") .. tostring(a.level), UDim2.fromOffset(170, 20), UDim2.fromOffset(86, 34), Color3.new(1, 1, 1), Enum.Font.GothamBold)
	who.ZIndex = 56
	who.TextXAlignment = Enum.TextXAlignment.Left
	local timer = ui.label(f, "", UDim2.fromOffset(170, 16), UDim2.fromOffset(86, 58), Color3.fromRGB(150, 155, 165), Enum.Font.Gotham)
	timer.ZIndex = 56
	timer.TextXAlignment = Enum.TextXAlignment.Left
	local answerKind = if a.kind == "party" then "PartyAnswer" elseif a.kind == "rematch" then "RematchAnswer" else "Answer"
	local function gone()
		invitesShown[id] = nil
		f:Destroy()
	end
	local yes = ui.btn(f, "ACCEPT", UDim2.fromOffset(100, 34), UDim2.new(1, -110, 0, 8), Color3.fromRGB(60, 170, 90), function()
		ArenaSocial.ask(answerKind, id .. "_1")
		gone()
	end)
	yes.ZIndex = 57
	local no = ui.btn(f, "DECLINE", UDim2.fromOffset(100, 34), UDim2.new(1, -110, 0, 46), Color3.fromHex("C8323A"), function()
		ArenaSocial.ask(answerKind, id .. "_0")
		gone()
	end)
	no.ZIndex = 57
	ArenaFx.sound("click", nil, 0.6)
	local t0 = os.clock()
	local total = tonumber(a.t) or T.INVITE_TIME
	task.spawn(function()
		while f.Parent do
			local left = total - (os.clock() - t0)
			if left <= 0 then
				gone()
				return
			end
			timer.Text = string.format(if (T :: any).NO_TEXT ~= false then "\u{23F3} %d" else "%ds LEFT", math.ceil(left))
			task.wait(0.25)
		end
	end)
end

------------------------------------------------------------------------------------------------
-- the rival (accepted SQUARE UP)

local function setRival(m: Model?, name: string?)
	rivalModel = m
	ArenaHud.rival = m
	if rivalMarker then
		rivalMarker:Destroy()
		rivalMarker = nil
	end
	if m then
		local head = m:FindFirstChild("Head")
		if head then
			local g = Instance.new("BillboardGui")
			g.Name = "RivalMarker"
			g.Adornee = head :: BasePart
			-- (2 Dec: in pixels over the name plate and PAYBACK, never into them; see ArenaPayback's marker)
			g.Size = UDim2.fromOffset(260, ArenaTagScale.height() + 4 + 28 + 4 + 28)
			g.SizeOffset = Vector2.new(0, 0.5)
			g.StudsOffset = Vector3.new(0, 1.4, 0)
			g.LightInfluence = 0
			g.AlwaysOnTop = false -- (no wallhack)
			g.MaxDistance = 120
			local l = Instance.new("TextLabel")
			l.Size = UDim2.fromOffset(70, 28)
			l.Position = UDim2.new(0.5, -35, 0, 0)
			l.BackgroundColor3 = T.GOLD
			l.TextColor3 = T.INK
			l.Font = Enum.Font.FredokaOne
			l.TextScaled = true
			l.Text = if (T :: any).NO_TEXT ~= false then "\u{2694}" else "VS"
			l.Parent = g
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0.4, 0)
			c.Parent = l
			g.Parent = player:FindFirstChildOfClass("PlayerGui")
			rivalMarker = g
		end
		ArenaFx.banner("SQUARE UP: " .. string.upper(name or ""), T.GOLD, 1.4)
	end
	redrawList()
end

------------------------------------------------------------------------------------------------
-- FIND FIGHTERS (the empty PARTY window's action): the FIGHTERS list blinks gold a few times so the eye finds it
function ArenaSocial.pointAtList()
	local head = list and list:FindFirstChild("TextLabel")
	if not head or not head:IsA("TextLabel") then
		return
	end
	task.spawn(function()
		for _ = 1, 4 do
			head.TextColor3 = T.GOLD
			task.wait(0.25)
			head.TextColor3 = T.BONE
			task.wait(0.2)
		end
	end)
end

------------------------------------------------------------------------------------------------
-- the PARTY window

local function partyWindow()
	local ui = ArenaMenus.ui
	local _, body = ui.frame("PARTY")
	ArenaMenus.setOpen("PARTY")
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, 10)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = body
	if #party.members == 0 then
		-- (2 Dec UI repair) the empty state fills the body, centred: the icon, the heading, the two steps in large
		-- type, and one clear action (FIND FIGHTERS: closes this and points at the FIGHTERS list)
		local box = Instance.new("Frame")
		box.Name = "Empty"
		box.BackgroundTransparency = 1
		box.LayoutOrder = 1
		box.Size = UDim2.new(1, -10, 0, math.max(230, body.AbsoluteSize.Y - 16))
		box.Parent = body
		local bl = Instance.new("UIListLayout")
		bl.Padding = UDim.new(0, 8)
		bl.HorizontalAlignment = Enum.HorizontalAlignment.Center
		bl.VerticalAlignment = Enum.VerticalAlignment.Center
		bl.SortOrder = Enum.SortOrder.LayoutOrder
		bl.Parent = box
		ui.label(box, "\u{1F465}", UDim2.fromOffset(56, 56), UDim2.new()).LayoutOrder = 1
		ui.label(box, "NO PARTY YET", UDim2.new(0.8, 0, 0, 36), UDim2.new(), T.BONE).LayoutOrder = 2
		local t = ui.label(box, "1. Tap a name in FIGHTERS (top right)\n2. Tap INVITE TO PARTY", UDim2.new(0.8, 0, 0, 52), UDim2.new(), T.CYAN, Enum.Font.GothamBold)
		t.TextWrapped = true
		t.LayoutOrder = 3
		local sub = ui.label(box, "Up to " .. T.PARTY_MAX .. " fighters \u{00B7} party members cannot hit each other", UDim2.new(0.8, 0, 0, 20), UDim2.new(), Color3.fromRGB(190, 195, 205), Enum.Font.GothamBold)
		sub.LayoutOrder = 4
		local go = ui.btn(box, "FIND FIGHTERS", UDim2.fromOffset(220, 48), UDim2.new(), Color3.fromRGB(40, 110, 170), function()
			ui.close()
			ArenaMenus.setOpen(nil)
			ArenaSocial.pointAtList()
		end)
		go.LayoutOrder = 5
		return
	end
	local iLead = party.leader == player.UserId
	for i, m in party.members do
		local r = Instance.new("Frame")
		r.LayoutOrder = i
		r.Size = UDim2.new(1, -10, 0, 70)
		r.BackgroundColor3 = Color3.fromRGB(28, 31, 40)
		r.Parent = body
		ui.corner(r, 12)
		ui.stroke(r, if m.leader then T.GOLD else T.CYAN, 2)
		local pic = Instance.new("ImageLabel")
		pic.Size = UDim2.fromOffset(54, 54)
		pic.Position = UDim2.fromOffset(8, 8)
		pic.BackgroundColor3 = Color3.fromRGB(40, 44, 56)
		pic.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(m.uid) .. "&w=150&h=150"
		pic.Parent = r
		ui.corner(pic, 27)
		ui.label(r, (if m.leader then "\u{1F451} " else "") .. tostring(m.name) .. "  \u{00B7}  LV " .. tostring(m.level), UDim2.new(0.6, 0, 0, 30), UDim2.fromOffset(74, 20)).TextXAlignment = Enum.TextXAlignment.Left
		if iLead and m.uid ~= player.UserId then
			ui.btn(r, "KICK", UDim2.fromOffset(100, 40), UDim2.new(1, -112, 0.5, -20), Color3.fromHex("C8323A"), function()
				ArenaSocial.ask("PartyKick", tostring(m.uid))
			end)
		end
	end
	local leave = ui.btn(body, "LEAVE PARTY", UDim2.fromOffset(200, 44), UDim2.new(), Color3.fromHex("C8323A"), function()
		ArenaSocial.ask("PartyLeave", nil)
		ArenaMenus.close()
	end)
	leave.LayoutOrder = 99
end

------------------------------------------------------------------------------------------------

function ArenaSocial.handle(kind: string, a: any)
	if kind == "Card" then
		showCard(a)
	elseif kind == "Invite" then
		invite(a)
	elseif kind == "InviteGone" then
		local f = invitesShown[tostring(a.id)]
		if f then
			invitesShown[tostring(a.id)] = nil
			f:Destroy()
		end
	elseif kind == "Rival" then
		if typeof(a.m) == "Instance" and (a.m :: Instance):IsA("Model") then
			setRival(a.m :: Model, tostring(a.name))
		else
			setRival(nil, nil)
		end
	elseif kind == "PartyState" then
		party = { members = if type(a.members) == "table" then a.members else {}, leader = tonumber(a.leader) or 0 }
		redrawList()
		if ArenaMenus.isOpen("PARTY") then
			partyWindow()
		end
	end
end

function ArenaSocial.start(hud: ScreenGui)
	gui = hud
	buildList()
	ArenaMenus.windows.PARTY = partyWindow
	redrawList()
	Players.PlayerAdded:Connect(redrawList)
	Players.PlayerRemoving:Connect(function()
		task.defer(redrawList)
	end)
	-- levels change on the bodies: a light refresh every few seconds
	task.spawn(function()
		while true do
			task.wait(4)
			redrawList()
			if rivalModel and (not rivalModel.Parent) then
				setRival(nil, nil)
			end
		end
	end)
end

return ArenaSocial
