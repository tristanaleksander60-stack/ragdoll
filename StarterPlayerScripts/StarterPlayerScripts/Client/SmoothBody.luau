--!strict
-- S2 THE SMOOTH BODY (owner: "krop er sammenhængende og ikke lavet ud af flere klodsede dele" + "ægte hænder ikke bare
-- kroge"; docs/BODY_V2.md 4c; Config.SMOOTH_BODY). The skinned mannequin made in Blender (art/models/mannequin,
-- imported by the owner 27 Nov 2026, kept as ReplicatedStorage.SmoothBody) is ONE connected mesh with 44 bones named
-- after the R15 parts plus fingers. On this screen only, the nearest MAX_BODIES ragdolls within BUILD_REACH wear it:
--   * each R15 bone follows its physics part every frame (bone = part * the rest offset), so the R15 parts stay the
--     physics skeleton and the mesh bends smoothly at every joint: no seams, no steps;
--   * the old block skins (and the crash-test rings and marks) are hidden while it is on; the dummy keeps its own Head
--     with today's faces; bullet holes and bandages are their own parts and stay;
--   * the fingers are posed by state (relaxed curl, loose when limp or dead, spread when crawling or fleeing, a fist
--     when angry), eased, never a snap; the part-built RealHands step aside for these bodies;
--   * X-ray: while the body's skins are see-through (the X-ray look), the smooth body steps aside so the bones show;
--   * the colour follows the torso skin (bruises, a frozen body), the material is the head's;
--   * a body hidden in a machine (MachineHidden) hides it too.
-- A body whose proportions differ from the mannequin by more than 15% (a giant, a tiny one) keeps its block skins.
-- Cost: 16 bone writes a body a frame within ANIM_REACH, 15 a second beyond; fingers only while a pose changes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any

local SmoothBody = {}

SmoothBody.BUILD_REACH = 80
SmoothBody.DROP_REACH = 110
SmoothBody.ANIM_REACH = 45
SmoothBody.MAX_BODIES = 12
SmoothBody.FAR_RATE = 1 / 15
local SKIN_CHEAP = Config.LAGFREE_SKIN == true -- (LAG-FREE 2 item 3)
-- (THE v6 FIT PASS item 10, Config.V6_FAR_BODIES: on a PC the far ragdolls wear the SAME v6 mesh too, driven at
-- FAR_RATE without finger poses (the cheap version); a phone keeps 12 within 80 studs.)
do
	local UIS = game:GetService("UserInputService")
	local phone = UIS.TouchEnabled and not UIS.KeyboardEnabled
	-- (PHONE_SKIN_TRIM, RUN ORDER step 2, "lag is our number 1 killer": on a phone a body is drawn every frame only within
	-- 28 studs (was 45) and in front of the camera, the rest at FAR_RATE; fingers are posed only within 15 studs, where
	-- a phone can see them)
	SmoothBody.FINGER_REACH = math.huge
	local cam = workspace.CurrentCamera
	local smallTouch = UIS.TouchEnabled and cam ~= nil and math.min(cam.ViewportSize.X, cam.ViewportSize.Y) <= 500
	if (Config :: any).PHONE_SKIN_TRIM and (phone or smallTouch) then
		SmoothBody.ANIM_REACH = 28
		SmoothBody.FINGER_REACH = 15
	end
	if (Config :: any).V6_FAR_BODIES and (Config :: any).SMOOTH_BODY_V6 and not phone then
		SmoothBody.MAX_BODIES = 28 -- (the lab's 18 + visitors, crowd and events: every one in view wears v6)
		SmoothBody.BUILD_REACH = 200
		SmoothBody.DROP_REACH = 230
	elseif (Config :: any).V6_EVERYONE and (Config :: any).SMOOTH_BODY_V6 and phone then
		-- (FIXES_28NOV 13: old block bodies showed past 80 studs on phones: 20 within 100 now; the far ones are driven at
		-- FAR_RATE and a sleeping body is drawn once, so the cost stays low)
		SmoothBody.MAX_BODIES = 20
		SmoothBody.BUILD_REACH = 100
		SmoothBody.DROP_REACH = 130
	end
end
local V6_EVERYONE = (Config :: any).V6_EVERYONE == true

local rad = math.rad

-- The joint each R15 bone sits on, as the rig attachment inside that part.
local JOINT: { [string]: string } = {
	LowerTorso = "RootRigAttachment",
	UpperTorso = "WaistRigAttachment",
	Head = "NeckRigAttachment",
	LeftUpperArm = "LeftShoulderRigAttachment",
	LeftLowerArm = "LeftElbowRigAttachment",
	LeftHand = "LeftWristRigAttachment",
	RightUpperArm = "RightShoulderRigAttachment",
	RightLowerArm = "RightElbowRigAttachment",
	RightHand = "RightWristRigAttachment",
	LeftUpperLeg = "LeftHipRigAttachment",
	LeftLowerLeg = "LeftKneeRigAttachment",
	LeftFoot = "LeftAnkleRigAttachment",
	RightUpperLeg = "RightHipRigAttachment",
	RightLowerLeg = "RightKneeRigAttachment",
	RightFoot = "RightAnkleRigAttachment",
}
local HIDE_NAMES: { [string]: boolean } = { JointRing = true, TestMark = true }
for name in JOINT do
	HIDE_NAMES[name] = true
end
HIDE_NAMES.Head = nil

-- Finger poses (degrees): segments 1-3 curl, thumb 1-2 curl, spread (1 = rest).
local POSES: { [string]: { number } } = {
	Relaxed = { 14, 20, 12, 8, 10, 1 },
	Loose = { 5, 7, 4, 3, 3, 1.2 },
	Spread = { 0, 2, 0, 0, 0, 2.2 },
	Fist = { 85, 95, 70, 35, 50, 0.4 },
	-- (S2 rest, Config.HAND_POSES: holding something in the right hand (the paper, the tweezers, CPR hands) and pointing:
	-- a fist with the index straight)
	Grip = { 55, 68, 48, 28, 38, 0.8 },
	Point = { 85, 95, 70, 35, 50, 0.4 },
}
local HAND_POSES = Config.HAND_POSES == true
local LANE: { [string]: number } = { Index = 1.5, Middle = 0.5, Ring = -0.5, Pinky = -1.5 }

type Drive = { bone: Bone, part: BasePart, off: CFrame, parent: number?, localPos: Vector3, rot: CFrame }
type Digit = { bone: Bone, rest: CFrame, curlAxis: Vector3, spreadAxis: Vector3, seg: number, lane: number, thumb: boolean, left: boolean? }
type Body = {
	model: Model,
	folder: Instance,
	mesh: MeshPart,
	meshOff: CFrame,
	pelvis: BasePart,
	drives: { Drive },
	digits: { Digit },
	curl: { number },
	hidden: { [Instance]: boolean },
	acc: number,
	posed: boolean,
	ball: BasePart?, -- (v6: the round head)
	skull: { BasePart }?, -- (v6: the skull and jaw inside it, seen in X-ray)
	face: SurfaceGui?,
}

local template: Model? = nil
local restMesh: MeshPart? = nil
-- In the template's rest pose: each bone's world CFrame, and the body frame (right, up) the mannequin stands in.
local restWorld: { [string]: CFrame } = {}
local restFrame = CFrame.identity
local restLeg = 1
local bodies: { [Model]: Body } = {}
local meshPool: { MeshPart } = {} -- (AUDIT 38: dropped body meshes, reused)
local POOL_MAX = 8
local refused: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

function SmoothBody.has(model: Instance): boolean
	return bodies[model :: Model] ~= nil
end

local function poseOf(model: Model): string
	local state = model:GetAttribute("RagdollState")
	if model:GetAttribute("Vital") == "Dead" or state == "Ragdoll" or state == "Out" then
		return "Loose"
	end
	if state == "Crawling" or state == "Stumble" or state == "Fleeing" or state == "Flinch" then
		return "Spread"
	end
	local mood = model:GetAttribute("Mood")
	if HAND_POSES then
		if mood == "Point" then
			return "Point"
		end
		if model:GetAttribute("Paper") == true or mood == "Check" or mood == "CPR" or mood == "CPRFast" or mood == "CPRSlam" or mood == "CPROne" then
			return "Grip"
		end
	end
	local angry = model:GetAttribute("AngryUntil")
	if mood == "Rage" or mood == "Box" or (type(angry) == "number" and angry > Workspace:GetServerTimeNow()) then
		return "Fist"
	end
	return "Relaxed"
end

-- F89 (Config.SMOOTH_BODY_V2): the slim body (art/models/mannequin/build_mannequin_v2.py: arms down, slim, grey) is
-- ReplicatedStorage.SmoothBodyV2. Its arms are narrower than the physics arm parts, so its bones are driven
-- forward-kinematically: each bone turns like its part, but sits where its parent bone and THIS mesh's bone lengths put
-- it (no arm held out to reach the physics shoulder). Its colour is always the grey shell (the legs' skin), never the
-- torso's test-suit colour (no yellow bodies).
local V2 = Config.SMOOTH_BODY_V2 == true
-- RAGDOLL_10 THE LOOK (Config.SMOOTH_BODY_V3): the chunky toy crash-test dummy (art/models/mannequin/build_mannequin_v3.py:
-- thick limbs, joint rings, a chest plate, the yellow-and-black markings in its baked colour map) is
-- ReplicatedStorage.SmoothBodyV3 once imported; it wins over v2 and is driven the same forward-kinematic way.
local V3 = (Config :: any).SMOOTH_BODY_V3 == true
-- RAGDOLL_10 v6 (Config.SMOOTH_BODY_V6, APPROVED by the owner): the round chunky toy body; it wins over every older one.
local V6 = (Config :: any).SMOOTH_BODY_V6 == true
local function templateName(): string
	if V6 and ReplicatedStorage:FindFirstChild("SmoothBodyV6") then
		return "SmoothBodyV6"
	end
	if V3 and ReplicatedStorage:FindFirstChild("SmoothBodyV3") then
		return "SmoothBodyV3"
	end
	return if V2 and ReplicatedStorage:FindFirstChild("SmoothBodyV2") then "SmoothBodyV2" else "SmoothBody"
end

local function readTemplate(): boolean
	local t = ReplicatedStorage:FindFirstChild(templateName())
	local mesh = t and t:FindFirstChildWhichIsA("MeshPart", true)
	if not (t and t:IsA("Model") and mesh) then
		return false
	end
	for _, b in mesh:GetDescendants() do
		if b:IsA("Bone") then
			restWorld[b.Name] = b.WorldCFrame
		end
	end
	local need = { "LowerTorso", "Head", "LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "LeftFoot" }
	for _, n in need do
		if not restWorld[n] then
			return false
		end
	end
	local right = (restWorld.RightUpperArm.Position - restWorld.LeftUpperArm.Position).Unit
	local up0 = (restWorld.Head.Position - restWorld.LowerTorso.Position).Unit
	local up = (up0 - right * up0:Dot(right)).Unit
	restFrame = CFrame.fromMatrix(Vector3.zero, right, up)
	restLeg = (restWorld.LeftUpperLeg.Position - restWorld.LeftFoot.Position).Magnitude
	template = t
	restMesh = mesh
	return true
end

local function attachment(part: BasePart, name: string): Attachment?
	local a = part:FindFirstChild(name)
	return if a and a:IsA("Attachment") then a else nil
end

local function showBlocks(body: Body)
	for inst in body.hidden do
		if inst.Parent then
			if inst:IsA("BasePart") then
				inst.LocalTransparencyModifier = 0
			elseif inst:IsA("Decal") then
				inst.Transparency = 0
			end
		end
	end
	table.clear(body.hidden)
end

local ON_SKIN = (Config :: any).ON_SKIN == true
-- (HOLE_ON_AXIS, RUN 1.13: a hole on an arm or leg is kept as (how far down the limb, which way round, its turn) and
-- redrawn each frame ON the drawn limb's own axis, from its joint bone to the next one, at the v6 radius there. Before,
-- its offset from the hidden physics limb was carried over, and on the upper arms (whose drawn axis runs 0.4-0.5 studs
-- from the physics one) it floated beside the arm.)
local HOLE_ON_AXIS = (Config :: any).HOLE_ON_AXIS == true
local BodyShapeMod = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("BodyShape")) :: any
local NEXT_JOINT = {
	LeftUpperArm = "LeftLowerArm", RightUpperArm = "RightLowerArm", LeftLowerArm = "LeftHand", RightLowerArm = "RightHand",
	LeftUpperLeg = "LeftLowerLeg", RightUpperLeg = "RightLowerLeg", LeftLowerLeg = "LeftFoot", RightLowerLeg = "RightFoot",
} :: { [string]: string }
local STICK_NAMES = { BulletHole = true, BulletStress = true, Bandage = true, Plaster = true, Gauze = true, BruisePatch = true }
-- (V7_ON_AXIS, owner 28 Nov: "x-ray is turned and made completely wrong in arms and legs" + "bullet holes still can't be
-- seen on legs and arms". The cause: on the v6 body the DRAWN arm or leg does not lie on its hidden physics part: its
-- axis runs from the joint bone to the next joint, 0.4-0.5 studs off the part's axis on the upper arms and turned with
-- the pose. Holes and the X-ray bones were welded to the physics part, so they sat beside or inside the drawn limb and
-- the X-ray bone stuck out at an angle; under RAGDOLL_V7 the holes were even left on the weld (stick skipped V7). Now
-- holes AND the X-ray limb bones follow the drawn limb's own axis every frame, V7 or not.)
local V7_ON_AXIS = (Config :: any).V7_ON_AXIS == true
if V7_ON_AXIS then
	STICK_NAMES.XrayBone = true
	STICK_NAMES.XraySlug = true
end
-- A hole or bandage welded to a body limb is taken over: its weld is switched off, it is anchored, and drive() moves it
-- with the drawn limb (kept relative to the limb exactly as it was welded).
local stick: (Body, Instance) -> ()
-- (PLASTER_SKIN, owner: "you can't even see the plaster". The cause: the server's plaster strips are the old block size
-- and are switched off (PLASTER_VISIBLE false), so nothing showed on a v6 body. Now each screen puts its own plaster ON
-- the drawn limb: two crossed beige strips on the front of the limb at the v6 skin, carried like the holes; it goes when
-- the server's (invisible) plaster goes.)
local PLASTER_SKIN = (Config :: any).PLASTER_SKIN == true
local function plasterOn(body: Body, marker: BasePart)
	local limb = marker.Parent
	if not (limb and limb:IsA("BasePart") and limb.Parent == body.model) or limb:FindFirstChild("PlasterSkinMark") then
		return
	end
	local mark = Instance.new("BoolValue")
	mark.Name = "PlasterSkinMark"
	mark.Parent = limb
	local r = BodyShapeMod.radius(limb.Name, 0.5)
	local front: number
	if r then
		front = r
	elseif limb.Name == "UpperTorso" or limb.Name == "LowerTorso" then
		local _, d = BodyShapeMod.torsoAt(if limb.Name == "UpperTorso" then 0.9 else -0.1)
		front = d
	else
		front = limb.Size.Z / 2
	end
	local made: { BasePart } = {}
	for _, angle in { 40, -40 } do
		local strip = Instance.new("Part")
		strip.Name = "PlasterSkin"
		strip.Size = Vector3.new(0.78, 0.24, 0.03)
		strip.Color = Color3.fromRGB(236, 206, 168)
		strip.Material = Enum.Material.Fabric
		strip.CanCollide, strip.CanQuery, strip.CanTouch, strip.Massless, strip.CastShadow = false, false, false, true, false
		strip:SetAttribute("OnSkin", true)
		strip.CFrame = limb.CFrame * CFrame.new(0, 0, -(front + 0.012)) * CFrame.Angles(0, 0, math.rad(angle))
		local w = Instance.new("WeldConstraint")
		w.Part0 = limb
		w.Part1 = strip
		w.Parent = strip
		strip.Parent = body.model
		table.insert(made, strip)
	end
	marker.AncestryChanged:Connect(function()
		if not marker:IsDescendantOf(limb) then
			for _, p in made do
				p:Destroy()
			end
			mark:Destroy()
		end
	end)
end
function stick(body: Body, inst: Instance)
	if PLASTER_SKIN and inst.Name == "Plaster" and inst:IsA("BasePart") then
		task.defer(plasterOn, body, inst)
		return
	end
	if not (inst:IsA("BasePart") and (STICK_NAMES[inst.Name] or inst:GetAttribute("OnSkin") == true)) then
		return
	end
	if (body :: any).v7 and not V7_ON_AXIS then
		return -- (RAGDOLL_V7: the skin follows the physics parts, so a hole WELDED to its limb is already on the skin; never anchor it)
	end
	local B9 = body :: any
	if B9.stuck and B9.stuck[inst] then
		return -- (already taken over: a re-parent, e.g. X-ray pieces into their glow model, must not read the moved offset)
	end
	task.defer(function()
		local weld = inst:FindFirstChildOfClass("WeldConstraint")
		local limb = weld and (if weld.Part0 == inst then weld.Part1 else weld.Part0)
		if not (weld and limb and limb:IsA("BasePart") and limb:IsDescendantOf(body.model)) then
			return
		end
		local B = body :: any
		B.stuck = B.stuck or {}
		-- (WRAP_ON_SKIN, owner 28 Nov: "bandages and plasters still can't be seen, they stay in the same place in the air".
		-- The cause: DummySkins welds a bandage to the old SKIN piece (Skins folder), not to the body's limb. Taken over
		-- here, its limb was that skin piece, which has no drawn frame (drive() keys by the physics parts), so it was
		-- anchored once and never moved again: left hanging in the air. Now it is carried by the body part of the same
		-- name, on the drawn limb's axis, and its rings are made as wide as the drawn limb (HOLE_AXIS_SCALE).)
		local WRAP = (Config :: any).WRAP_ON_SKIN == true
		local skinPiece = limb
		if WRAP and limb.Parent ~= body.model then
			local real = body.model:FindFirstChild(limb.Name)
			if real and real:IsA("BasePart") then
				limb = real
			end
		end
		local rec: any = { limb = limb, off = limb.CFrame:ToObjectSpace(inst.CFrame), weld = weld }
		local _ = skinPiece
		local ball = body.ball
		if WRAP and limb.Name == "Head" and ball and (inst.Name == "Bandage" or inst.Name == "PlasterSkin") then
			-- (a head wrap goes round the ROUND head, not the hidden head block: as wide as the ball, a little above its middle)
			local rel = skinPiece.CFrame:ToObjectSpace(inst.CFrame)
			rec.ball = ball
			local ring = inst.Name == "Bandage" and inst:IsA("Part") and inst.Shape == Enum.PartType.Cylinder and inst.Size.Y > 0.3
			if ring then
				-- (round the ball a little above its middle, level: the cylinder's axis X turned to up)
				rec.off = CFrame.new(0, ball.Size.Y * 0.12 + math.clamp(rel.Position.Y, -0.3, 0.3) * 0.3, 0) * CFrame.Angles(0, 0, math.rad(90))
				inst.Size = Vector3.new(inst.Size.X, ball.Size.Y * 1.04, ball.Size.Z * 1.04)
			else
				local flatRel = Vector3.new(rel.Position.X, 0, rel.Position.Z)
				local dir = if flatRel.Magnitude > 1e-3 then flatRel.Unit else Vector3.new(0, 0, -1)
				local pos = dir * (ball.Size.X / 2 + 0.02) + Vector3.new(0, ball.Size.Y * 0.12, 0)
				rec.off = CFrame.lookAt(pos, pos + dir) * CFrame.Angles(0, math.rad(90), 0)
			end
		end
		if WRAP and NEXT_JOINT[limb.Name] and inst.Name == "PlasterSkin" then
			rec.xray = true -- (carried onto the drawn axis like the X-ray bones)
			rec.radial = Workspace:GetAttribute("HoleAxisScale") or (Config :: any).HOLE_AXIS_SCALE or 1
		end
		if WRAP and NEXT_JOINT[limb.Name] and inst.Name == "Bandage" then
			-- (WRAP_AXIS, the PC's capture 28 Nov: the ring hung in front of the chin and chest like a disc. Its offset came
			-- from the old SKIN piece, which sits shifted and turned against the physics limb, and that offset was carried
			-- onto the drawn axis. Now only WHERE along the limb (t) and WHICH WAY round (dir) are kept, read in the skin
			-- piece's own frame; the ring is put round the DRAWN axis there, its axis along the limb, as wide as the drawn
			-- limb; the tape and seep pieces lie on the drawn skin at that point.)
			local ref = skinPiece
			local lp = ref.CFrame:PointToObjectSpace(inst.Position)
			local hy = ref.Size.Y / 2
			rec.wrapT = math.clamp((hy - lp.Y) / (2 * hy), 0.05, 0.95)
			local worldDir = ref.CFrame:VectorToWorldSpace(Vector3.new(lp.X, 0, lp.Z))
			local d = limb.CFrame:VectorToObjectSpace(worldDir)
			d = Vector3.new(d.X, 0, d.Z)
			rec.wrapDir = if d.Magnitude > 1e-3 then d.Unit else Vector3.new(0, 0, -1)
			local k = Workspace:GetAttribute("HoleAxisScale") or (Config :: any).HOLE_AXIS_SCALE or 1
			rec.wrapRing = inst:IsA("Part") and inst.Shape == Enum.PartType.Cylinder and inst.Size.Y > 0.3
			rec.wrapTilt = math.rad(((rec.wrapT * 1000) % 7) - 3)
			if rec.wrapRing then
				local r0 = (BodyShapeMod.radius(limb.Name, rec.wrapT) or 0.35) * k + 0.05
				inst.Size = Vector3.new(inst.Size.X, r0 * 2, r0 * 2) -- (a ring as wide as the drawn limb there)
			end
		end
		if HOLE_ON_AXIS and NEXT_JOINT[limb.Name] and (inst.Name == "BulletHole" or inst.Name == "BulletStress") then
			local lp = rec.off.Position
			local hy = limb.Size.Y / 2
			local flat = Vector3.new(lp.X, 0, lp.Z)
			rec.t = math.clamp((hy - lp.Y) / (2 * hy), 0.05, 0.95)
			rec.dir = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
			rec.rot = rec.off.Rotation
		end
		if V7_ON_AXIS and NEXT_JOINT[limb.Name] and (inst.Name == "XrayBone" or inst.Name == "XraySlug") then
			rec.xray = true -- (the bone keeps its place along and round the limb, carried onto the drawn axis)
		end
		if B.stuck[inst] then
			return
		end
		B.stuck[inst] = rec
		B.v7Dirty = true
		weld.Enabled = false
		inst.Anchored = true
	end)
end
-- V7_WELD (owner 28 Nov: "their head does not hang on the body when they walk", "they still don't hold the phone").
-- The cause: under RAGDOLL_V7 the ENGINE draws the skin from the physics parts every frame, but the round head, the props
-- in the hand, the holes and the bandages were moved by drive(), which runs every frame only for bodies near and in front
-- of the camera; the others are drawn at FAR_RATE (15 a second), so on a walking body these lagged behind the skin: the
-- head came off the neck, the phone trailed the hand. Under V7 each drawn bone sits at a FIXED offset from its physics
-- part, so once placed they are now WELDED (on this screen) to that part and the engine carries them every frame, at no
-- Lua cost.
local V7_WELD = (Config :: any).V7_WELD == true
local function weldLocal(inst: BasePart, to: BasePart): WeldConstraint
	local w = Instance.new("WeldConstraint")
	w.Name = "V7Weld"
	w.Part0 = to
	w.Part1 = inst
	w.Parent = inst
	inst.Massless = true
	inst.CanCollide = false
	inst.Anchored = false
	return w
end
-- HAND_PROPS (owner, 4th time: "the newspaper etc. is still not in the hand"). The cause: a held prop (the newspaper,
-- the phone, tweezers, a tool) is welded to the hidden physics hand with an offset made for the OLD body (Newspaper
-- gripOf: "DummySkins draws it lower"); on the v6 body the DRAWN hand sits elsewhere and moves with the drawn arm, so the
-- prop hung beside the body. Now every screen takes each prop welded to a body's hand over (its weld off, anchored on
-- this screen only) and puts it each frame in the DRAWN hand: the v6 grip point (BodyShape.HAND.grip) carried by the
-- hand bone, keeping the prop's turn against the hand. When the server lets go (the weld goes), it is given back.
local HAND_PROPS = (Config :: any).HAND_PROPS == true
local gripCache: { [string]: CFrame } = {}
local function gripOff(handName: string): CFrame?
	local c = gripCache[handName]
	if c then
		return c
	end
	local hw = restWorld[handName]
	local H, J = BodyShapeMod.HAND, BodyShapeMod.JOINT
	if not (hw and H and J and H.grip and J.Wrist) then
		return nil
	end
	local v = H.grip - J.Wrist
	if handName == "LeftHand" then
		v = Vector3.new(-v.X, v.Y, v.Z)
	end
	local gw = hw.Position + restFrame:VectorToWorldSpace(v)
	c = hw:Inverse() * (CFrame.new(gw) * restFrame.Rotation)
	gripCache[handName] = c
	return c
end
local function scanProps(body: Body)
	if not HAND_PROPS then
		return
	end
	local B = body :: any
	B.props = B.props or {}
	for _, handName in { "RightHand", "LeftHand" } do
		local hand = body.model:FindFirstChild(handName)
		if hand and hand:IsA("BasePart") then
			for _, j in hand:GetJoints() do
				if (j:IsA("Weld") or j:IsA("WeldConstraint")) and j.Enabled then
					local other = if (j :: any).Part0 == hand then (j :: any).Part1 else (j :: any).Part0
					if other and other:IsA("BasePart") and not B.props[other]
						and (not other:IsDescendantOf(body.model) or other.Name == "FilmPhone" or other:GetAttribute("HandProp") == true)
						and not STICK_NAMES[other.Name] and other:GetAttribute("OnSkin") ~= true then
						B.props[other] = { hand = hand, joint = j, rotRel = hand.CFrame.Rotation:Inverse() * other.CFrame.Rotation, anchored = other.Anchored }
						B.v7Dirty = true
						j.Enabled = false
						other.Anchored = true
					end
				end
			end
		end
	end
end
local function releaseProps(body: Body)
	local B = body :: any
	for prop, rec in B.props or {} do
		if rec.v7weld then
			rec.v7weld:Destroy()
		end
		if prop.Parent then
			prop.Anchored = rec.anchored
			if rec.joint.Parent then
				rec.joint.Enabled = true
			end
		end
	end
	B.props = nil
end
local function placeProps(body: Body, parts: { BasePart }, cframes: { CFrame })
	local B = body :: any
	local props = B.props
	if not props then
		return
	end
	local bc = B.boneCf
	for prop, rec in props do
		if not prop.Parent or not rec.joint.Parent or not rec.hand.Parent then
			-- (the server let go or the prop is gone: give it back as it was)
			if rec.v7weld then
				rec.v7weld:Destroy()
			end
			if prop.Parent then
				prop.Anchored = rec.anchored
			end
			props[prop] = nil
		else
			local boneCf = bc and bc[rec.hand.Name]
			local g = gripOff(rec.hand.Name)
			if rec.v7weld then
				-- (V7_WELD: carried by the hand's weld)
			elseif boneCf and g then
				local at = boneCf * g
				local cf = CFrame.new(at.Position) * (at.Rotation * rec.rotRel)
				if V7_WELD and (body :: any).v7 then
					prop.CFrame = cf
					rec.v7weld = weldLocal(prop, rec.hand)
				else
					table.insert(parts, prop)
					table.insert(cframes, cf)
				end
			end
		end
	end
end
local function unstickAll(body: Body)
	local B = body :: any
	if B.stickConn then
		B.stickConn:Disconnect()
		B.stickConn = nil
	end
	for inst, rec in B.stuck or {} do
		if rec.v7weld then
			rec.v7weld:Destroy()
		end
		if inst.Parent and rec.limb.Parent then
			inst.CFrame = rec.limb.CFrame * rec.off
			inst.Anchored = false
			rec.weld.Enabled = true
		end
	end
	B.stuck = nil
	releaseProps(body)
end
function SmoothBody.watchSkin(body: Body)
	if not ON_SKIN then
		return
	end
	local B = body :: any
	if B.stickConn then
		return
	end
	for _, d in body.model:GetDescendants() do
		stick(body, d)
	end
	B.stickConn = body.model.DescendantAdded:Connect(function(d)
		stick(body, d)
	end)
end

-- RAGDOLL_V7 (V7-1 spike proven 28 Nov, captures v7_limp_front / v7_limp_fall): the engine skins the v6 mesh by itself
-- when its R15 bones hang on the ragdoll's own physics parts (joined by its BallSockets/constraints). So instead of
-- writing 44 bone CFrames every frame, build() moves each R15 bone ONCE onto its physics part at its rest offset; the
-- fingers go with the hand. drive() then only places the mesh, the round head and the holes; the skin has no lag.
local V7 = (Config :: any).RAGDOLL_V7 == true
local function v7Attach(body: Body)
	local moved = {}
	for _, d in body.drives do
		local b = d.bone
		if b.Name == d.part.Name or b.Name == "HumanoidRootPart" then
			table.insert(moved, { bone = b, parent = b.Parent, rest = b.CFrame, d = d })
		end
	end
	for _, m in moved do
		m.bone.Parent = m.d.part
		m.bone.CFrame = m.d.off
	end
	;(body :: any).v7 = moved
end
-- Puts every moved bone back under the mesh (reverse order: children first). False when a bone went with a destroyed
-- part: then the mesh is broken and is not pooled.
local function v7Detach(body: Body): boolean
	local moved = (body :: any).v7
	if not moved then
		return true
	end
	;(body :: any).v7 = nil
	local whole = true
	for i = #moved, 1, -1 do
		local m = moved[i]
		local ok = m.bone.Parent ~= nil and pcall(function()
			m.bone.Parent = m.parent
			m.bone.CFrame = m.rest
		end)
		whole = whole and ok
	end
	return whole and body.mesh:FindFirstChild("HumanoidRootPart", true) ~= nil
end

local function drop(body: Body)
	unstickAll(body)
	do
		local B = body :: any
		for _, key in { "meshWeld", "ballWeld" } do
			local w = B[key]
			if w then
				local part = w.Part1
				w:Destroy()
				B[key] = nil
				if part and part.Parent then
					part.Anchored = true -- (V7_WELD undone: the pooled mesh and the ball are placed by code again)
				end
			end
		end
	end
	local whole = v7Detach(body)
	local fg = (body :: any).faceGui
	if fg and fg.Parent then
		fg.Enabled = true
		for _, g in fg.Parent:GetChildren() do
			if g:IsA("SurfaceGui") and g.Name == "CrashMark" then
				g.Adornee = nil
			end
		end
	end
	if body.face and body.face.Parent then
		body.face.Adornee = nil
		body.face.Enabled = true
	end
	if body.ball and body.ball.Parent then
		body.ball:Destroy() -- (the skull goes with it)
	end
	showBlocks(body)
	if body.mesh.Parent then
		if whole and #meshPool < POOL_MAX and body.mesh.Name == "SmoothBody" then
			body.mesh.Parent = nil -- (AUDIT 38: kept for the next body, no clone/destroy at the edge)
			table.insert(meshPool, body.mesh)
		else
			body.mesh:Destroy()
		end
	end
	bodies[body.model] = nil
end

-- THE v6 FIT PASS, owner's test C (27 Nov: "ansigtet matcher ikke kroppen"): a v6 body wears the ROUND head of the
-- approved renders, in the body's own light grey, instead of the old dark cylinder head; the game's living face
-- (the Face SurfaceGui that FaceLife drives) is shown on the round head (Adornee), the old head hidden on this screen.
local GLASS_V6 = V6 and (Config :: any).BODY_FIT == true and ReplicatedStorage:FindFirstChild("SmoothBodyV6") ~= nil
local HEAD_GREY = Color3.fromRGB(166, 166, 169)
local HEAD_SIZE = 1.7 -- (BodyShape.HEAD radius 0.84)
local HEAD_LIFT = 0.15 -- the round head's centre above the physics head's centre (it sits on the short v6 neck)
local function roundHead(body: Body)
	if not GLASS_V6 then
		return
	end
	local head = body.model:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return
	end
	local ball = Instance.new("Part")
	ball.Name = "RoundHead"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(HEAD_SIZE, HEAD_SIZE, HEAD_SIZE)
	ball.Color = HEAD_GREY
	ball.Material = Enum.Material.SmoothPlastic
	-- (27 Nov late, owner: "Hovedet bugger på kroppen": welded to the physics head, the ball moved with the physics
	-- while the mesh's neck is drawn from the bone chain every frame, so the head wobbled on the neck. Now it is
	-- anchored and placed in drive() from the mesh's own Head bone, in the same frame as the body.)
	ball.CanCollide, ball.CanQuery, ball.CanTouch, ball.Massless, ball.Anchored = false, false, false, true, true
	ball.CastShadow = true
	ball.CFrame = head.CFrame * CFrame.new(0, HEAD_LIFT, 0)
	ball.Parent = body.folder
	body.ball = ball
	if head.LocalTransparencyModifier ~= 1 then
		head.LocalTransparencyModifier = 1
	end
	body.hidden[head] = true
	local face = head:FindFirstChild("Face")
	if face and face:IsA("SurfaceGui") then
		if (Config :: any).FACE_ON_SKIN then
			-- (owner 27 Nov late, the 10th time: "HVORFOR BUGGER ANSIGTET IGENNEM". The cause: the face is a SurfaceGui, a
			-- FLAT square; on the round head it only touches the ball's front point, so from the side it stuck out of the
			-- head like a card. FACE_ON_SKIN: the same face picture as a Decal on the ball itself, which Roblox draws ON
			-- the round surface; it follows every expression change; the flat gui is switched off on this screen.)
			face.Enabled = false
			local B0 = body :: any
			B0.faceGui = face -- (drop() switches it back on: a far body keeps its face)
			local img = face:FindFirstChildWhichIsA("ImageLabel")
			local decal = Instance.new("Decal")
			decal.Name = "FaceSkin"
			decal.Face = Enum.NormalId.Front
			decal.Texture = if img then img.Image else ""
			decal.Parent = ball
			if img then
				img:GetPropertyChangedSignal("Image"):Connect(function()
					decal.Texture = img.Image
				end)
			end
			local B = body :: any
			B.faceDecal = decal
			-- the crash-test marks on the old head's sides would float beside the bigger round head: drawn on the ball too
			for _, g in head:GetChildren() do
				if g:IsA("SurfaceGui") and g.Name == "CrashMark" then
					g.Adornee = ball
				end
			end
		else
			face.Adornee = ball
			body.face = face
		end
	end
	-- (THE FINISH LINE, round-head accessories: a hat, a cap, a sweatband or headphones welded on the old smaller head by
	-- the server would sink into the bigger round one: on this screen everything welded on above the head's middle is
	-- lifted to the round head's top, now and when it comes later.)
	local lift = (HEAD_LIFT + HEAD_SIZE / 2) - head.Size.Y / 2
	local lifted: { [Instance]: boolean } = {}
	local function raise(w: Instance)
		if lifted[w] or lift <= 0.02 then
			return
		end
		if w:IsA("WeldConstraint") then
			local other = if w.Part0 == head then w.Part1 elseif w.Part1 == head then w.Part0 else nil
			if other and other ~= ball and not other:IsDescendantOf(ball) and other.Parent ~= body.model and head.CFrame:PointToObjectSpace(other.Position).Y > 0.25 then
				lifted[w] = true
				w.Enabled = false
				other.CFrame = other.CFrame + head.CFrame.UpVector * lift
				w.Enabled = true
			end
		elseif (w:IsA("Weld") or w:IsA("Motor6D")) and w.Part0 == head and w.Part1 and w.Part1.Parent ~= body.model and w.C0.Position.Y > 0.25 then
			lifted[w] = true
			w.C0 = w.C0 + Vector3.new(0, lift, 0)
		elseif w:IsA("Weld") and w.Part1 == head and w.Part0 and w.Part0.Parent ~= body.model and w.C1.Position.Y > 0.25 then
			lifted[w] = true -- (an Accessory's weld: Handle to Head)
			w.C1 = w.C1 + Vector3.new(0, lift, 0)
		end
	end
	for _, d in body.model:GetDescendants() do
		raise(d)
	end
	body.model.DescendantAdded:Connect(function(d)
		if body.ball and body.ball.Parent then
			task.defer(raise, d)
		end
	end)
	-- (owner's v6 test B: the whole skeleton in X-ray, the head too: a skull, two dark eye holes and a jaw inside the
	-- round head, shown only while the body is glass)
	local skull = {}
	local function piece(shape: Enum.PartType, size: Vector3, at: CFrame, colour: Color3)
		local p = Instance.new("Part")
		p.Name = "XraySkull"
		p.Shape = shape
		p.Size = size
		p.Color = colour
		p.Material = Enum.Material.SmoothPlastic
		p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.Anchored, p.CastShadow = false, false, false, true, false, false
		p.Transparency = 1
		p.CFrame = ball.CFrame * at
		local pw = Instance.new("WeldConstraint")
		pw.Part0 = ball
		pw.Part1 = p
		pw.Parent = p
		p.Parent = ball
		table.insert(skull, p)
	end
	local BONE = Color3.fromRGB(236, 226, 200)
	-- (XRAY_SKULL_MESH, RUN 2.4: the skull was a plain ball with two ball eyes and a block jaw. Now a real skull mesh (a
	-- cranium, cheekbones, eye holes, a jaw with teeth: ReplicatedStorage.XrayAssets.Skull, Creator Store, no scripts),
	-- 1.3 studs tall, centred in the 1.7 round head, its face to the head's front.)
	local tmpl = (Config :: any).XRAY_SKULL_MESH and game:GetService("ReplicatedStorage"):FindFirstChild("XrayAssets")
	local skullModel = tmpl and tmpl:FindFirstChild("Skull")
	if skullModel and skullModel:IsA("Model") then
		local pivot = skullModel:GetPivot()
		for _, src in skullModel:GetDescendants() do
			if src:IsA("BasePart") then
				local p = src:Clone()
				for _, k in p:GetChildren() do
					if not (k:IsA("SurfaceAppearance") or k:IsA("SpecialMesh")) then
						k:Destroy()
					end
				end
				p.Name = "XraySkull"
				p.Color = BONE
				p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.Anchored, p.CastShadow = false, false, false, true, false, false
				p.Transparency = 1
				p.CFrame = ball.CFrame * CFrame.new(0, 0.05, 0.02) * pivot:ToObjectSpace(src.CFrame)
				local pw = Instance.new("WeldConstraint")
				pw.Part0 = ball
				pw.Part1 = p
				pw.Parent = p
				p.Parent = ball
				table.insert(skull, p)
			end
		end
	else
		piece(Enum.PartType.Ball, Vector3.one * 1.22, CFrame.new(0, 0.1, 0.02), BONE)
		piece(Enum.PartType.Ball, Vector3.one * 0.3, CFrame.new(-0.24, 0.12, -0.5), Color3.fromRGB(60, 52, 48))
		piece(Enum.PartType.Ball, Vector3.one * 0.3, CFrame.new(0.24, 0.12, -0.5), Color3.fromRGB(60, 52, 48))
		piece(Enum.PartType.Block, Vector3.new(0.7, 0.24, 0.5), CFrame.new(0, -0.48, -0.22), BONE)
	end
	body.skull = skull
end

local function build(model: Model): Body?
	local mesh0 = restMesh
	if not mesh0 then
		return nil
	end
	local folder = model:FindFirstChild("Skins")
	local pelvis = model:FindFirstChild("LowerTorso")
	if not (folder and pelvis and pelvis:IsA("BasePart")) then
		return nil -- (DummySkins dresses it first)
	end
	-- The dummy's own rest: every joint from its rig attachments, measured in the pelvis frame.
	local parts: { [string]: BasePart } = {}
	local joints: { [string]: Vector3 } = {}
	for name, att in JOINT do
		local p = model:FindFirstChild(name)
		local a = p and p:IsA("BasePart") and attachment(p, att) or nil
		if not (p and p:IsA("BasePart") and a) then
			return nil
		end
		parts[name] = p
		joints[name] = a.Position
	end
	-- Proportions: hip to ankle, through the dummy's chain (hip->knee in the thigh, knee->ankle in the shin).
	local thigh, shin = parts.LeftUpperLeg, parts.LeftLowerLeg
	local knee = attachment(thigh, "LeftKneeRigAttachment")
	local ankle = attachment(shin, "LeftAnkleRigAttachment")
	if not (knee and ankle) then
		return nil
	end
	local leg = (knee.Position - joints.LeftUpperLeg).Magnitude + (ankle.Position - joints.LeftLowerLeg).Magnitude
	if math.abs(leg / restLeg - 1) > 0.15 then
		refused[model] = os.clock()
		return nil
	end
	local mesh = table.remove(meshPool) or mesh0:Clone()
	mesh.Name = "SmoothBody"
	mesh.Anchored = true
	mesh.CanCollide = false
	mesh.CanQuery = false
	mesh.CanTouch = false
	mesh.Massless = true
	mesh.CastShadow = true
	local torsoSkin = folder:FindFirstChild(if V2 then "LeftUpperLeg" else "UpperTorso")
	local look = if torsoSkin and torsoSkin:IsA("BasePart") then torsoSkin else pelvis
	mesh.Color = look.Color
	-- (FIXES_28NOV 13, V6_EVERYONE: a crowd person wears the v6 body too, its colour map tinted by the role's shirt)
	local tint = model:GetAttribute("CrowdTint")
	if typeof(tint) == "Color3" then
		local sa = mesh:FindFirstChildOfClass("SurfaceAppearance")
		if sa then
			pcall(function()
				(sa :: any).Color = (tint :: Color3):Lerp(Color3.new(1, 1, 1), 0.25)
			end)
		end
	end
	mesh.Material = look.Material
	mesh.Reflectance = look.Reflectance
	mesh.TextureID = ""
	local drives: { Drive } = {}
	local digits: { Digit } = {}
	local bonesByName: { [string]: Bone } = {}
	for _, b in mesh:GetDescendants() do
		if b:IsA("Bone") then
			bonesByName[b.Name] = b
		end
	end
	-- Each R15 bone: the virtual rest part that would hold it (the bone at the part's joint, turned like the body), then
	-- the bone's offset from that part. Driven parents first (GetDescendants order is depth first).
	local function restPartOf(name: string): CFrame
		local jointRot = CFrame.new(restWorld[name].Position) * restFrame
		return jointRot * CFrame.new(joints[name]):Inverse()
	end
	local driveIndex: { [Instance]: number } = {}
	local fk = (V2 and templateName() == "SmoothBodyV2") or templateName() == "SmoothBodyV3" or templateName() == "SmoothBodyV6"
	for _, b in mesh:GetDescendants() do
		if b:IsA("Bone") then
			local name = if b.Name == "HumanoidRootPart" then "LowerTorso" else b.Name
			local part = parts[name]
			local w = restWorld[b.Name]
			if part and w then
				local parentBone = b.Parent
				local pIdx = if fk and parentBone then driveIndex[parentBone] else nil
				table.insert(drives, {
					bone = b,
					part = part,
					off = restPartOf(name):Inverse() * w,
					parent = pIdx,
					localPos = if pIdx and parentBone then restWorld[parentBone.Name]:PointToObjectSpace(w.Position) else Vector3.zero,
					rot = restFrame:Inverse() * w.Rotation,
				})
				driveIndex[b] = #drives
			end
		end
	end
	-- Fingers: curl toward the palm (the palm faces the body), spread across the hand.
	local front = restFrame.LookVector
	for name, b in bonesByName do
		local side, finger, seg = string.match(name, "^(%u%l+)(%u%l+)(%d)$")
		if side and finger and seg and (LANE[finger] or finger == "Thumb") then
			local n = tonumber(seg) or 1
			local w = restWorld[name]
			local nextBone = bonesByName[side .. finger .. tostring(n + 1)]
			local tip = if nextBone then restWorld[nextBone.Name].Position else w.Position + (w.Position - restWorld[(if n > 1 then side .. finger .. tostring(n - 1) else side .. "Hand")].Position)
			local dir = (tip - w.Position)
			dir = if dir.Magnitude > 1e-4 then dir.Unit else -restFrame.UpVector
			local toPalm = if side == "Left" then restFrame.RightVector else -restFrame.RightVector
			local curlAxis = dir:Cross(toPalm)
			local spreadAxis = dir:Cross(front)
			table.insert(digits, {
				bone = b,
				rest = b.CFrame,
				curlAxis = if curlAxis.Magnitude > 1e-4 then w:VectorToObjectSpace(curlAxis.Unit) else Vector3.xAxis,
				spreadAxis = if spreadAxis.Magnitude > 1e-4 then w:VectorToObjectSpace(spreadAxis.Unit) else Vector3.zAxis,
				seg = n,
				lane = LANE[finger] or 0,
				thumb = finger == "Thumb",
				left = side == "Left",
			})
		end
	end
	local body: Body = {
		model = model,
		folder = folder,
		mesh = mesh,
		meshOff = restPartOf("LowerTorso"):Inverse() * mesh0.CFrame,
		pelvis = pelvis,
		drives = drives,
		digits = digits,
		curl = table.clone(POSES.Relaxed),
		hidden = {},
		acc = 0,
		posed = false,
	}
	mesh.CFrame = pelvis.CFrame * body.meshOff
	mesh.Parent = folder
	if V7 then
		v7Attach(body)
	end
	bodies[model] = body
	roundHead(body)
	SmoothBody.watchSkin(body) -- (ON_SKIN: holes and bandages move with the drawn limb)
	return body
end

-- Is this body's X-ray look on (its skins see-through)?
local XRAY_GLASS = 0.78
-- (FIXES_28NOV 9, Config.XRAY_CALM, owner: "X-ray 2/10, hurts the eyes": the classic X-ray look: the body a dark navy
-- see-through silhouette (0.6), the pale ivory bones inside, the face hidden; no glow, no flicker)
local XRAY_CALM = (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")) :: any).XRAY_CALM == true
local XRAY_NAVY = Color3.fromRGB(28, 42, 84)
if XRAY_CALM then
	XRAY_GLASS = 0.6
end
local function xrayed(body: Body): boolean
	for _, s in body.folder:GetChildren() do
		if s:IsA("BasePart") and s ~= body.mesh and JOINT[s.Name] and s.Transparency > 0.01 then
			return true
		end
	end
	return false
end

local function hideBlocks(body: Body)
	for _, d in body.folder:GetChildren() do
		if d:IsA("BasePart") and d ~= body.mesh and HIDE_NAMES[d.Name] then
			if d.LocalTransparencyModifier ~= 1 then
				d.LocalTransparencyModifier = 1
			end
			body.hidden[d] = true
			if d.Name == "TestMark" then
				for _, dec in d:GetChildren() do
					if dec:IsA("Decal") and dec.Transparency ~= 1 then
						dec.Transparency = 1
						body.hidden[dec] = true
					end
				end
			end
		end
	end
end

local function d0Head(body: Body): CFrame
	local h = body.model:FindFirstChild("Head")
	return if h and h:IsA("BasePart") then h.CFrame else body.pelvis.CFrame
end

local function drive(body: Body)
	local headCf: CFrame? = nil
	local mesh = body.mesh
	if not (body :: any).meshWeld then
		mesh.CFrame = body.pelvis.CFrame * body.meshOff
		if V7_WELD and (body :: any).v7 then
			-- (V7_IDLE: the skinned mesh rides on the pelvis; its bones are already on the physics parts)
			(body :: any).meshWeld = weldLocal(mesh, body.pelvis)
		end
	end
	-- (LAG-FREE 2 item 3: one table per body, cleared each draw, not a new one every frame)
	local cfs: { CFrame } = (body :: any).cfs
	if cfs then
		table.clear(cfs)
	else
		cfs = {}
		;(body :: any).cfs = cfs
	end
	for i, d in body.drives do
		local cf
		local p = d.parent
		if (body :: any).v7 then
			-- (V7_SAME_FRAME: with RAGDOLL_V7 the engine draws the skin from the PHYSICS parts, so the round head, the holes and
			-- the bandages must use the physics parts too. They used the old FK chain, which the skin no longer follows: the
			-- head hung off the body when it walked, and holes slid off or into the limbs.)
			cf = d.part.CFrame * d.off
		elseif p and cfs[p] then
			cf = CFrame.new(cfs[p]:PointToWorldSpace(d.localPos)) * (d.part.CFrame.Rotation * d.rot)
		else
			cf = d.part.CFrame * d.off
		end
		cfs[i] = cf
		if not (body :: any).v7 then
			d.bone.WorldCFrame = cf
		end
		if d.part.Name == "Head" and d.bone.Name == "Head" then
			headCf = cf
		end
		if HOLE_ON_AXIS then
			local B2 = body :: any
			B2.boneCf = B2.boneCf or {}
			B2.boneCf[d.bone.Name] = cf
		end
		if ON_SKIN and d.bone.Name == d.part.Name then
			-- (ON_SKIN: where this limb is DRAWN this frame (the bone's frame back to its part's), for the holes and bandages)
			local B0 = body :: any
			B0.drawn = B0.drawn or {}
			B0.drawn[d.part] = cf * d.off:Inverse()
		end
	end
	if ON_SKIN then
		-- Every hole, stress ring, bandage and plaster on this body moves with the DRAWN limb, in the same frame as the mesh,
		-- so it sits exactly where it was put on the skin (before, they were welded to the hidden physics limb, which the
		-- FK-drawn mesh does not follow exactly: they hung under or over the skin and glitched as it moved).
		local B1 = body :: any
		local stuck = B1.stuck
		if stuck and B1.drawn then
			local parts, cframes = B1.movParts or {}, B1.movCFs or {}
			table.clear(parts)
			table.clear(cframes)
			B1.movParts, B1.movCFs = parts, cframes
			local toWeld = B1.toWeld or {}
			table.clear(toWeld)
			B1.toWeld = toWeld
			local weldNow = V7_WELD and B1.v7
			for inst, rec in stuck do
				if not inst.Parent then
					stuck[inst] = nil
				elseif (rec :: any).v7weld then
					-- (V7_WELD: welded to its part after its first placement; the engine carries it)
				else
					if weldNow then
						table.insert(toWeld, inst)
					end
					local at = B1.drawn[rec.limb]
					local r: any = rec
					if r.ball then
						if r.ball.Parent then
							at = nil
							r.placed = true
							table.insert(parts, inst)
							table.insert(cframes, r.ball.CFrame * rec.off)
						end
					end
					local bc = B1.boneCf
					if r.wrapT and bc and not r.ball then
						local WA, WB = bc[rec.limb.Name], bc[NEXT_JOINT[rec.limb.Name]]
						if WA and WB then
							local a, b = WA.Position, WB.Position
							local along = b - a
							if along.Magnitude > 0.05 then
								local down = along.Unit
								local side = rec.limb.CFrame:VectorToWorldSpace(r.wrapDir)
								side = side - down * side:Dot(down)
								side = if side.Magnitude > 1e-3 then side.Unit else WA.RightVector
								local centre = a + along * r.wrapT
								local cfW: CFrame
								if r.wrapRing then
									cfW = CFrame.fromMatrix(centre, down, side) * CFrame.Angles(r.wrapTilt, 0, 0) -- (the ring's axis along the limb)
								else
									local k = Workspace:GetAttribute("HoleAxisScale") or (Config :: any).HOLE_AXIS_SCALE or 1
									local rad = (BodyShapeMod.radius(rec.limb.Name, r.wrapT) or 0.35) * k + 0.07
									cfW = CFrame.fromMatrix(centre + side * rad, side, down) -- (flat on the skin, facing out)
								end
								at = nil
								r.placed = true
								table.insert(parts, inst)
								table.insert(cframes, cfW)
							end
						end
					end
					if r.xray and bc and not r.ball then
						local XA, XB = bc[rec.limb.Name], bc[NEXT_JOINT[rec.limb.Name]]
						if XA and XB then
							local a, b = XA.Position, XB.Position
							local len = (b - a).Magnitude
							if len > 0.05 then
								local up = (a - b) / len
								local right = rec.limb.CFrame.RightVector
								right = right - up * right:Dot(up)
								right = if right.Magnitude > 1e-3 then right.Unit else XA.RightVector
								local frame = CFrame.fromMatrix((a + b) / 2, right, up)
								local o = rec.off
								local k = len / math.max(rec.limb.Size.Y, 0.1)
								local rk = r.radial or 1
								at = nil
								r.placed = true
								table.insert(parts, inst)
								table.insert(cframes, frame * CFrame.new(o.X * rk, o.Y * k, o.Z * rk) * o.Rotation)
							end
						end
					end
					local A = r.t and bc and bc[rec.limb.Name]
					local Bn = A and bc[NEXT_JOINT[rec.limb.Name]]
					if A and Bn and not r.xray then
						local a, b = A.Position, Bn.Position
						local along = b - a
						if along.Magnitude > 0.05 then
							local down = along.Unit
							local R = A.Rotation
							local side = rec.limb.CFrame:VectorToWorldSpace(r.dir) -- (dir is in the physics limb's frame; the bone's may be turned)
							side = side - down * side:Dot(down)
							side = if side.Magnitude > 1e-3 then side.Unit else R.RightVector
							-- (HOLE_AXIS_SCALE: the drawn mesh's surface against BodyShape's radius; a workspace attribute of the same name
							-- overrides it live, for tuning by eye)
							local k = Workspace:GetAttribute("HoleAxisScale") or (Config :: any).HOLE_AXIS_SCALE or 1
							local rad = (BodyShapeMod.radius(rec.limb.Name, r.t) or 0.35) * k + 0.008
							local pos = a + along * r.t + side * rad
							at = nil
							table.insert(parts, inst)
							table.insert(cframes, CFrame.fromMatrix(pos, side, down)) -- (the hole is thin along X: X faces out)
						end
					end
					if at then
						table.insert(parts, inst)
						table.insert(cframes, at * rec.off)
					elseif not r.placed and not (A and Bn) and rec.limb.Parent then
						-- (WRAP_ON_SKIN: no drawn frame for its limb: it follows the limb itself; never left hanging)
						table.insert(parts, inst)
						table.insert(cframes, rec.limb.CFrame * rec.off)
					end
					r.placed = nil
				end
			end
			if #parts > 0 then
				Workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
			end
			for _, inst in toWeld do
				local rec: any = stuck[inst]
				local to = if rec and rec.ball then rec.ball else rec and rec.limb
				if rec and to and to.Parent and inst.Parent and not rec.v7weld then
					rec.v7weld = weldLocal(inst, to)
				end
			end
		end
	end
	if HAND_PROPS and (body :: any).props then
		local B3 = body :: any
		local pp, pc = B3.propParts or {}, B3.propCFs or {}
		table.clear(pp)
		table.clear(pc)
		B3.propParts, B3.propCFs = pp, pc
		placeProps(body, pp, pc)
		if #pp > 0 then
			Workspace:BulkMoveTo(pp, pc, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
	local ball = body.ball
	if ball and headCf then
		local B = body :: any
		if not B.ballOff then
			B.ballOff = headCf:Inverse() * (d0Head(body) * CFrame.new(0, HEAD_LIFT, 0))
		end
		if not B.ballWeld then
			ball.CFrame = headCf * B.ballOff
			local headPart = body.model:FindFirstChild("Head")
			if V7_WELD and B.v7 and headPart and headPart:IsA("BasePart") then
				B.ballWeld = weldLocal(ball, headPart) -- (V7_WELD: the head rides on the neck every frame)
			end
		end
	end
end

local function poseFingers(body: Body, dt: number)
	local name = poseOf(body.model)
	local target = POSES[name] or POSES.Relaxed
	local k = 1 - math.exp(-10 * dt)
	local moved = false
	-- (the pointing index straightens and the gripping is the right hand's only: both eased like the rest)
	local B = body :: any
	local pointW, gripW = B.pointW or 0, B.gripW or 0
	B.pointW = pointW + ((if name == "Point" then 1 else 0) - pointW) * k
	B.gripW = gripW + ((if name == "Grip" then 1 else 0) - gripW) * k
	if math.abs(B.pointW - pointW) > 0.002 or math.abs(B.gripW - gripW) > 0.002 then
		moved = true
	end
	for i = 1, 6 do
		local c = body.curl[i] + (target[i] - body.curl[i]) * k
		if math.abs(c - body.curl[i]) > 0.05 then
			moved = true
		end
		body.curl[i] = c
	end
	if not moved and body.posed then
		return
	end
	body.posed = true
	for _, g in body.digits do
		local idx = if g.thumb then 3 + math.min(g.seg, 2) else math.min(g.seg, 3)
		local curl = body.curl[idx]
		if g.left and B.gripW > 0 then
			curl += (POSES.Relaxed[idx] - curl) * B.gripW -- (the left hand stays relaxed while the right one holds)
		end
		if g.lane == 1.5 and not g.thumb and B.pointW > 0 then
			curl *= 1 - B.pointW -- (the index points)
		end
		local cf = g.rest * CFrame.fromAxisAngle(g.curlAxis, rad(curl))
		if g.seg == 1 and not g.thumb then
			cf *= CFrame.fromAxisAngle(g.spreadAxis, rad(g.lane * 5 * (body.curl[6] - 1)))
		end
		g.bone.CFrame = cf
	end
end

local farAcc = 0
local function step(dt: number)
	local camera = Workspace.CurrentCamera
	local dummies = Workspace:FindFirstChild("Dummies")
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local camLook = camera.CFrame.LookVector
	farAcc += dt
	local farTick = farAcc >= SmoothBody.FAR_RATE
	if farTick then
		farAcc = 0
		-- Drop the gone and the far; build the nearest new ones (2 an update at most).
		local count = 0
		for model, body in bodies do
			local gone = not model.Parent or not body.folder.Parent or not body.pelvis.Parent or not body.mesh.Parent
			if gone or (body.pelvis.Position - eye).Magnitude > SmoothBody.DROP_REACH then
				drop(body)
			else
				count += 1
				scanProps(body) -- (HAND_PROPS: a prop newly put in a hand is taken over)
			end
		end
		if dummies and count < SmoothBody.MAX_BODIES then
			local list: { { m: Model, d: number } } = {}
			for _, m in dummies:GetChildren() do
				if m:IsA("Model") and not bodies[m] and (m:GetAttribute("Mannequin") == true or (V6_EVERYONE and m:GetAttribute("CrowdTint") ~= nil)) and not (refused[m] and os.clock() - refused[m] < 30) then
					local pelvis = m:FindFirstChild("LowerTorso")
					if pelvis and pelvis:IsA("BasePart") then
						local d = (pelvis.Position - eye).Magnitude
						if d <= SmoothBody.BUILD_REACH then
							table.insert(list, { m = m, d = d })
						end
					end
				end
			end
			table.sort(list, function(a, b)
				return a.d < b.d
			end)
			for i = 1, math.min(#list, SmoothBody.MAX_BODIES - count, 2) do
				build(list[i].m)
			end
		end
	end
	local xrayOn = Players.LocalPlayer:GetAttribute("XRayOn") == true -- (LAG-FREE 2 item 3: read once a frame, not per body)
	for _, body in bodies do
		local hidden = body.model:GetAttribute("MachineHidden") == true
		if GLASS_V6 and not hidden then
			-- (THE v6 FIT PASS item 3 + the owner's A2: only the X-RAY toggle turns the whole v6 body to glass; a limb shot 3
			-- times in a row shows its own bones through a solid body (DummySkins limbGlow), the mesh never changes for it)
			local want = if xrayOn and xrayed(body) then XRAY_GLASS else 0
			if body.mesh.Transparency ~= want then
				body.mesh.Transparency = want
				if XRAY_CALM then
					local skin = body.folder:FindFirstChild(if V2 then "LeftUpperLeg" else "UpperTorso")
					local colour = if want > 0 then XRAY_NAVY elseif skin and skin:IsA("BasePart") then skin.Color else body.mesh.Color
					body.mesh.Color = colour
					-- (the v6 mesh draws its SurfaceAppearance colour map over Color: tint the map itself; the map's grey
					-- times this blue gives the dark navy)
					local sa = body.mesh:FindFirstChildOfClass("SurfaceAppearance")
					if sa then
						pcall(function()
							local tint = body.model:GetAttribute("CrowdTint")
							;(sa :: any).Color = if want > 0 then Color3.fromRGB(52, 74, 150) elseif typeof(tint) == "Color3" then tint:Lerp(Color3.new(1, 1, 1), 0.25) else Color3.new(1, 1, 1)
						end)
					end
					if body.ball then
						body.ball.Color = if want > 0 then XRAY_NAVY else HEAD_GREY
					end
				end
			end
			hideBlocks(body)
		elseif xrayed(body) or hidden then
			-- (the X-ray look shows the glass skins and the bones; a machine hides everything)
			if body.mesh.Transparency ~= 1 then
				body.mesh.Transparency = 1
				showBlocks(body)
			end
			if hidden then
				hideBlocks(body)
			end
		else
			if body.mesh.Transparency ~= 0 then
				body.mesh.Transparency = 0
			end
			if farTick then
				hideBlocks(body)
				local skin = body.folder:FindFirstChild(if V2 then "LeftUpperLeg" else "UpperTorso")
				if skin and skin:IsA("BasePart") and body.mesh.Color ~= skin.Color then
					body.mesh.Color = skin.Color
				end
			end
		end
		if body.ball then
			if body.ball.Transparency ~= body.mesh.Transparency then
				body.ball.Transparency = body.mesh.Transparency
			end
			local fd = (body :: any).faceDecal
			if fd then
				fd.Transparency = if body.ball.Transparency > 0.05 then 1 else 0
			end
			if body.face then
				body.face.Enabled = if XRAY_CALM then body.mesh.Transparency < 0.05 else body.mesh.Transparency < 1
			end
			if body.skull then
				local show = body.mesh.Transparency > 0.05 and body.mesh.Transparency < 1
				local want = if show then 0 else 1
				if body.skull[1].Transparency ~= want then
					for _, p in body.skull do
						p.Transparency = want
					end
				end
			end
		end
		local toBody = body.pelvis.Position - eye
		local near = toBody.Magnitude <= SmoothBody.ANIM_REACH
		-- (LAG-FREE 2 item 3, Config.LAGFREE_SKIN: a near body behind or beside the camera is driven at FAR_RATE only;
		-- a sleeping body (DummyControl's Asleep) is drawn once and then left still)
		if SKIN_CHEAP and near and toBody.Magnitude > 6 and toBody.Unit:Dot(camLook) < 0.25 then
			near = false
		end
		local B = body :: any
		if SKIN_CHEAP and body.model:GetAttribute("Asleep") == true then
			if B.sleptDrawn then
				continue
			end
			B.sleptDrawn = true
		elseif B.sleptDrawn then
			B.sleptDrawn = nil
		end
		body.acc += dt
		-- (V7_IDLE, owner 28 Nov: "ragdolls are still laggy; lag is our number 1 killer". Under RAGDOLL_V7 the engine draws
		-- the skin and, with V7_WELD, carries the mesh, the head, props, holes and bandages by welds: drive() has nothing
		-- left to do once they are placed. It now runs only when something new arrived (a hole, a wrap, a prop), so a
		-- walking or standing body costs no Lua per frame; fingers still pose for the near ones.)
		if V7_WELD and B.v7 and B.meshWeld and (B.ballWeld ~= nil or body.ball == nil) and not B.v7Dirty then
			if near and HAND_POSES then
				poseFingers(body, body.acc)
			end
			body.acc = 0
			continue
		end
		if near or farTick or B.sleptDrawn then
			drive(body)
			if V7_WELD and B.v7 then
				-- (V7_IDLE: clean again once every stuck item is welded)
				local left = false
				for _, rec in B.stuck or {} do
					if not rec.v7weld then
						left = true
						break
					end
				end
				B.v7Dirty = left
			end
			if near and toBody.Magnitude <= SmoothBody.FINGER_REACH then
				poseFingers(body, body.acc)
			end
			body.acc = 0
		end
	end
end

function SmoothBody.start()
	if not Config.SMOOTH_BODY then
		return
	end
	if not readTemplate() then
		local t = ReplicatedStorage:WaitForChild(templateName(), 20)
		if not (t and readTemplate()) then
			return -- (no smooth body in the place: the block skins and the part hands stay)
		end
	end
	pcall(function()
		local hands = require(script.Parent:WaitForChild("RealHands")) :: any
		hands.skip = SmoothBody.has
	end)
	RunService.RenderStepped:Connect(step)
end

return SmoothBody
