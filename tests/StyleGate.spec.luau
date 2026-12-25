-- Style gate (#208): templates that accept `style: anime` must take their look from the style
-- pack at the spec's audience tier, and their sample config names both fields.
local fs = require("@lune/fs")

local ANIME_READY = { "defense", "fighter", "rng", "rpg" }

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
end
