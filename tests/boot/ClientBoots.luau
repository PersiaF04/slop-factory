-- Boot harness, part 5 (#1756): every template's init.client.luau runs its whole mount path
-- (the real env and env.theme, every View, Mount and ui/* it builds) against the remotes its
-- server made, on a phone, a desktop and a console, with no error in any thread and a HUD
-- in PlayerGui. The theme mix-ups #2160 fixed crashed exactly this path. One spec file per
-- device (BootClientPhone/Desktop/Console), so each stays well inside the runner's time cap.
local fs = require("@lune/fs")
local Boot = require("./Boot")
local Client = require("./Client")

local DEVICES = { phone = Client.PHONE, desktop = Client.DESKTOP, console = Client.CONSOLE }

return function(device: string)
	local facts = assert(DEVICES[device], device)
	return function(t)
		for _, name in fs.readDir("templates") do
			local project = `templates/{name}/default.project.json`
			if fs.isFile(project) then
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
					if name == "simulator" and device == "phone" then
						local body, gifts
						for _, inst in gui:GetDescendants() do
							body = if inst.Name == "DailyBody" then inst else body
							gifts = if inst.Name == "GiftTimeline" then inst else gifts
						end
						t.expect(body ~= nil and gifts ~= nil, "the Daily card's gift timeline")
						local pad = gifts and gifts:FindFirstChildOfClass("UIPadding")
						t.expect(
							pad and pad.PaddingRight.Offset >= body.ScrollBarThickness,
							"gift rows clear the scrollbar"
						)
						local tail = gifts and gifts:FindFirstChild("CanvasEnd")
						t.expect(
							tail and tail.LayoutOrder > 12 and tail.Size.Y.Offset >= 8,
							"the canvas end pads the last gift row"
						)
					end
				end)
			end
		end
	end
end
