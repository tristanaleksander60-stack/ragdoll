--!strict
-- Audit area 1 (docs/RESEARCH_FIRST_SESSION.md: the top ragdoll games show a new player a bare
-- screen, one objective at a time, and bring the rest of the HUD in at about 90 s). For a newcomer
-- (server attribute Newcomer: under Config.NEWCOMER_SECONDS played in all), on every platform:
--   * one objective line at the top, walking the lab's best moments in the order players find them:
--     knock a dummy over, fire yourself from the cannon, ride the wrecking ball, open WEAPONS;
--   * the machine the line is about wears a soft pulsing yellow outline (no arrows across the map);
--   * until the reveal (Config.QUIET_START, at least FirstVisit.MIN_QUIET after the flow starts) the
--     launcher columns (PC) or SHOP/MENU (phone), the key chips, LAB VIEW, the replay button, the
--     long help line, the lab's signs, dummy chatter and the news toasts wait; then they come in one
--     piece at a time (key chips last);
--   * news and tips wait for the reveal (Client/Notify, V6-1), rewards come one at a time; toasts
--     sit below the line (Toast.setGoalTop), never on it.
-- The HUD is held from the first frame and let go at once when the server says "not a newcomer",
-- so a returning player never sees it vanish, and a newcomer never sees it flash.
-- Step completion comes from the server (player attributes): Takedowns, CannonShots (Playground's
-- cannon) and ThrownBy_SwingBall (the wrecking ball's throwOnTouch). Config.FIRST_VISIT switches
-- it all off.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UI = ReplicatedStorage:WaitForChild("LihFolkUI")
local Theme = require(UI:WaitForChild("LihFolkUITheme")) :: any
local Controller = require(UI:WaitForChild("LihFolkUIController")) :: any

local Client = script.Parent
local HudSlots = require(Client:WaitForChild("HudSlots"))
local ViewMode = require(Client:WaitForChild("ViewMode"))
local Toast = require(Client:WaitForChild("Toast")) :: any

local FirstVisit = {}

FirstVisit.GIVE_UP = 300 -- s: the line goes away after this whatever is left
FirstVisit.MIN_QUIET = 45 -- s: a flow that starts late (slow load) still gets this much quiet
FirstVisit.STUCK_AFTER = 20 -- s in one step before the line adds a nudge (V8-0.4)
FirstVisit.SKIP_AFTER = 45 -- s in one step before it moves on by itself (V8-0.4)
-- (GUIDE_FAST, owner 1 Dec "fix the most important things before the ads": in 401 live visits half of those who left after
-- their first KOs (90 of 178) left with the guide's line still on screen, those who stayed almost never (1 of 143). A step
-- now nudges after 10 s and moves on after 20 s, so nobody waits on a line they do not get.)
if (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")) :: any).GUIDE_FAST then
	FirstVisit.STUCK_AFTER = 10
	FirstVisit.SKIP_AFTER = 20
end
FirstVisit.REVEAL_GAP = 5 -- s between the pieces of the reveal (left, right, then the key chips at 2x)
FirstVisit.ANSWER_WAIT = 20 -- s: no server answer by then = treated as a returning player
FirstVisit.PHONE_HELD = { "Shop", "Menu" } -- the phone's launchers held with the rest
FirstVisit.STEPS = table.freeze({
	{ id = "Takedown", text = "Knock a ragdoll over!", pad = "Knock a dummy over! (R2)" },
	-- (NOW 7, owner 26 Nov 2026: grab and throw, and the MAPS board, are tutorial steps too.)
	{ id = "Throw", text = "GRAB a ragdoll and THROW it!", pad = "GRAB a dummy (X) and THROW it!", attr = "ClientThrows" },
	{ id = "Cannon", text = "Fire yourself from the CANNON", target = "CannonPad", glow2 = "CannonModel", attr = "CannonShots" },
	{ id = "Wrecking", text = "Get hit by the WRECKING BALL", target = "SwingBall", attr = "ThrownBy_SwingBall" },
	{ id = "Weapons", text = "Open WEAPONS for more", pad = "Open WEAPONS for more (Y)" },
	{ id = "Maps", text = "Walk to the MAPS board", pad = "Walk to the MAPS board" },
})
-- (FIRST_2_MIN, Config.FIRST_TWO: the grab, the cannon and the wrecking ball are taught by TRY at the machines now: Client/FirstTwo.)
if (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")) :: any).FIRST_TWO then
	local kept = {}
	for _, s in FirstVisit.STEPS do
		-- (C2_GRAB_NEXT, ANATOMY_PLAN C2: 48 % of phone newcomers left 8-26 s after the first KO with no next thing on
		-- screen; the grab-and-throw step stays as the one line right after the first knock-over)
		if (s.id ~= "Throw" or (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")) :: any).C2_GRAB_NEXT) and s.id ~= "Cannon" and s.id ~= "Wrecking" then
			table.insert(kept, s)
		end
	end
	FirstVisit.STEPS = table.freeze(kept) :: any
end
-- (NEXT_GOAL_LINE, owner 29 Nov "the next goal after the first KO's": right after the first knock-over the line points at
-- the next weapon, counting down live ("Knock 2 more over: unlock the REVOLVER!"), twice, before the grab lesson.)
if (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")) :: any).NEXT_GOAL_LINE then
	local list = {}
	for _, s in FirstVisit.STEPS do
		table.insert(list, s)
		if s.id == "Takedown" then
			table.insert(list, { id = "Unlock", text = "" })
			table.insert(list, { id = "Unlock2", text = "" })
			-- (CREATURE_STEP, owner 29 Nov "find something else": in 260 visits the ones who stayed 5+ min used the creatures
			-- (mole 80% vs 50%, washer 30% vs 9%, slingshot 24% vs 6%), found after 1.5-4 min; the guide now points at one.)
		end
		-- (29 Nov guide review: after the grab-and-throw lesson, not before it; feeding works by the creature's button too)
		if s.id == "Throw" and (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")) :: any).CREATURE_STEP then
			table.insert(list, { id = "Creature", text = "Feed a ragdoll to a creature!", pad = "Feed a ragdoll to a creature!", attr = "CreatureUses" })
		end
	end
	FirstVisit.STEPS = table.freeze(list) :: any
end
-- The next weapon and the line for it (nil when every one is yours).
local function goalLine(): (any?, string)
	local NextGoal = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("NextGoal")) :: any
	local owned: { [string]: boolean } = {}
	local raw = Players.LocalPlayer:GetAttribute("Owned")
	if type(raw) == "string" then
		for id in string.gmatch(raw, "[^,]+") do
			owned[id] = true
		end
	end
	local td = (Players.LocalPlayer:GetAttribute("Takedowns") :: number?) or 0
	local toy = NextGoal.of(td, owned)
	if not toy then
		return nil, ""
	end
	local left = math.max(1, toy.unlockAt - td)
	return toy, string.format("Knock %d more over: unlock the %s!", left, string.upper(toy.short))
end

local player = Players.LocalPlayer

-- The player's own lab: the Playground folder whose plot the player owns (Lab sets the plot
-- folder's Owner and the player's LabOrigin; the Playground lab sits on that origin).
local function myLab(): Instance?
	local pg = Workspace:FindFirstChild("Playground")
	if not pg then
		return nil
	end
	local origin = player:GetAttribute("LabOrigin")
	local best, bestD = nil, math.huge
	for _, f in pg:GetChildren() do
		if f.Name ~= "Plaza" and f.Name ~= "Labs" then
			if f:GetAttribute("Owner") == player.UserId then
				return f
			end
			local pad = f:FindFirstChild("CannonPad")
			if typeof(origin) == "Vector3" and pad and pad:IsA("BasePart") then
				local d = Vector2.new(pad.Position.X - origin.X, pad.Position.Z - origin.Z).Magnitude
				if d < bestD then
					best, bestD = f, d
				end
			end
		end
	end
	return if bestD < 400 then best else nil
end

local function onPad(): boolean
	return UserInputService.GamepadEnabled and not UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function phone(): boolean
	local cam = Workspace.CurrentCamera
	local v = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	return UserInputService.TouchEnabled and math.min(v.X, v.Y) < 600
end

local function buildLine(): (ScreenGui, TextLabel)
	local gui = Instance.new("ScreenGui")
	gui.Name = "FirstVisitGoal"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 8
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local pill = Instance.new("TextLabel")
	pill.Name = "Goal"
	pill.AnchorPoint = Vector2.new(0.5, 0)
	-- (A phone keeps its top-left counter: the line goes under it.)
	pill.Position = UDim2.new(0.5, 0, 0, if phone() then 48 else 14)
	pill.Size = UDim2.fromOffset(200, 40)
	pill.BackgroundColor3 = Theme.Palette.dusk or Color3.fromRGB(23, 25, 30)
	pill.BackgroundTransparency = 0.12
	pill.TextColor3 = Color3.fromRGB(245, 244, 240)
	pill.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
	pill.TextSize = 20
	pill.Text = ""
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = pill
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(240, 196, 70)
	stroke.Thickness = 1.5
	stroke.Transparency = 0.2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = pill
	-- (23 Nov 2026, owner: no mission line on the screen; the rest of the first visit runs on.)
	local unseen = Instance.new("Frame")
	unseen.Name = "Unseen"
	unseen.BackgroundTransparency = 1
	unseen.Visible = false
	unseen.Size = UDim2.fromScale(1, 1)
	unseen.Parent = gui
	-- (FTUE_LINE_NEW, phase B 1: the guide line was hidden for everyone (owner 23 Nov: no clutter), and the blind newcomer
	-- score named it the lowest point (5.8: "no single goal says shoot the dummy"). This flow only runs for a NEW player,
	-- so the line shows for them only: during the first 3 minutes or until 3 KOs, whichever comes first; then it goes for
	-- good. Everyone else still sees no mission line.)
	if (Config :: any).FTUE_LINE_NEW then
		unseen.Visible = true
		local t0 = os.clock()
		local td0 = (player:GetAttribute("Takedowns") :: number?) or 0
		task.spawn(function()
			while unseen.Parent and unseen.Visible do
				local td = (player:GetAttribute("Takedowns") :: number?) or 0
				if os.clock() - t0 > 180 or td - td0 >= 3 then
					unseen.Visible = false
					break
				end
				task.wait(0.5)
			end
		end)
	end
	pill.Parent = unseen
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui, pill
end

-- Sets the line's text and fits the pill to it: never wider than the screen less 16 px a side,
-- the text shrinking down to 14 px before that (narrow phones).
local function setText(pill: TextLabel, text: string)
	pill.Text = text
	local gui = pill:FindFirstAncestorOfClass("ScreenGui") :: ScreenGui
	local maxW = math.max(160, gui.AbsoluteSize.X - 32)
	local size = 20
	local w = 0
	while true do
		local params = Instance.new("GetTextBoundsParams")
		params.Text = text
		params.Font = pill.FontFace
		params.Size = size
		params.Width = 10000
		local ok, b = pcall(TextService.GetTextBoundsAsync, TextService, params)
		w = (if ok then b.X else #text * size * 0.55) + 36
		if w <= maxW or size <= 14 then
			break
		end
		size -= 1
	end
	pill.TextSize = size
	pill.TextWrapped = w > maxW
	pill.Size = UDim2.fromOffset(math.min(w, maxW), if w > maxW then 58 else 40)
end

local function glow(target: Instance?): Highlight?
	if not target then
		return nil
	end
	local h = Instance.new("Highlight")
	h.Name = "FirstVisitGlow"
	h.FillTransparency = 0.85
	h.FillColor = Color3.fromRGB(255, 205, 70)
	h.OutlineColor = Color3.fromRGB(255, 205, 70)
	h.OutlineTransparency = 0.1
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Adornee = target
	h.Parent = target
	-- (A slow pulse: it catches the eye without shouting.)
	TweenService:Create(h, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { OutlineTransparency = 0.7, FillTransparency = 0.95 }):Play()
	return h
end

-- The HUD hold: PC (HudV3 columns and chips) and phone (the kit's SHOP/MENU launchers).
local hud: any = nil
local function holdHud(on: boolean, which: string?)
	if hud and hud.hold then
		if which == nil or which == "Left" then
			hud.hold("Left", on)
		end
		if which == nil or which == "Right" then
			hud.hold("Right", on)
		end
		if which == nil or which == "Chips" then
			hud.hold("Chips", on)
		end
	end
	if which == nil or which == "Left" then
		for _, label in FirstVisit.PHONE_HELD do
			pcall(Controller.setHudShown, label, not on)
		end
	end
end

function FirstVisit.start()
	if not (Config :: any).FIRST_VISIT then
		return
	end
	local ok, HudV3 = pcall(function()
		return require(Client:WaitForChild("HudV3", 5)) :: any
	end)
	hud = if ok then HudV3 else nil
	-- Held from the first frame: a newcomer never sees the HUD flash, a returning player gets it
	-- back the moment the server answers (usually well under a second).
	HudSlots.setNewcomerUntil(math.huge)
	holdHud(true)
	local t0 = os.clock()
	while player:GetAttribute("Newcomer") == nil and os.clock() - t0 < FirstVisit.ANSWER_WAIT do
		task.wait(0.1)
	end
	if player:GetAttribute("Newcomer") ~= true then
		HudSlots.setNewcomerUntil(0)
		holdHud(false)
		return
	end
	-- (V8-0.4: one reveal number, QUIET_START; the late-start floor made the real reveal 48-55 s.)
	local revealAt = if (Config :: any).V8_ONE_VOICE then Config.QUIET_START else math.max(Config.QUIET_START, time() + FirstVisit.MIN_QUIET)
	HudSlots.setNewcomerUntil(revealAt)
	-- (For modules that cannot require HudSlots: DummyLife, ProgressUI.)
	player:SetAttribute("NewcomerUntil", revealAt)
	-- (FIRST_FACE_BODY, NEXT WORK 1b(i): 42 % of early phone leavers never shot; on a fresh phone the first view after the
	-- intro faced the leaderboards with no ragdoll in sight (the nearest 16 studs off, behind). Once, when the camera
	-- is the player's own again, the player turns to the nearest standing or walking ragdoll within 60 studs, so the
	-- first thing on screen is something to shoot.)
	if (Config :: any).FIRST_FACE_BODY then
		task.spawn(function()
			local t1 = os.clock()
			local cam = Workspace.CurrentCamera
			while os.clock() - t1 < 30 and not (cam and cam.CameraType == Enum.CameraType.Custom and player.Character and player.Character:FindFirstChild("HumanoidRootPart")) do
				task.wait(0.25)
				cam = Workspace.CurrentCamera
			end
			task.wait(0.5)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local dummies = Workspace:FindFirstChild("Dummies")
			if not (root and root:IsA("BasePart") and dummies and cam) then
				return
			end
			local best, bestD = nil, 60
			for _, d in dummies:GetChildren() do
				local p = d:FindFirstChild("UpperTorso")
				local rs = d:GetAttribute("RagdollState")
				if p and p:IsA("BasePart") and (rs == "Standing" or rs == "Walking") and d:GetAttribute("Vital") ~= "Dead" then
					local dd = (p.Position - root.Position).Magnitude
					if dd < bestD then
						best, bestD = p, dd
					end
				end
			end
			if best then
				local flat = Vector3.new(best.Position.X, root.Position.Y, best.Position.Z)
				if (flat - root.Position).Magnitude > 0.5 then
					root.CFrame = CFrame.lookAt(root.Position, flat)
					local back = (root.Position - flat).Unit
					-- (CAM_SET: a plain CFrame write is put back by the engine camera)
					;(require(script.Parent:WaitForChild("SpawnCamera")) :: any).set(CFrame.lookAt(root.Position + back * 10 + Vector3.new(0, 3, 0), best.Position))
				end
			end
		end)
	end


	-- The lab's signs (today's machine, NEW tags) wait too: the first screen is the dummies.
	local hiddenSigns: { BillboardGui } = {}
	local hiddenLight: { BasePart } = {}
	-- The reveal is scheduled first, so nothing below can leave the HUD held for good. It comes in
	-- piece by piece (research: one new thing at a time): the signs and the left cards, the right
	-- column REVEAL_GAP later, the key chips last.
	task.delay(math.max(0, revealAt - time()), function()
		for _, s in hiddenSigns do
			if s.Parent then
				s.Enabled = true
			end
		end
		for _, p in hiddenLight do
			if p.Parent then
				p.LocalTransparencyModifier = 0
			end
		end
		holdHud(false, "Left")
		HudSlots.newcomerChanged:Fire() -- (LAB VIEW and the rest place themselves again)
		pcall(function()
			-- (The help line grows back to its full text with the HUD.)
			local Poke = require(Client:WaitForChild("PokeController")) :: any
			if Poke.refreshHelp then
				Poke.refreshHelp()
			end
		end)
		task.wait(FirstVisit.REVEAL_GAP)
		holdHud(false, "Right")
		task.wait(FirstVisit.REVEAL_GAP * 2)
		holdHud(false, "Chips")
	end)
	local pgFolder = Workspace:FindFirstChild("Playground")
	for _, d in if pgFolder then pgFolder:GetDescendants() else {} do
		if d:IsA("BillboardGui") and d.Name == "ZoneSign" and d.Enabled then
			d.Enabled = false
			table.insert(hiddenSigns, d)
		elseif d:IsA("BasePart") and d.Name == "TodayLight" then
			d.LocalTransparencyModifier = 1
			table.insert(hiddenLight, d)
		end
	end

	local gui, line = buildLine()
	Toast.setGoalTop(function(): number
		if not line.Parent or not line.Visible then
			return 0
		end
		return line.Position.Y.Offset + line.AbsoluteSize.Y + 8
	end)
	local wanted = "" -- the step text as written (the pill shows it, fitted)
	local function refit()
		line.Position = UDim2.new(0.5, 0, 0, if phone() then 48 else 14)
		if wanted ~= "" then
			setText(line, wanted)
		end
	end
	local cam = Workspace.CurrentCamera
	local viewConn = if cam then cam:GetPropertyChangedSignal("ViewportSize"):Connect(refit) else nil
	local function say(text: string)
		wanted = text
		line.Visible = true
		setText(line, text)
	end

	local started = time()
	local ok2, err = pcall(function()
		for _, step in FirstVisit.STEPS do
			-- (The Weapons step waits for the HUD: WEAPONS is the thing it points at.)
			if step.id == "Weapons" and time() < revealAt + 1 then
				line.Visible = false
				task.wait(math.max(0, revealAt + 1 - time()))
			end
			-- (The lab streams in: look again for a while before giving a machine up; the line hides
			-- while it looks.)
			local target: Instance? = nil
			if step.id == "Maps" then
				local me = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				local bestD = 400
				for _, sc in game:GetService("CollectionService"):GetTagged("MapBoardScreen") do
					if sc:IsA("BasePart") and me and me:IsA("BasePart") and (sc.Position - me.Position).Magnitude < bestD then
						target, bestD = sc.Parent or sc, (sc.Position - me.Position).Magnitude
					end
				end
				if not target then
					continue
				end
			end
			if step.id == "Creature" then
				-- (the nearest creature of the lab, by its CreatureLife tag)
				local me = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				local bestD = 260
				for _, c in game:GetService("CollectionService"):GetTagged("CreatureLife") do
					if c:IsA("Model") and c.Parent and me and me:IsA("BasePart") then
						local d = (c:GetPivot().Position - me.Position).Magnitude
						if d < bestD then
							target, bestD = c, d
						end
					end
				end
				if not target then
					continue
				end
			end
			if step.target then
				local waitUntil = os.clock() + 15
				repeat
					local lab = myLab()
					target = if lab then lab:FindFirstChild(step.target, true) else nil
					if not target then
						line.Visible = false
						task.wait(0.5)
					end
				until target or os.clock() > waitUntil
				if not target then
					continue -- (no such machine here)
				end
			end
			local padNow = onPad()
			gui:SetAttribute("Step", step.id) -- (GUIDE_FAST: SessionClient reports which line was on screen at the leave)
			local unlockStep = step.id == "Unlock" or step.id == "Unlock2"
			local goalToy: any = nil
			local goalText = ""
			if unlockStep then
				goalToy, goalText = goalLine()
				if not goalToy then
					continue
				end
				say(goalText)
			else
				say(if padNow and step.pad then step.pad else step.text)
			end
			-- (UI audit 21 Nov 2026: on a touch screen the first step is TouchShoot's "TAP A DUMMY!" hand over
			-- the dummy itself; the same words at the top too were the same order twice. The nudge still
			-- brings the line if the step drags on.)
			if step.id == "Takedown" and ViewMode.isTouch() and not padNow then
				line.Visible = false
			end
			-- (GUIDE_GLOW_TARGET, phase D 1 from the blind newcomer scores: the first step said "follow the glow" but had no
			-- target, so nothing glowed. Now the nearest standing ragdoll within 60 studs glows for the Takedown step
			-- (standing or walking: most lab bodies walk).)
			local function nearestBody(): Instance?
				local me = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				local dummies = Workspace:FindFirstChild("Dummies")
				local best, bestD = nil, 60
				if me and me:IsA("BasePart") and dummies then
					for _, d in dummies:GetChildren() do
						local p = d:FindFirstChild("LowerTorso")
						local rs = d:GetAttribute("RagdollState")
						if p and p:IsA("BasePart") and (rs == "Standing" or rs == "Walking") and d:GetAttribute("Vital") ~= "Dead" then
							local dd = (p.Position - me.Position).Magnitude
							if dd < bestD then
								best, bestD = d, dd
							end
						end
					end
				end
				return best
			end
			local glowsBody = step.id == "Takedown" and not target and (Config :: any).GUIDE_GLOW_TARGET
			if glowsBody then
				target = nearestBody()
			end
			-- (a body's glow is stronger than a machine's: a yellow fill over a white body, drawn through walls and
			-- the player's own avatar, since a walking body is often behind something)
			local function bodyGlow(b: Instance?): Highlight?
				local h = glow(b)
				if h then
					h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					h.FillTransparency = 0.45
					h.OutlineTransparency = 0
					h:SetAttribute("Body", true)
					TweenService:Create(h, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { FillTransparency = 0.75, OutlineTransparency = 0.2 }):Play()
					-- (GUIDE_GLOW_ARROW, blind score 6.3: pale yellow on a pale-grey body read weakly, and a body behind
					-- something had nothing to follow. A warm orange-gold fill and a bouncing arrow over its head, drawn
					-- on top of everything, so it is found from across the lab; it goes with the glow.)
					if (Config :: any).GUIDE_GLOW_ARROW and b then
						h.FillColor = Color3.fromRGB(255, 170, 30)
						h.OutlineColor = Color3.fromRGB(255, 230, 120)
						h.FillTransparency = 0.3
						TweenService:Create(h, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { FillTransparency = 0.6, OutlineTransparency = 0.1 }):Play()
						-- (a gold gem over its head, spinning and bobbing: a part INSIDE the body's model, so the glow (drawn
						-- on top) carries it through walls too. A world BillboardGui did not draw here.)
						local gem = Instance.new("Part")
						gem.Name = "FirstVisitArrow"
						gem.Size = Vector3.new(0.8, 0.8, 0.8)
						gem.Material = Enum.Material.Neon
						gem.Color = Color3.fromRGB(255, 185, 40)
						gem.Anchored, gem.CanCollide, gem.CanQuery, gem.CanTouch, gem.CastShadow = true, false, false, false, false
						gem.Parent = b
						-- (round 3, blind score 7.1: "off-screen targets give no direction": a gold arrow at the screen's edge
						-- points to the glowing body whenever it is not on screen)
						local edgeGui = Instance.new("ScreenGui")
						edgeGui.Name = "FirstVisitEdge"
						edgeGui.IgnoreGuiInset = true
						edgeGui.ResetOnSpawn = false
						edgeGui.DisplayOrder = 5
						-- (round 4, blind 7.5: "the edge arrow is small and thin on a phone": 80 px on a dark round
						-- backing, pulsing, so it reads on the pale plaza)
						local edge = Instance.new("TextLabel")
						edge.AnchorPoint = Vector2.new(0.5, 0.5)
						edge.Size = UDim2.fromOffset(80, 80)
						edge.BackgroundColor3 = Color3.fromRGB(30, 22, 10)
						edge.BackgroundTransparency = 0.25
						edge.Font = Enum.Font.FredokaOne
						edge.TextScaled = true
						edge.Text = "\u{2192}"
						edge.TextColor3 = Color3.fromRGB(255, 195, 50)
						edge.TextStrokeTransparency = 0
						edge.TextStrokeColor3 = Color3.fromRGB(80, 40, 0)
						edge.Visible = false
						local round = Instance.new("UICorner")
						round.CornerRadius = UDim.new(0.5, 0)
						round.Parent = edge
						local ring = Instance.new("UIStroke")
						ring.Color = Color3.fromRGB(255, 195, 50)
						ring.Thickness = 3
						ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
						ring.Parent = edge
						local pulse = Instance.new("UIScale")
						pulse.Parent = edge
						TweenService:Create(pulse, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.15 }):Play()
						edge.Parent = edgeGui
						edgeGui.Parent = player:FindFirstChildOfClass("PlayerGui")
						local spin = RunService.RenderStepped:Connect(function()
							local owner = gem.Parent
							local hd = owner and owner:FindFirstChild("Head")
							if hd and hd:IsA("BasePart") then
								local t = os.clock()
								gem.CFrame = CFrame.new(hd.Position + Vector3.new(0, 3 + math.sin(t * 5) * 0.4, 0)) * CFrame.Angles(0, t * 2.5, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45))
								local cam = Workspace.CurrentCamera
								if cam then
									local v, on = cam:WorldToViewportPoint(hd.Position)
									if on and v.Z > 0 then
										edge.Visible = false
									else
										local vs = cam.ViewportSize
										local c = vs / 2
										local dir = Vector2.new(v.X, v.Y) - c
										if v.Z < 0 then
											dir = -dir
										end
										dir = if dir.Magnitude > 1 then dir.Unit else Vector2.new(0, 1)
										local reach = math.min((vs.X / 2 - 70) / math.max(math.abs(dir.X), 0.001), (vs.Y / 2 - 70) / math.max(math.abs(dir.Y), 0.001))
										local at = c + dir * reach
										edge.Position = UDim2.fromOffset(at.X, at.Y)
										edge.Rotation = math.deg(math.atan2(dir.Y, dir.X))
										edge.Visible = true
									end
								end
							end
						end)
						h.Destroying:Connect(function()
							spin:Disconnect()
							gem:Destroy()
							edgeGui:Destroy()
						end)
					end
				end
				return h
			end
			local hl = if glowsBody then bodyGlow(target) else glow(target)
			local lastPick = time()
			local lab = myLab()
			local hl2 = if step.glow2 and lab then glow(lab:FindFirstChild(step.glow2, true)) else nil
			local startCount = if step.attr then ((player:GetAttribute(step.attr) :: number?) or 0) else 0
			local startTakedowns = (player:GetAttribute("Takedowns") :: number?) or 0
			local done = false
			-- (V8-0.4: per step, a nudge at STUCK_AFTER s and a skip at SKIP_AFTER s; a stuck step held the
			-- whole first visit for up to GIVE_UP.)
			local stepStarted = time()
			local nudged = false
			while not done and time() - started <= FirstVisit.GIVE_UP and not ((Config :: any).V8_ONE_VOICE and time() - stepStarted > (if unlockStep then 150 else FirstVisit.SKIP_AFTER)) do
				-- (GUIDE_GLOW_TARGET: bodies walk off; every 2 s the glow moves to the nearest standing or walking one)
				if glowsBody and time() - lastPick > 2 then
					lastPick = time()
					local nb = nearestBody()
					if nb and nb ~= target then
						local gem = target and (target :: Instance):FindFirstChild("FirstVisitArrow")
						target = nb
						if hl then
							hl.Adornee = nb
							hl.Parent = nb
							if gem then
								gem.Parent = nb
							end
						else
							hl = bodyGlow(nb)
						end
					end
				end
				if (Config :: any).V8_ONE_VOICE and not nudged and not unlockStep and time() - stepStarted > FirstVisit.STUCK_AFTER then
					nudged = true
					say((if padNow and step.pad then step.pad else step.text) .. (if target or not ((Config :: any).GUIDE_GLOW_TARGET or (Config :: any).GUIDE_NUDGE_HONEST) then "  \u{2192} follow the glow" else ""))
				end
				if unlockStep then
					local td = (player:GetAttribute("Takedowns") :: number?) or 0
					local raw = player:GetAttribute("Owned")
					done = td >= goalToy.unlockAt or (type(raw) == "string" and string.find("," .. raw .. ",", "," .. goalToy.id .. ",", 1, true) ~= nil)
					if not done then
						local _, now = goalLine()
						if now ~= goalText and now ~= "" then
							goalText = now
							say(now)
						end
					end
				elseif step.id == "Takedown" then
					done = ((player:GetAttribute("Takedowns") :: number?) or 0) > startTakedowns
				elseif step.attr then
					done = ((player:GetAttribute(step.attr) :: number?) or 0) > startCount
				elseif step.id == "Maps" then
					local me = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
					local at = if target and target:IsA("Model") then target:GetPivot().Position elseif target and target:IsA("BasePart") then target.Position else nil
					done = (me and me:IsA("BasePart") and at and (at - me.Position).Magnitude < 22) == true
				elseif step.id == "Weapons" then
					local okCat, ToolCatalog = pcall(function()
						return require(Client:WaitForChild("ToolCatalog")) :: any
					end)
					done = okCat and ToolCatalog.isOpen()
				end
				if not done then
					-- (A pad plugged in or out mid-step: the button name follows.)
					if onPad() ~= padNow and step.pad then
						padNow = onPad()
						say(if padNow then step.pad else step.text)
					end
					task.wait(0.2)
				end
			end
			for _, h in { hl, hl2 } do
				if h then
					h:Destroy()
				end
			end
			if not done then
				break
			end
			-- (NOW 7: the dashboard sees how far the tutorial gets: Funnels "Tutorial".)
			pcall(function()
				(require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net")) :: any).event("Session"):FireServer("Tutorial", step.id)
			end)
			-- A short "done" beat before the next line.
			say("\u{2713} Nice!")
			task.wait(1.4)
		end
	end)
	if not ok2 then
		warn("[FirstVisit] " .. tostring(err))
	end
	if viewConn then
		viewConn:Disconnect()
	end
	Toast.setGoalTop(nil)
	gui:Destroy()
end

return FirstVisit
