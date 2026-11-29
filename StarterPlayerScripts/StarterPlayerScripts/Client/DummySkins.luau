--!strict
-- The dummies' sculpted mannequin bodies, on this screen only (10 Nov 2026, the owner: dummies that
-- look like the big Steam ragdoll games, no gaps at the joints, holes where they are hit).
--
-- The server's dummy is the engine's R15 block body (simulated, hit and jointed as before) marked
-- Mannequin. Here each limb gets the sculpted mesh of ReplicatedStorage.DummySkin worn over it, in
-- the limb's own colour, a little longer than the block so neighbouring limbs overlap (no gaps at
-- elbows, knees, hips or shoulders), and the block is hidden on this screen only
-- (LocalTransparencyModifier: everything that asks the part itself still sees it). Nothing of this
-- crosses the network. A person in the crowd (Mannequin off) keeps the plain body under its clothes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local TONE = (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any).DUMMY_TONE

local DummySkins = {}

DummySkins.OVERLAP = 1.0 -- (V10, owner: "the body must not overlap in several places": each skin its limb's own length; was 1.12)
DummySkins.LEG_REACH = 0 -- (V10: was 0.22: the thigh tops stuck out round at the hips; the hips reach down instead, HIP_REACH)
DummySkins.HIP_REACH = 0.3 -- (V10: the hips this much longer, downward over the tops of the thighs)
DummySkins.DETAILS = true -- V7-4: crash-test joint rings, belt and test targets on the mannequins
DummySkins.TARGET = "rbxassetid://91578612138787" -- the yellow and black crash-test target (art/dummy/target.png)
-- V9-0o (Config.DUMMY_TONE): matte skins, no shine in the bright sun.
DummySkins.MATERIAL = if TONE then TONE.material else Enum.Material.SmoothPlastic -- (V10, owner: "exactly the same as their head", not fabric: the head's material, DUMMY_TONE)
DummySkins.REFLECTANCE = if TONE then (TONE.reflectance or 0) else 0.04 -- (V10: glossy)

-- (23 Nov 2026, owner's pictures of their own ragdoll: glossy grey; a hurt arm or leg turns purple, the struck piece the
-- darkest, and a badly hurt one wears a white bandage.) On this screen only, from the shared Wounds list; healed or
-- dead (green) it goes.
local Anatomy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Anatomy")) :: any
-- (Two purples, owner 23 Nov 2026: a little hurt, badly hurt, by how much that piece bleeds.)
local BRUISE = Color3.fromRGB(142, 112, 206)
local BRUISE_BAD = Color3.fromRGB(66, 40, 128)
local BAD_AT = 0.58 -- bleed (%/s, all its wounds) a piece is badly hurt from
-- Row 6 (Config.INJURY_V2; BODY_V2 4b): STAGES per piece, counted from its hits: 1 bruised (1-2 hits, a light lavender),
-- 2 hurt (3-4, a stronger violet), 3 badly hurt (5+, deep violet); the bandage is a gauze wrap with offset ridges, a
-- taped loose end and, at stage 3, a violet seep spot; a head hit twice gets a head wrap.
-- (BLOCKY_BODY, ANATOMY_PLAN A2/A5: the drawn limb is a plain copy of the block itself, same size and place, so the X-ray,
-- bruises and bandages that work on a skin keep working; no sculpted mesh, no shape fit, no crash-test rings.)
local BLOCKY = (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any).BLOCKY_BODY == true
local WET = (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any).HEAVY_BLOOD == true
local LEADER = (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any).BODY_LEADER == true
local INJURY_V2 = (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any).INJURY_V2 == true
local INJURY_HEAL = INJURY_V2 and (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any).INJURY_HEAL == true
local GAUZE = Color3.fromRGB(235, 232, 222)
local GAUZE_DARK = Color3.fromRGB(221, 217, 205)
-- (Owner 29 Nov, Config.INJURY_STEPS: "the arm slowly turns purple after 2 shots; shot on, a plaster comes, then a bandage".
-- Each piece counts its own rounds: from STEP_PURPLE it is tinted purple, deeper with every round (the colour glides
-- there over STEP_FADE s); from STEP_PLASTER a plaster sits on it, from STEP_BANDAGE a gauze bandage instead. On the
-- leader body too (that look had no tint at all). The tint heals back one round every STEP_HEAL s after the last hit.)
local STEPS = (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any).INJURY_STEPS == true
local STEP_PURPLE, STEP_PLASTER, STEP_BANDAGE, STEP_FADE, STEP_HEAL = 2, 4, 6, 1.6, 20
local STEP_COLOUR = Color3.fromRGB(150, 80, 215)
local function shade(color: Color3, hurt: number?): Color3
	if STEPS then
		if not hurt or hurt < STEP_PURPLE then
			return color
		end
		return color:Lerp(STEP_COLOUR, math.clamp(0.32 + (hurt - STEP_PURPLE) * 0.09, 0.32, 0.72))
	end
	if not hurt or hurt <= 0 or LEADER then
		return color -- (round 6 BODY_LEADER: both reviewers: a hit body went lavender all over; the leader's stays grey-white, purple only where the blood is)
	end
	-- (00l, the panel's "pale, washed-out KO bodies": a bruise lerped every hurt limb 45-92 % to a light lavender, so a
	-- shot body lost its shirt and went pale. On the block body the bruise is a tint: 40 % of the old strength.)
	if BLOCKY then
		local full = if INJURY_V2 then (if hurt >= 3 then color:Lerp(BRUISE_BAD, 0.92) elseif hurt >= 2 then color:Lerp(BRUISE, 0.9) else color:Lerp(BRUISE, 0.45)) else color:Lerp(if hurt >= 2 then BRUISE_BAD else BRUISE, 0.9)
		return color:Lerp(full, 0.4)
	end
	if INJURY_V2 then
		if hurt >= 3 then
			return color:Lerp(BRUISE_BAD, 0.92)
		elseif hurt >= 2 then
			return color:Lerp(BRUISE, 0.9)
		end
		return color:Lerp(BRUISE, 0.45)
	end
	return color:Lerp(if hurt >= 2 then BRUISE_BAD else BRUISE, 0.9)
end
-- (Row 6, Config.BRUISE_PATCH: the v6 body is one smooth mesh, so tinting the hidden limb skins never showed a
-- bruise on it. On a v6 body each bruised piece gets a SOFT bruise patch on its front, on v6's own round surface
-- (Shared/BodyShape radius): three stacked discs, the inner one darkest, the outer ones fading, so the edge is soft;
-- bigger and darker with the stage (lavender, violet, deep violet), gone when it heals. Welded to the limb.)
local BRUISE_PATCH = INJURY_V2 and (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any).BRUISE_PATCH == true
local BodyShapeMod: any = nil
local function bruisePatches(model: Model, tint: { [string]: number })
	BodyShapeMod = BodyShapeMod or require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BodyShape"))
	local holder = model:FindFirstChild("BruisePatches")
	local sign = ""
	for name, stage in tint do
		sign ..= name .. stage .. ";"
	end
	if holder and holder:GetAttribute("Sign") == sign then
		return
	end
	if holder then
		holder:Destroy()
	end
	if sign == "" then
		return
	end
	local h = Instance.new("Model")
	h.Name = "BruisePatches"
	h:SetAttribute("Worn", true)
	h:SetAttribute("Sign", sign)
	for name, stage in tint do
		local limb = model:FindFirstChild(name)
		local r = if limb and limb:IsA("BasePart") and BodyShapeMod.active() then BodyShapeMod.radius(name, 0.45) else nil
		if limb and limb:IsA("BasePart") and r then
			local colour = if stage >= 3 then BRUISE_BAD elseif stage >= 2 then BRUISE:Lerp(BRUISE_BAD, 0.45) else BRUISE
			local size = r * (0.9 + 0.25 * stage)
			local y = limb.Size.Y * 0.05
			for k, ring in { { 1, 0.72 }, { 0.72, 0.5 }, { 0.45, 0.25 } } do
				local p = Instance.new("Part")
				p.Name = "Bruise"
				p.Shape = Enum.PartType.Cylinder
				p.Size = Vector3.new(0.02, size * ring[1], size * ring[1])
				p.Color = colour
				p.Transparency = ring[2]
				p.Material = Enum.Material.SmoothPlastic
				p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.Anchored, p.CastShadow = false, false, false, true, false, false
				-- (the front of a limb part is -Z; the disc's axis X points out of the skin)
				p.CFrame = limb.CFrame * CFrame.new(0, y, -(r + 0.006 + k * 0.004)) * CFrame.Angles(0, math.rad(90), 0)
				local w = Instance.new("WeldConstraint")
				w.Part0 = limb
				w.Part1 = p
				w.Parent = p
				p.Parent = h
			end
		end
	end
	h.Parent = model
end
local XRAY_TIME = 3 -- s the x-ray shows
local XRAY_SHOTS = 3 -- hits on one piece of a limb until it is seen through
local BRUISE_AT: { [string]: string } = { UpperArm = "UpperArm", ArmStump = "UpperArm", Forearm = "LowerArm", Hand = "Hand",
	Thigh = "UpperLeg", Femoral = "UpperLeg", Shin = "LowerLeg", Foot = "Foot" }
local function hurtOf(model: Model): ({ [string]: number }, { [string]: string }, { [string]: number })
	local count: { [string]: number } = {}
	local flow: { [string]: number } = {}
	local shots: { [string]: number } = {} -- (rounds and blades, no blows)
	local latest: { [string]: number } = {} -- (row 6, INJURY_HEAL: the server time of each piece's newest hit)
	do
		for _, w in Anatomy.parseWounds(model:GetAttribute("Wounds")) do
			local side, rest = string.match(w.zone.id, "^(%u%l+)(%u.*)$")
			local piece = rest and BRUISE_AT[rest]
			if piece and (side == "Left" or side == "Right") then
				latest[side .. piece] = math.max(latest[side .. piece] or 0, w.at)
				count[side .. piece] = (count[side .. piece] or 0) + 1
				shots[side .. piece] = (shots[side .. piece] or 0) + 1 -- (23 Nov 2026, owner: blows too, bat and all)
				flow[side .. piece] = (flow[side .. piece] or 0) + w.zone.bleed * (if w.blunt then 0.5 else 1)
			end
		end
	end
	local tint: { [string]: number } = {}
	local wrap: { [string]: string } = {}
	for _, side in { "Left", "Right" } do
		for _, limb in { { "UpperArm", "LowerArm", "Hand" }, { "UpperLeg", "LowerLeg", "Foot" } } do
			local total, worst, most = 0, limb[1], 0
			for _, piece in limb do
				local n = count[side .. piece] or 0
				total += n
				if n > most then
					worst, most = piece, n
				end
			end
			if total > 0 then
				for _, piece in limb do
					-- (23 Nov 2026, owner: only the struck piece, not the whole limb.)
					local n = count[side .. piece] or 0
					if n > 0 then
						if INJURY_V2 then
							tint[side .. piece] = if n >= 5 then 3 elseif n >= 3 then 2 else 1
							-- (row 6, Config.INJURY_HEAL: a bruise heals one stage a minute after the piece's last hit,
							-- deep violet to violet to lavender, then gone; a new hit brings it back at its full stage)
							if INJURY_HEAL and latest[side .. piece] then
								local healed = math.floor((Workspace:GetServerTimeNow() - latest[side .. piece]) / 60)
								local left = tint[side .. piece] - math.max(0, healed)
								tint[side .. piece] = if left > 0 then left else nil
							end
						else
							tint[side .. piece] = if (flow[side .. piece] or 0) >= BAD_AT then 2 else 1
						end
					end
				end
				if (count[side .. limb[2]] or 0) >= 2 then
					wrap[side .. limb[2]] = if INJURY_V2 then tostring(tint[side .. worst] or 1) else worst
				end
			end
		end
	end
	if INJURY_V2 then
		local head = 0
		for _, w in Anatomy.parseWounds(model:GetAttribute("Wounds")) do
			if w.zone.id == "Brain" or w.zone.id == "Jaw" then
				head += 1
			end
		end
		if head >= 2 then
			wrap.Head = if head >= 5 then "3" elseif head >= 3 then "2" else "1"
		end
	end
	if STEPS then
		tint, wrap = {}, {}
		local now = Workspace:GetServerTimeNow()
		for piece, n in shots do
			local healed = if latest[piece] then math.floor(math.max(0, now - latest[piece] - STEP_HEAL) / STEP_HEAL) else 0
			local k = n - healed
			if k >= STEP_PURPLE then
				tint[piece] = k
			end
			if n >= STEP_BANDAGE then
				wrap[piece] = "B"
			elseif n >= STEP_PLASTER then
				wrap[piece] = "P"
			end
		end
		return tint, wrap, shots
	end
	-- (23 Nov 2026, owner: no bandage on a limb that is seen through.)
	for name in table.clone(wrap) do
		if (shots[name] or 0) >= XRAY_SHOTS then
			wrap[name] = nil
		end
	end
	return tint, wrap, shots
end
-- (INJURY_STEPS) A plaster on the front of a piece: a tan strip with a pale pad, welded on.
local function plaster(limb: BasePart, folder: Instance)
	local s = limb.Size
	local front = limb.CFrame * CFrame.new(0, s.Y * 0.08, -s.Z / 2 - 0.015)
	for k, spec in { { Vector3.new(s.X * 0.62, s.Y * 0.2, 0.03), Color3.fromRGB(226, 188, 148), 0 }, { Vector3.new(s.X * 0.24, s.Y * 0.15, 0.03), Color3.fromRGB(246, 234, 214), -0.012 } } do
		local p = Instance.new("Part")
		p.Name = "Bandage"
		p.Size = spec[1] :: Vector3
		p.Color = spec[2] :: Color3
		p.Material = Enum.Material.Fabric
		p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.Anchored, p.CastShadow = false, false, false, true, false, false
		p.CFrame = front * CFrame.new(0, 0, spec[3] :: number) * CFrame.Angles(0, 0, math.rad(if k == 1 then -8 else -8))
		local w = Instance.new("WeldConstraint")
		w.Part0 = limb
		w.Part1 = p
		w.Parent = p
		p.Parent = folder
	end
end

-- White wraps round the top of a forearm or a shin.
local function bandage(limb: BasePart, folder: Instance, stage: number?)
	if INJURY_V2 then
		local function stick(r: BasePart)
			r.Material = Enum.Material.Fabric
			r.CanCollide, r.CanQuery, r.CanTouch, r.Massless, r.Anchored, r.CastShadow = false, false, false, true, false, false
			local w = Instance.new("WeldConstraint")
			w.Part0 = limb
			w.Part1 = r
			w.Parent = r
			r.Parent = folder
		end
		local head = limb.Name == "Head"
		local wide = math.max(limb.Size.X, limb.Size.Z) * (if head then 1.06 else 1.18)
		local thick = limb.Size.Y * (if head then 0.2 else 0.14)
		local y0 = if head then 0.18 else 0.4
		-- (THE v6 FIT PASS item 8: on a v6 body the wrap goes round v6's own round limb at its radius + 0.05)
		local model = limb.Parent
		if model and model.Name == "Skins" then
			model = model.Parent -- (FIXES_28NOV 11: the wrap goes on the skin piece, whose parent is the Skins folder: the
			-- body is one up; the v6 check never matched, so the gauze was the old thin size, hidden inside the v6 limb)
		end
		if not head and model and model:GetAttribute("BodyV6") == true then
			local ok, BodyShape = pcall(function()
				return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("BodyShape")) :: any
			end)
			local r = ok and BodyShape.active() and BodyShape.wrapRadius(limb.Name, 0.5 - y0) or nil
			if r then
				wide = r * 2
			end
		end
		-- three overlapping gauze rings, each a little offset and tilted (wrap ridges)
		for i = 0, 2 do
			local r = Instance.new("Part")
			r.Name = "Bandage"
			r.Shape = Enum.PartType.Cylinder
			r.Size = Vector3.new(thick, wide * (1 - i * 0.012), wide * (1 - i * 0.012))
			r.Color = if i % 2 == 0 then GAUZE else GAUZE_DARK
			r.CFrame = limb.CFrame * CFrame.new(0, limb.Size.Y * (y0 - i * thick / limb.Size.Y * 0.72), 0)
				* CFrame.Angles(math.rad(if i == 1 then 4 else -3), 0, math.rad(90 + (if i % 2 == 0 then 5 else -6)))
			stick(r)
		end
		-- the loose end with a strip of tape
		local tail = Instance.new("Part")
		tail.Name = "Bandage"
		tail.Size = Vector3.new(0.05, thick * 1.3, thick * 0.9)
		tail.Color = GAUZE
		tail.CFrame = limb.CFrame * CFrame.new(wide / 2 + 0.02, limb.Size.Y * (y0 - 0.1) - thick * 0.5, 0) * CFrame.Angles(0, 0, math.rad(-12))
		stick(tail)
		local tape = Instance.new("Part")
		tape.Name = "Bandage"
		tape.Size = Vector3.new(0.06, thick * 0.35, thick * 0.95)
		tape.Color = Color3.fromRGB(246, 244, 238)
		tape.CFrame = tail.CFrame * CFrame.new(0.005, thick * 0.35, 0)
		stick(tape)
		-- stage 3: a violet seep spot on the front of the wrap
		if (stage or 0) >= 3 then
			local seep = Instance.new("Part")
			seep.Name = "Bandage"
			seep.Shape = Enum.PartType.Cylinder
			seep.Size = Vector3.new(0.04, thick * 0.9, thick * 0.75)
			seep.Color = Color3.fromRGB(122, 60, 190)
			seep.CFrame = limb.CFrame * CFrame.new(0, limb.Size.Y * (y0 - 0.06), -wide / 2 - 0.01) * CFrame.Angles(0, math.rad(90), 0)
			stick(seep)
		end
		return
	end
	for i = 0, 3 do
		local r = Instance.new("Part")
		r.Name = "Bandage"
		r.Shape = Enum.PartType.Cylinder
		local thick = limb.Size.Y * 0.15
		local wide = math.max(limb.Size.X, limb.Size.Z) * (1.2 - i * 0.015)
		r.Size = Vector3.new(thick, wide, wide)
		r.Color = if i % 2 == 0 then Color3.fromRGB(236, 236, 232) else Color3.fromRGB(222, 222, 216)
		r.Material = Enum.Material.SmoothPlastic
		r.CanCollide, r.CanQuery, r.CanTouch, r.Massless, r.Anchored, r.CastShadow = false, false, false, true, false, false
		r.CFrame = limb.CFrame * CFrame.new(0, limb.Size.Y * (0.42 - i * 0.13), 0) * CFrame.Angles(0, 0, math.rad(90 + (if i % 2 == 0 then 6 else -5)))
		local w = Instance.new("WeldConstraint")
		w.Part0 = limb
		w.Part1 = r
		w.Parent = r
		r.Parent = folder
	end
end

-- The shape of the owner's ragdoll (ReplicatedStorage.DummySkin2, place file): a straight rounded torso over the hips,
-- slim arms and legs, big hands, rounded shoes. FIT: each skin's size against its limb's block; DROP: how far along the
-- block it sits (of the block's length).
local FIT: { [string]: Vector3 } = {
	UpperArm = Vector3.new(0.7, 1.16, 0.8), LowerArm = Vector3.new(0.66, 1.2, 0.74), Hand = Vector3.new(0.8, 2.5, 0.8),
	UpperLeg = Vector3.new(0.76, 1.1, 0.8), LowerLeg = Vector3.new(0.72, 1.1, 0.8), Foot = Vector3.new(0.82, 1.55, 1.12),
	UpperTorso = Vector3.new(1.0, 1.18, 0.98), LowerTorso = Vector3.new(0.86, 1.3, 0.84),
}
local DROP: { [string]: number } = { Hand = -0.7, Foot = 0.24, UpperTorso = -0.08, LowerTorso = 0.3 }
local shaped = false

-- X-ray (23 Nov 2026, owner: "shot 3 times on the same limb you see through that limb only: its bone, broken where the
-- bullets struck"). The piece's skin goes see-through and wears its bone inside, broken at its bullet holes.
-- (24 Nov 2026, owner: on a phone it must be plain that it is an x-ray, not a limb gone: a bigger bone that is never
-- shot away whole, in a limb that stays a clear x-ray blue.)
local XRAY_PHONE = game:GetService("UserInputService").TouchEnabled and not game:GetService("UserInputService").KeyboardEnabled
-- BODY_V2 1 (owner, 26 Nov 2026: X-ray 10/10): the X-RAY toggle (Client/XRayToggle) shows every near body in X-ray, whole
-- skeleton, until it is switched off; the nearest XRAY_ALL_MAX only (phones fewer), within XRAY_ALL_REACH studs.
local xrayAll: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local xraySeenSent = false -- (FIXES_27NOV_LATE 4: the first X-ray from a 3-in-a-row, told once a visit)
local refreshers: { [Model]: () -> () } = setmetatable({}, { __mode = "k" }) :: any
local XRAY_ALL_REACH = 80
local XRAY_ALL_MAX = if XRAY_PHONE then 6 else 16
local XRAY_CLEAR = if XRAY_PHONE then 0.55 else 0.74
local XRAY_TINT = if XRAY_PHONE then Color3.fromRGB(52, 96, 176) else Color3.fromRGB(104, 138, 186)
local XRAY_BLUE = if XRAY_PHONE then 0.85 else 0.55
local BONE = Color3.fromRGB(168, 152, 118)
local BONE_END = Color3.fromRGB(180, 166, 134)
-- (FIXES_28NOV 9, Config.XRAY_CALM: soft pale ivory bones, the classic X-ray look)
local XRAY_CALM = (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any).XRAY_CALM == true
if XRAY_CALM then
	BONE = Color3.fromRGB(230, 222, 200)
	BONE_END = Color3.fromRGB(214, 205, 182)
end
local MARROW = Color3.fromRGB(96, 44, 40)
-- (XRAY_LITE, owner 28 Nov: "X-ray is very laggy". Measured on the PC: turning X-ray on built 4,176 bone Parts at once,
-- each with a weld (every long bone in 13 slices, every finger and toe with 2 flares and 4 knuckles, 3 rods a rib), and
-- the frame took 916 ms. Now a run of whole slices is ONE cylinder (a bone is sliced only where it is shot), fingers and
-- toes have no knuckles, a rib is 2 rods, and the limbs are built a couple a frame instead of all in one.)
local XCfg = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
local XRAY_LITE = XCfg.XRAY_LITE == true
local XRAY_MESH_BONES = XCfg.XRAY_MESH_BONES == true
-- (XRAY_SHATTER, owner 28 Nov: "you must SEE the bones being smashed". With GORE off every mark was cleared, so the bone
-- never broke. Now the shots chip it away bit by bit, kid-safe: ivory with grey shadow in the gaps, never red.)
local XRAY_SOFT_BREAK = XCfg.XRAY_SHATTER == true and XCfg.GORE == false
local SLUG = Color3.fromRGB(236, 178, 52) -- (owner 29 Nov: the bullets in an X-ray bone are brass, never white)
local HEAVY_SCALE, HEAVY_TIME = 0.52, 2 -- (XRAY_ON_HEAVY; hole Scale is 0.42 x sqrt(wound): a pistol 0.42, the Deagle 0.53, a shotgun 0.56, the sniper 0.68)
local CHIP = Color3.fromRGB(226, 220, 206) -- (owner 29 Nov: no brown in a smashed bone; was 150, 140, 124)
local buildSlot, buildSlotAt = 0, 0
local function nextBuildDelay(): number
	if not XRAY_LITE then
		return 0
	end
	local now = os.clock()
	if now - buildSlotAt > 0.3 then
		buildSlot = 0
	end
	buildSlotAt = now
	buildSlot += 1
	return buildSlot * 0.008 -- (about 2 limbs a frame)
end
-- (XRAY_CRACK_FX, the owner's approved bone spec 28 Nov: "like cracking chalk, super satisfying". Each NEW hit on a limb
-- that already shows in X-ray: a short dry crack (ProSoundEffects "Wood Break 5", kid-safe, no gore sound) that rises in
-- pitch as the bone weakens, and a little puff of chalky white dust where the round went in, 0.3 s.)
local XRAY_CRACK_FX = XCfg.XRAY_CRACK_FX == true
local CRACK_SOUND = "rbxassetid://9120801906"
local function crackFx(limb: BasePart, hits: number)
	local at = limb.Position
	local newest: BasePart? = nil
	for _, h in limb:GetChildren() do
		if h.Name == "BulletHole" and h:IsA("BasePart") then
			newest = h -- (the last one added)
		end
	end
	if newest then
		at = newest.Position
	end
	local holder = Instance.new("Part")
	holder.Name = "XrayDust"
	holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch = true, false, false, false
	holder.Transparency = 1
	holder.Size = Vector3.one * 0.2
	holder.CFrame = CFrame.new(at)
	local s = Instance.new("Sound")
	s.SoundId = CRACK_SOUND
	s.Volume = 0.55
	s.PlaybackSpeed = math.clamp(1 + (hits - 3) * 0.07, 0.9, 1.6)
	s.RollOffMaxDistance = 80
	s.Parent = holder
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(245, 242, 232))
	e.LightEmission = 0.2
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0.9) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.25, 0.4)
	e.Speed = NumberRange.new(2, 5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	e.Parent = holder
	holder.Parent = Workspace
	e:Emit(if XRAY_PHONE then 6 else 12)
	s:Play()
	game:GetService("Debris"):AddItem(holder, 1.6)
end
local function xrayBone(limb: BasePart, skin: BasePart, folder: Instance, key: string, hits: number)
	local rng = Random.new(#limb.Name * 7 + 3) -- (the same bone every time it is drawn again)
	local size = skin.Size
	local len = size.Y * 0.94
	local thick = math.min(size.X, size.Z) * 0.2 * (if not XRAY_PHONE then 1 elseif key == "Hand" or key == "Foot" then 1.35 else 1.6)
	local built: { Part } = {} -- (XRAY_BREAK_SPOT: the torso's bone pieces, to break the ones a round reached)
	local function bit(shape: Enum.PartType, s: Vector3, at: CFrame, colour: Color3, round: boolean?): Part
		local p = Instance.new("Part")
		table.insert(built, p)
		p.Name = "XrayBone"
		p:SetAttribute("Of", limb.Name)
		p.Shape = if round then Enum.PartType.Block else shape
		p.Size = s
		p.Color = colour
		p.Material = Enum.Material.SmoothPlastic
		p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.Anchored, p.CastShadow = false, false, false, true, false, false
		if round then -- (an egg shape: the knuckles and the flares)
			local m = Instance.new("SpecialMesh")
			m.MeshType = Enum.MeshType.Sphere
			m.Parent = p
		end
		p.CFrame = skin.CFrame * at
		local w = Instance.new("WeldConstraint")
		w.Part0 = limb
		w.Part1 = p
		w.Parent = p
		p.Parent = folder
		return p
	end
	-- (XRAY_MESH_BONES, the owner's bone spec 28 Nov: "every bone a mesh". The Blender bones (ReplicatedStorage
	-- XrayAssets: XLongBone, XHand, XFoot, XRibcage, XPelvis; group assets) stand in for a WHOLE bone: one MeshPart
	-- instead of slices, flares and knuckles, or the torso's ~40 rods and knobs. A bone with shots in it keeps the
	-- slices, so it still chips away shot by shot. Each mesh is welded like the parts and named XrayBone, so SmoothBody
	-- carries it on the drawn limb the same way.)
	local function meshBit(name: string, s: Vector3, at: CFrame): BasePart?
		local lib = if XRAY_MESH_BONES then ReplicatedStorage:FindFirstChild("XrayAssets") else nil
		local tpl = lib and lib:FindFirstChild(name)
		if not (tpl and tpl:IsA("MeshPart")) then
			return nil
		end
		local p = tpl:Clone()
		p.Name = "XrayBone"
		p:SetAttribute("Of", limb.Name)
		p.Size = s
		p.Color = BONE
		p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.Anchored, p.CastShadow = false, false, false, true, false, false
		p.CFrame = skin.CFrame * at
		local w = Instance.new("WeldConstraint")
		w.Part0 = limb
		w.Part1 = p
		w.Parent = p
		p.Parent = folder
		return p
	end
	local turn = CFrame.Angles(0, 0, math.rad(90)) -- (a cylinder's axis is X: along the limb)
	-- F59 (owner: "Gør så man kan se skud på knoglen i maven/ryggen"; Config.XRAY_TORSO): the torso gets a real cartoon
	-- skeleton instead of one straight bone, built in the limb's own frame (front = -Z): in the chest the spine (7
	-- vertebrae at the back), the sternum, 6 curved ribs a side, 2 shoulder blades and 2 collarbones; in the belly the
	-- lower spine and the pelvis. Every bullet hole on the piece puts a slug on the bone the round would reach first
	-- (a rib or the sternum from the front, the spine or a shoulder blade from the back, the ribs from the side, the
	-- pelvis or the lower spine in the belly; a heavy round goes on to the spine), nose pointing the way it travelled,
	-- with crack lines by force.
	local torsoCfg = (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")) :: any)
	if (key == "UpperTorso" or key == "LowerTorso") and torsoCfg.XRAY_TORSO then
		local sz = limb.Size
		local W, Hh, D = sz.X, sz.Y, sz.Z
		local function at(cf: CFrame): CFrame
			return skin.CFrame:ToObjectSpace(limb.CFrame * cf)
		end
		local function knob(s: Vector3, p: Vector3, colour: Color3?): Part
			return bit(Enum.PartType.Block, s, at(CFrame.new(p)), colour or BONE, true)
		end
		local function rod(a: Vector3, b: Vector3, r: number, colour: Color3?): Part
			local len = (b - a).Magnitude
			return bit(Enum.PartType.Cylinder, Vector3.new(len + r * 0.6, r, r), at(CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0)), colour or BONE)
		end
		local spineZ = if key == "UpperTorso" then D * 0.26 else D * 0.2
		local chest = key == "UpperTorso"
		local shotAt = false
		for _, h in limb:GetChildren() do
			shotAt = shotAt or h.Name == "BulletHole"
		end
		local meshDone = XRAY_MESH_BONES and not (shotAt and torsoCfg.XRAY_BREAK_SPOT)
			and meshBit(if chest then "XRibcage" else "XPelvis", Vector3.new(W * 0.95, Hh * (if chest then 0.98 else 0.9), D * (if chest then 0.86 else 0.8)), at(CFrame.new(0, if chest then 0 else -Hh * 0.05, if chest then D * 0.02 else 0))) ~= nil
		if meshDone then
			-- (XRAY_MESH_BONES: the whole ribcage or pelvis in one mesh; the slugs still go in below)
		elseif key == "UpperTorso" then
			for k = 0, 6 do
				local y = Hh * (0.46 - k * 0.153)
				knob(Vector3.new(W * 0.11, Hh * 0.1, D * 0.15), Vector3.new(0, y, spineZ), if k % 2 == 0 then BONE else BONE_END)
			end
			knob(Vector3.new(W * 0.09, Hh * 0.5, D * 0.07), Vector3.new(0, Hh * 0.1, -D * 0.36)) -- (the sternum)
			local r = math.min(D * 0.07, Hh * 0.05)
			for side = -1, 1, 2 do
				for i = 0, 5 do
					local y = Hh * (0.3 - i * 0.12)
					local drop = Hh * 0.05 -- (ribs slope down towards the front)
					local p1 = Vector3.new(side * W * 0.06, y, spineZ)
					local p2 = Vector3.new(side * W * 0.34, y - drop * 0.2, D * 0.2)
					local p3 = Vector3.new(side * W * 0.43, y - drop * 0.5, -D * 0.06)
					local w4 = if i < 4 then 0.07 else 0.2 -- (the low ribs stop short of the sternum)
					local p4 = Vector3.new(side * W * w4, y - drop, -D * 0.33)
					if XRAY_LITE then
						rod(p1, p3, r) -- (XRAY_LITE: one rod round the side)
					else
						rod(p1, p2, r)
						rod(p2, p3, r)
					end
					rod(p3, p4, r * 0.9, if i < 4 then BONE else BONE_END)
				end
				-- the shoulder blade and the collarbone
				knob(Vector3.new(W * 0.24, Hh * 0.38, D * 0.05), Vector3.new(side * W * 0.26, Hh * 0.2, D * 0.41), BONE_END)
				rod(Vector3.new(side * W * 0.06, Hh * 0.38, -D * 0.32), Vector3.new(side * W * 0.45, Hh * 0.44, -D * 0.02), r * 1.1)
			end
		else
			for k = 0, 3 do
				knob(Vector3.new(W * 0.12, Hh * 0.2, D * 0.17), Vector3.new(0, Hh * (0.4 - k * 0.22), spineZ), if k % 2 == 0 then BONE else BONE_END)
			end
			for side = -1, 1, 2 do
				knob(Vector3.new(W * 0.3, Hh * 0.6, D * 0.5), Vector3.new(side * W * 0.27, -Hh * 0.05, D * 0.02)) -- (the hip wing)
			end
			knob(Vector3.new(W * 0.2, Hh * 0.55, D * 0.13), Vector3.new(0, -Hh * 0.15, D * 0.3), BONE_END) -- (the sacrum)
			knob(Vector3.new(W * 0.42, Hh * 0.16, D * 0.1), Vector3.new(0, -Hh * 0.35, -D * 0.3), BONE_END) -- (the front of the pelvis)
		end
		-- the slugs, on the bone the round reaches first
		local slugs = 0
		local breaks: { { at: Vector3, force: number } } = {}
		for _, hole in limb:GetChildren() do
			if hole.Name == "BulletHole" and hole:IsA("BasePart") and slugs < (if XRAY_PHONE then 4 else 6) then -- (B: fewer slugs, less to rebuild on every shot)
				slugs += 1
				local l = limb.CFrame:PointToObjectSpace(hole.Position)
				local scale = hole:GetAttribute("Scale")
				local force = if type(scale) == "number" then scale else 1
				local y = math.clamp(l.Y, -Hh * 0.45, Hh * 0.45)
				local spot: Vector3
				if math.abs(l.X) > W * 0.38 and math.abs(l.X) / W > math.abs(l.Z) / D then
					spot = Vector3.new(math.sign(l.X) * W * 0.41, y, l.Z * 0.3) -- (from the side: the ribs or the hip wing)
				elseif l.Z < 0 then -- (from the front)
					if force >= 1.6 then
						spot = Vector3.new(0, y, spineZ - D * 0.06) -- (a heavy round goes on to the spine)
					elseif key == "UpperTorso" and math.abs(l.X) < W * 0.1 then
						spot = Vector3.new(l.X, math.max(y, -Hh * 0.12), -D * 0.37) -- (the sternum)
					elseif key == "UpperTorso" then
						spot = Vector3.new(math.clamp(l.X, -W * 0.42, W * 0.42), y, -D * 0.27) -- (a rib)
					else
						spot = Vector3.new(math.clamp(l.X * 0.8, -W * 0.34, W * 0.34), y, -D * 0.16) -- (the pelvis)
					end
				else -- (from the back)
					if math.abs(l.X) < W * 0.12 then
						spot = Vector3.new(l.X * 0.5, y, spineZ + D * 0.05) -- (the spine)
					elseif key == "UpperTorso" and l.Y > -Hh * 0.05 then
						spot = Vector3.new(math.clamp(l.X, -W * 0.36, W * 0.36), y, D * 0.39) -- (a shoulder blade)
					else
						spot = Vector3.new(math.clamp(l.X, -W * 0.4, W * 0.4), y, D * 0.22) -- (a rib or the hip wing)
					end
				end
				local dir = Vector3.new(-l.X, 0, -l.Z)
				dir = if dir.Magnitude > 0.01 then dir.Unit else Vector3.new(0, 0, 1)
				local rs = if XRAY_PHONE then 0.2 else 0.15
				local slug = bit(Enum.PartType.Cylinder, Vector3.new(rs * 2.2, rs, rs), at(CFrame.lookAt(spot, spot + dir) * CFrame.Angles(0, math.rad(90), 0)), SLUG)
				slug.Material = Enum.Material.Metal
				slug.Name = "XraySlug"
				table.insert(breaks, { at = spot, force = force })
				if force >= 1.35 then
					local crack = Color3.fromRGB(70, 60, 54)
					local t = math.min(W, D) * 0.12
					if force >= 1.6 then
					end
				end
			end
		end
		-- (XRAY_BREAK_SPOT, owner 29 Nov: "they must break each piece right where they hit, by what you hit with"): every
		-- bone piece (a rib, a vertebra, the sternum, a shoulder blade, the pelvis) a round reached is gone at that spot, the
		-- gap as wide as the round was heavy (a pistol takes a rib, a shotgun or a sniper a whole patch), with white
		-- splinters left in it.
		if torsoCfg.XRAY_BREAK_SPOT then
			for _, b in breaks do
				local world = limb.CFrame:PointToWorldSpace(b.at)
				local reach = math.min(W, D) * (0.06 + 0.35 * math.clamp(b.force, 0.3, 1.3))
				for _, p in built do
					if p.Parent and p.Name == "XrayBone" then
						local l = p.CFrame:PointToObjectSpace(world)
						local along = if p.Shape == Enum.PartType.Cylinder then math.clamp(l.X, -p.Size.X / 2, p.Size.X / 2) else 0
						local off = Vector3.new(l.X - along, l.Y, l.Z)
						if off.Magnitude < reach + math.min(p.Size.Y, p.Size.Z) * 0.5 then
							p:Destroy()
						end
					end
				end
				for i = 1, (if b.force >= HEAVY_SCALE then 4 else 2) do
					local c = math.min(W, D) * rng:NextNumber(0.03, 0.06)
					bit(Enum.PartType.Block, Vector3.new(c, c * 1.4, c), at(CFrame.new(b.at + Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-0.5, 0.5)) * reach * 0.8) * CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), 0)), Color3.fromRGB(240, 236, 224))
				end
			end
		end
		-- (TORSO_CHALK step 1, owner 29 Nov "make the torso out of chalk so it can be smashed too": the server already keeps
		-- a stage for the chest and the belly (Bones, BoneStages); the torso drew none. Now its stage cracks the front of the
		-- ribcage or the pelvis like a limb: a hairline, a zig-zag, a dark gap when broken, chips when shattered.
		-- Ivory and grey only.)
		if torsoCfg.TORSO_CHALK then
			local stagesT = limb.Parent and limb.Parent:GetAttribute("BoneStages")
			local st = if type(stagesT) == "string" then tonumber(string.match(stagesT, key .. ":(%d)")) else nil
			if st and st > 0 then
				local crackC = Color3.fromRGB(54, 44, 40)
				local zf = -D * 0.36 -- (the front of the ribcage / pelvis)
				local yc = if chest then Hh * 0.08 else -Hh * 0.05
				local xc = 0
				-- (TORSO_RIB_SPOT, step 2 "the separate ribs": the crack goes on the bone the round hit, at the newest bullet
				-- hole's height and side, on the front or the back (a back hole cracks the ribs behind), not one fixed spot)
				if torsoCfg.TORSO_RIB_SPOT then
					local newest: BasePart? = nil
					for _, h in limb:GetChildren() do
						if h.Name == "BulletHole" and h:IsA("BasePart") then
							newest = h
						end
					end
					if newest then
						local l = limb.CFrame:PointToObjectSpace(newest.Position)
						yc = math.clamp(l.Y, -Hh * 0.38, Hh * 0.38)
						xc = math.clamp(l.X, -W * 0.3, W * 0.3)
						zf = if l.Z > 0 then D * 0.36 else -D * 0.36
					end
				end
				local t = math.min(W, D) * 0.1 -- (0.05 was too thin to read at 3 m)
				if st == 1 then
				else
					for k = -1, 1 do
					end
					if st >= 3 then
					end
					if st == 4 then
						for i = 1, 6 do
							local cx = xc + (i - 3.5) * W * 0.11
							bit(Enum.PartType.Block, Vector3.new(t * 2, t * 1.6, t * 1.6), at(CFrame.new(cx, yc - t * (6 + (i % 3) * 3), zf + D * 0.08) * CFrame.Angles(math.rad(i * 37), math.rad(i * 53), 0)), Color3.fromRGB(240, 236, 224))
						end
					end
				end
			end
		end
		return
	end
	-- (23 Nov 2026, owner: no holes and cracks: the bone itself is shot away bit by bit, where it is hit.) Where it was
	-- struck: its bullet holes, else spread over the bone for blows.
	local marks: { { y: number, x: number, hard: number } } = {}
	for _, hole in limb:GetChildren() do
		if hole.Name == "BulletHole" and hole:IsA("BasePart") and #marks < 20 then
			local l = skin.CFrame:PointToObjectSpace(hole.Position)
			local sc = hole:GetAttribute("Scale")
			local hard = if XCfg.XRAY_BREAK_SPOT and type(sc) == "number" then math.clamp(sc * 2.4, 0.6, 2.2) else 1 -- (XRAY_BREAK_SPOT: a heavy round takes more bone)
			table.insert(marks, { y = math.clamp(l.Y, -len * 0.44, len * 0.44), x = l.X, hard = hard })
		end
	end
	for i = 1, math.clamp(hits - #marks, 0, 8) do
		table.insert(marks, { y = ({ 0.06, -0.24, 0.27, -0.06, 0.16, -0.34, 0.36, -0.15 })[i] * len, x = (if i % 2 == 0 then 1 else -1) * thick, hard = 0.8 })
	end
	-- (BODY_V2 0, gore off: the bone stays whole in X-ray; a break comes with BODY_V2 1b.)
	if (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")) :: any).GORE == false and not XRAY_SOFT_BREAK then
		table.clear(marks)
	end
	local boneXs: { number } = if key == "LowerArm" then { -thick * 0.62, thick * 0.62 } elseif key == "LowerLeg" then { -thick * 0.32, thick * 0.92 } else {}
	-- How much is gone of the bone at (x, y): 0 whole .. 1 shot through.
	local function gone(x: number, y: number, step: number): number
		local sum = 0
		for _, m in marks do
			local share = 1
			if #boneXs == 2 then -- (two bones side by side: most of it on the nearer one)
				local other = if x == boneXs[1] then boneXs[2] else boneXs[1]
				share = if math.abs(m.x - x) <= math.abs(m.x - other) then 1 else 0.35
			end
			local d = math.abs(m.y - y) / step
			if d < 1.6 then
				sum += 0.42 * m.hard * share * (1 - d / 1.6)
			end
		end
		return math.min(sum, if XRAY_PHONE then 0.7 else 1)
	end
	local SLICES = if key == "Hand" or key == "Foot" then 5 else 13
	-- One long bone in slices: each slice thinner, crooked and darker the more of it is shot away, at last gone; splinters
	-- lie round the gaps. Flared ends with two knuckles (they go too).
	local function bone(x: number, z: number, t: number, length: number, knuckle: number)
		local half = length / 2
		local step = length * 0.94 / SLICES
		if XRAY_MESH_BONES and key ~= "Hand" and key ~= "Foot" then
			local whole = true
			for kk = 1, SLICES do
				if gone(x, -length * 0.47 + (kk - 0.5) * step, step) > 0 then
					whole = false
					break
				end
			end
			if whole and meshBit("XLongBone", Vector3.new(t * 2.2, length * 0.98, t * 1.1), CFrame.new(x, 0, z)) then
				return -- (a whole bone: one mesh)
			end
		end
		local small = XRAY_LITE and (key == "Hand" or key == "Foot")
		local k = 0
		while k < SLICES do
			k += 1
			local y = -length * 0.47 + (k - 0.5) * step
			local g = gone(x, y, step)
			if XRAY_LITE and g == 0 then
				-- (XRAY_LITE: this slice and the whole ones after it as one cylinder)
				local k2 = k
				while k2 < SLICES and gone(x, -length * 0.47 + (k2 + 0.5) * step, step) == 0 do
					k2 += 1
				end
				local y1, y2 = -length * 0.47 + (k - 1) * step, -length * 0.47 + k2 * step
				local mid = math.abs((y1 + y2) / 2) / half
				local wide = t * (0.95 + 0.22 * mid * mid)
				bit(Enum.PartType.Cylinder, Vector3.new(y2 - y1 + step * 0.04, wide, wide), CFrame.new(x, (y1 + y2) / 2, z) * turn, BONE)
				k = k2
				continue
			end
			local mid = math.abs(y) / half
			local wide = t * (0.92 + 0.22 * mid * mid) -- (slim in the middle)
			if g < 0.9 then
				local left = 1 - g * 0.78
				local side = rng:NextNumber(0, math.pi * 2)
				local off = wide * g * 0.34 -- (bitten from one side)
				local tilt = math.rad(rng:NextNumber(-16, 16)) * g
				bit(Enum.PartType.Cylinder, Vector3.new(step * (1.04 + 0.1 * g), wide * left, wide * left * rng:NextNumber(1 - 0.25 * g, 1)),
					CFrame.new(x + math.cos(side) * off, y, z + math.sin(side) * off) * CFrame.Angles(tilt, 0, tilt * 0.8) * turn,
					if g < 0.12 then BONE else BONE:Lerp(if XRAY_SOFT_BREAK then CHIP else MARROW, math.min(0.55, g * 0.6)))
			end
			if g > 0.3 then
				-- Splinters: standing out of the broken edges, the more the worse.
				for _ = 1, if g > 0.65 then 3 else 1 do
					local c = t * rng:NextNumber(0.12, 0.26)
					bit(Enum.PartType.Block, Vector3.new(c * 0.55, c * rng:NextNumber(1.4, 3.2), c * 0.45),
						CFrame.new(x + rng:NextNumber(-0.85, 0.85) * t, y + rng:NextNumber(-0.9, 0.9) * step, z + rng:NextNumber(-0.85, 0.85) * t)
							* CFrame.Angles(math.rad(rng:NextNumber(-55, 55)), rng:NextNumber(0, 6), math.rad(rng:NextNumber(-55, 55))),
						if rng:NextNumber() < 0.6 then BONE else BONE_END)
				end
			end
		end
		for _, e in { 1, -1 } do
			local at = e * half
			local g = gone(x, at * 0.9, step)
			if g < 0.85 then
				local left = 1 - g * 0.55
				bit(Enum.PartType.Block, Vector3.new(t * 1.45, length * 0.24, t * 1.35) * left, CFrame.new(x, at * 0.84, z), BONE, true) -- (the flare)
				if small then
					continue -- (XRAY_LITE: no knuckles on a finger or toe)
				end
				bit(Enum.PartType.Block, Vector3.new(t * 1.15, t * 1.2, t * 1.3) * knuckle * left, CFrame.new(x - t * 0.46 * knuckle, at * 0.97, z), BONE_END, true)
				if g < 0.45 then
					bit(Enum.PartType.Block, Vector3.new(t * 1.15, t * 1.2, t * 1.3) * knuckle, CFrame.new(x + t * 0.46 * knuckle, at * 0.97, z), BONE_END, true)
				end
			end
		end
	end
	if key == "LowerArm" then
		bone(-thick * 0.62, 0, thick * 0.74, len, 0.95)
		bone(thick * 0.62, 0, thick * 0.62, len * 0.96, 0.9)
	elseif key == "LowerLeg" then
		bone(-thick * 0.32, 0, thick * 1.0, len, 1.15)
		bone(thick * 0.92, 0, thick * 0.42, len * 0.92, 0.95)
	elseif key == "Hand" or key == "Foot" then
		local meshed = false
		if XRAY_MESH_BONES and #marks == 0 then
			if key == "Hand" then
				meshed = meshBit("XHand", Vector3.new(size.X * 0.85, len * 0.98, size.Z * 0.45), CFrame.new()) ~= nil
			elseif size.Z >= size.Y then
				meshed = meshBit("XFoot", Vector3.new(size.X * 0.8, size.Y * 0.7, size.Z * 0.92), CFrame.new()) ~= nil
			else
				meshed = meshBit("XFoot", Vector3.new(size.X * 0.8, size.Z * 0.7, size.Y * 0.92), CFrame.Angles(math.rad(90), 0, 0)) ~= nil
			end
		end
		if not meshed then
		local n = if key == "Hand" then 4 else 5
		for k = 1, n do
			local x = (k - (n + 1) / 2) * thick * 0.72
			bone(x, 0, thick * 0.3, len * 0.42, 1)
			bit(Enum.PartType.Block, Vector3.new(thick * 0.4, len * 0.22, thick * 0.4), CFrame.new(x, -len * 0.34, 0), BONE, true)
		end
		for k = 1, 5 do -- (the little wrist or ankle bones)
			bit(Enum.PartType.Block, Vector3.new(thick * 0.75, thick * 0.62, thick * 0.65),
				CFrame.new((k - 3) * thick * 0.52, len * 0.31 + (k % 2) * thick * 0.4, rng:NextNumber(-0.2, 0.2) * thick), BONE_END, true)
		end
		end
	else
		bone(0, 0, thick * 1.08, len, 1.2)
		if key == "UpperLeg" then -- (owner's v6 test B: the kneecap in front of the knee)
			bit(Enum.PartType.Block, Vector3.new(thick * 1.2, thick * 1.3, thick * 0.6), CFrame.new(0, -len * 0.47, -thick * 1.05), BONE_END, true)
		end
	end
	-- (F4, owner 26 Nov 2026: "hver eneste kugle i knoglerne med xray", Config.XRAY_SLUGS): every round that hit this limb
	-- sits in the bone as a small grey-gold slug at the exact height and side it went in (its BulletHole), at most
	-- SLUG_MAX a limb; a heavy round (hole Scale 1.35+, the sniper and the big guns) also leaves a dark crack line across
	-- the bone right there, a very heavy one (1.6+) a clean snap (two lines, the piece between knocked aside). Inside the
	-- X-ray shell only; they go with the holes (a full heal clears both).
	if (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")) :: any).XRAY_SLUGS then
		local slugs = 0
		local xs: { number } = if key == "LowerArm" then { -thick * 0.62, thick * 0.62 } elseif key == "LowerLeg" then { -thick * 0.32, thick * 0.92 } else { 0 }
		for _, hole in limb:GetChildren() do
			if hole.Name == "BulletHole" and hole:IsA("BasePart") and slugs < 15 then
				slugs += 1
				local l = skin.CFrame:PointToObjectSpace(hole.Position)
				local y = math.clamp(l.Y, -len * 0.46, len * 0.46)
				local bx = xs[1]
				for _, x in xs do
					if math.abs(x - l.X) < math.abs(bx - l.X) then
						bx = x
					end
				end
				if key == "Hand" or key == "Foot" then
					bx = math.clamp(l.X, -thick * 1.4, thick * 1.4)
				end
				local r = if XRAY_PHONE then 0.2 else 0.15
				local slug = bit(Enum.PartType.Ball, Vector3.one * r, CFrame.new(bx + math.sign(l.X) * thick * 0.25, y, math.sign(l.Z) * thick * 0.2), SLUG)
				slug.Material = Enum.Material.Metal
				slug.Name = "XraySlug"
				local scale = hole:GetAttribute("Scale")
				local force = if type(scale) == "number" then scale else 1
				if force >= 1.35 then
					local crack = Color3.fromRGB(120, 108, 96) -- (A1/B: a thin crack line, not a dark plate that read as a black box)
					if force >= 1.6 then
					end
				end
			end
		end
	end
	-- D12 (DAMAGE_12.md 1, Config.BONES_V2): the bone's STAGE from the server's bone model (BoneStages) drawn on it:
	-- HAIRLINE a thin crack line, CRACKED a zig-zag crack with a little gap, BROKEN snapped (a dark gap across it),
	-- SHATTERED a wider gap with chips spread inside the shell. Never outside the X-ray.
	local model = limb.Parent
	local stages = if model then model:GetAttribute("BoneStages") else nil
	local stage = if type(stages) == "string" then tonumber(string.match(stages, limb.Name .. ":(%d)")) else nil
	if stage and stage > 0 and not (key == "UpperTorso" or key == "LowerTorso") then
		local crack = Color3.fromRGB(120, 108, 96) -- (A1/B: lines, not near-black plates)
		local w = thick * 1.25
		local wz = w * 0.3
		local y0 = len * 0.08
		if stage == 1 then
		else
			for k = -1, 1 do
			end
			if stage >= 3 then
			end
			if stage == 4 then
				for _ = 1, 4 do
					local c = thick * rng:NextNumber(0.18, 0.3)
					bit(Enum.PartType.Block, Vector3.new(c, c * 1.3, c), CFrame.new(rng:NextNumber(-0.9, 0.9) * thick, y0 + rng:NextNumber(-1.2, 0.8) * thick, rng:NextNumber(-0.9, 0.9) * thick) * CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), 0), Color3.fromRGB(240, 236, 224))
				end
			end
		end
	end
end

local template: Instance? = nil
local template: Instance? = nil
-- (Owner's A2, 27 Nov late: with the X-RAY toggle off, a limb shot 3 times in a row shows ITS bones only, through the
-- solid v6 body: its bone parts go in one model with a Highlight drawn on top (pale bone fill, soft blue outline), and a
-- thin glass sleeve wraps that limb alone; shown 2 s, faded out over 1 s. At most 4 at once (2 on a phone).)
local glows: { Model } = {}
local GLOW_MAX = if game:GetService("UserInputService").TouchEnabled and not game:GetService("UserInputService").KeyboardEnabled then 2 else 4
local function limbGlow(limb: BasePart, folder: Instance)
	local TweenService = game:GetService("TweenService")
	local holder = Instance.new("Model")
	holder.Name = "XrayLimb"
	holder:SetAttribute("Of", limb.Name)
	for _, b in folder:GetChildren() do
		if (b.Name == "XrayBone" or b.Name == "XraySlug") and b:GetAttribute("Of") == limb.Name then
			b.Parent = holder
		end
	end
	-- (FIXES_27NOV_LATE 1, owner: "Fiks x-ray så det ikke bare er en cylinder": no sleeve and no box any more; until the
	-- limb-shaped glass pieces exist, only the bones show through the skin with the Highlight.)
	local hl = Instance.new("Highlight")
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.FillColor = Color3.fromRGB(240, 232, 210)
	hl.FillTransparency = 0.15
	hl.OutlineColor = Color3.fromRGB(140, 200, 255)
	hl.OutlineTransparency = 0.25
	if XRAY_CALM then
		-- (no glowing outline: a soft ivory fill only, eased in over 0.3 s)
		hl.FillColor = Color3.fromRGB(226, 218, 196)
		hl.OutlineTransparency = 1
		hl.FillTransparency = 1
		TweenService:Create(hl, TweenInfo.new(0.3), { FillTransparency = 0.3 }):Play()
	end
	hl.Parent = holder
	holder.Parent = folder
	table.insert(glows, holder)
	-- (XRAY_GLASS_PIECES, owner's yes 28 Nov to the upload (asset 126635218089338): the shot limb shows a GLASS piece in its
	-- own v6 shape round its bones, not only the bones. The 15 pieces (ReplicatedStorage.XrayAssets.Glass) carry their
	-- offset from their bone in the v6 bind pose (BoneOffset); each is put on this body's DRAWN bone, scaled to its body,
	-- welded to the limb, outside the Highlight model so the ivory fill stays on the bones.)
	if XCfg.XRAY_GLASS_PIECES then
		pcall(function()
			local lib = ReplicatedStorage:FindFirstChild("XrayAssets")
			local gl = lib and lib:FindFirstChild("Glass")
			local tpl = gl and gl:FindFirstChild(limb.Name)
			local sb = folder:FindFirstChild("SmoothBody")
			local bone = sb and sb:FindFirstChild(limb.Name, true)
			local off = tpl and tpl:GetAttribute("BoneOffset")
			local base = ReplicatedStorage:FindFirstChild("SmoothBodyV6")
			local baseMesh = base and base:FindFirstChildWhichIsA("MeshPart", true)
			if tpl and tpl:IsA("MeshPart") and sb and sb:IsA("BasePart") and bone and bone:IsA("Bone") and typeof(off) == "CFrame" then
				local k = if baseMesh then sb.Size.Y / baseMesh.Size.Y else 1
				local piece = tpl:Clone()
				piece.Name = "XrayGlassPiece"
				piece:SetAttribute("Of", limb.Name)
				piece.Size = tpl.Size * k
				piece.CFrame = bone.TransformedWorldCFrame * (CFrame.new(off.Position * k) * off.Rotation)
				piece.Anchored = false
				local w = Instance.new("WeldConstraint")
				w.Part0 = limb
				w.Part1 = piece
				w.Parent = piece
				piece.Parent = folder
				holder.Destroying:Connect(function()
					piece:Destroy()
				end)
				task.delay(2, function()
					if piece.Parent then
						TweenService:Create(piece, TweenInfo.new(1), { Transparency = 1 }):Play()
					end
				end)
			end
		end)
	end
	while #glows > GLOW_MAX do
		local old = table.remove(glows, 1)
		if old and old.Parent then
			old:Destroy()
		end
	end
	task.delay(2, function()
		if not holder.Parent then
			return
		end
		local fade = TweenInfo.new(1)
		TweenService:Create(hl, fade, { FillTransparency = 1, OutlineTransparency = 1 }):Play()
		for _, p in holder:GetDescendants() do
			if p:IsA("BasePart") then
				TweenService:Create(p, fade, { Transparency = 1 }):Play()
			end
		end
		task.delay(1.05, function()
			local i = table.find(glows, holder)
			if i then
				table.remove(glows, i)
			end
			if holder.Parent then
				holder:Destroy()
			end
		end)
	end)
end

local skins: { [BasePart]: MeshPart } = {}

-- The sculpted surface over a limb, if it has one (BulletHoles puts holes on it).
-- (A4, owner 29 Nov: "make them purple where they are hurt for a short while, so a hurt leg or arm is easy to see";
-- Config.HURT_FLASH): the hit limb (upper, lower and the hand or foot) goes purple at once and fades back in 1.5 s. Never
-- while that limb shows in X-ray. Local only, no network.
DummySkins.FLASH = Color3.fromRGB(150, 70, 230)
local flashing: { [BasePart]: { base: Color3, token: number } } = setmetatable({}, { __mode = "k" }) :: any
function DummySkins.hurtFlash(part: BasePart)
	local model = part.Parent
	if not model then
		return
	end
	local names = { part.Name }
	local limb = Anatomy.limbOfPart(part.Name)
	if limb and Anatomy.LIMBS[limb] then
		names = Anatomy.LIMBS[limb].parts
	end
	for _, n in names do
		local p = model:FindFirstChild(n)
		if p and p:IsA("BasePart") then
			local t: BasePart = DummySkins.skinOf(p) or p
			if t:GetAttribute("Xray") == nil then
				local f = flashing[t]
				local base = if f then f.base else t.Color
				local token = (if f then f.token else 0) + 1
				flashing[t] = { base = base, token = token }
				t.Color = base:Lerp(DummySkins.FLASH, if n == part.Name then 0.85 else 0.6)
				task.delay(0.3, function()
					local g = flashing[t]
					if g and g.token == token and t.Parent then
						game:GetService("TweenService"):Create(t, TweenInfo.new(1.2, Enum.EasingStyle.Quad), { Color = base }):Play()
						task.delay(1.25, function()
							local h = flashing[t]
							if h and h.token == token then
								flashing[t] = nil
							end
						end)
					end
				end)
			end
		end
	end
end

function DummySkins.skinOf(part: BasePart): MeshPart?
	local s = skins[part]
	if s and s.Parent then
		return s
	end
	return nil
end

local function strip(model: Model)
	local folder = model:FindFirstChild("Skins")
	if folder then
		folder:Destroy()
	end
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") then
			skins[d] = nil
			d.LocalTransparencyModifier = 0
		end
	end
end

local function dress(model: Model)
	local source = template
	if (not source and not BLOCKY) or model:FindFirstChild("Skins") then
		return
	end
	-- (Worn, like a hat: the ragdoll leaves it out of the body it simulates.)
	local folder = Instance.new("Model")
	folder.Name = "Skins"
	folder:SetAttribute("Worn", true)
	local tint: { [string]: number } = {}
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") and d.Name ~= "Head" and d.Name ~= "HumanoidRootPart" then
			local src: BasePart? = nil
			if BLOCKY and LEADER and d:IsA("MeshPart") then
				-- (RUN item 2 BODY_LEADER: the leader's bodies are Roblox's default R15 with its soft rounded limbs; the plain
				-- Part copy below drew square slabs. The skin is now a copy of the body's own default R15 MeshPart.)
				local p = d:Clone()
				p.Transparency = 0
				src = p
			elseif BLOCKY then
				local p = Instance.new("Part")
				p.Size = d.Size
				p.CFrame = d.CFrame
				p.Material = d.Material
				src = p
			elseif source then
				local found = source:FindFirstChild(d.Name, true)
				src = if found and found:IsA("MeshPart") then found else nil
			end
			if src then
				local skin = if BLOCKY then src else src:Clone()
				skin:ClearAllChildren()
				skin.Name = d.Name
				skin.Anchored = false
				skin.CanCollide = false
				skin.CanQuery = false
				skin.CanTouch = false
				skin.Massless = true
				if skin:IsA("MeshPart") then
					skin.TextureID = ""
				end
				skin.Material = if BLOCKY then d.Material else DummySkins.MATERIAL
				skin.Reflectance = if BLOCKY then d.Reflectance else DummySkins.REFLECTANCE
				for _, sa in skin:GetChildren() do
					if sa:IsA("SurfaceAppearance") then
						sa:Destroy() -- (V10: a surface appearance would bring its own shine back)
					end
				end
				skin.Color = d.Color
				-- (RUN item 2 round 10, BODY_LEADER: "no plastic gloss" in 9 rounds; Reflectance and Material could not make it. A new
				-- way: a SurfaceAppearance with a low RoughnessMap (ReplicatedStorage.BodyGloss, made in Studio) gives a real PBR
				-- highlight on the rounded limbs.)
				-- (round 11: scored 4/4, the shading fell to 0: the SurfaceAppearance flattened it; OFF until a new cause)
				if false and LEADER and skin:IsA("MeshPart") then
					local gloss = ReplicatedStorage:FindFirstChild("BodyGloss")
					if gloss then
						gloss:Clone().Parent = skin
					end
				end
				-- (V10, owner: "legs and hips must hang together"): the thighs reach up into the hips (LEG_REACH of their
				-- length, upward only, so the knees stay where they are).
				local up = if BLOCKY then 0 elseif d.Name == "LeftUpperLeg" or d.Name == "RightUpperLeg" then DummySkins.LEG_REACH elseif d.Name == "LowerTorso" then -DummySkins.HIP_REACH else 0
				skin.Size = if BLOCKY then d.Size else Vector3.new(d.Size.X, d.Size.Y * (DummySkins.OVERLAP + math.abs(up)), d.Size.Z)
				skin.CFrame = d.CFrame * CFrame.new(0, d.Size.Y * up / 2, 0)
				local key = string.gsub(string.gsub(d.Name, "^Left", ""), "^Right", "")
				local fit = if shaped and not BLOCKY then FIT[key] else nil
				if fit then
					skin.Size = d.Size * fit
					local side = if string.sub(d.Name, 1, 4) == "Left" then 1 elseif string.sub(d.Name, 1, 5) == "Right" then -1 else 0
					local inward = if key == "UpperArm" or key == "LowerArm" or key == "Hand" then side * (d.Size.X * (1 - fit.X) * 0.5 + 0.1) else 0
					skin.CFrame = d.CFrame * CFrame.new(inward, (DROP[key] or 0) * d.Size.Y, 0)
					-- (24 Nov 2026, owner: the elbow sat half inside the upper arm: the two blocks overlap round the joint, and
					-- the skins more so. Each now ends a little past the elbow itself.)
					local elbow = if key == "UpperArm" or key == "LowerArm" then d:FindFirstChild(string.sub(d.Name, 1, #d.Name - #key) .. "ElbowRigAttachment") else nil
					if elbow and elbow:IsA("Attachment") then
						local half = skin.Size.Y / 2
						local lap = skin.Size.X * 0.28
						local top = if key == "UpperArm" then half else elbow.Position.Y + lap
						local low = if key == "UpperArm" then elbow.Position.Y - lap else -half
						if top - low > 0.2 then
							skin.Size = Vector3.new(skin.Size.X, top - low, skin.Size.Z)
							skin.CFrame = d.CFrame * CFrame.new(inward, (top + low) / 2, 0)
						end
					end
					if key == "UpperTorso" then
						-- (Its shape is a rounded head: the faint eyes in it go under the arm, out of sight.)
						skin.Size = Vector3.new(skin.Size.Z, skin.Size.Y, skin.Size.X)
						skin.CFrame *= CFrame.Angles(0, math.rad(90), 0)
					end
				end
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = d
				weld.Part1 = skin
				weld.Parent = skin
				skin.Parent = folder
				skins[d] = skin
				d.LocalTransparencyModifier = 1
				-- (F74 STRETCH_LONG: the server makes a limb long (its part grows on Y, attribute StretchK); the skin grows with it,
				-- from where it sat at the dressing, so the long limb shows)
				do
					local k0 = (d:GetAttribute("StretchK") :: number?) or 1
					local size0, off0 = skin.Size, d.CFrame:ToObjectSpace(skin.CFrame)
					local grow = d:GetAttributeChangedSignal("StretchK"):Connect(function()
						local k = ((d:GetAttribute("StretchK") :: number?) or 1) / k0
						if not skin.Parent then
							return
						end
						weld.Enabled = false
						skin.Size = Vector3.new(size0.X, size0.Y * k, size0.Z)
						skin.CFrame = d.CFrame * CFrame.new(off0.X, off0.Y * k, off0.Z) * off0.Rotation
						weld.Enabled = true
					end)
					skin.Destroying:Once(function()
						grow:Disconnect()
					end)
				end
				-- (A limb recoloured later, a frozen one, keeps its skin the same colour.)
				local recolour = d:GetPropertyChangedSignal("Color"):Connect(function()
					skin.Color = shade(d.Color, tint[d.Name])
				end)
				skin.Destroying:Once(function()
					recolour:Disconnect() -- (stripped and dressed again: no pile of old connections)
				end)
			end
		end
	end
	-- V7-4 (the owner: "every ragdoll must look better, details and all"): the white mannequin gets
	-- crash-test details: dark joint rings at the elbows, knees and ankles,
	-- and the yellow and black test targets on both sides of the head and on
	-- the chest. All of it welded to the limbs on this screen only (no network, no physics).
	if DummySkins.DETAILS and not BLOCKY then
		local DARK = Color3.fromRGB(56, 60, 68)
		local function ring(limbName: string, top: boolean, thick: number, grow: number)
			local limb = model:FindFirstChild(limbName)
			if not limb or not limb:IsA("BasePart") then
				return
			end
			local d = math.min(limb.Size.X, limb.Size.Z) * grow
			local r = Instance.new("Part")
			r.Name = "JointRing"
			local at = limb.CFrame * CFrame.new(0, (if top then 1 else -1) * (limb.Size.Y / 2 - thick / 2), 0)
			if limbName == "LowerTorso" then
				-- (The belt follows the waist's own shape: a band, not a round disc on an oval waist.)
				r.Size = Vector3.new(limb.Size.X * grow, thick, limb.Size.Z * grow)
				r.CFrame = at
			else
				r.Shape = Enum.PartType.Cylinder
				r.Size = Vector3.new(thick, d, d)
				r.CFrame = at * CFrame.Angles(0, 0, math.rad(90))
			end
			r.Color = DARK
			r.Material = DummySkins.MATERIAL
			r.Reflectance = if TONE then 0 else 0.06
			r.CanCollide, r.CanQuery, r.CanTouch, r.Massless, r.Anchored = false, false, false, true, false
			r.CastShadow = false
			local w = Instance.new("WeldConstraint")
			w.Part0 = limb
			w.Part1 = r
			w.Parent = r
			r.Parent = folder
		end
		-- (V9-NOW 8, owner 21 Nov 2026: "a black thing through the arms": the rings are sized on the hidden limb
		-- blocks, wider than the sculpted grey skin, so at the elbow they stuck out as a dark bar. The grey matte
		-- dummies (DUMMY_TONE) wear none; the old white mannequins keep them.)
		for _, side in if TONE then {} else { "Left", "Right" } do
			ring(side .. "LowerArm", true, 0.14, 1.16) -- elbow
			ring(side .. "LowerLeg", true, 0.16, 1.14) -- knee
			ring(side .. "Foot", true, 0.12, 1.12) -- ankle
		end
		-- (No belt: the waist block is wider than the sculpted waist, so any belt stuck out like a tray.)
		-- The test targets: thin plates with the target picture.
		local function mark(limbName: string, offset: CFrame, size: number)
			if true then
				return -- (V10, owner: "remove the yellow and black logo on the ragdolls")
			end
			local limb = model:FindFirstChild(limbName)
			if not limb or not limb:IsA("BasePart") then
				return
			end
			local p = Instance.new("Part")
			p.Name = "TestMark"
			p.Size = Vector3.new(size, size, 0.04)
			p.Transparency = 1
			p.CFrame = limb.CFrame * offset
			p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.Anchored = false, false, false, true, false
			local decal = Instance.new("Decal")
			decal.Texture = DummySkins.TARGET
			decal.Face = Enum.NormalId.Front
			decal.Parent = p
			local w = Instance.new("WeldConstraint")
			w.Part0 = limb
			w.Part1 = p
			w.Parent = p
			p.Parent = folder
		end
		local head = model:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			-- (V10, owner: "the yellow-black logo hangs a little off the body, shots do not show through it": on the
			-- round head, inside its box, and just behind the bullet holes, BulletHoles.SKIN_FIT 0.86.)
			local hx = head.Size.X / 2 * 0.8
			mark("Head", CFrame.new(-hx, 0.05, 0) * CFrame.Angles(0, math.rad(90), 0), math.min(head.Size.Y, head.Size.Z) * 0.62)
			mark("Head", CFrame.new(hx, 0.05, 0) * CFrame.Angles(0, math.rad(-90), 0), math.min(head.Size.Y, head.Size.Z) * 0.62)
		end
		local chest = model:FindFirstChild("UpperTorso")
		if chest and chest:IsA("BasePart") then
			mark("UpperTorso", CFrame.new(chest.Size.X * 0.22, chest.Size.Y * 0.12, -(chest.Size.Z / 2 * 0.8)), chest.Size.Y * 0.32) -- (V10: on the chest, behind the holes)
		end
	end
	-- (HEAD_OVAL, RUN item 2 per-point rounds 1-3: both reviewers every round: "the head is a rounded cube; theirs a soft oval".
	-- A head skin from our Blender mesh (art/models/head_oval, asset 90529597983824, ReplicatedStorage.HeadOval) is welded over
	-- the head; the engine head goes see-through and keeps its face (the SurfaceGui still draws).)
	if LEADER and (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any).HEAD_OVAL then
		local tpl = ReplicatedStorage:FindFirstChild("HeadOval")
		local mesh = if tpl then tpl:FindFirstChildWhichIsA("MeshPart", true) else nil
		local hd = model:FindFirstChild("Head")
		if mesh and hd and hd:IsA("BasePart") then
			local hs = mesh:Clone()
			hs:ClearAllChildren()
			hs.Name = "HeadSkin"
			hs.Size = Vector3.new(hd.Size.X, hd.Size.Y, hd.Size.Z * 0.96)
			hs.CFrame = hd.CFrame * CFrame.Angles(0, math.pi, 0)
			hs.Anchored = false
			hs.CanCollide = false
			hs.CanQuery = false
			hs.CanTouch = false
			hs.Massless = true
			hs.CastShadow = true
			hs.Color = hd.Color
			hs.Material = hd.Material
			hs.Reflectance = hd.Reflectance
			local w = Instance.new("WeldConstraint")
			w.Part0 = hd
			w.Part1 = hs
			w.Parent = hs
			hs.Parent = folder
			hd.Transparency = 1
		end
	end
	folder.Parent = model
	local hadHoles: { [string]: boolean } = {}
	local xrays: { [string]: { from: number, till: number, n: number? } } = {}
	local firstLook = true
	local showHurt: () -> ()
	function showHurt()
		if folder.Parent ~= model then
			return
		end
		-- (23 Nov 2026, owner: the purple stays until it is awake again, also while it lies dead and comes round.)
		local vital = model:GetAttribute("Vital")
		if (vital == "Dead" or vital == "Unconscious") and (model:GetAttribute("Wounds") or "") == "" then
			return
		end
		local wrap: { [string]: string }
		local shots: { [string]: number }
		tint, wrap, shots = hurtOf(model)
		-- (24 Nov 2026, first aid: a place that is well again has no holes either.)
		local body = false
		for _, w in Anatomy.parseWounds(model:GetAttribute("Wounds")) do
			local side, rest = string.match(w.zone.id, "^(%u%l+)(%u.*)$")
			body = body or not ((side == "Left" or side == "Right") and rest ~= nil and BRUISE_AT[rest] ~= nil)
		end
		for _, d in model:GetChildren() do
			if d:IsA("BasePart") then
				local limb = skins[d] ~= nil and d.Name ~= "UpperTorso" and d.Name ~= "LowerTorso"
				local hurt = if limb then (shots[d.Name] or 0) > 0 else body
				if hadHoles[d.Name] and not hurt and vital == "Alive" then
					for _, hole in d:GetChildren() do
						if hole.Name == "BulletHole" then
							hole:Destroy()
						end
					end
				end
				hadHoles[d.Name] = hurt
			end
		end
		if BRUISE_PATCH and model:GetAttribute("BodyV6") == true then
			pcall(bruisePatches, model, tint)
		end
		for _, d in model:GetChildren() do
			local skin = if d:IsA("BasePart") then skins[d] else nil
			if skin and d:IsA("BasePart") then
				if STEPS and skin:GetAttribute("Xray") == nil then
					local want = shade(d.Color, tint[d.Name])
					if (want.R - skin.Color.R) ^ 2 + (want.G - skin.Color.G) ^ 2 + (want.B - skin.Color.B) ^ 2 > 0.0004 then
						game:GetService("TweenService"):Create(skin, TweenInfo.new(STEP_FADE, Enum.EasingStyle.Quad), { Color = want }):Play()
					end
				else
					skin.Color = shade(d.Color, tint[d.Name])
				end
				local n = shots[d.Name] or 0
				-- (B6 wet limbs, GORE_LEVEL mild_heavy: a block with 3+ shots shines wet; a heal brings it back)
				if BLOCKY and WET then
					skin.Reflectance = if n >= 3 then 0.18 else d.Reflectance
				end
				if (d.Name == "UpperTorso" or d.Name == "LowerTorso") and (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")) :: any).XRAY_TORSO then
					-- (F59: the torso's wounds are not counted per piece: its bullet holes are)
					n = 0
					for _, h in d:GetChildren() do
						if h.Name == "BulletHole" then
							n += 1
						end
					end
				end
				-- (24 Nov 2026, owner: after three hits the x-ray shows for 3 s and goes again, until three more hits.)
				local x = xrays[d.Name]
				if not x then
					x = { from = if firstLook then n else 0, till = 0 }
					xrays[d.Name] = x
				end
				x.from = math.min(x.from, n) -- (it was helped: counted anew)
				-- (owner's test, 27 Nov: "3 hits IN A ROW on one limb": a new hit here starts every other limb's count over,
				-- unless it is showing right now)
				local prev = x.n or n
				x.n = n
				if n > prev then
					if x.till > 0 and XRAY_SOFT_BREAK then
						x.till = os.clock() + (if XCfg.XRAY_ON_HEAVY then HEAVY_TIME else XRAY_TIME) -- (XRAY_SHATTER: each new hit on a showing limb keeps it showing)
					end
					for other, ox in xrays do
						if other ~= d.Name and ox.till == 0 then
							ox.from = ox.n or ox.from
						end
					end
				end
				-- (XRAY_ON_HEAVY, owner 29 Nov: "heavy damage shows the X-ray on that limb for 2 s by itself, not 3 shots"): a
				-- heavy round (hole Scale >= HEAVY_SCALE: the magnums, shotguns, rifles and up) or the limb's bone breaking (its
				-- stage reaching 3) opens it for HEAVY_TIME; a lighter round keeps an open one open.
				local heavy = false
				if XCfg.XRAY_ON_HEAVY then
					local st = tonumber(string.match(tostring(model:GetAttribute("BoneStages") or ""), d.Name .. ":(%d)")) or 0
					if st >= 3 and (x.st or 0) < 3 then
						heavy = true
					end
					x.st = st
					if n > prev then
						local newest: Instance? = nil
						for _, h in d:GetChildren() do
							if h.Name == "BulletHole" then
								newest = h
							end
						end
						local sc = newest and newest:GetAttribute("Scale")
						heavy = heavy or (type(sc) == "number" and sc >= HEAVY_SCALE)
					end
				end
				if x.till == 0 and (if XCfg.XRAY_ON_HEAVY then heavy else n - x.from >= XRAY_SHOTS) then
					x.till = os.clock() + (if XCfg.XRAY_ON_HEAVY then HEAVY_TIME else XRAY_TIME)
					local name = d.Name
					local function endLater(wait: number)
						task.delay(wait, function()
							if x.till > 0 and os.clock() < x.till - 0.05 then
								endLater(x.till - os.clock()) -- (XRAY_SHATTER: a later hit kept it on)
								return
							end
							-- (owner's test, 27 Nov: the 3 s end for every limb, the torso too: the count starts again from
							-- the limb's latest count, so it needs 3 NEW hits; the old wound match never matched the torso and
							-- left its X-ray on for good)
							x.from, x.till = x.n or 0, 0
							showHurt()
						end)
					end
					endLater(if XCfg.XRAY_ON_HEAVY then HEAVY_TIME else XRAY_TIME)
					local _ = name
				end
				local clear = (x.till > 0 and n > 0) or xrayAll[model] == true
				skin.Transparency = if clear then XRAY_CLEAR else 0
				if clear then
					skin.Color = skin.Color:Lerp(XRAY_TINT, XRAY_BLUE)
				end
				local was = skin:GetAttribute("Xray")
				local now = if clear then math.min(n, 14) else nil
				-- (The holes on the skin fade, however many, so the bone stays in sight.)
				if clear then
					task.delay(0.2, function()
						if x.till == 0 and xrayAll[model] ~= true then
							return
						end
						for _, hole in d:GetChildren() do
							if hole.Name == "BulletHole" then
								local art = hole:FindFirstChildOfClass("Decal")
								if art and art:GetAttribute("XrayWas") == nil then
									art:SetAttribute("XrayWas", art.Transparency)
									art.Transparency = 1 -- (A1, owner 29 Nov: a faint sticker read as a black box in X-ray; gone while the limb is in X-ray)
								end
							end
						end
					end)
				end
				if was ~= nil and now == nil then
					for _, hole in d:GetChildren() do
						local art = if hole.Name == "BulletHole" then hole:FindFirstChildOfClass("Decal") else nil
						local old = art and art:GetAttribute("XrayWas")
						if art and type(old) == "number" then
							art.Transparency = old
							art:SetAttribute("XrayWas", nil)
						end
					end
				end
				if was ~= now then
					skin:SetAttribute("Xray", now)
					local limb, key = d, string.gsub(string.gsub(d.Name, "^Left", ""), "^Right", "")
					-- (A moment later: the round's own hole is there by then.)
					task.delay(if clear then 0.15 + nextBuildDelay() else 0, function()
						if folder.Parent ~= model or skin:GetAttribute("Xray") ~= now then
							return
						end
						for _, b in folder:GetChildren() do
							if (b.Name == "XrayBone" or b.Name == "XrayLimb") and b:GetAttribute("Of") == limb.Name then
								b:Destroy()
							end
						end
						if clear then
							xrayBone(limb, skin, folder, key, n)
							if XRAY_CRACK_FX and XRAY_SOFT_BREAK and type(was) == "number" and type(now) == "number" and now > was then
								pcall(crackFx, limb, n) -- (a new hit on a showing limb: crack and dust)
							end
							if not xraySeenSent and not xrayAll[model] then
								xraySeenSent = true
								pcall(function()
									local r = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
									local e = r and r:FindFirstChild("Session")
									if e and e:IsA("RemoteEvent") then
										e:FireServer("Xray", "streak")
									end
								end)
							end
							if not xrayAll[model] and model:GetAttribute("BodyV6") == true then
								limbGlow(limb, folder) -- (A2: this limb only, through the solid body)
							end
						end
					end)
				end
			end
		end
		firstLook = false
		local sign = ""
		local names = { "LeftLowerArm", "RightLowerArm", "LeftLowerLeg", "RightLowerLeg", "Head" }
		if STEPS then
			names = {}
			for name in wrap do
				table.insert(names, name)
			end
			table.sort(names)
		end
		for _, name in names do
			if wrap[name] then
				sign ..= name .. (if INJURY_V2 then tostring(wrap[name]) else "")
			end
		end
		if folder:GetAttribute("Wraps") == sign then
			return
		end
		folder:SetAttribute("Wraps", sign)
		for _, b in folder:GetChildren() do
			if b.Name == "Bandage" then
				b:Destroy()
			end
		end
		for name, how in wrap do
			local limb = model:FindFirstChild(name)
			if limb and limb:IsA("BasePart") then
				if STEPS and how == "P" then
					plaster(skins[limb] or limb, folder)
				else
					bandage(skins[limb] or limb, folder, if STEPS then 2 elseif INJURY_V2 then tonumber(how) else nil)
				end
			end
		end
	end
	refreshers[model] = showHurt
	-- (D12: a bone's stage rose: the X-ray bones are drawn again with the new crack, and the bone flashes white)
	local lastStages = tostring(model:GetAttribute("BoneStages") or "")
	model:GetAttributeChangedSignal("BoneStages"):Connect(function()
		local now = tostring(model:GetAttribute("BoneStages") or "")
		local risen: { [string]: boolean } = {}
		for name, s in string.gmatch(now, "(%w+):(%d)") do
			local before = tonumber(string.match(lastStages, name .. ":(%d)")) or 0
			if (tonumber(s) or 0) > before then
				risen[name] = true
			end
		end
		lastStages = now
		local skins = model:FindFirstChild("Skins")
		if not skins then
			return
		end
		for _, s in skins:GetDescendants() do
			if s:GetAttribute("Xray") ~= nil and risen[s.Name] then -- (B lag: only the limb whose bone cracked is drawn again, not all of them)
				s:SetAttribute("Xray", nil)
			end
		end
		showHurt()
		task.delay(0.3, function()
			local lit: { [BasePart]: Color3 } = {}
			for _, b in skins:GetDescendants() do
				if b:IsA("BasePart") and b.Name == "XrayBone" and risen[tostring(b:GetAttribute("Of"))] then
					lit[b] = b.Color
					b.Color = Color3.new(1, 1, 1)
				end
			end
			task.delay(0.18, function()
				for b, c in lit do
					if b.Parent then
						b.Color = c
					end
				end
			end)
		end)
	end)
	model:GetAttributeChangedSignal("Wounds"):Connect(showHurt)
	model:GetAttributeChangedSignal("Vital"):Connect(showHurt)
	-- (F59: a hole landing on or leaving the torso redraws its X-ray)
	for _, name in { "UpperTorso", "LowerTorso" } do
		local t = model:FindFirstChild(name)
		if t then
			local function changed(c: Instance)
				if c.Name == "BulletHole" then
					task.delay(0.05, showHurt)
				end
			end
			t.ChildAdded:Connect(changed)
			t.ChildRemoved:Connect(changed)
		end
	end
	showHurt()
	-- (V6-5: a body inside a lab creature (the plant, the egg, the washer, the vacuum) is hidden on
	-- every screen through its skins too: the server sets MachineHidden on the model.)
	local function machineHide()
		local hidden = model:GetAttribute("MachineHidden") == true
		for _, s in folder:GetChildren() do
			if s:IsA("BasePart") then
				s.LocalTransparencyModifier = if hidden then 1 else 0
			end
			-- (0.37.19, owner: "the yellow and black marks on the head come up before the ragdoll": the crash-test
			-- marks are decals on see-through parts, which the modifier does not hide; they go with the body.)
			for _, d in s:GetDescendants() do
				if d:IsA("Decal") then
					d.Transparency = if hidden then 1 else 0
				end
			end
		end
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and not skins[d] and not d:IsDescendantOf(folder) and d.Name ~= "HumanoidRootPart" then
				d.LocalTransparencyModifier = if hidden then 1 else 0
			end
			-- (0.37.6, owner: "the face goes up before the ragdoll": the face is a SurfaceGui, which the modifier
			-- does not hide; it goes with the body.)
			if d:IsA("SurfaceGui") then
				d.Enabled = not hidden
			end
		end
	end
	model:GetAttributeChangedSignal("MachineHidden"):Connect(machineHide)
	if model:GetAttribute("MachineHidden") == true then
		machineHide() -- (dressed while already inside a machine: hidden at once)
	end
	-- (A body that goes for good takes its entries with it: the table never keeps dead limbs.)
	model.Destroying:Once(function()
		for _, d in model:GetChildren() do
			if d:IsA("BasePart") then
				skins[d] = nil
			end
		end
	end)
end

local followed: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function follow(model: Instance)
	-- (Once each: a lab hidden and shown again brings its dummies back through ChildAdded.)
	if not model:IsA("Model") or followed[model] then
		return
	end
	followed[model] = true
	local function update()
		if model:GetAttribute("Mannequin") == true then
			dress(model)
		else
			strip(model)
		end
	end
	model:GetAttributeChangedSignal("Mannequin"):Connect(update)
	-- (The limbs arrive with the model; a beat later is enough for all of them.)
	task.defer(update)
end

-- The X-RAY toggle: on = the nearest bodies in X-ray (looked at again every second), off = back to normal.
local xrayOn = false
-- (v6 FIT PASS B, owner 27 Nov late: "samme knogler som de andre ... alle lem": the head has no skin piece, so it had no
-- bone in X-ray. With the X-RAY toggle on, each X-rayed body now shows a SKULL inside its (glass) head: the cranium, the
-- two eye sockets, the cheekbones, the jaw and a row of teeth, welded to the Head part, gone when the toggle is off.)
local function skull(model: Model, show: boolean)
	local old = model:FindFirstChild("XraySkull")
	if not show then
		if old then
			old:Destroy()
		end
		return
	end
	local head = model:FindFirstChild("Head")
	if old or not (head and head:IsA("BasePart")) or model:GetAttribute("BodyV6") == true then
		return -- (a v6 body: SmoothBody's round head carries its own skull already)
	end
	local holder = Instance.new("Model")
	holder.Name = "XraySkull"
	holder:SetAttribute("Worn", true)
	local r = if model:GetAttribute("BodyV6") == true then 1.7 * 0.5 else math.min(head.Size.X, head.Size.Y, head.Size.Z) * 0.5
	local function bit(size: Vector3, at: CFrame, colour: Color3, ball: boolean)
		local p = Instance.new("Part")
		p.Name = "XrayBone"
		p:SetAttribute("Of", "Head")
		p.Shape = if ball then Enum.PartType.Ball else Enum.PartType.Block
		p.Size = size
		p.Color = colour
		p.Material = Enum.Material.SmoothPlastic
		p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.Anchored, p.CastShadow = false, false, false, true, false, false
		if not ball then
			local m = Instance.new("SpecialMesh")
			m.MeshType = Enum.MeshType.Sphere
			m.Parent = p
		end
		p.CFrame = head.CFrame * at
		local w = Instance.new("WeldConstraint")
		w.Part0 = head
		w.Part1 = p
		w.Parent = p
		p.Parent = holder
	end
	-- (the face is -Z)
	bit(Vector3.new(r * 1.5, r * 1.45, r * 1.6), CFrame.new(0, r * 0.12, r * 0.05), BONE, false) -- (the cranium)
	for side = -1, 1, 2 do
		bit(Vector3.new(r * 0.4, r * 0.4, r * 0.4), CFrame.new(side * r * 0.3, r * 0.05, -r * 0.62), MARROW, true) -- (an eye socket)
		bit(Vector3.new(r * 0.32, r * 0.22, r * 0.4), CFrame.new(side * r * 0.5, -r * 0.2, -r * 0.48), BONE_END, false) -- (a cheekbone)
	end
	bit(Vector3.new(r * 0.16, r * 0.24, r * 0.2), CFrame.new(0, -r * 0.18, -r * 0.7), MARROW, false) -- (the nose hole)
	bit(Vector3.new(r * 0.95, r * 0.36, r * 0.9), CFrame.new(0, -r * 0.62, -r * 0.2), BONE_END, false) -- (the jaw)
	for k = -2, 2 do
		bit(Vector3.new(r * 0.12, r * 0.14, r * 0.1), CFrame.new(k * r * 0.14, -r * 0.44, -r * 0.64 + math.abs(k) * r * 0.04), Color3.fromRGB(236, 230, 214), false) -- (the teeth)
	end
	holder.Parent = model
end

function DummySkins.setXray(on: boolean)
	if on == xrayOn then
		return
	end
	xrayOn = on
	if not on then
		for model in xrayAll do
			xrayAll[model] = nil
			pcall(skull, model, false)
			local fn = refreshers[model]
			if fn and model.Parent then
				pcall(fn)
			end
		end
		return
	end
	task.spawn(function()
		while xrayOn do
			local camera = Workspace.CurrentCamera
			local eye = if camera then camera.CFrame.Position else Vector3.zero
			local list: { { model: Model, d: number } } = {}
			for model in refreshers do
				local pelvis = model.Parent and model:FindFirstChild("LowerTorso")
				if pelvis and pelvis:IsA("BasePart") then
					local d = (pelvis.Position - eye).Magnitude
					if d <= XRAY_ALL_REACH then
						table.insert(list, { model = model, d = d })
					end
				end
			end
			table.sort(list, function(a, b)
				return a.d < b.d
			end)
			local want: { [Model]: boolean } = {}
			for i = 1, math.min(#list, XRAY_ALL_MAX) do
				want[list[i].model] = true
			end
			-- (XRAY_LITE, the toggle's spike: every body's refresh (wounds, tint, wraps, the glass) ran in ONE frame for up
			-- to 16 bodies; now two bodies a frame, from a copy of the list)
			local todo: { { any } } = {}
			for model, fn in refreshers do
				table.insert(todo, { model, fn })
			end
			local done = 0
			for _, pair in todo do
				local model, fn = pair[1], pair[2]
				local should = want[model] == true
				if (xrayAll[model] == true) ~= should and refreshers[model] == fn then
					xrayAll[model] = if should then true else nil
					pcall(skull, model, should)
					if model.Parent then
						pcall(fn)
					end
					done += 1
					if XRAY_LITE and done % 2 == 0 then
						task.wait()
					end
				end
			end
			task.wait(1)
		end
	end)
end
-- (RUN item 3, SCAN_V2: the scan shows ONLY the picked body in X-ray; nil gives every body its normal look back.)
function DummySkins.xrayOnly(target: Model?)
	for model in xrayAll do
		if model ~= target then
			xrayAll[model] = nil
			pcall(skull, model, false)
			local fn = refreshers[model]
			if fn and model.Parent then
				pcall(fn)
			end
		end
	end
	if target and not xrayAll[target] then
		local fn = refreshers[target]
		if fn then
			xrayAll[target] = true
			pcall(skull, target, true)
			pcall(fn)
		end
	end
end
function DummySkins.xrayIsOn(): boolean
	return xrayOn
end

function DummySkins.start()
	-- (RUN item 2 BODY_LEADER, measured 29 Nov: with EnvironmentDiffuseScale 1 the sky lit every side, so our shadow side
	-- read 210-229 against the leader's 172-183 and the body looked flat and bluish; at 0.25 it went too dark (133-176).
	-- 0.6 gives the leader's lit/shadow split. Every zone and tween is held to it.)
	if LEADER then
		local Lighting = game:GetService("Lighting")
		local function cap()
			if Lighting.EnvironmentDiffuseScale > 0.8 then -- (INBOX 1 (b) by pixels: at 0.6 the lit side passed (-10/-5/-2) but the shadow side was 12-17 dark; 0.8 lifts the shadow side) (round 4: 0.6 still left the undersides near the lit side; reviewers 3 rounds "flat")
				Lighting.EnvironmentDiffuseScale = 0.8
			end
		end
		-- (round 5, a new way after 3 colour rounds: the shadow side is lit by OutdoorAmbient (128 grey in the lab); held
		-- at 96 so the unlit sides of a near-white body go grey like the leader's while the lit side stays bright)
		local function dim()
			local o = Lighting.OutdoorAmbient
			if false and o.R > 0.377 then -- (INBOX 1 (b), measured by pixels 29 Nov: our body read 137-176 vs the leader's 176-217: 40-50 too dark and blue; this dim is OFF)
				local k = 0.376 / o.R
				Lighting.OutdoorAmbient = Color3.new(o.R * k, o.G * k, o.B * k)
			end
		end
		cap()
		dim()
		Lighting:GetPropertyChangedSignal("EnvironmentDiffuseScale"):Connect(cap)
		Lighting:GetPropertyChangedSignal("OutdoorAmbient"):Connect(dim)
	end
	-- (00a BLOCKY_OUTLINE, the blind reviewers' cause named in all 4 rounds: the light body melts into the near-white
	-- floors. The nearest bodies get a thin dark outline (a Highlight, outline only, hidden behind walls); Highlights
	-- are capped per screen, so at most 6 on a phone and 10 on a PC, moved to the nearest every 0.5 s.)
	-- (BODY_LEADER: the leader's bodies have no outline; it is replaced.)
	if BLOCKY and not LEADER and (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any).BLOCKY_OUTLINE then
		task.spawn(function()
			local UIS = game:GetService("UserInputService")
			local cap = if UIS.TouchEnabled and not UIS.KeyboardEnabled then 6 else 10
			local lines: { [Model]: Highlight } = {}
			while true do
				task.wait(0.5)
				local camera = Workspace.CurrentCamera
				local dummies = Workspace:FindFirstChild("Dummies")
				if camera and dummies then
					local eye = camera.CFrame.Position
					local list = {}
					for _, m in dummies:GetChildren() do
						local pe = m:IsA("Model") and m:GetAttribute("Mannequin") == true and m:FindFirstChild("LowerTorso")
						if pe and pe:IsA("BasePart") then
							local d = (pe.Position - eye).Magnitude
							if d < 120 then
								table.insert(list, { m = m, d = d })
							end
						end
					end
					table.sort(list, function(a, b)
						return a.d < b.d
					end)
					local want: { [Model]: boolean } = {}
					for i = 1, math.min(cap, #list) do
						want[list[i].m] = true
					end
					for m, h in lines do
						if not want[m] or not m.Parent then
							h:Destroy()
							lines[m] = nil
						end
					end
					for m in want do
						if not lines[m] then
							local h = Instance.new("Highlight")
							h.Name = "BlockyOutline"
							h.FillTransparency = 1
							h.OutlineColor = Color3.fromRGB(38, 34, 58)
							h.OutlineTransparency = 0.15
							h.DepthMode = Enum.HighlightDepthMode.Occluded
							h.Adornee = m
							h.Parent = m
							lines[m] = h
						end
					end
				end
			end
		end)
	end
	if INJURY_HEAL then
		-- (row 6: the bruises heal with time, so each body's look is checked again every 15 s; nothing is redrawn
		-- unless its stage changed)
		task.spawn(function()
			while true do
				task.wait(15)
				for model, fn in refreshers do
					if model.Parent and model:GetAttribute("Wounds") ~= nil and model:GetAttribute("Wounds") ~= "" then
						pcall(fn)
					end
				end
			end
		end)
	end
	template = ReplicatedStorage:FindFirstChild("DummySkin2")
	shaped = template ~= nil
	if not template then
		template = ReplicatedStorage:WaitForChild("DummySkin", 15)
	end
	if not template then
		return -- (no template in the place: the block bodies stay as they are)
	end
	local function watch(folder: Instance)
		folder.ChildAdded:Connect(follow)
		for _, m in folder:GetChildren() do
			follow(m)
		end
	end
	local dummies = Workspace:FindFirstChild("Dummies")
	if dummies then
		watch(dummies)
	end
	Workspace.ChildAdded:Connect(function(child)
		if child.Name == "Dummies" then
			watch(child)
		end
	end)
end

return DummySkins
