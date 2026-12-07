--!strict
-- RAGDOLL FIGHTS gloves (owner 2 Dec night: "make every glove much nicer to look at on the hands, something to grind
-- for"). Builds a real boxing glove (or hand tape) round one hand from an ArenaTuning glove item: a padded fist, the
-- rolled knuckle pad, a thumb, a wrist cuff with two trim bands and a side badge; X-Ray and Bone King add glowing
-- knuckle bones; the higher tiers carry a small particle aura and a light. Every piece is welded to the hand (a
-- classic Weld, so it also poses inside the first-person ViewportFrame copy), massless, no collision, no shadow, and
-- tagged with the attribute GlovePart. Used by the server (ArenaShop.dress, seen by everyone), the first-person
-- viewmodel (its clone of the body keeps the glove) and the shop (previews and 3D card icons).
--
-- Hand space (measured 2 Dec on the game's rigs): +Y runs up to the wrist, the fingers point -Y, -Z is the front
-- (where a punch lands), +X is the body's right. A right hand's thumb is on its -X side, a left hand's on +X.

local T = require(script.Parent:WaitForChild("ArenaTuning"))

local GloveBuilder = {}

local PARTICLE = {
	sparkle = "rbxasset://textures/particles/sparkles_main.dds",
	fire = "rbxasset://textures/particles/fire_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
}

local function piece(model: Model, hand: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material, round: boolean, cylinder: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = mat
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.Anchored = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if cylinder then
		p.Shape = Enum.PartType.Cylinder
	elseif round then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	p:SetAttribute("GlovePart", true)
	p.CFrame = hand.CFrame * offset
	local w = Instance.new("Weld")
	w.Part0 = hand
	w.Part1 = p
	w.C0 = offset
	w.Parent = p
	p.Parent = model
	return p
end

-- a cylinder lies on its X axis; this turns it to run along the hand's Y (the forearm)
local UP = CFrame.Angles(0, 0, math.rad(90))

local function aura(p: BasePart, kind: string, trim: Color3)
	local e = Instance.new("ParticleEmitter")
	e.Name = "GloveAura"
	e.LightEmission = 1
	e.LockedToPart = false
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 4
	e.Lifetime = NumberRange.new(0.5, 0.9)
	e.Speed = NumberRange.new(0.3, 0.8)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0) })
	e.Texture = PARTICLE.sparkle
	e.Color = ColorSequence.new(trim)
	if kind == "fire" then
		e.Texture = PARTICLE.fire
		e.Rate = 9
		e.Lifetime = NumberRange.new(0.25, 0.45)
		e.Speed = NumberRange.new(0.6, 1.2)
		e.Acceleration = Vector3.new(0, 4, 0)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0.05) })
		e.Color = ColorSequence.new(Color3.fromHex("FFB13B"), Color3.fromHex("E2321A"))
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	elseif kind == "snow" then
		e.Rate = 5
		e.Acceleration = Vector3.new(0, -2.5, 0)
		e.Color = ColorSequence.new(Color3.fromHex("E8FBFF"), trim)
	elseif kind == "drip" then
		e.Rate = 5
		e.SpreadAngle = Vector2.new(25, 25)
		e.Acceleration = Vector3.new(0, -9, 0)
		e.Lifetime = NumberRange.new(0.4, 0.7)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0.08) })
		e.EmissionDirection = Enum.NormalId.Bottom
	elseif kind == "stars" then
		e.Rate = 7
		e.Lifetime = NumberRange.new(0.7, 1.2)
		e.Speed = NumberRange.new(0.1, 0.4)
		e.Color = ColorSequence.new(Color3.new(1, 1, 1), trim)
		e.RotSpeed = NumberRange.new(-90, 90)
	elseif kind == "gold" then
		e.Rate = 5
		e.Color = ColorSequence.new(Color3.fromHex("FFF3C4"), Color3.fromHex("FFC83D"))
	end
	e.Parent = p
end

-- the glove mesh template (T.GLOVE_MESH): ReplicatedStorage.GloveMesh.Glove, or nil when this place has none
function GloveBuilder.template(): MeshPart?
	local f = game:GetService("ReplicatedStorage"):FindFirstChild("GloveMesh")
	local p = f and f:FindFirstChild("Glove")
	return if p and p:IsA("MeshPart") then p else nil
end

-- Build `g` (an ArenaTuning glove item) round `hand`. `left` = the left hand (the thumb side flips). `fx` = add the
-- particle aura and the light (off for icons and previews). Returns the glove Model (not yet parented).
function GloveBuilder.build(hand: BasePart, g: any, left: boolean, fx: boolean): Model
	local m = Instance.new("Model")
	m.Name = "Glove" .. hand.Name
	-- (7 Dec, owner: "the gloves look flat to other players") many avatar bodies have flat hands (a few tenths thin),
	-- and every glove piece was sized from the hand: the glove is now built on one round standard hand (the shop icon's),
	-- scaled only by how tall the hand is, so every body gets the same full glove
	local HS = hand.Size
	-- (7 Dec, owner: "the glove is absurd", T.GLOVE_FIT; replaces the 1.6 top) tall avatar hands made balloons
	local fit = (T :: any).GLOVE_FIT
	local S = Vector3.new(0.4, 0.54, 0.42) * math.clamp(HS.Y / 0.54, 0.75, if fit then fit.maxScale else 1.6)
	local thumbSide = if left then 1 else -1
	local main: Color3 = g.color
	local cuff: Color3 = g.cuff or g.color
	local trim: Color3 = g.trim or Color3.new(1, 1, 1)
	local mat: Enum.Material = g.material or Enum.Material.SmoothPlastic
	local trimMat: Enum.Material = g.trimMat or Enum.Material.SmoothPlastic
	local R = math.max(S.X, S.Z)
	if g.style == "wrap" then
		-- hand tape: three wraps round the palm and the knuckles, a thick wrap at the wrist, a strap across the back
		for i, y in { -0.32, -0.02, 0.26 } do
			local shade = main:Lerp(cuff, (i - 1) / 3)
			piece(m, hand, "Wrap" .. i, Vector3.new(S.X * 1.1, S.Y * 0.24, S.Z * 1.12), CFrame.new(0, S.Y * y, 0), shade, mat, false)
		end
		piece(m, hand, "WristWrap", Vector3.new(S.Y * 0.55, R * 1.2, R * 1.2), CFrame.new(0, S.Y * 0.6, 0) * UP, cuff, mat, false, true)
		piece(m, hand, "Strap", Vector3.new(S.X * 0.28, S.Y * 0.95, S.Z * 1.16), CFrame.new(-thumbSide * S.X * 0.12, S.Y * 0.05, 0) * CFrame.Angles(0, 0, math.rad(-thumbSide * 18)), trim, mat, false)
		return m
	end
	-- (7 Dec, owner: "the glove is absurd ... do it properly", T.GLOVE_MESH; replaces the glove built from balls and
	-- cylinders) a real boxing-glove mesh (ReplicatedStorage.GloveMesh, Creator Store 7710659019, checked: one MeshPart,
	-- no scripts), in the glove's colour: the fist round the hand, the cuff pulled over the forearm's end. Measured on the
	-- mesh: the fist end points +X, the cuff -X, the glove's axis leans 30 degrees up toward +Y, the thumb is on top.
	-- Without the template (an old server) the old build below runs.
	local tmpl = if (T :: any).GLOVE_MESH then GloveBuilder.template() else nil
	if tmpl then
		local gm = (T :: any).GLOVE_MESH
		local k = gm.scale * S.Y / 0.54
		local tilt = math.rad(gm.tilt)
		local a = Vector3.new(math.cos(tilt), math.sin(tilt), 0) -- (the mesh: cuff -> fist)
		local t = Vector3.new(-math.sin(tilt), math.cos(tilt), 0) -- (the mesh: the thumb side)
		local meshFrame = CFrame.fromMatrix(Vector3.zero, a, t, a:Cross(t))
		local ah = Vector3.new(0, -1, 0) -- (the hand: the fingers point -Y)
		-- the mesh's palm (+Z) goes on the hand's palm (+X on the left hand, -X on the right) so the smooth back of the
		-- glove is where the back of the hand is; the mesh is one (left) glove and a rotation cannot mirror it, so on
		-- the right hand the thumb lies on the little-finger side, which only shows from below
		local th = Vector3.new(0, 0, if left then -1 else 1)
		local handFrame = CFrame.fromMatrix(Vector3.zero, ah, th, ah:Cross(th))
		local rot = handFrame * meshFrame:Inverse()
		-- where: the fist over the hand, moved part way toward the forearm's line (on many avatars it sits behind the hand)
		local shift = Vector3.zero
		local arm = if hand.Parent then hand.Parent:FindFirstChild((if left then "Left" else "Right") .. "LowerArm") else nil
		if arm and arm:IsA("BasePart") and hand.Parent then
			for _, d in (hand.Parent :: Instance):GetDescendants() do
				if (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) and d.Name == (if left then "Left" else "Right") .. "Wrist" then
					local j = d :: any
					local c0: CFrame? = if j:IsA("Motor6D") then j.C0 elseif j.Attachment0 then j.Attachment0.CFrame else nil
					local c1: CFrame? = if j:IsA("Motor6D") then j.C1 elseif j.Attachment1 then j.Attachment1.CFrame else nil
					if c0 and c1 then
						local armIn = (c1 * c0:Inverse()).Position
						shift = Vector3.new(math.clamp(armIn.X, -0.4, 0.4), 0, math.clamp(armIn.Z, -0.4, 0.4)) * gm.follow
					end
					break
				end
			end
		end
		local glove = tmpl:Clone()
		glove.Name = "Glove"
		glove.Size = tmpl.Size * k
		glove.Color = main
		glove.Material = mat
		glove.Anchored = false
		glove.Massless = true
		glove.CanCollide = false
		glove.CanQuery = false
		glove.CanTouch = false
		glove.CastShadow = false
		glove:SetAttribute("GlovePart", true)
		-- the palm side of the mesh is hollow (the curled fingers): moved toward it so the hand stays inside
		local palm = Vector3.new((if left then 1 else -1) * (gm.palm or 0) * glove.Size.Z, 0, 0)
		local offset = CFrame.new(Vector3.new(0, gm.up * S.Y, 0) + shift + palm) * rot
		glove.CFrame = hand.CFrame * offset
		local w = Instance.new("Weld")
		w.Part0 = hand
		w.Part1 = glove
		w.C0 = offset
		w.Parent = glove
		glove.Parent = m
		-- the mesh is open between the thumb and the fist (the curled fingers): a round fill in the glove's colour
		-- closes it, so from behind the glove reads as one padded fist and the hand never shows through
		if gm.fill then
			local side = if left then 1 else -1
			piece(m, hand, "Fill", Vector3.new(S.X, S.Y * 0.8, S.Z) * gm.fill, CFrame.new(side * S.X * 0.15, -S.Y * 0.05, 0), main, mat, true)
		end
		if g.bones then
			for i = -1.5, 1.5 do
				piece(m, hand, "Bone", Vector3.new(S.X * 0.32, S.Y * 0.44, S.Z * 0.3), CFrame.new(i * S.X * 0.4, -S.Y * 0.14, -S.Z * 1.2), trim, if trimMat == Enum.Material.Neon then Enum.Material.Neon else Enum.Material.Marble, true)
			end
		end
		if fx then
			if g.fx then
				aura(glove, g.fx, trim)
			end
			if g.glow then
				local light = Instance.new("PointLight")
				light.Name = "GloveGlow"
				light.Color = trim
				light.Range = 5
				light.Brightness = 1.2
				light.Shadows = false
				light.Parent = glove
			end
		end
		return m
	end
	-- the padded fist and the rolled knuckle pad (the bulge a punch lands with)
	-- (proportions checked on screen 2 Dec night: the fist is the biggest part, the cuff narrower than it)
	local pad = piece(m, hand, "Pad", Vector3.new(S.X * 2.05, S.Y * 1.6, S.Z * 2.25), CFrame.new(0, -S.Y * 0.18, -S.Z * 0.12), main, mat, true)
	piece(m, hand, "Knuckles", Vector3.new(S.X * 1.9, S.Y * 0.95, S.Z * 1.1), CFrame.new(0, -S.Y * 0.12, -S.Z * 0.72), main, mat, true)
	-- the thumb, tucked along the inner side
	piece(m, hand, "Thumb", Vector3.new(S.X * 0.65, S.Y * 1.0, S.Z * 0.78), CFrame.new(thumbSide * S.X * 0.92, -S.Y * 0.06, -S.Z * 0.32) * CFrame.Angles(math.rad(-12), 0, math.rad(thumbSide * 14)), main:Lerp(Color3.new(0, 0, 0), 0.08), mat, true)
	-- the wrist cuff, a trim band at each end, and the side badge on the outer face
	-- (7 Dec, owner: "the arms sit twisted against the glove", T.GLOVE_FIT.wrap) on a body the cuff is wrapped round the
	-- real forearm's end: on many avatars the forearm sits behind the hand and is wider than the old cuff, which then
	-- stuck out of the sleeve as a thin white can. Now it is centred on the forearm (as a straight wrist puts it), a
	-- little wider than it, and runs from inside the fist up over the sleeve's end. Icons (no arm) keep the old cuff.
	local cuffCF, cuffLen, cuffD = CFrame.new(0, S.Y * 0.72, 0), S.Y * 0.62, R * 1.32
	local arm = if fit and fit.wrap and hand.Parent then hand.Parent:FindFirstChild((if left then "Left" else "Right") .. "LowerArm") else nil
	local wristJ = nil
	if arm and arm:IsA("BasePart") and hand.Parent then
		for _, d in (hand.Parent :: Instance):GetDescendants() do
			if (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) and d.Name == (if left then "Left" else "Right") .. "Wrist" then
				wristJ = d
				break
			end
		end
	end
	if arm and arm:IsA("BasePart") and wristJ then
		local j = wristJ :: any
		local c0: CFrame? = if j:IsA("Motor6D") then j.C0 elseif j.Attachment0 then j.Attachment0.CFrame else nil
		local c1: CFrame? = if j:IsA("Motor6D") then j.C1 elseif j.Attachment1 then j.Attachment1.CFrame else nil
		if c0 and c1 then
			local armIn = c1 * c0:Inverse() -- (the forearm in hand space with a straight wrist)
			local bottom = armIn.Position.Y - arm.Size.Y / 2
			local low = math.min(S.Y * 0.35, bottom)
			local high = math.max(bottom + fit.over, low + S.Y * 0.6)
			cuffLen = high - low
			cuffD = math.max(math.max(arm.Size.X, arm.Size.Z) * fit.wide, R * 1.32)
			cuffCF = CFrame.new(math.clamp(armIn.Position.X, -0.4, 0.4), (low + high) / 2, math.clamp(armIn.Position.Z, -0.4, 0.4))
		end
	end
	piece(m, hand, "Cuff", Vector3.new(cuffLen, cuffD, cuffD), cuffCF * UP, cuff, if cuff == main then mat else Enum.Material.SmoothPlastic, false, true)
	piece(m, hand, "TrimLow", Vector3.new(S.Y * 0.1, cuffD * 1.05, cuffD * 1.05), cuffCF * CFrame.new(0, -cuffLen / 2 + S.Y * 0.05, 0) * UP, trim, trimMat, false, true)
	piece(m, hand, "TrimHigh", Vector3.new(S.Y * 0.08, cuffD * 1.04, cuffD * 1.04), cuffCF * CFrame.new(0, cuffLen / 2 - S.Y * 0.04, 0) * UP, trim, trimMat, false, true)
	if not fit or fit.badge then
		piece(m, hand, "Badge", Vector3.new(S.X * 0.06, R * 0.62, R * 0.62), CFrame.new(-thumbSide * S.X * 1.02, -S.Y * 0.18, -S.Z * 0.08), trim, trimMat, false, true)
	end
	-- glowing knuckle bones (X-Ray, Bone King): four ridges across the front
	if g.bones then
		for i = -1.5, 1.5 do
			piece(m, hand, "Bone", Vector3.new(S.X * 0.32, S.Y * 0.44, S.Z * 0.3), CFrame.new(i * S.X * 0.4, -S.Y * 0.14, -S.Z * 1.2), trim, if trimMat == Enum.Material.Neon then Enum.Material.Neon else Enum.Material.Marble, true)
		end
	end
	if fx then
		if g.fx then
			aura(pad, g.fx, trim)
		end
		if g.glow then
			local light = Instance.new("PointLight")
			light.Name = "GloveGlow"
			light.Color = trim
			light.Range = 5
			light.Brightness = 1.2
			light.Shadows = false
			light.Parent = pad
		end
	end
	return m
end

-- Both hands of a character (server: everyone sees them). Old gloves are removed first. Sets the character's
-- "Glove" attribute so the first-person copy knows to rebuild.
function GloveBuilder.dress(c: Model, g: any, fx: boolean)
	for _, name in { "LeftHand", "RightHand" } do
		local old = c:FindFirstChild("Glove" .. name)
		if old then
			old:Destroy()
		end
		local hand = c:FindFirstChild(name)
		if hand and hand:IsA("BasePart") then
			local oldGlow = hand:FindFirstChild("GloveGlow")
			if oldGlow then
				oldGlow:Destroy()
			end
			hand.Color = g.color
			GloveBuilder.build(hand, g, name == "LeftHand", fx).Parent = c
		end
	end
	c:SetAttribute("Glove", g.id)
end

-- A 3D icon of one glove for a shop card: a ViewportFrame filling `parent`, the glove turned three-quarters.
function GloveBuilder.icon(parent: GuiObject, g: any): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Name = "GloveIcon"
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(170, 170, 180)
	vp.LightColor = Color3.new(1, 1, 1)
	vp.LightDirection = Vector3.new(-1, -1, -1)
	vp.ZIndex = parent.ZIndex + 1
	local world = Instance.new("WorldModel")
	world.Parent = vp
	local hand = Instance.new("Part")
	hand.Name = "RightHand"
	hand.Size = Vector3.new(0.4, 0.54, 0.42)
	hand.Transparency = 1
	hand.Anchored = true
	hand.CFrame = CFrame.Angles(math.rad(-70), math.rad(200), 0)
	hand.Parent = world
	local glove = GloveBuilder.build(hand, g, false, false)
	glove.Parent = world
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.CFrame = CFrame.lookAt(Vector3.new(0.2, 0.35, -2.6), Vector3.new(0, 0, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = parent
	return vp
end

return GloveBuilder
