local fs, roblox, process = require("@lune/fs"), require("@lune/roblox"), require("@lune/process")
local from, to = process.args[1], process.args[2]
local list = roblox.deserializeModel(fs.readFile(from))
local function put(x, path)
	for _, c in x:GetChildren() do
		local p = path .. "/" .. c.Name
		if c:IsA("LuaSourceContainer") then
			local ok, s = pcall(function() return c.Source end)
			local kids = #c:GetChildren() > 0
			if kids then fs.writeDir(p) end
			fs.writeFile(if kids then p .. "/init.luau" else p .. (if c.ClassName == "Script" then ".server.luau" elseif c.ClassName == "LocalScript" then ".client.luau" else ".luau"), ok and s or "")
		elseif c:IsA("Folder") and c.Name ~= "Kit" then fs.writeDir(p) end
		if c.Name ~= "Kit" and #c:GetChildren() > 0 then if not fs.isDir(p) then fs.writeDir(p) end put(c, p) end
	end
end
for _, f in list do fs.writeDir(to .. "/" .. f.Name) put(f, to .. "/" .. f.Name) end
