local fs = require("@lune/fs")
local Generate = require("../tools/factory/generate")
local Spec = require("../tools/factory/spec")

local EXTRA = [[
badges:
  - { id: firstRebirth, name: Born Again, description: Rebirth for the first time, badgeId: 42, on: rebirth }
  - { id: allZones, name: Explorer, description: Unlock every zone, on: milestone, count: 5 }
leaderboards:
  - { id: richest, stat: Breeze }
]]

local function parse(extra: string, template: string?, path: string?)
	-- The sample's own badges make way for the ones under test.
	local sample =
		string.gsub(fs.readFile(path or "games/kite-rush/spec.yaml"), "\nbadges:\n[^\n]*", "")
	local text = sample .. "\n" .. extra
	local spec, errors = Spec.parse(text, template or "simulator")
	return spec, table.concat(errors, "\n")
end

return function(t)
	t.test("every template takes optional badges and leaderboards", function()
		local spec, errors = parse(EXTRA)
		t.expect(spec ~= nil, errors)
		t.expect(spec.badges[1].badgeId == 42 and spec.leaderboards[1].stat == "Breeze")
		local config = Generate.files("simulator", spec, "spec.yaml")["Config.luau"]
		t.expect(string.find(config, 'id = "firstRebirth"', 1, true) ~= nil, "badges reach Config")
		for _, field in { "count = 1,", "count = 5,", 'on = "rebirth",' } do
			t.expect(string.find(config, field, 1, true) ~= nil, `Config lacks {field}`)
		end
		local obby, obbyErrors = parse(EXTRA, "obby", "games/lantern-climb/spec.yaml")
		t.expect(obby ~= nil and #obby.badges == 2, obbyErrors)
	end)

	t.test("badge and leaderboard mistakes name the field", function()
		for _, case in
			{
				{ "id: firstRebirth", "id: First Rebirth", "badges[1].id: has an invalid format" },
				{
					"name: Explorer",
					`name: {string.rep("x", 51)}`,
					"badges[2].name: allows at most 50",
				},
				{ "badgeId: 42", "badgeId: 0", "badges[1].badgeId: must be >= 1" },
				{ "id: allZones", "id: firstRebirth", "badges[2].id: duplicate firstRebirth" },
				{ "stat: Breeze", "points: 3", "leaderboards[1].stat: is required" },
				{ "on: rebirth", "on: sneeze", "badges[1].on: must be one of rare-pull" },
				{ ", on: milestone", "", "badges[2].on: is required" },
				{ "count: 5", "count: 0", "badges[2].count: must be >= 1" },
			}
		do
			local extra = string.gsub(EXTRA, case[1], case[2], 1)
			local spec, errors = parse(extra)
			t.expect(spec == nil and string.find(errors, case[3], 1, true), `{case[2]} -> {errors}`)
		end
	end)
end
