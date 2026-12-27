-- Kite Rush's 2026-12-26 products (Persia): fixed grants through Rules.actions, each once.
local Config = require("../games/kite-rush/Config")
local Receipts = require("../packages/framework/src/Receipts")
local Rules = require("../templates/simulator/src/shared/Rules")

local function product(name: string): any
	for _, entry in Config.monetization.products do
		if entry.name == name then
			return entry
		end
	end
	error(`no product {name}`)
end

-- Rules.actions with a fixed clock, 10 Breeze a second and a raid that is on or not.
local function actions(raid: boolean)
	return Rules.actions(Config, nil, {
		now = function()
			return 1000
		end,
		income = function()
			return 10
		end,
		raidOn = function()
			return raid
		end,
	})
end

return function(t)
	t.test("Static Pack grants 2500 event currency; Shop-only while the event is on", function()
		local grant = product("Static Pack").grant
		t.expect(grant.currency == Config.event.currency and grant.amount == 2500)
		-- The pack is on sale (#1034), so Static is Robux-bought and the event egg is a paid
		-- random item; with the pack still pending (id 0) it would not be.
		t.expect(Rules.isPaid(Config, "Static"), "the live pack makes Static paid")
		local pending = table.clone(Config)
		pending.monetization = { products = { { id = 0, grant = grant } }, passes = {} }
		t.expect(not Rules.isPaid(pending, "Static"))
	end)

	t.test("Extra Spin is on sale, so a bought spin is a paid random item (#1566)", function()
		t.expect(Rules.spinIsPaid(Config), "the live Extra Spin makes the wheel paid")
		local spin = product("Extra Spin")
		local pending = table.clone(Config)
		pending.monetization = { products = { table.clone(spin) }, passes = {} }
		pending.monetization.products[1].id = 0
		t.expect(not Rules.spinIsPaid(pending), "a pending Extra Spin (id 0) sells nothing")
		pending.monetization.products = {}
		t.expect(not Rules.spinIsPaid(pending), "no products, no paid spin")
	end)

	t.test("2× Breeze / 2× Luck: 900 s of +1, buying more adds time", function()
		local data = Rules.defaults(Config)
		local run = actions(false)
		run.boost(nil, data, product("2x Breeze 15m"))
		t.expect(Rules.boostLeft(data, "breeze", 1000) == 900, "15 minutes")
		t.expect(Rules.boostLeft(data, "breeze", 1300) == 600 and data.boostUntil.breeze == 1900)
		run.boost(nil, data, product("2x Breeze 15m"))
		t.expect(Rules.boostLeft(data, "breeze", 1000) == 1800, "stacked time")
		run.boost(nil, data, product("2x Luck 15m"))
		t.expect(
			Rules.boostLeft(data, "luck", 1000) == 900 and Rules.boostLeft(data, "luck", 2000) == 0
		)
		Rules.addBoost(data, "luck", 900, 5000) -- an expired boost restarts from now
		t.expect(data.boostUntil.luck == 5900)
	end)

	t.test("Breeze Crate pays 600 s of the player's own income", function()
		local data = Rules.defaults(Config)
		actions(false).crate(nil, data, product("Breeze Crate"))
		t.expect(data.currencies.Breeze == 6000, tostring(data.currencies.Breeze))
		t.expect(Rules.crate(600, 2.5) == 1500)
	end)

	t.test("Raid Revive: kept during a raid, refunded as a Breeze Crate outside one", function()
		local data = Rules.defaults(Config)
		t.expect(actions(true).raidRevive(nil, data, product("Raid Revive")))
		t.expect(data.currencies.Breeze == 0, "a revive pays nothing; the server moves the player")
		t.expect(actions(false).raidRevive(nil, data, product("Raid Revive")))
		t.expect(data.currencies.Breeze == 6000, "the refund is the crate's 600 s")
	end)

	t.test("every new product grants once per PurchaseId, recorded with the grant", function()
		local data = Rules.defaults(Config)
		local run, products = actions(false), {}
		for index, name in { "2x Breeze 15m", "2x Luck 15m", "Breeze Crate", "Raid Revive" } do
			products[index] = table.clone(product(name))
			products[index].id = index -- as once created on Roblox
		end
		local process = Receipts.new({
			products = products,
			getData = function()
				return data
			end,
			grant = function(_, save, item)
				return run[item.grant.action](nil, save, item)
			end,
		})
		for id = 1, 4 do
			local receipt = { PurchaseId = `p{id}`, PlayerId = 7, ProductId = id }
			t.expect(
				process(receipt) == "PurchaseGranted" and process(receipt) == "PurchaseGranted"
			)
		end
		t.expect(data.boostUntil.breeze == 1900 and data.boostUntil.luck == 1900, "one boost each")
		t.expect(data.currencies.Breeze == 12000, "crate + refund, each once")
		t.expect(#data._purchases == 4, "each PurchaseId recorded")
	end)
end
