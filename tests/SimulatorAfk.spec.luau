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
		-- (#1756) read off Rules.AFK: the cloud moved out and grew with the 108-stud plaza.
		local z, ledge = Rules.AFK.z, Rules.AFK.size / 2 + 1
		t.expect(Rules.onAfk(at(0, 10, z), p), "centred on the cloud")
		t.expect(Rules.onAfk(at(ledge, 10, z), p), "a ledge past the edge forgives")
		t.expect(not Rules.onAfk(at(0, 10, 0), p), "the plaza does not count")
		t.expect(not Rules.onAfk(at(0, 40, z), p), "too high above the pad")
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

	t.test("the island pays the cloud's trickle, capped per session (#972)", function()
		local s = Rules.afkIsland()
		-- At gain 10 each second banks a whole train; at gain 1 it carries a tenth.
		for _ = 1, 10 do
			t.expect(Rules.afkIslandSecond(s, 10) == 1, "a train a second at gain 10")
		end
		t.expect(s.elapsed == 10 and s.paid == 10, "the session clock ticks")
		local low, total = Rules.afkIsland(), 0
		for _ = 1, 20 do
			total += Rules.afkIslandSecond(low, 1)
		end
		t.expect(total == 2, `20s at gain 1 pays 2 trains, got {total}`)
		-- The cap stops the trickle but the clock (and the chest ladder) keeps running.
		local capped = Rules.afkIsland()
		capped.paid = Rules.AFK_ISLAND.cap
		t.expect(Rules.afkIslandSecond(capped, 10) == 0, "capped sessions stop paying")
		t.expect(capped.elapsed == 1, "elapsed still ticks past the cap")
	end)

	t.test("the island's spin clock spends and restarts (#972)", function()
		local s = Rules.afkIsland()
		s.spinIn = 2
		t.expect(not Rules.afkIslandSpinTake(s), "two seconds early")
		Rules.afkIslandSecond(s, 0)
		t.expect(not Rules.afkIslandSpinTake(s), "one second early")
		Rules.afkIslandSecond(s, 0)
		t.expect(Rules.afkIslandSpinTake(s), "the spin lands")
		t.expect(s.spinIn == Rules.AFK_ISLAND.spinEvery, "the clock restarts")
		t.expect(not Rules.afkIslandSpinTake(s), "one per interval")
	end)

	t.test("the chest ladder unlocks on the clock and pays once (#972)", function()
		local s = Rules.afkIsland()
		t.expect(Rules.afkIslandChest(s) == nil, "no chest before 5 minutes")
		s.elapsed = Rules.AFK_ISLAND.chests[1].at
		t.expect(Rules.afkIslandChest(s) == 1, "the first chest unlocks")
		t.expect(Rules.afkIslandChestTake(s, 2) == nil, "a later chest refuses early")
		t.expect(
			Rules.afkIslandChestTake(s, 1) == Rules.AFK_ISLAND.chests[1].trains,
			"the first chest pays"
		)
		t.expect(Rules.afkIslandChestTake(s, 1) == nil, "a claimed chest refuses again")
		s.elapsed = Rules.AFK_ISLAND.chests[2].at
		t.expect(Rules.afkIslandChest(s) == 2, "the next chest is next")
		t.expect(Rules.AFK_ISLAND.chests[1].at == 300, "5 minutes")
		t.expect(Rules.AFK_ISLAND.chests[2].at == 900, "15 minutes")
		t.expect(Rules.AFK_ISLAND.chests[3].at == 1800, "30 minutes")
		t.expect(Rules.AFK_ISLAND.chests[4].at == 3600, "60 minutes")
	end)

	t.test("the stay nudge flags near the idle kick, not before (#972)", function()
		local s = Rules.afkIsland()
		t.expect(not Rules.afkIslandStay(s), "fresh visits don't nag")
		s.elapsed = Rules.AFK_ISLAND.stay
		t.expect(Rules.afkIslandStay(s), "the nudge shows near the kick")
		t.expect(
			Rules.AFK_ISLAND.stay < 20 * 60
				and Rules.AFK_ISLAND.chests[2].at < Rules.AFK_ISLAND.stay,
			"the 15-minute chest lands before the kick"
		)
	end)

	t.test("the island HUD has the strings it needs (#972)", function()
		for _, key in { "chest", "spin", "spinReady", "stay", "back", "rate" } do
			t.expect(Rules.AFK_ISLAND_TEXT[key] ~= nil, `missing {key}`)
		end
	end)

	t.test("the cloud pad's Go AFK prompt teleports to the island place (#972)", function()
		local GoAfk = require("../templates/simulator/src/server/GoAfk")
		local triggered, calls
		local prompt = {
			Triggered = {
				Connect = function(_, fn)
					triggered = fn
				end,
			},
		}
		local rbx = {
			Instance = {
				new = function(_class)
					return prompt
				end,
			},
			Enum = { KeyCode = { E = 0, ButtonX = 0 } },
		}
		calls = {}
		local made = GoAfk.offer({
			rbx = rbx,
			teleport = function(placeId, who)
				table.insert(calls, { placeId = placeId, who = who })
			end,
		}, { Name = "Pad" }, 42, Rules.AFK.name, Rules.AFK_TEXT.go)
		t.expect(made == prompt and made.Parent ~= nil, "the prompt lands on the pad")
		t.expect(made.ObjectText == Rules.AFK.name and made.ActionText == "Go AFK")
		t.expect(made.GamepadKeyCode ~= nil, "gamepad-reachable like every action")
		triggered({ Name = "Player" })
		t.expect(#calls == 1 and calls[1].placeId == 42, "the hop goes to the island place")
	end)
end
