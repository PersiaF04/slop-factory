local serde = require("@lune/serde")
local Config = require("../templates/fighter/src/shared/Config")
local SamplePromo = require("./SamplePromo")
local Spec = require("../tools/factory/spec")

local function errorsAfter(breakIt: (any) -> ()): string
	local copy = SamplePromo.with(Config)
	breakIt(copy)
	return table.concat(select(2, Spec.parse(serde.encode("yaml", copy), "fighter")), "\n")
end

local function tier(id: string, multiplier: number, unlock: any): any
	return {
		id = id,
		name = `Tier {id}`,
		multiplier = multiplier,
		seconds = 20,
		cooldown = 60,
		aura = "ember",
		palette = { aura = "#ff8c42", hair = "#5c3d2e", eyes = "#ffe066" },
		unlock = unlock,
	}
end

local function withTiers(c: any)
	c.transformation = {
		name = "Power Up",
		charge = 2,
		tiers = {
			tier("a", 1.5, { total = 100 }),
			tier("b", 2, { bossLosses = 2 }),
			tier("c", 3, {}),
		},
	}
	c.transformation.tiers[3].unlock.milestone = c.raids[1].id
end

return function(t)
	t.test("fighter specs: avatar tiers replace the single form", function()
		local errors = errorsAfter(withTiers)
		t.expect(errors == "", errors)
	end)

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
				["transformation: needs tiers, or total, multiplier"] = function(c)
					c.transformation = { name = "Power Up", total = 10, seconds = 5 }
				end,
				["transformation.tiers[2].multiplier: must beat the tier before"] = function(c)
					withTiers(c)
					c.transformation.tiers[2].multiplier = 1
				end,
				["transformation.tiers[1].unlock.milestone: unknown rank or raid moon"] = function(
					c
				)
					withTiers(c)
					c.transformation.tiers[1].unlock.milestone = "moon"
				end,
				["transformation.tiers[2].aura: unknown shape fizz"] = function(c)
					withTiers(c)
					c.transformation.tiers[2].aura = "fizz"
				end,
				["transformation.tiers: needs at least 3"] = function(c)
					withTiers(c)
					c.transformation.tiers[3] = nil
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
