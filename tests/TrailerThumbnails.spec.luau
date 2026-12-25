local Thumbnails = require("../tools/trailer/thumbnails")
local fs = require("@lune/fs")

return function(t)
	local spec = { name = "Lantern Climb", theme = { primary = "#845ef7", accent = "#ffa94d" } }

	t.test("plans one thumbnail per fixture capture, each with only the exact title", function()
		local thumbs = Thumbnails.plan(spec, fs.readDir("tests/fixtures/captures"))
		t.expect(#thumbs == 4, `{#thumbs} thumbnails`)
		for i, thumb in thumbs do
			t.expect(thumb.file == `thumb-{i}.png` and thumb.capture == `capture-{i}.png`)
			t.expect(thumb.title == "Lantern Climb" and thumb.colors.accent == "#ffa94d")
		end
	end)

	t.test("keeps at most five and ignores files that are not images", function()
		local names = { "notes.txt", "a.PNG", "b.jpg", "c.jpeg", "d.png", "e.png", "f.png" }
		local thumbs = Thumbnails.plan(spec, names)
		t.expect(#thumbs == 5 and thumbs[1].capture == "a.PNG" and thumbs[5].capture == "e.png")
	end)

	t.test("refuses to pad with made-up art when there are under three captures", function()
		local ok, err = pcall(Thumbnails.plan, spec, { "a.png", "b.png", "readme.md" })
		t.expect(
			not ok and string.find(tostring(err), "at least 3 gameplay captures, found 2", 1, true)
		)
	end)

	t.test("the still is registered under the name the script uses", function()
		local package =
			require("@lune/serde").decode("json", fs.readFile("tools/trailer/package.json"))
		t.expect(string.find(package.scripts.still, "src/index.ts Thumbnail", 1, true))
		t.expect(string.find(fs.readFile("tools/trailer/src/Root.tsx"), 'id="Thumbnail"', 1, true))
	end)
end
