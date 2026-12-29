-- the way in, and what there is of it afterwards (pictures only; WAYS=1 has play.luau stop at every page of it, and MENU=n
-- has it wait there and look at what's behind)
return function(P)
	local Hud, Title = P.client("Hud"), P.client("Title")
	if not P.server("People").all[P.e.player] then P.say("never got in") return end
	P.e.cx = "client"
	Hud.settings(true) P.run(0.4) P.shot("settings, in the county", 60)
	P.press("DIFFICULTY") P.run(0.4) P.shot("difficulty, in the county", 60)
	Hud.shut() P.run(0.4)
	P.say("ALL RIGHT", Title.up)
end
