-- Placement rules for the scorecard's Devices item (#295): ScreenGuis keep the safe area
-- and HUD elements are placed through Slots.luau slots, not UDim2 positions in the client.
local Placement = require("./device/Placement")

local SAFE = "gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets\n"

return function(t)
	t.test("a client that keeps the safe area and places through slots is clean", function()
		local source = SAFE .. "Fit.apply(b, Slots.train)\nrow.Size = UDim2.new(1, 0, 0, 44)\n"
		local findings = Placement.check(
			source
				.. "grid.CellSize, grid.CellPadding = UDim2.new(0.3, 0, 0, 48), UDim2.fromOffset(6, 6)"
		)
		t.expect(#findings == 0, table.concat(findings, "; "))
	end)

	t.test("the ScreenGui must sit inside the safe area and top bar", function()
		local findings = Placement.check("gui.IgnoreGuiInset = true")
		t.expect(
			findings[1] == "ScreenGui does not set ScreenInsets = CoreUISafeInsets",
			findings[1]
		)
		t.expect(findings[2] == "line 1: IgnoreGuiInset puts UI under the top bar", findings[2])
	end)

	t.test("UDim2 positions and positional UDim2 arguments are flagged", function()
		local source = SAFE
			.. "b.Position = UDim2.fromScale(0.5, 0.9)\n"
			.. 'button("Go", UDim2.fromScale(0.5, 0.9), UDim2.fromScale(0.2, 0.1))\n'
			.. "\tUDim2.fromScale(0.5, 0.97),\n"
			.. "f.Size, f.Position = UDim2.fromScale(1, 1), UDim2.fromScale(0, 0)\n"
			.. "local pets = list(UDim2.fromScale(0.01, 0.12))\n"
			.. 'local cancel = button("Cancel", UDim2.fromScale(0.5, 0.8), UDim2.fromScale(0.1, 0.1))\n'
		local findings = Placement.check(source)
		t.expect(#findings == 6, table.concat(findings, "; "))
		t.expect(
			findings[1] == "line 2: place it through a Slots.luau slot (device/Fit)",
			findings[1]
		)
		t.expect(
			findings[4] == "line 5: place it through a Slots.luau slot (device/Fit)",
			findings[4]
		)
	end)

	t.test("world UI and reasoned ignores are skipped", function()
		local source = SAFE
			.. "board.Size, board.StudsOffset = UDim2.fromOffset(160, 40), Vector3.zero\n"
			.. "x.Position = UDim2.fromScale(0, 0) -- device-check: ignore (tween start, off screen)\n"
		t.expect(#Placement.check(source) == 0)
	end)
end
