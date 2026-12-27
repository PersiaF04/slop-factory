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

	t.test("a hand-built map: ground bands sit on its landings, the nearest one wins", function()
		local roblox = require("@lune/roblox")
		local map = roblox.deserializeModel(fs.readFile("games/kite-rush/map/KiteRushMap.rbxm"))[1]
		local attrs = {} -- what the server publishes: Spawn for zone 1, ZoneSpawn{zone} after
		for _, part in map:GetDescendants() do
			local n = if part:HasTag("Spawn")
				then 1
				elseif part:HasTag("ZoneSpawn") then part:GetAttribute("zone")
				else nil
			if n and not attrs[`SkyPad{n}`] then
				attrs[`SkyPad{n}`] = part.CFrame.Position
			end
		end
		t.expect(SkyBands.pads({ Other = 1 }) == nil, "no landings: the template grid")
		local pads = SkyBands.pads(attrs) :: any
		local mapped = SkyBands.list(config, pads)
		t.expect(mapped[2].pad == pads[2] and mapped[2].feet > 0, "zone 2 on its landing")
		for n = 1, 8 do -- on each landing, that zone; a climb up its cliffs doesn't change it
			local p = pads[n]
			t.expect(SkyBands.near(mapped, p, nil) == n, `landing {n}`)
			t.expect(SkyBands.near(mapped, p + roblox.Vector3.new(0, 60, 0), n) == n, `up {n}`)
		end
		local cliffs, peak = pads[2], pads[3]
		local mid = cliffs:Lerp(peak, 0.5)
		local past = cliffs:Lerp(peak, 0.6)
		t.expect(SkyBands.near(mapped, mid, 2) == 2, "halfway across the bridge: still the cliffs")
		t.expect(SkyBands.near(mapped, past, 2) == 3, "well across: the peak")
		local up = roblox.Vector3.new(0, Space.BASE_Y + 50, 0)
		t.expect(mapped[SkyBands.near(mapped, up, 8)].space, "space still goes by height")
	end)
end
