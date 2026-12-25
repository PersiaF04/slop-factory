-- Every template server logs only documented custom events: Analytics.custom asserts on any
-- other name, which errors the remote handler part-way (a fighter raid once never respawned).
local fs = require("@lune/fs")
local Analytics = require("../packages/framework/src/Analytics")

return function(t)
	for _, template in fs.readDir("templates") do
		local dir = `templates/{template}/src/server`
		if fs.isDir(dir) then
			t.test(`{template}: the server logs only documented custom events`, function()
				for _, file in fs.readDir(dir) do
					local source = fs.readFile(`{dir}/{file}`)
					for name in string.gmatch(source, "analytics%.custom%([%w%.]+, ([^,%)]+)") do
						local quoted = string.match(name, '^"(%w+)"$')
						t.expect(
							quoted and table.find(Analytics.CUSTOM, quoted),
							`{file}: {name} is not a literal name in Analytics.CUSTOM`
						)
					end
				end
			end)
		end
	end
end
