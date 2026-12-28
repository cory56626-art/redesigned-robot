--!strict
-- The weapon trial belongs to a fresh test county. An old county without
-- a record keeps every authored placement and its original ammunition.
local Shared = game:GetService("ReplicatedStorage").Shared
local Guns = require(Shared.Guns)
local Hash = require(Shared.Hash)

export type Record = {seed: number, placed: {[string]: string}}
local Finds = {trial = game:GetService("RunService"):IsStudio()}
local record: Record?

-- Three states for the same tool. A dangerous room is a better bet.
function Finds.condition(base: string, roll: number, risky: boolean): string
	if roll < (if risky then .5 else .2) then return base end
	return (if roll < (if risky then .85 else .6) then "worn_" else "parts_")..base
end

function Finds.open(begun: boolean, saved: Record?, marks: {[string]: BasePart})
	record = nil
	if saved and type(saved.seed)=="number" and type(saved.placed)=="table" then
		record = saved
	elseif not begun and Finds.trial then
		record = {seed=math.random(1,1000000000),placed={}}
	end
	local page = record
	if not page then return end
	for key, p in marks do
		local base = p:GetAttribute("Item")
		if type(base)~="string" or not table.find(Guns.factory,base) then continue end
		local item = page.placed[key]
		if not item then
			local at = p.Position
			local r = Hash.at(page.seed, math.round(at.X*2), math.round(at.Z*2))
			item = Finds.condition(base,r,p:GetAttribute("Guarded")==true)
			page.placed[key] = item
		end
		local gun = Guns.all[item]
		if not gun or gun.pattern~=base or not gun.fault then continue end
		p:SetAttribute("Item",item)
		p:SetAttribute("Wear",if gun.fault=="worn" then .23 else .07)
		p.Color = Color3.fromRGB(148,107,79)
	end
end

function Finds.describe(): Record?
	return record
end

-- The existing search rolls still run. Only test counties get an extra
-- occasional find, stable for each container regardless of visit order.
function Finds.extra(pool: string, seed: number): string?
	local page = record
	if not page then return nil end
	local risky = pool=="armoury" or pool=="stash"
	if not risky and pool~="locker" and pool~="tools" then return nil end
	if Hash.at(page.seed,seed,91)>=(if risky then .18 else .045) then return nil end
	local item = if pool=="tools" then "gun12" else "gun38"
	return Finds.condition(item,Hash.at(page.seed,seed,92),risky)
end

return Finds
