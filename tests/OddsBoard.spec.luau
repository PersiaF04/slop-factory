-- OddsBoard (#1208): every odds table a simulator game shows (each zone egg, at no luck and at
-- every luck pass owned; each event's critter egg) adds up to exactly 100.00%, the spec's event
-- odds themselves sum to 100, and a restricted player gets direct buys or no paid egg at all.
local fs = require("@lune/fs")
local Odds = require("../packages/framework/src/Odds")
local OddsBoard = require("../templates/simulator/src/shared/OddsBoard")

local function configs(): { string }
	local paths = { "templates/simulator/src/shared/Config" }
	for _, slug in fs.readDir("games") do
		local spec = `games/{slug}/spec.yaml`
		if
			fs.isFile(spec) and string.find(fs.readFile(spec), "\ntemplate: simulator\n", 1, true)
		then
			table.insert(paths, `games/{slug}/Config`)
		end
	end
	return paths
end

return function(t)
	t.test("percent text keeps two decimals", function()
		t.expect(OddsBoard.percent(10000) == "100.00%", OddsBoard.percent(10000))
		t.expect(OddsBoard.percent(10) == "0.10%", OddsBoard.percent(10))
		t.expect(OddsBoard.percent(1205) == "12.05%", OddsBoard.percent(1205))
	end)

	t.test("restricted players never see a paid hatch", function()
		local zone = { paid = true, direct = true }
		local event = { paid = true, direct = false }
		t.expect(OddsBoard.mode(zone :: any, false) == "odds", "unrestricted hatch")
		t.expect(OddsBoard.mode(zone :: any, true) == "direct", "zone egg: direct buys")
		t.expect(OddsBoard.mode(event :: any, true) == "hidden", "event egg: hidden")
		t.expect(OddsBoard.mode({ paid = false } :: any, true) == "odds", "earned-only egg")
	end)

	t.test("bars scale to the likeliest row, with a visible floor", function()
		local config = require("../templates/simulator/src/shared/Config")
		local egg = {
			name = "Test Egg",
			critters = {
				{ name = "A", odds = 99.9 },
				{ name = "B", odds = 0.1, secret = true },
			},
		}
		local board = OddsBoard.event(Odds, config, egg, "Nothing")
		t.expect(board.rows[1].fill == 1 and board.rows[2].fill == OddsBoard.MIN_FILL, "fills")
		t.expect(board.rows[2].secret and not board.rows[1].secret, "secret flag")
		t.expect(not board.paid and OddsBoard.mode(board, true) == "odds", "unsold currency")
	end)

	for _, path in configs() do
		t.test(`{path}: every odds table adds up to 100.00%`, function()
			local config = require(`../{path}`)
			local maxLuck = 1
			for _, pass in config.monetization.passes do
				maxLuck += pass.perk.luck or 0
			end
			for _, luck in { 1, maxLuck } do
				local boards = OddsBoard.all(Odds, config, luck)
				t.expect(#boards >= 1, "a simulator game sells at least one egg")
				for _, board in boards do
					local total = 0
					for _, row in board.rows do
						total += row.hundredths
						t.expect(row.fill > 0 and row.fill <= 1, `{board.name} {row.name} fill`)
						t.expect(string.find(row.percent, "%", 1, true) ~= nil, row.percent)
					end
					t.expect(total == 10000, `{board.name} at luck {luck}: {total / 100}%`)
				end
			end
			local events = table.clone(config.events or {})
			table.insert(events, config.event)
			for _, event in events do
				local spent = 0
				for _, critter in event.egg and event.egg.critters or {} do
					spent += critter.odds
				end
				t.expect(spent == 0 or math.abs(spent - 100) < 1e-9, `event odds sum to {spent}`)
			end
		end)
	end
end
