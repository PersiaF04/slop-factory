-- ShopTabs (#1176): the tabbed Shop's pure rules — tabs, card states, price tags, badges, snap.
local ShopTabs = require("../templates/simulator/src/shared/ShopTabs")
local Rules = require("../templates/simulator/src/shared/Rules")

return function(t)
	t.test("four tabs in order, each with a name, and every kind on one of them", function()
		t.expect(table.concat(ShopTabs.TABS, ",") == "upgrades,eggs,zones,boosts", "tab order")
		for _, tab in ShopTabs.TABS do
			t.expect(type(ShopTabs.TEXT.tabs[tab]) == "string", `{tab} has a name`)
		end
		for kind, tab in ShopTabs.KIND do
			t.expect(table.find(ShopTabs.TABS, tab) ~= nil, `{kind} lands on a real tab`)
		end
		t.expect(ShopTabs.tabOf("zone") == "zones" and ShopTabs.tabOf("odds") == "eggs")
		t.expect(not pcall(ShopTabs.tabOf, "mystery"), "an unknown kind is an error")
	end)

	t.test("owned beats locked beats the balance", function()
		t.expect(ShopTabs.state({ cost = 10, have = 0, owned = true, needs = 5 }) == "owned")
		t.expect(ShopTabs.state({ cost = 10, have = 99, needs = 5, rebirths = 4 }) == "locked")
		t.expect(ShopTabs.state({ cost = 10, have = 10, needs = 5, rebirths = 5 }) == "affordable")
		t.expect(ShopTabs.state({ cost = 10, have = 9 }) == "short")
	end)

	t.test("the price tag says the price, how much more, or what unlocks it", function()
		local abbreviate = Rules.abbreviate
		t.expect(ShopTabs.tag({ cost = 1500, have = 2000 }, abbreviate) == "1.5K")
		t.expect(ShopTabs.tag({ cost = 1500, have = 300 }, abbreviate) == "Need 1.2K")
		t.expect(ShopTabs.tag({ cost = 1, have = 1, needs = 100 }, abbreviate) == "Rebirth 100")
		t.expect(ShopTabs.tag({ cost = 1, have = 0, owned = true }, abbreviate) == "Owned")
		t.expect(ShopTabs.tag({ cost = 1, have = 0, owned = true }, abbreviate, "Go") == "Go")
	end)

	t.test("progress fills toward the price and stops at full", function()
		t.expect(ShopTabs.progress({ cost = 200, have = 50 }) == 0.25)
		t.expect(ShopTabs.progress({ cost = 200, have = 500 }) == 1)
		t.expect(ShopTabs.progress({ cost = 0, have = 0 }) == 1, "a free card is full")
	end)

	t.test("badges count only what the player can buy now, per tab", function()
		local b = ShopTabs.badges({
			{ tab = "zones", state = "affordable" },
			{ tab = "zones", state = "affordable" },
			{ tab = "zones", state = "short" },
			{ tab = "eggs", state = "owned" },
			{ tab = "upgrades", state = "affordable" },
		})
		t.expect(b.zones == 2 and b.upgrades == 1, "affordable counted")
		t.expect(b.eggs == 0 and b.boosts == 0, "every tab listed, zero when none")
	end)

	t.test("a released scroll settles on the nearest row and never past the end", function()
		local tops = { 0, 110, 220, 330 }
		t.expect(ShopTabs.snap(40, tops, 300) == 0, "back to the first row")
		t.expect(ShopTabs.snap(170, tops, 300) == 220, "on to the next")
		t.expect(ShopTabs.snap(290, tops, 300) == 300, "clamped to the end")
		t.expect(ShopTabs.snap(300, tops, 300) == 300, "the bottom stays")
		t.expect(ShopTabs.snap(10, tops, -5) == 0, "a list shorter than the view never moves")
	end)
end
