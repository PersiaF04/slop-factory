local fs = require("@lune/fs")
local Ladder = require("../tools/factory/ladder")
local Spec = require("../tools/factory/spec")

return function(t)
	t.test("the ladder holds the researched steps and both end steps", function()
		for _, price in { 25, 49, 99, 199, 499, 999 } do
			t.expect(#Ladder.off({ passes = { { name = "P", price = price } } }) == 0, price)
		end
		t.expect(#Ladder.off({ products = { { name = "Unpriced" } } }) == 0, "no price, no finding")
		t.expect(#Ladder.off(nil) == 0)
	end)

	t.test("an off-ladder price is found with its path, unless the spec says why", function()
		local off = Ladder.off({
			passes = { { name = "Odd", price = 150 } },
			products = { { name = "Ok", price = 49 }, { name = "Big", price = 1500 } },
		})
		t.expect(
			#off == 2 and off[1].path == "monetization.passes[1].price" and off[1].price == 150
		)
		t.expect(off[2].path == "monetization.products[2].price" and off[2].name == "Big")
		local why =
			{ passes = { { name = "Odd", price = 150, priceReason = "launch week bundle" } } }
		t.expect(#Ladder.off(why) == 0, "a reason allows it")
		local blank = { passes = { { name = "Odd", price = 150, priceReason = "" } } }
		t.expect(#Ladder.off(blank) == 1, "an empty reason does not")
	end)

	t.test("factory refuses a spec priced off the ladder and names the fix", function()
		local text = fs.readFile("games/kite-rush/spec.yaml")
		t.expect(Spec.parse(text, "simulator") ~= nil, "the golden game is on the ladder")
		local odd = string.gsub(text, "name: Gem Pack, price: 49,", "name: Gem Pack, price: 60,", 1)
		local spec, errors = Spec.parse(odd, "simulator")
		local found = table.concat(errors, "\n")
		t.expect(
			spec == nil and string.find(found, "products[1].price: R$60 is off", 1, true),
			found
		)
		t.expect(string.find(found, "add priceReason", 1, true))
		local why = string.gsub(odd, "price: 60,", "price: 60, priceReason: holiday test,", 1)
		t.expect(Spec.parse(why, "simulator") ~= nil, "a reason lets it through")
	end)
end
