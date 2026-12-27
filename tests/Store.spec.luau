-- Robux store page (#1184): Kite Rush's existing passes and products land on the right shelf,
-- cheapest first, with an emblem, a benefit line and a term; the hero is the best unowned pass;
-- Owned / Soon / price text, and pending (id 0) or owned items never open a purchase prompt.
local Store = require("../templates/simulator/src/shared/Store")
local Config = require("../games/kite-rush/Config")

local function find(name: string): any
	for _, e in Store.entries(Config) do
		if e.name == name then
			return e
		end
	end
	error(`no store entry {name}`)
end

return function(t)
	t.test("each existing pass and product sits on its shelf once, none invented", function()
		local m = Config.monetization
		local all = Store.entries(Config)
		t.expect(#all == #m.passes + #m.products, "one entry per pass and product")
		local count = 0
		for _, shelf in Store.shelves(Config) do
			t.expect(Store.TEXT.shelves[shelf.id] == shelf.title, `{shelf.id} has its title`)
			count += #shelf.entries
		end
		t.expect(count == #all, "the shelves hold every entry exactly once")
		t.expect(find("VIP").shelf == "passes" and find("VIP").kind == "pass", "VIP is a pass")
		t.expect(find("2x Luck 15m").shelf == "boosts", "timed boosts")
		t.expect(find("Breeze Crate").shelf == "packs", "packs")
		local ids = {}
		for _, shelf in Store.shelves(Config) do
			table.insert(ids, shelf.id)
		end
		t.expect(table.concat(ids, ",") == "passes,boosts,packs", "shelf order")
	end)

	t.test("each entry gets its emblem, benefit line and term", function()
		local cases = "VIP=vip;Double Breeze=breeze;Super Lucky=luck;Auto Train=auto;"
			.. "+3 Pet Slots=slots;Auto Hatch=hatch;Rebirth Rocket=rebirth;Zone Warp=warp;"
			.. "Double Static=static;Rainbow Trail=trail;Gem Pack=gems;Static Pack=static;"
			.. "2x Luck 15m=luck;2x Breeze 15m=breeze;Breeze Crate=crate;Extra Spin=spin;"
			.. "Raid Revive=revive;Skip the Wait=skip;"
		for name, emblem in string.gmatch(cases, "([^=;]+)=(%a+);") do
			t.expect(find(name).emblem == emblem, `{name} draws {emblem}`)
		end
		t.expect(find("Gem Pack").line == "+100 Gems", "the benefit line comes from shopLine")
		t.expect(find("VIP").term == Store.TEXT.passes, "passes are forever")
		t.expect(find("2x Luck 15m").term == Store.TEXT.boosts, "boosts start right away")
		t.expect(find("Gem Pack").term == Store.TEXT.packs, "packs are instant")
	end)

	t.test("shelves run cheapest first with pending items last", function()
		for _, shelf in Store.shelves(Config) do
			for i = 2, #shelf.entries do
				local a, b = shelf.entries[i - 1], shelf.entries[i]
				t.expect(a.live or not b.live, `{shelf.id}: pending items come last`)
				t.expect(
					not b.live or (a.price or 0) <= (b.price or 0),
					`{shelf.id} ascends at {b.name}`
				)
			end
		end
		local passes = Store.shelves(Config)[1].entries
		t.expect(passes[#passes].name == "Triple Egg Open", "the pending pass ends its shelf")
	end)

	t.test("the hero is the priciest unowned live pass, and nil once all are owned", function()
		t.expect(Store.hero(Config, {}).name == "Triple Breeze", "R$449 leads")
		local owned = { [find("Triple Breeze").id] = true }
		t.expect(Store.hero(Config, owned).name == "Super Lucky", "next best once owned")
		for _, e in Store.entries(Config) do
			owned[e.id] = true
		end
		t.expect(Store.hero(Config, owned) == nil, "no hero when every pass is owned")
	end)

	t.test("unpriced passes tie on the hero, and spec order keeps the first", function()
		local passes = { { id = 1, name = "First" }, { id = 2, name = "Second" } }
		local config = table.clone(Config)
		config.monetization = { passes = passes }
		t.expect(
			Store.hero(config, {}).name == "First",
			"the second unpriced pass doesn't replace the first"
		)
	end)

	t.test("price text and prompts respect owned and pending items", function()
		local vip, gems, pending = find("VIP"), find("Gem Pack"), find("Triple Egg Open")
		t.expect(Store.priceText(vip, false) == "R$ 299", "the Robux price")
		t.expect(Store.priceText(vip, true) == Store.TEXT.owned, "owned passes say so")
		t.expect(Store.priceText(gems, true) == "R$ 49", "products are never owned")
		t.expect(Store.priceText(pending, false) == Store.TEXT.soon, "pending reads Soon")
		t.expect(Store.canPrompt(vip, false) and not Store.canPrompt(vip, true), "owned: no prompt")
		t.expect(Store.canPrompt(gems, true), "a product can be bought again")
		t.expect(not Store.canPrompt(pending, false), "pending (id 0) never prompts")
	end)
end
