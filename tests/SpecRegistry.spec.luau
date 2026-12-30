-- #2108 shipped RemoteSpam.spec.luau without adding it to SPECS in
-- tests/init.luau, so its tests never ran. The runner's end-of-run check catches
-- that only after every suite has run; this spec makes the contract a test in
-- both directions: every spec file on disk is registered, and every registered
-- spec exists on disk. Engine suite specs (tests/engine/) have their own runner
-- covered by EngineShard.spec, so only top-level tests/*.spec.luau files count.
local fs = require("@lune/fs")

local INIT = "tests/init.luau"

local function specFilesOnDisk(): { [string]: boolean }
	local files = {}
	for _, file in fs.readDir("tests") do
		local stem = file:match("^(.+)%.spec%.luau$")
		if stem then
			files[stem] = true
		end
	end
	return files
end

local function specsRegistered(): { [string]: string }
	-- 'Key = require("./Key.spec")' -> { ["Key"] = "Key" }
	local registered = {}
	for key, stem in fs.readFile(INIT):gmatch('([%w_]+)%s*=%s*require%("%./([%w_]+)%.spec"%)') do
		registered[stem] = key
	end
	return registered
end

return function(t)
	t.test("every spec file on disk is registered in SPECS", function()
		local registered = specsRegistered()
		local missing = {}
		for stem in specFilesOnDisk() do
			if not registered[stem] then
				table.insert(missing, `{stem}.spec.luau`)
			end
		end
		table.sort(missing)
		t.expect(#missing == 0, `not registered in {INIT} SPECS: {table.concat(missing, ", ")}`)
	end)

	t.test("every SPECS entry points at a spec file on disk", function()
		local files = specFilesOnDisk()
		local dangling = {}
		for stem in specsRegistered() do
			if not files[stem] then
				table.insert(dangling, `{stem}.spec`)
			end
		end
		table.sort(dangling)
		t.expect(#dangling == 0, `registered but no such file: {table.concat(dangling, ", ")}`)
	end)

	t.test("each SPECS key matches its spec file name", function()
		local mismatched = {}
		for stem, key in specsRegistered() do
			if key ~= stem then
				table.insert(mismatched, `{key} = require("./{stem}.spec")`)
			end
		end
		table.sort(mismatched)
		t.expect(
			#mismatched == 0,
			`SPECS keys must match file names so the runner's disk check can find them: {table.concat(
				mismatched,
				", "
			)}`
		)
	end)
end
