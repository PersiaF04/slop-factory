-- Player text gate (#150): a template that takes typed text (a TextBox) must filter it on the
-- server through the framework Text module, and no client may show a box's text as-is.
local fs = require("@lune/fs")

local function sources(dir: string, out: { [string]: string }?): { [string]: string }
	local found = out or {}
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			sources(path, found)
		elseif string.sub(name, -5) == ".luau" then
			found[path] = fs.readFile(path)
		end
	end
	return found
end

-- Returns one message per problem in the template rooted at `root`.
local function violations(root: string): { string }
	local problems = {}
	local typed, filtered = false, false
	for path, source in sources(root) do
		typed = typed or string.find(source, '"TextBox"', 1, true) ~= nil
		local server = string.find(path, "/server/", 1, true) ~= nil
		local calls = string.find(source, "%.broadcast%(") or string.find(source, "%.forUser%(")
		if server and calls and string.find(source, "Text)", 1, true) then
			filtered = true
		end
		for line, text in string.split(source, "\n") do
			if string.find(text, "%.Text%s*=%s*[%w_]+%.Text%s*$") then
				table.insert(problems, `{path}:{line} shows typed text unfiltered`)
			end
		end
	end
	if typed and not filtered then
		table.insert(problems, `{root} takes typed text but its server never calls Text`)
	end
	table.sort(problems)
	return problems
end

return function(t)
	for _, template in fs.readDir("templates") do
		t.test(`{template}: player text goes through Text`, function()
			local problems = violations(`templates/{template}/src`)
			t.expect(#problems == 0, table.concat(problems, "; "))
		end)
	end

	t.test("gate catches a deliberate unfiltered example", function()
		local problems = violations("tests/fixtures/textgate/unfiltered/src")
		t.expect(#problems == 2, `got {table.concat(problems, "; ")}`)
		t.expect(string.find(problems[1], "never calls Text", 1, true) ~= nil, problems[1])
		t.expect(string.find(problems[2], "client/init.client.luau:5", 1, true) ~= nil, problems[2])
	end)

	t.test("gate passes a template that filters on the server", function()
		local problems = violations("tests/fixtures/textgate/filtered/src")
		t.expect(#problems == 0, table.concat(problems, "; "))
	end)
end
