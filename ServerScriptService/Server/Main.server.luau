--!strict
-- Server bootstrap. Systems are required from here in a fixed order.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Round 4, M10: Shift is the sprint key, never Roblox's mouse lock (set before anyone joins).
game:GetService("StarterPlayer").EnableMouseLockOption = false

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Log = require(Shared:WaitForChild("Log"))
if (Config :: any).ARENA then
	-- RAGDOLL FIGHTS (owner 1 Dec 2026): only Purchases (the one ProcessReceipt) and the fighting game start; the lab stays
	-- in the place, switched off (Systems/Arena/ArenaWorld moves its world away for this server only).
	local ArenaSystems = script.Parent:WaitForChild("Systems")
	local arenaSafe = require(Shared:WaitForChild("SafeStart")).new(function(failedList: string)
		workspace:SetAttribute("BootFailed", failedList)
	end)
	arenaSafe("Purchases", function() require(ArenaSystems:WaitForChild("Purchases")).start() end)
	arenaSafe("ArenaMain", function() require(ArenaSystems:WaitForChild("Arena"):WaitForChild("ArenaMain")).start() end)
	return
end
if (Config :: any).SLED_CRASH then
	-- RAGDOLL SLED CRASH [XMAS] (owner spec, 1 Dec 2026): the sled game instead of the lab game. Only Purchases (the one
	-- ProcessReceipt and its owed orders) and the sled systems start; the lab's systems stay in the place, switched off.
	local SledSystems = script.Parent:WaitForChild("Systems")
	local sledSafe = require(Shared:WaitForChild("SafeStart")).new(function(failedList: string)
		workspace:SetAttribute("BootFailed", failedList)
	end)
	sledSafe("Purchases", function() require(SledSystems:WaitForChild("Purchases")).start() end)
	sledSafe("SledMain", function() require(SledSystems:WaitForChild("Sled"):WaitForChild("SledMain")).start() end)
	return
end
do
	-- (THE FINISH LINE, a clean console: two remotes a client waits for at its start were made seconds later by their
	-- systems ("Infinite yield possible" on Trial and NpcCommand); they exist from the first moment now)
	local Net = require(Shared:WaitForChild("Net")) :: any
	for _, name in { "Trial", "NpcCommand", "Weapons" } do
		if Net.Names[name] then
			pcall(Net.event, Net.Names[name])
		end
	end
end

local Systems = script.Parent:WaitForChild("Systems")
local FxService = require(Systems:WaitForChild("FxService"))
local VitalsService = require(Systems:WaitForChild("VitalsService"))
local DummyControl = require(Systems:WaitForChild("DummyControl"))
local ToyService = require(Systems:WaitForChild("ToyService"))
local OnboardingService = require(Systems:WaitForChild("OnboardingService"))
local HitService = require(Systems:WaitForChild("HitService"))
local Lab = require(Systems:WaitForChild("Lab"))
local BuildService = require(Systems:WaitForChild("BuildService"))
local BuildStore = require(Systems:WaitForChild("BuildStore"))
local PlayerRagdoll = require(Systems:WaitForChild("PlayerRagdoll"))
local Playground = require(Systems:WaitForChild("Playground"))
local Purchases = require(Systems:WaitForChild("Purchases"))
local EventService = require(Systems:WaitForChild("EventService"))
local LoadoutStore = require(Systems:WaitForChild("LoadoutStore"))
local HeldService = require(Systems:WaitForChild("HeldService"))
local CrowdService = require(Systems:WaitForChild("CrowdService"))
local WorldMaps = require(Systems:WaitForChild("WorldMaps"))
local ProgressService = require(Systems:WaitForChild("ProgressService"))
local LeaderboardService = require(Systems:WaitForChild("LeaderboardService"))
local ChristmasService = require(Systems:WaitForChild("ChristmasService"))
local AdminService = require(Systems:WaitForChild("AdminService"))
local MinigameService = require(Systems:WaitForChild("MinigameService"))
local FriendsService = require(Systems:WaitForChild("FriendsService"))
local HordeService = require(Systems:WaitForChild("HordeService"))
local StreamerService = require(Systems:WaitForChild("StreamerService"))
local Metrics = require(Systems:WaitForChild("Metrics"))
local MoneyService = require(Systems:WaitForChild("MoneyService"))
local WeaponShop = require(Systems:WaitForChild("WeaponShop"))

local log = Log.new("Boot")
log.info(string.format("%s %s (phase %d) server started", Config.GameName, Config.Version, Config.Phase))
-- (V8-6.2: the build stamp, tools/stamp.pl: which commit this server runs.)
pcall(function()
	local stamp = require(script.Parent:WaitForChild("BuildStamp", 5)) :: any
	log.info(string.format("build %s (%s)", tostring(stamp.commit), tostring(stamp.made)))
	workspace:SetAttribute("Build", stamp.commit)
end)

-- V8-0.9 (safe boot): every system starts under pcall (Shared\SafeStart), so one error no longer
-- stops the systems after it (saving above all). A failure is listed in workspace attribute
-- BootFailed. Purchases starts first: it needs nothing else, and receipts for products not yet
-- registered come back later (NotProcessedYet).
local safe = require(Shared:WaitForChild("SafeStart")).new(function(failedList: string)
	workspace:SetAttribute("BootFailed", failedList)
end)
-- (23 Nov 2026, bug: with ONLY_LAB_DUMMIES the horde and the chase are off, so their remotes never existed; the client waited
-- for Horde for ever and nothing after MinigameHud started: gamepad, likes, weapons catalog.) Made whatever is on.
for _, name in { "Horde", "Chase", "Terminal" } do
	local NetM = require(Shared:WaitForChild("Net")) :: any
	if NetM.Names[name] then
		NetM.event(NetM.Names[name])
	end
end
do -- (23 Nov 2026, fps: a leftover car far off the map, 657 pieces nobody sees.)
	local leftover = workspace:FindFirstChild("CarPreview")
	if leftover then
		leftover:Destroy()
	end
end
safe("SmoothBodyV6", function() -- RAGDOLL_10 v6 (APPROVED): the imported body (File > Import 3D > mannequin_v6.fbx) lands in workspace; give it to the clients with its baked colour map
	local m = workspace:FindFirstChild("mannequin_v6")
	local RS = game:GetService("ReplicatedStorage")
	if m and m:IsA("Model") and m:FindFirstChildWhichIsA("MeshPart", true) and not RS:FindFirstChild("SmoothBodyV6") then
		local mesh = m:FindFirstChildWhichIsA("MeshPart", true) :: MeshPart
		if not mesh:FindFirstChildWhichIsA("SurfaceAppearance") then
			local sa = Instance.new("SurfaceAppearance")
			sa.ColorMap = "rbxassetid://127740164602654" -- art/models/mannequin/mannequin_v6_color.png (grey x AO, chest plate, marks, soles)
			sa.Parent = mesh
		end
		m.Name = "SmoothBodyV6"
		m.Parent = RS
	end
end)
safe("SmoothBodyV3", function() -- RAGDOLL_10 THE LOOK: a freshly imported chunky body (File > Import 3D > mannequin_v3.fbx) lands in workspace; give it to the clients with its baked colour map
	local m = workspace:FindFirstChild("mannequin_v3")
	local RS = game:GetService("ReplicatedStorage")
	if m and m:IsA("Model") and m:FindFirstChildWhichIsA("MeshPart", true) and not RS:FindFirstChild("SmoothBodyV3") then
		local mesh = m:FindFirstChildWhichIsA("MeshPart", true) :: MeshPart
		if not mesh:FindFirstChildWhichIsA("SurfaceAppearance") then
			local sa = Instance.new("SurfaceAppearance")
			sa.ColorMap = "rbxassetid://73200573469938" -- art/models/mannequin/mannequin_v3_color.png (vertex colours x AO, baked)
			sa.Parent = mesh
		end
		m.Name = "SmoothBodyV3"
		m.Parent = RS
	end
end)
safe("SmoothBodyV2", function() -- F89: a freshly imported slim body (File > Import 3D > mannequin_v2.fbx) lands in workspace; give it to the clients
	local m = workspace:FindFirstChild("mannequin_v2")
	if m and m:IsA("Model") and m:FindFirstChildWhichIsA("MeshPart", true) and not game:GetService("ReplicatedStorage"):FindFirstChild("SmoothBodyV2") then
		m.Name = "SmoothBodyV2"
		m.Parent = game:GetService("ReplicatedStorage")
	end
end)
safe("Purchases", function() Purchases.start() end)
safe("WhaleSpout", function() require(Systems:WaitForChild("WhaleSpout")).start() end) -- 3.26: the big pool's whale spouts ragdolls sky-high and tail-slaps (Config.WHALE_10) -- the one ProcessReceipt; finds out whether orders live in a DataStore
safe("TargetRun", function() require(Systems:WaitForChild("TargetRun")).start() end) -- 3.31: a 30 s timed run on the archery target (Config.TARGET_RUN)
safe("PerfReport", function() require(Systems:WaitForChild("PerfReport")).start() end) -- LAG-FREE 2 items 0-1: live FPS numbers per device, and the server follows each device's level
safe("CrudeHumor", function() require(Systems:WaitForChild("CrudeHumor")).start() end) -- MILD_EXTRAS A: the crude humour pack (Config.CRUDE_HUMOR)
safe("BooMask", function() require(Systems:WaitForChild("BooMask")).start() end) -- MILD_EXTRAS C3: BOO a ragdoll from behind (Config.BOO_MASK)
safe("PlayerCPR", function() require(Systems:WaitForChild("PlayerCPR")).start() end) -- 3.34: your own CPR on a down ragdoll, a rhythm game (Config.PLAYER_CPR)
safe("ControlsDress", function() require(Systems:WaitForChild("ControlsDress")).start() end) -- C10 part 2: the machines' controls onto the kit (Config.CONTROLS_DRESS)
safe("WheelchairRide", function() require(Systems:WaitForChild("WheelchairRide")).start() end) -- row 14: a ragdoll rides a wheelchair, PUSH it, it falls out on a crash (Config.WHEELCHAIR_RIDE)
safe("BoxingMatch", function() require(Systems:WaitForChild("BoxingMatch")).start() end) -- 3.18: START A FIGHT in the boxing ring, pick the winner (Config.BOXING_MATCH)
safe("AdventService", function() require(Systems:WaitForChild("AdventService")).start() end) -- AUDIT 27 Nov 2: the Christmas advent calendar (Config.ADVENT)
safe("PassLint", function() require(Systems:WaitForChild("PassLint")).run() end) -- AUDIT 27 Nov 1: every pass on sale reaches a live feature
safe("PurchaseChat", function() require(Systems:WaitForChild("PurchaseChat")).start() end) -- (V11 B7) Robux purchases in chat on every server
safe("TerrainClear", function() if (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")) :: any).KEEP_CLEAR then require(Systems:WaitForChild("TerrainClear")).start() end end) -- KEEP_CLEAR: buildings tagged KeepTerrainClear stand in an open terraced site, never inside a hill
safe("BenchService", function() require(Systems:WaitForChild("BenchService")).start() end) -- benches the lab's ragdolls sit on
safe("BikeService", function() require(Systems:WaitForChild("BikeService")).start() end) -- a ragdoll rides the bike
safe("Newspaper", function() require(Systems:WaitForChild("Newspaper")).start() end) -- 24 Nov 2026: one ragdoll carries a newspaper
safe("FirstAid", function() require(Systems:WaitForChild("FirstAid")).start() end) -- 24 Nov 2026: ragdolls help the hurt ones
safe("Mourning", function() require(Systems:WaitForChild("Mourning")).start() end) -- (V11 item 13) ragdolls mourn the dead and try CPR
safe("GuardDog", function() require(Systems:WaitForChild("GuardDog")).start() end) -- GUARD_DOG: whistle the dog, tap a limb, it bites
safe("MachineDemos", function() require(Systems:WaitForChild("MachineDemos")).start() end) -- F19: machine demos with real ragdolls
safe("Watchers", function() require(Systems:WaitForChild("Watchers")).start() end) -- OVERVIEW 0.7: a watcher at every machine
safe("MapMachines", function() require(Systems:WaitForChild("MapMachines")).start() end) -- map round 3: the gyro cage and the shredder work
safe("RoadWalkers", function() require(Systems:WaitForChild("RoadWalkers")).start() end) -- OVERVIEW 1c: groups walk the roads and chat
safe("BrickWall", function() require(Systems:WaitForChild("BrickWall")).start() end) -- OVERVIEW 1d: the crash wall breaks brick by brick
safe("RagdollNav", function() require(Systems:WaitForChild("RagdollNav")).start() end) -- OVERVIEW 0.95: ragdolls walk real paths round things
safe("Unstick", function() require(Systems:WaitForChild("Unstick")).start() end) -- F32: belt walls + unstick ragdolls from trees and walls
safe("RagdollDirector", function() require(Systems:WaitForChild("RagdollDirector")).start() end) -- OVERVIEW 0.1 B: far ragdolls parked (no simulation cost)
safe("PathSwap", function() require(Systems:WaitForChild("PathSwap")).start() end) -- F90: a path walker near you in view becomes a real ragdoll (never fades)
safe("LaunchPads", function() require(Systems:WaitForChild("LaunchPads")).start() end) -- F57: the launch pads launch cars and ragdolls
safe("TowerCam", function() require(Systems:WaitForChild("TowerCam")).start() end) -- F67: Invisicam inside the tower
safe("NearbyTwo", function() require(Systems:WaitForChild("NearbyTwo")).start() end) -- 0.1566: the 2 close by
safe("PickOut", function() require(Systems:WaitForChild("PickOut")).start() end) -- F47: a helper picks the bullets out after a ragdoll wakes
safe("Personas", function() require(Systems:WaitForChild("Personas")).start() end) -- P1: curious, scared, hero and chill ragdolls react to shots
safe("GoldenRun", function() require(Systems:WaitForChild("GoldenRun")).start() end) -- T1: the golden ragdoll at about 2:00
safe("DropScore", function() require(Systems:WaitForChild("DropScore")).start() end) -- 3.2: fall height scores by the tower
safe("FanMachine", function() require(Systems:WaitForChild("FanMachine")).start() end) -- 3.4: the giant fan's dial, roar and score
safe("AnimalCove", function() require(Systems:WaitForChild("AnimalCove")).start() end) -- 3.27-3.29: the bear, the crocodiles and the T-rex come alive
safe("BackToSpawn", function() require(Systems:WaitForChild("BackToSpawn")).start() end) -- F80: BACK TO SPAWN
safe("SwimService", function() require(Systems:WaitForChild("SwimService")).start() end) -- F78: ragdolls in the real water
safe("MechArms", function() require(Systems:WaitForChild("MechArms")).start() end) -- mechanical arms to tear ragdolls apart
-- V8-1.7 (phone diet): with the birds off, their models leave ReplicatedStorage (every client loaded
-- them for nothing); Config.BIRDS on brings them back at the next server start.
safe("BirdModels", function()
	local birds = game:GetService("ReplicatedStorage"):FindFirstChild("BirdModels")
	if birds and not (Config :: any).BIRDS then
		birds.Parent = game:GetService("ServerStorage")
	end
end)

-- Round 5, phase 00: one record per visit (Session_v1) for the first-minute numbers.
safe("AimService", function() require(Systems:WaitForChild("AimService")).start() end) -- the gun follows the mouse, for everyone to see (round 5)
local SessionStats = require(Systems:WaitForChild("SessionStats"))
SessionStats.hasLab = function(player: Player): boolean
	return Lab.plotIndex(player) ~= nil
end
safe("SessionStats", function() SessionStats.start() end)
safe("StuntScore", function() require(Systems:WaitForChild("StuntScore")).start() end) -- V8-1.1: the CRASH score of your own flights
safe("DummySpawn", function() require(Systems:WaitForChild("DummySpawn")).start() end) -- V8-2.5: spawn a dummy of a type where you aim
safe("OutOfBounds", function() require(Systems:WaitForChild("OutOfBounds")).start() end) -- V9-0ab: off any map: home to your lab
safe("MapBoard", function() require(Systems:WaitForChild("MapBoard")).start() end) -- V9-0e: the Map Board and the ring portals
safe("NoNeon", function() if (require(game:GetService("ReplicatedStorage").Shared.Config) :: any).NO_NEON then require(game:GetService("ReplicatedStorage").Shared.NoNeon).start(6) end end) -- V9-NOW 18: no decorative neon glow
safe("LabGuide", function() require(Systems:WaitForChild("LabGuide")).start() end) -- V9-2b: the feed terminals' presses
safe("ExperimentService", function() require(Systems:WaitForChild("ExperimentService")).start() end) -- phase 1: Experiment cards (Shared\Experiments)
safe("EconomyService", function() require(Systems:WaitForChild("EconomyService")).start() end) -- phase 2: bolts, bone journal, daily experiments, codes
safe("PartyService", function() require(Systems:WaitForChild("PartyService")).start() end) -- phase 3: Prank Party shared experiment cards
safe("FxService", function() FxService.start() end)
safe("VitalsService", function() VitalsService.start() end) -- blood, pulse and wounds (round 2, N2)
safe("DummyControl", function() DummyControl.start() end)
DummyControl.onShatter = FxService.shatter
safe("ToyService", function() ToyService.start() end)
safe("OnboardingService", function() OnboardingService.start() end)
safe("HitService", function() HitService.start() end)
safe("LoadoutStore", function() LoadoutStore.start() end)
safe("HeldService", function() HeldService.start() end)
safe("Lab", function() Lab.build() end)
safe("BuildService", function() BuildService.start() end)
safe("BuildStore", function() BuildStore.start() end)
safe("PlayerRagdoll", function() PlayerRagdoll.start() end)
safe("PlayerGrab", function() require(Systems:WaitForChild("PlayerGrab")).start() end) -- grab and throw other players in the plaza
safe("Playground", function() Playground.build(workspace:GetAttribute("LabOrigin") or Vector3.zero, "Plaza") end) -- the plaza's own
safe("Lab", function() Lab.setPlaygroundBuilder(Playground.build) end) -- and one in every lab once someone owns it
safe("WorldMaps", function() WorldMaps.build(workspace:GetAttribute("LabOrigin") or Vector3.zero) end) -- the places (before their crowds)
safe("MapActivities", function() require(Systems:WaitForChild("MapActivities")).start(WorldMaps.folder() or workspace) end) -- v3: the open-air maps' launchers
safe("GroundGuard", function() require(Systems:WaitForChild("GroundGuard")).start() end) -- v4 A2: lifts buried bodies onto the ground
safe("DropSpots", function() require(Systems:WaitForChild("DropSpots")).start() end) -- FIXES_28NOV 4: DROP HERE at every machine (a scan per lab)
safe("NpcCommand", function() require(Systems:WaitForChild("NpcCommand")).start() end) -- v4 B4: talk to NPCs and command them
safe("LabZones", function() require(Systems:WaitForChild("LabZones")).start() end) -- v4 C1: today's machine and NEW tags follow the UTC day
do -- LOOK_V3: grass, hills and trees round the labs (after WorldMaps: it repaints the baseplate)
	local ok, err = pcall(function()
		require(Systems:WaitForChild("Landscape")).build(workspace:GetAttribute("LabOrigin") or Vector3.zero, Lab.PLOT_SPACING, Lab.PLOT_COUNT)
	end)
	if not ok then
		warn("[Landscape] " .. tostring(err))
	end
end
safe("MapShopService", function() require(Systems:WaitForChild("MapShopService")).start(workspace:GetAttribute("LabOrigin") or Vector3.zero) end) -- V6-7: showcase booths and the map items' effects
safe("ShopModels", function() require(Systems:WaitForChild("ShopModels")).start() end) -- V9-0i: the SHOP's 3D models for the screens
safe("PathBuilder", function() require(Systems:WaitForChild("PathBuilder")).start(workspace:GetAttribute("LabOrigin") or Vector3.zero) end) -- V7-2: paths on the plaza and the open-air maps
-- A trip to a room counts towards the day's goals (round 3, M9).
WorldMaps.onTrip = function(player: Player, landed: string)
	local place = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Places")).byId[landed]
	if place and place.slot > 0 then
		require(Systems:WaitForChild("ProgressService")).goal(player, "Trips", 1)
	end
end
safe("CrowdService", function() CrowdService.start(workspace:GetAttribute("LabOrigin") or Vector3.zero) end)
safe("ProgressService", function() ProgressService.start(workspace:GetAttribute("LabOrigin") or Vector3.zero) end) -- takedowns, eggs, hats, the profile
safe("LeaderboardService", function() LeaderboardService.start(workspace:GetAttribute("LabOrigin") or Vector3.zero) end) -- the plaza's four boards (round 3, M6)
safe("LeaderboardService", function() LeaderboardService.buildLabBoards() end) -- and two in every lab, by the spawn (10 Nov 2026)
task.spawn(safe, "ChristmasService", function() ChristmasService.start(workspace:GetAttribute("LabOrigin") or Vector3.zero) end) -- (not waited for: it reads a DataStore) the Christmas theme (round 3, M7)
safe("AdminService", function() AdminService.start() end) -- the owner's own controls (round 3, M7)
safe("ScheduleService", function() require(Systems:WaitForChild("ScheduleService")).start() end) -- the weekly ADMIN SHOW and the free weekend (round 3, M9)
safe("MinigameService", function() MinigameService.boot(workspace:GetAttribute("LabOrigin") or Vector3.zero) end) -- the arena games
safe("FriendsService", function() FriendsService.start() end) -- nukes and pranks between friends, PvP switch, friend boost, joining friends
if not (Config :: any).ONLY_LAB_DUMMIES then safe("HordeService", function() HordeService.boot(workspace:GetAttribute("LabOrigin") or Vector3.zero) end) end -- the co-op horde every 10 minutes
-- (Purchases started first, at the top: V8-0.9.)
safe("EventService", function() EventService.start() end) -- registers its products and claims orders owed from other servers
safe("WeaponShop", function() WeaponShop.start() end) -- weapons for Robux: one product per price tier (round 2, N4)
safe("MoneyService", function() MoneyService.start() end) -- passes, free ULTRA minutes, What's New, admin events
safe("LaunchGift", function() require(Systems:WaitForChild("LaunchGift")).start() end) -- one free weapon egg for everyone while we launch
safe("PlaytimeGifts", function() require(Systems:WaitForChild("PlaytimeGifts")).start() end) -- a weapon egg at 2, 5, 10 and 15 min of play a day
safe("PortalService", function() require(Systems:WaitForChild("PortalService")).start() end) -- portals + the server list (round 5, phase 4)
if not (Config :: any).ONLY_LAB_DUMMIES then safe("VisitorService", function() require(Systems:WaitForChild("VisitorService")).start() end) end -- a living lab: visitor ragdolls try the things (round 5, phase 3)
if not (Config :: any).ONLY_LAB_DUMMIES then safe("ChaseService", function() require(Systems:WaitForChild("ChaseService")).start_() end) end -- NPC Chase: a pack runs at a newer player, with a health bar (round 5)
safe("TrialService", function() require(Systems:WaitForChild("TrialService")).start() end) -- TRY FREE: a locked weapon for 2 min, once a day each (round 5)
safe("SandboxService", function() require(Systems:WaitForChild("SandboxService")).start() end) -- SLOW-MO / REVIVE ALL / RESET in your own lab (round 5)
safe("RewardsService", function() require(Systems:WaitForChild("RewardsService")).start() end) -- REWARDS: the group gift and trophies (round 5)
safe("OfferService", function() require(Systems:WaitForChild("OfferService")).start() end) -- release 0.20.0: Shop.OFFERS products and passes (Shared\Offers)
require(Systems:WaitForChild("BadgeAwards")).start() -- badges (ids in Shared/Badges; 0 = not made yet)
safe("Funnels", function() require(Systems:WaitForChild("Funnels")).start() end) -- 24 Nov 2026: the dashboard funnels
safe("Metrics", function() Metrics.start() end) -- counts for the Creator Dashboard (phase Å)
safe("StreamerService", function() StreamerService.start() end) -- Streamer Mode: gift keys set off fun things (private servers, no lasting value)
safe("Perf", function() require(Systems:WaitForChild("Perf")).start() end) -- 22 Nov 2026: small dressing casts no shadows (lag)
