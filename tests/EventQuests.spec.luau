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

	t.test("the client waits on the event remotes only for an event spec", function()
		-- The server makes ClaimEventQuest only `if Config.event`: an unguarded WaitForChild
		-- hangs every other game's HUD.
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		for _, name in { "ClaimEventQuest", "EventQuestSync" } do
			local at, count = 1, 0
			while true do
				local hit = string.find(client, `WaitForChild("{name}")`, at, true)
				if not hit then
					break
				end
				count += 1
				local before = string.sub(client, math.max(1, hit - 60), hit)
				t.expect(string.find(before, "if Config.event", 1, true) ~= nil, `{name} gated`)
				at = hit + 1
			end
			t.expect(count > 0, `{name} looked up`)
		end
	end)

	t.test("older saves without the slate lazy-init", function()
		local data = { quests = {} } -- a veteran save predating eventQuests
		EventQuests.progress(kite, data, "beacons", 2)
		t.expect(EventQuests.state(kite, data)[3].got == 2, "progress lands on a fresh slate")
	end)
end
