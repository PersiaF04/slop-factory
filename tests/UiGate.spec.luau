-- The compulsion UI kit's quality gate (#295 part 22). A template's #295 lift adds it to
-- ADOPTED as it mounts the kit; from then on the gate keeps its client honest:
-- the goal rail, reward layer and session hooks all mounted, 44 pt touch targets, the
-- core action bound so it is one tap from any screen, and an engine shot spec at
-- phone, tablet and console sizes.
local fs = require("@lune/fs")
local UiKit = require("./device/UiKit")

local ADOPTED: { string } = {}

local function playable(): { string }
	local out = {}
	for _, name in fs.readDir("templates") do
		if
			fs.isFile(`templates/{name}/src/client/init.client.luau`)
			and fs.isFile(`templates/{name}/src/server/init.server.luau`)
		then
			table.insert(out, name)
		end
	end
	return out
end

return function(t)
	t.test("ADOPTED lists only playable templates", function()
		for _, name in ADOPTED do
			t.expect(table.find(playable(), name), `{name} is not a playable template`)
		end
	end)

	for _, name in ADOPTED do
		local client = fs.readFile(`templates/{name}/src/client/init.client.luau`)
		t.test(`{name} mounts the goal rail, reward layer and session hooks`, function()
			local missing = UiKit.missingMounts(client)
			t.expect(#missing == 0, `{name} lacks {table.concat(missing, ", ")}`)
		end)
		t.test(`{name} keeps 44 pt touch targets`, function()
			for _, f in UiKit.deviceFindings(client) do
				t.expect(f.rule ~= "min-touch", `{name}:{f.line} {f.message}`)
			end
		end)
		t.test(`{name} keeps the core action one tap from any screen`, function()
			t.expect(not UiKit.coreActionMissing(client), `{name} never binds a core action`)
		end)
		t.test(`{name} carries a shot spec at phone, tablet and console sizes`, function()
			t.expect(fs.isFile(UiKit.shotSpec(name)), `{name} lacks {UiKit.shotSpec(name)}`)
		end)
	end
end
