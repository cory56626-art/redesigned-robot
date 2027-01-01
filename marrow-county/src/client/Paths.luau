--!strict
-- Your end of being on a path (shared/Paths): what you know, what you can do and when you can do it again, and which hands
-- see to it. Whoever does it puts themselves in `does`; nothing in here knows one path from another.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared:WaitForChild("Items"))
local Net = require(Shared:WaitForChild("Net"))
local Rules = require(Shared:WaitForChild("Paths"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Herd = require(script.Parent.Herd)
local Hud = require(script.Parent.Hud)
local Interact = require(script.Parent.Interact)
local Takedown = require(script.Parent.Takedown)
local Touch = require(script.Parent.Touch)

-- press, release: the big button. pick: one of their moves, asked for; true if it's ready in their hands now. cancel: never
-- mind, something's come up. word: what the big button's for, this minute. told: what the server says. step: every frame.
-- hot: how hard it's been worked, and how long it's no use for
export type Doer = {
	press: () -> (), release: () -> (), pick: (move: string) -> boolean, cancel: () -> (), word: () -> string,
	told: (what: string, ...any) -> (), step: (dt: number) -> (), hot: () -> (number, number), turned: (on: boolean) -> (),
}

local Paths = {
	known = nil :: Rules.Known?, sum = {} :: Rules.Sum, on = false, changed = 0,
	ready = {} :: { [string]: { at: number, wait: number } }, -- when each can be done again, and how long that is altogether
	does = {} :: { [string]: Doer },
	away = function() end, -- whatever's in your hand, put away (Main)
}
local moves: { Rules.Move } = {}
local held = false

local function doer(): Doer?
	local k = Paths.known
	return if k and Paths.on then Paths.does[k.id] else nil
end

-- seconds until that one can be done
function Paths.wait(move: string): number
	local r = Paths.ready[move]
	return if r then math.max(0, r.at - os.clock()) else 0
end

-- What the row at the bottom's to show
local function row()
	local d = doer()
	if not d then
		Hud.way = nil
		return
	end
	local list = {}
	for i, m in moves do
		local r = Paths.ready[m.id]
		local left = Paths.wait(m.id)
		list[i] = { label = m.label, k = if r and r.wait > 0 then 1 - left / r.wait else 1, left = left }
	end
	local hot, seized = d.hot()
	local was = Hud.way
	Hud.way = { moves = list, picked = if was then was.picked else 0, hot = hot, seized = seized }
end

function Paths.told(what: string, ...: any)
	if what == "path" then
		local k = Rules.kept((...))
		if not k then
			return
		end
		local was = Paths.on
		local old = doer()
		Paths.known, Paths.sum, Paths.on = k, Rules.sum(k), k.on
		Paths.changed += 1
		moves = Rules.moves(k)
		if was ~= Paths.on then
			held = false
			if old and was then
				old.cancel()
			end
			local d = Paths.does[k.id]
			d.turned(Paths.on)
			if Paths.on then
				Hud.note(Rules.by[k.id].label, 2.2)
				Ear.play("Stamp", nil, { vol = 0.55 })
			end
		end
		row()
		if was ~= Paths.on then
			Hud.page = if Paths.on then -1 else 0
		end
		Hud.bag(Interact.bag)
	elseif what == "pathpoint" then
		local n: number = ...
		Hud.note(if n == 1 then "A point to spend, under SKILLS" else n .. " points to spend, under SKILLS", 4)
		Ear.play("Pickup", nil, { vol = 0.5, pitch = 0.8 })
	elseif what == "pathlearnt" then
		local k = Paths.known
		local n = if k then Rules.node[k.id][(...)] else nil
		if n then
			Haptics.play("press", 0.6)
			Ear.play("Cloth", nil, { vol = 0.7 })
		end
	elseif what == "pathwait" then
		local move: string, secs: number = ...
		Paths.ready[move] = { at = os.clock() + secs, wait = secs }
	elseif what == "pathready" then
		table.clear(Paths.ready)
		local d = doer()
		if d then
			d.told("cold")
		end
	else
		for _, d in Paths.does do
			d.told(what, ...)
		end
	end
end

-- Something he's no use for. (What it does for anybody else it won't do for him)
function Paths.refuses(t: any): string?
	local item = if Paths.on and t and t.name ~= "" then Items.all[t.name] else nil
	return if item and (item.gun or item.bow) then "You've no use for that now" else nil
end

-- One of the numbers along the bottom. True if it was for one of these
function Paths.slot(i: number): boolean
	local d, way = doer(), Hud.way
	local m = moves[i]
	if not d or not way or Hud.page ~= -1 or not m then
		return false
	end
	if way.picked == i then
		way.picked = 0
		d.cancel()
		return true
	end
	local left = Paths.wait(m.id)
	if left > 0.05 then
		Hud.note(string.format("%s: %d seconds yet", m.label, math.ceil(left)), 1.6)
		Haptics.play("tap", 0.5)
		return true
	end
	if Hands.name ~= "" then
		Paths.away()
	end
	if d.pick(m.id) then
		way.picked = i
		Haptics.play("press", 0.7)
	end
	Hud.showBag(3)
	return true
end
-- and it's done with
function Paths.done()
	if Hud.way then
		Hud.way.picked = 0
	end
end

-- The big button, if you're on one. False if it's for somebody else
function Paths.act(on: { [string]: boolean }, released: { [string]: boolean }): boolean
	local d = doer()
	if not d then
		return false
	end
	if released.use and held then
		held = false
		d.release()
	end
	if Hands.name ~= "" and not held then
		-- something out for a job. It's for that; but one of them in front of you's no job for a hammer
		if on.use and #Herd.front(Body.cf.Position, Body.cf.LookVector, 9) > 0 then
			Paths.away()
			held = true
			d.press()
			return true
		end
		return false
	end
	if on.use then
		if Takedown.press() then
			Interact.unbrace()
			Interact.cancel()
		elseif not Interact.useIt() then
			Interact.unbrace()
			Interact.cancel()
			held = true
			d.press()
		end
	end
	if Touch.useLabel == "PUNCH" or Touch.useLabel == "STOMP" then
		Touch.useLabel = d.word()
	end
	return true
end

function Paths.step(dt: number)
	local d = doer()
	if d and (not Body.alive or Hud.menu or Body.fallen or Body.bed) then
		held = false
		d.cancel()
		Paths.done()
	end
	-- (somebody else may be on it, if you aren't)
	for _, x in Paths.does do
		x.step(dt)
	end
	if d then
		row()
	end
end

function Paths.start()
	Net.listen(function(what: string, ...: any)
		if Paths.HEARS[what] then
			Paths.told(what, ...)
		end
	end)
end
Paths.HEARS = { path = true, pathpoint = true, pathlearnt = true, pathwait = true, pathready = true, saw = true, sawheat = true, kerf = true, felled = true, sawburst = true } :: { [string]: boolean }

return Paths
