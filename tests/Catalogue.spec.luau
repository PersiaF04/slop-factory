local Catalogue = require("../packages/framework/src/Catalogue")
local Passes = require("../packages/framework/src/Passes")

local CURRENCIES = { "Coins", "Gems" }

local function spec()
	return {
		products = {
			{ id = 11, name = "Coin Pouch", grant = { currency = "Coins", amount = 500 } },
		},
		passes = { { id = 21, name = "Double Coins", perk = { source = "pass", bonus = 1 } } },
	}
end

return function(t)
	t.test("indexes products and passes by id", function()
		local catalogue = Catalogue.new(spec(), CURRENCIES)
		t.expect(
			catalogue.products[11].grant.amount == 500 and catalogue.passes[21].perk.bonus == 1
		)
		local priced = spec()
		priced.passes[1].price = 199
		t.expect(Catalogue.new(priced, CURRENCIES).passes[21].price == 199, "a Robux price is kept")
	end)

	t.test("id 0 entries are pending: validated, never indexed", function()
		local s = spec()
		table.insert(
			s.products,
			{ id = 0, name = "Soon", grant = { currency = "Gems", amount = 1 } }
		)
		table.insert(s.passes, { id = 0, name = "Later", perk = { warp = true } })
		table.insert(s.passes, { id = 0, name = "Later Still", perk = { slots = 3 } })
		local catalogue = Catalogue.new(s, CURRENCIES)
		t.expect(catalogue.products[0] == nil and catalogue.passes[0] == nil, "no id 0 entry")
		t.expect(catalogue.products[11] ~= nil and catalogue.passes[21] ~= nil)
	end)

	t.test("rejects invalid specs", function()
		local cases = {
			function(s)
				s.products[1].id = -1
			end,
			function(s) -- a pending product's grant is still checked
				table.insert(s.products, { id = 0, name = "Soon", grant = { currency = "Robux" } })
			end,
			function(s)
				s.products[1].grant.currency = "Robux"
			end,
			function(s)
				s.products[1].grant.amount = 2.5
			end,
			function(s)
				table.insert(
					s.products,
					{ id = 11, name = "Other", grant = { currency = "Gems", amount = 1 } }
				)
			end,
			function(s)
				s.passes[1].name = "Coin Pouch"
			end,
			function(s)
				s.passes[1].price = 99.5
			end,
			function(s)
				s.products[1].price = 0
			end,
		}
		for i, mutate in cases do
			local s = spec()
			mutate(s)
			t.expect(not pcall(Catalogue.new, s, CURRENCIES), `case {i} accepted`)
		end
	end)

	t.test("pass ownership is cached, errors are not", function()
		local calls, failing = 0, true
		local passes = Passes.new(function(userId, passId)
			calls += 1
			if failing then
				error("web call failed")
			end
			return userId == 1 and passId == 21
		end)
		local alice, bob = { UserId = 1 }, { UserId = 2 }
		t.expect(not passes.owns(alice, 21) and calls == 1)
		failing = false
		t.expect(
			passes.owns(alice, 21) and passes.owns(alice, 21) and calls == 2,
			"retried, then cached"
		)
		t.expect(not passes.owns(bob, 21) and not passes.owns(bob, 21) and calls == 3)
		passes.markOwned(bob, 21)
		t.expect(passes.owns(bob, 21), "bought in this session")
		passes.forget(alice)
		t.expect(passes.owns(alice, 21) and calls == 4, "looked up again after leaving")
	end)
end
