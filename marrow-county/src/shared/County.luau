--!strict
-- Which county this is. There's one place on Roblox and two counties to be in: the Coast, where everybody starts, and Ellery, up
-- the river, where the boat goes. Every server is one or the other, from the first of them in it till the last has gone. Ask here
-- (either side can, at any time): never go by where somebody's standing, or by what's been built.
local County = {
	LIST = {
		coast = { name = "THE COAST", built = true },
		ellery = { name = "ELLERY", built = false }, -- (not yet: till there is one, it's the Coast that goes up in its place)
	} :: { [string]: { name: string, built: boolean } },
}

-- "coast" or "ellery"
function County.here(): string
	local v = workspace:GetAttribute("County")
	return if type(v) == "string" and County.LIST[v] then v else "coast"
end

-- Whatever came over the water with somebody, as a county
function County.read(what: any): string
	return if type(what) == "string" and County.LIST[what] then what else "coast"
end

-- What's really standing here, whatever it's called
function County.land(): string
	local here = County.here()
	return if County.LIST[here].built then here else "coast"
end

return County
