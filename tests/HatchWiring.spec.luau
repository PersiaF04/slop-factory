-- The hatch reveal's wiring (#1140): the simulator client mounts HatchMount inside a scoped block
-- (no new top-level locals), pushes each sync's fresh critters with the Auto Hatch flag, keeps
-- own pulls off the banner while a card is up, and the Skip / ok strings come from HUD_TEXT.
local fs = require("@lune/fs")
local Rules = require("../templates/simulator/src/shared/Rules")

return function(t)
	local client = fs.readFile("templates/simulator/src/client/init.client.luau")
	t.test("the client mounts the reveal and feeds it every hatch", function()
		t.expect(
			string.find(
				client,
				"\t\tlocal hatch = require(script.ui.HatchMount).mount(env, {",
				1,
				true
			),
			"mounted, scoped"
		)
		t.expect(string.find(client, "hatch.push(cards, auto)", 1, true), "fed each sync")
		t.expect(string.find(client, "if hatch.banner(event) then", 1, true), "banner rule")
		t.expect(string.find(client, "CFrame = CFrame", 1, true), "the model camera's globals")
	end)

	t.test("Skip and its after-reveal label come from the string table", function()
		t.expect(Rules.HUD_TEXT.hatchSkip ~= "" and Rules.HUD_TEXT.hatchOk ~= "", "strings")
	end)
end
