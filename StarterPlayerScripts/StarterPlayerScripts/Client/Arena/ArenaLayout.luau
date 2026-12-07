--!strict
-- SCREEN ZONES (7 Dec, owner: "nothing may overlap on the screen, not even different cards / notifications";
-- T.NO_OVERLAP). Every card and notice that lives in a shared part of the screen holds its zone while it shows:
--   "top"    the band under the cash (y 0.1 - 0.35): the PAYBACK banner + REMATCH, the offer cards (STARTER PACK,
--            NEW GLOVES, OPEN SHOP), the big word banners (FINISHED!, KO ...) and the goal chip
--   "center" the middle: the gold center notices (NEW GLOVES!, LEVEL 4!, NOT ENOUGH CASH)
-- Whoever comes second waits (whenFree) or stays hidden while the zone is busy (busy). A hold tied to an Instance
-- frees itself when that Instance leaves the game. A leaf module: it requires nothing.

local ArenaLayout = {}

local held: { [string]: { [string]: number } } = {}
-- (review fix) which Instance holds each key now: an old card that leaves (a deferred AncestryChanged) must not free
-- the zone for the new card that took its key
local owner: { [string]: Instance? } = {}

local function zone(name: string): { [string]: number }
	local z = held[name]
	if not z then
		z = {}
		held[name] = z
	end
	return z
end

-- hold `zone` under `key` for `seconds` (nil = until free), or for as long as `inst` is in the game
function ArenaLayout.hold(name: string, key: string, seconds: number?, inst: Instance?)
	zone(name)[key] = os.clock() + (seconds or math.huge)
	local id = name .. "/" .. key
	owner[id] = inst
	if inst then
		inst.AncestryChanged:Connect(function(_, parent)
			if parent == nil and owner[id] == inst then
				ArenaLayout.free(name, key)
			end
		end)
	end
end

function ArenaLayout.free(name: string, key: string)
	zone(name)[key] = nil
	owner[name .. "/" .. key] = nil
end

-- true while anyone but `except` holds the zone
function ArenaLayout.busy(name: string, except: string?): boolean
	local t = os.clock()
	for key, untilT in zone(name) do
		if key ~= except then
			if untilT > t then
				return true
			end
			zone(name)[key] = nil
		end
	end
	return false
end

-- run `fn` once nobody but `except` holds the zone (checked every 0.15 s); after `maxWait` s it gives up
function ArenaLayout.whenFree(name: string, fn: () -> (), maxWait: number?, except: string?)
	if not ArenaLayout.busy(name, except) then
		fn()
		return
	end
	task.spawn(function()
		local stop = os.clock() + (maxWait or 30)
		while ArenaLayout.busy(name, except) and os.clock() < stop do
			task.wait(0.15)
		end
		if not ArenaLayout.busy(name, except) then
			fn()
		end
	end)
end

return ArenaLayout
