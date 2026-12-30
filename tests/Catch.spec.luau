-- Gust Catch (#888): the server-owned star counts, one open per window, totals on close.
local Rules = require("../templates/simulator/src/shared/Rules")
local Catch = require("../templates/simulator/src/server/Catch")

local function make()
	local opened, swept, paid, finished, sent, results = {}, 0, {}, {}, {}, {}
	local catch = Catch.new(
		{ minigames = { gust = { every = 100, window = 30, stars = 4, pay = 15 } } },
		Rules,
		{
			open = function(stars)
				table.insert(opened, stars)
			end,
			sweep = function()
				swept += 1
			end,
			pay = function(player)
				table.insert(paid, player.Name)
			end,
			finish = function(caught)
				for player, count in caught do
					finished[player.Name] = count
				end
			end,
			publish = function(_, state)
				sent.last = state
			end,
			record = function(_, count)
				return { id = "gust", score = count }
			end,
			send = function(player, result)
				results[player.Name] = result
			end,
		}
	)
	return catch, opened, paid, finished, sent, function()
		return swept
	end, results
end

return function(t)
	t.test("the window opens once, stars dedupe, and the close banks the counts", function()
		local catch, opened, paid, finished, sent, swept = make()
		local ana, bob = { Name = "ana" }, { Name = "bob" }
		catch.tick(5) -- 5s in: the window opens
		t.expect(#opened == 1 and opened[1] == 4, "four stars rain")
		catch.tick(10)
		t.expect(#opened == 1, "the window opens once")
		t.expect(catch.collect(ana, "s1", 15) and catch.collect(ana, "s2", 16))
		t.expect(not catch.collect(ana, "s1", 17), "a caught star is spent")
		catch.collect(bob, "s3", 20)
		t.expect(#paid == 3 and sent.last.count == 1, "each catch pays and publishes")
		t.expect(not catch.collect(ana, "s4", 40), "outside the window nothing collects")
		catch.tick(45) -- window ended at 30
		t.expect(swept() == 1 and finished.ana == 2 and finished.bob == 1, "totals bank on close")
	end)

	t.test("a leaver still banks their count, and the next window resets", function()
		local catch, opened, _, finished = make()
		local ana = { Name = "ana" }
		catch.tick(5)
		catch.collect(ana, "s1", 10)
		catch.leave(ana)
		t.expect(finished.ana == 1, "the leaver's star still lands")
		catch.tick(45)
		catch.tick(105) -- next window
		t.expect(#opened == 2, "the next window rains fresh stars")
		t.expect(catch.collect(ana, "s1", 110), "the same star id is fair next round")
		t.expect(catch.state(ana, 110).count == 1, "the count reset with the window")
	end)

	-- #1756 bug 5: the window's close cards every catcher their own star haul.
	t.test("the window's close sends each catcher a result card", function()
		local catch, _, _, _, _, _, results = make()
		local ana, bob = { Name = "ana" }, { Name = "bob" }
		catch.tick(5)
		catch.collect(ana, "s1", 10)
		catch.collect(ana, "s2", 11)
		catch.collect(bob, "s3", 12)
		catch.tick(45) -- the 30 s window shut
		t.expect(results.ana and results.ana.score == 2, "ana's card scores two stars")
		t.expect(results.bob and results.bob.score == 1, "bob's card scores one star")
	end)
end
