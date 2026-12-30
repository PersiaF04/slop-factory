-- The zone gates' wiring (#1193): the simulator client mounts GateMount inside a scoped block
-- (no new top-level locals), its env.rbx carries every global GateCard and GateMount read
-- (#1425), the cards follow the balance, Rebirths and every Zone_ attribute, and the server's
-- GateUsed is a schema-checked funnel step with documented event names.
local fs = require("@lune/fs")

local function has(text: string, needle: string): boolean
	return string.find(text, needle, 1, true) ~= nil
end

return function(t)
	local client = fs.readFile("templates/simulator/src/client/init.client.luau")
	t.test("the client's env.rbx carries every global GateCard and GateMount read", function()
		local block = client:match("\nlocal env = {\n\trbx = (%b{})")
		t.expect(block ~= nil, "found the client's env.rbx table")
		for _, file in { "GateCard", "GateMount" } do
			local src = fs.readFile(`templates/simulator/src/client/ui/{file}.luau`)
			for name in src:gmatch("rbx%.(%w+)") do
				t.expect(block:find(`\n%s*{name} = `) ~= nil, `env.rbx is missing {name}`)
			end
		end
	end)

	t.test("the client mounts the gates, scoped, and redraws them on every input", function()
		t.expect(has(client, "\tlocal gates = require(script.ui.GateMount).mount(env, {"), "scoped")
		t.expect(has(client, 'GetAttributeChangedSignal("Rebirths"):Connect(gates.refresh)'))
		t.expect(has(client, "GetAttributeChangedSignal(`Zone_{zone.id}`):Connect(gates.refresh)"))
		t.expect(has(client, "WaitForChild(Config.train.currency).Changed:Connect(gates.refresh)"))
	end)

	t.test("GateUsed is a schema-checked funnel step with documented names", function()
		-- ZonesServer (#1756): the remote and its schema moved with the zone intents.
		local server = fs.readFile("templates/simulator/src/server/ZonesServer.luau")
		t.expect(has(server, '\t\t"GateUsed",\n\t\t{ "enum(unlock|travel)", '), "schema-checked")
		local docs = fs.readFile("docs/analytics.md")
		t.expect(has(docs, "`ZoneGateUnlock`") and has(docs, "`ZoneGateTravel`"), "documented")
	end)
end
