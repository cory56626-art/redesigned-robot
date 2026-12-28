-- What you're good at: the page for it, who you were, getting better by doing things, and settling on a habit; and that it's
-- all still there when you've died and when you've been away.
return function(P)
	local e, V = P.e, P.V
	local rs = e.game:GetService("ReplicatedStorage")
	local People, Brain, Trades, Forage = P.server("People"), P.server("Brain"), P.server("Trades"), P.server("Forage")
	local Hud, Watch, Learned = P.client("Hud"), P.client("Watch"), P.client("Learned")
	local Skills = e:require(rs.Shared.Skills, "server")
	local net = e:require(rs.Shared.Net, "server")
	P.client("Settings").coverScreen = e.view.X < 600
	P.server("Director").calm = true
	Brain.still = true
	for _, w in Brain.all do Brain.remove(w) end
	local bad, good = 0, 0
	local function want(ok, ...) if ok then good += 1 else bad += 1 P.say("WRONG:", ...) end end
	local me = People.all[e.player]
	local function sheet() return e.wrap(e.player.PlayerGui.Hud.Page):FindFirstChild("Pack") end
	local function find(name) return sheet() and sheet():FindFirstChild(name, true) end
	local function tap(name) local b = find(name) want(b, "there's no", name) if b then P.touch(b) P.run(0.3) end return b end
	local function open()
		Watch.press() P.run(0.5)
		P.touch(P.has("PACK") or P.has("I   PACK")) P.run(0.3)
		want(sheet(), "it won't open")
	end
	-- nobody at all, to begin with: nothing's any different for it
	for name, kind in Skills.KINDS do want(me.sk[name] == (if kind == "x" then 1 else 0), name, "isn't nothing", me.sk[name]) end
	open()
	tap("TabSKILLS")
	want(find("Before").Visible, "it asks who you were")
	P.shot("who were you", 5)
	tap("Was_logger")
	P.shot("a logger", 5)
	tap("ThatWasMe")
	want(me.known.was == "logger" and Skills.rank(me.known.xp.woods) == 2, "you were a logger", me.known.was)
	want(find("Tree").Visible and Learned.known.was == "logger", "and it's on to what you know")
	P.shot("once a logger", 5)
	e:say(net.Act, "was", "nurse") P.run(0.2)
	want(me.known.was == "logger" and not me.known.xp.care, "only the once")
	-- too soon
	tap("Fork1_2")
	want(find("Settle").Text == "AT RANK 3", "it's not time", find("Settle").Text)
	P.touch(find("Settle")) P.run(0.2)
	e:say(net.Act, "habit", "woods", 1, "steady") P.run(0.2)
	want(next(me.known.habits) == nil, "nothing's settled")
	Hud.shut("Pack")
	-- by doing it
	P.run(0.5)
	local before = me.known.xp.hands or 0
	me.counts.stick, me.counts.fibre = 3, 9 People.sendBag(me)
	P.run(1.3)
	want(Forage.hand(me, "cord"), "made some cord")
	P.run(0.3)
	want((me.known.xp.hands or 0) > before, "and there's something learnt from it", me.known.xp.hands)
	People.learn(me, "woods", 130)
	P.run(0.2)
	want(Skills.rank(me.known.xp.woods) == 3 and Learned.known.xp.woods > 240, "rank three", me.known.xp.woods)
	P.shot("it says so", 5)
	open()
	want(find("TabSKILLS").Mark.Visible, "there's something to settle on")
	tap("TabSKILLS")
	P.shot("a fork", 5)
	tap("Fork1_2")
	want(find("Settle").Text == "SETTLE ON THIS", "now you can")
	P.shot("steady draw", 5)
	tap("Settle")
	want(me.known.habits.woods1 == "steady" and math.abs(me.sk.draw - 0.75) < 1e-6 and math.abs(Learned.sum.draw - 0.75) < 1e-6, "a steady draw", me.sk.draw)
	want(not find("Settle").Visible or find("Settle").Text ~= "SETTLE ON THIS", "and that's that")
	e:say(net.Act, "habit", "woods", 1, "forager") P.run(0.2)
	want(me.known.habits.woods1 == "steady", "there's no changing it")
	P.shot("settled", 5)
	-- somebody who's been at it for weeks
	for _, t in Skills.all do People.learn(me, t.id, ({ fight = 1200, quiet = 700, hands = 2300, woods = 900, care = 90, legs = 1500 })[t.id]) end
	P.run(0.3)
	Trades.settle(me, "hands", 1, "saver") Trades.settle(me, "hands", 2, "pockets")
	P.run(0.3)
	tap("Trade_hands")
	P.shot("weeks of it", 5)
	want(e:require(rs.Shared.Items, "server").room(me.counts) == 13, "three more places", e:require(rs.Shared.Items, "server").room(me.counts))
	tap("TabPACK")
	P.shot("three more places", 5)
	tap("Trade_quiet")
	Hud.shut("Pack")
	-- and none of it goes with you
	local xp = me.known.xp.hands
	People.hurt(me, 500, me.pos + V.new(0, 0, 3), "claw")
	P.run(1)
	want(not me.alive, "dead")
	P.run(14)
	local again = People.all[e.player]
	want(again ~= me and again.alive, "up again")
	want(again.known.xp.hands == xp and again.known.habits.hands2 == "pockets" and again.known.was == "logger", "and you still know it")
	want(again.sk.slots == 3 and Learned.sum.slots == 3, "with the pockets")
	-- on the page and off it
	local page = {}
	Trades.fill(e.player, page)
	again.known, again.sk = Skills.none(), Skills.sum(nil)
	Trades.arrive(e.player, page)
	want(again.known.xp.hands == xp and again.sk.slots == 3, "it keeps")
	-- nonsense off the page comes to nothing
	local k = Skills.kept({ xp = { fight = 1e9, quiet = "lots", nothing = 5 }, habits = { fight1 = "pockets", fight2 = "edge", quiet1 = "feet" }, was = "king" })
	want(Skills.rank(k.xp.fight) == 10 and not k.xp.quiet and not k.habits.fight1 and k.habits.fight2 == "edge" and not k.habits.quiet1 and k.was == nil, "nonsense")
	P.say(string.format("skills: %d right, %d wrong", good, bad))
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
