--!strict
-- LeaveReport (29 Nov 2026): one read-only run that compares visit records (DataStore Session_v1, SessionStats) of the
-- versions from NEW_FROM on with the ones before. Run it in Studio Edit (command bar or the MCP's execute_luau) with
-- "Enable Studio Access to API Services" on. Never writes. The owner and test visits are left out.
-- Per band: visits, gone within 60 s, played 5+ min, median minutes, load -> first shot, first knock-over, stopped at
-- stage 3 (1-3 KO's), used a lab creature, phone fps p50 / p5, phone memory, visits with script errors.

local NEW_FROM = "0.82.6" -- the first version to count as new (string compare, as SessionStats writes it)
local SINCE_HOURS = 48
local MAX_READ = 300

local store = game:GetService("DataStoreService"):GetDataStore("Session_v1")
local since = os.time() - SINCE_HOURS * 3600
local CREATURES = { Spider = true, Frog = true, Plant = true, Chicken = true, Whale = true, Washer = true, Vacuum = true, Mole = true, Slingshot = true }

local keys = {}
local pages = store:ListKeysAsync(nil, 100)
local t0 = os.clock()
while os.clock() - t0 < 20 do
	for _, key in pages:GetCurrentPage() do
		local uid, at = string.match(key.KeyName, "^(%d+)_(%d+)$")
		if at and tonumber(at) :: number >= since and tonumber(uid) ~= game.CreatorId then
			table.insert(keys, key.KeyName)
		end
	end
	if pages.IsFinished or #keys >= MAX_READ then
		break
	end
	pages:AdvanceToNextPageAsync()
end

type Band = { n: number, short: number, five: number, secs: { number }, shot: { number }, ko: { number }, stage3: number, creature: number, fps50: { number }, fps5: { number }, mem: { number }, errs: number }
local bands: { [string]: Band } = {}
local left = math.min(#keys, MAX_READ)
for i = 1, left do
	local k = keys[i]
	task.spawn(function()
		local ok, r = pcall(store.GetAsync, store, k)
		if ok and type(r) == "table" and not r.owner and not r.test then
			local name = if tostring(r.v) >= NEW_FROM then "new" else "old"
			local b = bands[name] or { n = 0, short = 0, five = 0, secs = {}, shot = {}, ko = {}, stage3 = 0, creature = 0, fps50 = {}, fps5 = {}, mem = {}, errs = 0 }
			bands[name] = b
			local played = math.max(0, (r.left or 0) - (r.frame0 or 0))
			b.n += 1
			if played < 60 then
				b.short += 1
			end
			if played >= 300 then
				b.five += 1
			end
			table.insert(b.secs, played)
			if type(r.firstShot) == "number" and type(r.loadedAt) == "number" and r.loadedAt < 1e6 then
				table.insert(b.shot, r.firstShot - r.loadedAt)
			end
			if type(r.firstKnockAt) == "number" then
				table.insert(b.ko, r.firstKnockAt)
			end
			if r.stage == 3 then
				b.stage3 += 1
			end
			if (r.errs or 0) > 0 then
				b.errs += 1
			end
			if type(r.used) == "table" then
				for used in r.used do
					if CREATURES[used] then
						b.creature += 1
						break
					end
				end
			end
			if r.plat == "phone" then
				if r.fpsP50 then
					table.insert(b.fps50, r.fpsP50)
				end
				if r.fpsP5 then
					table.insert(b.fps5, r.fpsP5)
				end
				if r.memMb then
					table.insert(b.mem, r.memMb)
				end
			end
		end
		left -= 1
	end)
end
local w = os.clock()
while left > 0 and os.clock() - w < 20 do
	task.wait(0.1)
end

local function med(list: { number }): number
	if #list == 0 then
		return -1
	end
	table.sort(list)
	return list[math.ceil(#list / 2)]
end
local function pct(n: number, of: number): number
	return if of == 0 then 0 else math.floor(n / of * 100 + 0.5)
end
local lines = {}
for _, name in { "old", "new" } do
	local b = bands[name]
	if b then
		table.insert(lines, string.format(
			"%s (v %s %s): %d visits | gone <60s %d%% | 5min+ %d%% | median %.1f min | load->shot %.0fs | first KO %.0fs | stop at 1-3 KO %d%% | used creature %d%% | phone fps %d/%d mem %d MB | errors %d%%",
			name, if name == "new" then ">=" else "<", NEW_FROM, b.n, pct(b.short, b.n), pct(b.five, b.n), med(b.secs) / 60, med(b.shot), med(b.ko),
			pct(b.stage3, b.n), pct(b.creature, b.n), med(b.fps50), med(b.fps5), med(b.mem), pct(b.errs, b.n)))
	end
end
local text = table.concat(lines, "\n")
print(text)
return text
