-- No bare cross-container requires: client/, server/ and shared/ live in different Roblox
-- containers (PlayerScripts.Client, ServerScriptService, ReplicatedStorage.Simulator), so a
-- string require like require("../../shared/MinigameList") resolves in Lune but errors in game
-- ("could not resolve child component"). A module either takes the shared table as a dep, or
-- uses the guarded form: `if game then require(<Roblox path>) else require("../shared/X")`.
-- Found live on #1801 (AtlasLevelCard); this check stops the next one in CI.
local fs = require("@lune/fs")

local ROOT = "templates/simulator/src"
local AREAS = { "client", "server", "shared" }

local function walk(dir: string, out: { string })
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			walk(path, out)
		elseif string.sub(name, -5) == ".luau" then
			table.insert(out, path)
		end
	end
end

-- The bare cross-container requires in `source` (the guarded `else require(...)` is fine).
local function bare(source: string, area: string): { string }
	local found = {}
	local n = 0
	for line in string.gmatch(source .. "\n", "(.-)\n") do
		n += 1
		for target in string.gmatch(line, 'require%("[%./]*/(%a+)/') do
			local crosses = target ~= area and table.find(AREAS, target) ~= nil
			local guarded = string.match(line, "^%s*else%s+require%(")
				or string.find(line, "if game then", 1, true)
			if crosses and not guarded then
				table.insert(found, `{n}: {string.gsub(line, "^%s+", "")}`)
			end
		end
	end
	return found
end

return function(t)
	t.test("client, server and shared never string-require across containers bare", function()
		local bad = {}
		for _, area in AREAS do
			local files = {}
			walk(`{ROOT}/{area}`, files)
			for _, path in files do
				for _, hit in bare(fs.readFile(path), area) do
					table.insert(bad, `{path}:{hit}`)
				end
			end
		end
		t.expect(
			#bad == 0,
			"bare cross-container require (take it as a dep or guard it):\n"
				.. table.concat(bad, "\n")
		)
	end)

	t.test("the rule flags a bare require and passes the guarded form", function()
		t.expect(
			#bare('local L = require("../../shared/MinigameList")', "client") == 1,
			"bare flagged"
		)
		t.expect(#bare('\telse require("../shared/Defence")', "server") == 0, "guarded passes")
		t.expect(#bare('local M = require("./Motion")', "client") == 0, "same container passes")
		t.expect(#bare('local S = require("../ui/Slots")', "client") == 0, "inside client passes")
	end)
end
