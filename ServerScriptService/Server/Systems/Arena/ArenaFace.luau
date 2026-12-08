--!strict
-- FACE MARKS (8 Dec, owner: "make it so you get bruises etc. in the face, a black eye etc.", T.FACE_MARKS): every
-- clean (not blocked) hit to the head adds up on that body; at each mark's `at` (damage taken this life) a decal
-- fades in on the head's front (a bruise on the cheek, a black eye, a scrape over the brow, the other eye). Decals on a
-- mesh head follow its shape. A new body (respawn) starts clean; getting up keeps them. Everyone sees them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning")) :: any

local ArenaFace = {}

local taken: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

function ArenaFace.hit(model: Model, dmg: number)
	local cfg = T.FACE_MARKS
	if not cfg or dmg <= 0 then
		return
	end
	local head = model:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	local total = (taken[model] or 0) + dmg
	taken[model] = total
	for i, mark in cfg.marks do
		local name = "FaceMark" .. i
		if total >= mark.at and not head:FindFirstChild(name) then
			local d = Instance.new("Decal")
			d.Name = name
			d.Texture = "rbxassetid://" .. tostring(mark.image)
			d.Face = Enum.NormalId.Front
			d.ZIndex = 2 + i
			d.Transparency = 1
			d.Parent = head
			TweenService:Create(d, TweenInfo.new(cfg.fade), { Transparency = mark.alpha or 0 }):Play()
		end
	end
end

return ArenaFace
