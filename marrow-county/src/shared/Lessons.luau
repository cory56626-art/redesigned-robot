--!strict
-- What they can learn from how they die, what it does to them, and what it costs them. There isn't one of these that
-- doesn't make them worse at something. (Who's counting, and what's done about it at dawn, is server/Coroner.)
local Hash = require(script.Parent.Hash)
local Plates = require(script.Parent.Plates)

export type Known = { [string]: boolean } -- what one of them has learnt
export type Levels = { [string]: number } -- how far each lesson's got: 1 to 3, or nothing

export type Lesson = {
	id: string, name: string, -- as the panel has it
	row: string, now: string, cost: string, -- and on paper: what they died of, what the others do about it, and what's wrong with that
	of: string, -- how the coroner puts it
	then_: string, -- and what he has to say about the ones who heard
	past: string, -- when they've stopped minding
	kinds: { [string]: boolean },
	grows: Plates.Set?, -- and how much weight each will take before it comes away
}

local BOTH = { fresh = true, resident = true }
local Lessons = {
	-- (in the order the coroner would sooner blame them, if there's nothing else between them)
	LIST = {
		{ id = "shot", row = "Gunshot", now = "keep their heads down for a gun", cost = "Loaded or not. So bluff.", name = "GUN-SHY", of = "by gunshot", then_ = "They know what a gun is now. They do not know when it's empty.", past = "a gun is only a loud noise again", kinds = { fresh = true, resident = true, crusted = true } },
		{ id = "arrow", row = "Arrow", now = "never come at you in a line", cost = "Close in, they do. Hold your arrow.", name = "WEAVERS", of = "by arrow", then_ = "They have given up on straight lines. It takes them longer to get anywhere.", past = "they are coming straight at you again", kinds = BOTH },
		{ id = "cut", row = "The blade", now = "have scabs no blade gets through", cost = "They're brittle. Use something blunt.", name = "SCABS", of = "by the blade", then_ = "Some have stopped bleeding. It has gone hard on them instead. Hard things break.", past = "they have started to bleed again", kinds = BOTH, grows = { scabA = 40, scabB = 26, scabC = 22, scabD = 26, scabE = 22 } },
		{ id = "floor", row = "While on the ground", now = "get straight back up", cost = "They're unsteady. Shove them again.", name = "GET UP QUICK", of = "while they were on the ground", then_ = "They have stopped lying where they fall. They get up too fast, and badly.", past = "they are content to lie where they fall", kinds = { fresh = true, resident = true, crusted = true, dowser = true } },
		{ id = "head", row = "Trauma to the head", now = "have skulls like stone", cost = "They're top-heavy. Shove them over.", name = "STONE SKULLS", of = "by trauma to the head", then_ = "Their heads will look heavy this morning. That is because they are.", past = "their heads are only bone", kinds = BOTH, grows = { headR = 44, headL = 44 } },
		{ id = "legs", row = "Injuries to the legs", now = "have their legs cased in stone", cost = "You'll hear them, and they can't climb.", name = "THICK LEGS", of = "by injuries to the legs", then_ = "You will hear their feet today. They will not be climbing in at any windows.", past = "they are light on their feet again", kinds = BOTH, grows = { shinR = 38, shinL = 38 } },
		{ id = "arms", row = "Injuries to the arms", now = "have clubs for hands", cost = "They're slow to swing. Make them miss.", name = "CLUBS", of = "by injuries to the arms", then_ = "Do not shake hands. If one swings at you and misses, it will take it a moment to get over it.", past = "they have hands again", kinds = BOTH, grows = { clubR = 46, clubL = 46 } },
		{ id = "chest", row = "Trauma to the chest", now = "have chests like doors", cost = "They're stiff. Get round behind them.", name = "STONE CHESTS", of = "by trauma to the chest", then_ = "They are holding themselves very stiffly. Nobody ever thinks of their back.", past = "they can turn around again", kinds = BOTH, grows = { breast = 78 } },
		{ id = "none", row = "Nobody lost", now = "listen harder", cost = "They'll go to any noise. Make one elsewhere.", name = "ALL EARS", of = "", then_ = "They are listening harder. They will go to anything they hear.", past = "they have stopped listening so hard", kinds = BOTH },
		-- (and one that's nothing to do with how they go: see turned, below)
		{ id = "pick", row = "Stopped by what you wear", now = "go for whatever you've left bare", cost = "They look first. Time your block.", name = "PICKY", of = "", then_ = "They have noticed what you wear, and where it stops. They look you over before they swing.", past = "they swing at whatever is nearest again", kinds = { fresh = true, resident = true, crusted = true } },
	} :: { Lesson },
	by = {} :: { [string]: Lesson },
	-- Ways to go that there's nothing to be learnt from. He writes them down all the same
	ODD = {
		bite = { row = "Bitten by a dog", said = { "One was bitten by a dog.", "were bitten by a dog." }, more = "It is not known who has told it to." },
		timber = { row = "A falling tree", said = { "One was under a tree.", "were under trees." }, more = "The trees are not thought to be infected." },
		quiet = { row = "Taken quietly", said = { "One went quietly.", "went quietly." }, more = "Nobody heard, so nobody has learnt a thing." },
		fire = { row = "Burnt, or blown up", said = { "One was burnt.", "were burnt." }, more = "They knew about fire already." },
	} :: { [string]: { row: string, said: { string }, more: string } },
	SHARE = { 0.4, 0.65, 0.9 }, -- how many of them have it, at each level
	MOST = 2, -- as much as one of them can take in
	DEEPEST = 3,
	PICKS = 0.65, -- how often one that's learnt to look for it goes for wherever there's least in its way
	QUICK = 0.55, -- how much of the usual time one takes to get up, once it's learnt to
}
for _, l in Lessons.LIST do
	Lessons.by[l.id] = l
end

-- What this one's picked up. It's always the same for the same body, and one that has a thing at one level has it at the next
function Lessons.known(kind: string, seed: number, levels: Levels): Known?
	local list: { { id: string, rank: number } } = {}
	for i, l in Lessons.LIST do
		local n = levels[l.id] or 0
		if n > 0 and l.kinds[kind] and Hash.at(seed, 60 + i) < Lessons.SHARE[math.min(n, Lessons.DEEPEST)] then
			table.insert(list, { id = l.id, rank = n + Hash.at(seed, 80 + i) * 0.9 })
		end
	end
	if #list == 0 then
		return nil
	end
	table.sort(list, function(a: { id: string, rank: number }, b: { id: string, rank: number })
		return a.rank > b.rank
	end)
	local out: Known = {}
	for i = 1, math.min(Lessons.MOST, #list) do
		out[list[i].id] = true
	end
	return out
end

-- For the flight recorder: "resident (head, legs)"
function Lessons.called(kind: string, known: Known?): string
	local ids = {}
	for id in known or {} do
		table.insert(ids, id)
	end
	table.sort(ids)
	return kind .. (if #ids > 0 then " (" .. table.concat(ids, ", ") .. ")" else "")
end

-- What that's grown on it, over and above whatever it had
function Lessons.grown(known: Known?, had: Plates.Set?): Plates.Set?
	local out = had
	for id in known or {} do
		local grows = Lessons.by[id].grows
		if grows then
			local on: Plates.Set = out or {}
			for name, n in grows do
				on[name] = math.max(on[name] or 0, n)
			end
			out = on
		end
	end
	return out
end

-- What it does to how one of them goes about things: a copy of its kind (Brain.KINDS), and that one's to keep. Whatever
-- has come off it since doesn't count, for or against. on: the plates it still has
function Lessons.fit(kind: any, known: Known?, on: Plates.Set?): any
	if not known then
		return kind
	end
	local k, set = table.clone(kind), on or {} :: Plates.Set
	if known.chest and set.breast then
		k.turn *= 0.42 -- it's all one piece from the hips to the neck
	end
	if known.legs and (set.shinL or set.shinR) then
		k.heavy = true -- no getting one of those over a sill
		k.poise *= 1.3
		k.run *= 0.86
	end
	if known.arms and (set.clubL or set.clubR) then
		k.damage *= 1.25
		k.bash *= 1.4
		k.wind *= 1.5
	end
	if known.pick then
		k.wind *= 1.3 -- it's looking
	end
	if known.none then
		k.hearing -= 5
		k.wake = math.max(2, k.wake - 3)
		k.memory *= 0.6
	end
	return k
end

-- What the coroner puts down. how: "shot", "arrow", "bite", "timber", "cut", "struck", or nothing if nobody did it. floored: it was on the ground
function Lessons.cause(where: string, how: string?, floored: boolean): string?
	if not how then
		return nil
	elseif how == "shot" or how == "arrow" or how == "bite" or how == "timber" or how == "quiet" or how == "fire" then
		return how
	elseif floored then
		return "floor"
	elseif how == "cut" then
		return "cut"
	end
	return if where == "head" then "head" elseif string.sub(where, 1, 3) == "leg" then "legs" elseif string.sub(where, 1, 3) == "arm" then "arms" else "chest"
end

export type Verdict = { n: number, rows: { { id: string, n: number } }, learnt: string?, level: number, forgot: { string }, pick: number? }

Lessons.TURNED = 6 -- and as many blows as this that something of yours has stopped, for them to start looking for a way round it
Lessons.FEW = 2 -- it takes at least this many going the same way
Lessons.FORGET = 2 -- and this many mornings without it before they start to forget
local SAME = 0.34 -- as much of the whole as that has to be

-- Dawn. levels and stale (how many mornings since each last did them any good) are changed; tally is how many went which way,
-- with "" for those that nobody can be blamed for, and "pick" for the blows that got them nowhere (nobody's died of those)
function Lessons.verdict(levels: Levels, stale: Levels, tally: { [string]: number }): Verdict
	local out: Verdict = { n = 0, rows = {}, learnt = nil, level = 0, forgot = {} }
	local by, odd = 0, 0
	for id, n in tally do
		out.n += if id == "pick" then 0 else n
	end
	for id in Lessons.ODD do
		odd += tally[id] or 0
	end
	for _, l in Lessons.LIST do
		local n = tally[l.id] or 0
		if n > 0 and l.id ~= "pick" then
			by += n
			table.insert(out.rows, { id = l.id, n = n })
		end
	end
	local rank: { [string]: number } = {}
	for i, l in Lessons.LIST do
		rank[l.id] = i
	end
	table.sort(out.rows, function(a: { id: string, n: number }, b: { id: string, n: number })
		return if a.n ~= b.n then a.n > b.n else rank[a.id] < rank[b.id]
	end)
	local top = out.rows[1]
	for _, id in { "bite", "timber", "quiet", "fire" } do
		-- (after everything that anybody's going to learn from)
		if (tally[id] or 0) > 0 then
			table.insert(out.rows, { id = id, n = tally[id] })
		end
	end
	if by == 0 then
		out.learnt = if odd == 0 then "none" else nil
	elseif top.n >= Lessons.FEW and top.n >= by * SAME then
		out.learnt = top.id
	end
	for _, l in Lessons.LIST do
		local id = l.id
		local level = levels[id] or 0
		if id == "pick" and (tally.pick or 0) >= Lessons.TURNED then
			levels[id], stale[id] = math.min(level + 1, Lessons.DEEPEST), nil
			out.pick = levels[id]
		elseif id == out.learnt then
			levels[id], stale[id] = math.min(level + 1, Lessons.DEEPEST), nil
			out.level = levels[id]
		elseif level > 0 and (tally[id] or 0) < Lessons.FEW then
			local since = (stale[id] or 0) + 1
			if since >= Lessons.FORGET or id == "none" then
				-- a thing they've no more use for
				since = 0
				levels[id] = if level > 1 then level - 1 else nil
				if level == 1 then
					table.insert(out.forgot, id)
				end
			end
			stale[id] = if since > 0 then since else nil
		else
			stale[id] = nil
		end
	end
	return out
end

local SMALL = { "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen", "twenty" }
local function number(n: number, first: boolean): string
	local s = SMALL[n] or tostring(n)
	return if first then string.upper(string.sub(s, 1, 1)) .. string.sub(s, 2) else s
end

-- What the voice says about it, a line at a time
function Lessons.said(v: Verdict): { string }
	local out: { string } = {}
	local first = v.rows[1]
	if first and not Lessons.by[first.id] then
		table.insert(out, "The coroner's report. " .. number(v.n, true) .. (if v.n == 1 then " resident." else " residents.") .. " There is nothing in it for them to learn from.")
	elseif #v.rows == 0 then
		table.insert(out, if v.n == 0 then "The coroner has nothing to report. Nobody was lost. They have noticed that, too." else "The coroner reports " .. number(v.n, false) .. " lost, and nobody to blame for it. They have noticed that, too.")
	else
		local top = v.rows[1]
		local s = "The coroner's report. " .. number(v.n, true) .. (if v.n == 1 then " resident. " else " residents. ")
		s ..= (if top.n == v.n then (if v.n == 1 then "Lost " elseif v.n == 2 then "Both " else "All of them ") else number(top.n, true) .. " ") .. Lessons.by[top.id].of .. ". "
		table.insert(out, s .. (if v.learnt then "They will have noticed." else "They have not made up their minds."))
	end
	if v.learnt then
		table.insert(out, Lessons.by[v.learnt].then_)
	end
	if v.pick then
		table.insert(out, Lessons.by.pick.then_)
	end
	for _, r in v.rows do
		local o = Lessons.ODD[r.id]
		if o then
			table.insert(out, (if r.n == 1 then o.said[1] else number(r.n, true) .. " " .. o.said[2]) .. " " .. o.more)
		end
	end
	for _, id in v.forgot do
		table.insert(out, "Word is " .. Lessons.by[id].past .. ".")
	end
	return out
end

return Lessons
