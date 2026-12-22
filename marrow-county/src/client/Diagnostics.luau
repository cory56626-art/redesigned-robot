--!strict
-- The phone's half of the flight recorder: how smoothly it runs and what went wrong. Gameplay only, never who.
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Stats = game:GetService("Stats")
local ScriptContext = game:GetService("ScriptContext")
local Net = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Net"))

local Diagnostics = { fps = 60, worst = 0, quality = 0, extra = {} :: { [string]: any } }

local seen: { [string]: number } = {}
local frames, elapsed, slowest, longFrames = 0, 0, 0, 0

function Diagnostics.note(kind: string, text: string)
	-- an error's path to a script runs through the player's own name
	local plain = string.gsub(string.gsub(text, "Players%.[%w_]+%.", "Players.me."), "Players:[%w_]+", "Players:me")
	Net.Report:FireServer(kind, string.sub(plain, 1, 900))
end

-- The same fault every frame is one fault
function Diagnostics.fault(where: string, message: string)
	local key = where .. string.sub(message, 1, 120)
	local n = (seen[key] or 0) + 1
	seen[key] = n
	if n == 1 or n == 10 or n == 100 or n == 1000 then
		Diagnostics.note("fault", where .. " x" .. n .. ": " .. message)
	end
end

-- Runs one part of the frame. If it breaks, everything else carries on and the fault is written down.
function Diagnostics.guard(where: string, f: (...any) -> ...any, ...: any): any
	local ok, a = xpcall(f, function(e)
		return tostring(e) .. " | " .. string.sub(string.gsub(debug.traceback(nil, 2), "\n", " < "), 1, 420)
	end, ...)
	if ok then
		return a
	end
	Diagnostics.fault(where, tostring(a))
	return nil
end

function Diagnostics.start()
	local cam = workspace.CurrentCamera
	local v = if cam then cam.ViewportSize else Vector2.zero
	local quality = "?"
	pcall(function()
		quality = tostring(UserSettings():GetService("UserGameSettings").SavedQualityLevel)
	end)
	Diagnostics.note("device", string.format("touch %s keys %s pad %s mouse %s | screen %dx%d | graphics %s | inset %s | gyro %s",
		tostring(UIS.TouchEnabled), tostring(UIS.KeyboardEnabled), tostring(UIS.GamepadEnabled), tostring(UIS.MouseEnabled), v.X, v.Y, quality,
		tostring(GuiService.TopbarInset), tostring(UIS.GyroscopeEnabled)))
	ScriptContext.Error:Connect(function(message, trace, from)
		Diagnostics.fault("script " .. (if from then from.Name else "?"), message .. " | " .. string.sub(string.gsub(trace, "\n", " < "), 1, 400))
	end)
end

-- where the memory goes, once everything's in
function Diagnostics.memory()
	local out = {}
	for _, tag in { "GraphicsTexture", "GraphicsMeshParts", "Sounds", "TerrainVoxels", "LuaHeap", "Script", "Instances", "Gui", "PhysicsCollision", "Navigation" } do
		pcall(function()
			table.insert(out, tag .. " " .. math.floor(Stats:GetMemoryUsageMbForTag((Enum.DeveloperMemoryTag :: any)[tag])))
		end)
	end
	-- the heap's Roblox's own screens as well. This much of it's ours
	Diagnostics.note("memory", table.concat(out, " ") .. " ours " .. math.floor(gcinfo() / 1024))
end

function Diagnostics.step(dt: number)
	frames += 1
	elapsed += dt
	slowest = math.max(slowest, dt)
	if dt > 0.05 then
		longFrames += 1
	end
	if elapsed >= 10 then
		Diagnostics.fps = frames / elapsed
		Diagnostics.worst = slowest
		local more = {}
		for k, x in Diagnostics.extra do
			table.insert(more, k .. " " .. (if type(x) == "number" then string.format("%.4g", x) else tostring(x)))
		end
		table.sort(more)
		local memory = 0
		pcall(function()
			memory = Stats:GetTotalMemoryUsageMb()
		end)
		Diagnostics.note("frame", string.format("fps %.1f worst %.0fms long %d mem %.0fMB q%d %s", Diagnostics.fps, slowest * 1000, longFrames, memory, Diagnostics.quality, table.concat(more, " ")))
		frames, elapsed, slowest, longFrames = 0, 0, 0, 0
	end
end

return Diagnostics
