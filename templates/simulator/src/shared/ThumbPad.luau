--!strict
-- ThumbPad (#1199): the mobile action buttons' pure rules. Where Roblox's own touch jump button
-- lives (the PlayerModule's TouchGui, which client/ui/JumpSkin dresses in paper) and how far a
-- press sinks its medallion. Display only: Slots keeps every HUD button clear of the jump
-- button (tests/SimulatorLayout.spec.luau).
--
--   local jump = ThumbPad.find(playerGui, ThumbPad.JUMP)

local ThumbPad = {}

-- The PlayerModule's touch jump button, under PlayerGui.
ThumbPad.JUMP = table.freeze({ "TouchGui", "TouchControlFrame", "JumpButton" })
ThumbPad.ART = 0.86 -- the medallion's share of the jump button, so its rim stays on the hit area
ThumbPad.SINK = 0.06 -- a press drops the medallion this share of its height onto its shadow

-- Walks `path` down from `root` by FindFirstChild; nil until every link exists.
function ThumbPad.find(root: any, path: { string }): any?
	local node = root
	for _, name in path do
		node = node and node:FindFirstChild(name)
	end
	return node
end

return table.freeze(ThumbPad)
