-- Golden files: every committed game must equal a fresh generation from its spec.
-- After changing the generator or a spec, run `lune run tools/factory new <template> <spec>`.
local fs = require("@lune/fs")
local Generate = require("../tools/factory/generate")
local Spec = require("../tools/factory/spec")

return function(t)
	for _, slug in fs.readDir("games") do
		local folder = `games/{slug}`
		local specPath = `{folder}/spec.yaml`
		if fs.isFile(specPath) then
			t.test(`{slug} matches its spec`, function()
				local text = fs.readFile(specPath)
				local template = string.match(text, "\ntemplate:%s*([%w_]+)")
				local spec, errors = Spec.parse(text, template)
				t.expect(spec, table.concat(errors, "\n"))
				for name, content in Generate.files(template, spec, specPath) do
					t.expect(
						fs.isFile(`{folder}/{name}`) and fs.readFile(`{folder}/{name}`) == content,
						`{folder}/{name} is stale`
					)
				end
			end)
		end
	end
end
