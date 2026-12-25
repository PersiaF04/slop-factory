-- The tame HUD (#736): every element sits at a Slots.luau slot that fits every Fit screen,
-- and every text slot is measured, so Fit checks it unclipped and apart from the rest.
local Fit = require("../packages/framework/src/device/Fit")
local Slots = require("../templates/tame/src/shared/Slots")

return function(t)
	t.test("HUD slots fit every screen, text unclipped and apart", function()
		local findings = Fit.audit(Slots)
		t.expect(#findings == 0, table.concat(findings, "; "))
	end)

	t.test("every text slot is measured", function()
		for name, slot in Slots do
			local unmeasured = name == "meter" or name == "hint" -- a bar; OnboardingHint's own
			t.expect(unmeasured or slot.text, `{name} has no measured text`)
		end
	end)

	t.test("one bottom-row button per menu entry, Stop in the middle, labels unclipped", function()
		local Rules = require("../templates/tame/src/shared/Rules")
		t.expect(Slots.row.count == #Rules.MENU, `{Slots.row.count} row slots`)
		t.expect(table.find(Rules.MENU, "stop") == 3, "Stop sits in the middle")
		for _, id in Rules.MENU do
			local label = Rules.TEXT[id]
			t.expect(type(label) == "string" and #label <= Slots.row.text[1], `{id} label`)
		end
		t.expect(Slots.row.tap and Slots.row.pos[2] == 1, "the row sits at the bottom")
		local meterBottom = Slots.meter.pos[2]
		t.expect(meterBottom <= 1 - Slots.row.size[2], "the meter sits above the row")
	end)
end
