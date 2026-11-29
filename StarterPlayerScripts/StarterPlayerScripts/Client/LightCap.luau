--!strict
-- LightCap (owner 29 Nov: "crashes, lag, things not loading: fix asap"; Config.LIGHT_CAP). Measured in a Play: 148 lights
-- were lit at once (63 lamp posts, 26 car headlamps, 13 brake lights, booths, towers), each one costly on a phone with the
-- realistic lighting. Now only the nearest few are lit on this screen (phone/tablet LIGHT_CAP_TOUCH, else LIGHT_CAP_PC);
-- the rest are switched off here only (local, nothing replicated) and come back when you are near. A light some other
-- script turned off stays off (only the lights this cap switched off are switched on again).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any

local LightCap = {}

local lights: { [Light]: boolean } = {}
local capped: { [Light]: boolean } = {}

local function add(d: Instance)
	if d:IsA("PointLight") or d:IsA("SpotLight") or d:IsA("SurfaceLight") then
		lights[d] = true
	end
end

function LightCap.start()
	if not Config.LIGHT_CAP then
		return
	end
	for _, d in Workspace:GetDescendants() do
		add(d)
	end
	Workspace.DescendantAdded:Connect(add)
	Workspace.DescendantRemoving:Connect(function(d)
		if lights[d :: any] then
			lights[d :: any] = nil
			capped[d :: any] = nil
		end
	end)
	task.spawn(function()
		while true do
			local touch = false
			pcall(function()
				touch = (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TouchFirst")) :: any).get() == true
			end)
			local cap = if touch then (Config.LIGHT_CAP_TOUCH or 8) else (Config.LIGHT_CAP_PC or 24)
			local camera = Workspace.CurrentCamera
			local eye = if camera then camera.CFrame.Position else Vector3.zero
			local list: { { l: Light, d: number } } = {}
			for l in lights do
				local p = l.Parent
				if p and p:IsA("BasePart") and (l.Enabled or capped[l]) then
					table.insert(list, { l = l, d = (p.Position - eye).Magnitude })
				end
			end
			table.sort(list, function(a, b)
				return a.d < b.d
			end)
			for i, e in list do
				local want = i <= cap and e.d < 260
				if want and capped[e.l] then
					capped[e.l] = nil
					e.l.Enabled = true
				elseif not want and e.l.Enabled then
					capped[e.l] = true
					e.l.Enabled = false
				end
			end
			task.wait(1)
		end
	end)
	local _ = Players
end

return LightCap
