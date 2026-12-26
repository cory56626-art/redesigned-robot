--!strict
-- Send the figures the sheet can actually show, once per change. Seats
-- stay in order even when Players or People.all happen to iterate differently.
local Net = require(game:GetService("ReplicatedStorage").Shared.Net)
local People = require(script.Parent.People)
local Dogs = require(script.Parent.Dogs)
local Roster = {}
type Row = {user: number, name: string, seat: number, hp: number, status: string, dog: string, breed: string,
	order: string, dogHp: number, max: number, home: string}

local function member(p: People.Person): Row
	local player = p.player
	local dog = Dogs.active[player]
	local spare = {}
	for _, rec in Dogs.kennel[player] or {} do
		if not dog or rec.uid~=dog.uid then table.insert(spare,rec.name) end
	end
	local status = if not p.alive then "DEAD" elseif p.down then "DOWN" else ""
	if p.alive and p.bleed>.02 then status ..= if p.down then " · BLEEDING" else "BLEEDING" end
	local name = player.DisplayName
	return {
		user=player.UserId, name=if name~="" then name else player.Name, seat=p.seat,
		hp=math.max(0,math.round(p.hp)),status=status,
		dog=if dog then dog.name else "", breed=if dog then dog.breed else "",
		order=if dog then (if dog.defending and dog.order~="stay" then "defend" else dog.order) else "",
		dogHp=if dog then math.max(0,math.round(dog.w.hp)) else 0, max=if dog then math.round(dog.maxHp) else 0,
		home=table.concat(spare,"  ·  "),
	}
end

local previous: {Row} = {}
local last = -math.huge
function Roster.step(_dt: number)
	local now = os.clock()
	if now-last < 1 then return end
	last = now
	local rows: {Row} = {}
	if #People.list>=2 then
		for _, p in People.list do table.insert(rows,member(p)) end
		table.sort(rows,function(a,b) return a.seat<b.seat end)
	end
	local changed = #rows~=#previous
	if not changed then
		for i,row in rows do
			for key,value in row :: any do
				if (previous[i] :: any)[key]~=value then changed=true break end
			end
			if changed then break end
		end
	end
	if changed then
		previous=rows
		for _,p in People.list do Net.Tell:FireClient(p.player,"roster",rows) end
	end
end
return Roster
