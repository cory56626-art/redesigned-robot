-- Exercise the actual director with the county clock advanced between decisions.
return function(P)
	local e, V = P.e, P.V
	local Director, People, Brain, Pace = P.server("Director"), P.server("People"), P.server("Brain"), P.server("Pace")
	local Dogs, Noise = P.server("Dogs"), P.server("Noise")
	local Day = e:require(e.game:GetService("ReplicatedStorage").Shared.Day,"server")
	local me = People.all[e.player]
	for crew = 2, 4 do
		for since = 0, 60 do
			local most, total = Pace.crowd(crew,since)
			assert(most == 2+crew+since and total == 3+3*crew+since)
			for shade = 0,100 do
				local dark = shade / 100
				local want = math.floor(1.2 + 0.8 * (crew - 1) + dark * (2 + 0.7 * (crew - 1) + 1.4 * since))
				assert(Pace.want(crew,since,dark) == want)
				assert(Pace.shot(crew,dark) == (if dark > .5 then 2 else 1))
				local wake, gun = Pace.wakes(crew,since,want)
				assert(wake == 3+crew+since and gun == wake*2)
			end
		end
	end
	P.say("co-op matches v72")
	for night, goal in {2,2,3,3,4,4,5,5,6,6,6} do
		local most, total = Pace.crowd(1,night-1)
		assert(most == goal and total == night+3)
		assert(Pace.want(1,night-1,1) == goal and Pace.want(1,night-1,0) == 1)
	end
	assert(Pace.want(1,100,1)==6 and Pace.shot(1,1)==0)
	local function clear()
		for _,w in Brain.all do Brain.remove(w) end
	end
	local function step()
		e.now += .5
		Director.step(.5)
	end
	local function at(n,hour)
		Director.began = e.now + 1000 - Day.when(n,hour)
		step()
	end
	local function visitor()
		for _, w in Brain.all do if w.kind == "doorman" then return w end end
	end
	Director.shift = 1e9 -- no incidental house sleepers while isolating the crowd
	Director.houses[1].state, Director.houses[1].till = "sealed",-100
	Director.calm = false
	local woods = me.pos
	-- Switch crew size without clearing the current crowd.
	local friend = e:join2("Friend")
	e:say2(e:require(e.game:GetService("ReplicatedStorage").Shared.Net,"server").Report,"ready")
	P.run(.8)
	assert(People.all[friend])
	local existing = Brain.spawn("fresh","fresh_denim",woods+V.new(35,0,0))
	at(3,21)
	assert(Brain.gunMost == 14 and Brain.all[existing.id])
	me.hurtAt = e.now
	assert(not Director.busy())
	e:leave2()
	P.run(.07) -- refresh People.list on the server heartbeat
	step()
	assert(Brain.gunMost == 4 and Brain.all[existing.id])
	me.hurtAt = 0
	me.pos, me.cell = V.new(1.5,15,6),102
	clear()
	for i=1,2 do
		at(i,23.6)
		assert(not visitor() and not Director.knock(1),"early visit")
	end
	local w = Brain.spawn("fresh","fresh_denim",me.pos+V.new(0,0,8))
	w.prey = me.player
	at(3,23.6)
	assert(Director.busy() and not visitor() and not Director.knock(1),"pile-up")
	w.prey, w.state, w.way = nil,"bash",P.server("Openings").by[101]
	assert(Director.busy(),"breaking in")
	Brain.remove(w)
	me.hurtAt = e.now
	for _=1,39 do step() end
	assert(not visitor() and Director.busy(),"recent hit")
	step()
	assert(visitor() and not Director.knock(1),"one visit when safe")
	clear()
	Director.calm = true
	at(4,23.6)
	assert(Director.knock(1),"sleep visit")
	clear()
	at(6,3.1)
	assert(not Director.knock(1),"too late")
	P.say("both Doorman gates passed")

	me.cell, me.pos = 0, P.Land.TOWN
	at(3,22)
	clear()
	assert(Brain.most==4 and Brain.gunMost==6,"Tallow cap")
	local source = Noise.source
	Noise.source = 300
	for i=1,15 do
		local sleeper = Brain.spawn("fresh","fresh_denim",me.pos+V.new(40,0,i),V.zAxis, "still")
		Brain.hear(sleeper,"gun",me.pos,100,me.player)
	end
	Noise.source = source
	local up = 0
	for _, z in Brain.all do if z.state ~= "still" then up += 1 end end
	assert(up==6,"gun woke "..up)
	P.say("Tallow gun woke",up)
	clear()
	me.pos = woods
	me.hp = 39
	step()
	assert(Director.busy())
	e.now += 59.9
	assert(Director.busy())
	e.now += .11
	step()
	assert(not Director.busy(),"remaining hurt cannot restart the timer")
	me.hp = 60
	step()
	me.hp = 38
	step()
	assert(not Director.busy())
	me.hp = 61
	step()
	me.hp = 39
	step()
	assert(Director.busy(),"rearmed after recovery")
	me.hp = 100
	e.now += 60.1
	step()
	local function kill()
		local foe = Brain.spawn("fresh","fresh_denim",me.pos+V.new(4,0,0))
		Brain.struck(foe,"chest",100,V.zero,1,me.player,"arrow")
	end
	kill()
	e.now += 45.1
	kill()
	assert(not Director.busy(),"kills too far apart")
	e.now += 44.9
	local dog = Dogs.spawn("mastiff","tan",me.pos+V.new(2,0,0),false,e.player,338)
	Dogs.active[e.player], Dogs.kennel[e.player] = dog, {}
	local foe = Brain.spawn("fresh","fresh_denim",me.pos+V.new(4,0,0))
	foe.hp = 1
	Dogs.defend(me,foe)
	Brain.minds.dog(dog.w,.07)
	assert(foe.dead and Director.busy(),"shared kill pair")
	e.now += 59.9
	assert(Director.busy())
	e.now += .11
	assert(not Director.busy())
	P.say("both breathers lasted 60 seconds")
	clear()
	at(3,21)
	for _=1,160 do step() end
	Director.calm = false
	local last
	for i=1,3 do last = Brain.spawn("fresh","fresh_denim",me.pos+V.new(10*i,0,0)) end
	step()
	Brain.remove(last)
	Director.shot(me.pos)
	for _=1,79 do step() end
	assert(Brain.count==2,"early replacement")
	step()
	assert(Brain.count==3,"replacement due at 40")
	P.say("replacement after 40 seconds")
	clear()
	Director.asleep = true
	for _=1,120 do step() end
	assert(Brain.count==0,"no roaming spawns while asleep")
	Director.asleep = false
	Director.breathe()
	for _=1,119 do step() end
	assert(Brain.count==0,"no roaming spawns while resting")
	step()
	assert(Brain.count==1,"send after rest")
	P.say("solo ALL RIGHT")
end
