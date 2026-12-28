local fs = require("@lune/fs")
local Placement = require("./device/Placement")
local root = "templates/simulator/src/client"
local offset = 0
local function walk(dir)
	for _, file in fs.readDir(dir) do
		local path = `{dir}/{file}`
		if fs.isDir(path) then
			walk(path)
		else
			local src = fs.readFile(path)
			local lines = select(2, string.gsub(src, "\n", "\n")) + 1
			for _, f in Placement.check(src) do
				print(`{path}: {f}`)
			end
			offset += lines
		end
	end
end
walk(root)
