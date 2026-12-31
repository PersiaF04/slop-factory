local fs = require("@lune/fs")
local Config = require("../games/kite-rush/Config")
local Rules = require("../templates/simulator/src/shared/Rules")
local server = fs.readFile("templates/simulator/src/server/init.server.luau")
return function(t)
	t.test("the per-second timer no longer depends on Train activity", function()
		t.expect(not string.find(server, "Rules.spinActive", 1, true), "old activity gate")
		-- The call spans lines (stylua), so match it with whitespace allowed between arguments.
		t.expect(
			string.find(
				server,
				"SpinBank%.tick%(%s*saved,%s*day,%s*1,%s*%(spinSpec%.interval or SpinBank%.INTERVAL%),"
					.. "%s*%(spinSpec%.cap or SpinBank%.CAP%),?%s*%)"
			),
			"timer ticks the bank with the spec interval and cap"
		)
		t.expect(string.find(server, 'player:SetAttribute("SpinBank"', 1, true), "HUD count")
		t.expect(string.find(server, "saved.spin.perkDay", 1, true), "rebirth dailySpin perk")
	end)
	t.test("gem skip and the Robux spin packs are wired from the spec", function()
		t.expect(
			string.find(server, 'remote("SpinSkip"', 1, true)
				and string.find(server, "amount = -cost", 1, true)
		)
		local byName = {}
		for _, product in Config.monetization.products do
			byName[product.name] = product
		end
		t.expect(byName["5 Spins"].id == 3756160321 and byName["5 Spins"].grant.spins == 5)
		t.expect(byName["10 Spins"].id == 3756160435 and byName["10 Spins"].grant.spins == 10)
		t.expect((Config.spin or {}).interval == 3600 and Config.spin.cap == 10)
	end)
	t.test("a spin pack banks its count as paid spins", function()
		local actions = Rules.actions(Config)
		local product
		for _, item in Config.monetization.products do
			product = if item.name == "5 Spins" then item else product
		end
		local data = { spin = { bank = 1, paid = 0, timer = 0 } }
		t.expect(actions.extraSpin(nil, data, product))
		t.expect(data.spin.bank == 6 and data.spin.paid == 5)
	end)
end
