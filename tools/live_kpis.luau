-- LIVE KPIs (SESSION_TIME_PLAN, 1 Dec 2026). Paste into the Studio MCP execute_luau (Edit) TWICE:
--   1st call: starts ONE background read of the newest visit records (Session_v1) into _G.KPI.
--   2nd call, about 90 s later: prints the table (it says "not ready" once; then wait once more, never poll in a loop).
-- Read only: never writes a DataStore. Set MIN_VERSION to the version you measure.
-- A new read later in the same Studio: run `_G.KPI = nil` first.
local MIN_VERSION = "0.91.1"
local HOURS = 8
local MAX = 300
if not _G.KPI then
	_G.KPI = { ready = false }
	task.spawn(function()
		local store = game:GetService("DataStoreService"):GetDataStore("Session_v1")
		local since = os.time() - HOURS * 3600
		local keys = {}
		local pages = store:ListKeysAsync(nil, 100)
		local t0 = os.clock()
		while os.clock() - t0 < 150 do
			for _, key in pages:GetCurrentPage() do
				local uid, at = string.match(key.KeyName, "^(%d+)_(%d+)$")
				if at and tonumber(at) >= since and tonumber(uid) ~= game.CreatorId then
					table.insert(keys, key.KeyName)
				end
			end
			if pages.IsFinished then
				break
			end
			pages:AdvanceToNextPageAsync()
		end
		local recs = {}
		for i = 1, math.min(#keys, MAX) do
			local ok, r = pcall(store.GetAsync, store, keys[i])
			if ok and type(r) == "table" and not r.owner and not r.test and tostring(r.v) >= MIN_VERSION then
				table.insert(recs, r)
			end
		end
		_G.KPI.recs = recs
		_G.KPI.keys = #keys
		_G.KPI.ready = true
	end)
	return "started: call again in about 90 s"
end
if not _G.KPI.ready then
	return "not ready: call once more in 60 s"
end
local recs = _G.KPI.recs
local function pct(n: number, d: number): string
	return string.format("%d%%", math.floor(n / math.max(1, d) * 100 + 0.5))
end
local n, s30, s60, f5, f10, hit30, ret, mins = #recs, 0, 0, 0, 0, 0, 0, {}
local leaveStep, refused, plat = {}, {}, {}
for _, r in recs do
	local played = math.max(0, (r.left or 0) - (r.frame0 or 0))
	table.insert(mins, played)
	if played < 30 then s30 += 1 end
	if played < 60 then s60 += 1 end
	if played >= 300 then f5 += 1 end
	if played >= 600 then f10 += 1 end
	if (r.hits or 0) > 0 then hit30 += 1 end
	if not r.newPlayer then ret += 1 end
	if type(r.screen) == "string" and string.sub(r.screen, 1, 9) == "objective" then
		leaveStep[r.screen] = (leaveStep[r.screen] or 0) + 1
	end
	if type(r.used) == "table" then
		for k in r.used do
			if string.sub(k, 1, 8) == "Refused:" then
				refused[k] = (refused[k] or 0) + 1
			end
		end
	end
	plat[tostring(r.plat)] = (plat[tostring(r.plat)] or 0) + 1
end
table.sort(mins)
local function list(t: { [string]: number }): string
	local a = {}
	for k, v in t do
		table.insert(a, k .. "=" .. v)
	end
	table.sort(a)
	return table.concat(a, " ")
end
return table.concat({
	string.format("v>=%s  visits %d (of %d keys in %dh)", MIN_VERSION, n, _G.KPI.keys, HOURS),
	string.format("MEDIAN %.1f min | 5m+ %s | 10m+ %s | gone<30s %s | gone<60s %s", (mins[math.ceil(#mins / 2)] or 0) / 60, pct(f5, n), pct(f10, n), pct(s30, n), pct(s60, n)),
	string.format("hit anything %s | returning %s", pct(hit30, n), pct(ret, n)),
	"left on guide line: " .. list(leaveStep),
	"hit refusals: " .. list(refused),
	"platforms: " .. list(plat),
}, "\n")
