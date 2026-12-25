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
}

export type Info = {
	touch: boolean,
	gamepad: boolean,
	smallScreen: boolean,
	lowEnd: boolean,
	preset: string, -- "phonePortrait" | "phoneLandscape" | "tablet" | "desktop" | "console"
}

local Device = {}

Device.SMALL_SHORT_SIDE = 500 -- phones are under this many points on their short side
Device.LOW_END_FPS = 40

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
	}
end

-- Live facts from Roblox services. Call on the client.
function Device.read(fps: number?): Info
	local input = game:GetService("UserInputService")
	local gui = game:GetService("GuiService")
	local camera = workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.new(1920, 1080)
	return Device.classify({
		touch = input.TouchEnabled,
		keyboard = input.KeyboardEnabled,
		gamepad = input.GamepadEnabled,
		tenFoot = gui:IsTenFootInterface(),
		viewport = { X = size.X, Y = size.Y },
		fps = fps,
	})
end

return Device
