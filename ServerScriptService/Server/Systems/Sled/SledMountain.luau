--!strict
-- The snow mountain of Ragdoll Sled Crash (owner spec 1): a start platform, ~30 sloped segments with three lanes in the
-- middle (left: ice cliffs, middle: ramps, right: the forest with cabins), snowmen everywhere, big drops across the
-- whole course and a finish run-out. Built from parts by the server at boot and again when the UTC day changes
-- (Today's Hill: SledCourse's variant and seed). Everything anchored; only tree trunks, cabins, snowmen, ramps and
-- rocks collide with riders (decoration does not).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sled = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sled")
local SledConfig = require(Sled:WaitForChild("SledConfig"))
local SledCourse = require(Sled:WaitForChild("SledCourse"))

local SledMountain = {}

export type Course = {
	folder: Folder,
	day: number,
	variant: SledCourse.Variant,
	slots: { CFrame }, -- start line places (sled CFrames, facing downhill)
	spawn: CFrame,
	finishZ: number,
	killY: number,
	boardPart: BasePart,
}

local SNOW = Color3.fromRGB(240, 246, 255)
local ICE = Color3.fromRGB(170, 215, 245)
local current: Course? = nil

local function part(parent: Instance, props: { [string]: any }, class: string?): BasePart
	local p = Instance.new((class or "Part") :: any) :: BasePart
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = false
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

-- An upright CFrame on the slope's surface at lane x and `along` studs forward from the segment's middle.
local function onSurface(surface: CFrame, x: number, along: number, yaw: number?): CFrame
	local pos = (surface * CFrame.new(x, 0, -along)).Position
	return CFrame.new(pos) * CFrame.Angles(0, yaw or 0, 0)
end

local function tree(parent: Instance, at: CFrame, rng: Random, xmas: boolean)
	local h = rng:NextNumber(0.8, 1.35)
	local m = Instance.new("Model")
	m.Name = "Tree"
	part(m, { Name = "Trunk", Size = Vector3.new(2.6, 9 * h, 2.6), CFrame = at * CFrame.new(0, 4.5 * h - 1, 0), Material = Enum.Material.Wood, Color = Color3.fromRGB(95, 65, 40) })
	for i, s in { 13, 9.5, 6 } do
		part(m, {
			Name = "Leaves",
			Size = Vector3.new(s * h, 5 * h, s * h),
			CFrame = at * CFrame.new(0, (4 + i * 4.2) * h, 0) * CFrame.Angles(0, math.rad(45 * i), 0),
			Material = Enum.Material.Grass,
			Color = Color3.fromRGB(35, 95, 55),
			CanCollide = false,
			CanQuery = false,
		})
	end
	part(m, { Name = "Snow", Size = Vector3.new(4.5 * h, 1.4, 4.5 * h), CFrame = at * CFrame.new(0, 19.5 * h, 0), Material = Enum.Material.Snow, Color = SNOW, CanCollide = false, CanQuery = false })
	if xmas then
		local colors = { Color3.fromRGB(230, 50, 50), Color3.fromRGB(250, 210, 60), Color3.fromRGB(70, 140, 255) }
		for j = 1, 2 do
			local a = rng:NextNumber(0, math.pi * 2)
			part(m, { Name = "Bauble", Shape = Enum.PartType.Ball, Size = Vector3.one * 1.6, CFrame = at * CFrame.new(math.cos(a) * 4.5 * h, (8 + j * 3.5) * h, math.sin(a) * 4.5 * h), Material = Enum.Material.SmoothPlastic, Color = colors[rng:NextInteger(1, 3)], CanCollide = false, CanQuery = false })
		end
	end
	m.Parent = parent
end

local function snowman(parent: Instance, at: CFrame)
	local m = Instance.new("Model")
	m.Name = "Snowman"
	part(m, { Shape = Enum.PartType.Ball, Size = Vector3.one * 6, CFrame = at * CFrame.new(0, 2.6, 0), Material = Enum.Material.Snow, Color = SNOW })
	part(m, { Shape = Enum.PartType.Ball, Size = Vector3.one * 4.4, CFrame = at * CFrame.new(0, 6.8, 0), Material = Enum.Material.Snow, Color = SNOW })
	part(m, { Shape = Enum.PartType.Ball, Size = Vector3.one * 3.2, CFrame = at * CFrame.new(0, 9.9, 0), Material = Enum.Material.Snow, Color = SNOW })
	part(m, { Name = "Carrot", Size = Vector3.new(0.5, 0.5, 1.8), CFrame = at * CFrame.new(0, 9.9, -2.2), Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(240, 130, 30), CanCollide = false, CanQuery = false })
	part(m, { Name = "Hat", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.2, 2.4, 2.4), CFrame = at * CFrame.new(0, 12.2, 0) * CFrame.Angles(0, 0, math.rad(90)), Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(30, 30, 35), CanCollide = false, CanQuery = false })
	m.Parent = parent
end

local function cabin(parent: Instance, at: CFrame)
	local m = Instance.new("Model")
	m.Name = "Cabin"
	part(m, { Size = Vector3.new(18, 11, 14), CFrame = at * CFrame.new(0, 5, 0), Material = Enum.Material.WoodPlanks, Color = Color3.fromRGB(120, 75, 45) })
	part(m, { Size = Vector3.new(18.5, 5, 7.4), CFrame = at * CFrame.new(0, 13, -3.6), Material = Enum.Material.Snow, Color = SNOW, CanCollide = false }, "WedgePart")
	part(m, { Size = Vector3.new(18.5, 5, 7.4), CFrame = at * CFrame.new(0, 13, 3.6) * CFrame.Angles(0, math.pi, 0), Material = Enum.Material.Snow, Color = SNOW, CanCollide = false }, "WedgePart")
	part(m, { Name = "Door", Size = Vector3.new(4, 7, 0.4), CFrame = at * CFrame.new(0, 3, -7.1), Material = Enum.Material.Wood, Color = Color3.fromRGB(70, 40, 25), CanCollide = false, CanQuery = false })
	local window = part(m, { Name = "Window", Size = Vector3.new(3.5, 3, 0.3), CFrame = at * CFrame.new(5, 6, -7.1), Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(255, 210, 120), CanCollide = false, CanQuery = false })
	local light = Instance.new("SurfaceLight")
	light.Face = Enum.NormalId.Front
	light.Range = 10
	light.Brightness = 0.8
	light.Color = Color3.fromRGB(255, 200, 120)
	light.Parent = window
	m.Parent = parent
end

local function ramp(parent: Instance, surface: CFrame, x: number, along: number, big: boolean)
	local size = if big then Vector3.new(16, 7, 20) else Vector3.new(14, 4.5, 15)
	part(parent, {
		Name = "Ramp",
		Size = size,
		CFrame = surface * CFrame.new(x, size.Y / 2 - 0.3, -along) * CFrame.Angles(0, math.pi, 0),
		Material = Enum.Material.Snow,
		Color = Color3.fromRGB(225, 235, 250),
	}, "WedgePart")
end

local function iceRock(parent: Instance, at: CFrame, rng: Random)
	local s = Vector3.new(rng:NextNumber(8, 16), rng:NextNumber(10, 26), rng:NextNumber(8, 16))
	part(parent, { Name = "IceCliff", Size = s, CFrame = at * CFrame.new(0, s.Y / 2 - 2, 0) * CFrame.Angles(rng:NextNumber(-0.25, 0.25), rng:NextNumber(0, 3), rng:NextNumber(-0.2, 0.2)), Material = Enum.Material.Glacier, Color = ICE, Transparency = 0.05 })
end

local function cane(parent: Instance, at: CFrame)
	for i = 0, 3 do
		part(parent, { Name = "Cane", Size = Vector3.new(1.2, 2.5, 1.2), CFrame = at * CFrame.new(0, 1.25 + i * 2.5, 0), Material = Enum.Material.SmoothPlastic, Color = if i % 2 == 0 then Color3.fromRGB(235, 40, 50) else Color3.new(1, 1, 1), CanCollide = i < 2 })
	end
end

local function sign(parent: Instance, cf: CFrame, size: Vector3, text: string, color: Color3): BasePart
	local board = part(parent, { Name = "Sign", Size = size, CFrame = cf, Material = Enum.Material.SmoothPlastic, Color = color, CanCollide = false })
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.PixelsPerStud = 20
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.Font = Enum.Font.FredokaOne
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextStrokeTransparency = 0.3
		label.Text = text
		label.Parent = gui
		gui.Parent = board
	end
	return board
end

function SledMountain.current(): Course?
	return current
end

function SledMountain.build(day: number?): Course
	local today = day or SledCourse.dayIndex()
	local variant = if SledConfig.DAILY_HILL then SledCourse.variantFor(today) else SledCourse.VARIANTS[1]
	local rng = Random.new(if SledConfig.DAILY_HILL then today else 1)
	local xmas = SledConfig.XMAS
	if current then
		current.folder:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "SledMountain"
	local deco = Instance.new("Folder")
	deco.Name = "Deco"
	deco.Parent = folder

	local O = SledConfig.ORIGIN
	local W = SledConfig.WIDTH
	local L = SledConfig.SEGMENT
	local N = SledConfig.SEGMENTS

	-- Start platform (z -90..0), the spawn, the gate and today's sign.
	part(folder, { Name = "StartDeck", Size = Vector3.new(W + 40, 8, 90), CFrame = CFrame.new(O + Vector3.new(0, -4, -45)), Material = Enum.Material.Snow, Color = SNOW })
	local spawnCF = CFrame.new(O + Vector3.new(0, 3, -70)) * CFrame.Angles(0, math.pi, 0)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "SledSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.CFrame = CFrame.new(O + Vector3.new(0, 0.5, -70))
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Duration = 0
	spawn.Neutral = true
	spawn.Parent = folder
	for _, side in { -1, 1 } do
		part(folder, { Name = "GatePost", Size = Vector3.new(3, 22, 3), CFrame = CFrame.new(O + Vector3.new(side * (W / 2 - 4), 11, 2)), Material = Enum.Material.Wood, Color = Color3.fromRGB(120, 70, 40) })
	end
	sign(folder, CFrame.new(O + Vector3.new(0, 23, 2)), Vector3.new(W - 4, 7, 1), "RAGDOLL SLED CRASH", Color3.fromRGB(200, 40, 50))
	local boardPart = sign(folder, CFrame.new(O + Vector3.new(-W / 2 - 4, 12, -50)) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(36, 22, 1), "", Color3.fromRGB(25, 45, 80))
	for _, g in boardPart:GetChildren() do
		g:Destroy() -- the daily board draws its own SurfaceGui (SledDaily)
	end
	boardPart.Name = "DailyBoard"
	sign(folder, CFrame.new(O + Vector3.new(W / 2 + 4, 10, -50)) * CFrame.Angles(0, math.rad(-90), 0), Vector3.new(30, 8, 1), "TODAY'S HILL: " .. string.upper(variant.name) .. "\n" .. variant.text, Color3.fromRGB(30, 110, 70))

	-- Start slots on the deck: 2 rows of 11, facing downhill (+Z).
	local slots = {}
	for row = 0, 1 do
		for col = -5, 5 do
			table.insert(slots, CFrame.lookAt(O + Vector3.new(col * 12.5, 1.2, -12 - row * 14), O + Vector3.new(col * 12.5, 1.2, 100)))
		end
	end

	-- The course.
	local cliffAt: { [number]: boolean } = {}
	local cliffs = 0
	local tries = 0
	while cliffs < variant.cliffs and tries < 50 do
		tries += 1
		local i = rng:NextInteger(5, N - 4)
		if not cliffAt[i] and not cliffAt[i - 1] and not cliffAt[i + 1] and not cliffAt[i - 2] and not cliffAt[i + 2] then
			cliffAt[i] = true
			cliffs += 1
		end
	end
	local pos = O
	for i = 0, N - 1 do
		local angle
		if cliffAt[i] then
			pos += Vector3.new(0, -26, 0)
			angle = 27
			-- the cliff face under the edge, and flags on the lip
			part(folder, { Name = "CliffFace", Size = Vector3.new(W, 30, 6), CFrame = CFrame.new(pos + Vector3.new(0, 11, -6)), Material = Enum.Material.Slate, Color = Color3.fromRGB(110, 115, 125) })
			for _, x in { -W / 2 + 6, W / 2 - 6 } do
				part(deco, { Name = "Flag", Size = Vector3.new(0.4, 6, 0.4), CFrame = CFrame.new(pos + Vector3.new(x, 29, -4)), Color = Color3.fromRGB(255, 120, 0), CanCollide = false, CanQuery = false })
			end
		elseif i < 2 then
			angle = 11
		elseif cliffAt[i + 1] then
			angle = 9 -- a flatter lip before a drop
		else
			angle = rng:NextNumber(15, 25)
		end
		local drop = L * math.tan(math.rad(angle))
		local finish = pos + Vector3.new(0, -drop, L)
		local mid = (pos + finish) / 2
		local length = (finish - pos).Magnitude
		local surface = CFrame.lookAt(mid, finish)
		local icy = rng:NextNumber() < variant.ice * 0.5
		part(folder, {
			Name = "Slope",
			Size = Vector3.new(W, 10, length + 4),
			CFrame = surface * CFrame.new(0, -5, 0),
			Material = if icy then Enum.Material.Ice else Enum.Material.Snow,
			Color = if icy then ICE else SNOW,
		})
		-- banked side walls keep riders on the hill
		for _, side in { -1, 1 } do
			part(folder, {
				Name = "Bank",
				Size = Vector3.new(8, 22, length + 4),
				CFrame = surface * CFrame.new(side * (W / 2 + 2), 6, 0) * CFrame.Angles(0, 0, math.rad(-side * 30)),
				Material = Enum.Material.Snow,
				Color = SNOW,
			})
		end
		-- lanes in the middle stretch: tree rows at x = +-25 with gaps
		local lanes = i >= 4 and i <= N - 5 and not cliffAt[i]
		if lanes then
			for _, x in { -26, 26 } do
				for a = -L / 2 + 6, L / 2 - 6, 14 do
					if rng:NextNumber() < 0.75 then
						tree(deco, onSurface(surface, x + rng:NextNumber(-2, 2), a), rng, xmas)
					end
				end
			end
		end
		-- left lane: ice cliffs and ice patches
		if rng:NextNumber() < 0.6 then
			part(folder, { Name = "IcePatch", Size = Vector3.new(40, 0.4, length * 0.7), CFrame = surface * CFrame.new(-50, 0.1, 0), Material = Enum.Material.Ice, Color = ICE })
		end
		for _ = 1, 2 do
			iceRock(folder, onSurface(surface, rng:NextNumber(-74, -66), rng:NextNumber(-L / 2, L / 2), 0), rng)
		end
		if i >= 3 and rng:NextNumber() < 0.35 then
			iceRock(folder, onSurface(surface, rng:NextNumber(-58, -42), rng:NextNumber(-L / 3, L / 3), 0), rng)
		end
		-- middle lane: ramps
		local rampChance = 0.45 * variant.ramps
		while i >= 2 and rampChance > 0 and not cliffAt[i + 1] do
			if rng:NextNumber() < rampChance then
				ramp(folder, surface, rng:NextNumber(-12, 12), rng:NextNumber(-L / 3, L / 3), rng:NextNumber() < 0.35)
			end
			rampChance -= 1
		end
		-- right lane: the forest and cabins
		if i >= 2 then
			local trees = math.floor(3 * variant.trees + rng:NextNumber())
			for _ = 1, trees do
				tree(deco, onSurface(surface, rng:NextNumber(32, 70), rng:NextNumber(-L / 2, L / 2)), rng, xmas)
			end
			if rng:NextNumber() < 0.3 then
				cabin(folder, onSurface(surface, rng:NextNumber(45, 60), rng:NextNumber(-L / 3, L / 3), math.rad(rng:NextNumber(-20, 20))))
			end
		end
		-- snowmen anywhere
		local men = math.floor(0.8 * variant.snowmen + rng:NextNumber())
		for _ = 1, men do
			snowman(folder, onSurface(surface, rng:NextNumber(-65, 65), rng:NextNumber(-L / 2, L / 2), rng:NextNumber(0, 6)))
		end
		-- Christmas slalom poles
		if variant.canes or (xmas and rng:NextNumber() < 0.25) then
			cane(folder, onSurface(surface, rng:NextNumber(-20, 20), rng:NextNumber(-L / 3, L / 3)))
		end
		-- the outside of the hill: big trees past the banks
		for _, side in { -1, 1 } do
			if rng:NextNumber() < 0.6 then
				tree(deco, onSurface(surface, side * rng:NextNumber(W / 2 + 14, W / 2 + 40), rng:NextNumber(-L / 2, L / 2)), rng, xmas)
			end
		end
		pos = finish
	end

	-- The finish: an arch, a flat run-out and a soft wall of snow.
	local finishZ = pos.Z
	part(folder, { Name = "RunOut", Size = Vector3.new(W + 40, 10, 240), CFrame = CFrame.new(pos + Vector3.new(0, -5, 120)), Material = Enum.Material.Snow, Color = SNOW })
	part(folder, { Name = "SnowBank", Size = Vector3.new(W + 40, 30, 20), CFrame = CFrame.new(pos + Vector3.new(0, 8, 250)) * CFrame.Angles(math.rad(-35), 0, 0), Material = Enum.Material.Snow, Color = SNOW })
	for _, side in { -1, 1 } do
		part(folder, { Name = "FinishPost", Size = Vector3.new(3, 20, 3), CFrame = CFrame.new(pos + Vector3.new(side * (W / 2 - 4), 10, 6)), Material = Enum.Material.Wood, Color = Color3.fromRGB(40, 40, 45) })
	end
	sign(folder, CFrame.new(pos + Vector3.new(0, 21, 6)), Vector3.new(W - 4, 6, 1), "FINISH", Color3.fromRGB(30, 30, 35))

	-- The mountain's bulk and far peaks (looks only, never touched).
	local top, bottom = O, pos
	local slopeLen = (bottom - top).Magnitude
	part(deco, { Name = "MountainBody", Size = Vector3.new(W * 6, (top.Y - bottom.Y) + 60, (bottom.Z - top.Z) + 200), CFrame = CFrame.new(Vector3.new(O.X, (top.Y + bottom.Y) / 2 - 70, (top.Z + bottom.Z) / 2)) * CFrame.Angles(0, math.pi, 0), Material = Enum.Material.Snow, Color = Color3.fromRGB(225, 235, 248), CanCollide = false, CanQuery = false, CanTouch = false }, "WedgePart")
	for k = 1, 5 do
		local s = rng:NextNumber(500, 900)
		part(deco, { Name = "Peak", Size = Vector3.new(s, s * 1.1, s), CFrame = CFrame.new(O + Vector3.new((if k % 2 == 0 then -1 else 1) * rng:NextNumber(900, 1500), -300, k * slopeLen / 5)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), Material = Enum.Material.Snow, Color = Color3.fromRGB(215, 228, 245), CanCollide = false, CanQuery = false, CanTouch = false }, "WedgePart")
	end

	-- Christmas: a big tree with a star and presents at the start.
	if xmas then
		local at = CFrame.new(O + Vector3.new(W / 2 + 4, 0, -80))
		local m = Instance.new("Model")
		m.Name = "ChristmasTree"
		part(m, { Size = Vector3.new(4, 10, 4), CFrame = at * CFrame.new(0, 5, 0), Material = Enum.Material.Wood, Color = Color3.fromRGB(95, 65, 40) })
		for i, s in { 26, 20, 14, 8 } do
			part(m, { Size = Vector3.new(s, 9, s), CFrame = at * CFrame.new(0, 6 + i * 8, 0) * CFrame.Angles(0, math.rad(45 * i), 0), Material = Enum.Material.Grass, Color = Color3.fromRGB(30, 100, 55), CanCollide = false })
		end
		local star = part(m, { Name = "Star", Shape = Enum.PartType.Ball, Size = Vector3.one * 5, CFrame = at * CFrame.new(0, 45, 0), Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(255, 220, 60), CanCollide = false })
		local light = Instance.new("PointLight")
		light.Range = 30
		light.Brightness = 2
		light.Color = Color3.fromRGB(255, 220, 120)
		light.Parent = star
		local colors = { Color3.fromRGB(220, 40, 50), Color3.fromRGB(40, 150, 80), Color3.fromRGB(60, 110, 230), Color3.fromRGB(240, 200, 50) }
		for p = 1, 8 do
			local a = p / 8 * math.pi * 2
			local s = rng:NextNumber(2.5, 4.5)
			part(m, { Name = "Present", Size = Vector3.new(s, s * 0.8, s), CFrame = at * CFrame.new(math.cos(a) * 14, s * 0.4, math.sin(a) * 14) * CFrame.Angles(0, a, 0), Material = Enum.Material.SmoothPlastic, Color = colors[(p % 4) + 1], CanCollide = false })
		end
		m.Parent = deco
	end

	folder.Parent = workspace
	local course: Course = {
		folder = folder,
		day = today,
		variant = variant,
		slots = slots,
		spawn = spawnCF,
		finishZ = finishZ,
		killY = bottom.Y - 160,
		boardPart = boardPart,
	}
	current = course
	workspace:SetAttribute("SledHill", variant.name)
	workspace:SetAttribute("SledHillText", variant.text)
	return course
end

return SledMountain
