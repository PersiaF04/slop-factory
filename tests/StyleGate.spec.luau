-- Style gate (#208): templates that accept `style: anime` must take their look from the style
-- pack at the spec's audience tier, and their sample config names both fields.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")
local Generate = require("../tools/factory/generate")
local Spec = require("../tools/factory/spec")
local Style = require("../packages/framework/src/Style")

local ANIME_READY =
	{ "defense", "fighter", "rng", "rpg", "simulator", "tycoon", "obby", "collector", "grow" }

-- Golden games of the templates wired in #343 and #344, generated again with `style: anime`.
local ANIME_FIXTURES = {
	simulator = "games/kite-rush/spec.yaml",
	tycoon = "games/moss-mill/spec.yaml",
	obby = "games/lantern-climb/spec.yaml",
	collector = "games/goofball-heist/spec.yaml",
	grow = "games/moonpetal-patch/spec.yaml",
}

return function(t)
	for _, template in ANIME_READY do
		t.test(
			`{template}: the client reads Style.forAudience and the sample names its style`,
			function()
				local client = fs.readFile(`templates/{template}/src/client/init.client.luau`)
				t.expect(
					string.find(client, "Style.forAudience(Config.style, Config.audience)", 1, true)
				)
				local config = require(`../templates/{template}/src/shared/Config`)
				t.expect(type(config.style) == "string" and type(config.audience) == "string")
			end
		)
	end

	for template, path in ANIME_FIXTURES do
		t.test(`{template}: an anime spec reaches Config and its text uses the preset`, function()
			local client = fs.readFile(`templates/{template}/src/client/init.client.luau`)
			t.expect(string.find(client, "(Enum.Font :: any)[style.font]", 1, true), "font")
			t.expect(string.find(client, "style.outline, Enum.ApplyStrokeMode.Border", 1, true))
			local spec = serde.decode("yaml", fs.readFile(path))
			spec.style, spec.audience = "anime", "teen"
			local parsed, errors = Spec.parse(serde.encode("yaml", spec), template)
			t.expect(parsed, table.concat(errors or {}, "; "))
			local source = Generate.files(template, parsed, path)["Config.luau"]
			local config = luau.load(source)()
			local preset = Style.forAudience(config.style, config.audience)
			t.expect(preset == Style.PRESETS.anime and preset.font ~= Style.get().font)
		end)
	end
end
