--!strict
-- Today's Hill's global board (owner spec 4): an OrderedDataStore per UTC day ("SledDaily_<yyyymmdd>"), so it starts
-- empty every day by itself. A rider's best round score of the day is kept (UpdateAsync, only ever raised). The top 10
-- is read once a minute and shown on the board at the start and in the HUD. Studio keeps it in memory (never the live
-- board).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SledCourse = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sled"):WaitForChild("SledCourse"))

local SledDaily = {}

export type Entry = { name: string, score: number }

local memory: { [string]: { [string]: number } } = {}
local names: { [number]: string } = {}
local top: { Entry } = {}
local topDay = ""
local studio = RunService:IsStudio()

SledDaily.onTop = nil :: (({ Entry }) -> ())?

local function store(day: string): OrderedDataStore
	return DataStoreService:GetOrderedDataStore("SledDaily_" .. day)
end

function SledDaily.submit(player: Player, score: number)
	score = math.floor(score)
	if score <= 0 then
		return
	end
	names[player.UserId] = player.DisplayName
	local day = SledCourse.dayKey()
	local k = tostring(player.UserId)
	if studio then
		memory[day] = memory[day] or {}
		memory[day][k] = math.max(memory[day][k] or 0, score)
		return
	end
	task.spawn(function()
		for attempt = 1, 3 do
			local ok, err = pcall(function()
				store(day):UpdateAsync(k, function(old: any)
					if type(old) == "number" and old >= score then
						return nil -- keep the better one
					end
					return score
				end)
			end)
			if ok then
				return
			end
			warn("[SledDaily] " .. tostring(err))
			task.wait(attempt * 2)
		end
	end)
end

local function nameOf(userId: number): string
	if names[userId] then
		return names[userId]
	end
	local p = Players:GetPlayerByUserId(userId)
	if p then
		names[userId] = p.DisplayName
		return p.DisplayName
	end
	local ok, n = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	names[userId] = if ok and type(n) == "string" then n else "Rider"
	return names[userId]
end

function SledDaily.refresh(): { Entry }
	local day = SledCourse.dayKey()
	local out: { Entry } = {}
	if studio then
		local rows = {}
		for k, v in memory[day] or {} do
			table.insert(rows, { id = tonumber(k) or 0, score = v })
		end
		table.sort(rows, function(a, b)
			return a.score > b.score
		end)
		for i = 1, math.min(10, #rows) do
			table.insert(out, { name = nameOf(rows[i].id), score = rows[i].score })
		end
	else
		local ok, pages = pcall(function()
			return store(day):GetSortedAsync(false, 10)
		end)
		if not ok then
			return top
		end
		for _, row in (pages :: any):GetCurrentPage() do
			table.insert(out, { name = nameOf(tonumber(row.key) or 0), score = row.value })
		end
	end
	top = out
	topDay = day
	local cb = SledDaily.onTop
	if cb then
		task.spawn(cb, out)
	end
	return out
end

function SledDaily.top(): { Entry }
	return if topDay == SledCourse.dayKey() then top else {}
end

-- The board at the start: a SurfaceGui with today's hill and the top 10.
function SledDaily.draw(board: BasePart?)
	if not board or not board.Parent then
		return
	end
	local gui = board:FindFirstChild("Board") :: SurfaceGui?
	if not gui then
		local g = Instance.new("SurfaceGui")
		g.Name = "Board"
		g.Face = Enum.NormalId.Front
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 25
		local list = Instance.new("TextLabel")
		list.Name = "Text"
		list.Size = UDim2.fromScale(1, 1)
		list.BackgroundTransparency = 1
		list.TextScaled = true
		list.Font = Enum.Font.FredokaOne
		list.TextColor3 = Color3.new(1, 1, 1)
		list.TextYAlignment = Enum.TextYAlignment.Top
		list.Parent = g
		g.Parent = board
		gui = g
	end
	local lines = { "TODAY'S HILL: " .. string.upper(tostring(workspace:GetAttribute("SledHill") or "")), "best round today", "" }
	for i, e in SledDaily.top() do
		table.insert(lines, string.format("%d. %s  %d", i, e.name, e.score))
	end
	if #SledDaily.top() == 0 then
		table.insert(lines, "Nobody yet. Be the first!")
	end
	local label = (gui :: SurfaceGui):FindFirstChild("Text")
	if label and label:IsA("TextLabel") then
		label.Text = table.concat(lines, "\n")
	end
end

function SledDaily.start(boardOf: () -> BasePart?)
	task.spawn(function()
		while true do
			SledDaily.refresh()
			SledDaily.draw(boardOf())
			task.wait(60)
		end
	end)
end

return SledDaily
