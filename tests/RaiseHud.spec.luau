-- The raise HUD (#733): every slot fits phone, tablet and console, and every committed raise
-- game's care stats, items and store entries fit the slot stacks the client places them in.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")
local Fit = require("../packages/framework/src/device/Fit")
local Slots = require("../templates/raise/src/shared/Slots")

return function(t)
	t.test("HUD slots fit phone, tablet and console", function()
		local findings = Fit.audit(Slots)
		t.expect(#findings == 0, table.concat(findings, "; "))
	end)

	for _, slug in fs.readDir("games") do
		local spec = `games/{slug}/spec.yaml`
		if not fs.isFile(spec) or serde.decode("yaml", fs.readFile(spec)).template ~= "raise" then
			continue
		end
		t.test(`{slug}: stats, items and store fit their slot stacks`, function()
			local config = luau.load(fs.readFile(`games/{slug}/Config.luau`))()
			local stats = 0
			for _ in config.care.decay do
				stats += 1
			end
			local m = config.monetization
			local store = #m.passes + #m.products + #config.accessories
			t.expect(stats <= Slots.bars.count, `{stats} care stats`)
			t.expect(#config.items <= Slots.items.count, `{#config.items} items`)
			t.expect(store <= Slots.store.count, `{store} store entries`)
		end)
	end
end
