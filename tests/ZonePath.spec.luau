-- Where the endless sky's zones float (#1756): every generated island to ZoneGen.MAX keeps its
-- gap from the others and from the hand-made map's islands (its ZoneSpawn pads and the space
-- ring), its islets keep clear, and the path widens, rises and turns at every zone.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Config = require("../games/kite-rush/Config")
local Space = require("../templates/simulator/src/shared/Space")
local ZoneGen = require("../templates/simulator/src/shared/ZoneGen")
local ZonePath = require("../templates/simulator/src/shared/ZonePath")

local function finite(n: number): boolean
	return n == n and n > -math.huge and n < math.huge
end

return function(t)
	local first, last, zones = #Config.zones + 1, ZoneGen.MAX, {}
	for n = first, last do
		zones[n] = ZoneGen.zone(Config, n)
	end

	t.test("zonepath: islands keep their gap from each other and the hand-made map", function()
		local map = roblox.deserializeModel(fs.readFile("games/kite-rush/map/KiteRushMap.rbxm"))
		local made = {}
		for _, d in map[1]:GetDescendants() do
			if d:IsA("BasePart") and d:HasTag("ZoneSpawn") then
				table.insert(made, d.CFrame.Position)
			end
		end
		local a = Config.world.arcade -- the space ring is built in the shifted arcade
		for _, island in Space.islands(Config) do
			table.insert(made, roblox.Vector3.new(island.x + a.x, island.y + a.y, island.z + a.z))
		end
		t.expect(#made == #Config.zones - 1, `{#made} hand-made islands`)
		local gap, grid = ZonePath.GAP, {}
		for n = first, last do
			local z = zones[n]
			t.expect(finite(z.x) and finite(z.y) and finite(z.z), `zone {n} is somewhere`)
			for _, p in made do
				local d = (roblox.Vector3.new(z.x, z.y, z.z) - p).Magnitude
				t.expect(d >= gap, `zone {n} is {d} from a hand-made island`)
			end
			local gx, gz = z.x // gap, z.z // gap
			for dx = -1, 1 do
				for dz = -1, 1 do
					for _, o in grid[`{gx + dx},{gz + dz}`] or {} do
						local d = math.sqrt((o.x - z.x) ^ 2 + (o.z - z.z) ^ 2)
						t.expect(d >= gap, `zones {o.n} and {n} are {d} apart`)
					end
				end
			end
			grid[`{gx},{gz}`] = grid[`{gx},{gz}`] or {}
			table.insert(grid[`{gx},{gz}`], z)
			t.expect(#z.waystations == (if z.landmark then 2 else 1), `zone {n}'s islets`)
			for _, w in z.waystations do
				for _, o in { z, zones[n - 1] or z } do
					local d = math.sqrt((o.x - w.x) ^ 2 + (o.z - w.z) ^ 2)
					t.expect(d >= ZonePath.ISLET, `zone {n}'s islet is {d} from an island`)
				end
			end
		end
	end)

	t.test("zonepath: the path widens, rises and turns: never a ring or a straight line", function()
		local function r(n: number): number
			return math.sqrt(zones[n].x ^ 2 + zones[n].z ^ 2)
		end
		t.expect(r(first) < r(100) and r(100) < r(1000) and r(1000) < r(last), "widens")
		t.expect(zones[first].y > Space.BASE_Y + 1800 and zones[last].y > zones[first].y, "rises")
		local function turn(n: number): number -- |sin| of the bend at zone n - 1
			local a, b, c = zones[n - 2], zones[n - 1], zones[n]
			local cross = (b.x - a.x) * (c.z - b.z) - (b.z - a.z) * (c.x - b.x)
			local len = math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2)
				* math.sqrt((c.x - b.x) ^ 2 + (c.z - b.z) ^ 2)
			return math.abs(cross) / len
		end
		for n = first + 3, last do -- no four zones in a row on one line
			t.expect(math.max(turn(n), turn(n - 1)) > 0.1, `zones {n - 3}..{n} run straight`)
		end
	end)
end
