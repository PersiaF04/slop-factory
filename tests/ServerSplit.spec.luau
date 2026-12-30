-- The init.server.luau split (#1756): cohesive blocks move into <Area>Server modules that
-- expose start(ctx), as RaidServer/DefenceServer/AtlasServer already do. The cap is a
-- ratchet: each split PR lowers it to the new top-level local count, and no PR may raise
-- it — new server code goes in a module (200 locals is Luau's register ceiling).
local fs = require("@lune/fs")

local CAP = 119

return function(t)
	t.test("init.server.luau's top-level locals stay under the register cap", function()
		local count = 0
		for line in
			string.gmatch(fs.readFile("templates/simulator/src/server/init.server.luau"), "[^\n]+")
		do
			count += if string.match(line, "^local ") then 1 else 0
		end
		t.expect(count <= CAP, `init has {count} top-level locals, over the cap of {CAP}`)
	end)

	t.test("moved blocks live in <Area>Server modules exposing start(ctx)", function()
		for _, name in
			{
				"QuestServer",
				"TradeServer",
				"CodeServer",
				"HatchServer",
				"HurricaneServer",
				"ClaimsServer",
				"WorkshopServer",
				"GustServer",
				"ProductsServer",
				"SpawnServer",
				"DressingServer",
				"MachineServer",
				"MetaServer",
				"WorldServer",
				"TrainServer",
				"EconomyServer",
				"JoinServer",
				"ZonesServer",
				"RushServer",
				"BoardsServer",
			}
		do
			t.expect(
				type(require(`../templates/simulator/src/server/{name}`).start) == "function",
				`{name}.start`
			)
		end
	end)
end
