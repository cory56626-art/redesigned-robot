-- Put the dog in the exact line to each prop. The prop still owns the button.
return function(P)
	local e,V,CF=P.e,P.V,P.CF
	local Brain,People,Dogs,World=P.server("Brain"),P.server("People"),P.server("Dogs"),P.server("World")
	local Body,I=P.client("Body"),P.client("Interact")
	local Dog=e:require(e.game:GetService("ReplicatedStorage").Shared.Dog,"server")
	local me=People.all[e.player]
	P.server("Director").calm=true
	for _,w in Brain.all do Brain.remove(w) end
	Brain.still=true
	me.hp,me.food,me.water=100,1,1
	me.counts.meat=1
	People.sendBag(me)
	People.sendBody(me,true)
	local prop=World.item("stick",CF.new(me.pos),1)
	for i,breed in Dog.BREED_LIST do
		local d=Dogs.spawn(breed,"tan",me.pos-V.zAxis*4,false,e.player,i)
		Dogs.active[e.player],Dogs.kennel[e.player]=d,{}
		local at=d.anchor.Position
		P.face(at)
		local function expect(key)
			P.run(.28)
			local got=I.choice and I.choice.key
			assert(got==key,breed.." expected "..key.." got "..tostring(got))
		end
		prop.CFrame=CF.new(at+(at-Body.cf.Position).Unit*.45)
		for _,key in {"search","bench","chest","stove","bed"} do
			prop:SetAttribute("Use",key)
			expect(key)
		end
		prop:SetAttribute("Use","")
		me.bleed,me.counts.rags=.6,1
		People.sendBag(me)
		People.sendBody(me,true)
		expect("mend")
		me.bleed=0
		People.sendBody(me,true)
		expect("dog")
		assert(I.choice.verb=="PET")
		P.face(at+V.xAxis*3)
		P.run(.25)
		assert(not I.choice or I.choice.verb~="PET")
		Dogs.leave(e.player)
	end
	prop:Destroy()
	Brain.still=false
	local d=Dogs.spawn("cur","red",me.pos+V.zAxis*4,false,e.player,2)
	Dogs.active[e.player],Dogs.kennel[e.player]=d,{}
	P.run(4)
	local start=d.w.pos
	P.face(start+V.yAxis)
	P.run(.5)
	local one=P.client("Herd").all[d.w.id]
	assert(one.companion and one.hoof.body.mode=="sit","missing sit pose: "..one.hoof.body.mode)
	local target=me.pos+(start-me.pos)*1.08
	local p=World.item("stick",CF.new(target+V.yAxis*2),1)
	p.Size=V.new(3,3,2)
	p:SetAttribute("Use","search")
	P.face(p.Position)
	P.run(.3)
	assert(I.choice and I.choice.key=="search",tostring(I.choice and I.choice.key).." "..tostring((p.Position-Body.cf.Position).Magnitude))
	P.tap("E",.25)
	P.run(2.3)
	assert((d.w.pos-start).Magnitude>2,"step away from the search")
	P.say("dog_space ALL RIGHT")
end
