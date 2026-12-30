-- Funnel (#1756): the first-session funnel fires each step once ever, kept in the save's
-- data.funnel so a rejoin doesn't re-fire it. The steps land server-side where the action is.
local fs = require("@lune/fs")
local Analytics = require("../packages/framework/src/Analytics")
local Funnel = require("../templates/simulator/src/server/Funnel")

local function rig()
	local log = {} :: { string }
	local analytics = Analytics.new(function(player, event)
		table.insert(log, `{player}:{event.name}={event.value}`)
	end)
	return analytics, log
end

return function(t)
	t.test("every step is a documented custom event", function()
		for _, name in Funnel.STEPS do
			t.expect(table.find(Analytics.CUSTOM, name), `{name} is not in Analytics.CUSTOM`)
		end
	end)

	t.test("init.server wires each step once, server-side", function()
		-- init.server and the blocks the #1756 split moved out of it (hatching, the join flow).
		local source = ""
		for _, file in { "init.server", "HatchServer", "JoinServer" } do
			source ..= fs.readFile(`templates/simulator/src/server/{file}.luau`)
		end
		for _, name in Funnel.STEPS do
			local pattern = `Funnel%)?%.step%(%w*%.?analytics, player, %w+, "{name}"%)`
			local _, sites = string.gsub(source, pattern, "")
			t.expect(sites == 1, `{name}: {sites} wire sites`)
		end
	end)

	t.test("each step fires once, in funnel order", function()
		local analytics, log = rig()
		local data = {}
		for _, name in Funnel.STEPS do
			t.expect(Funnel.step(analytics, "p", data, name), `{name} should fire`)
		end
		t.expect(
			table.concat(log, ",")
				== "p:FunnelJoined=1,p:FunnelTrained=2,p:FunnelHatched=3,p:FunnelMinigame=4,p:FunnelRebirth=5"
		)
		for _, name in Funnel.STEPS do
			t.expect(not Funnel.step(analytics, "p", data, name), `{name} fired twice`)
		end
		t.expect(#log == 5, `expected 5 events, got {#log}`)
	end)

	t.test("a rejoin doesn't re-fire saved steps", function()
		local first = rig()
		local data = {}
		Funnel.step(first, "p", data, "FunnelJoined")
		Funnel.step(first, "p", data, "FunnelTrained")
		local rejoined, log = rig() -- a new server's analytics over the same save
		for _, name in Funnel.STEPS do
			Funnel.step(rejoined, "p", data, name)
		end
		t.expect(
			table.concat(log, ",") == "p:FunnelHatched=3,p:FunnelMinigame=4,p:FunnelRebirth=5",
			"the funnel resumes where the save left off"
		)
	end)

	t.test("an unknown step errors and logs nothing", function()
		local analytics, log = rig()
		t.expect(not pcall(Funnel.step, analytics, "p", {}, "FunnelFly"))
		t.expect(#log == 0)
	end)
end
