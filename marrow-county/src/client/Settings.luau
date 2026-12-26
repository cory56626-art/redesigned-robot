--!strict
-- What the player has chosen. Kept on this device's character of play for the session and saved by the server.
export type Settings = {
	motion: number, -- how much the camera rides the body: 0 still .. 1 full
	look: number, -- look speed
	lookY: number, -- 1 or -1 (inverted)
	blood: number, -- 0 off, 0.5 less, 1 full
	captions: boolean,
	haptics: boolean,
	bright: number, -- -1 .. 1
	holdToRun: boolean,
	crosshair: boolean, aimAssist: boolean, aimStrength: number,
	coverScreen: boolean, -- compact layout tuned for 948x1048 cover screens (opt-in)
}

local Settings: Settings = {
	motion = 1, look = 1, lookY = 1, blood = 1, captions = true, haptics = true, bright = 0, holdToRun = true, coverScreen = false,
	crosshair = true, aimAssist = true, aimStrength = .75,
}

return Settings
