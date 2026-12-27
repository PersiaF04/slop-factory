-- The 390 pt landscape phone (#1569): Fit's `landscape` screen lays out measured (text) slots
-- only, so a tap slot without text was never checked there, where most players hold the phone
-- (and the only way Kite Rush plays: shared/Orientation). This runs every template's slots on
-- the full landscape screen. Kite Rush (simulator) must be clean. The other templates were
-- built portrait-first: their findings today are pinned in KNOWN so the list only shrinks.
-- A new finding fails; a fixed one must leave KNOWN.
local fs = require("@lune/fs")
local Fit = require("../packages/framework/src/device/Fit")

local FULL = "landscapeTaps"

-- Template -> its 390 pt landscape findings on 2026-12-27, for that template's lane to fix.
local KNOWN: { [string]: { string } } = {
	collector = { "bar: touch target 675x31", "visitBar: touch target 300x21" },
	obby = {
		"pass[1]: touch target 165x21",
		"pass[2]: touch target 165x21",
		"skip: touch target 225x27",
	},
	grow = {
		"expand: touch target 127x21",
		"home: touch target 127x21",
		"indexButton: touch target 127x21",
		"seeds[1]: touch target 127x21",
		"seeds[2]: touch target 127x21",
		"seeds[3]: touch target 127x21",
		"seeds[4]: touch target 127x21",
		"seeds[5]: touch target 127x21",
		"store[1]: touch target 127x21",
		"store[2]: touch target 127x21",
		"store[3]: touch target 127x21",
		"trade: touch target 127x21",
		"visit: touch target 127x21",
	},
	rng = {
		"auto: touch target 105x21",
		"roll: touch target 225x37",
		"store[1]: touch target 105x21",
		"store[2]: touch target 105x21",
		"store[3]: touch target 105x21",
	},
}

local function findings(slots: any): { string }
	local out = {}
	for _, f in Fit.check(slots, FULL) do
		local short = string.gsub(string.gsub(f, `^{FULL} `, ""), " under 44$", "")
		table.insert(out, short)
	end
	table.sort(out)
	return out
end

return function(t)
	local full = table.clone(Fit.SCREENS.landscape)
	full.measuredOnly = nil
	Fit.SCREENS[FULL] = full -- not in Fit.ORDER, so no other audit sees it

	t.test("the full landscape screen is the 390 pt phone, touch on", function()
		t.expect(full.viewport.Y == 390 and full.touch, "390 tall, touch")
		local tiny = { b = { size = { 0.1, 0.05 }, pos = { 0, 0 }, anchor = { 0, 0 }, tap = true } }
		t.expect(#findings(tiny) == 1 and #Fit.check(tiny, "landscape") == 0, "the gap it closes")
	end)

	for _, template in fs.readDir("templates") do
		local path = `templates/{template}/src/shared/Slots.luau`
		if not fs.isFile(path) then
			continue
		end
		t.test(`{template}'s HUD fits a 390 pt landscape phone with 44 pt targets`, function()
			local found = findings(require(`../{path}`))
			local known = table.clone(KNOWN[template] or {})
			table.sort(known)
			local seen = {}
			for _, f in found do
				seen[f] = true
				t.expect(table.find(known, f) ~= nil, `{template} {f} on a 390 pt landscape phone`)
			end
			for _, f in known do
				t.expect(seen[f], `{template} {f} is fixed: drop it from KNOWN`)
			end
		end)
	end

	t.test("Kite Rush has nothing pinned", function()
		t.expect(KNOWN.simulator == nil, "the beta game is held to zero")
	end)
end
