--!strict
-- GET BACKUP (owner 2 Dec, from SQUARE UP's phone screenshot): after your first respawn a card slides in on the right:
-- the PARTY icon, "GET BACKUP", "+$500 EACH", a green INVITE button (Roblox's own friend invite), a bar that runs
-- down while it shows, and a red X. The server pays the inviter when a friend joins from the invite (ArenaBackup).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaLayout = require(script.Parent:WaitForChild("ArenaLayout"))

local ArenaBackupUI = {}

local player = Players.LocalPlayer
local SHOW = 15 -- s on screen
local GOLD = Color3.fromRGB(255, 200, 61)
local INK = Color3.fromRGB(20, 22, 28)

local current: ScreenGui? = nil

local function corner(p: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(r, 0)
	c.Parent = p
end

local function stroke(p: Instance, color: Color3, th: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = th
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p
end

local function label(parent: Instance, t: string, size: UDim2, pos: UDim2, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextColor3 = color
	l.TextStrokeColor3 = INK
	l.TextStrokeTransparency = 0
	l.Text = t
	l.Parent = parent
	return l
end

function ArenaBackupUI.close()
	local g = current
	current = nil
	if g then
		local card = g:FindFirstChild("Card") :: Frame?
		if card then
			TweenService:Create(card, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.new(1.6, 0, 0.5, 0) }):Play()
		end
		task.delay(0.3, function()
			g:Destroy()
		end)
	end
end

local showCard: (any) -> ()
-- (7 Dec, T.NO_OVERLAP) the GET BACKUP card waits (at most 30 s) while an offer card is up, and holds the right side
function ArenaBackupUI.show(a: any)
	if (T :: any).NO_OVERLAP and ArenaLayout.busy("top") then
		ArenaLayout.whenFree("top", function()
			ArenaBackupUI.show(a)
		end, 30)
		return
	end
	showCard(a)
end
function showCard(a: any)
	ArenaBackupUI.close()
	local cash = tonumber(type(a) == "table" and a.cash or nil) or 500
	local g = Instance.new("ScreenGui")
	g.Name = "GetBackup"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.DisplayOrder = 5
	pcall(function()
		(g :: any).ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	end)
	-- the card: right side, a little above the middle (the reference's place), sized from the screen height
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(1, 0.5)
	card.Position = UDim2.new(1.6, 0, 0.47, 0)
	card.Size = UDim2.fromScale(0.3, 0.3)
	card.BackgroundColor3 = INK
	card.BackgroundTransparency = 0.05
	card.Parent = g
	corner(card, 0.08)
	stroke(card, GOLD, 4)
	local cap = Instance.new("UISizeConstraint") -- (2 Dec: never huge on a big screen)
	cap.MaxSize = Vector2.new(400, 186)
	cap.Parent = card
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 2.15
	ar.DominantAxis = Enum.DominantAxis.Height
	ar.Parent = card
	-- the icon (the PARTY art, else two faces)
	local iconBox = Instance.new("Frame")
	iconBox.Size = UDim2.fromScale(0.27, 0.56)
	iconBox.Position = UDim2.fromScale(0.04, 0.1)
	iconBox.BackgroundColor3 = Color3.fromRGB(34, 40, 56)
	iconBox.Parent = card
	corner(iconBox, 0.2)
	stroke(iconBox, Color3.fromRGB(70, 80, 100), 2)
	local art = (T.ART :: any).party
	if type(art) == "number" and art > 0 then
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(0.86, 0.86)
		img.Position = UDim2.fromScale(0.07, 0.07)
		img.ScaleType = Enum.ScaleType.Fit
		img.Image = "rbxassetid://" .. art
		img.Parent = iconBox
	else
		local e = label(iconBox, "\u{1F465}", UDim2.fromScale(0.8, 0.8), UDim2.fromScale(0.1, 0.1), Color3.new(1, 1, 1))
		e.TextXAlignment = Enum.TextXAlignment.Center
	end
	-- (7 Dec, owner: no words) two friends, the money, a green plus
	local signs = (T :: any).NO_TEXT ~= false
	if signs then
		label(card, "+$" .. cash, UDim2.fromScale(0.55, 0.3), UDim2.fromScale(0.38, 0.12), GOLD)
	else
		label(card, "GET BACKUP", UDim2.fromScale(0.6, 0.2), UDim2.fromScale(0.35, 0.08), GOLD)
		label(card, "+$" .. cash .. " EACH", UDim2.fromScale(0.5, 0.15), UDim2.fromScale(0.35, 0.3), Color3.new(1, 1, 1))
	end
	-- INVITE
	local invite = Instance.new("TextButton")
	invite.Name = "Invite"
	invite.Size = UDim2.fromScale(0.5, 0.38)
	invite.Position = UDim2.fromScale(0.45, 0.52)
	invite.BackgroundColor3 = Color3.fromRGB(46, 170, 70)
	invite.AutoButtonColor = true
	invite.Text = ""
	invite.Parent = card
	corner(invite, 0.18)
	stroke(invite, GOLD, 3)
	local il = label(invite, if signs then "\u{1F465} +" else "INVITE", UDim2.fromScale(0.7, 0.5), UDim2.fromScale(0.15, 0.25), Color3.new(1, 1, 1))
	il.TextXAlignment = Enum.TextXAlignment.Center
	invite.Activated:Connect(function()
		pcall(function()
			local options = Instance.new("ExperienceInviteOptions")
			options.PromptMessage = "Get backup in " .. T.GAME_NAME .. "!"
			options.LaunchData = tostring(player.UserId) -- (the server pays this player when a friend joins with it)
			if SocialService:CanSendGameInviteAsync(player) then
				SocialService:PromptGameInvite(player, options)
			end
		end)
	end)
	-- the time bar under the icon
	local track = Instance.new("Frame")
	track.Size = UDim2.fromScale(0.36, 0.07)
	track.Position = UDim2.fromScale(0.04, 0.76)
	track.BackgroundColor3 = Color3.fromRGB(40, 44, 56)
	track.Parent = card
	corner(track, 1)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = GOLD
	fill.Parent = track
	corner(fill, 1)
	-- the red X, over the card's top-right corner
	local x = Instance.new("TextButton")
	x.Name = "Close"
	x.AnchorPoint = Vector2.new(0.5, 0.5)
	x.Size = UDim2.fromScale(0.22, 0.48)
	x.Position = UDim2.fromScale(0.98, 0.04)
	x.BackgroundColor3 = Color3.fromRGB(214, 34, 40)
	x.Text = ""
	x.Parent = card
	corner(x, 0.22)
	stroke(x, INK, 3)
	local xl = label(x, "X", UDim2.fromScale(0.7, 0.7), UDim2.fromScale(0.15, 0.15), Color3.new(1, 1, 1))
	xl.TextXAlignment = Enum.TextXAlignment.Center
	x.Activated:Connect(ArenaBackupUI.close)
	-- (2 Dec, owner: "keybinds to close GET BACKUP") C or Backspace on a computer, SELECT on a pad; the key shows on
	-- a small cap under the X (no cap on a phone: tap the X)
	-- (2 Dec, owner: "no computer keys on GET BACKUP on a phone/tablet") a touch screen without a mouse shows no cap
	-- (tablets can report a keyboard)
	local touchOnly = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	local pad = UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled
	if not touchOnly and (UserInputService.KeyboardEnabled or pad) then
		local cap = Instance.new("TextLabel")
		cap.AnchorPoint = Vector2.new(0.5, 0)
		cap.Size = UDim2.fromScale(0.5, 0.42)
		cap.Position = UDim2.fromScale(0.5, 0.86)
		cap.BackgroundColor3 = Color3.fromRGB(240, 234, 220)
		cap.TextColor3 = INK
		cap.Font = Enum.Font.FredokaOne
		cap.TextScaled = true
		cap.Text = if pad then "\u{29C9}" else "C"
		cap.Parent = x
		corner(cap, 0.25)
		stroke(cap, INK, 2)
	end
	g.Parent = player:WaitForChild("PlayerGui")
	current = g
	ArenaLayout.hold("side", "backup", nil, g)
	TweenService:Create(card, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(0.97, 0, 0.47, 0) }):Play()
	TweenService:Create(fill, TweenInfo.new(SHOW, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 1) }):Play()
	task.delay(SHOW, function()
		if current == g then
			ArenaBackupUI.close()
		end
	end)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not current then
		return
	end
	local k = input.KeyCode
	if k == Enum.KeyCode.C or k == Enum.KeyCode.Backspace then
		ArenaBackupUI.close()
	elseif k == Enum.KeyCode.ButtonSelect then
		-- (SELECT is REMATCH while that button shows: it wins)
		local pg = player:FindFirstChildOfClass("PlayerGui")
		if not (pg and pg:FindFirstChild("Rematch", true)) then
			ArenaBackupUI.close()
		end
	end
end)

return ArenaBackupUI
