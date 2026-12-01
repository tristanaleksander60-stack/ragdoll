--!strict
-- RAGDOLL FIGHTS on this screen (Config.ARENA: Client/Main starts only this). Wires the Arena remote to the HUD and
-- controls (ArenaHud), the moves (ArenaAnim) and the feel (ArenaFx), and lets it snow round the camera.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local T = require(Shared:WaitForChild("Arena"):WaitForChild("ArenaTuning"))

local ArenaHud = require(script.Parent:WaitForChild("ArenaHud"))
local ArenaAnim = require(script.Parent:WaitForChild("ArenaAnim"))
local ArenaFx = require(script.Parent:WaitForChild("ArenaFx"))
local ArenaMenus = require(script.Parent:WaitForChild("ArenaMenus"))

local ArenaClient = {}

local player = Players.LocalPlayer
ArenaClient.handlers = {} :: { [string]: (any) -> () } -- shop, daily (blocks 5-6) add theirs

local function snow()
	local part = Instance.new("Part")
	part.Name = "SnowFall"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(120, 1, 120)
	local e = Instance.new("ParticleEmitter")
	e.Rate = if UserInputService.TouchEnabled then 30 else 80
	e.Lifetime = NumberRange.new(5, 7)
	e.Speed = NumberRange.new(6, 10)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.SpreadAngle = Vector2.new(15, 15)
	e.Size = NumberSequence.new(0.3)
	e.Color = ColorSequence.new(Color3.new(1, 1, 1))
	e.LightEmission = 0.3
	e.Parent = part
	part.Parent = workspace.CurrentCamera
	RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if cam then
			part.CFrame = CFrame.new(cam.CFrame.Position + Vector3.new(0, 35, 0))
		end
	end)
end

local function rootOf(m: any): BasePart?
	if typeof(m) == "Instance" and m:IsA("Model") then
		return m:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	return nil
end

local HEAVY = { Punch3 = 1, Kick = 1, Elbow = 0.6, Slam = 1, Parry = 0.3 }

local function onHit(d: { [string]: any })
	local me = player.Character
	local att, vic = d.a :: Model?, d.v :: Model?
	local move = tostring(d.m)
	local heavy = (HEAVY :: any)[move] or 0
	local pos = typeof(d.p) == "Vector3" and d.p or (rootOf(vic) and (rootOf(vic) :: BasePart).Position) or Vector3.zero
	local dir = if typeof(d.d) == "Vector3" then d.d else Vector3.new(0, 0, -1)
	local vroot = rootOf(vic)
	if d.parry then
		ArenaFx.sound("parry", vroot, 0.7)
		ArenaFx.spark(pos, true, T.CYAN)
		ArenaAnim.play(att, "Parry")
		if vic == me then
			ArenaFx.shake(0.25, 0.2)
		end
		return
	end
	ArenaAnim.hitStop(att, move)
	ArenaAnim.hitStop(vic, move)
	if not d.b then
		ArenaAnim.hit(vic, dir, heavy)
	end
	ArenaFx.sound(if heavy >= 1 then "heavy" else "punch", vroot, if d.b then 0.35 else 0.7, if d.b then 1.3 else 1)
	ArenaFx.spark(pos, heavy >= 1, if d.b then T.CYAN else nil)
	if att == me then
		task.delay(if heavy >= 1 then 0.08 else 0.05, ArenaFx.shake, if heavy >= 1 then 0.3 else 0.12, 0.15)
		ArenaHud.traded(vic)
	elseif vic == me then
		task.delay(0.05, ArenaFx.shake, 0.15 + 0.25 * heavy, 0.2)
		ArenaFx.hurt(if d.b then 0.3 else 0.6 + 0.4 * heavy)
		ArenaFx.haptic(0.4, 80)
		ArenaHud.traded(att)
	end
end

function ArenaClient.start()
	local remote = Net.event(Net.Names.Arena)
	local gui = ArenaHud.build()
	ArenaHud.ask = function(kind: string, arg: any?)
		remote:FireServer(kind, arg)
	end
	ArenaFx.start(gui)
	ArenaMenus.start(gui)
	ArenaMenus.ask = ArenaHud.ask
	ArenaHud.onMenu = ArenaMenus.open
	ArenaAnim.start()
	ArenaHud.start()
	local h = ArenaClient.handlers
	h.Profile = function(a)
		ArenaHud.setProfile(a)
		ArenaMenus.setProfile(a)
	end
	h.Cash = function(a)
		ArenaHud.cash(tonumber(a.n) or 0, a.why)
	end
	h.Toast = function(a)
		ArenaHud.toast(tostring(a.text), a.color)
		if a.big then
			ArenaFx.banner(tostring(a.text), T.GOLD, 1.6)
			ArenaFx.sound("crowd", nil, 0.5)
		end
	end
	h.Pop = function(a)
		if typeof(a.p) == "Vector3" then
			ArenaFx.pop(a.p, tostring(a.t), Color3.fromHex(tostring(a.c or "FFFFFF")), 0.9)
		end
	end
	h.Swing = function(a)
		if a.a ~= player.Character then
			ArenaAnim.play(a.a, tostring(a.m))
			local r = rootOf(a.a)
			if r then
				ArenaFx.sound("whoosh", r, 0.25, if a.m == "Kick" then 0.8 else 1.1)
			end
		end
	end
	h.Windup = function(a)
		ArenaAnim.windup(a.a, tonumber(a.t) or 0.6)
		local r = rootOf(a.a)
		if r then
			ArenaFx.pop(r.Position + Vector3.new(0, 5, 0), "!", T.GOLD, 1.3)
		end
	end
	h.Dodge = function(a)
		if a.a ~= player.Character then
			ArenaAnim.play(a.a, "Dodge")
		end
	end
	h.Hit = onHit
	h.Knock = function(a)
		if typeof(a.dv) == "Vector3" then
			ArenaHud.knock(a.dv, tonumber(a.stun) or 0.2)
		end
	end
	h.KO = function(a)
		ArenaFx.ko(a)
		if type(a.fx) == "string" and a.fx ~= "Stars" then
			ArenaMenus.koFx(a.fx, a.v)
		end
	end
	h.Daily = function(a)
		ArenaMenus.setDaily(a)
	end
	h.Slam = function(a)
		if a.a ~= player.Character then
			ArenaAnim.play(a.a, "Slam")
		end
		local r = rootOf(a.v)
		if r then
			ArenaFx.sound("whoosh", r, 0.5, 0.7)
		end
	end
	h.SlamLand = function(a)
		if typeof(a.p) ~= "Vector3" then
			return
		end
		ArenaFx.dustRing(a.p)
		ArenaFx.sound("slam", rootOf(a.v), 0.9)
		local me = player.Character
		local myRoot = rootOf(me)
		if myRoot and (myRoot.Position - a.p).Magnitude < 40 then
			ArenaFx.shake(0.6, 0.25)
			ArenaFx.banner("SLAM!", T.RED, 0.8)
		end
	end
	h.Finish = function(a)
		local r = rootOf(a.v)
		if r then
			ArenaFx.sound("heavy", r, 0.9, 0.7)
			ArenaFx.dustRing(r.Position)
			ArenaFx.pop(r.Position + Vector3.new(0, 4, 0), "FINISHED", T.GOLD, 1.4)
		end
		local me = player.Character
		if a.a == me then
			ArenaFx.banner("FINISHED!", T.GOLD, 1.2)
			ArenaFx.shake(0.4, 0.2)
		elseif a.v == me then
			ArenaFx.banner("FINISHED BY " .. string.upper(tostring(a.an or "")), T.RED, 1.4)
		end
	end
	h.GetUp = function(a)
		if a == nil then
			ArenaHud.getUp()
			return
		end
		if typeof(a.v) == "Instance" then
			ArenaFx.blink(a.v, tonumber(a.t) or 1.5)
		end
	end
	h.Lesson = function(a)
		ArenaHud.lesson(a)
	end
	h.LessonCount = function(a)
		ArenaHud.lessonCount(tonumber(a.count) or 0, tonumber(a.need) or 1)
	end
	h.LessonTick = function(_a)
		ArenaHud.lessonTick()
	end
	h.LessonDone = function(a)
		ArenaHud.lessonDone(a.skipped == true)
	end
	remote.OnClientEvent:Connect(function(kind: unknown, arg: any)
		if type(kind) ~= "string" then
			return
		end
		local fn = h[kind]
		if fn then
			local ok, err = pcall(fn, if type(arg) == "table" then arg else arg)
			if not ok then
				warn("[ArenaClient] " .. kind .. ": " .. tostring(err))
			end
		end
	end)
	player.CharacterAdded:Connect(function(character)
		local cam = workspace.CurrentCamera
		local hum = character:WaitForChild("Humanoid", 10)
		if cam and hum then
			cam.CameraType = Enum.CameraType.Custom
			cam.CameraSubject = hum :: Humanoid
		end
	end)
	snow()
	remote:FireServer("Hello")
end

return ArenaClient
