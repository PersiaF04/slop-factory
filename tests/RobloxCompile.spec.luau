-- Every script the template ships must compile under Luau's limits (200 local registers in one
-- function). Lune specs never load init.client/init.server whole, so an over-full main chunk
-- only failed in Roblox (#1131 hotfix: the HUD never built). Server modules may not reach the
-- shared folder by a relative require either: in Roblox it lives in ReplicatedStorage.
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local ROOTS = { "templates/simulator/src/client", "templates/simulator/src/server" }

return function(t)
	t.test("every template script compiles under Luau's register limit", function()
		for _, root in ROOTS do
			for _, name in fs.readDir(root) do
				if string.sub(name, -5) == ".luau" then
					local path = `{root}/{name}`
					local ok, err = pcall(luau.compile, fs.readFile(path))
					t.expect(ok, `{path}: {err}`)
				end
			end
		end
	end)

	t.test("server scripts never require ../shared by a relative path", function()
		local root = "templates/simulator/src/server"
		for _, name in fs.readDir(root) do
			if string.sub(name, -5) == ".luau" then
				local source = fs.readFile(`{root}/{name}`)
				for line in string.gmatch(source, "[^\n]+") do
					if string.find(line, 'require("../shared/', 1, true) then
						t.expect(
							string.find(line, "else require", 1, true) ~= nil,
							`{name}: {line}`
						)
					end
				end
			end
		end
	end)

	t.test("the server hands World every engine type it uses through rbx", function()
		local world = fs.readFile("templates/simulator/src/server/World.luau")
			.. fs.readFile("templates/simulator/src/server/HubBoardsWorld.luau")
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
		local block = string.match(server, "\nlocal rbx = (%b{})") or ""
		for name in string.gmatch(world, "rbx%.(%u%w*)") do
			t.expect(string.find(block, `{name} = {name}`, 1, true) ~= nil, `rbx.{name}`)
		end
	end)
end
