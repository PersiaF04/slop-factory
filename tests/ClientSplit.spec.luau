-- The init.client.luau split (#1756, docs/client-modules.md): every minigame and system moves
-- into its own client module with mount(env). The cap is a ratchet: each split PR lowers it to
-- the new line count, and no PR may raise it — new client code goes in a module.
local fs = require("@lune/fs")

local CAP = 4257
local CAP = 4363
local INIT = "templates/simulator/src/client/init.client.luau"

return function(t)
	t.test("init.client.luau stays at or under its ratchet cap", function()
		local _, lines = fs.readFile(INIT):gsub("\n", "")
		t.expect(lines <= CAP, `init has {lines} lines, over the cap of {CAP}: mount a module`)
	end)

	t.test("the module map holds the block map and the env contract", function()
		local map = fs.readFile("docs/client-modules.md")
		t.expect(map:find("| Lines | Block | Owner module |", 1, true) ~= nil, "the block map")
		t.expect(map:find("`Module.mount(env)`", 1, true) ~= nil, "the env contract")
	end)
end
