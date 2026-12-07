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

-- Build `g` (an ArenaTuning glove item) round `hand`. `left` = the left hand (the thumb side flips). `fx` = add the
-- particle aura and the light (off for icons and previews). Returns the glove Model (not yet parented).
function GloveBuilder.build(hand: BasePart, g: any, left: boolean, fx: boolean): Model
	local m = Instance.new("Model")
	m.Name = "Glove" .. hand.Name
	-- (7 Dec, owner: "the gloves look flat to other players") many avatar bodies have flat hands (a few tenths thin),
	-- and every glove piece was sized from the hand: the glove is now built on one round standard hand (the shop icon's),
	-- scaled only by how tall the hand is, so every body gets the same full glove
	local HS = hand.Size
	local S = Vector3.new(0.4, 0.54, 0.42) * math.clamp(HS.Y / 0.54, 0.75, 1.6)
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
	-- the padded fist and the rolled knuckle pad (the bulge a punch lands with)
	-- (proportions checked on screen 2 Dec night: the fist is the biggest part, the cuff narrower than it)
	local pad = piece(m, hand, "Pad", Vector3.new(S.X * 2.05, S.Y * 1.6, S.Z * 2.25), CFrame.new(0, -S.Y * 0.18, -S.Z * 0.12), main, mat, true)
	piece(m, hand, "Knuckles", Vector3.new(S.X * 1.9, S.Y * 0.95, S.Z * 1.1), CFrame.new(0, -S.Y * 0.12, -S.Z * 0.72), main, mat, true)
	-- the thumb, tucked along the inner side
	piece(m, hand, "Thumb", Vector3.new(S.X * 0.65, S.Y * 1.0, S.Z * 0.78), CFrame.new(thumbSide * S.X * 0.92, -S.Y * 0.06, -S.Z * 0.32) * CFrame.Angles(math.rad(-12), 0, math.rad(thumbSide * 14)), main:Lerp(Color3.new(0, 0, 0), 0.08), mat, true)
	-- the wrist cuff, a trim band at each end, and the side badge on the outer face
	piece(m, hand, "Cuff", Vector3.new(S.Y * 0.62, R * 1.32, R * 1.32), CFrame.new(0, S.Y * 0.72, 0) * UP, cuff, if cuff == main then mat else Enum.Material.SmoothPlastic, false, true)
	piece(m, hand, "TrimLow", Vector3.new(S.Y * 0.1, R * 1.38, R * 1.38), CFrame.new(0, S.Y * 0.46, 0) * UP, trim, trimMat, false, true)
	piece(m, hand, "TrimHigh", Vector3.new(S.Y * 0.08, R * 1.36, R * 1.36), CFrame.new(0, S.Y * 1.0, 0) * UP, trim, trimMat, false, true)
	piece(m, hand, "Badge", Vector3.new(S.X * 0.06, R * 0.62, R * 0.62), CFrame.new(-thumbSide * S.X * 1.02, -S.Y * 0.18, -S.Z * 0.08), trim, trimMat, false, true)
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
