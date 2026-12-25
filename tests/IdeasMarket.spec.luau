local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Ideas = require("../tools/factory/ideas")
local Market = require("../tools/factory/market")
local Rank = require("../tools/factory/ideas/rank")

local MARKET = assert(Market.load("tests/fixtures/market/market.yaml"))
local TRENDS = serde.decode("yaml", fs.readFile("tests/fixtures/ideas/trends.yaml"))

local function games(): { [string]: any }
	local all = {}
	for _, slug in fs.readDir("games") do
		if fs.isFile(`games/{slug}/spec.yaml`) then
			all[slug] = serde.decode("yaml", fs.readFile(`games/{slug}/spec.yaml`))
		end
	end
	return all
end

return function(t)
	t.test("heat lifts hot genres and sinks cold ones; unrated genres keep their score", function()
		local scores = {}
		for _, pick in Rank.pick(TRENDS, nil, {}, MARKET) do
			scores[pick.template] = pick.score
		end
		-- grow 0.6 + 0.1 * (5 - 3); tame and tycoon are not in the brief.
		t.expect(math.abs(scores.grow - 0.8) < 1e-9 and scores.tame == 0.5, `{scores.grow}`)
		local obby = {
			formats = { { template = "obby", rising = 0.55 } },
			hooks = { { template = "obby", mechanic = "Ledges hum louder the closer you fall" } },
		}
		t.expect(math.abs(Rank.pick(obby, nil, {}, MARKET)[1].score - 0.45) < 1e-9)
	end)

	t.test("hooks on a rising mechanic go first within their template", function()
		local trends = {
			formats = { { template = "grow", rising = 0.5 } },
			hooks = {
				{ template = "grow", mechanic = "Plots wilt when nobody sings to them" },
				{ template = "grow", mechanic = "Shared garden plots bloom faster with friends" },
			},
		}
		local hooks = Rank.pick(trends, nil, {}, MARKET)[1].hooks
		t.expect(hooks[1] == trends.hooks[2] and hooks[2] == trends.hooks[1])
		t.expect(Rank.pick(trends, nil, {})[1].hooks[1] == trends.hooks[1], "no brief, no reorder")
	end)

	t.test("a saturated loop is refused unless the mechanic says its twist", function()
		t.expect(
			Market.saturated(MARKET, "Click to gain strength faster") == "click to gain strength"
		)
		t.expect(
			Market.saturated(MARKET, "Click to gain strength, but only your shadow grows") == nil
		)
		t.expect(Market.saturated(MARKET, "Seeds sprout under a moonbeam") == nil)
		local trends = {
			formats = { { template = "grow", rising = 0.5 } },
			hooks = { { template = "grow", mechanic = "Click to gain strength for your carrots" } },
		}
		local drafts, notes = Ideas.run(trends, nil, games(), MARKET)
		t.expect(#drafts == 0 and string.find(notes[1], "saturated loop", 1, true), notes[1])
	end)

	t.test("each draft records the brief's as_of and its genre heat", function()
		local trends = {
			formats = { { template = "grow", rising = 0.5 } },
			hooks = { { template = "grow", mechanic = "Seeds sprout only under a moonbeam" } },
		}
		local heat = Market.heat(MARKET, "grow")
		local traced = Ideas.run(trends, nil, games(), MARKET)[1]
		t.expect(heat and traced.market.as_of == MARKET.as_of and traced.market.heat == heat)
		t.expect(Ideas.run(trends, nil, games())[1].market == nil, "no brief, no trace")
	end)

	t.test("main stops on an invalid brief and names it", function()
		local bad = "build/test-market.yaml"
		fs.writeDir("build")
		fs.writeFile(bad, 'as_of: "2026-12-20"\ngenres: []\nrising_mechanics: []\n')
		local notes = Ideas.main("tests/fixtures/ideas/trends.yaml", nil, "build/no-drafts", bad)
		fs.removeFile(bad)
		t.expect(notes[1] == `{bad} is invalid:` and not fs.isDir("build/no-drafts"), notes[1])
	end)
end
