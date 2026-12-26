local fs = require("@lune/fs")
local serde = require("@lune/serde")

return function(t)
	local package = serde.decode("json", fs.readFile("tools/trailer/package.json"))

	t.test("trailer dependencies are pinned to exact versions (there is no lockfile)", function()
		for _, group in { package.dependencies, package.devDependencies } do
			for name, version in group do
				t.expect(string.match(version, "^%d+%.%d+%.%d+$"), `{name}@{version} is not exact`)
			end
		end
	end)

	t.test("the composition CI renders is registered under the name the script uses", function()
		t.expect(string.find(package.scripts.render, "src/index.ts Trailer", 1, true))
		local root = fs.readFile("tools/trailer/src/Root.tsx")
		t.expect(
			string.find(root, 'id="Trailer"', 1, true),
			"Root.tsx lacks the Trailer composition"
		)
		-- `lune run tools/skit edit` renders the "In this town" Shorts with this one (#982).
		t.expect(string.find(root, 'id="Skit"', 1, true), "Root.tsx lacks the Skit composition")
	end)
end
