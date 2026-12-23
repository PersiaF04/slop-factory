local fs = require("@lune/fs")
local serde = require("@lune/serde")

local MODEL = "docs/architecture/architecture.yaml"

return function(t)
	local model = serde.decode("yaml", fs.readFile(MODEL))
	local ids = {}
	for _, group in { model.people, model.external, model.containers } do
		for _, node in group do
			ids[node.id] = true
		end
	end

	t.test("container paths exist", function()
		for _, container in model.containers do
			t.expect(fs.isDir(container.path), `missing path {container.path}`)
		end
	end)

	t.test("relations point at known nodes", function()
		for _, rel in model.relations do
			t.expect(ids[rel[1]] and ids[rel[2]], `unknown node in {rel[1]} -> {rel[2]}`)
		end
	end)

	t.test("C4 view names every container", function()
		local c4 = fs.readFile("docs/architecture/c4.md")
		for _, container in model.containers do
			t.expect(string.find(c4, `"{container.name}"`, 1, true), `{container.id} not in c4.md`)
		end
	end)
end
