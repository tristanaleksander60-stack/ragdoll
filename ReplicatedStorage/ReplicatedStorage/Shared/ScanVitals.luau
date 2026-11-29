--!strict
-- ScanVitals (RUN item 3, 29 Nov 2026, Config.SCAN_V2): what the scan card shows about one body, like the leader's card:
-- the title and its colour, the grey line, the six vitals (blood, heart, oxygen, pressure, pain, shock), the Injuries
-- list and the What happened log. Pure: it reads only the values it is given (the body's attributes, parsed by Anatomy).

local Anatomy = require(script.Parent:WaitForChild("Anatomy")) :: any

local ScanVitals = {}

ScanVitals.GREEN = Color3.fromRGB(110, 225, 120)
ScanVitals.ORANGE = Color3.fromRGB(255, 170, 60)
ScanVitals.RED = Color3.fromRGB(255, 80, 80)
ScanVitals.GREY = Color3.fromRGB(170, 172, 180)

export type Input = {
	blood: number,
	pulse: number,
	vital: string, -- Alive / Unconscious / Dead
	wounds: { any }, -- Anatomy.parseWounds
	bones: string?, -- the BoneStages attribute ("LeftUpperArm:2;UpperTorso:1")
	severed: string?, -- the Severed attribute ("LeftArm,RightHand")
	mood: string?,
	state: string?, -- RagdollState
	bleeding: boolean?,
	gore: boolean?, -- Config.GORE ~= false
	now: number, -- server time
	diedAt: number?,
	deathCause: string?,
}

export type Line = { text: string, kind: string } -- kind: shot / blow / organ / bone / lost / ok / fall / ko
export type Reading = {
	title: string,
	colour: Color3,
	sub: string,
	blood: number,
	bpm: number,
	oxygen: number,
	pressure: string,
	pain: number,
	shock: string,
	injuries: { Line },
	happened: { Line },
	hurt: { [string]: boolean }, -- R15 part names to tint orange
	broken: { [string]: number }, -- R15 part name -> bone stage 1..4
}

-- The R15 part a wound zone sits in.
local ZONE_PART: { [string]: string } = {
	Brain = "Head", Skull = "Head", Jaw = "Head", Neck = "Head",
	Heart = "UpperTorso", Aorta = "UpperTorso", LeftLung = "UpperTorso", RightLung = "UpperTorso", Spine = "UpperTorso",
	Liver = "LowerTorso", Stomach = "LowerTorso", LeftKidney = "LowerTorso", RightKidney = "LowerTorso", Intestines = "LowerTorso", Pelvis = "LowerTorso",
	Blast = "UpperTorso",
}
function ScanVitals.partOf(zoneId: string): string
	local p = ZONE_PART[zoneId]
	if p then
		return p
	end
	local side = string.match(zoneId, "^(Left)") or string.match(zoneId, "^(Right)")
	if side then
		local rest = string.sub(zoneId, #side + 1)
		local map = { UpperArm = "UpperArm", ArmStump = "UpperArm", Forearm = "LowerArm", Hand = "Hand", Thigh = "UpperLeg", Femoral = "UpperLeg", Shin = "LowerLeg", Foot = "Foot" }
		if map[rest] then
			return side .. map[rest]
		end
	end
	return "UpperTorso"
end

-- A body region in plain words ("the chest", "the left arm").
local REGION: { [string]: string } = {
	Head = "head", UpperTorso = "chest", LowerTorso = "belly",
	LeftUpperArm = "left arm", LeftLowerArm = "left arm", LeftHand = "left hand",
	RightUpperArm = "right arm", RightLowerArm = "right arm", RightHand = "right hand",
	LeftUpperLeg = "left leg", LeftLowerLeg = "left leg", LeftFoot = "left foot",
	RightUpperLeg = "right leg", RightLowerLeg = "right leg", RightFoot = "right foot",
}

-- The bone of an R15 part, as the leader names it.
local BONE: { [string]: string } = {
	Head = "skull", UpperTorso = "ribs", LowerTorso = "pelvis",
	LeftUpperArm = "left upper arm", LeftLowerArm = "left forearm", LeftHand = "left hand",
	RightUpperArm = "right upper arm", RightLowerArm = "right forearm", RightHand = "right hand",
	LeftUpperLeg = "left thigh bone", LeftLowerLeg = "left shin", LeftFoot = "left foot",
	RightUpperLeg = "right thigh bone", RightLowerLeg = "right shin", RightFoot = "right foot",
}
local STAGE = { "Cracked", "Cracked", "Broken", "Shattered" }

-- What a hit organ is called on the card.
local ORGAN: { [string]: string } = {
	Brain = "Brain injury", Heart = "Heart hit", Aorta = "Torn aorta", Neck = "Cut neck artery",
	LeftLung = "Collapsed left lung", RightLung = "Collapsed right lung", Liver = "Bleeding liver",
	Stomach = "Stomach hit", LeftKidney = "Left kidney hit", RightKidney = "Right kidney hit",
	Intestines = "Gut hit", Spine = "Spine hit",
}

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * math.clamp(t, 0, 1)
end

function ScanVitals.read(i: Input): Reading
	local wounds = i.wounds
	local dead = i.vital == "Dead"
	local out = i.vital == "Unconscious"
	local m = Anatomy.monitor(i.blood, i.pulse, i.vital, wounds, Anatomy.stoppedFor(i.diedAt, i.deathCause, i.now))
	-- Bones.
	local broken: { [string]: number } = {}
	if type(i.bones) == "string" and i.bones ~= "" then
		for _, piece in string.split(i.bones, ";") do
			local name, s = string.match(piece, "^(%w+):(%d)$")
			if name and s then
				broken[name] = tonumber(s) :: number
			end
		end
	end
	-- Wounds: counts per zone and part, the lungs.
	local shots, blows = 0, 0
	local perZone: { [string]: number } = {}
	local labelOf: { [string]: string } = {}
	local hurt: { [string]: boolean } = {}
	local lungs = 0
	local seenLung: { [string]: boolean } = {}
	for _, w in wounds do
		local id = w.zone.id
		hurt[ScanVitals.partOf(id)] = true
		perZone[id] = (perZone[id] or 0) + 1
		labelOf[id] = w.zone.label
		if w.blunt then
			blows += 1
		else
			shots += 1
			if (id == "LeftLung" or id == "RightLung") and not seenLung[id] then
				seenLung[id] = true
				lungs += 1
			end
		end
	end
	for part in broken do
		hurt[part] = true
	end
	-- Pain: every wound, newer ones more, and every cracked bone.
	local pain = 0
	for _, w in wounds do
		local age = math.max(0, i.now - w.at)
		local weight = if w.blunt then 9 else 24
		if ZONE_PART[w.zone.id] == "Head" then
			weight += 8
		end
		pain += weight * (if age < 90 then 1 else 0.5)
	end
	for _, s in broken do
		pain += s * 10
	end
	pain = if dead or out then 0 else math.clamp(math.floor(pain + 0.5), 0, 100)
	local blood = math.clamp(math.floor(i.blood + 0.5), 0, 100)
	-- Oxygen: the monitor's, and a collapsed lung takes a lot more (the leader shows 62 % with one).
	local oxygen = if dead then 0 else math.clamp(((m :: any).spo2 or 98) - lungs * 16, 30, 100)
	local bpm = if dead then 0 else math.max(0, math.floor(((m :: any).hr or i.pulse) + (if pain > 40 and not out then (pain - 40) * 0.9 else 0) + 0.5))
	local sys, dia = (m :: any).systolic or 120, (m :: any).diastolic or 80
	if not dead and pain > 30 and blood > 70 then -- (pain raises it while there is blood to push)
		sys += math.floor((pain - 30) * 0.2)
		dia += math.floor((pain - 30) * 0.1)
	end
	local pressure = if dead then "0/0" else string.format("%d/%d", sys, dia)
	local shock = if dead then "None" elseif blood < 55 or sys < 80 then "Severe" elseif blood < 75 or sys < 95 then "Mild" else "None"
	-- The title.
	local injured = #wounds > 0 or blood < 100 or next(broken) ~= nil or (i.severed ~= nil and i.severed ~= "")
	local down = i.state == "Out" or i.state == "Ragdoll" or i.state == "Frozen"
	local title, colour
	if dead then
		title, colour = if i.gore == false then "Knocked out" else "Dead", ScanVitals.RED
	elseif out then
		title, colour = "Knocked out", ScanVitals.RED
	elseif down then
		title, colour = "Down", ScanVitals.RED
	elseif i.mood == "Sit" then
		title, colour = "Sitting", ScanVitals.GREEN
	elseif injured then
		title, colour = "Injured, upright", ScanVitals.ORANGE
	else
		title, colour = "Fine", ScanVitals.GREEN
	end
	-- The grey line: "Losing blood · Resents you".
	local bits = {}
	if dead then
		table.insert(bits, "No pulse")
	elseif out then
		table.insert(bits, "Not responding")
	end
	if not dead and (i.bleeding or (blood < 100 and #wounds > 0 and wounds[#wounds].open)) then
		table.insert(bits, "Losing blood")
	end
	if not dead then
		local moodWord = ({ Angry = "Resents you", Shock = "Scared", Sad = "Upset", Sit = "Resting", Cheer = "Happy", Box = "Wants a fight", Peek = "Curious" } :: any)[i.mood or ""]
		if moodWord then
			table.insert(bits, moodWord)
		elseif #bits == 0 then
			table.insert(bits, if injured then "Hurting" else "Calm")
		end
	end
	local sub = table.concat(bits, " \u{00B7} ")
	-- Injuries.
	local injuries: { Line } = {}
	if shots > 0 then
		local worst, worstN = nil :: string?, 0
		for id, n in perZone do
			if n > worstN and id ~= "Blast" then
				worst, worstN = id, n
			end
		end
		local text = string.format("%d bullet wound%s", shots, if shots == 1 then "" else "s")
		if worst and shots > 1 then
			text ..= ", " .. string.lower(labelOf[worst] or worst) .. " hit hardest"
		end
		table.insert(injuries, { text = text, kind = "shot" })
	end
	if blows > 0 then
		table.insert(injuries, { text = string.format("%d bruise%s", blows, if blows == 1 then "" else "s"), kind = "blow" })
	end
	for id, text in ORGAN do
		if perZone[id] then
			table.insert(injuries, { text = text, kind = "organ" })
		end
	end
	local boneLines = {}
	for part, s in broken do
		if BONE[part] then
			table.insert(boneLines, { text = (STAGE[s] or "Broken") .. " " .. BONE[part], kind = "bone", s = s })
		end
	end
	table.sort(boneLines, function(a: any, b: any)
		return a.s > b.s
	end)
	for _, l in boneLines do
		table.insert(injuries, { text = l.text, kind = l.kind })
	end
	if type(i.severed) == "string" and i.severed ~= "" then
		for _, piece in string.split(i.severed, ",") do
			local limb = Anatomy.cutOf(piece)
			table.insert(injuries, { text = "Lost " .. string.lower(if limb and limb.label then limb.label else piece), kind = "lost" })
		end
	end
	if #injuries == 0 then
		table.insert(injuries, { text = "No injuries", kind = "ok" })
	end
	-- What happened: the hits in order, a run on one region in a few seconds as one line; the newest first.
	local runs: { { region: string, n: number, blunt: boolean, at: number } } = {}
	for _, w in wounds do
		local region = REGION[ScanVitals.partOf(w.zone.id)] or "body"
		local last = runs[#runs]
		if last and last.region == region and last.blunt == (w.blunt == true) and w.at - last.at <= 4 then
			last.n += 1
			last.at = w.at
		else
			table.insert(runs, { region = region, n = 1, blunt = w.blunt == true, at = w.at })
		end
	end
	local happened: { Line } = {}
	if dead or out then
		table.insert(happened, { text = if dead and i.gore ~= false then "Died" else "Knocked out", kind = "ko" })
	end
	for k = #runs, math.max(1, #runs - 5), -1 do
		local r = runs[k]
		local verb = if r.blunt then "Hit" else "Shot"
		local count = if r.n > 1 then string.format(" %dx", r.n) else ""
		local ago = math.max(0, math.floor(i.now - r.at))
		local when = if ago < 60 then string.format("%ds ago", ago) else string.format("%dm ago", math.floor(ago / 60))
		table.insert(happened, { text = string.format("%s%s in the %s \u{00B7} %s", verb, count, r.region, when), kind = if r.blunt then "blow" else "shot" })
	end
	if #happened == 0 then
		table.insert(happened, { text = "Nothing yet", kind = "ok" })
	end
	return {
		title = title,
		colour = colour,
		sub = sub,
		blood = blood,
		bpm = bpm,
		oxygen = oxygen,
		pressure = pressure,
		pain = pain,
		shock = shock,
		injuries = injuries,
		happened = happened,
		hurt = hurt,
		broken = broken,
	}
end

-- The card's size against the distance to the body: 1 at 25+ studs, 0.75 at 6 or less.
function ScanVitals.distanceScale(d: number): number
	return lerp(0.75, 1, (d - 6) / 19)
end

-- The heart trace: the height (0..1) of a bar at `phase` (0..1 through one beat).
function ScanVitals.trace(phase: number): number
	local p = phase % 1
	if p < 0.04 then
		return 0.25 + p / 0.04 * 0.75
	elseif p < 0.08 then
		return 1 - (p - 0.04) / 0.04 * 0.95
	elseif p < 0.12 then
		return 0.05 + (p - 0.08) / 0.04 * 0.2
	elseif p > 0.3 and p < 0.4 then
		return 0.25 + math.sin((p - 0.3) / 0.1 * math.pi) * 0.12
	end
	return 0.25
end

return ScanVitals
