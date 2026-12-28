-- GoMinigame (#1562): the server checks the id against this Config's list, moves the player to
-- its own pad (never a client position), hops to an open place, and rate-limits each player.
local fs = require("@lune/fs")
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
		t.expect(not ok and why == "nopad", tostring(why))
		ok, why = go.go("ghost" :: any, "rings", 100)
		t.expect(not ok and why == "nochar", tostring(why))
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
		t.expect(not ok and why == "cooldown", tostring(why))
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

	t.test(
		"spots: the fortress before RaidDeck, the obby's start, sky games on the train pad",
		function()
			local function at(name: string): any
				return {
					GetPivot = function()
						return name
					end,
				}
			end
			local obby = {
				FindFirstChild = function(_, n)
					return n == "Step1" and at("step1")
				end,
			}
			local tags, parts =
				{},
				{ RaidDeck = at("deck"), DiveJumpPad = at("jump"), ObbyChest = { Parent = obby } }
			local world = {
				find = function(name)
					return parts[name]
				end,
				tagged = function(tag)
					return tags[tag]
				end,
				marker = function(name)
					return `marker:{name}`
				end,
			}
			local function spot(id: string): any
				return GoMinigame.spot(id, world)
			end
			t.expect(spot("raid") == "deck", "the fallback platform")
			tags.SovereignFortress = at("fortress")
			t.expect(spot("raid") == "fortress" and spot("obby") == "step1", tostring(spot("obby")))
			t.expect(spot("dive") == "jump" and spot("rush") == "marker:TrainPad", "pads and sky")
			t.expect(spot("defence") == nil and spot("race") == nil, "nothing built, no move")
		end
	)

	t.test("the server wires the GoMinigame remote, bounded to fit every listed id", function()
		local text = fs.readFile("templates/simulator/src/server/init.server.luau")
		local most = tonumber(string.match(text, 'remote%("GoMinigame", { "string%(1,(%d+)%)" }'))
		t.expect(most ~= nil, "GoMinigame is declared with a bounded string")
		for _, row in List.TEXT.rows do
			t.expect(#row[1] <= (most :: number), row[1])
		end
		t.expect(string.find(text, "GoMinigame.spot(id, scene)", 1, true) ~= nil, "server spots")
		t.expect(
			string.find(text, "Rules.isUnlocked(Config, data, from)", 1, true) ~= nil,
			"peak gate"
		)
		local obby = "Rules.isUnlocked(Config, asker.data, zone) and d < gap"
		t.expect(string.find(text, obby, 1, true) ~= nil, "the nearest unlocked obby, not zoneOf")
		local named = "item.Name ~= name or Players:GetPlayerFromCharacter(item)"
		t.expect(string.find(text, named, 1, true) ~= nil, "a player named like a pad is skipped")
	end)

	t.test("every refusal answers with a GoReply naming why (#1756 C1)", function()
		local go = rig(KR)
		local _, _, r = go.go("ann" :: any, "nope", 100)
		t.expect(r.ok == false and r.why == "missing", tostring(r.why))
		t.expect(select(3, go.go("ann" :: any, "dive", 100)).ok, "a Go that lands says ok")
		_, _, r = go.go("ann" :: any, "race", 102)
		t.expect(r.why == "cooldown" and r.left == GoMinigame.COOLDOWN - 2, `left {r.left}`)
		local dune = KR.events[1]
		local hop = rig(KR, KR.publish.livePlaceId)
		_, _, r = hop.go("bo" :: any, "dune", dune.starts - 60)
		t.expect(r.why == "closed" and type(r.left) == "number" and r.left > 0, `opens in {r.left}`)
		local gated = GoMinigame.new({
			config = KR,
			list = List,
			state = function()
				return {}
			end,
			spot = function()
				return "cf"
			end,
			move = function()
				return true
			end,
			places = {},
			teleport = function() end,
			locked = function(id)
				return if id == "dive" then "storm_peak" else nil
			end,
		})
		_, _, r = gated.go("cy" :: any, "dive", 100)
		t.expect(r.why == "locked" and r.unlock == "storm_peak", "the zone lock names its zone")
	end)
end
