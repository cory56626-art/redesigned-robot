--!strict
-- Whole other ways of going about it, and what there is to learn on the way down each of them. (Skills are what anybody gets
-- better at. This is for somebody who isn't anybody.)
--
-- A path's a row, and a row's only data: points to spend, and a tree to spend them on, whose every box says what has to come
-- before it, what can't come with it, what it adds to and what it lets you do. To add another: a file like Sawyer with a `path`
-- in it, its name in the list below, and something on the server and the client to do what it says (Paths.does on both).
local Sawyer = require(script.Parent.Sawyer)

export type Node = {
	id: string, branch: string, label: string, says: string, x: number, y: number, cost: number, most: number,
	needs: { string }?, any: { string }?, either: string?, gives: { [string]: number }?, move: string?,
	soon: boolean?, -- there, and can't be had yet
}
export type Move = { id: string, label: string, short: string, says: string, heat: number, wait: number, soon: boolean? }
export type Path = {
	id: string, label: string, says: string, root: string, step: number, more: number,
	branches: { { id: string, label: string, color: Color3 } }, moves: { Move }, nodes: { Node }, starts: { [string]: number },
}
-- What somebody's learnt. id: which; on: they're on it now. xp: what they've done; extra: points they were only given (testers)
export type Known = { id: string, on: boolean, xp: number, extra: number, nodes: { [string]: number } }
export type Sum = { [string]: number }

local Paths = { all = { Sawyer.path } :: { Path }, by = {} :: { [string]: Path }, node = {} :: { [string]: { [string]: Node } } }
for _, p in Paths.all do
	Paths.by[p.id], Paths.node[p.id] = p, {}
	for _, n in p.nodes do
		Paths.node[p.id][n.id] = n
	end
end

function Paths.new(id: string): Known
	local p = Paths.by[id]
	return { id = id, on = false, xp = 0, extra = 0, nodes = { [p.root] = 1 } }
end

-- How many points that much comes to, and how far it is to the next (0 to 1)
function Paths.points(p: Path, xp: number): (number, number)
	local n, left = 0, math.max(0, xp)
	while n < 60 do
		local need = p.step + p.more * n
		if left < need then
			return n, left / need
		end
		left -= need
		n += 1
	end
	return n, 1
end

function Paths.spent(k: Known): number
	local n = 0
	for id, rank in k.nodes do
		local x = Paths.node[k.id][id]
		n += if x then x.cost * rank else 0
	end
	return n
end

function Paths.left(k: Known): number
	return (Paths.points(Paths.by[k.id], k.xp)) + k.extra - Paths.spent(k)
end

-- Everything there is to be had, and what it'd all cost (of a fork, whichever's dearer)
function Paths.whole(p: Path): number
	local n = 0
	for _, x in p.nodes do
		if not x.soon and not (x.either and x.either < x.id) then
			n += x.cost * x.most
		end
	end
	return n
end

-- Is the way to it open? (Whether or not they can pay.) And if it isn't, why not, in words
function Paths.shut(k: Known, id: string): string?
	local all = Paths.node[k.id]
	local x = all[id]
	if not x then
		return "THERE'S NO SUCH THING"
	elseif (k.nodes[id] or 0) >= x.most then
		return if x.most > 1 then "THAT'S ALL THERE IS OF IT" else "YOU HAVE IT"
	elseif x.soon then
		return "NOT READY YET"
	elseif x.either and (k.nodes[x.either] or 0) > 0 then
		return "YOU WENT THE OTHER WAY"
	end
	for _, n in x.needs or {} do
		if (k.nodes[n] or 0) < 1 then
			return "FIRST: " .. all[n].label
		end
	end
	if x.any then
		local one, names = false, {}
		for _, n in x.any do
			one = one or (k.nodes[n] or 0) > 0
			table.insert(names, all[n].label)
		end
		if not one then
			return "FIRST: " .. table.concat(names, " OR ")
		end
	end
	return nil
end

function Paths.may(k: Known, id: string): boolean
	local x = Paths.node[k.id][id]
	return x ~= nil and Paths.shut(k, id) == nil and Paths.left(k) >= x.cost
end

function Paths.learn(k: Known, id: string): boolean
	if not Paths.may(k, id) then
		return false
	end
	k.nodes[id] = (k.nodes[id] or 0) + 1
	return true
end

-- As much of it as one person can have: testers only. Of a fork, the first of the two, unless they're on the other already
function Paths.most(k: Known)
	for _ = 1, 12 do
		for _, x in Paths.by[k.id].nodes do
			while Paths.shut(k, x.id) == nil do
				k.extra += math.max(0, x.cost - Paths.left(k))
				if not Paths.learn(k, x.id) then
					break
				end
			end
		end
	end
end

-- What it all comes to
function Paths.sum(k: Known): Sum
	local p = Paths.by[k.id]
	local s = table.clone(p.starts)
	for id, rank in k.nodes do
		local x = Paths.node[k.id][id]
		for name, much in if x then x.gives or {} else {} :: { [string]: number } do
			s[name] += much * rank
		end
	end
	return s
end

-- What they can do, in the order it's listed
function Paths.moves(k: Known): { Move }
	local has = {}
	for id in k.nodes do
		local x = Paths.node[k.id][id]
		if x and x.move then
			has[x.move] = true
		end
	end
	local out = {}
	for _, m in Paths.by[k.id].moves do
		if has[m.id] and not m.soon then
			table.insert(out, m)
		end
	end
	return out
end

-- For the page, and back again: nothing that isn't on the tree, nothing they couldn't have got to, and nothing silly
function Paths.keep(k: Known): any
	return { id = k.id, on = k.on, xp = math.floor(k.xp * 10 + 0.5) / 10, extra = k.extra, nodes = table.clone(k.nodes) }
end

local function sane(x: any, most: number): number
	return if type(x) == "number" and x == x then math.clamp(x, 0, most) else 0
end

function Paths.kept(x: any): Known?
	local p = if type(x) == "table" and type(x.id) == "string" then Paths.by[x.id] else nil
	if not p then
		return nil
	end
	local k = Paths.new(p.id)
	k.on, k.xp, k.extra = x.on == true, sane(x.xp, 1e6), sane(x.extra, 200) // 1
	local want = if type(x.nodes) == "table" then x.nodes else {}
	-- (learnt over again from the top, so that it's only ever something the tree allows)
	for _ = 1, #p.nodes do
		local more = false
		for _, n in p.nodes do
			while (k.nodes[n.id] or 0) < sane(want[n.id], n.most) // 1 and Paths.learn(k, n.id) do
				more = true
			end
		end
		if not more then
			break
		end
	end
	return k
end

return Paths
