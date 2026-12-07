--!strict
-- MOBILE PERF (owner 2 Dec: "the best FPS on phones"; 99% of players are on phones). On a touch screen only, on
-- this screen only:
--   lights   only the LIGHTS_ON nearest lamps are lit, re-picked once a second
--   bloom    off (a full-screen pass)
--   tags     the overhead plates show to TAG_RANGE studs
--   shadows  (7 Dec) only city pieces SHADOW_MIN studs or bigger cast one; lamps cast none

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local MobilePerf = {}

local PHONE = UserInputService.TouchEnabled and (not UserInputService.MouseEnabled or RunService:IsStudio())
-- (7 Dec: consoles used ~2.1 GB, an old Xbox can crash there) the same savings on a TV console (10-foot interface)
local LITE = PHONE or game:GetService("GuiService"):IsTenFootInterface()
local LIGHTS_ON = 8
local TAG_RANGE = 70
local SHADOW_MIN = 12

function MobilePerf.isPhone(): boolean
	return PHONE
end

function MobilePerf.start()
	if not LITE then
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
		-- (7 Dec: each piece is looked at once, as it streams in; it was a walk through all 60,000 city instances
		-- every 10 s, a hitch on a phone)
		local lights: { [Light]: boolean } = {}
		local function piece(d: Instance)
			if d:IsA("BasePart") then
				if d.CastShadow and math.max(d.Size.X, d.Size.Y, d.Size.Z) < SHADOW_MIN then
					d.CastShadow = false
				end
			elseif d:IsA("Light") then
				lights[d] = true
				d.Shadows = false
			end
		end
		local world = workspace:WaitForChild("ArenaWorld", 60)
		if world then
			world.DescendantAdded:Connect(piece)
			world.DescendantRemoving:Connect(function(d)
				if d:IsA("Light") then
					lights[d] = nil
				end
			end)
			for i, d in world:GetDescendants() do
				piece(d)
				if i % 2000 == 0 then
					task.wait() -- (a slice a frame, no hitch)
				end
			end
		end
		while true do
			local cam = workspace.CurrentCamera
			if cam then
				local at = cam.CFrame.Position
				local ranked = {}
				for l in lights do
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
