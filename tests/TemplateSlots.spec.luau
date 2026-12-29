-- Six-screen Fit.audit for the four templates that had no HUD audit spec
-- (#1569). Each template's Slots.luau is checked on phone, landscape,
-- tablet, tabletPortrait, laptop and console — zero findings required, no
-- KNOWN table: the phoneLandscape fixes (#1944-#1948) left all four clean.
local fs = require("@lune/fs")
local Fit = require("../packages/framework/src/device/Fit")

local TEMPLATES = { "collector", "grow", "obby", "rng" }

return function(t)
	for _, template in TEMPLATES do
		local path = `templates/{template}/src/shared/Slots.luau`
		t.test(`{template}'s HUD slots pass Fit.audit on all six screens`, function()
			t.expect(fs.isFile(path), `{path} exists`)
			local found = Fit.audit(require(`../{path}`))
			t.expect(#found == 0, `{template}: {table.concat(found, "; ")}`)
		end)
	end
end
