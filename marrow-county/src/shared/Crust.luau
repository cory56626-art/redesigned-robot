--!strict
-- Written by assets/people/crust.py. Where each lot of a Crusted's plates sits, from the bone it rides on.
export type Plate = { bone: string, at: CFrame, size: Vector3 }

return {
	headR = { bone = "Head", at = CFrame.new(0.1388, 0.2754, 0.0227, 1, -0, -0, 0, 0.9999, -0.0152, 0, 0.0152, 0.9999), size = Vector3.new(0.842, 1.110, 1.087) },
	headL = { bone = "Head", at = CFrame.new(-0.1115, 0.2502, 0.0401, 1, -0, -0, 0, 0.9999, -0.0152, 0, 0.0152, 0.9999), size = Vector3.new(0.948, 1.035, 1.070) },
	backR = { bone = "Chest", at = CFrame.new(0.7199, 0.9394, 0.1457, 1, -0, -0, -0, 0.9914, -0.1306, 0, 0.1306, 0.9914), size = Vector3.new(1.354, 1.273, 1.323) },
	backL = { bone = "Chest", at = CFrame.new(-0.7082, 0.9409, 0.1551, 1, -0, -0, -0, 0.9914, -0.1306, 0, 0.1306, 0.9914), size = Vector3.new(1.373, 1.283, 1.381) },
} :: { [string]: Plate }
