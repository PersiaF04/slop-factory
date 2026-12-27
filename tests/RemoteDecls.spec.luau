-- Every remote a template's server declares parses with Remote.schema. A bad declaration
-- errors when the server loads, which stops the server script before it makes the remotes,
-- so the client waits forever and no HUD mounts (#1661 shipped `"string"` without bounds).
local fs = require("@lune/fs")
local Remote = require("../packages/framework/src/Remote")

local function sources(dir: string, out: { string })
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			sources(path, out)
		elseif string.find(name, "%.luau$") then
			table.insert(out, path)
		end
	end
	return out
end

return function(t)
	t.test("every server remote declaration parses", function()
		local seen = 0
		for _, template in fs.readDir("templates") do
			local server = `templates/{template}/src/server`
			if not fs.isDir(server) then
				continue
			end
			for _, path in sources(server, {}) do
				local text = fs.readFile(path)
				for name, list in string.gmatch(text, 'remote%(%s*"(%w+)",%s*(%b{})') do
					-- Only lists of plain string literals: a declaration built at run time
					-- (`"enum(" .. ids .. ")"`) is checked where it is built.
					local rest = string.gsub(string.gsub(list, '"[^"]*"', ""), "[%s,{}]", "")
					if rest ~= "" then
						continue
					end
					local decls = {}
					for decl in string.gmatch(list, '"([^"]*)"') do
						table.insert(decls, decl)
					end
					local ok, err = pcall(Remote.schema, decls)
					t.expect(ok, `{path} {name}: {err}`)
					seen += 1
				end
			end
		end
		t.expect(seen > 20, `found {seen} declarations`)
	end)
end
