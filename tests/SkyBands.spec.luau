-- Sky bands (#1142): every height maps to one spec zone's band, low to high, matching the
-- server's world plan; the edge has hysteresis; the card and grade come from the band.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local SkyBands = require("../templates/simulator/src/shared/SkyBands")
local Space = require("../templates/simulator/src/shared/Space")
local Theme = require("../templates/simulator/src/shared/Theme")
local World = require("../templates/simulator/src/server/World")

return function(t)
	local config = luau.load(fs.readFile("games/kite-rush/Config.luau"))()
	local bands = SkyBands.list(config)

	t.test("one band per spec zone, floors rising, ground before space", function()
		t.expect(SkyBands.STEP_Y == World.STEP.y, "STEP_Y follows the server's World.STEP.y")
		t.expect(#bands == #config.zones, `{#bands} bands for {#config.zones} zones`)
		t.expect(bands[1].floor == -math.huge and bands[1].feet == 0, "the plaza band has no floor")
		local seenSpace = false
		for i = 2, #bands do
			t.expect(bands[i].floor > bands[i - 1].floor, `band {i} sits above band {i - 1}`)
			t.expect(bands[i].feet > bands[i - 1].feet, `band {i} reads higher`)
			seenSpace = seenSpace or bands[i].space
			t.expect(bands[i].space == seenSpace, "no ground band above a space band")
		end
		local first = Space.islands(config)[1]
		for _, band in bands do
			if band.zone == first.zone then
				t.expect(band.floor == Space.BASE_Y - 100, "the space band opens with Space.isHigh")
			end
		end
	end)

	t.test("at() finds the band under a height, with hysteresis at the edges", function()
		local arcade = config.world.arcade.y
		t.expect(SkyBands.at(bands, -500) == 1, "below the plaza is still the plaza band")
		local pad3 = arcade + 2 * SkyBands.STEP_Y -- the third zone's pad, as World builds it
		t.expect(SkyBands.at(bands, pad3 + 3) == 3, "standing on zone 3's pad")
		t.expect(SkyBands.at(bands, 1e6) == #bands, "far above is the top band")
		local edge = bands[3].floor
		t.expect(SkyBands.at(bands, edge + 1, 2) == 2, "just over the edge: not yet")
		t.expect(SkyBands.at(bands, edge + SkyBands.HYSTERESIS, 2) == 3, "well over: climbs")
		t.expect(SkyBands.at(bands, edge - 1, 3) == 3, "just under: holds")
		t.expect(SkyBands.at(bands, edge - SkyBands.HYSTERESIS - 1, 3) == 2, "well under: falls")
		t.expect(SkyBands.at(bands, pad3 + 40, 1) == 4, "a big lift skips straight to its band")
	end)

	t.test("the card names the zone and its altitude from strings, never literals", function()
		local name, line = SkyBands.card(bands[1])
		t.expect(name == config.zones[1].name and line == SkyBands.TEXT.ground, line)
		name, line = SkyBands.card(bands[5])
		t.expect(name == config.zones[5].name, name)
		t.expect(line == "12,000 ft", line)
		local _, top = SkyBands.card(bands[#bands])
		t.expect(string.match(top, "^%d+,%d%d%d,?%d* ft$") ~= nil, top)
	end)

	t.test("the grade deepens with altitude and turns ink black in space", function()
		local last = -1
		for i, band in bands do
			local g = SkyBands.grade(bands, i)
			t.expect(g.weight >= last, `band {i} grades at least as far as the one below`)
			t.expect(g.weight >= 0 and g.weight <= 1 and g.density > 0, `band {i} in range`)
			t.expect(string.match(g.tint, "^#%x%x%x%x%x%x$") ~= nil, g.tint)
			t.expect(band.space or g.tint == Theme.base.skyDeep, "ground grades to skyDeep")
			last = g.weight
		end
		t.expect(SkyBands.grade(bands, 1).weight == 0, "the plaza keeps the place's own look")
		t.expect(SkyBands.grade(bands, #bands).tint == Theme.base.ink, "the top of space is ink")
	end)
end
