-- how much things hurt. PART=kill: how many of each small gun's it takes to put down each kind, at DIST; PART=suit: how much of
-- what hits you gets through what you've got on, how long it lasts, and what the screen says about it. TOUCH=1, VIEW=474x419
return function(P)
	local e, V = P.e, P.V
	local env = require("@lune/process").env
	local rs = e.game:GetService("ReplicatedStorage")
	local Guns, Outfit = e:require(rs.Shared.Guns, "client"), e:require(rs.Shared.Outfit, "server")
	local People, Director, Brain, Gunfire = P.server("People"), P.server("Director"), P.server("Brain"), P.server("Gunfire")
	local Body, Gun, Worn, Hud = P.client("Body"), P.client("Gun"), P.client("Worn"), P.client("Hud")
	local me = People.all[e.player]
	local wrong = 0
	local function want(ok, what, ...) if not ok then wrong += 1 P.say("WRONG:", what, ...) end end
	Director.gather = 0 Director.quiet = true
	Director.calm = true for _, w in table.clone(Brain.all) do Brain.remove(w) end
	P.run(4.5) P.put(4, 300) P.run(0.3)

	if (env.PART or "kill") == "kill" then
		for _, name in string.split(env.GUNS or "nailgun gun38 pipe38 flaregun", " ") do
			for _, kind in string.split(env.KINDS or "fresh resident doorman", " ") do
				local line = {}
				for _, d in string.split(env.DIST or "10 20 30", " ") do
					local w = Brain.spawn(kind, kind .. "_logger", Body.feet + V.new(0, 0, -tonumber(d)), V.new(0, 0, 1), "wander")
					w.prey = nil P.run(0.05)
					local g = Guns.all[name]
					local n, hp = 0, w.hp
					Brain.still = true
					while not w.dead and n < tonumber(env.MOST or "40") do
						n += 1
						me.slots[1] = People.tool(name, 1, Guns.load(g.holds, 0, 0, 1)) me.hand = 1 People.sendBag(me) P.run(0.12)
						w.pos = Body.feet + V.new(0, 0, -tonumber(d))
						P.face(w.pos + V.new(0, 3.6, 0)) P.run(0.05)
						e:button(1, true) P.run(0.06) e:button(1, false) P.run(0.35)
					end
					table.insert(line, d .. " ft: " .. n)
					if not w.dead then line[#line] ..= " (still up, " .. math.floor(w.hp) .. " of " .. math.floor(hp) .. ")" end
					Brain.remove(w)
				end
				P.say(name, kind, table.concat(line, "   "))
			end
		end
		return
	end

	local tell = {}
	do local was = Hud.note Hud.note = function(line, ...) table.insert(tell, line) return was(line, ...) end end
	local function dress(names)
		me.outfit = {}
		for _, name in names do me.outfit[Outfit.all[name].place] = { name = name, wear = 1 } end
		People.sendOutfit(me) P.run(0.3)
	end
	local SUITS = { {}, { "workcoat" }, { "workcoat", "wraps", "woolhat" }, { "hidecoat", "gauntlets", "hardhat", "chaps", "toecaps" }, { "platevest", "bracers", "hockeyhelmet", "chaps", "toecaps" } }
	for i, names in SUITS do
		dress(names)
		local got, bleeds = 0, 0
		for k = 1, 600 do
			me.hp, me.bleed, me.graced = 1000, 0, 0
			for _, w in me.outfit do w.wear = 1 end
			People.hurt(me, 22, me.pos + V.new(0, 0, -4), "claw")
			got += 1000 - me.hp
			if me.bleed > 0 then bleeds += 1 end
		end
		local through, said = got / 600 / 22, 1 - Outfit.armour(me.outfit)
		me.hp = 1000 People.hurt(me, 46, me.pos + V.new(0, 0, -4), "slab")
		local slab = 1000 - me.hp
		me.hp, me.bleed = 100, 0
		P.say(string.format("%-60s through %.2f (the screen says %.2f)  %4.1f of a resident's to put you down  bleeds %2d%%  a Doorman's 46 does %.0f", if #names > 0 then table.concat(names, " ") else "nothing", through, said, 100 / (22 * through), bleeds / 6, slab))
		want(math.abs(through - said) < 0.04, "what the screen says is so", through, said)
		-- and how long it lasts
		local w = me.outfit.body
		if w then
			w.wear = 1
			local n = 0
			while w.wear > 0 and n < 200 do n += 1 w.wear = Outfit.after(w, 22) end
			P.say("   the " .. w.name .. " lasts", n, "of them, all in the chest")
		end
	end
	-- what's said about it
	me.hp = 100
	dress({ "workcoat", "bracers" })
	table.clear(tell)
	for k = 1, 12 do me.hp, me.graced = 100, 0 People.hurt(me, 22, me.pos + V.new(0, 0, -4), "claw") P.run(0.2) if k == 3 or k == 6 then P.shot("hit " .. k) end P.run(0.6) end
	for _, line in tell do P.say("   note:", line) end
	want(#tell >= 4, "it says so", #tell)
	me.hp, me.bleed = 72, 0 People.sendBody(me, true) P.run(1.5)
	local Watch = P.client("Watch")
	Watch.press() P.run(1.2)
	if env.TOUCH then local b = P.has("PACK") if b then P.press("PACK") end else P.tap("I") end
	P.run(1) P.shot("the pack")
	me.outfit.arms.wear = 0.2 me.hp, me.bleed = 40, 0.6 me.arm = 0.6 People.sendOutfit(me) People.sendBody(me, true) P.run(0.6) P.shot("worse")
	P.say(if wrong == 0 then "ALL RIGHT" else wrong .. " WRONG")
end
