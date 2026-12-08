--!strict
-- RAGDOLL FIGHTS' first-person viewmodel (owner 2 Dec: "the combat moves must be visible in first person").
-- In first person Roblox hides your own body; this draws a local copy of your avatar's arms, hands (with the equipped
-- gloves' colour), shirt sleeves and legs in front of the camera instead, and every frame copies each joint's
-- Transform from your real character, which ArenaAnim and the Animator pose. So every move (punch combos, HEAVY,
-- KICK, ELBOW, BLOCK, PARRY, DODGE, GRAB, SLAM, STOMP, DROP KICK, TAUNT, hit reactions and hit-stop) shows with
-- exactly the timing the world body has: no second animation, nothing replayed, no server involvement. The real
-- body stays as it is for everyone else. The copy has no head or torso to see, no collision, no shadow, and is only
-- in the camera while the camera is in first person; the BONE CAM phone in your hand is copied in too.
-- Rebuilt on a new body and when the hands' colour (gloves) changes.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaFx = require(script.Parent:WaitForChild("ArenaFx"))
local ArenaAnim = require(script.Parent:WaitForChild("ArenaAnim"))

local ArenaViewmodel = {}

local player = Players.LocalPlayer
-- (2 Dec fix: the upper arms are hidden: they sat right at the lens and filled the screen; forearms, hands and legs
-- are what a first-person view shows)
local SHOW = {
	LeftLowerArm = true, LeftHand = true, RightLowerArm = true, RightHand = true,
	LeftUpperLeg = true, LeftLowerLeg = true, LeftFoot = true, RightUpperLeg = true, RightLowerLeg = true, RightFoot = true,
}
-- how far behind (+) the eye the copy's body sits (studs), and how much of the camera's pitch the arms follow
-- (2 Dec fix: 0.45 put the shoulders behind the lens; the body now stands just under the eye)
local BACK = 0.05
local PITCH_FOLLOW = 0.55

-- (2 Dec, the first-person FLIGHT root cause) The copy used to live in workspace.CurrentCamera, i.e. in the physical
-- world, standing exactly inside your own body. Its Humanoid (kept so the shirt shows) keeps the torso and head
-- collidable, so the copy pushed your real body up out of itself, the camera rose with it, the copy rose with the
-- camera: you "flew" whenever you were in first person. The copy now lives in a ViewportFrame's WorldModel, a world
-- of its own drawn over the screen with a camera that copies yours every frame: it can never touch, push or stand
-- on anything, and it never clips into a wall either.
local blockEdges: { Frame } = {}
local vpGui: ScreenGui? = nil
local vpFrame: ViewportFrame? = nil
local vpWorld: WorldModel? = nil
local vpCam: Camera? = nil
local function viewport(): (ViewportFrame, WorldModel, Camera)
	if vpFrame and vpWorld and vpCam and vpGui and vpGui.Parent then
		return vpFrame, vpWorld, vpCam
	end
	local g = Instance.new("ScreenGui")
	g.Name = "ArenaViewmodelGui"
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.DisplayOrder = -10 -- (under every HUD)
	g.Enabled = false
	pcall(function()
		(g :: any).ScreenInsets = Enum.ScreenInsets.None
	end)
	g.Parent = player:WaitForChild("PlayerGui")
	local f = Instance.new("ViewportFrame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundTransparency = 1
	f.Ambient = Color3.fromRGB(150, 152, 160)
	f.LightColor = Color3.fromRGB(235, 235, 240)
	f.Parent = g
	local w = Instance.new("WorldModel")
	w.Parent = f
	local c = Instance.new("Camera")
	c.Parent = f
	f.CurrentCamera = c
	-- (7 Dec, FP_GUARD_POSE.block.tint) the BLOCK edges: soft blue from the screen's sides while you block
	table.clear(blockEdges)
	for _, e in { { Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5), UDim2.fromScale(0.25, 1), 0 }, { Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5), UDim2.fromScale(0.25, 1), 180 }, { Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0), UDim2.fromScale(1, 0.22), 90 }, { Vector2.new(0.5, 1), UDim2.fromScale(0.5, 1), UDim2.fromScale(1, 0.22), -90 } } do
		local ef = Instance.new("Frame")
		ef.AnchorPoint = e[1] :: Vector2
		ef.Position = e[2] :: UDim2
		ef.Size = e[3] :: UDim2
		ef.BackgroundColor3 = Color3.fromRGB(60, 170, 255)
		ef.BorderSizePixel = 0
		ef.BackgroundTransparency = 1
		ef.Active = false
		ef.ZIndex = 2
		local gr = Instance.new("UIGradient")
		gr.Rotation = e[4] :: number
		gr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
		gr.Parent = ef
		ef.Parent = g
		table.insert(blockEdges, ef)
	end
	vpGui, vpFrame, vpWorld, vpCam = g, f, w, c
	return f, w, c
end

local vm: Model? = nil
local vmRoot: BasePart? = nil
local pairs_: { { real: any, copy: Motor6D } } = {}
local copyMotor: { [BasePart]: Motor6D } = {} -- (T.FP_GUARD_POSE: each copied part's joint to its parent part)
local eyeY = 1.5
local builtFor: Model? = nil
local handColour: Color3? = nil
local gloveId: any = nil -- (the character's "Glove" attribute the copy was built with)
local gloveBuilt = -1 -- (T.GLOVE_GUARD: how many glove pieces the real body had when the copy was made)
local gloveCheckAt = 0
local function gloveCount(c: Model): number
	local n = 0
	for _, name in { "GloveLeftHand", "GloveRightHand" } do
		local g = c:FindFirstChild(name)
		if g then
			n += #g:GetChildren()
		end
	end
	return n
end
local phoneCopy: Instance? = nil
local rigs: { [string]: (number) -> () } = {} -- (T.FP_FISTS: each side's hand, posed by its finger curl)
local curlNow: { [string]: number } = { Left = 0.8, Right = 0.8 }
local cuffEnd: { [string]: number } = {} -- (8 Dec, T.FP_FISTS.edge: how far up the hand (+Y) the glove / wrist ends)
local arms: { [string]: Weld } = {} -- (8 Dec, T.FP_FISTS.arm: each side's sleeve, shown only while that arm punches)
local fitBack = 0 -- (T.FP_FIT: how far the copy is moved back this frame, smoothed)
-- (2 Dec combat pass) the arms' life: they trail the camera a little on a turn (sway), breathe, bob with the steps;
-- and the camera's directional impact on a confirmed hit (a damped spring, a few degrees, never a long shake)
local swayYaw, swayPitch = 0, 0
local guard = 0 -- (BLOCK in first person) 0..1, smoothed
local kick, kickV = Vector3.zero, Vector3.zero
local kickShown = Vector3.zero
local lastT = os.clock()

local function clear()
	if vm then
		vm:Destroy()
	end
	vm, vmRoot, builtFor, phoneCopy = nil, nil, nil, nil
	table.clear(pairs_)
	table.clear(copyMotor)
	table.clear(rigs)
	table.clear(arms)
	table.clear(cuffEnd)
end

local function jointsOf(model: Model): { [string]: any }
	local out = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") or d:IsA("AnimationConstraint") then
			out[d.Name] = d
		end
	end
	return out
end

local function build(c: Model)
	clear()
	local root = c:FindFirstChild("HumanoidRootPart")
	local head = c:FindFirstChild("Head")
	if not root or not root:IsA("BasePart") or not head or not head:IsA("BasePart") then
		return
	end
	local was = c.Archivable
	c.Archivable = true
	local ok, copy = pcall(function()
		return c:Clone()
	end)
	c.Archivable = was
	if not ok or not copy then
		return
	end
	local m = copy :: Model
	m.Name = "ArenaViewmodel"
	-- strip everything that is not the visible limbs, the clothing and the joints
	for _, d in m:GetDescendants() do
		if d:IsA("BaseScript") or d:IsA("Accessory") or d:IsA("BillboardGui") or d:IsA("ParticleEmitter") or d:IsA("Sound")
			or d:IsA("BallSocketConstraint") or d:IsA("NoCollisionConstraint") or d:IsA("Animator") or d:IsA("AlignOrientation")
			or d:IsA("LinearVelocity") or d:IsA("WeldConstraint") and d.Parent and d.Parent.Name == "ArenaBelt" then
			d:Destroy()
		end
	end
	local phone = m:FindFirstChild("ArenaPhone")
	if phone then
		phone:Destroy() -- (added per frame below, so it follows the real phone's state)
	end
	local belt = m:FindFirstChild("ArenaBelt")
	if belt then
		belt:Destroy()
	end
	-- physics joints become Motor6Ds (a model in the camera is not simulated; Motor6Ds still pose it)
	for _, d in m:GetDescendants() do
		if d:IsA("AnimationConstraint") then
			local a0, a1 = d.Attachment0, d.Attachment1
			if a0 and a1 and a0.Parent and a1.Parent and a0.Parent:IsA("BasePart") and a1.Parent:IsA("BasePart") then
				local mot = Instance.new("Motor6D")
				mot.Name = d.Name
				mot.Part0 = a0.Parent :: BasePart
				mot.Part1 = a1.Parent :: BasePart
				mot.C0 = a0.CFrame
				mot.C1 = a1.CFrame
				mot.Parent = a1.Parent
			end
			d:Destroy()
		end
	end
	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		-- (kept only so the shirt and pants draw on the limbs: no state machine, no physics, no movement)
		pcall(function()
			(hum :: any).EvaluateStateMachine = false
		end)
		for _, st in Enum.HumanoidStateType:GetEnumItems() do
			if st ~= Enum.HumanoidStateType.None then
				pcall(function()
					(hum :: Humanoid):SetStateEnabled(st, false)
				end)
			end
		end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			d.Massless = true
			d.Anchored = d.Name == "HumanoidRootPart"
			d.LocalTransparencyModifier = 0 -- (a copy made while in first person would keep the hidden look)
			-- (2 Dec night) the 3D gloves (GloveBuilder, tagged GlovePart) show too: before, they were hidden here
			-- and first person showed only the bare hand's colour
			if not SHOW[d.Name] and d:GetAttribute("GlovePart") ~= true then
				d.Transparency = 1
				for _, x in d:GetChildren() do
					if x:IsA("Decal") then
						x.Transparency = 1
					end
				end
			end
		end
	end
	-- (8 Dec, owner: "the hands and the forearm must not show: only our own fists, which you make, so boxing gloves
	-- go on top easily; exactly as on the screenshots", T.FP_FISTS; replaces FP_GLOVE_SLEEVE's glove-coloured forearm
	-- and FP_GLOVES_ONLY's floating glove) the copy's hands and forearms are drawn invisible and each hand carries
	-- a big blocky FIST of our own (a palm block, four curled fingers with knuckles, the thumb across them, a short
	-- wrist that runs out of the picture), in the skin's colour. A glove on the hand is scaled up round that fist
	-- (every glove piece stays welded to the hand, so its shape and place are kept, only bigger), and the fist then
	-- takes the glove's colour so the glove's open palm shows no hole. The fist rides the hand, so every punch,
	-- block and pump moves it.
	local fcfg = (T :: any).FP_FISTS
	if fcfg then
		for _, side in { "Left", "Right" } do
			local hand = m:FindFirstChild(side .. "Hand")
			local fa = m:FindFirstChild(side .. "LowerArm")
			if not hand or not hand:IsA("BasePart") then
				continue
			end
			for _, p in { hand, fa } do
				if p and p:IsA("BasePart") then
					p.Transparency = 1
					for _, x in p:GetChildren() do
						if x:IsA("Decal") then
							x.Transparency = 1
						end
					end
				end
			end
			local k = fcfg.size
			-- (hand space, the avatar's own: +Y the wrist, -Y the fingers, the palm toward the body (+X on the left
			-- hand, -X on the right), the thumb forward (-Z), the back of the hand on the other X side. The gloves are
			-- built the same way, so a glove sits on this hand as on the real one.)
			local pS = if side == "Left" then 1 else -1
			local gm = m:FindFirstChild("Glove" .. side .. "Hand")
			local mesh = gm and gm:FindFirstChild("Glove")
			local covered = mesh ~= nil -- (a boxing glove hides the fingers; hand tape leaves them out)
			local skin = (hand :: BasePart).Color
			local fill, fillMat = skin, Enum.Material.SmoothPlastic
			if mesh and mesh:IsA("BasePart") then
				fill, fillMat = mesh.Color, mesh.Material
			end
			local rig = Instance.new("Model")
			rig.Name = "Fist" .. side
			local joints: { { w: Weld, at: CFrame } } = {}
			local function part(name: string, size: Vector3, colour: Color3, mat: Enum.Material): Weld
				local p = Instance.new("Part")
				p.Name = name
				p.Size = size * k
				p.Color = colour
				p.Material = mat
				p.TopSurface = Enum.SurfaceType.Smooth
				p.BottomSurface = Enum.SurfaceType.Smooth
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				p.CastShadow = false
				p.Massless = true
				p.CFrame = (hand :: BasePart).CFrame
				local w = Instance.new("Weld")
				w.Part0 = hand :: BasePart
				w.Part1 = p
				w.Parent = p
				p.Parent = rig
				return w
			end
			local nailColour = skin:Lerp(Color3.fromRGB(255, 196, 204), 0.55)
			local palm = part("Palm", Vector3.new(0.38, 0.86, 0.96), fill, fillMat)
			palm.C0 = CFrame.new(Vector3.new(0, 0.04, 0) * k)
			local wrist = part("Wrist", Vector3.new(0.3, fcfg.wrist, 0.62), if covered then fill else skin, if covered then fillMat else Enum.Material.SmoothPlastic)
			wrist.C0 = CFrame.new(Vector3.new(0, 0.45 + fcfg.wrist / 2, 0) * k)
			-- the sleeve: the reference's dark cuff that runs out of the corner, so no arm or cut wrist shows
			local sl = fcfg.sleeve
			if sl then
				local sleeve = part("Sleeve", Vector3.new(0.62, sl.len, 0.82), sl.color, Enum.Material.Fabric)
				sleeve.C0 = CFrame.new(Vector3.new(0, 0.45 + fcfg.wrist + sl.len / 2, 0) * k)
				if fcfg.arm then
					arms[side] = sleeve
					local sp = sleeve.Part1 :: BasePart
					sp.Transparency = 1 -- (hidden in the guard: only the hands show)
				end
			end
			-- fingers: three segments each (index at the thumb's side), a nail on the last one's back; the thumb two
			local FINGERS = { { z = -0.34, l = 1 }, { z = -0.11, l = 1.07 }, { z = 0.12, l = 1 }, { z = 0.34, l = 0.84 } }
			local SEG = { 0.4, 0.28, 0.24 }
			local fingers: { { segs: { Weld }, nail: Weld, z: number, l: number } } = {}
			if not covered then
				for i, f in FINGERS do
					local segs = {}
					for j, len in SEG do
						table.insert(segs, part("F" .. i .. j, Vector3.new(0.22, len * f.l, 0.2), if j == 2 then skin:Lerp(Color3.new(0, 0, 0), 0.04) else skin, Enum.Material.SmoothPlastic))
					end
					local nail = part("Nail" .. i, Vector3.new(0.04, 0.13, 0.14), nailColour, Enum.Material.SmoothPlastic)
					table.insert(fingers, { segs = segs, nail = nail, z = f.z, l = f.l })
				end
			end
			local thumb = if covered then nil else { part("T1", Vector3.new(0.24, 0.34, 0.22), skin, Enum.Material.SmoothPlastic), part("T2", Vector3.new(0.22, 0.27, 0.2), skin, Enum.Material.SmoothPlastic) }
			local thumbNail = if covered then nil else part("TNail", Vector3.new(0.04, 0.12, 0.13), nailColour, Enum.Material.SmoothPlastic)
			rig.Parent = m
			-- `curl` (radians): how far each finger bends toward the palm; the knuckle takes 0.5 of it, the middle
			-- joint 1.1, the last 0.9 (relaxed ~0.9: the nails turn to the lens; squeezed ~1.3)
			rigs[side] = function(curl: number)
				for _, f in fingers do
					local cf = CFrame.new(Vector3.new(0, -0.42, f.z) * k)
					for j, w in f.segs do
						local len = SEG[j] * f.l * k
						cf *= CFrame.Angles(0, 0, pS * curl * (if j == 1 then 0.5 elseif j == 2 then 1.1 else 1.2))
						w.C0 = cf * CFrame.new(0, -len / 2, 0)
						if j == 3 then
							f.nail.C0 = cf * CFrame.new(-pS * 0.11 * k, -len * 0.62, 0)
						end
						cf *= CFrame.new(0, -len, 0)
					end
				end
				if thumb and thumbNail then
					local cf = CFrame.new(Vector3.new(pS * 0.12, -0.05, -0.44) * k) * CFrame.Angles(0.45, 0, pS * 0.7)
					for j, w in thumb do
						local len = (if j == 1 then 0.34 else 0.27) * k
						cf *= CFrame.Angles(0, 0, pS * curl * (if j == 1 then 0.35 else 0.6))
						w.C0 = cf * CFrame.new(0, -len / 2, 0)
						if j == 2 then
							thumbNail.C0 = cf * CFrame.new(-pS * 0.1 * k, -len * 0.6, 0)
						end
						cf *= CFrame.new(0, -len, 0)
					end
				end
			end
			rigs[side]((fcfg.squeeze and fcfg.squeeze.open) or 0.8)
			-- a glove sits on the hand as on the real one: every piece is welded to the hand, so it is only scaled
			-- (about the hand) from the hand's size to this one's; the palm inside takes the glove's colour and fills
			-- the glove's open palm. Hand tape (no glove mesh) is wrapped round the visible fingers.
			if gm then
				local fit = (T :: any).GLOVE_FIT
				local HS = (hand :: BasePart).Size
				local sY = 0.54 * math.clamp(HS.Y / 0.54, 0.75, if fit then fit.maxScale else 1.6)
				local f = k * (if covered then fcfg.glove else fcfg.wrap) / sY
				for _, p in gm:GetDescendants() do
					if p:IsA("BasePart") then
						p.Size *= f
						local w = p:FindFirstChildOfClass("Weld")
						if w and w.Part0 == hand then
							w.C0 = CFrame.new(w.C0.Position * f) * w.C0.Rotation
						end
					end
				end
			end
			-- (8 Dec, T.FP_FISTS.edge) where the glove's cuff ends up the hand (the wrist's end without a glove);
			-- a boxing glove hides the wrist piece
			local top = (0.45 + fcfg.wrist) * k
			if covered then
				top = 0
				local wp = wrist.Part1 :: BasePart
				wp.Transparency = 1
				-- (8 Dec, owner's block screenshot: "there is a square in the boxing gloves") the palm block's corners
				-- poked out through the round glove: the glove alone shows
				local pp = palm.Part1 :: BasePart
				pp.Transparency = 1
			end
			if gm then
				for _, p in gm:GetDescendants() do
					local w = if p:IsA("BasePart") then p:FindFirstChildOfClass("Weld") else nil
					if w and w.Part0 == hand then
						local cf = w.C0 * w.C1:Inverse()
						local hs = (p :: BasePart).Size / 2
						for _, sx in { -1, 1 } do
							for _, sy in { -1, 1 } do
								for _, sz in { -1, 1 } do
									top = math.max(top, (cf * Vector3.new(sx * hs.X, sy * hs.Y, sz * hs.Z)).Y)
								end
							end
						end
					end
				end
			end
			cuffEnd[side] = top
		end
	end
	local real = jointsOf(c)
	for name, j in jointsOf(m) do
		if j:IsA("Motor6D") and real[name] then
			table.insert(pairs_, { real = real[name], copy = j })
		end
		if j:IsA("Motor6D") and j.Part1 then
			copyMotor[j.Part1 :: BasePart] = j
		end
	end
	-- (7 Dec, owner: "why can I see the arm flying", T.FP_GUARD_POSE.sleeve) in the screen guard the forearm's elbow end
	-- could show in the picture (on wide screens, or when the arms lag a fast look down): the copy's forearms are made
	-- `sleeve` times longer toward the elbow (the wrist end stays at the glove, both joints keep their distance), so the
	-- sleeve always runs out of the picture
	local gpose = (T :: any).FP_GUARD_POSE
	if gpose and gpose.sleeve and gpose.sleeve > 1 then
		for _, side in { "Left", "Right" } do
			local fa = m:FindFirstChild(side .. "LowerArm")
			local hand = m:FindFirstChild(side .. "Hand")
			local el = if fa and fa:IsA("BasePart") then copyMotor[fa] else nil
			local wr = if hand and hand:IsA("BasePart") then copyMotor[hand] else nil
			if fa and fa:IsA("BasePart") and el and wr and wr.Part0 == fa then
				local d = (gpose.sleeve - 1) * fa.Size.Y / 2
				fa.Size = Vector3.new(fa.Size.X, fa.Size.Y * gpose.sleeve, fa.Size.Z)
				el.C1 = CFrame.new(0, -d, 0) * el.C1
				wr.C0 = CFrame.new(0, -d, 0) * wr.C0
			end
		end
	end
	eyeY = (head.Position.Y + head.Size.Y * 0.15) - root.Position.Y
	vm = m
	vmRoot = m:FindFirstChild("HumanoidRootPart") :: BasePart? -- lihfolk-ignore: findfirstchild-chain (a cast; step() checks it)
	builtFor = c
	local rh = c:FindFirstChild("RightHand")
	handColour = if rh and rh:IsA("BasePart") then rh.Color else nil
	gloveId = c:GetAttribute("Glove")
	gloveBuilt = gloveCount(c)
end

-- Is the local camera in first person (inside or right at the head)?
local function firstPerson(c: Model): boolean
	local cam = workspace.CurrentCamera
	local head = c:FindFirstChild("Head")
	if not cam or not head or not head:IsA("BasePart") then
		return false
	end
	-- (7 Dec, owner: "the slam still looks odd in the tutorial") a cut-away shot (the slam's side camera, the KO camera)
	-- is never first person: the lesson's locked first person kept the fists floating over the slam shot
	if cam.CameraType == Enum.CameraType.Scriptable and (cam.CFrame.Position - head.Position).Magnitude >= 1.6 then
		return false
	end
	return (cam.CFrame.Position - head.Position).Magnitude < 1.6 or player.CameraMode == Enum.CameraMode.LockFirstPerson
end

-- the BONE CAM phone: a local copy on the copy's right hand while the real one is out
local function syncPhone(c: Model)
	local realPhone = c:FindFirstChild("ArenaPhone")
	local hand = vm and vm:FindFirstChild("RightHand")
	if realPhone and hand and hand:IsA("BasePart") and not phoneCopy then
		local was = realPhone.Archivable
		realPhone.Archivable = true
		local ok, p = pcall(function()
			return realPhone:Clone()
		end)
		realPhone.Archivable = was
		if ok and p then
			for _, d in p:GetDescendants() do
				if d:IsA("Weld") or d:IsA("WeldConstraint") or d:IsA("Motor6D") then
					local w = d :: any
					if w.Part0 and w.Part0.Name == "RightHand" then
						w.Part0 = hand
					end
					if w.Part1 and w.Part1.Name == "RightHand" then
						w.Part1 = hand
					end
				elseif d:IsA("BasePart") then
					d.CanCollide = false
					d.CanQuery = false
					d.CastShadow = false
					d.Massless = true
					d.Anchored = false
				end
			end
			p.Parent = vm
			phoneCopy = p
		end
	elseif not realPhone and phoneCopy then
		phoneCopy:Destroy()
		phoneCopy = nil
	end
end

-- A confirmed hit (ArenaClient's onHit, from the server's "Hit"): `dir` is the hit's travel in the world. Your own
-- hit: the view gives a little back and up off the target; a hit on you: the view is knocked along the blow.
-- (owner 2 Dec night, "intense like SQUARE UP, without too much") two more springs on the same feel as the impact
-- spring: `push` = studs the eye moves forward along the look (you throw your weight into the punch), `fov` = degrees
-- the field of view narrows (a short zoom into the strike) or pops wide (a landed hit). Both are applied as the
-- change since last frame, so they never fight other code that sets the camera.
local push, pushV, pushShown = 0, 0, 0
local fov, fovV, fovShown = 0, 0, 0
local function scale(): number
	return ((T :: any).FP_SWING_CAM or 1) * ArenaFx.settings.shake
end

function ArenaViewmodel.impact(dir: Vector3, heavy: number, mine: boolean)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local l = cam.CFrame:VectorToObjectSpace(dir)
	local amt = (if mine then 1.4 else 3) * (0.6 + 0.6 * math.clamp(heavy, 0, 1.5))
	local s = scale()
	-- (7 Dec, T.HIT_FEEL) your fist stops IN them: the strike that is out holds at full reach for a beat (hold /
	-- holdHeavy s) before it comes back, so the hit reads as contact, not a swing through air
	local hf = (T :: any).HIT_FEEL
	if mine and hf then
		local now = os.clock()
		local best: any = nil
		for _, st in strikes do
			if now < st.t1 and not st.hitAt and (best == nil or st.t0 > best.t0) then
				best = st
			end
		end
		if best then
			local back = best.t1 - math.max(best.peak, now)
			best.hitAt = now
			best.peak = now + (if heavy >= 1 then hf.holdHeavy else hf.hold)
			best.t1 = best.peak + math.max(back, 0.12)
		end
		amt *= hf.kick
	end
	if mine then
		kickV += Vector3.new(amt * 28, -l.X * amt * 10, 0)
		-- the fist stops in the body: the eye snaps back a touch and the view pops wide for a beat
		pushV += -amt * 6 * s
		fovV += amt * 60 * s
	else
		kickV += Vector3.new(l.Z * amt * 30, 0, -l.X * amt * 34)
		pushV += -amt * 9 * s
		fovV += amt * 40 * s
	end
end

-- Per-move camera motion while YOU throw a strike in first person (degrees; push in studs). yaw + = to the left,
-- roll + = counter-clockwise. A jab (left hand) leans a little left, a cross (right) right, a hook sweeps, a kick
-- dips the view, an elbow rolls hard, a slam drives down, a drop kick dives. `wind` = a small pull-back first (s).
local MOVE_CAM: { [string]: { yaw: number, pitch: number, roll: number, push: number, fov: number, wind: number } } = {
	Punch1 = { yaw = 2, pitch = -0.6, roll = 2.5, push = 0.35, fov = -2.5, wind = 0 },
	Punch2 = { yaw = -2.5, pitch = -0.6, roll = -3.5, push = 0.45, fov = -3, wind = 0 },
	Punch3 = { yaw = -6, pitch = -1, roll = -7, push = 0.5, fov = -3.5, wind = 0.05 },
	Elbow = { yaw = -4, pitch = -2, roll = -9, push = 0.3, fov = -3, wind = 0 },
	Kick = { yaw = 0, pitch = -8, roll = 2, push = 0.4, fov = -3.5, wind = 0.06 }, -- (3 Dec: -5; the view dips to the leg)
	Heavy = { yaw = -3.5, pitch = -2.5, roll = -5, push = 0.8, fov = -5, wind = 0.12 },
	DropKick = { yaw = 0, pitch = -10, roll = 0, push = 1.2, fov = -7, wind = 0.08 },
	Grab = { yaw = 0, pitch = -3, roll = 0, push = 0.6, fov = -3.5, wind = 0 },
	Slam = { yaw = 0, pitch = -9, roll = 3, push = 0.4, fov = -4, wind = 0.1 },
	Stomp = { yaw = 0, pitch = -11, roll = 0, push = 0.2, fov = -2.5, wind = 0 },
}
-- The spring is near critically damped (k 220, d 24): a kick of v deg/s peaks at about v / 40 deg.
local PEAK = 40

-- PUNCH ON THE FACE (2 Dec, owner: "in first person you must see your punch actually hit the other one's face"): the
-- arms alone stop about 3 studs out, a fighter in reach stands up to 6 away. When a punch (or the HEAVY) starts with a
-- fighter in front, the striking fist is carried the rest of the way to their face over the move's active frames and
-- comes back with the recovery: the copy's shoulder joint is moved toward the head (the upper arm is never drawn, so
-- the forearm and glove simply fly further). The fist that is further forward is the striking one.
local REACH_MOVES = { Punch1 = true, Punch2 = true, Punch3 = true, Heavy = true }
local reach: { head: BasePart, t0: number, peak: number, t1: number }? = nil
local reachOff: { [Motor6D]: Vector3 } = {}

local function faceInFront(range: number): BasePart?
	local c = player.Character
	local cam = workspace.CurrentCamera
	if not c or not cam then
		return nil
	end
	local eye = cam.CFrame.Position
	local look = cam.CFrame.LookVector
	local best: BasePart?, bestD = nil, math.huge
	local function consider(m: Instance)
		if m == c or not m:IsA("Model") or m:GetAttribute("Out") == true then
			return
		end
		local h = m:FindFirstChild("Head")
		if not h or not h:IsA("BasePart") then
			return
		end
		local to = h.Position - eye
		local d = to.Magnitude
		if d < range and d > 0.5 and to.Unit:Dot(look) > math.cos(math.rad(40)) and d < bestD then
			best, bestD = h, d
		end
	end
	local bots = workspace:FindFirstChild("ArenaBots")
	if bots then
		for _, m in bots:GetChildren() do
			consider(m)
		end
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			consider(p.Character)
		end
	end
	return best
end

local function applyReach(tNow: number)
	-- the shoulders back as the real body has them (step copied the Transforms just before this)
	table.clear(reachOff)
	local r = reach
	if not r then
		return
	end
	if tNow >= r.t1 or not r.head.Parent then
		reach = nil
		return
	end
	if tNow <= r.t0 then
		return
	end
	-- 0 -> 1 by the peak (the active frames), back to 0 by the end
	local k = if tNow < r.peak then (tNow - r.t0) / math.max(0.01, r.peak - r.t0) else 1 - (tNow - r.peak) / math.max(0.01, r.t1 - r.peak)
	k = math.clamp(k, 0, 1)
	k = k * k * (3 - 2 * k)
	local m = vm
	if not m then
		return
	end
	local face = r.head.Position - Vector3.new(0, r.head.Size.Y * 0.1, 0)
	-- where each copied hand is this frame, from the real body (always posed) put into the copy's root: no reading of
	-- the copy's own solved parts, so nothing lags a frame or feeds back
	local c = player.Character
	local realRoot = c and c:FindFirstChild("HumanoidRootPart")
	local copyRoot = vmRoot
	if not c or not realRoot or not realRoot:IsA("BasePart") or not copyRoot then
		return
	end
	-- the striking hand: the one nearer the face
	local bestJ: Motor6D?, bestPos: Vector3?, bestD = nil, nil, math.huge
	for _, side in { "Right", "Left" } do
		local hand = c:FindFirstChild(side .. "Hand")
		local j = m:FindFirstChild(side .. "Shoulder", true)
		if hand and hand:IsA("BasePart") and j and j:IsA("Motor6D") then
			local at = (copyRoot.CFrame * realRoot.CFrame:ToObjectSpace(hand.CFrame)).Position
			local d = (at - face).Magnitude
			if d < bestD then
				bestJ, bestPos, bestD = j, at, d
			end
		end
	end
	local j, handAt = bestJ, bestPos
	if not j or not handAt or not j.Part0 then
		return
	end
	local want = (face - handAt)
	if want.Magnitude > 5 then
		want = want.Unit * 5
	end
	local frame = (j.Part0 :: BasePart).CFrame * j.C0
	local local_ = frame:VectorToObjectSpace(want * k)
	j.Transform = CFrame.new(local_) * j.Transform
	reachOff[j] = want * k
end

-- FIRST-PERSON GUARD (7 Dec, owner: "1:1 like the SQUARE UP picture, get a grip"; T.FP_GUARD_POSE, replaces T.FP_FIT
-- and T.FP_SQUAREUP's spread for the arms). The copied arms followed the real body's stance, and on many avatars that
-- puts the fists beside the ears: off the screen, or (FP_FIT) two giant gloves in the middle. Now each forearm is
-- placed by the SCREEN, the same on every avatar: the fist on its spot in a lower corner, the forearm coming in from
-- that corner, thumb up. A punch carries that fist out to the middle of the picture (to the face when one is in reach,
-- a hook swings round from the side) and back; BLOCK brings both fists together in the middle; a charged punch draws
-- the right fist back and it trembles when full. Moves the stance pose cannot show (ELBOW, SLAM, GRAB, TAUNT) blend
-- that arm back to the real body's for the move. Only the drawn forearm and fist move: the upper arm is never drawn.
local STRIKE_SIDE: { [string]: string } = { Punch1 = "Left", Punch2 = "Right", Punch3 = "Left", Heavy = "Right" }
local REAL_SIDES: { [string]: { string } } = { Elbow = { "Right" }, Slam = { "Left", "Right" }, Grab = { "Left", "Right" }, Taunt = { "Left", "Right" } }
local strikes: { [string]: { t0: number, peak: number, t1: number, hook: boolean, heavy: boolean, hitAt: number? } } = {}
local realUntil: { [string]: number } = { Left = 0, Right = 0 }
local poseW: { [string]: number } = { Left = 1, Right = 1 }

-- Your own strike starts (ArenaHud, the same frame as ArenaAnim.play): a small wind-up, then the throw timed to land
-- with the move's active frames. First person only; nothing on screen in third person changes.
-- LEG MOVES (3 Dec): the copy leans back for these so the leg shows (T.FP_LEG_*); `legShow` is the timing
local LEG_MOVES = { Kick = true, DropKick = true, Stomp = true }
local legShow: { t0: number, peak: number, t1: number }? = nil
local function legWeight(tNow: number): number
	local l = legShow
	if not l then
		return 0
	end
	if tNow >= l.t1 then
		legShow = nil
		return 0
	end
	local k = if tNow < l.peak then (tNow - l.t0) / math.max(l.peak - l.t0, 0.01) else 1 - (tNow - l.peak) / math.max(l.t1 - l.peak, 0.01)
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end
function ArenaViewmodel.swing(move: string, startup: number)
	local c = player.Character
	if (T :: any).FP_GUARD_POSE then
		local mv = T.MOVES[move]
		local t = os.clock()
		local side = STRIKE_SIDE[move]
		if side and mv then
			strikes[side] = { t0 = t, peak = t + startup + mv.active * 0.5, t1 = t + startup + mv.active + mv.recovery * 0.9, hook = move == "Punch3", heavy = move == "Heavy" }
		end
		local real = REAL_SIDES[move]
		if real then
			for _, s in real do
				realUntil[s] = t + (if mv then startup + mv.active + mv.recovery else 1.2)
			end
		end
	end
	local p = MOVE_CAM[move]
	if not p or not c or not firstPerson(c) then
		return
	end
	if LEG_MOVES[move] then
		local mv = T.MOVES[move]
		if mv then
			local t = os.clock()
			legShow = { t0 = t, peak = t + startup + mv.active * 0.5, t1 = t + startup + mv.active + mv.recovery * 0.9 }
		end
	end
	if REACH_MOVES[move] then
		local mv = T.MOVES[move]
		local head = faceInFront((if mv then mv.range else 5.5) + 2)
		if head and mv then
			local t = os.clock()
			reach = { head = head, t0 = t + startup * 0.4, peak = t + startup + mv.active * 0.5, t1 = t + startup + mv.active + mv.recovery * 0.8 }
		end
	end
	local s = scale()
	if s <= 0 then
		return
	end
	local function throw(k: number)
		kickV += Vector3.new(p.pitch, p.yaw, p.roll) * PEAK * k * s
		pushV += p.push * PEAK * 0.55 * k * s
		fovV += p.fov * PEAK * k * s
	end
	if p.wind > 0 then
		throw(-0.3) -- (the pull-back)
	end
	task.delay(math.max(p.wind, startup * 0.6), throw, 1)
end

local function step()
	local c = player.Character
	local cam = workspace.CurrentCamera
	local tNow = os.clock()
	local dt = math.clamp(tNow - lastT, 0, 0.05)
	lastT = tNow
	-- the camera impact spring (runs in every view, after the camera has moved this frame)
	if cam and (kick.Magnitude > 0.01 or kickV.Magnitude > 0.01) then
		kickV += (-kick * 220 - kickV * 24) * dt
		kick += kickV * dt
		-- (the camera keeps a turn it is given, so pitch and yaw go on as the change since last frame, never adding
		-- up to a drift; the roll is not kept, so it goes on whole)
		local d = kick - kickShown
		kickShown = Vector3.new(kick.X, kick.Y, 0)
		cam.CFrame *= CFrame.Angles(math.rad(d.X), math.rad(d.Y), math.rad(kick.Z))
	elseif kickShown.Magnitude > 0 then
		kickShown = Vector3.zero
	end
	-- the throw/recoil springs: the eye along the look, and the field of view
	if cam and (math.abs(push) > 0.002 or math.abs(pushV) > 0.002 or math.abs(fov) > 0.01 or math.abs(fovV) > 0.01) then
		pushV += (-push * 220 - pushV * 24) * dt
		push += pushV * dt
		fovV += (-fov * 220 - fovV * 24) * dt
		fov += fovV * dt
		local dp = math.clamp(push, -0.8, 1.4) - pushShown
		pushShown += dp
		cam.CFrame += cam.CFrame.LookVector * math.clamp(push, -0.8, 1.4)
		local df = math.clamp(fov, -9, 6) - fovShown
		fovShown += df
		cam.FieldOfView = math.clamp(cam.FieldOfView + df, 40, 110)
	elseif fovShown ~= 0 or pushShown ~= 0 then
		if cam then
			cam.FieldOfView = math.clamp(cam.FieldOfView - fovShown, 40, 110)
		end
		push, pushV, pushShown, fov, fovV, fovShown = 0, 0, 0, 0, 0, 0
	end
	if not c or not cam or c:GetAttribute("Out") == true or player:GetAttribute("IntroCam") == true or player:GetAttribute("StompCam") == true or not firstPerson(c) then
		if vpGui then
			vpGui.Enabled = false
		end
		return
	end
	if builtFor ~= c or not vm then
		build(c)
	else
		local rh = c:FindFirstChild("RightHand")
		if rh and rh:IsA("BasePart") and (rh.Color ~= handColour or c:GetAttribute("Glove") ~= gloveId) then
			build(c) -- (new gloves)
		elseif (T :: any).GLOVE_GUARD and tNow >= gloveCheckAt then
			-- (7 Dec, T.GLOVE_GUARD) the copy could be made before the server's glove pieces arrived (same colour, same
			-- id): bare hands in first person for good. It is made again when the real gloves' pieces change
			gloveCheckAt = tNow + 0.5
			if gloveCount(c) ~= gloveBuilt then
				build(c)
			end
		end
	end
	local m, r = vm, vmRoot
	if not m or not r then
		return
	end
	local vf, world, vc = viewport()
	if m.Parent ~= world then
		m.Parent = world
	end
	vf.LightDirection = -Lighting:GetSunDirection()
	if vpGui then
		vpGui.Enabled = true
	end
	-- the body under the eye: the camera's yaw, part of its pitch, a little back so the hands come into view forward
	local look = cam.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local pitch = math.asin(math.clamp(look.Y, -1, 1))
	-- sway: the arms follow the view a beat late (at most ~5 degrees), so a fast turn has weight
	local function wrap(a: number): number
		return (a + math.pi) % (2 * math.pi) - math.pi
	end
	local follow = 1 - math.exp(-dt * 14)
	swayYaw = swayYaw + wrap(yaw - swayYaw) * follow
	swayPitch = swayPitch + (pitch - swayPitch) * follow
	local lagY = math.clamp(wrap(swayYaw - yaw), -0.09, 0.09)
	local lagP = math.clamp(swayPitch - pitch, -0.07, 0.07)
	-- breathing (slow, small) and the step bob while walking
	local hum = c:FindFirstChildOfClass("Humanoid")
	local moving = if hum then math.clamp(hum.MoveDirection.Magnitude, 0, 1) else 0
	local speed = if hum then math.max(hum.WalkSpeed, 8) else 12
	local breathe = math.sin(tNow * 1.8) * 0.012
	local bobX = math.sin(tNow * speed * 0.55) * 0.025 * moving
	local bobY = math.abs(math.cos(tNow * speed * 0.55)) * 0.03 * moving
	local rot = CFrame.fromEulerAnglesYXZ((pitch + lagP) * PITCH_FOLLOW, yaw + lagY * 0.6, lagY * 0.5)
	-- (2 Dec, owner: "you cannot see the fists in front of you when you block in first person") the BLOCK pose
	-- raises both forearms straight up in front of the face, which puts the hands at and above the eye, out of the
	-- view; while blocking the copy slides down and forward so the two raised fists stand in the lower middle
	local blocking = ArenaAnim.localBlocking or c:GetAttribute("Blocking") == true
	guard += ((if blocking then 1 else 0) - guard) * (1 - math.exp(-dt * 18))
	local gpb = (T :: any).FP_GUARD_POSE
	local tint = if gpb and gpb.block.tint then gpb.block.tint * guard else 0
	for _, ef in blockEdges do
		ef.BackgroundTransparency = 1 - tint
	end
	local gy, gz = -T.FP_GUARD_DROP * guard, -T.FP_GUARD_FWD * guard
	local sqDown = (T :: any).FP_SQUAREUP
	if sqDown then
		gy -= sqDown.down * (1 - guard)
		gz -= sqDown.fwd * (1 - guard)
	end
	r.CFrame = CFrame.new(cam.CFrame.Position) * rot * CFrame.new(bobX, -eyeY + breathe - bobY + gy, BACK + gz)
	-- (LEG MOVES) lean back about the point under the eye, so the leg out in front comes up into the picture
	local lw = legWeight(tNow)
	if lw > 0 then
		local tilt = math.rad(((T :: any).FP_LEG_TILT or 0) * lw)
		r.CFrame = CFrame.new(cam.CFrame.Position) * rot * CFrame.new(0, -eyeY * 0.35 + ((T :: any).FP_LEG_UP or 0) * lw, -((T :: any).FP_LEG_FWD or 0) * lw)
			* CFrame.Angles(tilt, 0, 0) * CFrame.new(bobX, -eyeY * 0.65 + breathe - bobY + gy, BACK + gz)
	end
	-- the viewport's camera is your camera (after the impact spring), so the copy sits where it always did on screen
	vc.CFrame = cam.CFrame
	vc.FieldOfView = cam.FieldOfView
	-- every joint as the real body has it this frame
	-- (7 Dec, owner: "like SQUARE UP", T.FP_SQUAREUP) the arms turned out from the shoulders so the two fists sit
	-- apart in the lower corners, the whole copy a little lower; every move still plays as the real body has it
	local sq = (T :: any).FP_SQUAREUP
	local gp = (T :: any).FP_GUARD_POSE
	local spread = if sq and not gp then math.rad(sq.spread) * (1 - guard) else 0 -- (eased out with the block, no snap)
	for _, p in pairs_ do
		local real = p.real
		if real.Parent then
			local name = p.copy.Name
			if spread ~= 0 and name == "RightShoulder" then
				p.copy.Transform = CFrame.Angles(0, -spread, spread * 0.5) * real.Transform
			elseif spread ~= 0 and name == "LeftShoulder" then
				p.copy.Transform = CFrame.Angles(0, spread, -spread * 0.5) * real.Transform
			else
				p.copy.Transform = real.Transform
			end
		end
	end
	applyReach(tNow)
	-- (7 Dec playtest, owner: "you cannot see your fists", T.FP_FIT; replaces trusting the fixed BACK alone) on some
	-- avatars (offset arm joints, long arms) the guard puts both fists beside the ears: at the eye or behind it, off
	-- the screen. The copy now measures where its two hands land in front of the lens and slides forward along the
	-- look until the nearest hand is at least `depth` in front and inside the picture's sides (and sinks a little). It
	-- slides out fast and home slowly, so a punch still reaches out and the guard does not pump
	local fit = (T :: any).FP_FIT
	if gp then
		-- FIRST-PERSON GUARD (see STRIKE_SIDE above): every part's place this frame, solved down the copy's joints from
		-- its root (the copy's parts are not moved by the joints until it draws)
		local memo: { [BasePart]: CFrame } = {}
		local function solve(part: BasePart): CFrame
			local hit = memo[part]
			if hit then
				return hit
			end
			local mot = copyMotor[part]
			local cf = if mot and mot.Part0 then solve(mot.Part0 :: BasePart) * mot.C0 * mot.Transform * mot.C1:Inverse() else part.CFrame
			memo[part] = cf
			return cf
		end
		local vsize = vf.AbsoluteSize
		local aspect = if vsize.Y > 0 then vsize.X / vsize.Y else 16 / 9
		local tanV = math.tan(math.rad(vc.FieldOfView / 2))
		local tanH = tanV * aspect
		-- the arms' frame: the camera, with the copy's sway and step bob
		local view = vc.CFrame * CFrame.new(bobX, breathe - bobY, 0) * CFrame.fromEulerAnglesYXZ(lagP * 0.5, lagY * 0.6, lagY * 0.5)
		local function spot(u: number, v: number, depth: number): Vector3
			return Vector3.new((2 * u - 1) * tanH * depth, -(2 * v - 1) * tanV * depth, -depth)
		end
		local chargeAt = c:GetAttribute("ChargeAt")
		local chargeK = if type(chargeAt) == "number" then math.clamp((workspace:GetServerTimeNow() - chargeAt) / ((T :: any).CHARGE_TIME or 1), 0, 1) else 0
		for _, side in { "Left", "Right" } do
			local sgn = if side == "Left" then -1 else 1
			local fa = m:FindFirstChild(side .. "LowerArm")
			local hand = m:FindFirstChild(side .. "Hand")
			local elbow = if fa and fa:IsA("BasePart") then copyMotor[fa] else nil
			local wrist = if hand and hand:IsA("BasePart") then copyMotor[hand] else nil
			if not fa or not fa:IsA("BasePart") or not elbow or not elbow.Part0 or not wrist then
				continue
			end
			-- how much of this arm is the screen pose (1) or the real body's (0, for ELBOW / SLAM / GRAB / TAUNT)
			local wantW = if tNow < realUntil[side] then 0 else 1
			poseW[side] += (wantW - poseW[side]) * (1 - math.exp(-dt * (if wantW < poseW[side] then gp.toReal else gp.toPose)))
			local w = poseW[side]
			if w < 0.001 then
				continue
			end
			-- the guard spot, eased to the block spot; `back` = from the fist toward the elbow (camera space)
			local g = if side == "Left" then gp.left else gp.right
			local fist = spot(g.u, g.v, g.depth or gp.depth) -- (8 Dec, T.FP_FISTS: each hand its own depth, the right one nearer)
			local back = Vector3.new(-sgn * gp.elbow.X, gp.elbow.Y, gp.elbow.Z) -- (given for the left arm: mirrored for the right)
			-- (8 Dec, T.FP_FISTS.back: our hands lie along their own line, the wrist toward the lower corner, given for the right)
			local fb = (T :: any).FP_FISTS and (T :: any).FP_FISTS.back
			if fb then
				back = Vector3.new(sgn * fb.X, fb.Y, fb.Z)
			end
			local b = gp.block
			-- (7 Dec, owner: "the gloves look fucked when you block") on a narrow picture the two block spots met and the
			-- gloves sank into each other: they stay at least `gap` studs off the middle
			local bs = spot(0.5 + sgn * b.u, b.v, b.depth)
			if b.gap and math.abs(bs.X) < b.gap then
				bs = Vector3.new(sgn * b.gap, bs.Y, bs.Z)
			end
			fist = fist:Lerp(bs, guard)
			back = back:Lerp(Vector3.new(-sgn * b.elbow.X, b.elbow.Y, b.elbow.Z), guard)
			local fist0 = fist -- (8 Dec: the still spot, before the pump; the edge fit is measured from here)
			-- (8 Dec, owner: "the gloves must move forward and back as in the screenshots", T.FP_GUARD_BOB) in the guard
			-- the two gloves pump slowly forward and back in turn (and a touch up and down), less while blocking
			local bob = (T :: any).FP_GUARD_BOB
			if bob then
				local ph = tNow * bob.rate + (if side == "Left" then 0 else math.pi)
				fist += Vector3.new(0, math.cos(ph) * bob.up, -math.sin(ph) * bob.fwd) * (1 - guard * 0.8)
				-- (8 Dec, owner: "they must squeeze and move around") and drift round in a slow small loop
				if bob.around then
					fist += Vector3.new(math.sin(ph * 0.55) * bob.around, math.cos(ph * 0.4) * bob.around * 0.7, 0) * (1 - guard * 0.8)
				end
			end
			-- the charged punch: the right fist draws back and down, and trembles when full
			if side == "Right" and chargeK > 0 then
				fist += Vector3.new(0.3, -0.2, 0.8) * chargeK
				if chargeK >= 1 then
					fist += Vector3.new(math.sin(tNow * 55), math.cos(tNow * 47), 0) * 0.04
				end
			end
			-- a punch: out to the middle of the picture (to the face in reach) and back; a hook swings round from the side
			local s = strikes[side]
			local strikeK = 0
			if s and tNow >= s.t1 then
				strikes[side] = nil
			elseif s and tNow > s.t0 then
				-- (7 Dec, T.HIT_FEEL, owner: "every punch must feel real") a short pull-back, then the fist SNAPS out
				-- (fast first, slowing into full reach), holds there on a landed hit with a small bounce back off them,
				-- and comes home smooth. Replaces the even smoothstep out and back (a slow push through air).
				local hf = (T :: any).HIT_FEEL
				local k: number
				local bounce = Vector3.zero
				if tNow < s.peak and s.hitAt and tNow >= s.hitAt then
					k = 1
					local h = 1 - (tNow - s.hitAt) / math.max(0.01, s.peak - s.hitAt)
					bounce = Vector3.new(0, 0.05, hf.recoil) * h * h
				elseif tNow < s.peak then
					local x = math.clamp((tNow - s.t0) / math.max(0.01, s.peak - s.t0), 0, 1)
					if hf then
						if x < hf.wind then
							k = -hf.windBack * math.sin(math.pi * x / hf.wind)
						else
							local y = (x - hf.wind) / (1 - hf.wind)
							k = 1 - (1 - y) ^ 3
						end
					else
						k = x * x * (3 - 2 * x)
					end
				else
					local x = math.clamp(1 - (tNow - s.peak) / math.max(0.01, s.t1 - s.peak), 0, 1)
					k = x * x * (3 - 2 * x)
				end
				local st = gp.strike
				local tgt = spot(0.5 + sgn * st.u, st.v, st.depth * (if s.heavy then 1.15 else 1))
				local rr = reach
				if rr and rr.head.Parent then
					local f = view:PointToObjectSpace(rr.head.Position)
					if f.Z < -1.5 then
						local rf = (T :: any).FP_REACH_FACE
						if rf then
							-- (8 Dec) the knuckles land ON the face: short of the head's centre by half the head and
							-- the knuckles' depth, along the line from the eye
							tgt = f + Vector3.new(0, rf.down, 0) - f.Unit * (rr.head.Size.Z * 0.5 + rf.knuckle)
						else
							tgt = f + Vector3.new(sgn * 0.2, -0.25, 0.5)
						end
					end
				end
				strikeK = k
				local arc = if s.hook then Vector3.new(sgn * 1.3, 0.3, 0.5) * math.sin(math.pi * k) else Vector3.zero
				fist = fist:Lerp(tgt, k) + arc + bounce
				back = back:Lerp(Vector3.new(-sgn * st.elbow.X, st.elbow.Y, st.elbow.Z), math.clamp(k, 0, 1))
			end
			-- (owner: "the arms sit twisted against the glove") the HAND is placed first: on the fist spot, its +Y (the
			-- glove's cuff) along `back`, the knuckle pad (-Z) turned up, `roll` degrees about the arm. The wrist is
			-- straightened (the real stance's bent wrist and this avatar's offset wrist made the forearm and the cuff point
			-- different ways) and the forearm is hung off the hand, so forearm, cuff and glove always make one line
			local yA = back.Unit
			local zA = -(Vector3.yAxis - yA * Vector3.yAxis:Dot(yA))
			zA = if zA.Magnitude > 0.01 then zA.Unit else Vector3.zAxis
			local xA = yA:Cross(zA)
			local handCF = view * CFrame.new(fist) * CFrame.fromMatrix(Vector3.zero, xA, yA, zA) * CFrame.Angles(0, math.rad(sgn * gp.roll), 0)
			-- (8 Dec, T.FP_FISTS.palm, owner: "1:1 like the reference") our own fists are turned by where the PALM
			-- faces (camera space, the right fist's; mirrored for the left): the curled fingers and nails toward the
			-- middle of the picture, the thumb on top, the back of the hand away (replaces the roll about the arm)
			local fp = (T :: any).FP_FISTS
			if fp and fp.palm then
				local pd = Vector3.new(sgn * fp.palm.X, fp.palm.Y, fp.palm.Z)
				pd -= yA * pd:Dot(yA)
				if pd.Magnitude > 0.01 then
					local hx = pd.Unit * (if side == "Left" then 1 else -1) -- (hand +X: the palm on the left hand, the back on the right)
					handCF = view * CFrame.new(fist) * CFrame.fromMatrix(Vector3.zero, hx, yA, hx:Cross(yA))
				end
			end
			-- (8 Dec, owner: "no gap between the screen and the gloves, no wrist", T.FP_FISTS.edge) in the guard the hand
			-- slides toward its corner until the glove's cuff end is past the picture's edge
			local ef = fp and fp.edge
			local endY = cuffEnd[side]
			-- (8 Dec, owner's block screenshot: "a huge gap to the screen still") the block fits to the edge too
			local fitK = 1 - strikeK
			if ef and endY and fitK > 0.01 then
				local rel = view:Inverse() * handCF
				local e0 = rel:VectorToWorldSpace(Vector3.new(0, endY, 0))
				-- (8 Dec, owner: "in the tutorial the left glove jumps up and down") measured from the still spot, not
				-- the pumping one: the pump forward pushed the cuff end in and the hand was slid down and back each beat
				local function off(t: number, dir: Vector3): boolean
					local p = fist0 + dir * t + e0
					if p.Z > -0.05 then
						return true
					end
					local nx = p.X / (-p.Z * tanH)
					local ny = p.Y / (-p.Z * tanV)
					return math.abs(nx) > 1 + ef.margin or ny < -(1 + ef.margin)
				end
				local d2 = Vector3.new(e0.X, e0.Y, 0)
				if d2.Magnitude > 0.01 then
					local dir = d2.Unit
					if not off(0, dir) and off(ef.max, dir) then
						local lo, hi = 0, ef.max
						for _ = 1, 10 do
							local mid = (lo + hi) / 2
							if off(mid, dir) then
								hi = mid
							else
								lo = mid
							end
						end
						handCF = view * CFrame.new(rel.Position + dir * hi * fitK) * rel.Rotation
					end
				end
			end
			-- (8 Dec, T.FP_FISTS.arm) the punching arm: a sleeve from the shoulder below the lens to the wrist, only
			-- while that fist is out; the guard shows hands alone
			local armCfg = fp and fp.arm
			local aw = arms[side]
			local ap = aw and aw.Part1
			if armCfg and ap and ap:IsA("BasePart") then
				if strikeK > armCfg.show then
					local sh = view * Vector3.new(sgn * armCfg.shoulder.X, armCfg.shoulder.Y, armCfg.shoulder.Z)
					local a = Vector3.new(0, (0.45 + fp.wrist) * fp.size, 0)
					local d = handCF:PointToObjectSpace(sh) - a
					local len = d.Magnitude
					if len > 0.05 then
						local y = d.Unit
						local x = y:Cross(Vector3.zAxis)
						if x.Magnitude < 0.01 then
							x = y:Cross(Vector3.xAxis)
						end
						x = x.Unit
						ap.Size = Vector3.new(armCfg.width, len, armCfg.width * 1.15)
						aw.C0 = CFrame.fromMatrix(a + d / 2, x, y, x:Cross(y))
						ap.Transparency = 0
					end
				else
					ap.Transparency = 1
				end
			end
			wrist.Transform = wrist.Transform:Lerp(CFrame.identity, w)
			local armCF = handCF * wrist.C1 * wrist.Transform:Inverse() * wrist.C0:Inverse()
			-- blended with the real body's forearm, and given to the elbow joint
			local fCF = if w < 0.999 then solve(fa):Lerp(armCF, w) else armCF
			elbow.Transform = (solve(elbow.Part0 :: BasePart) * elbow.C0):Inverse() * fCF * elbow.C1
			memo[fa] = fCF
			-- (8 Dec, owner: "the hands must squeeze", T.FP_FISTS.squeeze) the fingers open and close slowly in the
			-- guard (the two hands out of step), shut tight for a punch and while blocking
			local pose = rigs[side]
			local sq = fp and fp.squeeze
			if pose and sq then
				local want = sq.open + (sq.shut - sq.open) * (0.5 + 0.5 * math.sin(tNow * sq.rate + (if side == "Left" then 0 else 2.1))) * sq.pulse
				if strikes[side] or chargeK > 0 and side == "Right" then
					want = sq.shut
				end
				want += (sq.shut - want) * guard
				curlNow[side] += (want - curlNow[side]) * (1 - math.exp(-dt * sq.speed))
				pose(curlNow[side])
			end
		end
	elseif fit then
		local need = 0
		local vsize = vf.AbsoluteSize
		local aspect = if vsize.Y > 0 then vsize.X / vsize.Y else 16 / 9
		local tanH = math.tan(math.rad(vc.FieldOfView / 2)) * aspect
		for _, name in { "LeftHand", "RightHand" } do
			local h = m:FindFirstChild(name)
			if h and h:IsA("BasePart") then
				local q = cam.CFrame:PointToObjectSpace(h.Position)
				local want = math.max(fit.depth + (fit.guard or 0) * guard, (math.abs(q.X) + fit.edge) / math.max(tanH, 0.2))
				need = math.max(need, q.Z + want)
			end
		end
		need = math.clamp(need, 0, fit.max) * (1 - lw)
		local rate = if need > fitBack then fit.out else fit.back
		fitBack += (need - fitBack) * (1 - math.exp(-dt * rate))
		if fitBack > 0.001 then
			r.CFrame += cam.CFrame.LookVector * fitBack - cam.CFrame.UpVector * (fit.drop * math.clamp(fitBack, 0, 1))
		end
	end
	syncPhone(c)
end

function ArenaViewmodel.start()
	-- after the camera has moved this frame (and after ArenaAnim's Stepped poses)
	RunService:BindToRenderStep("ArenaViewmodel", Enum.RenderPriority.Camera.Value + 5, step)
	player.CharacterAdded:Connect(function()
		clear()
	end)
end

return ArenaViewmodel
