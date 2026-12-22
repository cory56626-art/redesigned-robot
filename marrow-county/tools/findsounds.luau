local AssetService = game:GetService("AssetService")
local H = game:GetService("HttpService")
local Q = H:JSONDecode([==[__Q__]==])
local out, left = {}, 0
local queue = table.clone(Q)
local function worker()
	while #queue > 0 do
		local q = table.remove(queue, 1)
		local p = Instance.new("AudioSearchParams")
		p.SearchKeyword = q[1]
		p.AudioSubType = Enum.AudioSubType.SoundEffect
		pcall(function() p.MaxPageSize = 50 end)
		if q[2] then p.MinDuration = q[2] end
		if q[3] then p.MaxDuration = q[3] end
		local rows = {}
		local ok, pages
		for try = 1, 4 do
			ok, pages = pcall(function() return AssetService:SearchAudioAsync(p) end)
			if ok then break end
			task.wait(2 * try)
		end
		if ok then
			for page = 1, q[4] or 2 do
				for _, a in pages:GetCurrentPage() do
					if a.Artist == "Pro Sound Effects" then table.insert(rows, { a.Id or a.AssetId, a.Title, a.Duration, (a.Description or ""):sub(1, 150) }) end
				end
				if pages.IsFinished then break end
				if not pcall(function() pages:AdvanceToNextPageAsync() end) then break end
			end
		else
			rows = { { 0, "ERR " .. tostring(pages), 0, "" } }
		end
		out[q[1]] = rows
	end
	left -= 1
end
for i = 1, 6 do left += 1 task.spawn(worker) end
while left > 0 do task.wait(0.2) end
return H:JSONEncode(out)
