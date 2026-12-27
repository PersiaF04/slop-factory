-- Kite Locker panel (#1191): the pick survives a refresh, and the Equip button names its state.
local Config = require("../games/kite-rush/Config")
local KiteLocker = require("../templates/simulator/src/shared/KiteLocker")
local KiteLockerPanel = require("../templates/simulator/src/client/ui/KiteLockerPanel")
local KiteTiers = require("../games/kite-rush/shared/KiteTiers")
local Theme = require("../templates/simulator/src/shared/Theme")

local TEXT = KiteLocker.TEXT

return function(t)
	t.test("the pick stays on its kite across a refresh, else the flown kite", function()
		local state = { level = 5, owned = { "frisbee" } }
		local entries = KiteLocker.entries(Config, KiteTiers.TIERS, state)
		t.expect(KiteLockerPanel.pick(entries, nil).key == "tier:2", "opens on the flown kite")
		t.expect(KiteLockerPanel.pick(entries, "event:hammer").key == "event:hammer", "kept")
		t.expect(KiteLockerPanel.pick(entries, "gone").key == "tier:2", "a missing pick falls back")
		t.expect(KiteLockerPanel.pick({}, nil) == nil, "nothing to show")
	end)

	t.test("Equip says what it does, and its words read on its fill", function()
		local cases = {
			{ { owned = true, flying = true }, TEXT.flying },
			{ { owned = true, outgrown = true }, TEXT.outgrown },
			{ { owned = false }, TEXT.locked },
			{ { owned = true }, TEXT.equip },
		}
		for _, c in cases do
			local label, fill = KiteLockerPanel.action(c[1], TEXT)
			t.expect(label == c[2], label)
			local ink = Theme.textOn(Theme.base, fill)
			t.expect(Theme.contrast(ink, (Theme.base :: any)[fill]) >= 4.5, `{label} reads`)
		end
	end)
end
