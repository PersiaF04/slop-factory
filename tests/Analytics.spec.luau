local fs = require("@lune/fs")
local Analytics = require("../packages/framework/src/Analytics")

local function recorder()
	local log = {}
	return log,
		function(player, event)
			table.insert(log, `{player}|{event.kind}|{event.name}|{event.value}`)
		end
end

return function(t)
	t.test("onboarding steps log once each and session length is reported", function()
		local log, sink = recorder()
		local time = 10
		local analytics = Analytics.new(sink, function()
			return time
		end)
		analytics.joined("p1")
		analytics.onboarding("p1", "FirstCollect")
		analytics.onboarding("p1", "FirstCollect")
		time = 70
		analytics.left("p1")
		t.expect(#log == 3, `expected 3 events, got {#log}`)
		t.expect(log[1] == "p1|onboarding|Joined|1")
		t.expect(log[2] == "p1|onboarding|FirstCollect|2")
		t.expect(log[3] == "p1|custom|SessionEnded|60")
	end)

	t.test("economy and custom events", function()
		local log, sink = recorder()
		local analytics = Analytics.new(sink)
		analytics.economy("p1", "Sink", "Coins", 50, 150, "Shop", "speed_upgrade")
		analytics.custom("p1", "Rebirth", 2)
		t.expect(log[1] == "p1|economy|Shop|50" and log[2] == "p1|custom|Rebirth|2")
		t.expect(not pcall(analytics.economy, "p1", "Steal", "Coins", 1, 1, "Shop"), "bad flow")
		t.expect(not pcall(analytics.custom, "p1", "Undocumented"), "unknown event")
		t.expect(not pcall(analytics.onboarding, "p1", "Nope"), "unknown step")
	end)

	t.test("every event name is documented", function()
		local docs = fs.readFile("docs/analytics.md")
		for _, list in { Analytics.ONBOARDING, Analytics.CUSTOM } do
			for _, name in list do
				t.expect(
					string.find(docs, `\`{name}\``, 1, true),
					`{name} missing from docs/analytics.md`
				)
			end
		end
	end)
end
