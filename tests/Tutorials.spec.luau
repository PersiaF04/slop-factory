-- Tutorials (#1611): a first entry into a listed minigame is its guided run; finishing saves the
-- id once; saves from before v6 migrate with none done.
local Config = require("../templates/simulator/src/shared/Config")
local GoMinigame = require("../templates/simulator/src/server/GoMinigame")
local List = require("../templates/simulator/src/shared/MinigameList")
local Rules = require("../templates/simulator/src/shared/Rules")
local SaveSchema = require("../packages/framework/src/SaveSchema")
local Tutorials = require("../templates/simulator/src/shared/Tutorials")

local function rig(save: any)
	local pushes = {}
	local api = Tutorials.new({
		save = function()
			return save
		end,
		push = function(_, payload)
			table.insert(pushes, payload)
		end,
	})
	return api, pushes
end

return function(t)
	t.test("fresh saves have none done; v1 and v5 saves migrate to {}", function()
		local schema = SaveSchema.new({
			version = Config.saveVersion,
			defaults = Rules.defaults(Config),
			migrations = Rules.migrations,
		})
		t.expect(next(schema:fresh().tutorials) == nil, "fresh: none done")
		for _, old in { { rebirths = 3 }, { _version = 5, rebirths = 3 } } do
			local data = schema:load(old) :: any
			t.expect(
				data._version == Config.saveVersion and data.rebirths == 3,
				"migrated, progress kept"
			)
			t.expect(next(data.tutorials) == nil, "defaults to {}")
		end
		t.expect(Tutorials.known(List.TEXT.rows[1][1]) and not Tutorials.known(7), "ids")
	end)

	t.test("finish saves once; a repeat or unknown id changes nothing", function()
		local save = { tutorials = {} }
		local api, pushes = rig(save)
		t.expect(api.enter("ann", "defence") and pushes[1].active == "defence", "first entry")
		t.expect(api.finish("ann", "defence") and api.done("ann", "defence"), "finished")
		t.expect(not api.active("ann", "defence") and pushes[2].done.defence, "synced")
		t.expect(not api.finish("ann", "defence") and #pushes == 2, "idempotent")
		t.expect(not api.finish("ann", "nope") and save.tutorials.nope == nil, "unknown")
		t.expect(not api.enter("ann", "defence"), "a finished tutorial never runs again")
		local none = rig(nil)
		t.expect(not none.enter("ann", "obby") and not none.finish("ann", "obby"), "no save")
	end)

	t.test("a scripted step carries its input-specific copy to the overlay", function()
		local api, pushes = rig({ tutorials = {} })
		t.expect(api.enter("ann", "gust"), "first entry")
		local input = pushes[1].step.input
		t.expect(input.touch == "Use the stick to catch the stars", "touch copy")
		t.expect(input.keyboard == "Use WASD to catch the stars", "keyboard copy")
		t.expect(input.gamepad == "Use the left stick to catch stars", "gamepad copy")
	end)
	t.test("a GoMinigame pad move flags the entry; a refused Go does not", function()
		local api = rig({ tutorials = {} })
		local go = GoMinigame.new({
			config = require("../games/kite-rush/Config"),
			list = List,
			state = function()
				return {}
			end,
			spot = function(id)
				return if id == "race" then nil else "cf"
			end,
			move = function()
				return true
			end,
			places = {},
			teleport = function() end,
			entered = api.enter,
		})
		t.expect(not go.go("ann" :: any, "race", 100) and not api.active("ann", "race"), "no pad")
		t.expect(go.go("ann" :: any, "dive", 100) and api.active("ann", "dive"), "entered")
	end)
end
