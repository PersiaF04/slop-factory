--!strict
-- How the loading screen leaves (#1427): once the place and the first batch are loaded a
-- Tap to play button shows and continues by itself after AUTO_SECONDS; Skip shows after
-- SKIP_SECONDS while still loading. The exit is a torn-paper wipe, or a plain cross-fade
-- under reduced motion and Lite. Pure apart from `build`, which takes the engine types as `rbx`.

local LoadingExit = {}

LoadingExit.AUTO_SECONDS = 3 -- Tap to play continues on its own after this
LoadingExit.SKIP_SECONDS = 5 -- Skip appears this far in, while still loading
LoadingExit.WIPE_SECONDS = 0.7
LoadingExit.TEETH = 8 -- torn-paper teeth along the sheet's trailing edge

-- The screen's phase: "loading", "ready" (Tap to play) or "leave". `cap` counts as ready, so
-- a stuck asset still reaches Tap to play; a tap or a skip leaves at once.
function LoadingExit.phase(s: {
	elapsed: number,
	readyAt: number?,
	cap: number,
	tapped: boolean?,
	skipped: boolean?,
}): string
	if s.tapped or s.skipped then
		return "leave"
	end
	local readyAt: number
	if s.readyAt ~= nil then
		readyAt = s.readyAt
	elseif s.elapsed >= s.cap then
		readyAt = s.cap
	else
		return "loading"
	end
	return if s.elapsed - readyAt >= LoadingExit.AUTO_SECONDS then "leave" else "ready"
end

-- Skip shows only while loading, from SKIP_SECONDS on.
function LoadingExit.skipShown(elapsed: number, phase: string): boolean
	return phase == "loading" and elapsed >= LoadingExit.SKIP_SECONDS
end

-- "fade" under reduced motion or on Lite (a low-end device), otherwise "wipe".
function LoadingExit.style(reduced: boolean, lowEnd: boolean?): string
	return if reduced or lowEnd then "fade" else "wipe"
end

-- The Tap to play button over the card's bar, hidden until ready, and the torn shade teeth
-- on the sky's right edge that trail the wipe as the screen slides off to the left.
-- The teeth stay hidden (they would notch the edge) until the wipe shows them.
function LoadingExit.build(
	rbx: any,
	card: any,
	sky: any,
	text: string,
	colours: any
): (any, { any })
	local play = rbx.Instance.new("TextButton")
	play.Name = "Play"
	play.AnchorPoint = rbx.Vector2.new(0.5, 1)
	play.Position = rbx.UDim2.new(0.5, 0, 1, -60)
	play.Size = rbx.UDim2.fromOffset(200, 48)
	play.Visible = false
	play.BackgroundColor3, play.BorderSizePixel = colours.accent, 0
	play.Font = (rbx.Enum.Font :: any)[colours.font]
	play.TextSize, play.TextColor3, play.Text = 22, colours.outline, text
	local round = rbx.Instance.new("UICorner")
	round.CornerRadius = rbx.UDim.new(0, 10)
	round.Parent = play
	local stroke = rbx.Instance.new("UIStroke")
	stroke.Color, stroke.Thickness = colours.outline, 2.5
	stroke.ApplyStrokeMode = rbx.Enum.ApplyStrokeMode.Border
	stroke.Parent = play
	local Vector2 = rbx.Vector2 -- the device check reads literal `Vector2.new`
	local floor = rbx.Instance.new("UISizeConstraint")
	floor.MinSize = Vector2.new(44, 44)
	floor.Parent = play
	play.Parent = card
	local teeth = {}
	for i = 1, LoadingExit.TEETH do
		local tooth = rbx.Instance.new("Frame")
		tooth.Name = `Tooth{i}`
		tooth.AnchorPoint = rbx.Vector2.new(0.5, 0.5)
		tooth.Position = rbx.UDim2.fromScale(1, (i - 0.5) / LoadingExit.TEETH)
		tooth.Size = rbx.UDim2.fromScale(1 / LoadingExit.TEETH, 1 / LoadingExit.TEETH)
		tooth.SizeConstraint = rbx.Enum.SizeConstraint.RelativeYY
		tooth.Rotation = 45
		tooth.BackgroundColor3, tooth.BorderSizePixel = colours.shade, 0
		tooth.Visible = false
		tooth.Parent = sky
		teeth[i] = tooth
	end
	return play, teeth
end

return LoadingExit
