-- The Tempest questline (#981): spec `event.quests` tracked on the save, claimed once.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local EventQuests = require("../templates/simulator/src/shared/EventQuests")

return function(t)
	local kite = luau.load(fs.readFile("games/kite-rush/Config.luau"))()

	t.test("kite-rush lists five ordered steps", function()
		t.expect(#EventQuests.state(kite, {}) == 5, "five questline steps")
	end)

	t.test("progress moves its own kind, capped at the target", function()
		local data = {}
		EventQuests.progress(kite, data, "earnEvent", 1200)
		EventQuests.progress(kite, data, "raidWin", 1)
		local rows = EventQuests.state(kite, data)
		t.expect(rows[2].got == 1200 and not rows[2].done, "Static Cling counts Static earned")
		t.expect(rows[5].done, "Unmask the Sovereign finishes on a raid win")
		t.expect(rows[1].got == 0 and rows[4].got == 0, "other kinds untouched")
		EventQuests.progress(kite, data, "earnEvent", 99999)
		rows = EventQuests.state(kite, data)
		t.expect(rows[2].got == rows[2].goal and rows[2].done, "capped at the target")
	end)

	t.test("a finished step claims its reward exactly once", function()
		local data = {}
		EventQuests.progress(kite, data, "shields", 10)
		local reward = EventQuests.claim(kite, data, "shields")
		t.expect(reward ~= nil and reward.currency == "Static" and reward.amount == 3000)
		t.expect(EventQuests.claim(kite, data, "shields") == nil, "never twice")
		t.expect(EventQuests.claim(kite, data, "hopper") == nil, "unfinished pays nothing")
		t.expect(EventQuests.claim(kite, data, "nope") == nil, "unknown id pays nothing")
		local rows = EventQuests.state(kite, data)
		t.expect(rows[4].claimed and rows[4].done, "the card shows it claimed")
		EventQuests.progress(kite, data, "shields", 10) -- a claimed step stops counting
		t.expect(EventQuests.state(kite, data)[4].got == 10, "claimed stays at target")
	end)

	t.test("older saves without the slate lazy-init", function()
		local data = { quests = {} } -- a veteran save predating eventQuests
		EventQuests.progress(kite, data, "beacons", 2)
		t.expect(EventQuests.state(kite, data)[3].got == 2, "progress lands on a fresh slate")
	end)
end
