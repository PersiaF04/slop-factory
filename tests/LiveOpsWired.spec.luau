-- Live ops wiring (#335): each multiplier template's server starts LiveOps with its economy
-- and `event` multiplier stack, and its client mounts StreakPanel. Templates not wired yet
-- are listed so the list only shrinks; collector is wired.
local fs = require("@lune/fs")

local TEMPLATES = { "simulator", "tycoon", "grow", "collector" }
local PENDING = { simulator = true, tycoon = true, grow = true }

return function(t)
	for _, template in TEMPLATES do
		if PENDING[template] then
			continue
		end
		t.test(`{template}: the server starts LiveOps, the client mounts StreakPanel`, function()
			local server = fs.readFile(`templates/{template}/src/server/init.server.luau`)
			local client = fs.readFile(`templates/{template}/src/client/init.client.luau`)
			t.expect(server:find("LiveOps.start(", 1, true) ~= nil, "server starts LiveOps")
			t.expect(server:find("config = Config.liveops", 1, true) ~= nil, "from Config.liveops")
			t.expect(server:find("multipliers = ", 1, true) ~= nil, "with a multiplier stack")
			t.expect(server:find("live.push(player)", 1, true) ~= nil, "pushes on load")
			t.expect(server:find("DailyStreak", 1, true) == nil, "no second streak")
			t.expect(client:find("StreakPanel.mount(", 1, true) ~= nil, "client mounts the panel")
			local config = require(`../templates/{template}/src/shared/Config`)
			t.expect(config.liveops and config.liveops.streak ~= nil, "Config.liveops.streak")
		end)
	end
end
