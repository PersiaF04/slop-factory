-- Sky Journey (#852 lane E): node thresholds, earning points, claiming nodes in order, validate.
local fs = require("@lune/fs")
local KiteRush = require("../games/kite-rush/Config")
local Quests = require("../packages/framework/src/Quests")
local SimConfig = require("../templates/simulator/src/shared/Config")
local SkyJourney = require("../templates/simulator/src/shared/SkyJourney")

local function spec(): SkyJourney.Spec
	return {
		nodes = 3,
		step = 10,
		growth = 1.5,
		points = { train = 1, hatch = 5 },
		rewards = { { currency = "Breeze", amount = 100 }, { boost = "luck", minutes = 5 } },
	}
end

local function problems(journey: any): string
	local function rewardOk(reward)
		return Quests.rewardOk(reward, { "Breeze" })
	end
	return table.concat(SkyJourney.validate(journey, Quests.KINDS, rewardOk), "; ")
end

return function(t)
	t.test("each gap is growth times the last, so thresholds are 0, 10, 25, 48", function()
		local got = {}
		for k = 0, 3 do
			table.insert(got, SkyJourney.threshold(spec(), k))
		end
		t.expect(table.concat(got, ",") == "0,10,25,48", table.concat(got, ","))
	end)

	t.test("counted kinds earn points; other kinds and non-positive amounts earn none", function()
		local data = {}
		t.expect(SkyJourney.earn(spec(), data, "hatch", 2) == 10)
		t.expect(SkyJourney.earn(spec(), data, "rebirth", 1) == 0)
		t.expect(SkyJourney.earn(spec(), data, "train", -3) == 0)
		t.expect(data.journey.points == 10 and data.journey.claimed == 0)
	end)

	t.test("next shows the node to claim, whether it is reached, and the progress to it", function()
		local data = { journey = { points = 16, claimed = 1 } }
		local k, reached, progress = SkyJourney.next(spec(), data)
		t.expect(k == 2 and not reached and math.abs(progress - 0.4) < 1e-9, progress)
		t.expect(
			select(3, SkyJourney.next(spec(), { journey = { points = 99, claimed = 0 } })) == 1
		)
	end)

	t.test("claim pays reached nodes once, in order, with the rewards repeating", function()
		local data = { journey = { points = 30, claimed = 0 } }
		local first, reward = SkyJourney.claim(spec(), data)
		t.expect(first == 1 and (reward :: any).currency == "Breeze")
		local second, boost = SkyJourney.claim(spec(), data)
		t.expect(second == 2 and (boost :: any).boost == "luck")
		local none, why = SkyJourney.claim(spec(), data)
		t.expect(none == nil and why == "node 3 not reached" and data.journey.claimed == 2, why)
		data.journey.points = 48
		local third, again = SkyJourney.claim(spec(), data)
		t.expect(third == 3 and (again :: any).currency == "Breeze")
		t.expect(select(2, SkyJourney.claim(spec(), data)) == "journey complete")
	end)

	t.test("a save without a journey starts at node 1 with nothing to claim", function()
		local data = {}
		t.expect(SkyJourney.claim(spec(), data) == nil and data.journey.points == 0)
	end)

	t.test("validate needs a kind that earns and rewards that pay", function()
		t.expect(problems(spec()) == "", problems(spec()))
		local bad = spec()
		bad.points = { train = 0, jump = 2 }
		bad.rewards = { { currency = "Gold", amount = 5 }, { boost = "luck" } }
		local got = problems(bad)
		for _, want in
			{
				"points.jump: unknown kind",
				"points: no kind earns points",
				"rewards[1]:",
				"rewards[2]:",
			}
		do
			t.expect(string.find(got, want, 1, true) ~= nil, got)
		end
	end)

	t.test(
		"Kite Rush's track: 50 nodes, the first 300 taps away, about 87k points in all",
		function()
			local journey = KiteRush.journey
			t.expect(journey.nodes == 50 and SkyJourney.threshold(journey, 1) == 300)
			local total = SkyJourney.threshold(journey, journey.nodes)
			t.expect(total > 80000 and total < 95000, total)
			for _, config in { KiteRush, SimConfig } do
				local function rewardOk(reward)
					return Quests.rewardOk(reward, config.currencies)
				end
				local errors = SkyJourney.validate(config.journey, Quests.KINDS, rewardOk)
				t.expect(#errors == 0, table.concat(errors, "; "))
			end
		end
	)

	t.test(
		"the simulator server earns journey points where quests progress and serves claims",
		function()
			local server = fs.readFile("templates/simulator/src/server/init.server.luau")
				-- ClaimsServer (#1756): the claim remote and its pay moved with the block.
				.. fs.readFile("templates/simulator/src/server/ClaimsServer.luau")
			for _, needle in
				{
					'SkyJourney.earn(Config.journey, saved, "playMinutes"',
					'remote("ClaimJourney"',
					'payReward(player, data, reward, "Journey")',
				}
			do
				t.expect(string.find(server, needle, 1, true) ~= nil, `server lacks {needle}`)
			end
			-- QuestServer (#1756): the earn fan-out and the sync remote moved with the block.
			local questServer = fs.readFile("templates/simulator/src/server/QuestServer.luau")
			for _, needle in
				{ "SkyJourney.earn(Config.journey, data, kind, amount)", '"JourneySync"' }
			do
				t.expect(
					string.find(questServer, needle, 1, true) ~= nil,
					`QuestServer lacks {needle}`
				)
			end
		end
	)
end
