--!strict
-- Multiplier stack. Bonuses within one source add up (+0.5 and +0.25 pets = x1.75);
-- sources multiply together (pass x2 * rebirth x1.5 * pets x1.75 * event x1 * friends x1.2 *
-- upgrades x1.6, a template's own buyable track * combo x1.25, a hands-on momentum streak
-- * eventKite x2, a flown event kite * index x1.1, an Index milestone track * tree x1.05,
-- a permanent perk tree).

export type Stack = { [string]: { number } }

local Multipliers = {}

Multipliers.SOURCES = {
	"pass",
	"rebirth",
	"pet",
	"event",
	"friend",
	"upgrade",
	"combo",
	"kite",
	"eventKite",
	"index",
	"tree",
}

-- Same list as a set: total() validates every source on every read (#1756).
local KNOWN: { [string]: boolean } = {}
for _, source in Multipliers.SOURCES do
	KNOWN[source] = true
end

function Multipliers.total(stack: Stack): number
	local total = 1
	for source, bonuses in stack do
		assert(KNOWN[source], `unknown multiplier source {source}`)
		local sum = 0
		for _, bonus in bonuses do
			assert(bonus >= 0 and bonus < math.huge, `bad {source} bonus {bonus}`)
			sum += bonus
		end
		total *= 1 + sum
	end
	return total
end

-- Whole-number reward after multipliers.
function Multipliers.apply(amount: number, stack: Stack): number
	return math.floor(amount * Multipliers.total(stack))
end

return Multipliers
