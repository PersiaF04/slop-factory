-- Template sample configs are generated without the spec's `promo`
-- and comedy blocks, so specs built from them get these back.
local serde = require("@lune/serde")

local SamplePromo = {}

-- A deep copy of `config` with valid promo and comedy blocks.
function SamplePromo.with(config: any): any
	local spec = serde.decode("json", serde.encode("json", config))
	spec.promo = {
		tone = "silly",
		hooks = { "Watch this first pull", "Day 1 vs day 7", "Rate my setup" },
		moments = {
			{ kind = "rare-pull", text = "the rarest item shows up" },
			{ kind = "milestone", text = "the first big upgrade lands" },
		},
	}
	spec.comedy = {
		premise = "Everything is slightly too dramatic",
		cast = {
			{ who = "Hero", flaw = "trips on air" },
			{ who = "Rival", flaw = "brags then fails" },
		},
		gags = {
			"a squeaky door",
			"a judging cow",
			"a wobbly sign",
			"a sneezing cloud",
			"an off-key song",
		},
		fails = { "slow-mo flop", "cartoon splat" },
	}
	return spec
end

return SamplePromo
