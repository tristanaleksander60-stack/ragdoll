--!strict
-- CALM SCREEN (7 Dec, T.CALM_UI, owner: "when you are finished there must be no UI on your screen; the HUD only shows
-- with fists up or down"). While you are down, finished (the replay), or the respawn flight is running ("IntroCam"),
-- every ScreenGui in PlayerGui goes off except the ones that ARE that moment (KEEP: the get-up button, the KO look,
-- the replay, the eyes, the flight's flash and lock, the first-person arms, Roblox's own touch/chat).
-- Replaces: ArenaGetUp turning only the HUD off while down; the kill feed, menus, notices and other systems'
-- screens stayed up, and the HUD came back at the new body while the flight was still running.
-- A screen someone turns on while it is calm is held off and comes back when the calm ends.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"):WaitForChild("ArenaTuning"))

local ArenaCalm = {}

local player = Players.LocalPlayer

local KEEP = {
	GetUp = true,
	KoLook = true,
	Replay = true,
	KnockedEyes = true,
	RespawnFlash = true,
	IntroLock = true,
	ArenaViewmodelGui = true,
	Rocked = true,
	BoneCam = true,
	TouchGui = true,
	Chat = true,
	BubbleChat = true,
	Freecam = true,
}

local hud: ScreenGui? = nil
local calm = false
local finished = false -- (from FINISHED until the respawn flight ends)
local busy = false
local wanted: { [ScreenGui]: boolean } = {}
local watched: { [ScreenGui]: boolean } = {}

local function hold(g: ScreenGui)
	if g.Enabled then
		wanted[g] = true
		busy = true
		g.Enabled = false
		busy = false
	end
end

local function watch(g: Instance)
	if not g:IsA("ScreenGui") or KEEP[g.Name] or watched[g] then
		return
	end
	local sg = g :: ScreenGui
	watched[sg] = true
	sg:GetPropertyChangedSignal("Enabled"):Connect(function()
		if calm and not busy then
			hold(sg)
		end
	end)
	sg.AncestryChanged:Connect(function()
		if not sg.Parent then
			watched[sg] = nil
			wanted[sg] = nil
		end
	end)
	if calm then
		hold(sg)
	end
end

local function update()
	local h = hud
	local on = finished
		or player:GetAttribute("IntroCam") == true
		or (h ~= nil and h:GetAttribute("Down") == true)
	if on == calm then
		return
	end
	calm = on
	if on then
		for g in watched do
			hold(g)
		end
	else
		for g in wanted do
			if g.Parent then
				busy = true
				g.Enabled = true
				busy = false
			end
		end
		table.clear(wanted)
	end
end

-- true while the screen is calm (ArenaPayback hides its marker then too)
function ArenaCalm.on(): boolean
	return calm
end

-- you were finished: calm until the respawn flight is over (or a few seconds into a new body without one)
function ArenaCalm.finished()
	if not (T :: any).CALM_UI then
		return
	end
	finished = true
	update()
end

function ArenaCalm.start(gui: ScreenGui)
	if not (T :: any).CALM_UI then
		return
	end
	hud = gui
	local pg = gui.Parent :: Instance
	for _, c in pg:GetChildren() do
		watch(c)
	end
	pg.ChildAdded:Connect(watch)
	gui:GetAttributeChangedSignal("Down"):Connect(update)
	local flying = false
	player:GetAttributeChangedSignal("IntroCam"):Connect(function()
		local now = player:GetAttribute("IntroCam") == true
		if flying and not now then
			finished = false -- (the flight is over: you are back)
		end
		flying = now
		update()
	end)
	player.CharacterAdded:Connect(function(char)
		if not finished then
			return
		end
		-- (no flight for this body, e.g. back in the lesson: the calm ends on its own)
		task.delay(T.CALM_NO_FLIGHT, function()
			if finished and player.Character == char and player:GetAttribute("IntroCam") ~= true then
				finished = false
				update()
			end
		end)
	end)
	update()
end

return ArenaCalm
