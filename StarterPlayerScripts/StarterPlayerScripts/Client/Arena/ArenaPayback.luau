--!strict
-- PAYBACK · RUN IT BACK on this screen (V2 spec 3; the server decides everything in Systems/Arena/ArenaPayback).
--   "Payback": a top-centre banner, PAYBACK +$<cash> in red with a heavy black outline and a white "FINISH <NAME>"
--   under it (pops in, fades after 8 s); a small red PAYBACK marker over the target's nameplate
--   (a world BillboardGui that is hidden behind walls: no wallhack) for as long as the objective lasts; and the target
--   is preferred when the fists auto-face (ArenaHud.prefer).
--   "PaybackDone": PAYBACK DONE +$<cash> and a reward sound. "PaybackEnd": the marker goes (target left, time up).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaHud = require(script.Parent:WaitForChild("ArenaHud"))
local ArenaFx = require(script.Parent:WaitForChild("ArenaFx"))
local ArenaTagScale = require(script.Parent:WaitForChild("ArenaTagScale"))
local ArenaLayout = require(script.Parent:WaitForChild("ArenaLayout"))

local ArenaPayback = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local targetId = 0 -- the player's UserId, -1 = a street bot (targetBot), 0 = nobody
local targetBot = "" -- the bot's body name (a new body has the same)
local serial = 0
local untilT = 0
local marker: BillboardGui? = nil
local losRay = RaycastParams.new()
losRay.FilterType = Enum.RaycastFilterType.Exclude

local function label(parent: Instance, text: string, size: UDim2, pos: UDim2, color: Color3, stroke: number): TextLabel
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.Size = size
	l.Position = pos
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.Text = text
	l.TextColor3 = color
	l.TextStrokeTransparency = 1
	local s = Instance.new("UIStroke")
	s.Color = Color3.new(0, 0, 0)
	s.Thickness = stroke
	s.Parent = l
	l.Parent = parent
	return l
end

-- REMATCH (2 Dec, owner): a button under the RUN IT BACK banner while it shows: Y on a computer, SELECT on a pad (DPad Down is TAUNT),
-- or a tap. It asks the server to invite the one who knocked you out; on ACCEPT both go to the quietest spot.
local UserInputService = game:GetService("UserInputService")
local RED = Color3.fromRGB(255, 70, 70)
local rematchBtn: TextButton? = nil
local rematchFor = 0
local function sendRematch()
	local b = rematchBtn
	if not b or not b.Parent or not b.Active or rematchFor == 0 then
		return
	end
	b.Active = false
	b.AutoButtonColor = false
	local l = b:FindFirstChild("Word") :: TextLabel?
	if l then
		l.Text = "SENT \u{2713}"
	end
	ArenaFx.sound("click", nil, 0.5)
	ArenaHud.ask("Rematch", tostring(rematchFor)) -- (2 Dec fix: a bare number never reached the server: ArenaMain.cleanArg takes words only, so it said PLAYER NOT FOUND)
end
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.Y or input.KeyCode == Enum.KeyCode.ButtonSelect then
		sendRematch()
	end
end)

local function rematchButton(parent: Frame, uid: number)
	rematchFor = uid
	local touch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	local b = Instance.new("TextButton")
	b.Name = "Rematch"
	b.AnchorPoint = Vector2.new(0.5, 0)
	b.Position = UDim2.fromScale(0.5, 1.06)
	b.Size = UDim2.fromScale(0.5, 0.5) -- (the banner is small now: the button keeps a size you can tap)
	local minB = Instance.new("UISizeConstraint")
	minB.MinSize = Vector2.new(130, 34)
	minB.Parent = b
	b.BackgroundColor3 = T.INK
	b.BackgroundTransparency = 0.15
	b.Text = ""
	b.ZIndex = 23
	b.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.3, 0)
	c.Parent = b
	local st = Instance.new("UIStroke")
	st.Color = T.GOLD
	st.Thickness = 2
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = b
	local cap = Instance.new("TextLabel")
	cap.Name = "Key"
	cap.AnchorPoint = Vector2.new(0, 0.5)
	cap.Position = UDim2.new(0, 8, 0.5, 0)
	cap.Size = UDim2.fromScale(0.16, 0.74)
	cap.BackgroundColor3 = T.BONE
	cap.TextColor3 = T.INK
	cap.Font = Enum.Font.FredokaOne
	cap.TextScaled = true
	cap.Text = if touch then "\u{1F44A}" elseif UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then "\u{29C9}" else "Y"
	cap.ZIndex = 24
	cap.Visible = true
	cap.Parent = b
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(0.25, 0)
	cc.Parent = cap
	local w = Instance.new("TextLabel")
	w.Name = "Word"
	w.Position = UDim2.fromScale(0.24, 0.12)
	w.Size = UDim2.fromScale(0.72, 0.76)
	w.BackgroundTransparency = 1
	w.Font = Enum.Font.FredokaOne
	w.TextScaled = true
	w.TextXAlignment = Enum.TextXAlignment.Left
	w.TextColor3 = Color3.new(1, 1, 1)
	w.Text = "REMATCH" -- (7 Dec, owner: the word again, the swords alone were confusing)
	w.ZIndex = 24
	w.Parent = b
	b.Activated:Connect(sendRematch)
	rematchBtn = b
end

-- The big two-line banner at the top centre (with the REMATCH button under it when `rematchUid` is given).
local showBanner: (string, string, number, number?, Color3?) -> ()
-- (7 Dec, T.NO_OVERLAP) the PAYBACK banner holds the top of the screen; it waits (at most 10 s) while an offer card or a
-- word banner is up there, and a PAYBACK COMPLETE takes the old banner's place
local function banner(head: string, sub: string, seconds: number, rematchUid: number?, color: Color3?)
	if not (T :: any).NO_OVERLAP then
		showBanner(head, sub, seconds, rematchUid, color)
		return
	end
	local old = gui and gui:FindFirstChild("PaybackBanner")
	if old then
		old:Destroy()
		ArenaLayout.free("top", "payback")
	end
	-- (review fix: it skipped the word banners and sat on top of them; they last about a second, so it waits for them)
	ArenaLayout.whenFree("top", function()
		showBanner(head, sub, seconds, rematchUid, color)
	end, 10)
end
function showBanner(head: string, sub: string, seconds: number, rematchUid: number?, color: Color3?)
	local f = Instance.new("Frame")
	f.Name = "PaybackBanner"
	f.AnchorPoint = Vector2.new(0.5, 0)
	-- (2 Dec, owner: "make RUN IT BACK much smaller") half the old width, under the cash and the goal bar
	f.Position = UDim2.fromScale(0.5, 0.14)
	f.Size = UDim2.fromScale(0.3, 0.085)
	f.BackgroundTransparency = 1
	f.ZIndex = 22
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 5
	ar.Parent = f
	local h = label(f, head, UDim2.fromScale(1, 0.62), UDim2.fromScale(0.5, 0), color or T.GOLD, 4)
	local s = label(f, sub, UDim2.fromScale(0.9, 0.34), UDim2.fromScale(0.5, 0.64), Color3.new(1, 1, 1), 3)
	local scale = Instance.new("UIScale")
	scale.Scale = 1.5
	scale.Parent = f
	if rematchUid and rematchUid > 0 then -- (a bot needs no invitation)
		rematchButton(f, rematchUid)
	end
	f.Parent = gui
	if (T :: any).NO_OVERLAP then
		ArenaLayout.hold("top", "payback", seconds + 0.5, f)
	end
	TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(seconds, function()
		for _, l in { h, s } do
			TweenService:Create(l, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
			local st = l:FindFirstChildOfClass("UIStroke")
			if st then
				TweenService:Create(st, TweenInfo.new(0.4), { Transparency = 1 }):Play()
			end
		end
		task.wait(0.45)
		if rematchBtn and rematchBtn:IsDescendantOf(f) then
			rematchBtn = nil
			rematchFor = 0
		end
		f:Destroy()
	end)
end

local function clearMarker()
	if marker then
		marker:Destroy()
		marker = nil
	end
	ArenaHud.prefer = nil
end

local function bodyOf(id: number, bot: string): Model?
	if id > 0 then
		local p = Players:GetPlayerByUserId(id)
		return p and p.Character
	end
	local bots = workspace:FindFirstChild("ArenaBots")
	local b = bots and bots:FindFirstChild(bot)
	return if b and b:IsA("Model") then b else nil
end
local function targetModel(): Model?
	return bodyOf(targetId, targetBot)
end

-- THE RESPAWN CAMERA starts over the target (7 Dec, owner; ArenaRespawnCam asks): where they were when the server sent
-- the new body, and where they are now as long as their body is on this screen
local aimed: { p: Vector3, id: number, bot: string, at: number }? = nil
function ArenaPayback.aim(a: { [string]: any })
	if typeof(a.p) == "Vector3" then
		aimed = { p = a.p, id = tonumber(a.id) or 0, bot = tostring(a.bot or ""), at = os.clock() }
	end
end
function ArenaPayback.takeAim(): (() -> Vector3)?
	local a = aimed
	aimed = nil
	if not a or os.clock() - a.at > 8 then
		return nil
	end
	return function(): Vector3
		local m = bodyOf(a.id, a.bot)
		local r = m and m:FindFirstChild("HumanoidRootPart")
		if r and r:IsA("BasePart") then
			a.p = r.Position
		end
		return a.p
	end
end

-- The marker follows the target's current body (a new body after a respawn gets it again).
local function tick()
	if targetId == 0 then
		return
	end
	if os.clock() > untilT then
		targetId = 0
		clearMarker()
		return
	end
	local m = targetModel()
	local head = m and m:FindFirstChild("Head")
	if not m or not head or not head:IsA("BasePart") then
		clearMarker()
		return
	end
	ArenaHud.prefer = m
	if marker and marker.Adornee == head then
		-- (2 Dec, owner: "PAYBACK must not glitch through the tags") the marker draws on top of every plate
		-- (AlwaysOnTop: no fight for depth with the name plates), so it hides itself when a wall is between
		local cam = workspace.CurrentCamera
		if cam then
			losRay.FilterDescendantsInstances = { m, player.Character :: Instance }
			local from = cam.CFrame.Position
			local hit = workspace:Raycast(from, (head :: BasePart).Position - from, losRay)
			-- (7 Dec, T.CALM_UI) off on a calm screen: the respawn flight shows its own big PAYBACK sign, one not two
			-- (8 Dec, owner: "PAYBACK not 2 times") hidden while the respawn flight's own PAYBACK sign is up
			marker.Enabled = not ArenaCalm.on() and player:GetAttribute("IntroCam") ~= true and (hit == nil or (hit.Instance:FindFirstAncestorOfClass("Model") ~= nil and (hit.Instance:FindFirstAncestorOfClass("Model") :: Model):FindFirstChildOfClass("Humanoid") ~= nil))
		end
		return
	end
	if marker then
		marker:Destroy()
	end
	local g = Instance.new("BillboardGui")
	g.Name = "PaybackMarker"
	g.Adornee = head
	-- (2 Dec, owner: "PAYBACK glitches through the other tags") the name plate (ArenaTag, 112 px, anchored 1.4 studs
	-- over the head, its bottom on the anchor) is sized in pixels, so a marker placed in studs slid into it with
	-- distance. Every marker now shares the plate's anchor and sits in pixels above it: PAYBACK right over the plate,
	-- VS over PAYBACK, the belt crown at the top right; they can never overlap at any distance.
	g.Size = UDim2.fromOffset(260, ArenaTagScale.height() + 4 + 28)
	g.StudsOffset = Vector3.new(0, 1.4, 0)
	g.SizeOffset = Vector2.new(0, 0.5)
	g.LightInfluence = 0
	g.AlwaysOnTop = true -- (over the plates; tick() hides it behind walls: never a wallhack)
	g.MaxDistance = 150
	g.ResetOnSpawn = false
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromOffset(126, 28)
	l.Position = UDim2.new(0.5, -63, 0, 0)
	l.BackgroundColor3 = T.RED -- (2 Dec, owner: "PAYBACK is RED")
	l.TextColor3 = Color3.new(1, 1, 1)
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.Text = "PAYBACK" -- (7 Dec, owner: the word in red, the target alone was confusing)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 4), UDim.new(0, 4)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
	pad.Parent = l
	l.Parent = g
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.4, 0)
	c.Parent = l
	local s = Instance.new("UIStroke")
	s.Color = T.INK
	s.Thickness = 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = l
	-- (8 Dec, owner's picture, T.PAYBACK_LOOK) the word alone: big red letters with a heavy black outline, no box
	if (T :: any).PAYBACK_LOOK then
		l.BackgroundTransparency = 1
		l.TextColor3 = (T :: any).PAYBACK_LOOK.color
		l.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		s.Thickness = (T :: any).PAYBACK_LOOK.outline
		l.Size = UDim2.fromOffset(176, 36) -- (the word alone reads bigger, as on the picture)
		l.Position = UDim2.new(0.5, -88, 0, -8)
		pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 0), UDim.new(0, 0)
	end
	g.Parent = player:FindFirstChildOfClass("PlayerGui")
	marker = g
end

function ArenaPayback.open(a: { [string]: any })
	targetId = tonumber(a.id) or 0
	targetBot = tostring(a.bot or "")
	if targetId == 0 and targetBot ~= "" then
		targetId = -1
	end
	serial += 1
	untilT = os.clock() + (tonumber(a.t) or T.PAYBACK_TIME)
	clearMarker()
	local id, mine = targetId, serial
	task.spawn(function()
		-- (a phone shows it once you are up: nothing in the middle of the screen while knocked out)
		while ArenaFx.quietKO() do
			task.wait(0.25)
		end
		while player:GetAttribute("IntroCam") == true do
			task.wait(0.25) -- (after the respawn camera has landed)
		end
		if serial == mine and targetId == id and id ~= 0 then
			-- (7 Dec, owner: "PAYBACK still shows twice") the word stays on the red marker over them; the banner only says
			-- who and what it pays (was "PAYBACK +$" over "FINISH <name>")
			banner("FINISH " .. string.upper(tostring(a.name or "")), "+$" .. tostring(a.cash or 0), 8, id, RED)
		end
	end)
end

function ArenaPayback.done(a: { [string]: any })
	targetId = 0
	clearMarker()
	banner("PAYBACK DONE", "+$" .. tostring(a.cash or 0), 2.6)
	ArenaFx.sound("bell", nil, 0.6)
	task.delay(0.15, ArenaFx.sound, "cash", nil, 0.6)
end

function ArenaPayback.stop()
	targetId = 0
	clearMarker()
end

function ArenaPayback.start(parent: ScreenGui)
	gui = parent
	RunService.Heartbeat:Connect(function()
		local ok, err = pcall(tick)
		if not ok then
			warn("[ArenaPayback] " .. tostring(err))
		end
	end)
end

return ArenaPayback
