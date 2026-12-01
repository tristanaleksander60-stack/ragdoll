--!strict
-- Boots Ragdoll Sled Crash (Config.SLED_CRASH; Server/Main calls this instead of the lab game's systems). Owns the one
-- remote of the mode, "Sled" (Net): every message from a client is a short command (an allowlisted word and at most
-- one short string), rate-limited per player; nothing a client sends is ever a bone, a point or a coin.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local SledConfig = require(Shared:WaitForChild("Sled"):WaitForChild("SledConfig"))

local SledData = require(script.Parent:WaitForChild("SledData"))
local SledStore = require(script.Parent:WaitForChild("SledStore"))
local SledRounds = require(script.Parent:WaitForChild("SledRounds"))
local SledDaily = require(script.Parent:WaitForChild("SledDaily"))
local SledAnalytics = require(script.Parent:WaitForChild("SledAnalytics"))

local SledMain = {}

local RATE = 6 -- messages a second
local BURST = 10
local KEEP = { Terrain = true, Camera = true, SledMountain = true, Sleds = true }

-- A string argument that is short and plain, or nil.
local function word(x: unknown): string?
	if type(x) == "string" and #x > 0 and #x <= 32 and not string.find(x, "[^%w_]") then
		return x
	end
	return nil
end

local buckets: { [Player]: { tokens: number, at: number } } = {}
local function allowed(player: Player): boolean
	local b = buckets[player]
	local t = os.clock()
	if not b then
		b = { tokens = BURST, at = t }
		buckets[player] = b
	end
	b.tokens = math.min(BURST, b.tokens + (t - b.at) * RATE)
	b.at = t
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

local function moveOldWorld()
	-- The lab game's place-file models are put away for this server only (never deleted, never saved).
	local old = Instance.new("Folder")
	old.Name = "OldWorld"
	old.Parent = ServerStorage
	for _, child in workspace:GetChildren() do
		if not KEEP[child.Name] and not child:IsA("Terrain") and not child:IsA("Camera") and not Players:GetPlayerFromCharacter(child) then
			pcall(function()
				child.Parent = old
			end)
		end
	end
end

local function winterLight()
	Lighting.ClockTime = 14.5
	Lighting.Brightness = 2.4
	Lighting.Ambient = Color3.fromRGB(120, 130, 150)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 165, 190)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.6
	Lighting.GlobalShadows = true
	for _, child in Lighting:GetChildren() do
		if child:IsA("Atmosphere") or child:IsA("Sky") or child:IsA("ColorCorrectionEffect") then
			child:Destroy()
		end
	end
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.32
	atmosphere.Offset = 0.1
	atmosphere.Color = Color3.fromRGB(215, 228, 245)
	atmosphere.Decay = Color3.fromRGB(150, 170, 200)
	atmosphere.Glare = 0.2
	atmosphere.Haze = 1.6
	atmosphere.Parent = Lighting
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "SledColor"
	cc.Saturation = 0.08
	cc.Contrast = 0.06
	cc.TintColor = Color3.fromRGB(245, 250, 255)
	cc.Parent = Lighting
end

local function music()
	if not SledConfig.XMAS or SledConfig.MUSIC_ID == 0 then
		return
	end
	local s = Instance.new("Sound")
	s.Name = "SledMusic"
	s.SoundId = "rbxassetid://" .. SledConfig.MUSIC_ID
	s.Looped = true
	s.Volume = SledConfig.MUSIC_VOLUME
	s.Parent = SoundService
	s:Play()
end

function SledMain.start()
	workspace:SetAttribute("SledCrash", true)
	if SledConfig.MOVE_OLD_WORLD then
		moveOldWorld()
	end
	winterLight()
	music()
	local remote = Net.event(Net.Names.Sled)
	local function send(player: Player, kind: string, arg: any)
		if player.Parent == Players then
			remote:FireClient(player, kind, arg)
		end
	end
	SledRounds.send = send
	SledRounds.broadcast = function(kind: string, arg: any)
		remote:FireAllClients(kind, arg)
	end
	SledStore.send = send
	SledData.changed = function(player: Player)
		SledStore.push(player)
	end
	SledDaily.onTop = function(top)
		remote:FireAllClients("Board", top)
	end

	SledAnalytics.start()
	SledData.start()
	SledStore.start()
	SledRounds.start()
	SledDaily.start(function()
		local c = SledRounds.course()
		return c and c.boardPart
	end)

	remote.OnServerEvent:Connect(function(player: Player, kind: unknown, arg: unknown)
		if type(kind) ~= "string" or not allowed(player) then
			return
		end
		if kind == "Hello" then
			SledRounds.hello(player)
			SledStore.push(player)
		elseif kind == "Again" then
			SledRounds.again(player)
		elseif kind == "Bail" then
			SledRounds.bail(player)
		elseif kind == "Buy" then
			local key = word(arg)
			if key and SledConfig.SHOP then
				SledStore.buy(player, key)
			end
		elseif kind == "BuyTier" then
			local id = word(arg)
			if id and SledConfig.SHOP then
				SledStore.buyTier(player, id)
			end
		elseif kind == "EquipLook" or kind == "EquipSkin" or kind == "EquipTier" then
			local id = word(arg)
			if id then
				SledStore.equip(player, if kind == "EquipLook" then "look" elseif kind == "EquipSkin" then "skin" else "tier", id)
			end
		elseif kind == "Advent" then
			SledStore.openAdvent(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		buckets[p] = nil
	end)
end

return SledMain
