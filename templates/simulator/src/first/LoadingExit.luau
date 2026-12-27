--!strict
-- How the loading screen leaves (#1427): once the place and the first batch are loaded a
-- Tap to play button shows and continues by itself after AUTO_SECONDS; Skip shows after
-- SKIP_SECONDS while still loading. Pure apart from `build`, which takes the engine types
-- as `rbx`.

local LoadingExit = {}

LoadingExit.AUTO_SECONDS = 3 -- Tap to play continues on its own after this
LoadingExit.SKIP_SECONDS = 5 -- Skip appears this far in, while still loading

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

-- The Tap to play button over the card's bar, hidden until ready.
function LoadingExit.build(rbx: any, card: any, text: string, colours: any): any
	local play = rbx.Instance.new("TextButton")
	play.Name = "Play"
	play.AnchorPoint = rbx.Vector2.new(0.5, 1)
	play.Position = rbx.UDim2.new(0.5, 0, 1, -62)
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
	return play
end

return LoadingExit
