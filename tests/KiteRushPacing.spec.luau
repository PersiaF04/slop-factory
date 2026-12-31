-- Kite Rush's long progression (#793), checked by the economy sim over two weeks and 60 days of
-- regular play (tools/sim/rules.json: two 30-minute sessions a day). A new player reaches Storm
-- Peak (zone 3) in the first half hour, Spaghetti Reef (zone 5) on day 3 or 4, The Brainrot Core
-- (zone 8) on day 15-20 and The Final Kite on day 38-52, with no dead zone (no 5-minute wait
-- with nothing to buy) on the way. Rebirths (#1562) come 6-10 in the first two hours, not 30.
local fs = require("@lune/fs")
local PerkTree = require("../templates/simulator/src/shared/PerkTree")
local Rules = require("../templates/simulator/src/shared/Rules")
local Sim = require("../tools/sim/sim")
local Spec = require("../tools/factory/spec")

local TEXT = fs.readFile("games/kite-rush/spec.yaml")
local HOUR = 3600

-- When each zone may open, in seconds of play: { earliest, latest }.
local WINDOWS = {
	peak = { 5 * 60, 0.5 * HOUR },
	reef = { 2.5 * HOUR, 4 * HOUR },
	starfall = { 15 * HOUR, 20 * HOUR },
	final = { 38 * HOUR, 52 * HOUR },
}

-- Rebirths bought by `minutes` of play.
local function rebirthsBy(report: any, minutes: number): number
	local count = 0
	for _, unlock in report.unlocks do
		if unlock.at <= minutes * 60 and string.find(unlock.goal, "^rebirth") then
			count += 1
		end
	end
	return count
end

return function(t)
	local report, breaks, pacing = Sim.spec(TEXT, 14)
	local long, longBreaks = Sim.spec(TEXT, 60)
	local opened = {}
	for _, row in Sim.zones(long) do
		opened[row.zone] = row.at
	end

	t.test("kite-rush: two weeks of play keep the curve and engagement rules", function()
		t.expect(#breaks == 0, table.concat(breaks, "; "))
		t.expect(#pacing == 0, table.concat(pacing, "; "))
		t.expect(#longBreaks == 0, `60 days: {table.concat(longBreaks, "; ")}`)
	end)

	-- #1562: 30 rebirths in about 70 minutes was too fast. The first lands at 20-25 minutes, 6-10
	-- in the first two hours, and the count keeps climbing: no 2-hour stretch without one until
	-- The Final Kite opens.
	t.test("kite-rush: rebirths pace out, then keep coming", function()
		local first = tonumber(string.match(report.firstRebirth or "", "^%d+"))
		t.expect(first and first >= 20 * 60 and first <= 25 * 60, `first rebirth at {first} s`)
		local early, twoHours = rebirthsBy(report, 70), rebirthsBy(report, 120)
		t.expect(early <= 8, `{early} rebirths in 70 minutes`)
		t.expect(twoHours >= 6 and twoHours <= 10, `{twoHours} rebirths in two hours`)
		local prev, worst = first or 0, 0
		for _, unlock in long.unlocks do
			if unlock.at > (opened.final or math.huge) then
				break
			elseif string.find(unlock.goal, "^rebirth") then
				worst, prev = math.max(worst, unlock.at - prev), unlock.at
			end
		end
		t.expect(worst <= 2 * HOUR, `{math.floor(worst / 60)} min between two rebirths`)
	end)

	-- #1564: no >10 min wall without a new egg, zone or rebirth, and Gems have a multi-week sink.
	t.test("kite-rush: no 10-minute wall and Gems stay bounded by PerkTree + refill", function()
		local prev, worst, worstGoal = 0, 0, ""
		for _, unlock in report.unlocks do
			if not string.find(unlock.goal, "^Bigger Kite") then
				local gap = unlock.at - prev
				if gap > worst then
					worst, worstGoal = gap, unlock.goal
				end
				prev = unlock.at
			end
		end
		t.expect(worst <= 600, `non-upgrade wall of {math.floor(worst)} s for {worstGoal}`)
		local spec = Spec.parse(TEXT, "simulator")
		local sink = 0
		for _, node in spec.perkTree.nodes do
			for level = 0, node.max - 1 do
				sink += PerkTree.cost(node, level)
			end
		end
		local sessionGems = 0
		for _, gift in Rules.gifts(spec) do
			if gift.reward.currency == "Gems" then
				sessionGems += gift.reward.amount
			end
		end
		local fortnight = sessionGems * Sim.RULES.player.sessionsPerDay * 14
		t.expect(
			sink > fortnight,
			`PerkTree sink ({sink}) must outlast 14d playtime Gems ({fortnight})`
		)
		t.expect(spec.spawn.potion.refill.currency == "Gems", "repeatable Gems sink")
		t.expect(#Rules.gifts(spec) == 12 and #spec.liveops.streak.rewards == 7, "retention hooks")
		t.expect(spec.streakGift.day == 7 and #Rules.SPIN.needs >= 2, "day-7 gift and daily spins")
	end)

	-- #888: the first 60 seconds hold a kite upgrade and a hatch, both inside 45 s.
	t.test("kite-rush: first upgrade and first hatch inside 45 s", function()
		local upgrade, hatch = report.firstUpgrade, report.firstHatch
		t.expect(upgrade and upgrade <= 45, `first upgrade at {upgrade or "never"} s`)
		t.expect(hatch and hatch <= 45, `first hatch at {hatch or "never"} s`)
	end)

	t.test(
		"kite-rush: the first hatch price holds for one roll, never for an emptied inventory",
		function()
			local spec = Spec.parse(TEXT, "simulator")
			local egg = Rules.eggs(spec)[1]
			t.expect(Rules.eggCost(spec, egg, { inventory = {} }) == spec.egg.first, "a new save")
			t.expect(
				Rules.eggCost(spec, egg, { hatched = 1, inventory = {} }) == egg.cost,
				"hatched"
			)
			local held = { inventory = { u1 = { id = "puff_sprite" } } }
			t.expect(Rules.eggCost(spec, egg, held) == egg.cost, "an older save with pets")
			local cliffs = Rules.eggs(spec)[2]
			t.expect(Rules.eggCost(spec, cliffs, { inventory = {} }) == cliffs.cost, "only egg one")
		end
	)

	t.test("kite-rush: zones 3, 5, 8 and 14 open on the pacing targets", function()
		for zone, window in WINDOWS do
			local at = opened[zone]
			local text = if at then `{math.floor(at / 60)} min` else "never"
			t.expect(at and at >= window[1] and at <= window[2], `{zone} opened at {text}`)
		end
	end)

	t.test(
		"kite-rush: 14 zones, each with its own egg of 3-4 pets and every egg hatched",
		function()
			local spec = Spec.parse(TEXT, "simulator")
			t.expect(#spec.zones == 14, "14 zones")
			local hatched = {}
			for _, unlock in long.unlocks do
				hatched[unlock.goal] = true
			end
			for index, zone in spec.zones do
				-- Every zone opens in 60 days of play and sells a hatched egg; space zones (#977)
				-- stay deep-late behind 180+ rebirths (#1562 moved the gates with the prices).
				t.expect(opened[zone.id] or index == 1, `{zone.id} opens in the run`)
				local egg = Rules.eggFor(spec, zone.id)
				t.expect(egg.id == zone.id and hatched[egg.name], `{zone.id} sells a hatched egg`)
				if zone.space then
					t.expect((zone.rebirths or 0) >= 180, `{zone.id}: a space zone is deep-late`)
				end
				local pool = Rules.eggPool(spec, zone.id)
				local natives = 0
				for _, item in pool.collectibles do
					-- The global million (#888) rides every egg on top of its own 3-4 pets.
					if not (item :: any).global then
						natives += 1
					end
				end
				t.expect(natives >= 3 and natives <= 4, `{zone.id}: 3-4 pets`)
				local mythic, impossible = false, false
				for _, rarity in pool.rarities do
					mythic = mythic or rarity.name == "Mythic"
					impossible = impossible or rarity.name == "Impossible"
				end
				t.expect(mythic == (index >= 5), `{zone.id}: a Mythic from zone 5 up`)
				t.expect(impossible, `{zone.id}: the million is disclosed`)
				t.expect(
					(zone.rebirths or 0) > 0 == (index >= 6),
					`{zone.id}: zones 6+ need rebirths`
				)
			end
		end
	)

	-- #975: from the Reef on each zone multiplies the last (x3, x4 in space) at about x359 the
	-- cost, so The Final Kite costs 1e30+ and its x1M+ reads abbreviated; rebirths compound.
	t.test("kite-rush: a geometric zone curve to 1e30, rebirths compound", function()
		local spec = Spec.parse(TEXT, "simulator")
		for index = 6, #spec.zones do
			local zone, prev = spec.zones[index], spec.zones[index - 1]
			local ratio = (1 + zone.bonus) / (1 + prev.bonus)
			t.expect(ratio >= 2.9, `{zone.id}: x{ratio} the last zone's multiplier`)
			t.expect(zone.cost / prev.cost >= 250, `{zone.id}: x{zone.cost / prev.cost} the cost`)
			t.expect(zone.egg.cost >= zone.cost, `{zone.id}: its egg costs at least the zone`)
		end
		local final = spec.zones[#spec.zones]
		t.expect(final.cost >= 1e30 and final.bonus >= 1e6, "The Final Kite: 1e30 for x1M+")
		-- The Go card's zone rows and the unlock banner abbreviate it.
		t.expect(Rules.times(1 + final.bonus) == "1.6M", Rules.times(1 + final.bonus))
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		t.expect(string.find(client, "HUD_TEXT.perTap, Rules.times(1 + zone.bonus)", 1, true))
		t.expect(string.find(client, "zone.name, Rules.times(1 + (zone.bonus or 0))", 1, true))
		local ten = Rules.rebirthMultiplier(spec, 10)
		t.expect(math.abs(Rules.rebirthMultiplier(spec, 20) - ten * ten) < 1e-6, "compounds")
	end)

	-- Quests (#849): every goal is at most half of what the sim's player does in a play day
	-- (daily) or a week (weekly), so a casual player at half the pace still finishes them.
	t.test("kite-rush: quest goals are half a sim day's or week's play at most", function()
		local spec = Spec.parse(TEXT, "simulator")
		local player = Sim.RULES.player
		local day = player.sessionsPerDay * player.sessionMinutes * 60
		local function reach(seconds: number): { [string]: number }
			local done = { train = player.clicksPerSecond * seconds, playMinutes = seconds / 60 }
			done.earn, done.hatch, done.rebirth = 0, 0, 0
			for _, unlock in report.unlocks do
				if unlock.at < seconds then
					done.earn += unlock.cost -- spent is at most earned
					local egg, rebirth =
						string.find(unlock.goal, "Egg$"), string.find(unlock.goal, "^rebirth")
					done.hatch += if egg then 1 else 0
					done.rebirth += if rebirth then 1 else 0
				end
			end
			return done
		end
		for span, seconds in { daily = day, weekly = 7 * day } do
			local done = reach(seconds)
			for _, quest in spec.quests[span].pool do
				local limit = (done[quest.kind] or 0) / 2
				t.expect(quest.goal <= limit, `{quest.id}: {quest.goal} over half of {limit * 2}`)
			end
		end
	end)
end
