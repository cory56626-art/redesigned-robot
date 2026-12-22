-- Reads back what the place's own script was refused (tools/ask.py --own)
local Log = game:GetService("LogService")
local t0 = os.clock()
local done = false
while not done and os.clock() - t0 < 60 do
	task.wait(1)
	for _, l in Log:GetLogHistory() do
		if string.find(l.message, "^can't make here") then
			done = true
		end
	end
end
for _, l in Log:GetLogHistory() do
	print(string.sub(l.message, 1, 400))
end
