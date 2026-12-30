-- Boot harness, part 5 (#1756): every template's init.client.luau runs its whole mount path
-- (the real env and env.theme, every View, Mount and ui/* it builds) against the remotes its
-- server made, on a phone, a desktop and a console, with no error in any thread and a HUD
-- in PlayerGui. The theme mix-ups #2160 fixed crashed exactly this path.
local fs = require("@lune/fs")
local Boot = require("./boot/Boot")
local Client = require("./boot/Client")

local DEVICES = { phone = Client.PHONE, desktop = Client.DESKTOP, console = Client.CONSOLE }

return function(t)
	for _, name in fs.readDir("templates") do
		local project = `templates/{name}/default.project.json`
		if fs.isFile(project) then
			for device, facts in DEVICES do
				t.test(`{name}: the client boots on a {device} and builds its HUD`, function()
					local loader, scheduler = Boot.client(project, facts)
					t.expect(coroutine.status(scheduler.boot) == "dead", "the boot thread finished")
					t.expect(#scheduler.errors == 0, table.concat(scheduler.errors, "\n\n"))
					local players = loader.game:GetService("Players")
					local gui = players.LocalPlayer:FindFirstChildWhichIsA("PlayerGui")
					t.expect(
						gui:FindFirstChildWhichIsA("ScreenGui") ~= nil,
						"a ScreenGui in PlayerGui"
					)
				end)
			end
		end
	end
end
