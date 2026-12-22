--!strict
-- A pen on moving paper: a line that jumps when something's heard. It runs across the way in, where it hears your
-- thumb, and along the foot of the screen in the county, where it's you it's listening to.
local Trace = {}
Trace.__index = Trace

type Poke = { x: number, size: number, age: number }
export type Trace = typeof(setmetatable({} :: { n: number, home: GuiObject, bars: { Frame }, y: { number }, pokes: { Poke }, clock: number }, Trace))

function Trace.new(home: GuiObject, n: number, color: Color3, thick: number): Trace
	local self = setmetatable({ n = n, home = home, bars = {}, y = table.create(n + 1, 0), pokes = {}, clock = 0 }, Trace)
	for i = 1, n do
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Size = UDim2.fromOffset(4, thick)
		f.BorderSizePixel = 0
		f.BackgroundColor3 = color
		f.ZIndex = home.ZIndex
		f.Parent = home
		self.bars[i] = f
	end
	return self
end

-- Joins the points up. magnified: how much bigger than its own numbers the thing is being shown. shown: 0..1 of the way along
function Trace.draw(self: Trace, magnified: number, thick: number, shown: number, clear: number, color: Color3?)
	local size = self.home.AbsoluteSize / magnified
	local w = size.X / self.n
	for i, f in self.bars do
		local a, b = self.y[i], self.y[i + 1]
		local on = i <= shown * self.n
		f.Visible = on
		if on then
			local d = b - a
			f.Position = UDim2.fromOffset((i - 0.5) * w, size.Y / 2 - (a + b) / 2)
			f.Size = UDim2.fromOffset(math.sqrt(w * w + d * d) + 0.6, thick)
			f.Rotation = -math.deg(math.atan2(d, w))
			f.BackgroundTransparency = clear
			if color then
				f.BackgroundColor3 = color
			end
		end
	end
end

-- Something touched it at x (0..1 along)
function Trace.poke(self: Trace, x: number, size: number)
	table.insert(self.pokes, { x = x, size = size, age = 0 })
	if #self.pokes > 6 then
		table.remove(self.pokes, 1)
	end
end

-- The line at rest: never quite still, and it carries whatever touched it outwards
function Trace.ring(self: Trace, dt: number, hum: number)
	self.clock += dt
	for i = #self.pokes, 1, -1 do
		local p = self.pokes[i]
		p.age += dt
		if p.age > 2.2 then
			table.remove(self.pokes, i)
		end
	end
	for i = 1, self.n + 1 do
		local x = (i - 1) / self.n
		local odd = if i % 2 == 0 then 1 else -1
		local y = hum * math.noise(x * 23, self.clock * 7, 0.5) * 2
		for _, p in self.pokes do
			local d = math.abs(x - p.x) - p.age * 0.34
			local w = 0.018 + p.age * 0.03
			y += p.size * odd * math.exp(-p.age * 2.4) * math.exp(-(d * d) / (w * w)) * (0.6 + 0.4 * math.noise(i * 1.7, p.x * 9, 0.5) * 2)
		end
		self.y[i] = y
	end
end

-- Moves the paper along by one and puts down how loud it is now, 0..1
function Trace.record(self: Trace, loud: number, tall: number)
	for i = 1, self.n do
		self.y[i] = self.y[i + 1]
	end
	self.clock += 1
	self.y[self.n + 1] = loud * tall * (if self.clock % 2 == 0 then 0.5 else -0.5)
end

return Trace
