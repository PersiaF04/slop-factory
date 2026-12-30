-- Boot harness, part 4 (#1756): every template's init.server.luau boots in its built place and
-- a player joins, as a Studio playtest without API access runs it, with no error in any thread.
local fs = require("@lune/fs")
local Boot = require("./boot/Boot")

return function(t)
	for _, name in fs.readDir("templates") do
		local project = `templates/{name}/default.project.json`
		if fs.isFile(project) then
			t.test(`{name}: the server boots and a player joins without an error`, function()
				local _, scheduler = Boot.server(project)
				t.expect(coroutine.status(scheduler.boot) == "dead", "the boot thread finished")
				t.expect(#scheduler.errors == 0, table.concat(scheduler.errors, "\n\n"))
			end)
		end
	end
end
