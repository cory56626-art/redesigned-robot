-- Asks the real engine for everything the game asked of the pretend one. Built by tests/usage.luau.
local made = {}
local function I(class)
	if made[class] then return made[class] end
	local ok, x = pcall(function() return game:GetService(class) end)
	if not ok or not x then
		ok, x = pcall(Instance.new, class)
	end
	if not ok and class == "Player" then return nil end
	if ok then made[class] = x return x end
	if class == "Terrain" then return workspace.Terrain end
	if class == "MeshPart" then local p = game.ReplicatedStorage.Kit.Props:FindFirstChildWhichIsA("MeshPart"):Clone() made[class] = p return p end
	return nil
end
local bad, tried, skipped = {}, 0, {}
local function fail(what, why) table.insert(bad, what .. "  ->  " .. string.sub(tostring(why), 1, 260)) end
local function S(class, k, f)
	local i = I(class)
	if not i then skipped[class] = true return end
	tried += 1
	local ok, v = pcall(f)
	if not ok then fail(class .. "." .. k .. " value", v) return end
	if k == "Parent" then return end
	local good, why = pcall(function() i[k] = v end)
	if not good then fail(`{class}.{k} = {typeof(v)} {tostring(v)}`, why) end
end
local function G(class, k)
	local i = I(class)
	if not i then skipped[class] = true return end
	tried += 1
	local good, why = pcall(function() return i[k] end)
	if not good then fail(`{class}.{k} read`, why) end
end
local DONT = { Destroy = true, ClearAllChildren = true, Kick = true, SetAsync = true, UpdateAsync = true, RemoveAsync = true, Clear = true, WriteVoxels = true, WriteVoxelChannels = true, WaitForChild = true, PreloadAsync = true, SetNetworkOwner = true, BindToClose = true, BindToRenderStep = true }
local function C(class, k, f)
	local i = I(class)
	if not i then skipped[class] = true return end
	tried += 1
	local good, m = pcall(function() return i[k] end)
	if not good then fail(`{class}:{k}`, m) return end
	if DONT[k] then return end
	local ok, a = pcall(function() return table.pack(f()) end)
	if not ok then fail(`{class}:{k} arguments`, a) return end
	local fine, why = pcall(function() return i[k](i, table.unpack(a, 1, a.n)) end)
	if not fine then fail(`{class}:{k}()`, why) end
end
