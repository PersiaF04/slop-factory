local fs = require("@lune/fs")
local Audience = require("../tools/factory/audience")
local Spec = require("../tools/factory/spec")

local SAMPLE = fs.readFile("games/kite-rush/spec.yaml")

return function(t)
	t.test("a spec without audience is all-ages; each tier parses", function()
		local spec = Spec.parse(SAMPLE, "simulator")
		t.expect(spec and spec.audience == nil and Audience.of(spec).id == "all-ages")
		for _, tier in Audience.TIERS do
			local tiered = Spec.parse(`{SAMPLE}\naudience: {tier.id}\n`, "simulator")
			t.expect(tiered and Audience.of(tiered).label == tier.label, tier.id)
		end
		t.expect(Audience.of({ audience = "toddler" }) == nil)
	end)

	t.test("an unknown tier fails with the field name", function()
		local spec, errors = Spec.parse(`{SAMPLE}\naudience: adults\n`, "simulator")
		local found = table.concat(errors, "\n")
		t.expect(
			spec == nil and string.find(found, "audience: must be one of all-ages", 1, true),
			found
		)
	end)

	t.test("tiers map to Roblox labels and only widen upward", function()
		local labels = {}
		for _, tier in Audience.TIERS do
			table.insert(labels, `{tier.id}={tier.label}`)
		end
		t.expect(table.concat(labels, " ") == "all-ages=Mild teen=Moderate mature=Restricted")
		t.expect(Audience.TIERS[3].minAge == 18, "Restricted is ID-verified 18+")
		t.expect(Audience.allows("teen", "all-ages") and Audience.allows("mature", "teen"))
		t.expect(not Audience.allows("all-ages", "teen") and not Audience.allows("teen", "mature"))
		t.expect(not Audience.allows("teen", "nope") and not Audience.allows("nope", "teen"))
		for index = 2, #Audience.TIERS do
			local lower, higher = Audience.TIERS[index - 1], Audience.TIERS[index]
			t.expect(#higher.humour > #lower.humour and higher.minAge > lower.minAge)
			for _, style in lower.humour do
				t.expect(table.find(higher.humour, style), `{higher.id} keeps {style}`)
			end
		end
	end)
end
