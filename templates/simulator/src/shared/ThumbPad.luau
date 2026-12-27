--!strict
-- ThumbPad (#1199): the mobile action buttons' pure rules. Where Roblox's own touch jump button
-- lives (the PlayerModule's TouchGui, which client/ui/JumpSkin dresses in paper), how far a
-- press sinks a medallion, and the cooldown a ring drains after a press (client/ui/CooldownRing).
-- Display only: the server decides every gain, and Slots keeps every HUD button clear of the
-- jump button (tests/SimulatorLayout.spec.luau).
--
--   local jump = ThumbPad.find(playerGui, ThumbPad.JUMP)
--   local first, second = ThumbPad.legs(ThumbPad.left(pressedAt, now, cooldown), cooldown)

local ThumbPad = {}

-- The PlayerModule's touch jump button, under PlayerGui.
ThumbPad.JUMP = table.freeze({ "TouchGui", "TouchControlFrame", "JumpButton" })
ThumbPad.ART = 0.86 -- the medallion's share of the jump button, so its rim stays on the hit area
ThumbPad.SINK = 0.06 -- a press drops the medallion this share of its height onto its shadow

-- What is left of a `length` s cooldown pressed at `start`, at `now`: 1 just pressed, 0 ready.
function ThumbPad.left(start: number, now: number, length: number): number
	if length <= 0 then
		return 0
	end
	return math.clamp(1 - (now - start) / length, 0, 1)
end

-- A ring drawn as shared/TrainPower.ring(left) drains in two linear legs: the left half empties
-- first, then the right. The seconds each leg takes from `left` of a `length` s cooldown.
function ThumbPad.legs(left: number, length: number): (number, number)
	local rest, half = math.clamp(left, 0, 1) * math.max(length, 0), math.max(length, 0) / 2
	return math.max(rest - half, 0), math.min(rest, half)
end

-- Walks `path` down from `root` by FindFirstChild; nil until every link exists.
function ThumbPad.find(root: any, path: { string }): any?
	local node = root
	for _, name in path do
		node = node and node:FindFirstChild(name)
	end
	return node
end

return table.freeze(ThumbPad)
