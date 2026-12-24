--!strict
-- Written by assets/people/grown.py. Where what they've grown sits, from the bone it rides on.
export type Plate = { bone: string, at: CFrame, size: Vector3 }

return {
	breast = { bone = "Chest", at = CFrame.new(-0.0017, 0.4912, -0.4639, 1, -0, -0, 0, 0.9914, -0.131, 0, 0.131, 0.9914), size = Vector3.new(1.559, 1.850, 0.810) },
	shinR = { bone = "CalfR", at = CFrame.new(-0.0165, 0.9182, 0.0378, 0.9969, 0.079, -0, 0.0789, -0.9958, 0.0473, 0.0037, -0.0472, -0.9989), size = Vector3.new(0.689, 1.839, 0.873) },
	clubR = { bone = "LoArmR", at = CFrame.new(0.0277, 1.0099, -0.0702, 0.7442, 0.6631, 0.0804, 0.5061, -0.4813, -0.7157, -0.4359, 0.5733, -0.6938), size = Vector3.new(1.333, 1.347, 1.533) },
	shinL = { bone = "CalfL", at = CFrame.new(0.0155, 0.9128, 0.0179, 0.9969, -0.079, -0, -0.0789, -0.9958, 0.0473, -0.0037, -0.0472, -0.9989), size = Vector3.new(0.773, 1.877, 0.867) },
	clubL = { bone = "LoArmL", at = CFrame.new(-0.0049, 0.9875, -0.013, 0.7442, -0.6631, -0.0804, -0.5061, -0.4813, -0.7157, 0.4359, 0.5733, -0.6938), size = Vector3.new(1.282, 1.273, 1.502) },
	scabA = { bone = "Chest", at = CFrame.new(-0.0012, 0.4666, -0.0417, 1, -0, -0, 0, 0.9914, -0.131, 0, 0.131, 0.9914), size = Vector3.new(1.480, 1.778, 1.326) },
	scabB = { bone = "ThighR", at = CFrame.new(0.0114, 0.681, 0.0793, 0.9957, 0.0927, -0, 0.0924, -0.9928, -0.0762, -0.0071, 0.0759, -0.9971), size = Vector3.new(0.714, 1.848, 0.778) },
	scabC = { bone = "UpArmL", at = CFrame.new(-0.0071, 0.4896, 0.0038, 0.7442, -0.6631, -0.0804, -0.6664, -0.7452, -0.023, -0.0447, 0.0707, -0.9965), size = Vector3.new(0.935, 1.060, 0.637) },
	scabD = { bone = "ThighL", at = CFrame.new(0.0164, 0.7013, 0.0687, 0.9957, -0.0927, -0, -0.0924, -0.9928, -0.0762, 0.0071, 0.0759, -0.9971), size = Vector3.new(0.713, 1.624, 0.757) },
	scabE = { bone = "UpArmR", at = CFrame.new(0.0185, 0.4304, 0.0138, 0.7442, 0.6631, 0.0804, 0.6664, -0.7452, -0.023, 0.0447, 0.0707, -0.9965), size = Vector3.new(0.951, 1.047, 0.617) },
} :: { [string]: Plate }
