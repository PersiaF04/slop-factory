-- Genre benchmarks (#295 part 4): docs/benchmarks/<genre>.yaml lists the mechanics players
-- expect from a genre. A mechanic is covered when every `uses` name appears in the
-- template's source, or a known gap when it names the #295 lift part that adds it.
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local Benchmarks = {}
Benchmarks.DIR = "docs/benchmarks"

local function source(dir: string): string
	local parts = {}
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			table.insert(parts, source(path))
		elseif string.sub(name, -5) == ".luau" then
			table.insert(parts, fs.readFile(path))
		end
	end
	return table.concat(parts, "\n")
end

function Benchmarks.load(genre: string): any
	return serde.decode("yaml", fs.readFile(`{Benchmarks.DIR}/{genre}.yaml`))
end

-- { covered = { id }, gaps = { id }, missing = { "id: name" } } for one genre's template.
function Benchmarks.coverage(genre: string): any
	local code = source(`templates/{genre}/src`)
	local result = { covered = {}, gaps = {}, missing = {} }
	for _, mechanic in Benchmarks.load(genre).mechanics do
		if mechanic.gap then
			table.insert(result.gaps, mechanic.id)
			continue
		end
		local ok = true
		for _, name in mechanic.uses or {} do
			if not string.find(code, name, 1, true) then
				ok = false
				table.insert(result.missing, `{mechanic.id}: {name}`)
			end
		end
		if ok and mechanic.uses and #mechanic.uses > 0 then
			table.insert(result.covered, mechanic.id)
		end
	end
	return result
end

return Benchmarks
