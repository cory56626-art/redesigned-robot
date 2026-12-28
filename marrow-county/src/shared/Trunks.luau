--!strict
-- Where the trunk is in each of the tree models. Two studs up, which is about where an axe meets it: how far it stands from the
-- middle of the model, how thick it is out to the corners, and how all of that changes for each stud above. Measured off the
-- meshes on Roblox (which face the other way about from the files they were made in).
-- facet: the ones with seven flat sides, and which way the middle of the first of them faces. The rest are near enough round.
export type Trunk = { x: number, z: number, r: number, lx: number, lz: number, thin: number, facet: number? }

local function trunk(x: number, z: number, r: number, lx: number, lz: number, thin: number, facet: number?): Trunk
	return { x = x, z = z, r = r, lx = lx, lz = lz, thin = thin, facet = facet and math.rad(facet) }
end

local Trunks: { [string]: Trunk } = {
	pine1 = trunk(1.77, -0.17, 1.7, -0.07, 0.07, 0.06, 57),
	pine2 = trunk(1.31, 0.88, 1.84, -0.01, -0.02, 0.09, 58),
	pine3 = trunk(0, 0, 1.55, -0.02, 0.02, 0.03, 57),
	snag1 = trunk(-0.34, 2.1, 0.96, -0.12, -0.09, 0.03, 56),
	snag2 = trunk(-1.64, 1.31, 0.95, 0.16, -0.08, 0.04, 57),
	snag3 = trunk(0.03, 0.04, 0.76, 0, 0, 0.1, nil),
	snag4 = trunk(-0.07, -0.05, 0.78, 0, 0, 0.03, nil),
	snag5 = trunk(0, 0, 0.92, 0, 0, 0.12, nil),
	spruce1 = trunk(0.86, 0.57, 0.5, 0.04, -0.03, 0.06, nil),
	spruce2 = trunk(-0.65, 0.35, 0.42, 0.06, 0, 0.05, nil),
}

return Trunks
