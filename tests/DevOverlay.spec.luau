-- DevOverlay (#587): the DEV gate, the per-minute rate, and a static check that the live build
-- never requires Iris: only DevOverlay touches it, inside mount(), and no golden game maps it.
local fs = require("@lune/fs")
local DevOverlay = require("../packages/framework/src/DevOverlay")

local function files(dir: string, out: { string }): { string }
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			files(path, out)
		elseif string.match(name, "%.luau$") or name == "default.project.json" then
			table.insert(out, path)
		end
	end
	return out
end

return function(t)
	t.test("the overlay shows in Studio and the DEV place, never in a live place", function()
		t.expect(DevOverlay.enabled(111, 222, true), "Studio")
		t.expect(DevOverlay.enabled(222, 222, false), "DEV place")
		t.expect(not DevOverlay.enabled(111, 222, false), "live place")
		t.expect(not DevOverlay.enabled(111, nil, false), "no DEV id yet: live")
	end)

	t.test("rate is the gain per minute over the last minute, sampled once a second", function()
		local rate = DevOverlay.rate()
		t.expect(DevOverlay.sample(rate, 0, 100) == 0, "one sample has no rate")
		t.expect(
			DevOverlay.sample(rate, 0.5, 105) == 600,
			"between samples the latest value counts"
		)
		t.expect(#rate.samples == 1, "no second sample within a second")
		t.expect(DevOverlay.sample(rate, 30, 400) == 600)
		t.expect(DevOverlay.sample(rate, 90, 400) == 0, "a minute of nothing drops to zero")
		t.expect(DevOverlay.sample(rate, 100, 0) == 0, "spending is never a negative rate")
	end)

	t.test("mount draws nothing without the gate or the vendored Iris", function()
		t.expect(not DevOverlay.mount(false, {} :: any, "x", function()
			return {}
		end))
		t.expect(not DevOverlay.mount(true, nil, "x", function()
			return {}
		end))
	end)

	t.test("the live build never requires Iris", function()
		local source = fs.readFile("packages/framework/src/DevOverlay.luau")
		local top =
			string.sub(source, 1, (string.find(source, "function DevOverlay.mount", 1, true)))
		top = string.gsub(top, "%-%-[^\n]*", "") -- comments may say "require"
		t.expect(not string.find(top, "require", 1, true), "Iris is required only inside mount()")
		for _, root in { "packages", "templates", "tools" } do
			for _, path in files(root, {}) do
				local code = fs.readFile(path)
				if not string.find(path, "DevOverlay.luau$") and string.find(path, "%.luau$") then
					t.expect(not string.find(code, "require%([^)]*Iris"), `{path} requires Iris`)
				end
			end
		end
		for _, path in files("games", {}) do
			local code = fs.readFile(path)
			t.expect(not string.find(code, "Iris", 1, true), `{path} ships Iris to a live game`)
		end
	end)
end
