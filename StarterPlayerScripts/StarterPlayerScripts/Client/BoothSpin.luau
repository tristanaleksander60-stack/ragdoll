--!strict
-- V6-7: the showcase booths' items turn slowly on their pedestals (MapShopService tags them
-- BoothSpin). On this screen only: nothing on the network; only booths near the camera turn.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BoothSpin = {}

BoothSpin.SPEED = 0.6 -- rad/s
BoothSpin.REACH = 120 -- studs: farther booths stand still

-- (STAND_FREE, measured 1 Dec in a Play: the server moves the weapon stand after the map stands, but each piece was put
-- back at the place it had when first seen here, so the stand stood empty. A piece in a Model now turns where that
-- model is now: its place is kept relative to the parent model's pivot.)
type Spin = { model: Model, base: CFrame, angle: number, parent: Model?, rel: CFrame? }
local spins: { [Model]: Spin } = {}

local function add(m: Instance)
	if m:IsA("Model") and not spins[m] then
		local parent = m.Parent
		if parent and parent:IsA("Model") then
			spins[m] = { model = m, base = m:GetPivot(), angle = 0, parent = parent, rel = parent:GetPivot():ToObjectSpace(m:GetPivot()) }
		else
			spins[m] = { model = m, base = m:GetPivot(), angle = 0 }
		end
	end
end

function BoothSpin.start()
	for _, m in CollectionService:GetTagged("BoothSpin") do
		add(m)
	end
	CollectionService:GetInstanceAddedSignal("BoothSpin"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("BoothSpin"):Connect(function(m)
		spins[m :: Model] = nil
	end)
	RunService.RenderStepped:Connect(function(dt)
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local at = cam.CFrame.Position
		for m, s in spins do
			if not m.Parent then
				spins[m] = nil
			else
				local p, rel = s.parent, s.rel
				if p and rel and p.Parent then
					s.base = p:GetPivot() * rel
				end
				if (s.base.Position - at).Magnitude < BoothSpin.REACH then
					s.angle += dt * BoothSpin.SPEED
					m:PivotTo(s.base * CFrame.Angles(0, s.angle, 0))
				end
			end
		end
	end)
end

return BoothSpin
