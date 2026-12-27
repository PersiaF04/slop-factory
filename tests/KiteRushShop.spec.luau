-- Kite Rush's Perks card rows for the 2026-12-26 passes and products: their lines, when each
-- shows, and the boost timer on the HUD notice.
local Config = require("../games/kite-rush/Config")
local Rules = require("../templates/simulator/src/shared/Rules")
local Slots = require("../templates/simulator/src/shared/Slots")

local function item(name: string): any
	for _, group in { Config.monetization.passes, Config.monetization.products } do
		for _, entry in group do
			if entry.name == name then
				return entry
			end
		end
	end
	error(`no item {name}`)
end

return function(t)
	t.test("every pass and product has its own line, short enough for a 390 px phone", function()
		local want = {
			["+3 Pet Slots"] = "+3 critter slots, forever",
			["Rebirth Rocket"] = "Each rebirth counts x1.5",
			["Double Static"] = "x2 event currency",
			["Static Pack"] = "+2.5K Static",
			["2x Breeze 15m"] = "x2 Breeze for 15 min",
			["2x Luck 15m"] = "x2 Luck for 15 min",
			["Breeze Crate"] = "10 min of your income",
		}
		for name, line in want do
			local got = Rules.shopLine(Config, item(name))
			t.expect(got == line, `{name}: {got}`)
		end
		-- The open card is the panel slot, measured at 30 characters a line by device/Fit.
		for _, group in { Config.monetization.passes, Config.monetization.products } do
			for _, entry in group do
				local line = Rules.shopLine(Config, entry)
				t.expect(utf8.len(line) <= Slots.panel.text[1], `{entry.name}: {line}`)
			end
		end
	end)

	t.test("Static Pack shows only in the event, Raid Revive only in a raid", function()
		local pack, revive, crate = item("Static Pack"), item("Raid Revive"), item("Breeze Crate")
		t.expect(not Rules.shopShows(Config, pack, false, false))
		t.expect(Rules.shopShows(Config, pack, true, false))
		t.expect(not Rules.shopShows(Config, revive, true, false))
		t.expect(Rules.shopShows(Config, revive, true, true))
		t.expect(
			Rules.shopShows(Config, crate, false, false)
				and Rules.shopShows(Config, item("Zone Warp"), false, false)
		)
		t.expect(not Rules.shopShows(Config, item("Extra Spin"), true, true), "on the wheel card")
	end)

	t.test("the boost timer shows each running paid boost's time left", function()
		t.expect(Rules.boostBanner({ breeze = 0, luck = 0 }) == nil)
		t.expect(Rules.boostBanner({ breeze = 899 }) == "x2 Breeze 14:59")
		t.expect(Rules.boostBanner({ breeze = 61, luck = 5 }) == "x2 Breeze 1:01 Luck 0:05")
		local longest = Rules.boostBanner({ breeze = 3599, luck = 3599 }) :: string
		-- The notice wraps onto its declared lines (two since the 2x2 balance pills), so the
		-- banner must fit their combined width; Fit checks each line clears the pill.
		local room = Slots.notice.text[1] * (Slots.notice.text[2] or 1)
		t.expect(utf8.len(longest) <= room, `{longest} overflows the notice pill`)
	end)
end
