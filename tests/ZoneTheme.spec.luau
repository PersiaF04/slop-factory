-- ZoneTheme (#1214): each zone family gets its own HUD hue, every derived surface keeps its
-- text colour and AA contrast, and so does every step of a cross-fade between two zones.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Theme = require("../templates/simulator/src/shared/Theme")
local ZoneTheme = require("../templates/simulator/src/shared/ZoneTheme")

local function rgb(hex: string): (number, number, number)
	return tonumber(hex:sub(2, 3), 16) :: number,
		tonumber(hex:sub(4, 5), 16) :: number,
		tonumber(hex:sub(6, 7), 16) :: number
end

return function(t)
	local config = luau.load(fs.readFile("games/kite-rush/Config.luau"))()
	local ids = {}
	for _, zone in config.zones do
		table.insert(ids, zone.id)
	end

	t.test("meadow greens, cliff blues, storm purples, space indigo", function()
		local r, g, b = rgb(ZoneTheme.hue(config, "meadow"))
		t.expect(g > r and g > b, "the meadow is green")
		r, g, b = rgb(ZoneTheme.hue(config, "cliffs"))
		t.expect(b > g and g > r, "the cliffs are blue")
		r, g, b = rgb(ZoneTheme.hue(config, "peak"))
		t.expect(b > r and r > g, "storm peak is purple")
		for _, zone in config.zones do
			if zone.space then
				r, g, b = rgb(ZoneTheme.hue(config, zone.id))
				t.expect(b > r and r >= g and b > 2 * g, `{zone.id} is indigo`)
			end
		end
		t.expect(
			ZoneTheme.hue(config, nil) == ZoneTheme.hue(config, "meadow"),
			"the hub is the meadow"
		)
		t.expect(
			ZoneTheme.hue(config, "nowhere") == ZoneTheme.hue(config, "meadow"),
			"unknown is too"
		)
	end)

	t.test("every zone's hue is its own", function()
		local seen = {}
		for _, id in ids do
			local hue = ZoneTheme.hue(config, id)
			t.expect(not seen[hue], `{id} repeats {seen[hue]}'s hue`)
			seen[hue] = id
		end
	end)

	t.test("text keeps its colour and AA contrast on every zone's tokens", function()
		for _, id in ids do
			local k = ZoneTheme.tokens(config, id)
			t.expect(Theme.textOn(k, "skyDeep") == k.chalk, `{id}: chalk on skyDeep`)
			t.expect(Theme.textOn(k, "sky") == k.ink, `{id}: ink on sky`)
			t.expect(Theme.contrast(k.chalk, k.skyDeep) >= Theme.TEXT_CONTRAST, `{id}: skyDeep AA`)
			t.expect(Theme.contrast(k.ink, k.sky) >= Theme.TEXT_CONTRAST, `{id}: sky AA`)
			t.expect(k.accent == Theme.base.accent and k.buy == Theme.base.buy, "actions stay put")
		end
	end)

	t.test("a cross-fade between any two zones never drops below AA", function()
		for _, a in ids do
			for _, b in ids do
				local ka, kb = ZoneTheme.tokens(config, a), ZoneTheme.tokens(config, b)
				for f = 0, 1, 0.25 do
					local deep, sky =
						Theme.mix(ka.skyDeep, kb.skyDeep, f), Theme.mix(ka.sky, kb.sky, f)
					t.expect(Theme.contrast(ka.chalk, deep) >= Theme.TEXT_CONTRAST, `{a}->{b} deep`)
					t.expect(Theme.contrast(ka.ink, sky) >= Theme.TEXT_CONTRAST, `{a}->{b} sky`)
				end
			end
		end
	end)

	t.test("legible pushes a mid-tone until the text reads", function()
		local hex = Theme.legible("#888888", "#ffffff")
		t.expect(Theme.contrast(hex, "#ffffff") >= Theme.TEXT_CONTRAST, "darkened for chalk")
		t.expect(Theme.legible("#101010", "#ffffff") == "#101010", "already legible is kept")
	end)
end
