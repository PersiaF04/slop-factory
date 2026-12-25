-- THIRD_PARTY_NOTICES.md stays true: every package `tools/vendor.sh` vendors has a
-- Dependencies row with the same name and version, every file whose header credits
-- `Adapted from <url>` has an Adapted row (and every Adapted row names a file that
-- exists), and every licence in either table is one the licence rules allow.
local fs = require("@lune/fs")

local ALLOWED = {
	["MIT"] = true,
	["Apache-2.0"] = true,
	["BSD-2-Clause"] = true,
	["BSD-3-Clause"] = true,
	["ISC"] = true,
	["MPL-2.0"] = true,
	Unlicense = true,
}

-- Every Lua file under `dir`, recursively.
local function luaFiles(dir: string, out: { string }): { string }
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			luaFiles(path, out)
		elseif string.match(name, "%.luau?$") then
			table.insert(out, path)
		end
	end
	return out
end

-- The pipe-table rows under a `## heading` section, minus header, `---` separator
-- and the `_none yet_` placeholder, as { { cell, ... }, ... }.
local function sectionRows(notices: string, heading: string): { { string } }
	local rows = {}
	local inSection = false
	for line in string.gmatch(notices, "[^\r\n]+") do
		if string.match(line, "^##%s") then
			inSection = string.match(line, `^##%s+{heading}%s*$`) ~= nil
		elseif inSection and string.match(line, "^%s*|") then
			local row = {}
			for cell in string.gmatch(line, "|([^|]*)") do
				table.insert(row, (string.gsub(cell, "^%s*(.-)%s*$", "%1")))
			end
			if row[#row] == "" then
				table.remove(row)
			end
			local first = row[1] or ""
			if
				first ~= "Name"
				and first ~= "Our file"
				and not string.match(first, "^:?-+:?$")
				and not string.match(first, "^_")
			then
				table.insert(rows, row)
			end
		end
	end
	return rows
end

-- `echo "vendored <Name> <version>"` lines -> { {name=, version=}, ... }.
local function vendored(vendorSh: string): { { name: string, version: string } }
	local out = {}
	for name, version in string.gmatch(vendorSh, 'echo "vendored ([^"\n]+) ([^" \n]+)"') do
		table.insert(out, { name = name, version = version })
	end
	return out
end

-- path -> url for every file whose first ten lines credit `Adapted from <url>`.
local function adaptedMarkers(paths: { string }): { [string]: string }
	local out = {}
	for _, path in paths do
		local lines = string.split(fs.readFile(path), "\n")
		for i = 1, math.min(10, #lines) do
			local url = string.match(lines[i], "[Aa]dapted%s+from%s+(%S+)")
			if url then
				-- "Adapted from owner/repo's Trove, ..." credits owner/repo.
				out[path] = string.gsub(string.gsub(url, "[%.,;:%)]+$", ""), "'s$", "")
				break
			end
		end
	end
	return out
end

-- All violations, as strings. fileExists lets fixtures run without real files.
local function check(
	notices: string,
	vendorSh: string,
	markers: { [string]: string },
	fileExists: (string) -> boolean
): { string }
	local errors = {}
	local deps, adapted = sectionRows(notices, "Dependencies"), sectionRows(notices, "Adapted")
	local byName, byFile = {}, {}

	for _, row in deps do
		byName[row[1]] = row
		if not ALLOWED[row[3] or ""] then
			table.insert(errors, `Dependencies row for {row[1]} has licence {row[3]}`)
		end
	end
	for _, row in adapted do
		-- The Our file cell is `path`, optionally followed by a note: "`path` (trade journal)".
		row[1] = string.match(row[1], "^`([^`]+)`") or row[1]
		-- A file may take ideas from several sources: one row each, "`path` (note)".
		byFile[row[1]] = byFile[row[1]] or {}
		table.insert(byFile[row[1]], row[2] or "")
		if not ALLOWED[row[3] or ""] then
			table.insert(errors, `Adapted row for {row[1]} has licence {row[3]}`)
		end
		if not fileExists(row[1]) then
			table.insert(errors, `Adapted row names {row[1]}, which does not exist`)
		end
	end
	for _, pkg in vendored(vendorSh) do
		local row = byName[pkg.name]
		if not row then
			table.insert(errors, `tools/vendor.sh vendors {pkg.name} but Dependencies has no row`)
		elseif row[2] ~= pkg.version then
			table.insert(
				errors,
				`{pkg.name}: vendor.sh pins {pkg.version}, Dependencies says {row[2]}`
			)
		end
	end
	for path, url in markers do
		local sources = byFile[path]
		if not sources then
			table.insert(errors, `{path} credits "Adapted from {url}" but has no Adapted row`)
		elseif not string.find(table.concat(sources, " "), url, 1, true) then
			table.insert(
				errors,
				`{path}: Adapted rows credit {table.concat(sources, ", ")}, header credits {url}`
			)
		end
	end
	return errors
end

return function(t)
	local notices = fs.readFile("THIRD_PARTY_NOTICES.md")
	local vendorSh = fs.readFile("tools/vendor.sh")

	t.test("the notices stay true on main", function()
		local markers =
			adaptedMarkers(luaFiles("packages", luaFiles("templates", luaFiles("tools", {}))))
		local errors = check(notices, vendorSh, markers, fs.isFile)
		t.expect(#errors == 0, table.concat(errors, "\n"))
	end)

	t.test("a vendored package with no Dependencies row fails", function()
		local errors = check(
			"## Dependencies\n\n| Name | Version | Licence | Copyright | Source | Licence text |\n"
				.. "| --- | --- | --- | --- | --- | --- |\n"
				.. "| Jest Roblox | 3.10.0 | MIT | Roblox | [jsdotlua/jest-lua](u) | vendor/Jest.LICENSE |\n"
				.. "| Iris | 2.5.1 | MIT | Michael_48 | [SirMallard/Iris](u) | vendor/Iris.LICENSE |\n"
				.. "| TopbarPlus | 3.5.0 | MPL-2.0 | ForeverHD | [TopbarPlus](u) | vendor/TopbarPlus.LICENSE |\n",
			vendorSh,
			{},
			fs.isFile
		)
		t.expect(#errors == 1, table.concat(errors, "\n"))
		t.expect(string.find(errors[1], "ProfileStore", 1, true), errors[1])
	end)

	t.test("a Dependencies row with the wrong version fails", function()
		local errors = check(
			(notices:gsub("| ProfileStore | 1.0.3 |", "| ProfileStore | 9.9.9 |")),
			vendorSh,
			{},
			fs.isFile
		)
		t.expect(#errors == 1, table.concat(errors, "\n"))
		t.expect(string.find(errors[1], "9.9.9", 1, true), errors[1])
	end)

	t.test("a GPL or unlicenced row fails", function()
		local errors = check((notices:gsub("Apache%-2%.0", "GPL-3.0")), vendorSh, {}, fs.isFile)
		t.expect(#errors == 1, table.concat(errors, "\n"))
		t.expect(string.find(errors[1], "GPL-3.0", 1, true), errors[1])
	end)

	t.test(
		"an Adapted row naming a missing file fails, and so does an unlisted adapted file",
		function()
			local errors = check(
				"## Dependencies\n\n| Name | Version | Licence | Copyright | Source | Licence text |\n| --- |\n"
					.. "## Adapted\n\n| Our file | Adapted from | Licence | Copyright | What we took |\n"
					.. "| --- | --- | --- | --- | --- |\n"
					.. "| packages/framework/src/Gone.luau | [X](https://example.com/x) | MIT | x | the idea |\n",
				"echo nothing vendored here",
				{ ["templates/obby/src/Thing.luau"] = "https://example.com/thing" },
				function(path)
					return path ~= "packages/framework/src/Gone.luau"
				end
			)
			t.expect(#errors == 2, table.concat(errors, "\n"))
			local text = table.concat(errors, "\n")
			t.expect(string.find(text, "Gone.luau, which does not exist", 1, true), text)
			t.expect(string.find(text, "no Adapted row", 1, true), text)
		end
	)

	t.test("a file with two Adapted rows passes when one credits its header's source", function()
		local function rows(second: string)
			return "## Dependencies\n\n| Name | Version | Licence | Copyright | Source | Licence text |\n| --- |\n"
				.. "## Adapted\n\n| Our file | Adapted from | Licence | Copyright | What we took |\n"
				.. "| --- | --- | --- | --- | --- |\n"
				.. "| `a/Style.luau` (sizes) | [x/one](https://example.com/x/one) | MIT | x | the idea |\n"
				.. "| `a/Style.luau` (motion) | "
				.. second
				.. " | MIT | y | the idea |\n"
		end
		local function run(second: string, header: string)
			return check(
				rows(second),
				"echo nothing vendored here",
				{ ["a/Style.luau"] = header },
				function()
					return true
				end
			)
		end
		local ok = run("[y/two](https://example.com/y/two)", "x/one")
		t.expect(#ok == 0, table.concat(ok, "\n"))
		local bad = run("[y/two](https://example.com/y/two)", "z/three")
		t.expect(
			#bad == 1 and string.find(bad[1], "header credits z/three", 1, true) ~= nil,
			table.concat(bad, "\n")
		)
	end)
end
