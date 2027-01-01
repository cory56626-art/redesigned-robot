--!strict
-- At the bench: what could be made of what you've got, and your hands making it. It takes a few seconds, it wants both of
-- them, and it's no quieter than it'd be anywhere else. Also what everybody sees when one of these things comes apart.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Look = require(Shared.EquipmentLook)
local Bolted = require(Shared:WaitForChild("Bolted"))
local Grades = require(Shared:WaitForChild("Grades"))
local Craft = require(Shared:WaitForChild("Craft"))
local Items = require(Shared:WaitForChild("Items"))
local Net = require(Shared:WaitForChild("Net"))
local Surfaces = require(Shared:WaitForChild("Surfaces"))
local Kitbag = require(script.Parent.Kitbag)
local Learned = require(script.Parent.Learned)
local Worn = require(script.Parent.Worn)
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Herd = require(script.Parent.Herd)
local Hud = require(script.Parent.Hud)
local Input = require(script.Parent.Input)
local Interact = require(script.Parent.Interact)
local Notebook = require(script.Parent.Notebook)
local Others = require(script.Parent.Others)

local BenchModels = require(Shared:WaitForChild("BenchModels"))
local Fittings = require(Shared:WaitForChild("Fittings"))
local BenchTools = require(script.Parent.BenchTools)
local Upgrades = require(script.Parent.BenchUpgrades)
local Skills = require(Shared:WaitForChild("Skills"))

local Bench = { slot = 1, tie = 0, better = false } -- better: it's what could be made of it that you're looking at, and not what's the matter with it

local UP = Vector3.yAxis
local kit = Hud.kit
local make, text, button = kit.make, kit.text, kit.button
local ROAD, INK, DIM, RUST, PAINT, SIGN = kit.ROAD, kit.INK, kit.DIM, kit.RUST, kit.PAINT, kit.SIGN

local clock = 0
local on: BasePart?, asked = nil, nil :: BasePart? -- the one you're at, and one you've just put your hand on
local open = false
local seenFittings: number?
local seen: any = nil -- what was in the bag when it was last drawn
local draw: (() -> ())? = nil
local ROWS = 5
local ROW = 61

local function props(): Instance
	return ReplicatedStorage:WaitForChild("Kit"):WaitForChild("Props")
end

-- The work ----------------------------------------------------------------------------------------------------------------------

-- what each way of working is, a stroke at a time: how long one takes, what it sounds like, how far it carries, and what your
-- right hand does with it (across, up, away from you; k is how far through the stroke it is)
type Stroke = { every: number, sound: string, level: number, carry: number, move: (k: number) -> Vector3, pose: string }
local TIE_SOUND = { "Cloth", "TapePull", "WireTwist", "Cloth" }
local STROKE: { [string]: Stroke } = {
	draw = { every = 1.05, sound = "WireTwist", level = 52, carry = .3, pose = "pinch", move = function(k)
		return Vector3.new(.1, .10, -.66 * math.sin(k * math.pi)^2)
	end },
	saw = { every = 0.62, sound = "SawStroke", level = 62, carry = 0.5, pose = "grip", move = function(k)
		return Vector3.new(0, 0.12, -0.55 * math.cos(k * math.pi * 2))
	end },
	nail = { every = 0.52, sound = "Nail1", level = 70, carry = 0.8, pose = "grip", move = function(k)
		return Vector3.new(0, 0.12 + 0.75 * math.sin(k * math.pi) ^ 0.7, -0.1)
	end },
	grind = { every = 0.95, sound = "Grind", level = 66, carry = 0.4, pose = "grip", move = function(k)
		return Vector3.new(0, 0.3 + 0.32 * math.sin(k * math.pi * 6), 0.32 * math.cos(k * math.pi * 6))
	end },
	tie = { every = 0.85, sound = "TapePull", level = 42, carry = 0, pose = "pinch", move = function(k)
		return Vector3.new(0.06, 0.2 + 0.24 * math.sin(k * math.pi * 4), 0.24 * math.cos(k * math.pi * 4))
	end },
	clean = { every = 0.7, sound = "Cloth", level = 38, carry = 0, pose = "pinch", move = function(k)
		return Vector3.new(0.45 * math.cos(k * math.pi * 2), 0.14, 0)
	end },
}

-- What's on the bench while it's being made, and what your hands do to it
local function doing(bench: BasePart, slot: number, job: Craft.Job | Fittings.Job, tie: number, fixture: Fittings.Fitting?): Interact.Choice
	local bag = Interact.bag
	local tool = bag.tools[slot]
	local before = if tool and tool.name ~= "" then tool.name else nil
	local size = bench.Size
	-- the near edge of it, whichever side of it you are
	local side = if bench.CFrame:PointToObjectSpace(Body.feet).Z > 0 then 1 else -1
	local face = bench.CFrame * CFrame.Angles(0, if side > 0 then math.pi else 0, 0)
	local spot = face * CFrame.new(-0.45, -size.Y / 2 + 0.13, -size.Z / 2 + 0.34)
	local assembly: Model?
	if fixture then
		local seat, k = BenchModels.seat(bench, fixture)
		spot = CFrame.new(seat.Position + UP * (if fixture.id=="guide" then .1 elseif fixture.id=="header" then .39 else .33) * k) * face.Rotation
	end
	local things: { { part: BasePart, late: boolean } } = {}
	local stroke = STROKE[job.how] or STROKE.tie
	local item = Items.all[job.gives]
	local sound = if item and item.bow then "Cloth" elseif job.how == "tie" and job.id ~= "apart" then TIE_SOUND[tie] or "TapePull" else stroke.sound
	local from, beat, last = clock, 0, 0
	local secs = job.secs * Learned.sum.secs
	local function clear()
		if fixture then BenchTools.clear() end
		if assembly then
			assembly:Destroy()
		else
			for _, x in things do x.part:Destroy() end
		end
		table.clear(things)
		Hands.letGo("bench")
		Hands.benched = false
	end
	return {
		key = "bench", verb = job.verb, label = "", at = spot.Position, score = 0, hold = secs,
		start = function()
			from, last = clock, -1
			Hands.benched = true -- (it's on the bench, not in your hand)
			local mesh = not fixture and item and item.mesh and props():FindFirstChild(item.mesh)
			if fixture then BenchTools.start(job.how, spot, props()) end
			if fixture and job == fixture.fit then
				local model = BenchModels.build(fixture, BenchModels.seat(bench, fixture))
				for i, part in model:GetChildren() do
					if part:IsA("BasePart") then
						part.Transparency = if i==1 then 0 else 1
						table.insert(things, {part=part, late=i>1})
					end
				end
				model.Parent = workspace:FindFirstChild("Fx") or workspace
				assembly = model
			elseif mesh and mesh:IsA("BasePart") then
				local p = mesh:Clone()
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
				-- lying along the bench, with the end you're working on under your right hand
				p.CFrame = spot * CFrame.Angles(0, 0, math.pi / 2) * CFrame.new(0, -p.Size.Y / 2 + 0.25, 0) * CFrame.Angles(0, if item.gun then math.pi / 2 else 0, 0)
				Look.finish(p,job.gives)
				if item.gun then Look.trim(p,job.gives,item.gun.whole) end
				-- (and what's going on it goes on it)
				local to: any = job
				for _, x in if tool then Bolted.on(p, job.gives, if to.kit and not to.off then to.kit else tool.kit) else {} do
					local new = to.kit ~= nil and x.id ~= "" and not Grades.has(tool.kit, x.id :: string)
					x.part.Transparency = if new then 1 else 0
					table.insert(things, { part = x.part, late = new })
				end
				p.Parent = workspace:FindFirstChild("Fx") or workspace
				table.insert(things, { part = p, late = false })
				for _, x in Craft.dress(p, job.gives, tie, props()) do
					local was = before == job.gives
					x.part.Transparency = if was then 0 else 1
					table.insert(things, { part = x.part, late = not was })
				end
			end
			for _, s in { "L", "R" } do
				Hands.reach(s, "bench", function()
					local cam = Body.cf
					if s == "L" then
						return Hands.palm("L", spot * Vector3.new(if fixture then .39 else .85, 0.1, 0.02), UP * 0.9 + spot.LookVector * 0.4, -spot.LookVector)
					end
					local m = stroke.move(beat)
					if fixture then return BenchTools.wrist(job.how, spot, m) end
					local at = spot * Vector3.new(-0.12 - m.X, 0.16 + m.Y, m.Z)
					return Hands.palm("R", at, UP * 0.7 - cam.RightVector * 0.4 + spot.LookVector * 0.3, -spot.LookVector)
				end, if s == "L" then "grip" else stroke.pose, 0.25, secs + 1)
			end
		end,
		keep = function(_dt: number)
			local t = clock - from
			local n = t // stroke.every
			beat = t / stroke.every - n
			if n ~= last and t < secs - 0.2 then
				last = n
				local pitch = if job.how == "nail" then 0.94 + 0.05 * (n % 4) else 1
				Ear.play(sound, spot.Position, { pitch = pitch, vol = 0.9 })
				if job.how == "nail" then
					Ear.play("StepWood", spot.Position, { vol = 0.6 })
				end
				Haptics.play(if stroke.level > 60 then "clang" else "tap", 0.5)
				Body.noise("item", stroke.level, stroke.carry, spot.Position)
			end
			for i, x in things do
				if x.late then
					-- the head first, and then what holds it on
					local stage = if fixture then .8 * i/#things else (if i == 2 then .25 else .6)
					x.part.Transparency = if t > secs * stage then 0 else 1
				end
			end
			return Input.move.Magnitude < 0.6 and (Body.feet - bench.Position).Magnitude < 9 and Herd.near > 4 and not Body.fallen
		end,
		done = function()
			clear()
			if not fixture and not Craft.timed(job :: Craft.Job) then Net.Act:FireServer("work", bench, slot, job.id, tie) end
		end,
		stop = clear,
	}
end

-- What it says ------------------------------------------------------------------------------------------------------------------

local function shut()
	open, draw, seen = false, nil, nil
end

local function costs(j: Craft.Job): string
	if j.salvage then
		return if j.back then "GIVE UP GUN · +"..j.back.count.." "..Items.all[j.back.name].label else "GIVE UP GUN · EMPTY"
	end
	if j.why and j.id ~= "back" then
		return j.why
	end
	local words = {}
	for _, c in j.cost do
		local item = Items.all[c.name]
		table.insert(words, (if c.count > 1 or j.id == "back" then c.count .. " " else "") .. (if item then item.label else c.name))
	end
	return if #words == 0 then "NOTHING BUT TIME" else table.concat(words, " + ")
end

function Bench.open(bench: BasePart)
	local bag = Interact.bag
	on = bench
	local places = Worn.places()
	Bench.slot = if table.find(places, bag.hand) then bag.hand else 1
	local many = #places > 4 -- (more than there's room to write the names of)
	Bench.tie = if Bench.tie > 0 and Items.have(bag.counts, Craft.TIES[Bench.tie].name) > 0 then Bench.tie else Craft.best(bag.counts)
	local p = Hud.kit.sheet("Bench", "The bench", 401)
	open = true
	Upgrades.tab(p, "UPGRADES", function()
		draw = Upgrades.open(bench, function() Bench.open(bench) end, function(f, fitting, lots)
			Upgrades.work(bench, f, fitting, lots, function()
				return doing(bench, 0, if fitting then f.fit else f.make, 0, f)
			end)
		end)
	end)
	-- (what's to wear is in the notebook, with the rest of it)
	button(p, "ARMOUR", { Position = UDim2.fromOffset(131, 9), Size = UDim2.fromOffset(68, 40), TextSize = 14, TextColor3 = PAINT }).Activated:Connect(function()
		Hud.shut("Bench")
		Notebook.clothes()
	end)
	local redraw: { () -> () } = {}
	-- (when the last of what you'd picked runs out, the next best thing)
	table.insert(redraw, function()
		if Items.have(Interact.bag.counts, Craft.TIES[Bench.tie].name) == 0 then
			local best = Craft.best(Interact.bag.counts)
			if Items.have(Interact.bag.counts, Craft.TIES[best].name) > 0 then
				Bench.tie = best
			end
		end
	end)
	local function all()
		for _, f in redraw do
			f()
		end
	end
	local function head(x: number, y: number, s: string)
		text(p, 13, ROAD, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(222, 16), Text = s, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = DIM })
	end
	-- what's to be worked on
	head(20, 54, "WORK ON")
	local first: TextButton? = nil
	for k, i in places do
		local across, wide = if many then 5 else 2, if many then 41 else 108
		local b = button(p, "", { Name = "WorkOn" .. i, Position = UDim2.fromOffset(20 + (k - 1) % across * (wide + (if many then 4.25 else 6)), 74 + (k - 1) // across * 40), Size = UDim2.fromOffset(wide, 36), TextWrapped = true, TextSize = 13 })
		local pic = make("ImageLabel", b, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(32, 32), BackgroundTransparency = 1, Visible = false })
		local plain = b.BackgroundColor3
		local line = make("Frame", b, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -4), Size = UDim2.new(1, -16, 0, 2), BackgroundColor3 = DIM, BorderSizePixel = 0, BackgroundTransparency = 0.7 })
		local wear = make("Frame", line, { Size = UDim2.fromScale(1, 1), BorderSizePixel = 0 })
		local edge = make("UIStroke", b, { Color = PAINT, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		table.insert(redraw, function()
			local t = Interact.bag.tools[i]
			local has = t and t.name ~= ""
			b.Text = if many then "" elseif not has then "EMPTY HANDS" elseif t.mate then Items.both(t.name, t.mate.name) else Grades.label(t.name, t.kit)
			if many then
				Kitbag.picture(pic, if has then t.name else nil)
			end
			b.TextColor3 = if has then (if t.mate then INK else Grades.colour(t.kit) or INK) else DIM
			b.BackgroundTransparency = if has then 0 else 0.5
			line.Visible = has
			wear.Size = UDim2.fromScale(if has then math.clamp(t.wear, 0, 1) else 0, 1)
			wear.BackgroundColor3 = if has and t.wear < Craft.LOOSE then RUST else INK
			edge.Enabled = Bench.slot == i
			b.BackgroundColor3 = if Bench.slot == i then SIGN else plain
		end)
		b.Activated:Connect(function()
			Bench.slot = i
			all()
		end)
		first = first or b
	end
	-- what to tie it with
	head(20, 162, "TIE IT WITH")
	for i, t in Craft.TIES do
		local b = button(p, "", { Position = UDim2.fromOffset(20 + (i - 1) * 56, 182), Size = UDim2.fromOffset(52, 36), TextSize = 11, TextScaled = true })
		local tc = Instance.new("UITextSizeConstraint")
		tc.MinTextSize, tc.MaxTextSize = 7, 12
		tc.Parent = b
		local plain = b.BackgroundColor3
		local edge = make("UIStroke", b, { Color = PAINT, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		table.insert(redraw, function()
			local n = Items.have(Interact.bag.counts, t.name)
			b.Text = t.label .. " " .. n
			b.TextColor3 = if n > 0 then INK else DIM
			b.BackgroundTransparency = if n > 0 then 0 else 0.5
			edge.Enabled = Bench.tie == i
			b.BackgroundColor3 = if Bench.tie == i then SIGN else plain
		end)
		b.Activated:Connect(function()
			Bench.tie = i
			all()
		end)
	end
	local how = text(p, 13, ROAD, { Position = UDim2.fromOffset(20, 222), Size = UDim2.fromOffset(222, 34), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = DIM })
	table.insert(redraw, function()
		local tool = Interact.bag.tools[Bench.slot]
		local gun = tool and Items.all[tool.name] and Items.all[tool.name].gun
		if Bench.better and tool and not tool.mate and Grades.can(tool.name) then
			-- (what's been done to it, and how much more it'll take)
			local left = Grades.ROOM[Grades.read(tool.kit)] - Grades.used(tool.kit)
			how.Text = (if type(tool.kit) == "string" then Grades.says(tool.kit) else "Sound. ") .. (if Grades.read(tool.kit) == 1 then "Nothing'll go on it till it's sound." elseif left > 0 then "Room for " .. left .. (if Grades.used(tool.kit) > 0 then " more." else if left == 1 then " part." else " parts.") else "No room left.")
			return
		end
		if gun and gun.fault then
			how.Text = if not Fittings.has(bench,Fittings.by.tray) then "Fit a repair tray under Upgrades." elseif gun.fault=="parts" then "Beyond repair. Salvage returns live rounds." else "Cannot fire. Restore it or salvage the mechanism."
			return
		elseif tool and tool.mate then
			how.Text = "This is the " .. string.lower(Items.all[tool.name].label) .. " in your right hand. Split them in your pack to do the other."
			return
		elseif tool and tool.name == "gun38" then
			how.Text = if tool.suppressed then "Suppressor fitted. A shot still carries." else "A suppressor takes the edge off the report."
			return
		elseif gun and gun.breaks then
			how.Text = "Good for " .. math.max(1, math.ceil(tool.wear * gun.life)) .. " more, or near it. Then it's scrap."
			return
		elseif tool and tool.name == "bow" then
			how.Text = "Bind a thin plank to the limbs for a quicker draw and longer life."
			return
		elseif tool and tool.name == "backedbow" then
			how.Text = if (tool.load or 0)>0 then "Sling · "..((tool.load or 1)-1).." uses left. Mend it here." else "Fit a sling to ready this bow faster."
			return
		end
		how.Text = ({ "Won't hold for long.", "Holds a good while.", "As tight as it gets.", "Holds fair, from stalks." })[Bench.tie] or ""
	end)
	-- and what you've picked up
	head(20, 262, if Items.chests[bag.counts] then "POCKETS AND CHEST" else "IN YOUR POCKETS")
	local FOR_BETTER = { "metal", "cloth", "cord", "wire", "nails", "tape", "plank" }
	for i, usual in { "weight", "saw", "knife", "nails", "plank", "stick", "cord" } do
		local t = text(p, 13, ROAD, { Position = UDim2.fromOffset(20, 280 + (i - 1) * 16), Size = UDim2.fromOffset(180, 16), TextXAlignment = Enum.TextXAlignment.Left })
		local n = text(p, 13, ROAD, { Position = UDim2.fromOffset(200, 280 + (i - 1) * 16), Size = UDim2.fromOffset(38, 16), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = PAINT })
		table.insert(redraw, function()
			local name = if Bench.better then FOR_BETTER[i] else usual
			local c = Items.have(Interact.bag.counts, name)
			t.Text, n.Text = Items.all[name].label, tostring(c)
			t.TextTransparency, n.TextTransparency = if c > 0 then 0 else 0.55, if c > 0 then 0 else 0.55
		end)
	end
	-- what could be done about it: what it wants, or else what you could make of it
	local function rank(): number
		return Skills.rank(Learned.known.xp.hands or 0)
	end
	local function better(): { Craft.Job }
		local tool = Interact.bag.tools[Bench.slot]
		return Grades.jobs(if tool and tool.name ~= "" and not tool.mate then tool else nil, Interact.bag.counts, rank(), Fittings.has(bench, Fittings.by.tray))
	end
	for i, name in { "MAKE & MEND", "BETTER" } do
		local b = button(p, name, { Name = if i == 1 then "Mend" else "Better", Position = UDim2.fromOffset(258 + (i - 1) * 113, 53), Size = UDim2.fromOffset(109, 28), TextSize = 15 })
		local plain = b.BackgroundColor3
		local edge = make("UIStroke", b, { Color = PAINT, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		table.insert(redraw, function()
			local mine = Bench.better == (i == 2)
			edge.Enabled = mine
			b.BackgroundColor3 = if mine then SIGN else plain
			-- (it's lit if there's something you could do there)
			local can = i == 1
			for _, j in if i == 2 then better() else {} do
				can = can or j.ok and not (j :: any).off
			end
			b.TextColor3 = if can then PAINT elseif mine then INK else DIM
		end)
		b.Activated:Connect(function()
			Bench.better = i == 2
			all()
		end)
	end
	local none = text(p, 15, ROAD, { Position = UDim2.fromOffset(266, 96), Size = UDim2.fromOffset(206, 60), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = DIM })
	table.insert(redraw, function()
		local tool = Interact.bag.tools[Bench.slot]
		none.Visible = Bench.better and #better() == 0
		none.Text = if not tool or tool.name == "" then "Nothing in your hands to make any better." elseif tool.mate then "Split the pair in your pack, and do them one at a time." else "There's nothing to be done for that but what's under MAKE & MEND."
	end)
	for i = 1, ROWS do
		local b = button(p, "", { Name = "Job" .. i, Position = UDim2.fromOffset(258, 86 + (i - 1) * ROW), Size = UDim2.fromOffset(222, ROW - 6), BackgroundColor3 = SIGN })
		local t = text(b, 18, ROAD, { TextScaled=true, Position = UDim2.fromOffset(12, 7), Size = UDim2.new(1, -24, 0, 22), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = PAINT, TextTruncate = Enum.TextTruncate.AtEnd })
		local v = text(b, 12, ROAD, { TextScaled=true, Position = UDim2.fromOffset(12, 23), Size = UDim2.new(1, -24, 0, 14), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
		local u = text(b, 13, ROAD, { TextScaled=true, Position = UDim2.fromOffset(12, 30), Size = UDim2.new(1, -24, 0, 18), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
		make("UITextSizeConstraint",t,{MinTextSize=9,MaxTextSize=18})
		make("UITextSizeConstraint",v,{MinTextSize=7,MaxTextSize=12})
		make("UITextSizeConstraint",u,{MinTextSize=7,MaxTextSize=13})
		local job: Craft.Job? = nil
		table.insert(redraw, function()
			local tool = Interact.bag.tools[Bench.slot]
			job = if Bench.better then better()[i] else Craft.jobs(if tool and tool.name ~= "" then tool else nil, Interact.bag.counts, Bench.tie)[i]
			b.Visible = job ~= nil
			local j = job
			if j then
				-- (three lines, if there's what it does to say as well)
				local three = j.says ~= nil
				v.Visible, v.Text = three, j.says or ""
				t.Position, u.Position = UDim2.fromOffset(12, if three then 3 else 7), UDim2.fromOffset(12, if three then 36 else 30)
				u.Size = UDim2.new(1, -24, 0, if three then 15 else 18)
				t.Text = j.verb .. (if j.label ~= "" and j.id ~= "spikes" then " " .. j.label else "")
				if j.tray and not Fittings.has(bench,Fittings.by.tray) then
					j.ok=false
					u.Text="FIT A REPAIR TRAY"
				else
					u.Text = costs(j)
				end
				u.TextColor3 = if j.ok then INK elseif j.why and string.sub(j.why, 1, 3) == "NO " then RUST else DIM
				t.TextTransparency = if j.ok then 0 else 0.5
				v.TextTransparency = if j.ok then 0 else 0.35
				b.BackgroundTransparency = if j.ok then 0 else 0.6
			end
		end)
		b.Activated:Connect(function()
			local j = job
			local at = on
			if not j or not j.ok or not at then
				Ear.play("Click", nil, { vol = 0.4 })
				return
			end
			local slot, tie = Bench.slot, Bench.tie
			Hud.shut("Bench")
			local work = doing(at,slot,j,tie)
			if Craft.timed(j) then Upgrades.service(work,at,slot,j.id) else Interact.busy(work) end
		end)
	end
	draw = all
	seen = bag
	all()
	if Input.device == "pad" then
		game:GetService("GuiService").SelectedObject = first
	end
end

-- Coming apart --------------------------------------------------------------------------------------------------------------------

type Flying = { part: BasePart, from: Vector3, to: Vector3, t: number, secs: number, spin: CFrame, turn: Vector3 }
local flying: { Flying } = {}

-- Somebody's has come off, and it's going to land there
function Bench.flew(player: Player, head: string, to: Vector3, secs: number)
	local at: CFrame
	if player == Players.LocalPlayer then
		at = CFrame.new(Hands.head)
		local made = Hands.item.made
		if made then
			Hands.shed(made.handle)
		end
		Haptics.play("clang", 1)
		Hud.note(if head == "spikes" then "The nails have pulled out" else "The " .. string.lower(Items.all[head].label) .. "'s come off")
	else
		local m = Others.all[player]
		if not m then
			return
		end
		at = CFrame.new(m.pos + UP * 4.5)
	end
	Ear.play("HeadOff", at.Position, { vol = 1 })
	local from = props():FindFirstChild(if head == "spikes" then "nails" else head)
	if from and from:IsA("BasePart") then
		local p = from:Clone()
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.CFrame = at
		p.Parent = workspace:FindFirstChild("Fx") or workspace
		local r = Random.new()
		table.insert(flying, { part = p, from = at.Position, to = to + UP * 0.12, t = 0, secs = secs, spin = CFrame.Angles(r:NextNumber(0, 6), r:NextNumber(0, 6), 0), turn = Vector3.new(r:NextNumber(9, 16), r:NextNumber(-5, 5), r:NextNumber(-4, 4)) })
	end
end

function Bench.step(dt: number)
	BenchTools.step()
	clock += dt
	local a = asked
	if a then
		asked = nil
		if Body.alive and not Body.fallen and not Hud.menu then
			Bench.open(a)
		end
	end
	if open and not Hud.menu then
		shut()
	end
	local mask = if open and on then on:GetAttribute("Fittings") else nil
	if draw and (seen ~= Interact.bag or mask ~= seenFittings) then
		seen, seenFittings = Interact.bag, mask
		draw()
	end
	for i = #flying, 1, -1 do
		local f = flying[i]
		f.t += dt
		local k = f.t / f.secs
		if k >= 1 then
			table.remove(flying, i)
			f.part:Destroy()
			local hit = Body.cast(f.to + UP, -UP * 2)
			local s = if hit then Surfaces.of(hit.Material, hit.Instance) else nil
			Ear.play("HitMetal", f.to, { vol = 0.6, pitch = 1.2 })
			if s then
				Ear.play(s.hit, f.to, { vol = 0.6 })
			end
		else
			local at = f.from:Lerp(f.to, k) + UP * (26 * f.secs * f.secs * k * (1 - k))
			local a = f.turn * f.t
			f.part.CFrame = CFrame.new(at) * CFrame.Angles(a.X, a.Y, a.Z) * f.spin
		end
	end
end

-- Is this near enough to say something about?
function Bench.at(): boolean
	local c = Interact.choice
	return c ~= nil and c.key == "bench"
end

Interact.bench = function(p: BasePart)
	asked = p -- (the button that opens it is the one that shuts it, so not till it's been dealt with)
end
return Bench
