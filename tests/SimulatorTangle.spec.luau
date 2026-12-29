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
	local events, results = {}, {}
	local hub = {
		begin = function()
			return true
		end,
		finish = function(player, id, result)
			player.InGame = id -- the result session stays open until a card action
			table.insert(results, { id = id, result = result })
		end,
		game = function(player)
			return player.InGame
		end,
	}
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
		enter = function(player)
			return player.First == true
		end,
		advance = function(_, event)
			table.insert(events, event)
		end,
		hub = function()
			return hub
		end,
	})
	return tangle, a, b, c, paid, sent, events, results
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

	t.test("a first tangle is the guided Gale Moth duel and finishes on the hub", function()
		local tangle, a, b, _, _, sent, events, results = make()
		a.First, b.First = true, true
		tangle.tick(0) -- crossing another kite locks the first run into the guided duel
		t.expect(sent[1].state.period == 2.5 and sent[2].state.period == 2.5, "two slower bots")
		b.First = false -- Ben's own bot is proven; keep him out of Ada's finish
		tangle.leave(b)
		t.expect(tangle.tap(a, 0.625) == true, "centre before the first server tick")
		tangle.tick(3.1) -- a guided duel shows its last coach step until the window closes
		tangle.tick(31) -- the result session is open; nobody in a session tangles
		t.expect(table.concat(events, ",") == "swing,tap,finish", "coach events in order")
		local r = results[1].result
		t.expect(r.score == 100 and r.outcome == "win", "guided result")
		t.expect(#r.rewards == 0 and #sent == 7, "no farm, no session pair")
	end)
	t.test(
		"the client's duel bar draws the server's marker, taps once and names the winner",
		function()
			-- The duel bar moved to client/TangleView (#1756 split); init only mounts it.
			local init = fs.readFile("templates/simulator/src/client/init.client.luau")
			t.expect(init:find("require(script.TangleView).mount(env)", 1, true) ~= nil, "mounted")
			local client = fs.readFile("templates/simulator/src/client/TangleView.luau")
			for _, needle in
				{
					'remotes:WaitForChild("TangleSync")',
					"TangleDuel.marker({ period = period }, t)",
					"require(script.Parent.TangleTutor).mount(env, remotes)",
					"tapRemote:FireServer()",
					"if started and not tapped then",
					"state.winner == player.UserId",
				}
			do
				t.expect(string.find(client, needle, 1, true) ~= nil, needle)
			end
		end
	)

	t.test(
		"the duel tap is an action on keyboard and pad, bound only while a duel is open",
		function()
			-- The block is client/TangleView's mount (#1756 split); the key count below spans
			-- init and the view, the same code it counted before the move.
			local view = fs.readFile("templates/simulator/src/client/TangleView.luau")
			local client = fs.readFile("templates/simulator/src/client/init.client.luau") .. view
			local block = string.match(view, "if not Config%.tangle then(.-)\nreturn TangleView")
			t.expect(block ~= nil, "the tangle block")
			local bind = string.match(
				block :: string,
				'Actions%.bind%(ContextActionService, "TangleTap", (%b{})'
			)
			t.expect(bind ~= nil, "TangleTap goes through device/Actions")
			t.expect(
				string.find(bind :: string, "Enum.KeyCode.F }", 1, true) ~= nil,
				"F on keyboard"
			)
			t.expect(
				string.find(bind :: string, "Enum.KeyCode.ButtonR2 }", 1, true) ~= nil,
				"R2 on a pad"
			)
			local close = string.match(block :: string, "local function close%(%)(.-)\n\tend")
			t.expect(
				close ~= nil and string.find(close, "tapKeys(false)", 1, true) ~= nil,
				"close unbinds"
			)
			local start = string.match(block :: string, 'state%.state == "start" then(.-)elseif')
			t.expect(
				start ~= nil and string.find(start, "tapKeys(true)", 1, true) ~= nil,
				"start binds"
			)
			-- No other action in the client takes the duel's keys.
			local _, f = string.gsub(client, "Enum%.KeyCode%.F[^%w]", "")
			local _, r2 = string.gsub(client, "Enum%.KeyCode%.ButtonR2", "")
			t.expect(f == 1 and r2 == 1, "F and ButtonR2 are the duel's alone")
		end
	)
end
