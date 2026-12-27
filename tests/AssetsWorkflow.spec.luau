-- .github/workflows/assets.yml (#1568): `factory assets` with CI's Open Cloud key, run by hand
-- only, its ids pushed to a branch for a PR. The key reaches the job through env alone.
local fs = require("@lune/fs")

return function(t)
	local workflow = fs.readFile(".github/workflows/assets.yml")

	t.test("runs only by hand and pushes a branch, never main", function()
		local on = string.match(workflow, "\non:\n(.-)\n%S") or ""
		t.expect(string.find(on, "workflow_dispatch:", 1, true) ~= nil, "workflow_dispatch")
		t.expect(
			not string.find(on, "push:", 1, true) and not string.find(on, "schedule:", 1, true)
		)
		t.expect(string.find(workflow, 'git push origin "$branch"', 1, true) ~= nil)
		t.expect(not string.find(workflow, "push origin main", 1, true))
	end)

	t.test("uploads with the Open Cloud key only, then regenerates the game", function()
		local _, keys = string.gsub(workflow, "secrets%.", "")
		t.expect(keys == 1, `one secret ({keys})`)
		t.expect(
			string.find(
				workflow,
				"ROBLOX_OPEN_CLOUD_KEY: ${{ secrets.ROBLOX_OPEN_CLOUD_KEY }}",
				1,
				true
			) ~= nil
		)
		t.expect(not string.find(workflow, "ELEVENLABS", 1, true), "no SFX generation")
		local assets = string.find(workflow, "lune run tools/factory assets", 1, true)
		local new = string.find(workflow, "lune run tools/factory new", 1, true)
		t.expect(assets ~= nil and new ~= nil and assets < new)
	end)
end
