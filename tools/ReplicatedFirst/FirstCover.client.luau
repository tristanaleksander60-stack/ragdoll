--!strict
-- FirstCover = the LOADING SCREEN (2 Dec 2026, owner: "this should be our loading screen"; it replaces the dark
-- name-only cover of 23 Nov). Lives in ReplicatedFirst (place file only: Script Sync does not reach ReplicatedFirst;
-- this file is its copy, put in by the Studio MCP). It runs before anything else loads: it takes Roblox's own
-- loading screen away and shows the RAGDOLL FIGHTS picture (art/ui/loading/loading_screen.png) full screen with a
-- loading bar, until the game is loaded and the HUD (or the start menu / LoadCover) is up under it, at least
-- MIN_SHOW s and at most 30 s. Then it fades out and sets the player's "Loaded" attribute: the GTA join intro
-- (Client/Arena/ArenaRespawnCam) waits for it.

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

-- (8 Dec 2026, owner: "sæt dette som loadingscreen"): the black-and-white THROW DOWN picture
-- (art/reference/loading_throwdown.png) replaces the RAGDOLL FIGHTS one (104466527281269)
local IMAGE = "rbxassetid://76824217083395"
local MIN_SHOW = 2.5

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local cityIn = false
workspace.PersistentLoaded:Connect(function(p)
	if p == nil or p == player then
		cityIn = true
	end
end)

local gui = Instance.new("ScreenGui")
gui.Name = "FirstCover"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 200
pcall(function()
	(gui :: any).ScreenInsets = Enum.ScreenInsets.None
end)
local back = Instance.new("Frame")
back.Size = UDim2.fromScale(1, 1)
back.BackgroundColor3 = Color3.fromRGB(10, 10, 12)
back.BorderSizePixel = 0
back.Parent = gui
local pic = Instance.new("ImageLabel")
pic.Size = UDim2.fromScale(1, 1)
pic.BackgroundTransparency = 1
pic.Image = IMAGE
pic.ScaleType = Enum.ScaleType.Crop -- (fills any screen; the title sits high and the fighter in the middle)
pic.Parent = back
-- a dark fade at the bottom so the bar reads on the picture
local shade = Instance.new("Frame")
shade.AnchorPoint = Vector2.new(0, 1)
shade.Position = UDim2.fromScale(0, 1)
shade.Size = UDim2.fromScale(1, 0.22)
shade.BackgroundColor3 = Color3.new(0, 0, 0)
shade.BorderSizePixel = 0
shade.Parent = back
local sg = Instance.new("UIGradient")
sg.Rotation = -90
sg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
sg.Parent = shade
local track = Instance.new("Frame")
track.AnchorPoint = Vector2.new(0.5, 1)
track.Position = UDim2.new(0.5, 0, 1, -34)
track.Size = UDim2.new(0.5, 0, 0, 10)
track.BackgroundColor3 = Color3.fromRGB(30, 30, 34)
track.BorderSizePixel = 0
track.Parent = back
local tc = Instance.new("UICorner")
tc.CornerRadius = UDim.new(1, 0)
tc.Parent = track
local ts = Instance.new("UIStroke")
ts.Color = Color3.new(1, 1, 1)
ts.Thickness = 2
ts.Parent = track
local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(0, 1)
fill.BackgroundColor3 = Color3.fromRGB(225, 30, 40)
fill.BorderSizePixel = 0
fill.Parent = track
local fc = Instance.new("UICorner")
fc.CornerRadius = UDim.new(1, 0)
fc.Parent = fill
local word = Instance.new("TextLabel")
word.BackgroundTransparency = 1
word.AnchorPoint = Vector2.new(0.5, 1)
word.Position = UDim2.new(0.5, 0, 0, -6)
word.Size = UDim2.new(1, 0, 0, 22)
word.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
word.TextScaled = true
word.TextColor3 = Color3.new(1, 1, 1)
word.TextStrokeTransparency = 0.4
word.Text = "LOADING..."
word.Parent = track
gui.Parent = playerGui
pcall(function()
	ReplicatedFirst:RemoveDefaultLoadingScreen()
end)
-- (23 Nov 2026, owner: "it is like joining twice"): the way on to your own server wears this cover too. Set here, on
-- the first frame: the teleport may start before PortalUI runs.
pcall(function()
	game:GetService("TeleportService"):SetTeleportGui(gui:Clone())
end)

-- the bar creeps toward 90 % while loading and fills when ready
local shown = 0
local ready = false
local conn = RunService.RenderStepped:Connect(function(dt)
	local goal = if ready then 1 else 0.9
	shown += (goal - shown) * math.min(1, dt * (if ready then 10 else 0.9))
	fill.Size = UDim2.fromScale(shown, 1)
end)

-- (7 Dec) THE CITY first: it is sent whole (ArenaWorld, T.CITY_PERSIST), so nobody sees half a street. At most 14 s.
local t0 = os.clock()
local function city(): boolean
	if os.clock() - t0 > 14 then
		return true
	end
	local w = workspace:FindFirstChild("ArenaWorld")
	return cityIn or (w ~= nil and w:IsA("Model") and w.ModelStreamingMode ~= Enum.ModelStreamingMode.Persistent)
end
while os.clock() - t0 < 30 do
	local menu = playerGui:FindFirstChild("StartMenu")
	local cover = playerGui:FindFirstChild("LoadCover")
	local up = menu or playerGui:FindFirstChild("ArenaHud") or (cover and os.clock() - t0 > 0.3) -- (ArenaHud: RAGDOLL FIGHTS, Config.ARENA)
	if up and game:IsLoaded() and city() and os.clock() - t0 >= MIN_SHOW then
		break
	end
	task.wait(0.05)
end
ready = true
word.Text = "READY!"
task.wait(0.35)
conn:Disconnect()
local fade = TweenInfo.new(0.45)
for _, o in { back, shade, track, fill } do
	TweenService:Create(o, fade, { BackgroundTransparency = 1 }):Play()
end
TweenService:Create(pic, fade, { ImageTransparency = 1 }):Play()
TweenService:Create(word, fade, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
TweenService:Create(ts, fade, { Transparency = 1 }):Play()
player:SetAttribute("Loaded", true)
task.wait(0.5)
gui:Destroy()
