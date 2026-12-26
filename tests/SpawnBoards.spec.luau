-- Spawn boards (#888): the friend sign's text, the countdown to the next update and the top-3
-- podium the statues show.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Rules = require("../templates/simulator/src/shared/Rules")

local config = luau.load(fs.readFile("games/kite-rush/Config.luau"))()

return function(t)
	t.test("kite-rush counts down to the Tempest weekend", function()
		local update = Rules.nextUpdate(config)
		t.expect(update and update.at == config.event.starts and update.name ~= "", "the update")
		t.expect(update.eventId == nil, "no Experience Event id yet: no Notify Me prompt")
	end)

	t.test("the countdown reads days, then a clock, then out now", function()
		t.expect(Rules.countdown(1000 + 2 * 86400 + 3 * 3600 + 4 * 60 + 5, 1000) == "2d 03:04:05")
		t.expect(Rules.countdown(1000 + 59, 1000) == "00:00:59")
		t.expect(Rules.countdown(1000, 1000) == Rules.BOARD_TEXT.out)
		t.expect(Rules.countdown(900, 1000) == Rules.BOARD_TEXT.out)
	end)

	t.test("the friend sign states the spec's bonus", function()
		t.expect(Rules.friendSign(config) == "+10% Breeze for each friend in this server (up to 3)")
		local plain = table.clone(config)
		plain.social = nil
		t.expect(Rules.friendSign(plain) == nil, "no friend bonus, no sign")
	end)

	t.test("the podium keeps ranks 1 to 3", function()
		local entries = {}
		for rank = 1, 10 do
			table.insert(entries, { userId = rank * 11, score = 100 - rank, rank = rank })
		end
		local top = Rules.podium(entries)
		t.expect(#top == 3 and top[1].userId == 11 and top[3].userId == 33, "three statues")
		t.expect(#Rules.podium({ entries[2] }) == 0 and Rules.podium({ entries[2] })[2], "gaps")
	end)
end
