-- The store art's path through the asset pipeline (#1568): the `Store:<key>` art pieces, the
-- upload plan, the spec schema and store.md's paste steps all name the same images, and the
-- base64 decoder the SFX download rides on handles padding, whitespace and every byte.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local B64 = require("../tools/factory/assets/base64")
local Plan = require("../tools/factory/assets/plan")
local Prompts = require("../tools/factory/art/prompts")
local Spec = require("../tools/factory/spec")

local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

-- A plain encoder, only to round-trip the decoder.
local function encode(bytes: string): string
	local out = {}
	for i = 1, #bytes, 3 do
		local a, b, c = string.byte(bytes, i, i + 2)
		local n = a * 65536 + (b or 0) * 256 + (c or 0)
		for k = 3, 0, -1 do
			local v = bit32.extract(n, k * 6, 6)
			table.insert(out, string.sub(ALPHABET, v + 1, v + 1))
		end
		local pad = if c then 0 elseif b then 1 else 2
		for k = 1, pad do
			out[#out - pad + k] = "="
		end
	end
	return table.concat(out)
end

return function(t)
	local spec = Spec.parse(fs.readFile("games/kite-rush/spec.yaml"), "simulator")
	local images = {}
	for _, image in Plan.build(spec).images do
		images[image.key] = image
	end
	local pieces = {}
	for _, piece in Prompts.build("simulator", spec).pieces do
		local key = string.match(piece.anchor, "^Store:(.+)$")
		if key then
			pieces[key] = piece
		end
	end

	t.test("every Store art piece is a planned upload of the same size", function()
		local count = 0
		for key, piece in pieces do
			count += 1
			local image = images[key]
			t.expect(image ~= nil, `{key} is planned`)
			t.expect(table.concat(piece.size, "x") == `{image.width}x{image.height}`, key)
		end
		t.expect(count == 4, `4 store pieces ({count})`)
	end)

	t.test("only the scene thumbnails wait for committed art; icon and hub are drawn", function()
		local scenes = {}
		for key, image in images do
			if image.scene then
				t.expect(pieces[key] ~= nil, `{key} has a prompt to generate it from`)
				table.insert(scenes, key)
			end
		end
		table.sort(scenes)
		t.expect(table.concat(scenes, ",") == "thumbnailHatch,thumbnailWurm", table.concat(scenes))
		t.expect(not images.icon.scene and not images.thumbnail.scene)
	end)

	t.test("every planned image has a slot in the simulator spec schema", function()
		local schema =
			serde.decode("json", fs.readFile("tools/factory/schemas/simulator.schema.json"))
		local slots = schema.properties.assets.properties
		for key in images do
			t.expect(slots[key] ~= nil, `assets.{key} in the schema`)
		end
	end)

	t.test("store.md names the art folder and each store image in upload order", function()
		local store = fs.readFile("docs/kite-rush/store.md")
		t.expect(string.find(store, "`games/kite-rush/art/store/`", 1, true) ~= nil, "folder")
		local last = 0
		for _, key in { "the icon", "`thumbnail`", "`thumbnailWurm`", "`thumbnailHatch`" } do
			local at = string.find(store, key, last + 1, true)
			t.expect(at ~= nil, `{key} after the one before`)
			last = at or last
		end
	end)

	t.test("base64 decodes padding, skips whitespace and keeps every byte", function()
		t.expect(B64.decode("TQ==") == "M" and B64.decode("TWE=") == "Ma")
		t.expect(B64.decode("TWFu") == "Man" and B64.decode("") == "")
		t.expect(B64.decode("TW\nFu\r\n TWE =") == "ManMa", "whitespace")
		local all = {}
		for byte = 0, 255 do
			all[byte + 1] = string.char(byte)
		end
		local bytes = table.concat(all)
		for cut = 254, 256 do
			local slice = string.sub(bytes, 1, cut)
			t.expect(B64.decode(encode(slice)) == slice, `{cut} bytes round-trip`)
		end
	end)
end
