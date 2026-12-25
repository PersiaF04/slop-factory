-- Template sample configs are generated without the spec's `promo` block (it is not shipped),
-- so specs built from them get this one back.
local serde = require("@lune/serde")

local SamplePromo = {}

-- A deep copy of `config` with a valid promo block.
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
	return spec
end

return SamplePromo
