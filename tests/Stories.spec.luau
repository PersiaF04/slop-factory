-- Flipbook stories (#588): every engagement kit module ships a story rendering
-- the four demo states, and no template or game place carries one.
local fs = require("@lune/fs")

local UiKit = require("./device/UiKit")

local DIR = "packages/framework/stories"
local MODULES = table.clone(UiKit.MODULES)
for _, name in { "StreakPanel", "LeaderboardPanel", "Cues" } do
	table.insert(MODULES, name)
end
local STATES = { "empty", "nearly done", "complete", "reduced motion" }

return function(t)
	t.test("every kit module has a story rendering the four states", function()
		for _, name in MODULES do
			local path = `{DIR}/{name}.story.luau`
			t.expect(fs.isFile(path), `{name} has no story`)
			if not fs.isFile(path) then
				continue
			end
			local source = fs.readFile(path)
			t.expect(
				string.find(source, "story = function", 1, true) ~= nil,
				`{name} exports no story`
			)
			for _, state in STATES do
				t.expect(
					string.find(source, state, 1, true) ~= nil,
					`{name} misses the "{state}" state`
				)
			end
		end
	end)

	t.test("no template or game place carries a story", function()
		for _, root in { "templates", "games" } do
			for _, dir in fs.readDir(root) do
				local project = `{root}/{dir}/default.project.json`
				if fs.isFile(project) then
					t.expect(
						string.find(fs.readFile(project), "stories", 1, true) == nil,
						`{dir} carries stories`
					)
				end
			end
		end
	end)
end
