--!strict
-- ASK FOR A LIKE (7 Dec, T.LIKE_ASK, owner: "ask for a like when the player is happy; we get many dislikes and no
-- likes because we never ask, and in a PvP game people who rage quit dislike"). Roblox has no API that opens the
-- like buttons (SocialService only has a text feedback dialog), so this is a soft pill on the screen: once a visit,
-- on a happy moment (you FINISHED someone, PAYBACK DONE, a posted clip) after minPlay s in the game, never while the
-- screen is calm (down, finished, the respawn flight) or in the lesson. A plain ask: no reward (Roblox rules, owner).
-- Replaces the BONE CAM's own like ask (only after a posted clip, and hidden for good by the no-text signs).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))
local ArenaCalm = require(script.Parent:WaitForChild("ArenaCalm"))

local ArenaLikeAsk = {}

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local asked = false
local joinedAt = os.clock()

local function show()
	local cfg = (T :: any).LIKE_ASK
	local g = gui
	if not cfg or not g then
		return
	end
	local f = Instance.new("Frame")
	f.Name = "LikeAsk"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.72)
	f.Size = UDim2.fromOffset(420, 64)
	f.BackgroundColor3 = T.INK
	f.BackgroundTransparency = 1
	f.ZIndex = 20
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0.5, 0)
	cr.Parent = f
	local st = Instance.new("UIStroke")
	st.Color = T.GOLD
	st.Thickness = 3
	st.Transparency = 1
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = f
	local thumb = Instance.new("TextLabel")
	thumb.BackgroundTransparency = 1
	thumb.AnchorPoint = Vector2.new(0, 0.5)
	thumb.Position = UDim2.new(0, 10, 0.5, 0)
	thumb.Size = UDim2.fromOffset(52, 52)
	thumb.Font = Enum.Font.FredokaOne
	thumb.TextScaled = true
	thumb.Text = "\u{1F44D}"
	thumb.TextTransparency = 1
	thumb.ZIndex = 21
	thumb.Parent = f
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(0, 0.5)
	l.Position = UDim2.new(0, 70, 0.5, 0)
	l.Size = UDim2.new(1, -84, 0.7, 0)
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextColor3 = Color3.new(1, 1, 1)
	l.Text = cfg.text
	l.TextTransparency = 1
	l.ZIndex = 21
	l.Parent = f
	local cam = workspace.CurrentCamera
	local sc = Instance.new("UIScale")
	sc.Scale = math.clamp((if cam then cam.ViewportSize.X else 1280) * 0.85 / 420, 0.6, 1)
	sc.Parent = f
	f.Parent = g
	local inInfo = TweenInfo.new(0.4, Enum.EasingStyle.Back)
	TweenService:Create(f, inInfo, { BackgroundTransparency = 0.2 }):Play()
	TweenService:Create(st, inInfo, { Transparency = 0 }):Play()
	TweenService:Create(thumb, inInfo, { TextTransparency = 0 }):Play()
	TweenService:Create(l, inInfo, { TextTransparency = 0 }):Play()
	-- the thumb bobs up a few times so the eye finds it
	task.spawn(function()
		local t0 = os.clock()
		while f.Parent and os.clock() - t0 < cfg.show do
			local t = os.clock() - t0
			thumb.Rotation = if t % 1.2 < 0.5 then -18 * math.sin(t * 2 * math.pi / 0.5) else 0
			task.wait()
		end
	end)
	task.delay(cfg.show, function()
		local out = TweenInfo.new(0.5)
		TweenService:Create(f, out, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(st, out, { Transparency = 1 }):Play()
		TweenService:Create(thumb, out, { TextTransparency = 1 }):Play()
		TweenService:Create(l, out, { TextTransparency = 1 }):Play()
		task.delay(0.6, function()
			f:Destroy()
		end)
	end)
end

-- a happy moment for you (kind: "finish", "payback", "clip"): asks once a visit, after minPlay s in the game
function ArenaLikeAsk.happy(_kind: string)
	local cfg = (T :: any).LIKE_ASK
	if not cfg or asked or os.clock() - joinedAt < cfg.minPlay then
		return
	end
	asked = true
	task.delay(cfg.delay, function()
		-- (a calm screen or the lesson: the next happy moment asks instead)
		if ArenaCalm.on() or player:GetAttribute("InLesson") == true then
			asked = false
			return
		end
		show()
	end)
end

function ArenaLikeAsk.start(hud: ScreenGui)
	gui = hud
	joinedAt = os.clock()
end

return ArenaLikeAsk
