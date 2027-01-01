--!strict
-- Somebody's path, drawn out to be looked over: everything there is to learn on it, what comes before what, and where it's one
-- way or the other. Drag it about. It's all worked out from the row (shared/Paths), so a new path's page is here already.
local Shared = game:GetService("ReplicatedStorage").Shared
local Net = require(Shared.Net)
local Rules = require(Shared.Paths)
local Haptics = require(script.Parent.Haptics)
local Hud = require(script.Parent.Hud)
local Kitbag = require(script.Parent.Kitbag)
local Paths = require(script.Parent.Paths)

local PathTree = {}
local kit = Hud.kit
local lined, label = Kitbag.lined, Kitbag.label
local PANEL, LINE, WELL = Kitbag.PANEL, Kitbag.LINE, Kitbag.WELL
local EMBER, GONE = Color3.fromRGB(236, 130, 54), Color3.fromRGB(34, 35, 34)
local WIDE, TALL, ACROSS, DOWN, EDGE, TOP = 106, 42, 114, 66, 12, 22

type Box = { b: TextButton, edge: UIStroke, name: TextLabel, cost: TextLabel, pips: { Frame }, slash: Frame, stripe: Frame, node: Rules.Node }
type Line = { bits: { Frame }, from: string, to: string }

local picked: string? = nil

-- other: back to the page that's about anybody
function PathTree.show(on: Frame, other: () -> ()): ((dt: number) -> (), TextButton)
	local path = Rules.by[(Paths.known :: Rules.Known).id]
	local top = kit.make("Frame", on, { Name = "PathTop", Position = UDim2.fromOffset(12, 52), Size = UDim2.fromOffset(476, 34), BackgroundColor3 = PANEL, BackgroundTransparency = 0.1, BorderSizePixel = 0 })
	lined(top, LINE)
	label(top, 18, 10, 6, 150, 22, kit.PAINT).Text = path.label
	local points = label(top, 15, 164, 8, 100, 18)
	local track = kit.make("Frame", top, { Position = UDim2.fromOffset(270, 15), Size = UDim2.fromOffset(92, 5), BackgroundColor3 = Color3.fromRGB(48, 48, 44), BorderSizePixel = 0 })
	local fill = kit.make("Frame", track, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = EMBER, BorderSizePixel = 0 })
	local back = kit.button(top, "TRADES", { Name = "ToTrades", Position = UDim2.fromOffset(374, 3), Size = UDim2.fromOffset(98, 28), TextSize = 13, BackgroundColor3 = WELL })
	back.Activated:Connect(function()
		other()
	end)

	-- how far it goes
	local left, right, low = 99, -99, 0
	for _, n in path.nodes do
		if n.x < left then
			left = n.x
		end
		if n.x > right then
			right = n.x
		end
		if n.y > low then
			low = n.y
		end
	end
	local function at(n: Rules.Node): (number, number)
		return EDGE + (n.x - left) * ACROSS, TOP + n.y * DOWN + (if n.y > 0 then 14 else 0)
	end
	local view = kit.make("ScrollingFrame", on, {
		Name = "PathView", Position = UDim2.fromOffset(12, 90), Size = UDim2.fromOffset(476, Kitbag.HIGH - 90 - 100), BackgroundColor3 = PANEL, BackgroundTransparency = 0.1, BorderSizePixel = 0,
		ScrollBarThickness = 5, ScrollingDirection = Enum.ScrollingDirection.XY, ElasticBehavior = Enum.ElasticBehavior.Always,
		CanvasSize = UDim2.fromOffset(EDGE * 2 + (right - left) * ACROSS + WIDE, TOP + low * DOWN + TALL + 30),
	})
	lined(view, LINE)

	-- what joins them: down out of one, along, and down into the other
	local lines: { Line } = {}
	local function join(a: Rules.Node, b: Rules.Node)
		local ax, ay = at(a)
		local bx, by = at(b)
		ax, bx, ay = ax + WIDE / 2, bx + WIDE / 2, ay + TALL
		local mid = by - 10
		local function bit(x: number, y: number, w: number, h: number): Frame
			return kit.make("Frame", view, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = kit.DIM, BorderSizePixel = 0, ZIndex = 1 })
		end
		table.insert(lines, { from = a.id, to = b.id, bits = { bit(ax - 1, ay, 2, mid - ay + 2), bit(math.min(ax, bx) - 1, mid, math.abs(ax - bx) + 2, 2), bit(bx - 1, mid, 2, by - mid) } })
	end
	local byId = Rules.node[path.id]
	for _, n in path.nodes do
		for _, from in n.needs or n.any or {} do
			join(byId[from], n)
		end
	end
	local boxes: { Box } = {}
	local paint: () -> ()
	local shade: { [string]: Color3 } = {}
	for _, b in path.branches do
		shade[b.id] = b.color
		-- its name's over the first of it
		for _, n in path.nodes do
			if n.branch == b.id and n.y == 1 then
				local x, y = at(n)
				local t = label(view, 12, x + 2, y - 24, WIDE, 13, b.color)
				t.Text = b.label
				break
			end
		end
	end
	for i, n in path.nodes do
		local x, y = at(n)
		local b = kit.button(view, "", { Name = "Node_" .. n.id, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(WIDE, TALL), BackgroundColor3 = WELL, ZIndex = 2 })
		local stripe = kit.make("Frame", b, { Position = UDim2.fromOffset(5, 0), Size = UDim2.new(1, -10, 0, 2), BackgroundColor3 = shade[n.branch], BorderSizePixel = 0, ZIndex = 3 })
		local name = label(b, 13, 6, 5, WIDE - 12, 17)
		name.TextXAlignment, name.ZIndex, name.Text = Enum.TextXAlignment.Center, 3, n.label
		local cost = label(b, 11, WIDE - 46, 25, 40, 12, kit.DIM)
		cost.TextXAlignment, cost.ZIndex = Enum.TextXAlignment.Right, 3
		local pips = {}
		for k = 1, n.most do
			pips[k] = kit.make("Frame", b, { Position = UDim2.fromOffset(8 + (k - 1) * 13, 28), Size = UDim2.fromOffset(10, 6), BackgroundColor3 = kit.DIM, BorderSizePixel = 0, ZIndex = 3 })
		end
		local d = Vector2.new(WIDE - 6, TALL - 6)
		local slash = kit.make("Frame", b, { Name = "Slash", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(d.Magnitude, 1), Rotation = -math.deg(math.atan2(d.Y, d.X)), BackgroundColor3 = kit.DIM, BorderSizePixel = 0, ZIndex = 3, Visible = false })
		b.Activated:Connect(function()
			picked = n.id
			paint()
		end)
		boxes[i] = { b = b, edge = lined(b, LINE), name = name, cost = cost, pips = pips, slash = slash, stripe = stripe, node = n }
		-- one or the other
		local mate = if n.either then byId[n.either] else nil
		if mate and mate.x > n.x then
			local mx = (at(mate))
			local o = label(view, 11, (x + WIDE + mx) / 2 - 12, y + 15, 24, 12, kit.RUST)
			o.Text, o.TextXAlignment, o.ZIndex = "OR", Enum.TextXAlignment.Center, 4
		end
	end

	-- and what the one you've your thumb on is
	local foot = kit.make("Frame", on, { Name = "PathFoot", Position = UDim2.fromOffset(12, Kitbag.HIGH - 96), Size = UDim2.fromOffset(476, 84), BackgroundColor3 = PANEL, BackgroundTransparency = 0.1, BorderSizePixel = 0 })
	lined(foot, LINE)
	local called = label(foot, 16, 10, 6, 300, 19, kit.PAINT)
	local says = label(foot, 14, 10, 28, 320, 50)
	says.TextWrapped, says.TextYAlignment = true, Enum.TextYAlignment.Top
	local learn = kit.button(foot, "", { Name = "Learn", Position = UDim2.fromOffset(340, 18), Size = UDim2.fromOffset(126, 48), TextSize = 15, TextWrapped = true })
	learn.Activated:Connect(function()
		local k = Paths.known
		if k and picked and Rules.may(k, picked) then
			Net.Act:FireServer("learn", picked)
			Haptics.play("press", 0.8)
		end
	end)

	local drawn = -1
	paint = function()
		drawn = Paths.changed
		local k = Paths.known
		if not k or k.id ~= path.id then
			return
		end
		local left_ = Rules.left(k)
		local _, along = Rules.points(path, k.xp)
		points.Text = left_ .. (if left_ == 1 then " POINT" else " POINTS")
		points.TextColor3 = if left_ > 0 then EMBER else kit.DIM
		fill.Size = UDim2.fromScale(along, 1)
		for _, x in boxes do
			local n = x.node
			local has = k.nodes[n.id] or 0
			local shut = Rules.shut(k, n.id)
			local full = has >= n.most
			local lost = n.soon == true or (n.either ~= nil and (k.nodes[n.either :: string] or 0) > 0)
			local held = picked == n.id
			x.b.BackgroundColor3 = if has > 0 then Color3.fromRGB(64, 42, 26) elseif lost then GONE elseif shut then GONE else WELL
			x.b.BackgroundTransparency = if lost then 0.35 else 0
			x.edge.Color = if held then kit.PAINT elseif has > 0 then EMBER elseif not shut and left_ >= n.cost then kit.RUST else LINE
			x.edge.Thickness = if held then 2 elseif has > 0 then 1.5 else 1
			x.name.TextColor3 = if has > 0 then kit.PAINT elseif shut then kit.DIM else kit.INK
			x.name.TextTransparency = if lost then 0.4 else 0
			x.stripe.BackgroundTransparency = if has > 0 or not shut then 0 elseif lost then 0.75 else 0.5
			x.cost.Text = if full then "" elseif n.soon then "LATER" else n.cost .. (if n.cost == 1 then " PT" else " PTS")
			x.slash.Visible = lost and not n.soon
			for i, p in x.pips do
				p.BackgroundColor3 = if i <= has then EMBER else Color3.fromRGB(70, 69, 62)
				p.BackgroundTransparency = if lost then 0.5 else 0
			end
		end
		for _, l in lines do
			local lit = (k.nodes[l.from] or 0) > 0 and (k.nodes[l.to] or 0) > 0
			local open = (k.nodes[l.from] or 0) > 0
			for _, b in l.bits do
				b.BackgroundColor3 = if lit then EMBER else kit.DIM
				b.BackgroundTransparency = if lit then 0 elseif open then 0.35 else 0.65
				b.ZIndex = if lit then 2 else 1
			end
		end
		local n = if picked then byId[picked] else nil
		called.Text = if n then n.label .. (if n.most > 1 then string.format("   %d OF %d", k.nodes[n.id] or 0, n.most) else "") else path.label
		says.Text = if n then n.says else path.says
		learn.Visible = n ~= nil and n.cost > 0
		if n then
			local shut = Rules.shut(k, n.id)
			local may = Rules.may(k, n.id)
			learn.Text = if may then "LEARN IT\n" .. n.cost .. (if n.cost == 1 then " POINT" else " POINTS") elseif shut then shut else string.format("%d MORE TO GO", n.cost - left_)
			learn.BackgroundColor3 = if may then kit.SIGN else GONE
			learn.TextColor3 = if may then kit.PAINT else kit.DIM
			learn.AutoButtonColor = may
		end
	end
	-- it opens with the beginning of it in the middle
	local rx = (at(byId[path.root]))
	view.CanvasPosition = Vector2.new(math.max(0, rx + WIDE / 2 - 238), 0)
	paint()
	return function(_dt: number)
		if drawn ~= Paths.changed then
			paint()
		end
	end, boxes[1].b
end

return PathTree
