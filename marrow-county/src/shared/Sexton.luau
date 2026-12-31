--!strict
-- Written by assets/people/sexton.py. Where the bell sits, and what's in it, from the bone they ride on.
export type Plate = { bone: string, at: CFrame, size: Vector3 }

return {
	bell = { bone = "Chest", at = CFrame.new(-0.0097, 0.4754, -0.6145, 1, 0, 0, -0, 0.9894, -0.1451, -0, 0.1451, 0.9894), size = Vector3.new(2.155, 2.301, 1.839) },
	hollow = { bone = "Chest", at = CFrame.new(0, 0.3207, -0.649, 1, 0, 0, -0, 0.9894, -0.1451, -0, 0.1451, 0.9894), size = Vector3.new(1.812, 1.927, 1.546) },
	tongue = { bone = "Chest", at = CFrame.new(0, 0.4024, -0.6307, 1, 0, 0, -0, 0.9894, -0.1451, -0, 0.1451, 0.9894), size = Vector3.new(0.500, 1.560, 0.506) },
} :: { [string]: Plate }
