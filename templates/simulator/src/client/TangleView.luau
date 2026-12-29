--!strict
-- Tangle duel duelBar (#852 G), moving out of init.client.luau (#1756 split): the bar a
-- marker swings across on TangleSync "start", built at the tangle slot. Init's tangle block
-- still drives it; the next split PR moves that block here as TangleView.mount(env).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Slots = require(ReplicatedStorage.Simulator.Slots)

local TangleView = {}

-- The duel bar and its marker on the HUD (env.gui), dark-shaded with the accent centre band.
function TangleView.bar(env: any): (TextButton, Frame)
	local make = env.make
	local duelBar = make(
		"TextButton",
		{ Text = "", AutoButtonColor = false, Visible = false },
		env.gui,
		Slots.tangleBar
	)
	duelBar.BackgroundColor3 = env.shade
	make("UICorner", { CornerRadius = UDim.new(0, 16) }, duelBar)
	make("UIStroke", { Thickness = 4 }, duelBar)
	-- The bar is the touch target: a 44 pt floor (AGENTS Devices). In init the file-wide
	-- device check counted another button's floor for it; on its own it needs its own.
	make("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, duelBar)
	local centre = make("Frame", { BackgroundColor3 = Color3.fromHex(env.theme.accent) }, duelBar)
	centre.AnchorPoint, centre.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5) -- device-check: ignore (inside the bar)
	centre.Size = UDim2.fromScale(0.16, 0.8) -- device-check: ignore (inside a slot-placed bar)
	local marker = make("Frame", { BackgroundColor3 = Color3.new(1, 1, 1) }, duelBar)
	marker.AnchorPoint, marker.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.03, 1.1) -- device-check: ignore
	return duelBar, marker
end

return TangleView
