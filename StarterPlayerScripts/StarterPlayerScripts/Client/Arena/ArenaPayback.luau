--!strict
-- PAYBACK · RUN IT BACK on this screen (V2 spec 3; the server decides everything in Systems/Arena/ArenaPayback).
--   "Payback": a big top-centre banner, a bold yellow RUN IT BACK with a heavy black outline and a white
--   "FINISH <NAME> FOR +$50" under it (pops in, fades after 4 s); a small PAYBACK marker over the target's nameplate
--   (a world BillboardGui that is hidden behind walls: no wallhack) for as long as the objective lasts; and the target
--   is preferred when the fists auto-face (ArenaHud.prefer).
--   "PaybackDone": PAYBACK COMPLETE +$50 and a reward sound. "PaybackEnd": the marker goes (target left, time up).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaHud = require(script.Parent:WaitForChild("ArenaHud"))
local ArenaFx = require(script.Parent:WaitForChild("ArenaFx"))

local ArenaPayback = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local targetId = 0
local untilT = 0
local marker: BillboardGui? = nil

local function label(parent: Instance, text: string, size: UDim2, pos: UDim2, color: Color3, stroke: number): TextLabel
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.Size = size
	l.Position = pos
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.Text = text
	l.TextColor3 = color
	l.TextStrokeTransparency = 1
	local s = Instance.new("UIStroke")
	s.Color = Color3.new(0, 0, 0)
	s.Thickness = stroke
	s.Parent = l
	l.Parent = parent
	return l
end

-- The big two-line banner at the top centre.
local function banner(head: string, sub: string, seconds: number)
	local f = Instance.new("Frame")
	f.Name = "PaybackBanner"
	f.AnchorPoint = Vector2.new(0.5, 0)
	f.Position = UDim2.fromScale(0.5, 0.1)
	f.Size = UDim2.fromScale(0.6, 0.17)
	f.BackgroundTransparency = 1
	f.ZIndex = 22
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 5
	ar.Parent = f
	local h = label(f, head, UDim2.fromScale(1, 0.62), UDim2.fromScale(0.5, 0), T.GOLD, 4)
	local s = label(f, sub, UDim2.fromScale(0.9, 0.34), UDim2.fromScale(0.5, 0.64), Color3.new(1, 1, 1), 3)
	local scale = Instance.new("UIScale")
	scale.Scale = 1.5
	scale.Parent = f
	f.Parent = gui
	TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(seconds, function()
		for _, l in { h, s } do
			TweenService:Create(l, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
			local st = l:FindFirstChildOfClass("UIStroke")
			if st then
				TweenService:Create(st, TweenInfo.new(0.4), { Transparency = 1 }):Play()
			end
		end
		task.wait(0.45)
		f:Destroy()
	end)
end

local function clearMarker()
	if marker then
		marker:Destroy()
		marker = nil
	end
	ArenaHud.prefer = nil
end

local function targetModel(): Model?
	local p = Players:GetPlayerByUserId(targetId)
	return p and p.Character
end

-- The marker follows the target's current body (a new body after a respawn gets it again).
local function tick()
	if targetId == 0 then
		return
	end
	if os.clock() > untilT then
		targetId = 0
		clearMarker()
		return
	end
	local m = targetModel()
	local head = m and m:FindFirstChild("Head")
	if not m or not head or not head:IsA("BasePart") then
		clearMarker()
		return
	end
	ArenaHud.prefer = m
	if marker and marker.Adornee == head then
		return
	end
	if marker then
		marker:Destroy()
	end
	local g = Instance.new("BillboardGui")
	g.Name = "PaybackMarker"
	g.Adornee = head
	-- (2 Dec, owner: "PAYBACK glitches through the other tags") the name plate (ArenaTag, 112 px, anchored 1.4 studs
	-- over the head, its bottom on the anchor) is sized in pixels, so a marker placed in studs slid into it with
	-- distance. Every marker now shares the plate's anchor and sits in pixels above it: PAYBACK right over the plate,
	-- VS over PAYBACK, the belt crown at the top right; they can never overlap at any distance.
	g.Size = UDim2.fromOffset(260, 112 + 4 + 28)
	g.StudsOffset = Vector3.new(0, 1.4, 0)
	g.SizeOffset = Vector2.new(0, 0.5)
	g.LightInfluence = 0
	g.AlwaysOnTop = false -- (never through walls)
	g.MaxDistance = 150
	g.ResetOnSpawn = false
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromOffset(110, 28)
	l.Position = UDim2.new(0.5, -55, 0, 0)
	l.BackgroundColor3 = T.GOLD
	l.TextColor3 = T.INK
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.Text = "\u{1F501} PAYBACK"
	l.Parent = g
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.4, 0)
	c.Parent = l
	local s = Instance.new("UIStroke")
	s.Color = T.INK
	s.Thickness = 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = l
	g.Parent = player:FindFirstChildOfClass("PlayerGui")
	marker = g
end

function ArenaPayback.open(a: { [string]: any })
	targetId = tonumber(a.id) or 0
	untilT = os.clock() + (tonumber(a.t) or T.PAYBACK_TIME)
	clearMarker()
	banner("RUN IT BACK", "FINISH " .. string.upper(tostring(a.name or "")) .. " FOR +$" .. tostring(a.cash or T.PAYBACK_CASH), 4)
	ArenaFx.sound("crowd", nil, 0.35)
end

function ArenaPayback.done(a: { [string]: any })
	targetId = 0
	clearMarker()
	banner("PAYBACK COMPLETE", "+$" .. tostring(a.cash or T.PAYBACK_CASH), 2.6)
	ArenaFx.sound("bell", nil, 0.6)
	task.delay(0.15, ArenaFx.sound, "cash", nil, 0.6)
end

function ArenaPayback.stop()
	targetId = 0
	clearMarker()
end

function ArenaPayback.start(parent: ScreenGui)
	gui = parent
	RunService.Heartbeat:Connect(function()
		local ok, err = pcall(tick)
		if not ok then
			warn("[ArenaPayback] " .. tostring(err))
		end
	end)
end

return ArenaPayback
