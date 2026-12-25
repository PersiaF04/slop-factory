local fs = require("@lune/fs")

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

-- The pinned ProfileStore must still expose the API that Saves relies on.
return function(t)
	t.test("vendored ProfileStore has the API Saves uses", function()
		local path = "vendor/ProfileStore.luau"
		t.expect(fs.isFile(path), "run tools/vendor.sh first")
		local source = fs.readFile(path)
		for _, api in
			{
				"function ProfileStore.New(",
				"function ProfileStore:StartSessionAsync(",
				"function Profile:EndSession(",
				"function Profile:AddUserId(",
				"OnSessionEnd = Signal.New()",
			}
		do
			t.expect(string.find(source, api, 1, true), `missing {api}`)
		end
	end)

	t.test("vendored Jest Roblox has runCLI and only instance-path requires", function()
		t.expect(fs.isFile("vendor/Jest/@jsdotlua/jest/init.lua"), "run tools/vendor.sh first")
		local jest = fs.readFile("vendor/Jest/@jsdotlua/jest/init.lua")
		t.expect(string.find(jest, "exports.runCLI = ", 1, true), "Jest must export runCLI")
		t.expect(fs.isFile("vendor/Jest/@jsdotlua/jest-globals/init.lua"), "missing jest-globals")
		local files = luaFiles("vendor/Jest", {})
		t.expect(#files > 300, `expected the whole Jest tree, found {#files} files`)
		for _, path in files do
			-- Comments may still mention string requires; live code must not (Roblox can't resolve them).
			local code = string.gsub(fs.readFile(path), "%-%-%[(=*)%[.-%]%1%]", "")
			code = string.gsub(code, "%-%-[^\n]*", "")
			t.expect(
				not string.find(code, 'require("', 1, true),
				`{path} still has a string require`
			)
		end
	end)

	t.test("vendored TopbarPlus has the Icon API Topbar wraps, unmodified", function()
		t.expect(fs.isFile("vendor/TopbarPlus/init.lua"), "run tools/vendor.sh first")
		local source = fs.readFile("vendor/TopbarPlus/init.lua")
		for _, api in
			{
				"function Icon.new()",
				"function Icon:setLabel(",
				"function Icon:setImage(",
				"function Icon:notify(",
				"function Icon:clearNotices()",
				"function Icon:bindEvent(",
			}
		do
			t.expect(string.find(source, api, 1, true), `missing {api}`)
		end
		t.expect(fs.isFile("vendor/TopbarPlus/Attribute.lua"), "its credit file stays")
		t.expect(
			string.find(fs.readFile("vendor/TopbarPlus.LICENSE"), "Mozilla Public License", 1, true),
			"MPL-2.0 text beside the code"
		)
	end)
end
