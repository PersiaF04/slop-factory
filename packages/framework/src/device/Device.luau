--!strict
-- What the player is holding. Templates read this instead of sniffing UserInputService.
-- `classify` is pure; `read` gathers the facts from the live services.

export type Facts = {
	touch: boolean,
	keyboard: boolean,
	gamepad: boolean,
	tenFoot: boolean, -- GuiService:IsTenFootInterface()
	viewport: { X: number, Y: number },
	fps: number?, -- recent average frame rate, if measured
	preferred: string?, -- "touch" | "keyboard" | "gamepad", when read gathers it
}

export type Info = {
	touch: boolean,
	gamepad: boolean,
	smallScreen: boolean,
	lowEnd: boolean,
	preset: string, -- "phonePortrait" | "phoneLandscape" | "tablet" | "desktop" | "console"
	preferred: string?, -- the input in use now, not just enabled (#1902: SPACE on a phone)
}

local Device = {}

Device.SMALL_SHORT_SIDE = 500 -- phones are under this many points on their short side
Device.LOW_END_FPS = 40

-- One frame's step of a smoothed frame rate for `read`: averages frame *durations*, so a
-- stutter (two fast frames, one slow) reads as the rate it really sustains (#1569).
function Device.smoothFps(fps: number, dt: number): number
	local frame = 1 / math.max(fps, 1)
	frame += (math.max(dt, 1e-3) - frame) * 0.05
	return 1 / frame
end

function Device.classify(facts: Facts): Info
	local x, y = facts.viewport.X, facts.viewport.Y
	local short = math.min(x, y)
	local smallScreen = short < Device.SMALL_SHORT_SIDE
	local preset
	if facts.tenFoot or (facts.gamepad and not facts.touch and not facts.keyboard) then
		preset = "console"
	elseif facts.touch and smallScreen then
		preset = if y > x then "phonePortrait" else "phoneLandscape"
	elseif facts.touch then
		preset = "tablet"
	else
		preset = "desktop"
	end
	return {
		touch = facts.touch,
		gamepad = facts.gamepad,
		smallScreen = smallScreen,
		lowEnd = facts.fps ~= nil and facts.fps < Device.LOW_END_FPS,
		preset = preset,
		preferred = facts.preferred,
	}
end

-- Live facts from Roblox services. Call on the client.
function Device.read(fps: number?): Info
	local input = game:GetService("UserInputService")
	local gui = game:GetService("GuiService")
	local camera = workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.new(1920, 1080)
	-- PreferredInput names the mode in use: TouchEnabled is capability, and a laptop
	-- with a touchscreen still wants its key glyphs (#1902). Name-matched, not Enum
	-- equality, so a missing enum member can't misread Touch (#1902 round 4).
	local mode = (input :: any).PreferredInput
	local name = if mode then (mode :: any).Name else nil
	local preferred = if name == "Touch"
		then "touch"
		elseif name == "Gamepad" or name == "MicroGamepad" then "gamepad"
		else "keyboard"
	return Device.classify({
		touch = input.TouchEnabled,
		keyboard = input.KeyboardEnabled,
		gamepad = input.GamepadEnabled,
		tenFoot = gui:IsTenFootInterface(),
		viewport = { X = size.X, Y = size.Y },
		fps = fps,
		preferred = preferred or "keyboard",
	})
end

return Device
