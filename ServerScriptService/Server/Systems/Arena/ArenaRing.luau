--!strict
-- THE BOXING RING (3 Dec, owner: "a boxing ring right here in the middle of the crossing; step up and the server is
-- told a challenger entered the ring; the first who steps up after fights him; the winner gets 2x the money, with a
-- 2x KO MONEY sign; nobody else can get in while the two fight; when they are done they are put a little away from
-- the ring so others can get to it and they cannot spam or block it"; and "you must not be able to do the fights
-- from the other side of the map": you only get in by walking up into it, there is no button or teleport).
--
--   idle  -> a player steps in: the challenger ("wait"), the whole server gets a toast
--   wait  -> another player steps in: the fight ("fight"); both carry `ring` = the fight's id, and ArenaRing.blocks
--            (ArenaMain's extraBlock) lets them hit only each other: nobody outside can hit them, they cannot hit
--            anyone outside, bots never pick them (ArenaBots.validTarget)
--   fight -> the first KO between them: the winner's KO money x RING_MULT (ArenaCombat.koMult), a server toast;
--            "done" until the loser is up (or gone, or RING_OUT_WAIT s), then both go to the ring's exits
--            RING_EXIT studs away (winner north, loser south) and may not step in for RING_COOLDOWN s
--   Anyone else who steps in while it is taken is put back outside the ropes; a fighter who flies out while still
--   on their feet is put back in. RING_TIME s without a KO = a draw. A fighter leaving = the other wins (no bonus).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaCombat = require(script.Parent:WaitForChild("ArenaCombat"))

local ArenaRing = {}

local state = "idle" -- idle | wait | fight | done
local a: any = nil -- the challenger
local b: any = nil -- the one who took the challenge
local fightId = 0
local startedAt = 0
local cool: { [Player]: number } = {}
local centre = Vector3.zero -- the ring floor's top, middle
local ground = 0
local half = 11
local statusLabel: TextLabel? = nil

local GOLD = "FFC83D"
local RED = "FF4B4B"

local function now(): number
	return os.clock()
end

local function alive(f: any): boolean
	return f ~= nil and ArenaCombat.fighters[f.id] == f and f.model.Parent ~= nil
end

local function inside(pos: Vector3): boolean
	local d = pos - centre
	return math.abs(d.X) <= half and math.abs(d.Z) <= half and d.Y > -2 and d.Y < 12
end

local SIGNS = (T :: any).NO_TEXT ~= false -- (7 Dec, owner: pictures, not words)
local function status()
	local l = statusLabel
	if not l then
		return
	end
	if SIGNS then
		-- free: a glove; one is waiting: his name and a glove to answer; a fight: the two names
		l.Text = if state == "wait" and a then string.upper(a.name) .. " \u{2694} \u{2753}"
			elseif state == "fight" and a and b then string.upper(a.name) .. " \u{2694} " .. string.upper(b.name)
			else "\u{1F94A}"
		return
	end
	if state == "idle" then
		l.Text = "\u{1F94A} BOXING RING \u{00B7} STEP IN TO FIGHT"
	elseif state == "wait" and a then
		l.Text = string.upper(a.name) .. " IS WAITING \u{00B7} STEP IN!"
	elseif state == "fight" and a and b then
		l.Text = string.upper(a.name) .. "  VS  " .. string.upper(b.name)
	else
		l.Text = "\u{1F94A} BOXING RING"
	end
end

local function popTo(p: Player, text: string, color: string)
	local f = ArenaCombat.ofPlayer(p)
	local at = if f then f.root.Position + Vector3.new(0, 4, 0) else centre
	ArenaCombat.send(p, "Pop", { p = at, t = text, c = color })
end

local function place(f: any, spot: Vector3, look: Vector3)
	f.root.AssemblyLinearVelocity = Vector3.zero
	f.model:PivotTo(CFrame.lookAt(spot, Vector3.new(look.X, spot.Y, look.Z)))
end

-- just outside the ropes, on the side the body is nearest
local function pushOut(f: any)
	local d = f.root.Position - centre
	local out = if math.abs(d.X) > math.abs(d.Z) then Vector3.new(if d.X >= 0 then 1 else -1, 0, 0) else Vector3.new(0, 0, if d.Z >= 0 then 1 else -1)
	local side = Vector3.new(math.clamp(d.X, -half, half), 0, math.clamp(d.Z, -half, half))
	side -= out * side:Dot(out)
	local spot = Vector3.new(centre.X, ground + 3.5, centre.Z) + side + out * (half + 4)
	place(f, spot, spot + out)
end

-- back in on its own side (a fighter knocked out of the ropes while still standing)
local function pushIn(f: any)
	local d = f.root.Position - centre
	local spot = centre + Vector3.new(math.clamp(d.X, -half + 3, half - 3), 3, math.clamp(d.Z, -half + 3, half - 3))
	place(f, spot, centre)
end

local function reset()
	if a then
		a.ring = nil
	end
	if b then
		b.ring = nil
	end
	a, b = nil, nil
	state = "idle"
	status()
end

-- the fight is over (winner nil = a draw or a walk-over): cooldowns, then both to the exits
local function close(winner: any, loser: any, why: string?)
	if state ~= "fight" then
		return
	end
	state = "done"
	local id = fightId
	for _, f in { a, b } do
		if f and f.player then
			cool[f.player :: Player] = now() + (T :: any).RING_COOLDOWN
		end
	end
	if why then
		ArenaCombat.broadcast("Toast", { text = why, color = GOLD })
	end
	local l = statusLabel
	if l then
		l.Text = if winner then (if SIGNS then "\u{1F3C6} " .. string.upper(winner.name) else string.upper(winner.name) .. " WINS!") elseif SIGNS then "\u{1F94A}" else "\u{1F94A} BOXING RING"
	end
	task.spawn(function()
		local t0 = now()
		task.wait(2.5)
		-- the loser gets up first (or is finished and comes back elsewhere)
		while loser and alive(loser) and loser.state ~= "Ready" and now() - t0 < (T :: any).RING_OUT_WAIT do
			task.wait(0.25)
		end
		if fightId ~= id then
			return
		end
		local exitN = Vector3.new(centre.X, ground + 3.5, centre.Z - half - (T :: any).RING_EXIT)
		local exitS = Vector3.new(centre.X, ground + 3.5, centre.Z + half + (T :: any).RING_EXIT)
		local first = winner or a
		local second = if first == a then b else a
		for i, f in { first, second } do
			if f and alive(f) then
				f.ring = nil
				local spot = if i == 1 then exitN else exitS
				place(f, spot, spot + (spot - Vector3.new(centre.X, spot.Y, centre.Z)))
			end
		end
		reset()
	end)
end

local function start(f: any)
	fightId += 1
	b = f
	a.ring = fightId
	b.ring = fightId
	state = "fight"
	startedAt = now()
	-- to their corners, facing each other, fists up
	local y = centre.Y + 3
	place(a, Vector3.new(centre.X, y, centre.Z - half + 3), centre)
	place(b, Vector3.new(centre.X, y, centre.Z + half - 3), centre)
	ArenaCombat.setSquared(a, true)
	ArenaCombat.setSquared(b, true)
	ArenaCombat.broadcast("Toast", { text = "\u{1F94A} " .. string.upper(a.name) .. " VS " .. string.upper(b.name) .. " IN THE BOXING RING!", color = GOLD })
	for _, x in { a, b } do
		if x.player then
			ArenaCombat.send(x.player :: Player, "Toast", { text = "FIGHT! WINNER GETS 2x KO MONEY", color = GOLD, big = true })
		end
	end
	status()
end

local function tick()
	local t = now()
	-- the two in it still there?
	if state == "wait" and not (alive(a) and a.player and (a.player :: Player).Parent == Players) then
		reset()
	elseif state == "fight" then
		local okA = alive(a) and a.player and (a.player :: Player).Parent == Players
		local okB = alive(b) and b.player and (b.player :: Player).Parent == Players
		if not okA or not okB then
			local w = if okA then a elseif okB then b else nil
			close(w, nil, if w then string.upper(w.name) .. " WINS THE RING (WALK-OVER)" else nil)
		elseif t - startedAt > (T :: any).RING_TIME then
			close(nil, nil, "\u{1F94A} RING: TIME UP, A DRAW")
		end
	end
	for _, f in ArenaCombat.fighters do
		if not f.model.Parent then
			continue
		end
		local fa = f :: any
		local isIn = inside(f.root.Position)
		if fa.ring ~= nil and fa.ring == fightId and (state == "fight" or state == "done") then
			if not isIn and state == "fight" and f.state == "Ready" then
				pushIn(f)
			end
			continue
		end
		if not isIn then
			if f == a and state == "wait" then
				reset() -- (the challenger stepped down)
			end
			continue
		end
		if not f.player then
			-- (a bot walking through: only in the way while the ring is taken)
			if state == "fight" or state == "done" then
				pushOut(f)
			end
			continue
		end
		local p = f.player :: Player
		if f.student or f.pit or f.coachOf or f.state ~= "Ready" then
			pushOut(f)
			continue
		end
		local c = cool[p]
		if c and c > t then
			pushOut(f)
			popTo(p, "RING AGAIN IN " .. math.ceil(c - t) .. "s", RED)
			continue
		end
		if state == "idle" then
			a = f
			state = "wait"
			ArenaCombat.broadcast("Toast", { text = "\u{1F94A} " .. string.upper(f.name) .. " STEPPED INTO THE BOXING RING! WHO'S NEXT?", color = GOLD })
			popTo(p, "WAITING FOR A CHALLENGER", GOLD)
			status()
		elseif state == "wait" then
			if f ~= a then
				start(f)
			end
		else
			pushOut(f)
			popTo(p, "RING IS BUSY", RED)
		end
	end
end

-- (ArenaMain's extraBlock) the two in the ring hit only each other
function ArenaRing.blocks(att: any, vic: any): string
	if att.ring == vic.ring then
		return ""
	end
	return "IN THE RING"
end

-- (ArenaCombat.koMult) the ring's KO pays RING_MULT x
function ArenaRing.koMult(att: any, vic: any): number
	if state == "fight" and att.ring ~= nil and att.ring == fightId and vic.ring == fightId then
		return (T :: any).RING_MULT
	end
	return 1
end

-- (ArenaMain's onKO chain) the first KO between the two ends it
function ArenaRing.onKO(att: any, vic: any)
	if state == "fight" and att and att.ring ~= nil and att.ring == fightId and vic.ring == fightId then
		close(att, vic, "\u{1F3C6} " .. string.upper(att.name) .. " WON THE BOXING RING! (2x KO MONEY)")
	end
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, collide: boolean, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.CanCollide = collide
	p.CanTouch = false
	p.CanQuery = collide
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function build()
	local at = (T :: any).RING_AT :: Vector3
	half = (T :: any).RING_HALF
	local h = (T :: any).RING_H
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { workspace:FindFirstChild("ArenaBots") or workspace.Terrain }
	local hit = workspace:Raycast(Vector3.new(at.X, 80, at.Z), Vector3.new(0, -200, 0), params)
	ground = if hit then hit.Position.Y else 0
	centre = Vector3.new(at.X, ground + h, at.Z)
	local m = Instance.new("Model")
	m.Name = "ArenaRing"
	local size = half * 2
	-- the stage: a dark blue apron, a light canvas on top, two steps up on the north and south sides
	part(m, "Apron", Vector3.new(size, h - 0.2, size), CFrame.new(at.X, ground + (h - 0.2) / 2, at.Z), Color3.fromRGB(28, 60, 150), Enum.Material.SmoothPlastic, true)
	part(m, "Canvas", Vector3.new(size, 0.2, size), CFrame.new(at.X, ground + h - 0.1, at.Z), Color3.fromRGB(225, 225, 230), Enum.Material.Fabric, true)
	for _, s in { -1, 1 } do
		for k = 1, 2 do
			local sh = h * k / 3
			part(m, "Step", Vector3.new(6, sh, 2), CFrame.new(at.X, ground + sh / 2, at.Z + s * (half + 1 + (2 - k) * 2)), Color3.fromRGB(40, 40, 46), Enum.Material.Metal, true)
		end
	end
	-- the four corner posts (red and blue corners) and three ropes a side (they do not stop feet: the server keeps
	-- the ring, see tick)
	local corners = { Vector3.new(-1, 0, -1), Vector3.new(1, 0, -1), Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1) }
	local postColor = { Color3.fromRGB(210, 40, 40), Color3.fromRGB(240, 240, 240), Color3.fromRGB(40, 90, 220), Color3.fromRGB(240, 240, 240) }
	for i, c in corners do
		local pos = Vector3.new(at.X + c.X * (half - 0.4), ground + h + 2.75, at.Z + c.Z * (half - 0.4))
		part(m, "Post", Vector3.new(0.8, 5.5, 0.8), CFrame.new(pos), postColor[i], Enum.Material.SmoothPlastic, true)
	end
	for _, y in { 1.4, 2.6, 3.8 } do
		for side = 0, 3 do
			local dir = if side % 2 == 0 then Vector3.new(1, 0, 0) else Vector3.new(0, 0, 1)
			local off = if side < 2 then -1 else 1
			local mid = if side % 2 == 0 then Vector3.new(at.X, ground + h + y, at.Z + off * (half - 0.4)) else Vector3.new(at.X + off * (half - 0.4), ground + h + y, at.Z)
			local cf = CFrame.lookAt(mid, mid + dir) * CFrame.Angles(0, math.rad(90), 0)
			part(m, "Rope", Vector3.new(size - 0.8, 0.22, 0.22), cf, if y > 3 then Color3.fromRGB(210, 40, 40) else Color3.fromRGB(240, 240, 240), Enum.Material.Fabric, false, Enum.PartType.Cylinder)
		end
	end
	-- the 2x KO MONEY sign on two poles at the south-east corner, facing the street from the spawn
	local sx, sz = at.X + half + 4, at.Z + half + 4
	local face = CFrame.lookAt(Vector3.new(sx, ground + 10, sz), Vector3.new(sx + 1, ground + 10, sz + 1))
	part(m, "SignPole", Vector3.new(0.4, 12, 0.4), face * CFrame.new(-3.6, -4, 0), Color3.fromRGB(50, 50, 56), Enum.Material.Metal, true)
	part(m, "SignPole", Vector3.new(0.4, 12, 0.4), face * CFrame.new(3.6, -4, 0), Color3.fromRGB(50, 50, 56), Enum.Material.Metal, true)
	local board = part(m, "Sign", Vector3.new(8, 4, 0.3), face, Color3.fromRGB(20, 20, 26), Enum.Material.SmoothPlastic, true)
	for _, faceSide in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local g = Instance.new("SurfaceGui")
		g.Face = faceSide
		g.CanvasSize = Vector2.new(400, 200)
		g.LightInfluence = 0
		g.Parent = board
		local top = Instance.new("TextLabel")
		top.Size = UDim2.new(1, -20, 0.45, 0)
		top.Position = UDim2.fromOffset(10, 8)
		top.BackgroundTransparency = 1
		top.Font = Enum.Font.LuckiestGuy
		top.TextScaled = true
		top.TextColor3 = Color3.fromRGB(255, 200, 61)
		top.Text = if SIGNS then "\u{1F94A} \u{2694} \u{1F94A}" else "\u{1F94A} BOXING RING"
		top.Parent = g
		local low = top:Clone()
		low.Position = UDim2.new(0, 10, 0.5, 0)
		low.Size = UDim2.new(1, -20, 0.42, 0)
		low.TextColor3 = Color3.fromRGB(110, 230, 110)
		low.Text = if SIGNS then "\u{1F3C6} = 2x \u{1F4B5}" else "WINNER: 2x KO MONEY \u{1F4B5}"
		low.Parent = g
	end
	-- the ring's state, over the middle of it
	local anchor = part(m, "StatusAnchor", Vector3.new(0.2, 0.2, 0.2), CFrame.new(at.X, ground + h + 9, at.Z), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, false)
	anchor.Transparency = 1
	local bb = Instance.new("BillboardGui")
	bb.Size = if SIGNS then UDim2.fromOffset(240, 44) else UDim2.fromOffset(420, 44) -- (never wider than a phone)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 220
	bb.LightInfluence = 0
	bb.Parent = anchor
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.LuckiestGuy
	l.TextScaled = true
	l.TextColor3 = Color3.fromRGB(255, 200, 61)
	l.Parent = bb
	local st = Instance.new("UIStroke")
	st.Thickness = 3
	st.Parent = l
	statusLabel = l
	m.Parent = workspace
	status()
end

function ArenaRing.start()
	if not (T :: any).RING_ON then
		return
	end
	local ok, err = pcall(build)
	if not ok then
		warn("[ArenaRing] build " .. tostring(err))
		return
	end
	Players.PlayerRemoving:Connect(function(p)
		cool[p] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(0.2)
			local ok2, err2 = pcall(tick)
			if not ok2 then
				warn("[ArenaRing] " .. tostring(err2))
			end
		end
	end)
end

return ArenaRing
