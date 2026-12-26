-- Playtime gifts on the server (#888): join starts the clock, a claim pays an open slot once
-- and re-publishes, a failed payout keeps the slot open, and leaving ends the session.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Gifts = require("../templates/simulator/src/server/Gifts")
local Rules = require("../templates/simulator/src/shared/Rules")

local config = luau.load(fs.readFile("games/kite-rush/Config.luau"))()

return function(t)
	t.test("a claim pays an open slot once, on the server clock", function()
		local now, sent, paid, room = 0, {}, {}, true
		local gifts = Gifts.new(config, Rules, {
			now = function()
				return now
			end,
			publish = function(player, state)
				table.insert(sent, { player = player, claimed = table.clone(state.claimed) })
			end,
			pay = function(_, reward)
				table.insert(paid, reward)
				return room
			end,
		})
		local player = {}
		t.expect(not gifts.claim(player, 1), "no session before join")
		gifts.join(player)
		t.expect(#sent == 1 and next(sent[1].claimed) == nil, "join publishes the clock")
		t.expect(not gifts.claim(player, 1) and #paid == 0, "not open at 0 s")
		now = 120
		t.expect(gifts.claim(player, 1) and paid[1].trains == 100, "open at 2 minutes")
		t.expect(not gifts.claim(player, 1) and #paid == 1, "once")
		t.expect(#sent == 2 and sent[2].claimed[1], "a claim re-publishes")
		now, room = 1800, false
		t.expect(not gifts.claim(player, 12), "a full inventory takes nothing")
		room = true
		t.expect(gifts.claim(player, 12) and paid[3].pet == "giftwrap_gecko", "kept open")
		gifts.leave(player)
		t.expect(not gifts.claim(player, 2), "leaving ends the session")
	end)
end
