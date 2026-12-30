-- Live ops wiring (#335): each multiplier template's server starts LiveOps with its economy
-- and `event` multiplier stack, and its client mounts StreakPanel. Templates not wired yet
-- would be listed so the list only shrinks; every one is wired now. Templates whose spec has no
-- currency (#336) build their options with Rules.liveops or Hooks.liveops instead.
local fs = require("@lune/fs")

local TEMPLATES = {
	"simulator",
	"tycoon",
	"grow",
	"collector",
	"obby",
	"raise",
	"tame",
	"rng",
	"defense",
	"fighter",
	"rpg",
}
local NO_STACK = {
	obby = "Rules.liveops(Config.liveops, Config.returns)",
	tame = "Hooks.liveops(Config.liveops)",
	rng = "Rules.liveops(Config.liveops, Config.returns)",
	rpg = "Hooks.liveops(Config.liveops)",
}
local PENDING = {}

return function(t)
	for _, template in TEMPLATES do
		if PENDING[template] then
			continue
		end
		t.test(`{template}: the server starts LiveOps, the client mounts StreakPanel`, function()
			-- EconomyServer (#1756): the simulator's LiveOps.start moved with the block.
			local eco = `templates/{template}/src/server/EconomyServer.luau`
			local join = `templates/{template}/src/server/JoinServer.luau`
			local server = fs.readFile(`templates/{template}/src/server/init.server.luau`)
				.. (fs.isFile(eco) and fs.readFile(eco) or "")
				.. (fs.isFile(join) and fs.readFile(join) or "")
			local client = fs.readFile(`templates/{template}/src/client/init.client.luau`)
			t.expect(server:find("LiveOps.start(", 1, true) ~= nil, "server starts LiveOps")
			local options = NO_STACK[template] or "Config.liveops"
			t.expect(server:find(`config = {options}`, 1, true) ~= nil, `from {options}`)
			t.expect(server:find("multipliers = ", 1, true) ~= nil, "with a multiplier stack")
			t.expect(server:find("live.push(player)", 1, true) ~= nil, "pushes on load")
			t.expect(server:find("DailyStreak", 1, true) == nil, "no second streak")
			t.expect(client:find("StreakPanel.mount(", 1, true) ~= nil, "client mounts the panel")
			local config = require(`../templates/{template}/src/shared/Config`)
			if NO_STACK[template] then
				local module = string.match(NO_STACK[template], "^(%a+)%.")
				local shared = require(`../templates/{template}/src/shared/{module}`)
				config = { liveops = shared.liveops(config.liveops, config.returns) }
			end
			t.expect(config.liveops and config.liveops.streak ~= nil, "Config.liveops.streak")
		end)
	end
end
