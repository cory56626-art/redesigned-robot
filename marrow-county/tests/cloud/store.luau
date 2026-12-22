-- the store that remembers people, on a real server: a page the size of a real one goes in, comes back the same, can be
-- refused half way, and is taken out again. Under a name no player could have
local HttpService = game:GetService("HttpService")
local store = game:GetService("DataStoreService"):GetDataStore("County")
local key = "test-" .. HttpService:GenerateGUID(false)
local out = {}
local function say(...) table.insert(out, table.concat({ ... }, " ")) end
local page = { v = 1, at = "here", beat = os.time(), day = 3, hour = 9.5, kept = {}, gone = { ["r6:-13,-10"] = 2 }, bag = { tools = { { 1, "hammer", 0.62 } }, counts = { nails = 40 } }, hand = 1, body = { hp = 77 }, place = { 1.5, 13.6, 8, 0 }, chest = { tools = { { 0, "crowbar", 0.2 } }, counts = { plank = 5 } }, told = { "knot" }, chosen = { captions = false, bright = 0.2 } }
for _, h in { "harlan", "sheriff", "marsh" } do
	local ways = {}
	for i = 1, 17 do ways[i] = { i, 0.35, 80, 1, 0, { { 1.2, 3.4, 0.1, 2, 125 }, { 1.1, 5.2, -0.1, 2, 90 } } } end
	page.kept[h] = { ways = ways, things = { { "nails", 1.5, 13.7, 8, 12 } } }
end
local wrote = HttpService:JSONEncode(page)
local t = os.clock()
local ok, err = pcall(function() store:UpdateAsync(key, function(old) say("was", tostring(old)) return page end) end)
say("wrote", tostring(ok), tostring(err), #wrote, "characters", string.format("%.2f s", os.clock() - t))
t = os.clock()
local ok2, back = pcall(function() return store:GetAsync(key) end)
say("read", tostring(ok2), string.format("%.2f s", os.clock() - t))
local function same(a, b, at)
	if type(a) ~= type(b) then return at end
	if type(a) ~= "table" then return if a == b or (type(a) == "number" and math.abs(a - b) < 1e-9) then nil else at end
	for k, v in a do local d = same(v, b[k], at .. "." .. tostring(k)) if d then return d end end
	for k in b do if a[k] == nil then return at .. "+" .. tostring(k) end end
	return nil
end
say("different at", tostring(ok2 and same(page, back, "page")))
local ok3, got = pcall(function() return store:UpdateAsync(key, function() return nil end) end)
say("refused half way", tostring(ok3), tostring(got))
local ok4, still = pcall(function() return store:GetAsync(key) end)
say("still there", tostring(ok4 and still ~= nil and still.day == 3))
say("taken out", tostring(pcall(function() store:RemoveAsync(key) end)))
say("budget", tostring(game:GetService("DataStoreService"):GetRequestBudgetForRequestType(Enum.DataStoreRequestType.UpdateAsync)))
return table.concat(out, "\n")
