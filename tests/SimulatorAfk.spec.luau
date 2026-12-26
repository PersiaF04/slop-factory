-- The AFK Cloud (#888): the pad bounds accept a stander and refuse someone off the island,
-- a second on the cloud banks a tenth of a train and ticks the gift clock, a gift lands
-- every giftEvery seconds, and claiming drains the pot. Old saves carry no `afk` key, so
-- the helpers lazy-init it.
local Rules = require("../templates/simulator/src/shared/Rules")

local function pad()
	return {
		Position = { X = Rules.AFK.x, Y = Rules.AFK.y - 1, Z = Rules.AFK.z },
		Size = { X = Rules.AFK.size, Y = 2, Z = Rules.AFK.size },
	}
end

local function at(x: number, y: number, z: number)
	return { X = x, Y = y, Z = z }
end

return function(t)
	t.test("a stander on the pad counts, a stander off it does not", function()
		local p = pad()
		t.expect(Rules.onAfk(at(0, 10, -52), p), "centred on the cloud")
		t.expect(Rules.onAfk(at(13, 10, -52), p), "a ledge past the edge forgives")
		t.expect(not Rules.onAfk(at(0, 10, 0), p), "the plaza does not count")
		t.expect(not Rules.onAfk(at(0, 40, -52), p), "too high above the pad")
	end)

	t.test("a second banks a tenth of a train and ticks the gift clock", function()
		local d = {}
		Rules.afkSecond(d)
		t.expect(d.afk ~= nil, "afk lazy-inits on an old save")
		t.expect(math.abs(d.afk.pot - 0.1) < 1e-9 and d.afk.giftIn == 899, "ticked")
	end)

	t.test("a gift lands every giftEvery seconds and the clock resets", function()
		local d = { afk = { pot = 0, giftIn = 2 } }
		t.expect(not Rules.afkSecond(d), "one second early")
		t.expect(Rules.afkSecond(d), "the gift lands")
		t.expect(math.abs(d.afk.pot - (0.2 + Rules.AFK.gift)) < 1e-9, "pot got the gift")
		t.expect(d.afk.giftIn == Rules.AFK.giftEvery, "clock reset")
	end)

	t.test("the pot pays well under a tap a second, gifts and all", function()
		local d = {}
		for _ = 1, Rules.AFK.giftEvery do
			Rules.afkSecond(d)
		end
		-- 15 minutes on the cloud: 90 passive + 120 gift = 210 trains, under a quarter of
		-- a tap a second, and below the 0.2/s of offline earnings plus its lump sum.
		t.expect(d.afk.pot < Rules.AFK.giftEvery, "slower than one tap a second")
	end)

	t.test("claiming drains the pot; no afk state claims zero", function()
		local d = { afk = { pot = 42.5, giftIn = 300 } }
		t.expect(Rules.afkClaim(d) == 42.5, "the pot pays out")
		t.expect(Rules.afkClaim(d) == 0, "a drained pot pays nothing")
		t.expect(Rules.afkClaim({}) == 0, "an old save pays nothing")
	end)

	t.test("the HUD has the strings the banner and the paid notice need", function()
		t.expect(Rules.AFK_TEXT.banner:find("%%s") ~= nil, "banner takes the banked amount")
		t.expect(Rules.AFK_TEXT.paid:find("%%s") ~= nil, "paid takes the amount")
	end)
end
