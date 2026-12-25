local serde = require("@lune/serde")
local Config = require("../templates/fighter/src/shared/Config")
local SamplePromo = require("./SamplePromo")
local Spec = require("../tools/factory/spec")

local function errorsAfter(breakIt: (any) -> ()): string
	local copy = SamplePromo.with(Config)
	breakIt(copy)
	return table.concat(select(2, Spec.parse(serde.encode("yaml", copy), "fighter")), "\n")
end

return function(t)
	t.test("fighter specs: the template sample is valid", function()
		local spec, errors = Spec.parse(serde.encode("yaml", SamplePromo.with(Config)), "fighter")
		t.expect(spec ~= nil and #spec.ranks == 6, table.concat(errors, "\n"))
	end)

	t.test("fighter specs: broken ranks, techniques and products are named", function()
		for expected, breakIt in
			{
				["coins: unknown currency Gems"] = function(c)
					c.coins = "Gems"
				end,
				["techniques[2].id: duplicate crash_spoon"] = function(c)
					c.techniques[2].id = "crash_spoon"
				end,
				["techniques[1].stat: unknown stat luck"] = function(c)
					c.techniques[1].stat = "luck"
				end,
				["ranks[1].total: the first rank must start at 0"] = function(c)
					c.ranks[1].total = 5
				end,
				["ranks[3].total: must be above the rank before"] = function(c)
					c.ranks[3].total = 100
				end,
				["monetization.products[1].grant.action: must be transform"] = function(c)
					c.monetization.products[1].grant.action = "stageUp"
				end,
				["train.cooldown"] = function(c)
					c.train.cooldown = 0
				end,
			}
		do
			local errors = errorsAfter(breakIt)
			t.expect(
				string.find(errors, expected, 1, true),
				`expected "{expected}", got:\n{errors}`
			)
		end
	end)
end
