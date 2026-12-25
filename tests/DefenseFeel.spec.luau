local Config = require("../templates/defense/src/shared/Config")
local Feel = require("../templates/defense/src/shared/Feel")

local function snap(wave, lives, cash, towers, enemies, pending)
	return {
		wave = wave,
		lives = lives,
		cash = { me = cash },
		towers = towers or {},
		enemies = enemies or {},
		pending = pending or 0,
	}
end

local function actions(events)
	local names = {}
	for _, event in events do
		table.insert(names, `{event.action}:{event.kind}`)
	end
	return table.concat(names, ",")
end

return function(t)
	t.test("own placements and upgrades get feedback on their pad, others' don't", function()
		local before = snap(1, 20, 250, { t1 = { owner = "me", spot = 2, level = 0 } }, { e = {} })
		local after = snap(1, 20, 70, {
			t1 = { owner = "me", spot = 2, level = 1 },
			t2 = { owner = "me", spot = 4, level = 0 },
			t3 = { owner = "you", spot = 5, level = 0 },
		}, { e = {} })
		local events = Feel.events(Config, before, after, "me")
		t.expect(#events == 2, actions(events))
		for _, event in events do
			t.expect(event.kind == "reward" and (event.spot == 2 or event.spot == 4))
		end
	end)

	t.test("a cleared wave pops the cash gained once; boss waves and wins are a wow", function()
		local fighting = snap(3, 20, 100, {}, { e1 = {} }, 2)
		local events = Feel.events(Config, fighting, snap(3, 20, 160), "me")
		t.expect(actions(events) == "WaveCleared:reward" and events[1].amount == 60)
		t.expect(#Feel.events(Config, snap(3, 20, 160), snap(3, 20, 160), "me") == 0, "once")
		t.expect(
			#Feel.events(Config, fighting, snap(3, 20, 100, {}, {}, 1), "me") == 0,
			"still spawning"
		)
		local boss = Feel.events(Config, snap(5, 20, 0, {}, { b = {} }), snap(5, 20, 120), "me")
		t.expect(actions(boss) == "WaveCleared:wow")
		-- A whole wave spawned and killed between two snapshots still counts.
		t.expect(
			actions(Feel.events(Config, snap(3, 20, 100), snap(4, 20, 150), "me"))
				== "WaveCleared:reward"
		)
	end)

	t.test("a leak is the funny fail, and the lobby snapshot plays nothing", function()
		local events = Feel.events(
			Config,
			snap(2, 20, 0, {}, { e = {} }),
			snap(2, 18, 0, {}, { e = {} }),
			"me"
		)
		t.expect(actions(events) == "Leak:fail" and events[1].amount == -2)
		t.expect(#Feel.events(Config, snap(0, 0, 0), snap(0, 20, 250), "me") == 0)
		local ended = snap(10, 5, 0, { t1 = { owner = "me", spot = 1, level = 2 } })
		ended.result = "won"
		local fresh = snap(0, 20, 150, { t1 = { owner = "me", spot = 3, level = 0 } })
		t.expect(actions(Feel.events(Config, ended, fresh, "me")) == "Place:reward", "new match")
	end)
end
