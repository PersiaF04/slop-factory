-- Boot harness, part 1 (#1756): a template's place is built from its default.project.json and
-- every simulator client module loads in it with Roblox's globals, so a module that errors at
-- require time (a bad instance path, a missing global) fails here, not in a Studio playtest.
local Loader = require("./boot/Loader")

local FIXTURE = "tests/fixtures/boot/default.project.json"

return function(t)
	t.test("the fixture place: script kinds, requires, WaitForChild never hangs", function()
		local boot = Loader.new(FIXTURE)
		local client = boot.game:GetService("StarterPlayer").StarterPlayerScripts.Client
		t.expect(client.ClassName == "LocalScript", "a .client.luau file is a LocalScript")
		boot.load(client)()
		local lib = boot.require(boot.game:GetService("ReplicatedStorage").Lib)
		t.expect(lib.log[1] == "leaf 3 in Lib", `logged {lib.log[1]}`)
		local storage = boot.game:GetService("ReplicatedStorage")
		t.expect(storage:WaitForChild("Nope", 5) == nil, "WaitForChild times out to nil")
		local ok, err = pcall(storage.WaitForChild, storage, "Nope")
		t.expect(not ok and string.find(tostring(err), "infinite yield", 1, true) ~= nil)
	end)

	t.test("every simulator client module loads in the built place", function()
		local boot = Loader.new("templates/simulator/default.project.json")
		local client = boot.game:GetService("StarterPlayer").StarterPlayerScripts.SimulatorClient
		local loaded, failed = 0, {}
		for _, inst in client:GetDescendants() do
			if inst:IsA("ModuleScript") then
				local ok, err = pcall(boot.require, inst)
				loaded += 1
				if not ok then
					table.insert(failed, `{inst:GetFullName()}: {err}`)
				end
			end
		end
		t.expect(loaded > 200, `loaded {loaded} modules`)
		t.expect(#failed == 0, table.concat(failed, "\n"))
	end)
end
