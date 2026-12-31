-- .github/workflows/assets.yml (#1568): `factory assets` with CI's Open Cloud key, run by hand
-- only, its ids pushed to a branch it opens a PR from. The keys reach the job through env alone.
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

	t.test("uploads with the Open Cloud, ElevenLabs and group secrets, then regenerates", function()
		local _, keys = string.gsub(workflow, "secrets%.", "")
		t.expect(keys == 3, `three secrets ({keys})`)
		-- The owning group comes from a secret: the games API says 0 for a private game.
		local group = "ROBLOX_CREATOR_GROUP_ID: ${{ secrets.ROBLOX_CREATOR_GROUP_ID }}"
		t.expect(string.find(workflow, group, 1, true) ~= nil, "group secret")
		t.expect(
			string.find(
				workflow,
				"ROBLOX_OPEN_CLOUD_KEY: ${{ secrets.ROBLOX_OPEN_CLOUD_KEY }}",
				1,
				true
			) ~= nil
		)
		-- The planned SFX (the Mega-Wurm roar, #1164) are generated in CI, then uploaded.
		t.expect(
			string.find(workflow, "ELEVENLABS_API_KEY: ${{ secrets.ELEVENLABS_API_KEY }}", 1, true)
				~= nil,
			"SFX generation key"
		)
		local assets = string.find(workflow, "lune run tools/factory assets", 1, true)
		local new = string.find(workflow, "lune run tools/factory new", 1, true)
		t.expect(assets ~= nil and new ~= nil and assets < new)
	end)

	t.test("opens the ids PR with the job token, keeping the branch if it can't", function()
		t.expect(string.find(workflow, "pull-requests: write", 1, true) ~= nil)
		t.expect(string.find(workflow, "GH_TOKEN: ${{ github.token }}", 1, true) ~= nil)
		local push = string.find(workflow, 'git push origin "$branch"', 1, true)
		local pr = string.find(workflow, 'if url="$(gh pr create', 1, true)
		t.expect(push and pr and push < pr, "the PR opens after the push, as an if")
	end)

	t.test("runs from the default branch only, before checkout", function()
		local guard =
			string.find(workflow, '[ "$GITHUB_REF" = "refs/heads/$DEFAULT_BRANCH" ]', 1, true)
		local checkout = string.find(workflow, "actions/checkout", 1, true)
		t.expect(guard and checkout and guard < checkout, "exact full-ref guard step first")
	end)

	t.test("no run script splices a ${{ }} value into bash", function()
		local steps = string.match(workflow, "\n    steps:\n(.*)$") or ""
		for script in string.gmatch(steps .. "\n      -", "run: |\n(.-)\n      %-") do
			for spliced in string.gmatch(script, "%${{[^}]*}}") do
				t.expect(spliced == "${{ github.run_id }}", spliced)
			end
		end
	end)
end
