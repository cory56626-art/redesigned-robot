--!strict
-- He counts them, and he writes down how. They've their own way of hearing about it. Every dawn whatever's been killing the
-- most of them is a thing that some of the rest have learnt about; and what they've had no use for lately, they forget.
-- (What each lesson does to them is in shared/Lessons.)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Lessons = require(Shared.Lessons)
local Net = require(Shared.Net)
local Terms = require(Shared.Terms)
local Brain = require(script.Parent.Brain)

local Coroner = {
	stale = {} :: { [string]: number },
	tally = {} :: { [string]: number }, -- since the last dawn
}

local FAR = 95 -- nobody sees it happen to them

function Coroner.levels(): Lessons.Levels
	return Brain.levels
end

function Coroner.start()
	(Brain.killed :: BindableEvent).Event:Connect(function(id: number, where: string, _by: Player?, how: string?, floored: boolean?)
		local w = Brain.all[id]
		if w and w.k.tame then
			return -- (he only does people)
		end
		local why = Lessons.cause(where, how, floored == true) or ""
		Coroner.tally[why] = (Coroner.tally[why] or 0) + 1
	end)
end

-- Something somebody was wearing has stopped one of them getting anywhere (People)
function Coroner.turned()
	Coroner.tally.pick = (Coroner.tally.pick or 0) + 1
end

-- What there is to say this morning. Whoever's out of sight has had the night to think about it
function Coroner.dawn(day: number): ({ string }, Lessons.Verdict)
	-- (how quickly they take it in is up to whoever's county it is: never, one morning in two, every morning, or twice over)
	local how = Terms.k("learn")
	local v: Lessons.Verdict
	if how == 0 or (how < 1 and day % 2 == 1) then
		v = Lessons.verdict({}, {}, Coroner.tally)
		v.learnt, v.level, v.pick, v.forgot = nil, 0, nil, {}
		if how == 0 then
			table.clear(Brain.levels)
			table.clear(Coroner.stale)
		end
	else
		v = Lessons.verdict(Brain.levels, Coroner.stale, Coroner.tally)
		local id = v.learnt
		if how > 1 and id and Brain.levels[id] and Brain.levels[id] < Lessons.DEEPEST then
			Brain.levels[id] += 1
			v.level = Brain.levels[id]
		end
	end
	table.clear(Coroner.tally)
	Brain.relearn(FAR)
	Net.Tell:FireAllClients("report", day, v)
	return Lessons.said(v), v
end

-- Off somebody's page, and back onto it
local function sound(t: any, most: number): { [string]: number }
	local out: { [string]: number } = {}
	for id, n in if type(t) == "table" then t else {} do
		if (Lessons.by[id] or Lessons.ODD[id] or id == "") and type(n) == "number" and n == n and n > 0 then
			out[id] = math.min(math.floor(n), most)
		end
	end
	return out
end

function Coroner.restore(x: any)
	local t = if type(x) == "table" then x else {}
	Brain.levels = sound(t.levels, Lessons.DEEPEST)
	Coroner.stale, Coroner.tally = sound(t.stale, 9), sound(t.tally, 999)
	Coroner.tally[""] = if type(t.others) == "number" and t.others > 0 then t.others else nil
	Brain.relearn(0)
end

function Coroner.page(): any
	local tally = table.clone(Coroner.tally)
	local others = tally[""]
	tally[""] = nil -- (a thing with no name can't be written down)
	return { levels = table.clone(Brain.levels), stale = table.clone(Coroner.stale), tally = tally, others = others }
end

-- For trying them out (Command)
function Coroner.set(id: string, level: number)
	Brain.levels[id] = if level > 0 then math.min(level, Lessons.DEEPEST) else nil
	Coroner.stale[id] = nil
	Brain.relearn(0)
end

return Coroner
