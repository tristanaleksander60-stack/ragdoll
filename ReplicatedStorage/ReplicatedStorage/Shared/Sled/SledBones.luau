--!strict
-- The virtual skeleton of Ragdoll Sled Crash (owner spec 2): a list of bones per body part. Nothing is simulated: the
-- server picks which bones break from the hit's size and the part that took it, and only the server ever does.
-- Bone ids are "<Part>/<n>" so the album can save them short. R6 bodies map onto the R15 names (PART_OF).

local SledBones = {}

export type Part = { id: string, label: string, bones: { string } }

SledBones.PARTS = table.freeze({
	{ id = "Head", label = "Head", bones = { "Skull", "Jaw", "Nose bone", "Left cheekbone", "Right cheekbone" } },
	{ id = "UpperTorso", label = "Chest", bones = { "Sternum", "Left collarbone", "Right collarbone", "Upper left ribs", "Upper right ribs", "Left shoulder blade", "Right shoulder blade", "Upper spine" } },
	{ id = "LowerTorso", label = "Hips", bones = { "Pelvis", "Lower spine", "Tailbone", "Lower left ribs", "Lower right ribs" } },
	{ id = "LeftUpperArm", label = "Left upper arm", bones = { "Left humerus", "Left shoulder socket" } },
	{ id = "LeftLowerArm", label = "Left forearm", bones = { "Left radius", "Left ulna" } },
	{ id = "LeftHand", label = "Left hand", bones = { "Left wrist", "Left palm", "Left fingers", "Left thumb" } },
	{ id = "RightUpperArm", label = "Right upper arm", bones = { "Right humerus", "Right shoulder socket" } },
	{ id = "RightLowerArm", label = "Right forearm", bones = { "Right radius", "Right ulna" } },
	{ id = "RightHand", label = "Right hand", bones = { "Right wrist", "Right palm", "Right fingers", "Right thumb" } },
	{ id = "LeftUpperLeg", label = "Left thigh", bones = { "Left femur", "Left hip socket" } },
	{ id = "LeftLowerLeg", label = "Left shin", bones = { "Left tibia", "Left fibula", "Left kneecap" } },
	{ id = "LeftFoot", label = "Left foot", bones = { "Left ankle", "Left heel", "Left toes", "Left arch" } },
	{ id = "RightUpperLeg", label = "Right thigh", bones = { "Right femur", "Right hip socket" } },
	{ id = "RightLowerLeg", label = "Right shin", bones = { "Right tibia", "Right fibula", "Right kneecap" } },
	{ id = "RightFoot", label = "Right foot", bones = { "Right ankle", "Right heel", "Right toes", "Right arch" } },
} :: { Part })

local byId: { [string]: Part } = {}
local total = 0
for _, p in SledBones.PARTS do
	byId[p.id] = p
	total += #p.bones
end
SledBones.byId = byId
SledBones.TOTAL = total

-- R6 part names onto the R15 part that stands for them (a hit on R6 "Left Arm" counts for the left forearm).
SledBones.PART_OF = table.freeze({
	Torso = "UpperTorso",
	["Left Arm"] = "LeftLowerArm",
	["Right Arm"] = "RightLowerArm",
	["Left Leg"] = "LeftLowerLeg",
	["Right Leg"] = "RightLowerLeg",
	HumanoidRootPart = "LowerTorso",
} :: { [string]: string })

function SledBones.partOf(name: string): string?
	if byId[name] then
		return name
	end
	return SledBones.PART_OF[name]
end

function SledBones.boneId(part: string, index: number): string
	return part .. "/" .. index
end

-- "Head/2" -> "Jaw"
function SledBones.label(boneId: string): string
	local part, n = string.match(boneId, "^(%w+)/(%d+)$")
	local p = part and byId[part]
	local name = p and p.bones[tonumber(n) or 0]
	return name or boneId
end

-- How many bones a hit of `dv` breaks once over `threshold` (1 at the threshold, one more per `per`).
function SledBones.countFor(dv: number, threshold: number, per: number): number
	if dv < threshold then
		return 0
	end
	return 1 + math.floor((dv - threshold) / per)
end

-- Picks up to `count` bones of `part` not in `broken` (this ride's set). Returns the new ids in order.
function SledBones.pick(part: string, count: number, broken: { [string]: boolean }, rng: Random): { string }
	local p = byId[part]
	if not p or count <= 0 then
		return {}
	end
	local free = {}
	for i = 1, #p.bones do
		local id = SledBones.boneId(part, i)
		if not broken[id] then
			table.insert(free, id)
		end
	end
	local out = {}
	while #out < count and #free > 0 do
		local id = table.remove(free, rng:NextInteger(1, #free)) :: string
		table.insert(out, id)
	end
	return out
end

-- The parts a crash hits first, by where the hit came from in the sled's own frame (x right, y up, z back).
function SledBones.partsForCrash(localDv: Vector3, rng: Random): { string }
	local ax, ay, az = math.abs(localDv.X), math.abs(localDv.Y), math.abs(localDv.Z)
	if ay >= ax and ay >= az then -- a landing: feet and legs first, the hips take the rest
		return if rng:NextNumber() < 0.5 then { "LeftFoot", "RightLowerLeg", "LowerTorso" } else { "RightFoot", "LeftLowerLeg", "LowerTorso" }
	elseif az >= ax then -- head-on: hands out, then the head
		return if rng:NextNumber() < 0.5 then { "Head", "LeftHand", "RightLowerArm" } else { "Head", "RightHand", "LeftLowerArm" }
	else -- side on
		local side = if localDv.X > 0 then "Left" else "Right"
		return { side .. "UpperArm", "UpperTorso", side .. "UpperLeg" }
	end
end

-- Album: a part is unlocked once every one of its bones was broken at least once.
function SledBones.unlocked(album: { [string]: boolean }, part: string): boolean
	local p = byId[part]
	if not p then
		return false
	end
	for i = 1, #p.bones do
		if not album[SledBones.boneId(part, i)] then
			return false
		end
	end
	return true
end

function SledBones.albumCount(album: { [string]: boolean }): (number, number)
	local bones, parts = 0, 0
	for _, p in SledBones.PARTS do
		local all = true
		for i = 1, #p.bones do
			if album[SledBones.boneId(p.id, i)] then
				bones += 1
			else
				all = false
			end
		end
		if all then
			parts += 1
		end
	end
	return bones, parts
end

return SledBones
