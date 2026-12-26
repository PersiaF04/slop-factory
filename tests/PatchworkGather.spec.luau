-- The Patchwork Sky finds the map's islands from its tagged landing pads (#981).
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local Patchwork = require("../templates/simulator/src/server/Patchwork")

local function new(class: string, name: string, parent: any): any
	local item = roblox.Instance.new(class)
	item.Name, item.Parent = name, parent
	return item
end

return function(t)
	t.test("a pad finds its island: an ancestor, or the island beside its route", function()
		local world = new("Folder", "Workspace", nil)
		local map = new("Model", "Map", world)
		local zones, bridges = new("Folder", "Zones", map), new("Folder", "Bridges", map)
		local hub, two = new("Model", "1_Hub", zones), new("Model", "2_Cliffs", zones)
		local spawn = new("Part", "Spawn", new("Folder", "Stations", hub))
		local pad = new("Part", "ZoneSpawn", new("Folder", "Route_1_2", bridges))
		t.expect(Patchwork.islandOf(spawn, 1) == hub, "the hub holds its spawns")
		t.expect(Patchwork.islandOf(pad, 2) == two, "a route's pad finds island 2 beside it")
		t.expect(Patchwork.islandOf(pad, 3) == nil, "no island 3: nothing to move")
		t.expect(Patchwork.islandOf(new("Part", "Loose", world), 1) == nil, "outside any map")
	end)
	t.test("the server starts the Patchwork Sky only for a game with an event", function()
		local init = fs.readFile("templates/simulator/src/server/init.server.luau")
		local gate = init:find("if spec.event then\n\trequire(script.Patchwork).start(", 1, true)
		t.expect(gate ~= nil, "gated on the spec's event")
		t.expect(gate < (init:find("require(script.RaidServer)", 1, true) or 0), "before the raid")
	end)
end
