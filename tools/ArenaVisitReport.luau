--!strict
-- ArenaVisitReport (3 Dec 2026): reads the RAGDOLL FIGHTS visit rows (DataStore ArenaVisits_v1, ArenaVisits) READ-ONLY
-- and prints the leave numbers, per device. Run it in Studio Edit (command bar or the MCP's execute_luau) with
-- "Enable Studio Access to API Services" on. Never writes. The owner's visits are left out. It runs in the background
-- (GetAsync budget) and puts its text in _G.ArenaVisitReport; read that ONCE when it says "done" (no polling).

local HOURS = 24
local MAX_ROWS = 400

_G.ArenaVisitReport = "running"
task.spawn(function()
	local DSS = game:GetService("DataStoreService")
	local store = DSS:GetDataStore("ArenaVisits_v1")
	local keys = {}
	for h = 0, HOURS - 1 do
		local prefix = os.date("!%Y%m%d%H", os.time() - h * 3600)
		local ok, pages = pcall(store.ListKeysAsync, store, prefix, 100)
		while ok and #keys < MAX_ROWS do
			for _, k in pages:GetCurrentPage() do
				table.insert(keys, k.KeyName)
			end
			if pages.IsFinished then
				break
			end
			while DSS:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.ListAsync) < 1 do
				task.wait(1)
			end
			ok = pcall(pages.AdvanceToNextPageAsync, pages)
		end
		if #keys >= MAX_ROWS then
			break
		end
	end
	local by: { [string]: { any } } = {}
	for _, key in keys do
		while DSS:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.GetAsync) < 1 do
			task.wait(0.5)
		end
		local ok, r = pcall(store.GetAsync, store, key)
		if ok and type(r) == "table" and not r.owner then
			local d = if r.new then "new_" .. tostring(r.dev) else "back_" .. tostring(r.dev)
			by[d] = by[d] or {}
			table.insert(by[d], r)
			by.all = by.all or {}
			table.insert(by.all, r)
		end
	end
	local out = { string.format("ArenaVisits_v1, last %d h, %d keys", HOURS, #keys) }
	for name, rows in by do
		local secs = {}
		local c = { u60 = 0, u120 = 0, o300 = 0, ko = 0, firstKo = 0, lesson = 0, lost0 = 0, pit = 0, paid = 0 }
		for _, r in rows do
			table.insert(secs, r.left or 0)
			c.u60 += if (r.left or 0) < 60 then 1 else 0
			c.u120 += if (r.left or 0) < 120 then 1 else 0
			c.o300 += if (r.left or 0) >= 300 then 1 else 0
			c.ko += if (r.kos or 0) > 0 then 1 else 0
			c.firstKo += if r.firstKo then 1 else 0
			c.lesson += if r.lesson then 1 else 0
			c.lost0 += if (r.kos or 0) == 0 and (r.outs or 0) > 0 then 1 else 0
			c.pit += if (r.pit or 0) > 0 then 1 else 0
			c.paid += if (r.paid or 0) > 0 then 1 else 0
		end
		table.sort(secs)
		local n = #rows
		local function med(field: string): string
			local v = {}
			for _, r in rows do
				if type(r[field]) == "number" then
					table.insert(v, r[field])
				end
			end
			table.sort(v)
			return if #v > 0 then tostring(v[math.ceil(#v / 2)]) .. " (n" .. #v .. ")" else "-"
		end
		local shop, prompt, bought = 0, 0, 0
		for _, r in rows do
			shop += if (r.shop or 0) > 0 then 1 else 0
			prompt += if (r.prompts or 0) > 0 then 1 else 0
			bought += if (r.bought or 0) > 0 then 1 else 0
		end
		local function p(x: number): string
			return string.format("%d%%", math.floor(100 * x / math.max(n, 1) + 0.5))
		end
		table.insert(out, string.format("%s n=%d median %ds | <1m %s <2m %s 5m+ %s | lesson %s firstKO %s anyKO %s lostFirst %s | pit %s paid %s",
			name, n, secs[math.max(1, math.ceil(n / 2))] or 0, p(c.u60), p(c.u120), p(c.o300), p(c.lesson), p(c.firstKo), p(c.ko), p(c.lost0), p(c.pit), p(c.paid)))
		table.insert(out, string.format("   fps(min) %s | mem %s | boot %s | tLesson %s | tFirstKo %s | shop opened %s prompted %s bought %s",
			med("fps"), med("mem"), med("boot"), med("tLesson"), med("tFirstKo"), p(shop), p(prompt), p(bought)))
	end
	_G.ArenaVisitReport = "done\n" .. table.concat(out, "\n")
end)
return "started"
