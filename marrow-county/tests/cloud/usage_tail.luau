print("asked", tried, "things;", #bad, "refused")
for _, b in bad do print(b) end
local s = {} for c in skipped do table.insert(s, c) end
print("can't make here:", table.concat(s, ", "))
return #bad
