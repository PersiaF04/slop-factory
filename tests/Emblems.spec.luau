-- Store emblems (#1184): every emblem the Robux store page can ask for is drawn, every shape
-- stays inside its token, uses a real Theme colour and stands out from the token's tint, so no
-- store card ever falls back to an emoji or a blank square.
local Emblems = require("../templates/simulator/src/shared/Emblems")
local Store = require("../templates/simulator/src/shared/Store")
local Theme = require("../templates/simulator/src/shared/Theme")
local Config = require("../games/kite-rush/Config")

local KINDS = { disc = true, box = true, ring = true }

return function(t)
	t.test("every store entry's emblem has a drawing", function()
		for _, e in Store.entries(Config) do
			t.expect(Emblems[e.emblem] ~= nil, `{e.name} needs the {e.emblem} emblem`)
		end
	end)

	t.test("shapes are valid, on Theme colours, and inside the token", function()
		for key, emblem in Emblems do
			t.expect((Theme.base :: any)[emblem.tint] ~= nil, `{key}: tint is a Theme token`)
			t.expect(#emblem.shapes >= 2, `{key}: at least two cut-outs`)
			for i, s in emblem.shapes do
				local kind, x, y, w, h, rot, token = table.unpack(s)
				local at = `{key} shape {i}`
				t.expect(KINDS[kind], `{at}: known kind`)
				t.expect((Theme.base :: any)[token] ~= nil, `{at}: colour is a Theme token`)
				t.expect(
					type(rot) == "number" and math.abs(rot) <= 180,
					`{at}: rotation in degrees`
				)
				-- Half-extents of the rotated box, so a tilted cut-out never pokes out.
				local c, n = math.abs(math.cos(math.rad(rot))), math.abs(math.sin(math.rad(rot)))
				local rx, ry = (w * c + h * n) / 2, (w * n + h * c) / 2
				t.expect(x - rx >= 0 and x + rx <= 1, `{at}: inside the token across`)
				t.expect(y - ry >= 0 and y + ry <= 1, `{at}: inside the token down`)
			end
		end
	end)

	t.test("the first cut-out reads against its tint", function()
		for key, emblem in Emblems do
			local tint = (Theme.base :: any)[emblem.tint]
			local first = (Theme.base :: any)[emblem.shapes[1][7]]
			-- 2:1 is a graphic edge (each cut-out also carries an ink outline).
			t.expect(Theme.contrast(tint, first) >= 2, `{key}: cut-out stands off the tint`)
		end
	end)
end
