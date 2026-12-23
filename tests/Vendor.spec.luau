local fs = require("@lune/fs")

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
end
