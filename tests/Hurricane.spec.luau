-- MEGA HURRICANE (#888): the spec block, the random calm between storms, the warn/on/over
-- phases and banner, and the two pending (id 0) Robux items it brings.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Rules = require("../templates/simulator/src/shared/Rules")
local Spec = require("../tools/factory/spec")

local function loadSpec(edit: ((any) -> ())?): (any, { string }?)
	local spec = serde.decode("yaml", fs.readFile("games/kite-rush/spec.yaml"))
	if edit then
		edit(spec)
	end
	return Spec.parse(serde.encode("yaml", spec), "simulator")
end

return function(t)
	t.test("kite-rush: every 5 to 10 minutes, 45 s of x5 Breeze", function()
		local config = loadSpec()
		local h = Rules.hurricane(config)
		t.expect(
			h.gap[1] == 300 and h.gap[2] == 600 and h.lasts == 45 and h.boost == 4,
			"the storm"
		)
		t.expect(Rules.hurricaneGap(config, 0) == 300 and Rules.hurricaneGap(config, 0.999) < 600)
		local empty = loadSpec(function(spec)
			spec.hurricane = {}
		end)
		t.expect(Rules.hurricane(empty).warn == 15 and Rules.hurricane(empty).eggs == 6, "defaults")
		local _, errors = loadSpec(function(spec)
			spec.hurricane = { gap = { 600, 300 } }
		end)
		t.expect(table.concat(errors or {}, ","):find("hurricane.gap", 1, true) ~= nil, "flagged")
	end)

	t.test("phases and the banner follow the storm's start", function()
		local config, at = loadSpec(), 1000
		t.expect(
			Rules.hurricanePhase(config, at, 980) == "calm"
				and Rules.hurricaneBanner(config, at, 980) == nil
		)
		t.expect(Rules.hurricanePhase(config, at, 990) == "warn")
		t.expect(Rules.hurricaneBanner(config, at, 990) == "MEGA HURRICANE in 10s!")
		t.expect(Rules.hurricanePhase(config, at, 1000) == "on")
		t.expect(Rules.hurricaneBanner(config, at, 1040) == "MEGA HURRICANE! x5 Breeze — 5s left")
		t.expect(Rules.hurricanePhase(config, at, 1045) == "over")
		local half = table.clone(config)
		half.hurricane = table.clone(config.hurricane)
		half.hurricane.boost = 0.5
		t.expect(Rules.hurricaneBanner(half, at, 1040) == "MEGA HURRICANE! x1.5 Breeze — 5s left")
	end)

	t.test("the default storm name can be translated", function()
		local config = loadSpec(function(spec)
			spec.hurricane = {}
			spec.translations = { ["MEGA HURRICANE"] = { es = "MEGA HURACÁN" } }
		end)
		t.expect(config ~= nil and Rules.hurricane(config).name == "MEGA HURRICANE")
	end)

	t.test("Skip the Wait is live and Triple Egg Open stays pending at id 0", function()
		local config, product, pass = loadSpec(), nil, nil
		for _, item in config.monetization.products do
			product = if item.grant.action == "skipHurricane" then item else product
		end
		for _, item in config.monetization.passes do
			pass = if item.perk.tripleHatch then item else pass
		end
		t.expect(
			product and product.id == 3756901767 and product.price == 29,
			"Skip the Wait, R$29, live id"
		)
		t.expect(pass and pass.id == 0, "Triple Egg Open, id 0")
		local skipped = 0
		local actions = Rules.actions(config, nil, {
			skipHurricane = function()
				skipped += 1
				return true -- a storm took it
			end,
		})
		t.expect(actions.skipHurricane(nil, {}, product) and skipped == 1, "the live hook runs")
		local refused = Rules.actions(config, nil, {
			skipHurricane = function()
				return false -- no storm runs here (the AFK place)
			end,
		})
		local away = { currencies = { Breeze = 0 } }
		t.expect(
			refused.skipHurricane(nil, away, product) and away.currencies.Breeze > 0,
			"refunded"
		)
		local data = { currencies = { Breeze = 0 } }
		t.expect(
			Rules.actions(config).skipHurricane(nil, data, product) and data.currencies.Breeze > 0
		)
		t.expect(Rules.hatchCount(nil, false, true) == 3 and Rules.hatchCount(nil, false) == 1)
	end)
end
