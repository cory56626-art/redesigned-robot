--!strict
-- Test builds write down how they ran, so faults on a phone can be fixed without anyone reading out error messages.
-- Gameplay data only: players are p1, p2..., never named. Kept in this game's own data store.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Net = require(game:GetService("ReplicatedStorage").Shared.Net)

local FlightRecorder = {}

type Entry = { t: number, who: string, kind: string, text: string, n: number }

local entries: { Entry } = {}
local tags: { [Player]: string } = {}
local budget: { [Player]: number } = {}
local count, started, dirty = 0, os.time(), false
local store: DataStore?
local key = string.format("%s/%s", os.date("!%Y-%m-%d/%H%M", started) :: string, string.sub(if game.JobId ~= "" then game.JobId else HttpService:GenerateGUID(false), 1, 8))

function FlightRecorder.note(who: Player?, kind: string, text: string)
	local tag = if who then tags[who] or "p?" else "server"
	local last = entries[#entries]
	if last and last.who == tag and last.kind == kind and last.text == text then
		last.n += 1
	else
		table.insert(entries, { t = os.time() - started, who = tag, kind = kind, text = text, n = 1 })
		if #entries > 1500 then
			table.remove(entries, 200) -- keep the beginning and the latest
		end
	end
	dirty = true
end

-- Something has gone wrong. The first time, all of it; after that only how often, so one fault can't fill the page
local faults: { [string]: number } = {}
function FlightRecorder.fault(what: string)
	local text = string.gsub(what, "\n", " < ")
	local short = string.sub(text, 1, 160)
	local n = (faults[short] or 0) + 1
	faults[short] = n
	if n == 1 then
		FlightRecorder.note(nil, "fault", string.sub(text, 1, 900))
	elseif n == 10 or n == 100 or n % 1000 == 0 then
		FlightRecorder.note(nil, "fault", string.format("%d times now: %s", n, short))
	end
end

local function save()
	if not dirty or not store then
		return
	end
	dirty = false
	local lines = {}
	for _, e in entries do
		table.insert(lines, string.format("%d %s %s%s %s", e.t, e.who, e.kind, if e.n > 1 then " x" .. e.n else "", e.text))
	end
	local ok, err = pcall(function()
		(store :: DataStore):SetAsync(key, { version = game.PlaceVersion, lines = lines })
	end)
	if not ok then
		dirty = true
		warn("flight recorder: " .. tostring(err))
	end
end

function FlightRecorder.start()
	pcall(function()
		store = DataStoreService:GetDataStore("Flight")
	end)
	local function join(p: Player)
		count += 1
		tags[p] = "p" .. count
		budget[p] = 60
		FlightRecorder.note(p, "join", "")
	end
	Players.PlayerAdded:Connect(join)
	for _, p in Players:GetPlayers() do
		join(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		FlightRecorder.note(p, "leave", "")
		task.spawn(save)
		task.defer(function()
			tags[p], budget[p] = nil, nil
		end)
	end)
	Net.Report.OnServerEvent:Connect(function(p: Player, kind: any, text: any)
		local b = budget[p] or 0
		if type(kind) ~= "string" or type(text) ~= "string" or b <= 0 then
			return
		end
		budget[p] = b - 1
		if kind == "survey" then
			-- how loud each sound really is and when it starts, measured on a real device
			local s = string.sub(text, 1, 30000)
			pcall(function()
				DataStoreService:GetDataStore("Survey"):SetAsync(string.format("%d/%s/%d", game.PlaceVersion, key, b), s)
			end)
			return
		end
		FlightRecorder.note(p, string.sub(kind, 1, 16), string.sub(text, 1, 900))
	end)
	-- anything the server itself trips over
	game:GetService("ScriptContext").Error:Connect(function(message, trace)
		FlightRecorder.fault(message .. " | " .. trace)
	end)
	local beats, busy, worst = 0, 0, 0
	RunService.Heartbeat:Connect(function(dt)
		beats += 1
		busy += dt
		worst = math.max(worst, dt)
	end)
	task.spawn(function()
		while true do
			task.wait(30)
			for p in budget do
				budget[p] = math.min(80, budget[p] + 40)
			end
			if beats > 0 and #Players:GetPlayers() > 0 then
				FlightRecorder.note(nil, "beat", string.format("%.0f/s worst %.0fms parts %d", beats / busy, worst * 1000, game:GetService("Stats").InstanceCount))
			end
			beats, busy, worst = 0, 0, 0
			save()
		end
	end)
	game:BindToClose(save)
end

return FlightRecorder
