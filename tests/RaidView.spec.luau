-- The Patchwork raid HUD's mount (#1189): init only requires it inside the RaidSync gate, the
-- card's OK closes it, and both cards draw as front overlays in their own slots.
local fs = require("@lune/fs")
local Slots = require("../templates/simulator/src/shared/Slots")

return function(t)
	t.test("init mounts RaidView inside the RaidSync gate; OK closes the card", function()
		local init = fs.readFile("templates/simulator/src/client/init.client.luau")
		local gate = init:find('local raidSync = remotes:FindFirstChild("RaidSync")', 1, true)
		local mount = init:find("require(script.RaidView).mount(env, raidSync", 1, true)
		t.expect(gate and mount and mount > gate, "mounted under the gate")
		local view = fs.readFile("templates/simulator/src/client/RaidView.luau")
		t.expect(view:find("card.ok.Activated:Connect(card.hide)", 1, true) ~= nil)
	end)

	t.test("the boss card and the end card are front overlays", function()
		for _, name in { "raidBoss", "raidCard" } do
			local s = (Slots :: any)[name]
			t.expect(s and s.overlay and s.group == "front", name)
		end
	end)
end
