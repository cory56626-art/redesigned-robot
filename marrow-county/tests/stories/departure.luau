return function(P)
	local e, People = P.e,P.server("People")
	assert(P.mode and People.all[e.player] and #People.list==1)
	local me = People.all[e.player]
	local net = e:require(e.game:GetService("ReplicatedStorage").Shared.Net,"server")
	e:say(net.Report,"ready")
	P.run(.3)
	assert(People.all[e.player]==me and #People.list==1,"one entry even after retry")
	P.client("Hud").settings(true)
	assert(P.has("INVITE FRIENDS"))
	P.say("departure ALL RIGHT")
end
