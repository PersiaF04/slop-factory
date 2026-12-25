local fs = require("@lune/fs")
local OpenCloud = require("../tools/factory/assets/opencloud")
local Previews = require("../tools/trailer/previews")

local SPEC = { slug = "kite-rush", name = "Kite Rush", publish = { livePlaceId = 9100000002 } }

-- Replays recorded responses in order and records every request.
local function replay(files: { string })
	local calls = {}
	return calls,
		function(request)
			table.insert(calls, request)
			local file = table.remove(files, 1)
			local body = fs.readFile(`tests/fixtures/opencloud/{file}.json`)
			return { ok = true, statusCode = 200, statusMessage = "OK", body = body }
		end
end

return function(t)
	t.test("uploads each thumbnail, then sets them as the place's previews in order", function()
		local calls, request =
			replay({ "create", "poll", "create", "poll", "create", "poll", "previews" })
		local client =
			OpenCloud.new({ apiKey = "k", creator = { userId = "1" }, request = request })
		local thumbs = { ["thumb-1.png"] = "a", ["thumb-2.png"] = "b", ["thumb-3.png"] = "c" }
		local ids = Previews.publish(SPEC, thumbs, client)
		t.expect(#ids == 3 and ids[1] == 18452070321 and #calls == 7, `{#calls} calls`)
		t.expect(string.find(calls[3].body, 'filename="thumb-2.png"', 1, true), "upload order")
		local patch = calls[7]
		t.expect(patch.method == "PATCH" and patch.headers["x-api-key"] == "k")
		t.expect(
			patch.url == "https://apis.roblox.com/assets/v1/assets/9100000002?updateMask=previews",
			patch.url
		)
		t.expect(string.find(patch.body, '"asset":"assets/18452070321"', 1, true), patch.body)
		t.expect(string.find(patch.body, '"assetId":9100000002', 1, true), patch.body)
	end)

	t.test("refuses under three rendered thumbnails or a spec without a live place", function()
		local client = {
			upload = function()
				return 1
			end,
			setPreviews = function() end,
		}
		local ok, err = pcall(Previews.publish, SPEC, { ["thumb-1.png"] = "a" }, client)
		t.expect(not ok and string.find(tostring(err), "found 1 rendered thumbnails", 1, true))
		ok, err = pcall(Previews.publish, { slug = "x", name = "X" }, {}, client)
		t.expect(not ok and string.find(tostring(err), "no publish.livePlaceId", 1, true))
	end)
end
