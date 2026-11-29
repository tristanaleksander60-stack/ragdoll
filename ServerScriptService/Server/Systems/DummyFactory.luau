--!strict
-- Spawns crash-test dummies as engine-built R15 rigs, so they get the same
-- Avatar Joint Upgrade joints as player characters. Round 2 (N7): they wear the real crash-test
-- marks (the yellow and black quartered circles on both sides of the head and on the chest),
-- drawn on SurfaceGuis so they sit flat whatever the mesh. The crowd takes them off
-- (CrowdService dresses people in their own clothes).

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ActiveRagdoll = require(ReplicatedStorage.Shared.Ragdoll.ActiveRagdoll)
local Assets = require(ReplicatedStorage.Shared.Assets)
local DummyControl = require(script.Parent.DummyControl)
local Config = require(ReplicatedStorage.Shared.Config)

local DummyFactory = {}

local YELLOW = Color3.fromRGB(245, 200, 40)

-- The look (10 Nov 2026, the owner: far more realistic, thinner, more joints, the grey of the big
-- Steam ragdoll games). A slim test mannequin: a neutral grey shell, the forearms and shins a shade
-- darker, dark hands and feet, and a dark ball at each elbow and knee so every joint reads; the
-- crash-test marks stay (the game's own sign). The crowd paints its people over all of it.
DummyFactory.SHELL = Color3.fromRGB(104, 105, 109)
DummyFactory.SHELL_LOW = Color3.fromRGB(88, 89, 94)
DummyFactory.JOINT = Color3.fromRGB(42, 44, 50)
-- LOOK_V3 (19 Nov 2026): the plain white mannequin of the big ragdoll games, no dark joints.
if Config.LOOK_V3 then
	DummyFactory.SHELL = Config.LOOK_V3_DUMMY
	DummyFactory.SHELL_LOW = Config.LOOK_V3_DUMMY_LOW
	DummyFactory.JOINT = Config.LOOK_V3_DUMMY_ENDS
end
-- V9-0o: the grey, matte tone (Config.DUMMY_TONE) over the white.
local TONE = Config.DUMMY_TONE
if TONE then
	DummyFactory.SHELL = TONE.shell
	DummyFactory.SHELL_LOW = TONE.low
	DummyFactory.JOINT = TONE.ends
end
-- (BLOCKY_BODY, ANATOMY_PLAN A1, owner 29 Nov "it looks like the Michelin man": the classic Roblox R15 block body in
-- one light grey, hands and feet alike; the blocks ARE the drawn body (no v6 skin, no mannequin mesh).)
if (Config :: any).BLOCKY_BODY then
	DummyFactory.SHELL = Color3.fromRGB(140, 136, 165) -- (score round 3: 158,158,170 still melted into the light plaza (5.0); more lavender, a step darker) (score round 1: 196,198,204 read near-white and melted into the light floors (6.0); the reference is a mid lavender-grey)
	DummyFactory.SHELL_LOW = DummyFactory.SHELL
	DummyFactory.JOINT = DummyFactory.SHELL
	TONE = nil
end
DummyFactory.MATERIAL = if TONE then TONE.material else Enum.Material.SmoothPlastic
DummyFactory.REFLECTANCE = if TONE then (TONE.reflectance or 0) elseif (Config :: any).BLOCKY_BODY and (Config :: any).BODY_LEADER then 0.18 elseif (Config :: any).BLOCKY_BODY then 0.05 else 0.04 -- (V10: glossy, head and body alike)
DummyFactory.HEAD = if (Config :: any).BLOCKY_BODY then 1 elseif game:GetService("ReplicatedStorage"):FindFirstChild("DummySkin2") then 1 else 0.86 -- the head's size after the build (a real body's head is smaller than Roblox's)
-- (Slender human proportions: Roblox's own scales at their thin end, the body type towards Rthro's
-- longer limbs and smaller head.)
local SCALE = if (Config :: any).BLOCKY_BODY then { width = 1, depth = 1, height = 1, head = 1, bodyType = 0, proportion = 0 } elseif game:GetService("ReplicatedStorage"):FindFirstChild("DummySkin2") then { width = 0.95, depth = 0.95, height = 1, head = 1, bodyType = 0, proportion = 0 } else { width = 0.7, depth = 0.75, height = 1, head = 0.95, bodyType = 0.7, proportion = 1 }

local function description(): HumanoidDescription
	local d = Instance.new("HumanoidDescription")
	d.HeadColor = DummyFactory.SHELL
	d.TorsoColor = DummyFactory.SHELL
	d.LeftArmColor = DummyFactory.SHELL
	d.RightArmColor = DummyFactory.SHELL
	d.LeftLegColor = DummyFactory.SHELL
	d.RightLegColor = DummyFactory.SHELL
	d.WidthScale = SCALE.width
	d.DepthScale = SCALE.depth
	d.HeightScale = SCALE.height
	d.HeadScale = SCALE.head
	d.BodyTypeScale = SCALE.bodyType
	d.ProportionScale = SCALE.proportion
	if (Config :: any).BLOCKY_BODY and (Config :: any).BODY_LEADER then
		-- (RUN item 2 round 2, both blind reviewers' first cause: the engine's default R15 read as "R6-style boxes"; the
		-- leader's body is the Robloxian 2.0 package: rounded limbs, a tapered torso, mitten hands, round feet.)
		-- (round 7: 3 bodies side by side, 2 reviewers: Robloxian 2.0 at 1.0 scored 6 and 7, at 0.85 7.5 and 6, the engine R15
		-- 3 and 3; between the two: width and depth 0.92)
		d.WidthScale = 0.86 -- (per-point round 4, both reviewers: limbs and torso "a bit thicker and puffier"; 0.92 -> 0.86)
		d.DepthScale = 0.86
		d.HeadScale = 0.9 -- (per-point rounds 1-2, both reviewers both times: "the head is a little large and boxy for its body")
		d.Torso = 27112025
		d.LeftArm = 27112039
		d.RightArm = 27112056
		d.LeftLeg = 27112052
		d.RightLeg = 27112068
	end
	return d
end

-- The segments' shades (the client's sculpted skins take each limb's colour: DummySkins).
local LOW = { LeftLowerArm = true, RightLowerArm = true, LeftLowerLeg = true, RightLowerLeg = true }
local ENDS = { LeftHand = true, RightHand = true, LeftFoot = true, RightFoot = true }

-- RAGDOLL_10 THE v6 FIT PASS, item 2 (Config.BODY_FIT + SMOOTH_BODY_V6): the physics parts sit just inside the
-- approved v6 body (Shared/BodyShape): a deep torso (1.6 deep), round thinner arms, slimmer shins, long round boots.
-- Only the cross-sections change: every part keeps its length and its joints (the rig attachments stay where they are),
-- and its mass (ActiveRagdoll.prepareParts sets each part's density from Config.PHYSICS.MASS, not from its size).
local V6_SIZE: { [string]: { x: number?, z: number? } } = {
	UpperTorso = { z = 1.5 }, -- v6: 1.94 wide, 1.6 deep at the chest
	LowerTorso = { x = 1.75, z = 1.4 }, -- the hips: 1.76 wide, 1.48 deep
	LeftUpperArm = { x = 0.72, z = 0.72 }, RightUpperArm = { x = 0.72, z = 0.72 }, -- the upper arm 0.75 round
	LeftLowerArm = { x = 0.66, z = 0.66 }, RightLowerArm = { x = 0.66, z = 0.66 }, -- the forearm 0.7
	LeftHand = { x = 0.4, z = 0.7 }, RightHand = { x = 0.4, z = 0.7 }, -- the thick palm facing the body
	LeftUpperLeg = { x = 0.92, z = 0.92 }, RightUpperLeg = { x = 0.92, z = 0.92 }, -- the thigh 0.94
	LeftLowerLeg = { x = 0.78, z = 0.78 }, RightLowerLeg = { x = 0.78, z = 0.78 }, -- the shin 0.8
	LeftFoot = { x = 0.72, z = 1.0 }, RightFoot = { x = 0.72, z = 1.0 }, -- the round boot (1.32 long drawn; the physics foot stays near R15's 0.95 so turning feet do not stick-slip)
}
local V6_ARM = { upper = 0.77, lower = 0.78 } -- v6 arm lengths / R15 arm lengths
local function fitV6(model: Model)
	if not ((Config :: any).BODY_FIT and (Config :: any).SMOOTH_BODY_V6 and ReplicatedStorage:FindFirstChild("SmoothBodyV6")) then
		return
	end
	for name, want in V6_SIZE do
		local p = model:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			p.Size = Vector3.new(want.x or p.Size.X, p.Size.Y, want.z or p.Size.Z)
		end
	end
	-- (item 6: the v6 arm is shorter than R15's (shoulder to elbow 0.67 against 0.87, elbow to wrist 0.59 against
	-- 0.76): the physics arms are shortened to it, every rig point in them moved with it, so the physics hand is where
	-- the v6 hand is drawn and a held phone or newspaper sits in the fingers, not 0.4 studs below them.)
	for _, side in { "Left", "Right" } do
		for name, k in { UpperArm = V6_ARM.upper, LowerArm = V6_ARM.lower } do
			local p = model:FindFirstChild(side .. name)
			if p and p:IsA("BasePart") then
				p.Size = Vector3.new(p.Size.X, p.Size.Y * k, p.Size.Z)
				for _, a in p:GetChildren() do
					if a:IsA("Attachment") then
						a.Position = Vector3.new(a.Position.X, a.Position.Y * k, a.Position.Z)
					end
				end
			end
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		pcall(function()
			humanoid:BuildRigFromAttachments()
		end)
	end
	model:SetAttribute("BodyV6", true)
end

local function segment(model: Model)
	-- A smaller head, still sitting on the neck (it shrinks towards its neck joint).
	local head = model:FindFirstChild("Head")
	local neck = head and head:FindFirstChild("NeckRigAttachment")
	if head and head:IsA("BasePart") and neck and neck:IsA("Attachment") then
		local k = DummyFactory.HEAD
		local pivot = neck.WorldPosition
		local cf = head.CFrame
		head.Size *= k
		head.CFrame = (cf - cf.Position) + pivot + (cf.Position - pivot) * k
		for _, a in head:GetChildren() do
			if a:IsA("Attachment") then
				a.Position *= k
			end
		end
	end
	-- (00g BLOCKY_SHIRTS, the blind reviewers' "one pale colour, no outfit" (6.7): each body gets a bright shirt and
	-- dark trousers, the classic Roblox two-tone, so it reads on any floor and looks finished.)
	local SHIRTS = { Color3.fromRGB(214, 72, 64), Color3.fromRGB(52, 128, 214), Color3.fromRGB(240, 180, 48), Color3.fromRGB(70, 168, 92), Color3.fromRGB(156, 84, 206), Color3.fromRGB(236, 120, 40) }
	-- (RUN item 2 BODY_LEADER, owner 29 Nov "1:1 like the screenshots": the leader's bodies are plain, ONE near-white glossy
	-- colour all over (measured lit 206-226, shade 172-183 in art/reference/leader_body_standing.png); it replaces the shirts
	-- and the three tones below.)
	local leader = (Config :: any).BLOCKY_BODY and (Config :: any).BODY_LEADER
	local shirt: Color3? = if leader then nil elseif (Config :: any).BLOCKY_BODY and (Config :: any).BLOCKY_SHIRTS then SHIRTS[math.random(1, #SHIRTS)] else nil
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			d.Material = DummyFactory.MATERIAL
			d.Reflectance = DummyFactory.REFLECTANCE
			if (Config :: any).BLOCKY_BODY then
				-- (score round 4: one flat tone read as a slab; the classic body's own split: a lighter head and arms
				-- ("skin"), the torso ("shirt"), darker hips and legs ("trousers"))
				d.Color = if leader then Color3.fromRGB(255, 246, 238) -- (INBOX 1 (b) by pixels: (228,228,234) rendered lit (190,199,203) vs the leader's (217,215,216): the lab haze and sky make it dark and blue; scaled per channel, capped at 255)
					 -- (round 8: both reviewers: near-white 235-240, no blue cast; the shade now comes from the light (diffuse 0.45, OutdoorAmbient 96), so white keeps its form) -- (round 5: both reviewers asked for the near-white back; the depth now comes from a darker OutdoorAmbient, DummySkins.start) -- (round 4, calibrated on the RENDERED pixels: 205,205,218 rendered 217-225 lit and 180 shaded vs the leader's 199-207 and 157)
					
					elseif string.find(d.Name, "Arm") or string.find(d.Name, "Hand") or d.Name == "Head" then Color3.fromRGB(172, 168, 196)
					elseif string.find(d.Name, "Leg") or string.find(d.Name, "Foot") or d.Name == "LowerTorso" then (if shirt then Color3.fromRGB(58, 62, 88) else Color3.fromRGB(96, 92, 122))
					else (shirt or DummyFactory.SHELL)
			elseif LOW[d.Name] then
				d.Color = DummyFactory.SHELL_LOW
			elseif ENDS[d.Name] then
				d.Color = DummyFactory.JOINT
			end
		end
	end
	-- Every screen dresses it in the sculpted mannequin (client DummySkins: nothing extra is sent).
	model:SetAttribute("Mannequin", true) -- (BLOCKY_BODY: DummySkins dresses it in plain copies of its own blocks)
	model:SetAttribute("Seed", math.random() * 10) -- (its own zigzag when it panics: ActiveRagdoll)
end
-- The engine gives a dynamic head with the face baked into its texture. Dummies need a face that
-- can change with their mood, so: plain head, no face animation rig, and a face drawn on a
-- SurfaceGui. (A Decal would follow the dynamic head's UV layout and land in the wrong place;
-- a SurfaceGui sits flat on the front of the head whatever the mesh.)
local function giveExpressiveFace(model: Model)
	local head = model:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return
	end
	if head:IsA("MeshPart") then
		head.TextureID = ""
	end
	for _, d in head:GetChildren() do
		if d:IsA("FaceControls") or d:IsA("Decal") then
			d:Destroy()
		end
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Face"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(256, 256)
	gui.LightInfluence = if (Config :: any).BLOCKY_BODY then 0 else 1 -- (00h: lit, the face went grey at a distance; unlit it stays black)
	gui.MaxDistance = 220
	gui.ResetOnSpawn = false
	local image = Instance.new("ImageLabel")
	image.Name = "Image"
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	if (Config :: any).BLOCKY_BODY then
		-- (00b: the face filled under a third of the head front at phone distance; 1.3x, centred, the rest clips)
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Position = if (Config :: any).BODY_LEADER then UDim2.fromScale(0.5, 0.54) else UDim2.fromScale(0.5, 0.5) -- (round 3: theirs sits a little lower)
		if (Config :: any).BODY_LEADER then
			-- (INBOX 1 (a) allows a face change only on a pixel measure: the leader's darkest face pixels read (97,100,103), ours
			-- (5,11,18): see-through 0.35 over the white head lands near (90,90,95))
			image.ImageTransparency = 0.35
		end
		image.Size = if (Config :: any).BODY_LEADER then UDim2.fromScale(1.8, 1.8) else UDim2.fromScale(1.55, 1.55) -- (RUN item 2 BODY_LEADER: the leader's face fills about 60 % of the head front (art/reference/leader_body_standing.png); 1.55 filled about 85 %) (faces round 3, the 3-reviewer panel: 1.3 still read as a small smudge at play distance)
	end
	image.Image = Assets.Faces.Neutral
	image.Parent = gui
	gui.Parent = head
end

-- A crash-test mark: a circle in four quarters, yellow and black by turns, with a black ring. A
-- yellow disc (its UIStroke is the ring) with two black quarters on it, each a square window (it
-- clips) onto a whole black circle, so the round edge stays round without an uploaded image:
-- 11 GUI objects a mark, 3 marks a dummy (both sides of the head and the chest).
local MARK_FACES = {
	{ part = "Head", face = Enum.NormalId.Left, size = 0.62 },
	{ part = "Head", face = Enum.NormalId.Right, size = 0.62 },
	{ part = "UpperTorso", face = Enum.NormalId.Front, size = 0.42, y = -0.1 },
}
local MARK_DISTANCE = 120 -- studs: further away the marks are not drawn
local INK = Color3.fromRGB(20, 20, 22)

local function round(frame: Frame)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
end

local function mark(parent: Instance, size: number, y: number)
	local disc = Instance.new("Frame")
	disc.Name = "Mark"
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.fromScale(0.5, 0.5 + y)
	disc.Size = UDim2.fromScale(size, size)
	disc.BackgroundColor3 = YELLOW
	disc.BorderSizePixel = 0
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 1
	ratio.Parent = disc
	round(disc)
	local ring = Instance.new("UIStroke")
	ring.Color = INK
	ring.Thickness = 5
	ring.Parent = disc
	for _, q in { 0, 1 } do -- (top left and bottom right)
		local window = Instance.new("Frame")
		window.Name = "Quarter"
		window.Size = UDim2.fromScale(0.5, 0.5)
		window.Position = UDim2.fromScale(q * 0.5, q * 0.5)
		window.BackgroundTransparency = 1
		window.ClipsDescendants = true
		local black = Instance.new("Frame")
		black.Size = UDim2.fromScale(2, 2)
		black.Position = UDim2.fromScale(-q, -q)
		black.BackgroundColor3 = INK
		black.BorderSizePixel = 0
		round(black)
		black.Parent = window
		window.Parent = disc
	end
	disc.Parent = parent
end

local function giveMarks(model: Model)
	for _, spec in MARK_FACES do
		local part = model:FindFirstChild(spec.part)
		if part and part:IsA("BasePart") then
			local gui = Instance.new("SurfaceGui")
			gui.Name = "CrashMark"
			gui.Face = spec.face
			gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
			gui.CanvasSize = Vector2.new(128, 128)
			gui.LightInfluence = 1
			gui.MaxDistance = MARK_DISTANCE
			gui.ResetOnSpawn = false
			mark(gui, spec.size, spec.y or 0)
			gui.Parent = part
		end
	end
end

-- Takes the crash-test marks off, and the mannequin's joint balls and shiny shell (a person in the
-- crowd wears clothes and skin instead).
function DummyFactory.removeMarks(model: Model)
	model:SetAttribute("Mannequin", false) -- (no mannequin skin: a person, under clothes)
	for _, d in model:GetDescendants() do
		if d:IsA("SurfaceGui") and d.Name == "CrashMark" then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Reflectance = 0
		end
	end
end

-- World/Feel v2 (Config.WORLD_V2): every dummy a test suit (the torso in one of the lab's colours,
-- by turns, never green: green is dead) and a big test number on its back, so a row reads as six
-- different test subjects. Named CrashMark: the crowd takes it off with the other marks. The
-- colour is the parts' own, so the sculpted skins wear it (DummySkins) and the dead green gives it
-- back (VitalsService.paintDead).
DummyFactory.SUITS = table.freeze({
	Color3.fromRGB(236, 128, 44), -- safety orange
	Color3.fromRGB(62, 132, 222), -- lab blue
	Color3.fromRGB(234, 190, 46), -- crash yellow
	Color3.fromRGB(222, 225, 232), -- test white
	DummyFactory.SHELL, -- plain grey
})
local suitTurn = 0
local function suit(model: Model)
	suitTurn += 1
	local color = DummyFactory.SUITS[(suitTurn - 1) % #DummyFactory.SUITS + 1]
	for _, name in { "UpperTorso", "LowerTorso" } do
		local p = model:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			p.Color = color
		end
	end
	local back = model:FindFirstChild("UpperTorso")
	if back and back:IsA("BasePart") then
		local gui = Instance.new("SurfaceGui")
		gui.Name = "CrashMark"
		gui.Face = Enum.NormalId.Back
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = Vector2.new(128, 128)
		gui.LightInfluence = 1
		gui.MaxDistance = MARK_DISTANCE
		gui.ResetOnSpawn = false
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(0.8, 0.6)
		label.Position = UDim2.fromScale(0.1, 0.15)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBlack
		label.TextScaled = true
		label.TextColor3 = INK
		label.Text = string.format("%02d", (suitTurn - 1) % 99 + 1)
		label.Parent = gui
		gui.Parent = back
	end
end

local function container(): Folder
	local f = Workspace:FindFirstChild("Dummies")
	if f and f:IsA("Folder") then
		return f
	end
	local new = Instance.new("Folder")
	new.Name = "Dummies"
	new.Parent = Workspace
	return new
end

-- Places a dummy so its feet stand on the ground below `at`, facing `lookAt` if given.
-- owner: the player whose client simulates it (nil = the server simulates it).
-- lift: studs above the ground (a dummy that drops in from the sky), placed before it is handed over.
DummyFactory.onSpawn = nil :: ((Model) -> ())?

function DummyFactory.spawn(at: Vector3, lookAt: Vector3?, owner: Player?, lift: number?): Model
	local model = Players:CreateHumanoidModelFromDescription(description(), Enum.HumanoidRigType.R15)
	model.Name = "Dummy"
	model:SetAttribute("IsDummy", true)
	-- (RUN item 2 BODY_LEADER: every ragdoll has a first name, like the leader's "Anton"; the body card shows it. A
	-- crowd or horde body sets its own PersonName afterwards.)
	if (Config :: any).BODY_LEADER then
		local names = { "Anton", "Bert", "Carl", "Dana", "Eddie", "Frank", "Gus", "Hank", "Ivy", "Jules", "Kurt", "Lola", "Milo", "Nora", "Otto", "Pam", "Quinn", "Rudy", "Sam", "Tina", "Ugo", "Vic", "Walt", "Xena", "Yuri", "Zoe", "Benny", "Doug", "Greta", "Lenny" }
		model:SetAttribute("PersonName", names[math.random(1, #names)])
	end
	-- Lighter (round 3, M1, no lag): what a ragdoll dummy never uses goes before it is sent to every
	-- client: the walking avatar's Animate script and its animation values, the rig's scaling
	-- leftovers (a dummy is never rescaled) and layered-clothing wrap targets (it wears none).
	-- About 130 of a dummy's 320 instances.
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.AutomaticScalingEnabled = false
	end
	local animate = model:FindFirstChild("Animate")
	if animate then
		animate:Destroy()
	end
	for _, d in model:GetDescendants() do
		if (d:IsA("Vector3Value") and (d.Name == "OriginalSize" or d.Name == "OriginalPosition")) or d:IsA("WrapTarget") then
			d:Destroy()
		end
	end
	giveExpressiveFace(model)
	if not Config.LOOK_V3 then
		giveMarks(model) -- (LOOK_V3: a plain mannequin, no crash-test marks)
	end
	segment(model)
	fitV6(model)
	if Config.WORLD_V2 then
		suit(model)
	end

	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	-- The root is an invisible box inside the torso that the ragdoll leaves behind. Clicks, grabs and
	-- props must land on the body you can see, never on it.
	root.CanQuery = false
	root.CanTouch = false
	local lowest = math.huge
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and (d.Name == "LeftFoot" or d.Name == "RightFoot") then
			lowest = math.min(lowest, d.Position.Y - d.Size.Y / 2)
		end
	end
	local rootAboveFeet = root.Position.Y - lowest

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { container() }
	local hit = Workspace:Raycast(at + Vector3.new(0, 20, 0), Vector3.new(0, -200, 0), params)
	local groundY = if hit then hit.Position.Y else at.Y

	local position = Vector3.new(at.X, groundY + rootAboveFeet + 0.05 + (lift or 0), at.Z)
	local facing = if lookAt then Vector3.new(lookAt.X, position.Y, lookAt.Z) else position + Vector3.zAxis
	model:PivotTo(CFrame.lookAt(position, facing))
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Parent = container()
	-- Dressed for the season (ChristmasService) before it is set up and handed to whoever
	-- simulates it: what is welded on now is part of the body from the start.
	local hook = DummyFactory.onSpawn
	if hook then
		pcall(hook, model)
	end

	-- Static setup must happen after parenting: the Humanoid resets limb collisions on parent.
	local ok, err = ActiveRagdoll.prepare(model)
	if not ok then
		warn("[DummyFactory] prepare failed:", err)
	end
	DummyControl.register(model, owner)
	return model
end

return DummyFactory
