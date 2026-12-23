-- Turns what the game asked of the pretend engine into a script that asks the same of the real one (tests/cloud/usage).
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

return function(e, usage, file)
	local function num(n) return if n ~= n then "0" elseif n == math.huge then "math.huge" elseif n == -math.huge then "-math.huge" else string.format("%.6g", n) end
	local lit
	local function v3(v) return `Vector3.new({num(v.X)},{num(v.Y)},{num(v.Z)})` end
	function lit(v, deep)
		local t = typeof(v)
		if t == "number" then return num(v)
		elseif t == "string" then return (string.gsub(string.format("%q", string.sub(v, 1, 180)), "\\\n", "\\n")) -- (all on the one line)
		elseif t == "boolean" or t == "nil" then return tostring(v)
		elseif t == "Vector3" then return v3(v)
		elseif t == "Vector2" then return `Vector2.new({num(v.X)},{num(v.Y)})`
		elseif t == "CFrame" then local c = { v:GetComponents() } for i, x in c do c[i] = num(x) end return `CFrame.new({table.concat(c, ",")})`
		elseif t == "Color3" then return `Color3.new({num(v.R)},{num(v.G)},{num(v.B)})`
		elseif t == "UDim2" then return `UDim2.new({num(v.X.Scale)},{num(v.X.Offset)},{num(v.Y.Scale)},{num(v.Y.Offset)})`
		elseif t == "UDim" then return `UDim.new({num(v.Scale)},{num(v.Offset)})`
		elseif t == "EnumItem" then return "Enum." .. string.gsub(tostring(v.EnumType), "^Enum%.", "") .. "." .. v.Name
		elseif t == "NumberRange" then return `NumberRange.new({num(v.Min)},{num(v.Max)})`
		elseif t == "NumberSequence" then local k = {} for _, p in v.Keypoints do table.insert(k, `NumberSequenceKeypoint.new({num(p.Time)},{num(p.Value)},{num(p.Envelope)})`) end return "NumberSequence.new({" .. table.concat(k, ",") .. "})"
		elseif t == "ColorSequence" then local k = {} for _, p in v.Keypoints do table.insert(k, `ColorSequenceKeypoint.new({num(p.Time)},{lit(p.Value)})`) end return "ColorSequence.new({" .. table.concat(k, ",") .. "})"
		elseif t == "Font" then return string.format("Font.new(%q, Enum.FontWeight.%s, Enum.FontStyle.%s)", v.Family, v.Weight.Name, v.Style.Name)
		elseif t == "Rect" then return `Rect.new({num(v.Min.X)},{num(v.Min.Y)},{num(v.Max.X)},{num(v.Max.Y)})`
		elseif t == "PhysicalProperties" then return `PhysicalProperties.new({num(v.Density)},{num(v.Friction)},{num(v.Elasticity)},{num(v.FrictionWeight)},{num(v.ElasticityWeight)})`
		elseif t == "table" then
			local r = e.unwrap(v)
			if typeof(r) == "Instance" then return `I("{r.ClassName}")` end
			if v.Time and v.Value then return `FloatCurveKey.new({num(v.Time)},{num(v.Value)},Enum.KeyInterpolationMode.Linear)` end
			if v.FilterType then return "RaycastParams.new()" end
			if (deep or 0) > 3 then return "{}" end
			local k = {}
			for a, b in v do if #k < 24 then table.insert(k, "[" .. lit(a) .. "]=" .. lit(b, (deep or 0) + 1)) end end
			return "{" .. table.concat(k, ",") .. "}"
		end
		return nil
	end
	local out = {}
	local n = 0
	for kind, list in usage do
		local keys = {}
		for k in list do table.insert(keys, k) end
		table.sort(keys)
		for _, key in keys do
			local class, member = string.match(key, "^(%w+)%.(.+)$")
			if class then
				if kind == "set" then
					for ty, v in list[key] do
						local x = if v == "nil" and ty == "nil" then "nil" else lit(v)
						if x then n += 1 table.insert(out, string.format("S(%q,%q,function() return %s end)", class, member, x)) else print("can't write down", key, ty) end
					end
				elseif kind == "get" then n += 1 table.insert(out, string.format("G(%q,%q)", class, member))
				elseif kind == "event" then n += 1 table.insert(out, string.format("G(%q,%q)", class, member))
				elseif kind == "call" then
					for _, a in list[key] do
						local args = {}
						for i = 1, a.n do table.insert(args, lit(a[i]) or "nil") end
						n += 1
						table.insert(out, string.format("C(%q,%q,function() return %s end)", class, member, table.concat(args, ",")))
					end
				end
			end
		end
	end
	fs.writeFile(file, table.concat(out, "\n"))
	print("wrote down", n, "things asked of the engine")
end
