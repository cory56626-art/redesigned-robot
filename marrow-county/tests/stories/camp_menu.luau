-- Enter through the same input and act steps as a player, including the
-- release of the button that brought the sheet up.
local Enum=require("@lune/roblox").Enum
return function(P)
	local e,V=P.e,P.V
	local People,Brain=P.server("People"),P.server("Brain")
	local Hud,Input,I=P.client("Hud"),P.client("Input"),P.client("Interact")
	P.server("Director").calm=true
	for _,w in Brain.all do Brain.remove(w) end
	local me=People.all[e.player]
	local bag=me.counts
	bag.wood,bag.stone,bag.meat,bag.cooked=10,4,3,0
	e:resize(948,1048)
	P.client("Settings").coverScreen=true
	P.put(-45,274)
	me.root.CFrame=P.CF.new(me.pos+V.yAxis*2.95)
	assert(P.server("Forage").hand(me,"campfire"))
	local fire=P.server("Campfires").owned[e.player]
	P.face(fire.pit.Position)
	P.run(.6)
	local gui=e.player.PlayerGui
	local function context(device)
		if device=="keys" then
			P.tap("E")
		elseif device=="pad" then
			local x={UserInputType=Enum.UserInputType.Gamepad1,KeyCode=Enum.KeyCode.ButtonX,Position=V.zAxis,Delta=V.zero}
			e:fire("UserInputService","InputBegan",x,false)
			P.run(.08)
			e:fire("UserInputService","InputEnded",x,false)
		else
			local b=gui.Touch.context
			assert(gui.Touch.Enabled and b.Visible)
			local f=P.finger(1)
			P.down(f,b.AbsolutePosition.X+b.AbsoluteSize.X/2,b.AbsolutePosition.Y+b.AbsoluteSize.Y/2)
			P.run(.08)
			P.up(f)
		end
		P.run(.3)
	end
	local function open(device)
		assert(not Hud.menu and I.choice and I.choice.key=="fire","no TEND FIRE prompt")
		context(device)
		assert(Input.device==device and Hud.menu and not Input.enabled,device.." opening press closed the sheet")
		local menu=e.wrap(gui.Hud.Page.Hearth)
		local at,size=menu.AbsolutePosition,menu.AbsoluteSize
		assert(at.X>=0 and at.Y>=0 and at.X+size.X<=948 and at.Y+size.Y<=1048)
	end
	for n,device in {"touch","pad","keys"} do
		if device=="touch" then Input.usedTouch() P.run(.4) end
		open(device)
		if device=="touch" then assert(P.press("BACK")) else context(device) end
		P.run(.35)
		assert(not Hud.menu and Input.enabled and not gui.Hud.Page:FindFirstChild("Hearth"))
		local function pick(i,label)
			open(device)
			if device=="keys" then P.tap(({"One","Two","Three","Four"})[i])
			else assert(P.press(label),label) end
			P.run(.4)
			assert(not Hud.menu)
		end
		pick(1,"ROAST MEAT\n1 RAW MEAT")
		P.run(5.2)
		assert(bag.cooked==n and bag.meat==3-n)
		local before,wood=fire.left,bag.wood
		pick(3,"ADD WOOD\n+1 MINUTE")
		assert(fire.left>before+55 and bag.wood==wood-1)
		pick(4,"PUT OUT")
		assert(fire.left==0)
		pick(3,"RELIGHT\n1 WOOD")
		assert(fire.left>57 and fire.left<=60 and bag.wood==wood-2)
		P.say(device,"campfire ALL RIGHT")
	end
end
