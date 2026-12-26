return function(P)
	local e, V = P.e, P.V
	local storage = e.game:GetService("ReplicatedStorage")
	local Dog = e:require(storage.Shared.Dog, "server")
	local Rig = e:require(storage.Shared.Rig, "server")
	local Beast = e:require(storage.Shared.Beast, "server")
	local function ground(p)
		return V.new(p.X,0,p.Z), V.yAxis
	end
	for _, breed in Dog.BREED_LIST do
		local model = storage.Beasts["dog_"..breed]:Clone()
		local rig = Rig.read(model)
		local face = V.new(0,0,-1)
		for _, fps in { 30, 60 } do
			local b = Beast.new(rig, Dog.plan, 101, V.zero, face, ground)
			local speed = Dog.stats(breed, 101, 1, 0).runSpeed
			local lift, miss, rear, contacts = 0, 0, 0, {0,0}
			for frame = 1, fps * 3 do
				Beast.step(b, 1/fps, {pos = face*(speed*frame/fps), vel = face*speed, face = face, mode = "pursue", jaw = 0, near = 1})
				if frame > fps then
					rear = math.max(rear, math.abs(b.rear))
					for i=1,2 do
						local l = b.legs[i]
						local sole = rig.world[l.tip].Position.Y + l.sole.Y
						lift = math.max(lift, sole)
						if l.down then
							miss = math.max(miss, math.abs(sole))
							if math.abs(sole) < .1 then contacts[i] += 1 end
						end
					end
				end
			end
			assert(rear < .01, "swing must not lift the pelvis off flat ground")
			assert(contacts[1] >= fps*.25 and contacts[2] >= fps*.25, "each paw makes repeated ground contact")
			assert(miss < .08 and lift < .5, "planted and recovering paw heights")
			P.say(string.format("%s %dfps lift %.2f miss %.2f rear %.2f contact %d %d", breed,fps,lift,miss,rear,contacts[1],contacts[2]))
		end
		model:Destroy()
	end
end
