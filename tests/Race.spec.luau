-- Kite Race (#888): server-owned phases, integrated progress, slowdowns, boosts, podium.
local fs = require("@lune/fs")
local Rules = require("../templates/simulator/src/shared/Rules")
local Race = require("../templates/simulator/src/server/Race")

local CONFIG = {
	minigames = {
		race = {
			every = 100,
			lobby = 20,
			course = 100,
			lanes = 3,
			speed = 10,
			currency = "Gems",
			prizes = { 25, 15, 10 },
		},
	},
}
local function course() -- two obstacles and a ring: a deterministic sweep
	return {
		obstacles = {
			{ dist = 30, lane = 2, alt = 1, kind = "Cloud" },
			{ dist = 60, lane = 3, alt = 1, kind = "Goose" },
		},
		rings = { { dist = 50, lane = 1, alt = 1 } },
	}
end

local function make()
	local paid, sent = {}, {}
	local race = Race.new(CONFIG, Rules, course(), {
		publish = function(player, state)
			sent[player.Name] = state
		end,
		pay = function(player, place)
			table.insert(paid, { player.Name, place })
		end,
	})
	return race, paid, sent
end

return function(t)
	t.test("lobby to podium: joins once, hazards slow, the podium pays in order", function()
		local race, paid, sent = make()
		local ana, bob = { Name = "ana" }, { Name = "bob" }
		t.expect(not race.join(ana, 50), "idle: the pad takes nobody")
		race.tick(90, { ana, bob }) -- 10s before the boundary: the lobby opens
		t.expect(sent.ana.phase == "lobby", "the window opens the lobby")
		t.expect(race.join(ana, 91) and not race.join(ana, 92), "one entry per round")
		t.expect(race.join(bob, 91), "bob joins too")
		race.steer(bob, 1, 1, 95) -- lane 1: misses both hazards, catches the ring
		race.steer(ana, 99, -5, 95) -- clamps to lane 3, alt 0
		race.tick(101, { ana, bob }) -- boundary: racing
		t.expect(sent.ana.phase == "racing" and sent.ana.you.lane == 3 and sent.ana.you.alt == 0)
		for at = 102, 125 do
			race.tick(at, { ana, bob })
		end
		t.expect(#paid == 2 and paid[1][1] == "bob" and paid[1][2] == 1, "bob first, then ana")
		t.expect(sent.ana.phase == "idle", "everyone home: back to idle")
	end)

	t.test("the server wires the pad, the boost remote and the world root", function()
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
		-- World builders take an Instance parent: `world` is the built table, `world.root` the Model.
		t.expect(server:find("World.pinata(Config, MapKit, rbx, world.root)", 1, true) ~= nil)
		t.expect(
			server:find("World.race(Config, MapKit, rbx, games, raceMeshes)", 1, true) ~= nil,
			"the race gets the RaceMeshes store"
		)
		-- #1862: the new race round on the tube; the steer remote is gone with the lanes.
		t.expect(
			server:find('"RaceBoost"', 1, true) ~= nil
				and server:find("RaceRound.new", 1, true) ~= nil
		)
	end)
end
