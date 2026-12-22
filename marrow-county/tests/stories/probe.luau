return function(P)
	local e = P.e
	local Body, Interact = P.client("Body"), P.client("Interact")
	P.run(1)
	local bar
	for _, d in e.workspace.World.Items:GetChildren() do if d:GetAttribute("First") then bar = d end end
	local at = bar.CFrame.Position
	P.put(at.X + 1, at.Z + 3)
	P.face(at)
	P.run(0.5)
	P.say("feet", Body.feet, "eye", Body.cf.Position, "bar", at, "size", bar.Size, "tag", bar:HasTag("Use"), bar:GetAttribute("Use"))
	local eye = Body.cf.Position
	e.cx = "client"
	local hit = Body.cast(eye, at - eye)
	P.say("angle", math.deg(math.acos((at - eye).Unit:Dot(Body.cf.LookVector))), "hit", hit and hit.Instance.Name, hit and hit.Position)
	P.say("choice", Interact.choice and Interact.choice.verb, "active", Interact.active and Interact.active.verb)
end
