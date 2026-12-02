--!strict
-- MOBILE PERF (owner 2 Dec: "the best FPS on phones"; 99% of players are on phones). On a touch screen only, on
-- this screen only:
--   lights   only the LIGHTS_ON nearest lamps are lit, re-picked once a second
--   bloom    off (a full-screen pass)
--   tags     the overhead plates show to TAG_RANGE studs

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local MobilePerf = {}

local PHONE = UserInputService.TouchEnabled and (not UserInputService.KeyboardEnabled or RunService:IsStudio())
local LIGHTS_ON = 8
local TAG_RANGE = 70

function MobilePerf.isPhone(): boolean
	return PHONE
end

function MobilePerf.start()
	if not PHONE then
		return
	end
	local function tame(c: Instance)
		if c:IsA("BloomEffect") then
			c.Enabled = false
		end
	end
	for _, c in Lighting:GetChildren() do
		tame(c)
	end
	Lighting.ChildAdded:Connect(tame)
	task.spawn(function()
		local lights: { Light } = {}
		local scanned = 0
		while true do
			local t = os.clock()
			-- (the lamp list is rebuilt now and then: the city streams in)
			if t - scanned > 10 then
				scanned = t
				lights = {}
				local world = workspace:FindFirstChild("ArenaWorld")
				if world then
					for _, d in world:GetDescendants() do
						if d:IsA("Light") then
							table.insert(lights, d)
						end
					end
				end
			end
			local cam = workspace.CurrentCamera
			if cam then
				local at = cam.CFrame.Position
				local ranked = {}
				for _, l in lights do
					local p = l.Parent
					if p and p:IsA("BasePart") then
						table.insert(ranked, { l = l, d = (p.Position - at).Magnitude })
					elseif p and p:IsA("Attachment") then
						table.insert(ranked, { l = l, d = (p.WorldPosition - at).Magnitude })
					end
				end
				table.sort(ranked, function(a, b)
					return a.d < b.d
				end)
				for i, e in ranked do
					e.l.Enabled = i <= LIGHTS_ON
				end
			end
			-- the overhead plates: shorter reach
			for _, p in Players:GetPlayers() do
				local head = p.Character and p.Character:FindFirstChild("Head")
				local tag = head and head:FindFirstChild("ArenaTag") :: BillboardGui?
				if tag and tag.MaxDistance > TAG_RANGE then
					tag.MaxDistance = TAG_RANGE
				end
			end
			local bots = workspace:FindFirstChild("ArenaBots")
			if bots then
				for _, b in bots:GetChildren() do
					local head = b:FindFirstChild("Head")
					local tag = head and head:FindFirstChild("ArenaTag") :: BillboardGui?
					if tag and tag.MaxDistance > TAG_RANGE then
						tag.MaxDistance = TAG_RANGE
					end
				end
			end
			task.wait(1)
		end
	end)
end

return MobilePerf
