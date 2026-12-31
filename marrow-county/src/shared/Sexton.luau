--!strict
-- Written by assets/people/sexton.py. Where each half of the bell sits, and the wheel, from the bone they ride on.
export type Plate = { bone: string, at: CFrame, size: Vector3 }

return {
	rope = { bone = "Spine", at = CFrame.new(0.228, 3.5712, 4.2849, 1, 0, -0, 0, 0.7433, -0.669, 0, 0.669, 0.7433), size = Vector3.new(0.000, 0.000, 0.000) },
	mouth = { bone = "Spine", at = CFrame.new(-0.1917, -0.4629, -1.3231, 1, 0, -0, 0, 0.7433, -0.669, 0, 0.669, 0.7433), size = Vector3.new(0.000, 0.000, 0.000) },
	crown = { bone = "Spine", at = CFrame.new(0, 2.997, 1.3788, 1, 0, -0, 0, 0.7433, -0.669, 0, 0.669, 0.7433), size = Vector3.new(0.000, 0.000, 0.000) },
	bell = { bone = "Spine", at = CFrame.new(-0.9485, 0.8395, -0.0913, 1, 0, -0, 0, 0.7433, -0.669, 0, 0.669, 0.7433), size = Vector3.new(3.704, 5.953, 4.974) },
	half = { bone = "Spine", at = CFrame.new(0.6638, 0.9276, -0.0943, 1, 0, -0, 0, 0.7433, -0.669, 0, 0.669, 0.7433), size = Vector3.new(3.656, 5.804, 5.327) },
	wheel = { bone = "Spine", at = CFrame.new(0.0389, 1.9779, 1.89, 1, 0, -0, 0, 0.7433, -0.669, 0, 0.669, 0.7433), size = Vector3.new(5.527, 5.979, 2.727) },
} :: { [string]: Plate }
