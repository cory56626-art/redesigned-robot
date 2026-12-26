-- Check the posed bones, not just the points the gait solver asked for.
return function(P)
	local e,V=P.e,P.V
	local storage=e.game:GetService("ReplicatedStorage")
	local Dog=e:require(storage.Shared.Dog,"client")
	local Rig=e:require(storage.Shared.Rig,"client")
	local Beast=e:require(storage.Shared.Beast,"client")
	local face=-V.zAxis
	for _,breed in Dog.BREED_LIST do
		local mesh=storage.Beasts["dog_"..breed]:Clone()
		local rig=Rig.read(mesh)
		for _,surface in {"level","slope","stairs","down","cross"} do
			local function ground(at)
				local h=if surface=="level" then 0 elseif surface=="slope" then -.22*at.Z elseif surface=="down" then (if at.Z>0 then .5 else 0) elseif surface=="cross" then .24*at.X else (if at.Z>0 then 0 else .5)
				return V.new(at.X,h,at.Z),if surface=="slope" then V.new(0,1,.22).Unit elseif surface=="cross" then V.new(-.24,1,0).Unit else V.yAxis
			end
			local b=Beast.new(rig,Dog.plan,108,V.zero,face,ground)
			local base,miss=0,0
			for _,mode in {"still","sit","sleep","sit","heel"} do
				for frame=1,48 do
					Beast.step(b,1/30,{pos=V.zero,vel=V.zero,face=face,mode=mode,near=1,jaw=0})
					if mode~="still" then
						for _,leg in b.legs do
							local foot=rig.world[leg.tip] * rig.home[leg.tip].Rotation:Inverse() * leg.sole
							miss=math.max(miss,math.abs(foot.Y-ground(foot).Y))
						end
					end
				end
				local height=rig.world[rig.index.Pelvis].Y
				if mode=="still" then base=height
				elseif mode=="heel" then assert(math.abs(height-base)<.12,"stand back up")
				else assert(height<base*.7,"haunches lower") end
			end
			assert(miss<.055,breed.." "..surface.." sole error "..miss)
		end
		mesh:Destroy()
	end
	P.say("rest_pose ALL RIGHT")
end
