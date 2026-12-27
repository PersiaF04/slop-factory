-- Critter Defence (#1611): the wave tables — boss cadence, the HP curve and its endless
-- cap, and the endless spawn generator.
local Defence = require("../templates/simulator/src/shared/Defence")

return function(t)
	t.test("a boss walker lands every 5th wave", function()
		for wave = 1, #Defence.WAVES do
			t.expect(Defence.isBoss(wave) == (wave % 5 == 0), `cadence at wave {wave}`)
			if Defence.isBoss(wave) then
				local hasWalker = false
				for _, run in Defence.WAVES[wave] do
					hasWalker = hasWalker or run[1] == "walker"
				end
				t.expect(hasWalker, `wave {wave} fields a walker`)
			end
		end
		t.expect(#Defence.WAVES >= 30, "30+ tuned waves")
	end)

	t.test("the HP curve climbs and then holds at the endless cap", function()
		t.expect(Defence.enemyHp(1, "scout") > 0, "wave 1 scout")
		t.expect(Defence.enemyHp(20, "scout") > Defence.enemyHp(1, "scout"), "curve climbs")
		t.expect(
			Defence.enemyHp(Defence.ENDLESS_CAP + 40, "scout")
				== Defence.enemyHp(Defence.ENDLESS_CAP, "scout"),
			"endless waves stop growing HP"
		)
		t.expect(Defence.enemyHp(5, "walker") > Defence.enemyHp(5, "scout"), "boss is beefier")
		t.expect(Defence.enemyHp(3, "nope") == 0, "unknown type")
	end)

	t.test("endless spawns add bodies but keep boss cadence", function()
		local sum = 0
		for _, run in Defence.spawnList(40) do
			sum += run[2]
			t.expect(Defence.ENEMIES[run[1]] ~= nil, `known type {run[1]}`)
		end
		t.expect(sum > 0, "wave 40 spawns")
		local bosses = 0
		for _, run in Defence.spawnList(50) do
			if run[1] == "walker" then
				bosses = run[2]
			end
		end
		t.expect(bosses > 0, "wave 50 still bosses")
		t.expect(Defence.spawnList(31)[1][1] == "runner", "endless generator past wave 30")
	end)
end
