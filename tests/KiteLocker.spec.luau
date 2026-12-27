-- Kite Locker (#1191): every tier and event kite, owned or locked, its source, and what Equip
-- asks the server for.
local Config = require("../games/kite-rush/Config")
local KiteLocker = require("../templates/simulator/src/shared/KiteLocker")
local KiteTiers = require("../games/kite-rush/shared/KiteTiers")

local TIERS = KiteTiers.TIERS

local function find(entries: { any }, key: string): any
	for _, e in entries do
		if e.key == key then
			return e
		end
	end
	return nil
end

return function(t)
	t.test("a fresh save flies the first tier kite; everything else is locked", function()
		local entries = KiteLocker.entries(Config, TIERS, { level = 0, owned = {} })
		local events = #Config.event.kites + #Config.events[1].kites
		t.expect(#entries == #TIERS + events, "every tier and event kite is listed")
		t.expect(entries[1].key == "tier:1" and entries[1].flying, "the flown kite leads")
		for i = 2, #entries do
			t.expect(not entries[i].owned and not entries[i].flying, `{entries[i].key} locked`)
			t.expect(#entries[i].sourceText > 0, `{entries[i].key} says where it comes from`)
		end
		t.expect(find(entries, "tier:2").source == "shop", "tier kites come from the Shop")
		local frisbee, thopter = find(entries, "event:frisbee"), find(entries, "event:thopter")
		t.expect(frisbee.sourceText:find(Config.event.name, 1, true) ~= nil, "named event")
		t.expect(thopter.sourceText:find(Config.events[1].name, 1, true) ~= nil, "other events")
	end)

	t.test("the level's tier kite flies; earlier ones are outgrown, not equippable", function()
		local entries = KiteLocker.entries(Config, TIERS, { level = 12, owned = {} })
		local index = KiteLocker.tierIndex(TIERS, 12)
		t.expect(index == 3, "level 12 flies the third tier")
		t.expect(find(entries, "tier:3").flying, "it flies")
		t.expect(find(entries, "tier:1").outgrown and find(entries, "tier:2").outgrown, "outgrown")
		t.expect(not KiteLocker.intent(find(entries, "tier:1")), "an outgrown kite has no Equip")
		t.expect(not KiteLocker.intent(find(entries, "tier:3")), "nor the flown one")
		t.expect(not KiteLocker.intent(find(entries, "tier:4")), "nor a locked one")
		t.expect(
			entries[1].key == "tier:3" and entries[2].owned and entries[3].owned,
			"owned first"
		)
	end)

	t.test("an owned event kite equips by id; the tier kite then equips back with nil", function()
		local state = { level = 5, owned = { "frisbee", "thopter" } }
		local entries = KiteLocker.entries(Config, TIERS, state)
		local ok, id = KiteLocker.intent(find(entries, "event:thopter"))
		t.expect(ok and id == "thopter", "equip sends the event kite's id")
		t.expect(not KiteLocker.intent(find(entries, "tier:2")), "the tier kite already flies")
		state.flying = "frisbee"
		entries = KiteLocker.entries(Config, TIERS, state)
		t.expect(entries[1].key == "event:frisbee", "the flown event kite leads")
		t.expect(not find(entries, "tier:2").flying, "the tier kite stops flying")
		local back, none = KiteLocker.intent(find(entries, "tier:2"))
		t.expect(back and none == nil, "the tier kite equips with nil")
	end)

	t.test("a flown id the save does not own never shows as flying", function()
		local entries =
			KiteLocker.entries(Config, TIERS, { level = 0, owned = {}, flying = "hammer" })
		t.expect(not find(entries, "event:hammer").flying, "not owned, not flying")
		t.expect(find(entries, "tier:1").flying, "the tier kite still flies")
	end)
end
