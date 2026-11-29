--!strict
-- ToolHint (RUN C, owner 29 Nov: "the same kind of tutorial as the very biggest games, only what the leader has";
-- Config.TOOL_HINT). The leader (Hyper Realistic Ragdoll) has no tutorial screens: when you pick a tool, ONE short line
-- at the top centre says what it does ("Click: swing, hold to keep going", "Hold click to draw, let go to shoot").
-- Here: the line shows for HOLD s when the tool in your hand changes, the first SHOWS times per tool a visit, then
-- fades. Words follow the device (Tap / Click / the pad's fire button). No sound, no window, nothing to close.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Toys = require(Shared:WaitForChild("Toys")) :: any

local ToolHint = {}

ToolHint.HOLD = 3.5
ToolHint.SHOWS = 3

local player = Players.LocalPlayer
local shown: { [string]: number } = {}

-- The line for a tool (pure apart from the device).
function ToolHint.textOf(id: string, touch: boolean, pad: boolean): string?
	local toy = Toys.byId[id]
	if not toy then
		return nil
	end
	local press = if pad then "R2" elseif touch then "Tap" else "Click"
	local hold = if pad then "hold R2" elseif touch then "hold" else "hold click"
	if id == "Bow" then
		return string.format("%s to draw, let go to shoot", if pad then "Hold R2" elseif touch then "Hold" else "Hold click")
	elseif toy.kind == "grab" then
		return string.format("%s a ragdoll: pick it up, let go to throw", press)
	elseif toy.kind == "place" then
		return string.format("%s the ground: put down the %s", press, toy.label)
	elseif toy.kind == "dummy" then
		return string.format("%s a ragdoll: stick on the %s", press, toy.label)
	elseif toy.gun then
		if toy.auto then
			return string.format("%s: shoot, %s to keep firing", press, hold)
		end
		return string.format("%s: shoot", press)
	elseif toy.kind == "hit" then
		if toy.byHand then
			return string.format("%s: swing, %s to keep going", press, hold)
		end
		return string.format("%s: hit", press)
	end
	return nil
end

function ToolHint.start()
	if not Config.TOOL_HINT then
		return
	end
	local Poke = require(script.Parent:WaitForChild("PokeController")) :: any
	local ViewMode = require(script.Parent:WaitForChild("ViewMode")) :: any
	local gui = Instance.new("ScreenGui")
	gui.Name = "ToolHint"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 4
	local pill = Instance.new("TextLabel")
	pill.Name = "Hint"
	pill.AnchorPoint = Vector2.new(0.5, 0)
	pill.Position = UDim2.new(0.5, 0, 0, 62)
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.Size = UDim2.fromOffset(0, 30)
	pill.BackgroundColor3 = Color3.fromRGB(16, 17, 22)
	pill.BackgroundTransparency = 1
	pill.TextTransparency = 1
	pill.TextColor3 = Color3.fromRGB(245, 245, 248)
	pill.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
	pill.TextSize = 17
	pill.Text = ""
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 14), UDim.new(0, 14)
	pad.Parent = pill
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0, 15)
	round.Parent = pill
	pill.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	local token = 0
	local last: string? = nil
	local function show(id: string)
		local n = shown[id] or 0
		if n >= ToolHint.SHOWS then
			return
		end
		local pad_ = string.sub(UserInputService:GetLastInputType().Name, 1, 7) == "Gamepad"
		local text = ToolHint.textOf(id, ViewMode.isTouch(), pad_)
		if not text then
			return
		end
		shown[id] = n + 1
		token += 1
		local mine = token
		pill.Text = text
		-- (29 Nov guide review: with the first-visit goal line up, the hint goes just under it, never on top of it)
		local top = 62
		local goalGui = player:FindFirstChildOfClass("PlayerGui") and (player:FindFirstChildOfClass("PlayerGui") :: PlayerGui):FindFirstChild("FirstVisitGoal")
		local goal = goalGui and goalGui:FindFirstChild("Goal")
		if goal and goal:IsA("GuiObject") and goal.Visible and (goalGui :: any).Enabled ~= false then
			top = math.max(top, goal.Position.Y.Offset + goal.AbsoluteSize.Y + 8)
		end
		pill.Position = UDim2.new(0.5, 0, 0, top)
		TweenService:Create(pill, TweenInfo.new(0.2), { BackgroundTransparency = 0.3, TextTransparency = 0 }):Play()
		task.delay(ToolHint.HOLD, function()
			if token == mine then
				TweenService:Create(pill, TweenInfo.new(0.5), { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
			end
		end)
	end
	local function check()
		local ok, id = pcall(Poke.getSelected)
		if ok and type(id) == "string" and id ~= last then
			last = id
			show(id)
		end
	end
	Poke.changed:Connect(check)
	task.delay(2, check)
end

return ToolHint
