-- Tangle duels on the server (#852 lane G): free players within reach pair on the tick, taps are
-- judged by the server's clock, and only the winner is paid.
local Tangle = require("../templates/simulator/src/server/Tangle")
local TangleDuel = require("../templates/simulator/src/shared/TangleDuel")
local fs = require("@lune/fs")

local SPEC = { reach = 6, period = 1, window = 3, cooldown = 30, bonus = 5 }

local function make()
	local a, b, c = { UserId = 1 }, { UserId = 2 }, { UserId = 3 }
	local where = {
		[a] = { x = 0, y = 0, z = 0 },
		[b] = { x = 4, y = 0, z = 0 },
		[c] = { x = 5, y = 0, z = 0 },
	}
	local paid, sent, players = {}, {}, { a, b, c }
	local tangle = Tangle.new(SPEC, TangleDuel, {
		players = function()
			return players
		end,
		at = function(player)
			return where[player]
		end,
		gain = function()
			return 3
		end,
		pay = function(player, breeze)
			table.insert(paid, { player = player, breeze = breeze })
		end,
		publish = function(player, state)
			table.insert(sent, { player = player, state = state })
		end,
	})
	return tangle, a, b, c, paid, sent
end

return function(t)
	t.test("the tick pairs free players within reach, each in one duel at a time", function()
		local tangle, a, b, c, _, sent = make()
		tangle.tick(10)
		t.expect(#sent == 2 and sent[1].player == a and sent[1].state.with == 2, "a and b tangle")
		t.expect(sent[2].player == b and sent[2].state.start == 10, "b hears it too")
		t.expect(select(2, tangle.tap(c, 10.25)) == "not tangled", "c is left out")
		tangle.tick(11)
		t.expect(#sent == 2, "b is busy, so c waits")
	end)

	t.test("the nearer tap wins bonus Trains at the winner's gain; both hear the result", function()
		local tangle, a, b, _, paid, sent = make()
		tangle.tick(0)
		t.expect(tangle.tap(a, 0.1) == true and #paid == 0, "one tap: still open")
		t.expect(tangle.tap(b, 1.25) == true, "b taps dead centre")
		t.expect(#paid == 1 and paid[1].player == b and paid[1].breeze == 15, "5 Trains x 3")
		t.expect(sent[3].state.state == "over" and sent[4].state.winner == 2)
		t.expect(select(2, tangle.tap(b, 1.5)) == "not tangled", "the duel is gone")
	end)

	t.test("an untapped duel ends on the tick with no pay; leaving ends a duel too", function()
		local tangle, a, b, _, paid, sent = make()
		tangle.tick(0)
		tangle.tick(3.5)
		t.expect(#paid == 0 and sent[3].state.winner == nil, "nobody tapped, nobody won")
		tangle.tick(40)
		tangle.leave(a)
		t.expect(sent[#sent].player == b and sent[#sent].state.state == "over", "b is told")
		t.expect(select(2, tangle.tap(b, 40.25)) == "not tangled", "b is free again")
	end)

	t.test(
		"the client's duel bar draws the server's marker, taps once and names the winner",
		function()
			local client = fs.readFile("templates/simulator/src/client/init.client.luau")
			for _, needle in
				{
					'remotes:WaitForChild("TangleSync")',
					"TangleDuel.marker(Config.tangle, t)",
					"tapRemote:FireServer()",
					"if started and not tapped then",
					"state.winner == player.UserId",
				}
			do
				t.expect(string.find(client, needle, 1, true) ~= nil, needle)
			end
		end
	)
end
