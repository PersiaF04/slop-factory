local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Import = require("../tools/factory/art/import")
local OpenCloud = require("../tools/factory/assets/opencloud")
local Spec = require("../tools/factory/spec")

local MODELS = {
	{ id = "slug", file = "slug.fbx", scale = 1 },
	{ id = "frost_fern", file = "frost_fern.fbx", scale = 1 },
}

return function(t)
	t.test("factory art uploads missing models as Models (recorded Assets API response)", function()
		local requests = {}
		local client = OpenCloud.new({
			apiKey = "test-key",
			creator = { userId = "1000001" },
			request = function(request)
				table.insert(requests, request)
				local file = if request.method == "POST" then "create" else "poll"
				return {
					ok = true,
					statusCode = 200,
					statusMessage = "OK",
					body = fs.readFile(`tests/fixtures/opencloud/{file}.json`),
				}
			end,
		})
		local ids = Import.run("mossgate-defence", MODELS, { slug = 77 }, function(file)
			return `FBX:{file}`
		end, client.upload)
		t.expect(ids.slug == 77 and ids.frost_fern == 18452070321, "slug already had an id")
		t.expect(#requests == 2 and requests[1].method == "POST", "one upload, one poll")
		t.expect(string.find(requests[1].body, '"assetType":"Model"', 1, true))
		t.expect(string.find(requests[1].body, "FBX:frost_fern.fbx", 1, true))
		t.expect(string.find(requests[1].body, "Content-Type: model/fbx", 1, true))
	end)

	t.test("asset ids go back into the spec's art map, replacing an old one", function()
		local spec = 'name: Mossgate\nart:\n  slug: 1\n  old: 2\ntheme: { primary: "#2f9e44" }\n'
		local text = Import.writeBack(spec, { slug = 77, frost_fern = 18452070321 })
		t.expect(
			text
				== 'name: Mossgate\ntheme: { primary: "#2f9e44" }\nart:\n  frost_fern: 18452070321\n  slug: 77\n',
			text
		)
		local decoded = serde.decode("yaml", text)
		t.expect(decoded.art.frost_fern == 18452070321 and decoded.art.old == nil and decoded.theme)
		t.expect(Import.writeBack("name: X\n\n", { a = 1 }) == "name: X\nart:\n  a: 1\n")
		local pets =
			Import.writeBack("name: X\n", { a = 1, pets = { b = 1234568, a = 1234567 } } :: any)
		t.expect(serde.decode("yaml", pets).art.pets.b == 1234568, "art.pets survives (#755)")
		t.expect(string.find(pets, "pets:\n    a: 1234567\n    b: 1234568", 1, true) ~= nil, pets)
	end)

	t.test("specs with an art map still validate", function()
		local text =
			Import.writeBack(fs.readFile("games/mossgate-defence/spec.yaml"), { slug = 77 })
		local spec, errors = Spec.parse(text, "defense")
		t.expect(spec and spec.art.slug == 77, table.concat(errors, "\n"))
	end)

	t.test("art uploads need a key and a creator; there is no offline mode", function()
		local upload, reason = Import.uploader({}, function() end)
		t.expect(upload == nil and string.find(reason, "ROBLOX_OPEN_CLOUD_KEY", 1, true))
		t.expect(
			Import.uploader(
				{ ROBLOX_OPEN_CLOUD_KEY = "k", ROBLOX_CREATOR_GROUP_ID = "5" },
				function() end
			)
		)
	end)
end
