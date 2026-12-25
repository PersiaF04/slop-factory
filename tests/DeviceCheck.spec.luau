-- Runs the static device rules over every template, so CI fails on a phone-hostile UI,
-- and reports each template's part count against the low-end phone budget.
local fs = require("@lune/fs")
local Rules = require("./device/Rules")

local PART_BUDGET = 1500 -- parts a template may create or declare

local function walk(dir: string, out: { string })
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			walk(path, out)
		elseif string.find(name, "%.luau$") or string.find(name, "%.json$") then
			table.insert(out, path)
		end
	end
	return out
end

return function(t)
	for _, template in fs.readDir("templates") do
		local root = `templates/{template}`
		if not fs.isDir(root) then
			continue
		end
		t.test(`{template} passes the device rules within the part budget`, function()
			local parts, problems = 0, {}
			for _, path in walk(root, {}) do
				local source = fs.readFile(path)
				parts += Rules.parts(source)
				if string.find(path, "%.luau$") then
					for _, f in Rules.check(path, source) do
						table.insert(problems, `{f.path}:{f.line} {f.rule}: {f.message}`)
					end
				end
			end
			print(`device: {template} parts {parts}/{PART_BUDGET}`)
			t.expect(#problems == 0, table.concat(problems, "\n  "))
			t.expect(
				parts <= PART_BUDGET,
				`{template} declares {parts} parts, budget {PART_BUDGET}`
			)
		end)
	end
end
