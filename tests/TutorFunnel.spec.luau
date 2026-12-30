-- TutorFunnel (#1756): every minigame's locked tutorial logs TutorStarted / TutorFinished /
-- TutorSkipped once per game per save — the funnel's start, finish and skip legs. The marks
-- live in data.funnel, so a rejoin doesn't re-fire them; the value is the game's MinigameList
-- row. A skip is the only server-side not-finished signal: leaving mid-tutorial.
local fs = require("@lune/fs")
local Analytics = require("../packages/framework/src/Analytics")
local Funnel = require("../templates/simulator/src/server/Funnel")
local List = require("../templates/simulator/src/shared/MinigameList")
local Tutorials = require("../templates/simulator/src/shared/Tutorials")

local function indexOf(id: string): number
	for i, row in List.TEXT.rows do
		if row[1] == id then
			return i
		end
	end
	return 0
end

-- The same wiring init.server builds: shared/Tutorials' tutor hook into server/Funnel.tutor.
local function rig(save: any)
	local log = {} :: { string }
	local send = Analytics.new(function(player, event)
		table.insert(log, `{player}:{event.name}={event.value}`)
	end)
	local api = Tutorials.new({
		save = function()
			return save
		end,
		push = function() end,
		tutor = function(player, data, id, kind, index)
			Funnel.tutor(send, player, data, id, kind, index)
		end,
	})
	return api, log
end

return function(t)
	t.test("every tutor leg is a documented custom event", function()
		for _, name in Funnel.TUTOR do
			t.expect(table.find(Analytics.CUSTOM, name), `{name} is not in Analytics.CUSTOM`)
		end
	end)

	t.test("init.server wires the Tutorials tutor hook into Funnel.tutor once", function()
		local source = fs.readFile("templates/simulator/src/server/init.server.luau")
		local _, sites = string.gsub(source, "Funnel%).tutor%(", "")
		t.expect(sites == 1, `expected 1 Funnel.tutor wire site, got {sites}`)
		t.expect(source:find("tutor = function", 1, true), "Tutorials.new gets a tutor hook")
	end)

	t.test("start -> finish fires each leg once, valued by the game's row", function()
		for _, id in { "race", "dive", "gust" } do
			local api, log = rig({})
			local row = indexOf(id)
			t.expect(api.enter("ann", id), `{id}: first entry`)
			t.expect(api.finish("ann", id), `{id}: finished`)
			t.expect(
				table.concat(log, ",") == `ann:TutorStarted={row},ann:TutorFinished={row}`,
				`{id}: got {table.concat(log, ",")}`
			)
		end
	end)

	t.test("start -> skip fires once; a restarted attempt repeats neither", function()
		local api, log = rig({})
		t.expect(api.enter("ann", "dive"), "first entry")
		api.leave("ann") -- abandoned the guided run
		t.expect(api.enter("ann", "dive"), "the unfinished tutorial runs again")
		api.leave("ann")
		local row = indexOf("dive")
		t.expect(
			table.concat(log, ",") == `ann:TutorStarted={row},ann:TutorSkipped={row}`,
			`got {table.concat(log, ",")}`
		)
	end)

	t.test("marks are per minigame, and a rejoin doesn't re-fire saved legs", function()
		local save = {}
		local first = rig(save)
		t.expect(first.enter("ann", "dive"), "dive starts")
		t.expect(first.enter("ann", "race"), "race starts too")
		first.leave("ann") -- leaves the race's tutorial active: its skip leg
		local second, log = rig(save) -- a new server over the same save
		t.expect(second.enter("ann", "dive"), "dive restarts")
		t.expect(second.finish("ann", "dive"), "dive finishes")
		t.expect(
			table.concat(log, ",") == `ann:TutorFinished={indexOf("dive")}`,
			`only the unsaved leg fires: {table.concat(log, ",")}`
		)
	end)

	t.test("leaving or finishing with no tutorial in play logs nothing", function()
		local api, log = rig({})
		api.leave("ann")
		t.expect(not api.finish("ann", "nope"), "unknown id")
		t.expect(#log == 0, `expected no events, got {table.concat(log, ",")}`)
		t.expect(api.finish("ann", "dive"), "a bare finish still completes the tutorial")
		t.expect(
			table.concat(log, ",") == `ann:TutorFinished={indexOf("dive")}`,
			"the finish leg fires without a start"
		)
	end)

	t.test("no tutor hook keeps the runner working", function()
		local api = Tutorials.new({
			save = function()
				return { tutorials = {} }
			end,
			push = function() end,
		})
		t.expect(api.enter("ann", "dive") and api.finish("ann", "dive"), "enter then finish")
		api.leave("ann")
	end)
end
