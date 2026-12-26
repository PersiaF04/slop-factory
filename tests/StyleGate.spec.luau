-- Style gate (#208, #345): every template takes its look from the style pack at the spec's
-- audience tier, and its sample config names both fields. It walks `templates/`, so a new
-- template cannot skip it.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")
local Generate = require("../tools/factory/generate")
local Spec = require("../tools/factory/spec")
local Style = require("../packages/framework/src/Style")

local function sorted(dir: string): { string }
	local names = fs.readDir(dir)
	table.sort(names)
	return names
end

return function(t)
	for _, template in sorted("templates") do
		t.test(
			`{template}: the client applies Style.forAudience and the sample names it`,
			function()
				local client = fs.readFile(`templates/{template}/src/client/init.client.luau`)
				-- Raw style wiring, or the #778 Theme+Ui path (Ui.ink does font and outline).
				local styled = string.find(client, "(Enum.Font :: any)[style.font]", 1, true) ~= nil
					and string.find(
							client,
							"style.outline, Enum.ApplyStrokeMode.Border",
							1,
							true
						)
						~= nil
				local themed = string.find(client, "Theme.fromSpec", 1, true) ~= nil
					and string.find(client, "Ui.ink(env", 1, true) ~= nil
				t.expect(
					string.find(client, "Style.forAudience(Config.style, Config.audience)", 1, true)
						and (styled or themed),
					`{template} client lacks the style/theme wiring`
				)
				local config = require(`../templates/{template}/src/shared/Config`)
				t.expect(type(config.style) == "string" and type(config.audience) == "string")
			end
		)
	end

	-- Every golden game, generated again with `style: anime`, reaches the anime preset.
	for _, slug in sorted("games") do
		local path = `games/{slug}/spec.yaml`
		if fs.isFile(path) then
			t.test(`{slug}: an anime spec reaches Config as the anime preset`, function()
				local spec = serde.decode("yaml", fs.readFile(path))
				spec.style, spec.audience = "anime", "teen"
				local parsed, errors = Spec.parse(serde.encode("yaml", spec), spec.template)
				t.expect(parsed, table.concat(errors or {}, "; "))
				local source = Generate.files(spec.template, parsed, path)["Config.luau"]
				local config = luau.load(source)()
				local preset = Style.forAudience(config.style, config.audience)
				t.expect(preset == Style.PRESETS.anime and preset.font ~= Style.get().font)
			end)
		end
	end
end
