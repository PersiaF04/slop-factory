-- GoMinigame (#1562): the server checks the id against this Config's list, moves the player to
-- its own pad (never a client position), hops to an open place, and rate-limits each player.
local GoMinigame = require("../templates/simulator/src/server/GoMinigame")
local List = require("../templates/simulator/src/shared/MinigameList")
local KR = require("../games/kite-rush/Config")

local function rig(config: any, placeId: number?)
	local log = { moves = {}, hops = {} }
	local go = GoMinigame.new({
		config = config,
		list = List,
		state = function()
			return { placeId = placeId }
		end,
		spot = function(id)
			return if id == "defence" then nil else `cf:{id}`
		end,
		move = function(player, cframe)
			table.insert(log.moves, `{player}>{cframe}`)
			return player ~= "ghost"
		end,
		places = { dune = 11, afk = 22 },
		teleport = function(id, player)
			table.insert(log.hops, `{player}>{id}`)
		end,
	})
	return go, log
end

return function(t)
	t.test("a listed pad id moves the player to the server's own spot", function()
		local go, log = rig(KR)
		t.expect(go.go("ann" :: any, "dive", 100) == true, "dive")
		t.expect(log.moves[1] == "ann>cf:dive" and #log.hops == 0, log.moves[1])
		local ok, why = go.go("bo" :: any, "defence", 100)
		t.expect(not ok and why == "no pad yet", tostring(why))
		ok, why = go.go("ghost" :: any, "rings", 100)
		t.expect(not ok and why == "no character", tostring(why))
	end)

	t.test("unknown, wrong-typed or unconfigured ids never move anyone", function()
		local go, log = rig({ train = { currency = "Breeze" } })
		for _, id in { "nope", 7, { "dive" }, "dive", "afk" } do
			t.expect(go.go("ann" :: any, id, 100) == false, tostring(id))
		end
		t.expect(#log.moves == 0 and #log.hops == 0, "nothing moved")
	end)

	t.test("one Go per player every COOLDOWN seconds; leaving clears it", function()
		local go = rig(KR)
		t.expect(go.go("ann" :: any, "dive", 100), "first")
		local ok, why = go.go("ann" :: any, "race", 100 + GoMinigame.COOLDOWN - 1)
		t.expect(not ok and why == "too soon", tostring(why))
		t.expect(go.go("bo" :: any, "race", 101), "another player is not held")
		t.expect(go.go("ann" :: any, "race", 100 + GoMinigame.COOLDOWN), "after the cooldown")
		go.leave("ann" :: any)
		t.expect(go.go("ann" :: any, "dive", 100 + GoMinigame.COOLDOWN + 1), "after leaving")
	end)

	t.test("the AFK and dune places teleport, the dune only in its window", function()
		local go, log = rig(KR, KR.publish.livePlaceId)
		t.expect(go.go("ann" :: any, "afk", 100) and log.hops[1] == "ann>22", log.hops[1])
		local dune = KR.events[1]
		local ok, why = go.go("bo" :: any, "dune", dune.starts - 60)
		t.expect(not ok and why == "closed" and #log.hops == 1, tostring(why))
		t.expect(go.go("bo" :: any, "dune", dune.starts + 60) and log.hops[2] == "bo>11", "open")
	end)
end
