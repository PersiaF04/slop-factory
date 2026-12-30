-- Place ceilings (#1569): tight per-place budgets for each game's map. PlaceBudget.spec holds
-- the loose caps a low-end phone can take; this spec pins what the map measures today plus
-- ~10% headroom, from `tests/fixtures/budgets/<slug>.json`, so growth is a reviewed choice.
-- It counts instances, BaseParts, MeshParts, unique `rbxassetid://` ids (meshes, textures,
-- decals, sounds: what the client downloads) and BaseParts per zone. Lune drops a MeshPart's
-- Content props, so asset ids are read from the file's own chunks. Over a ceiling: cut, or
-- raise the row in the same PR with the reason in its body.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

-- Unique asset ids in a binary rbxm. Each chunk is a 16-byte header (name, compressed and
-- raw length) then an LZ4 block, raw when its compressed length is 0. Lune only reads LZ4
-- frames behind a 4-byte size, so each block is wrapped in a one-block frame (FLG 0x60 and
-- BD 0x70: independent blocks of up to 4 MB, no checksums; 0x73 is their header checksum).
local function assetIds(file: string): number
	local ids, n, pos = {}, 0, 33 -- past the 32-byte file header
	while pos <= #file do
		local name = string.sub(file, pos, pos + 3)
		local packed, size = string.unpack("<I4I4", file, pos + 4)
		local body = string.sub(file, pos + 16, pos + 15 + (if packed == 0 then size else packed))
		pos += 16 + (if packed == 0 then size else packed)
		if packed > 0 then
			local frame = string.char(0x04, 0x22, 0x4d, 0x18, 0x60, 0x70, 0x73)
				.. string.pack("<I4", packed)
			body = serde.decompress("lz4", string.pack("<I4", size) .. frame .. body .. "\0\0\0\0")
		end
		for id in string.gmatch(body, "rbxassetid://(%d+)") do
			if not ids[id] then
				ids[id], n = true, n + 1
			end
		end
		if name == "END\0" then
			break
		end
	end
	return n
end

local function measure(map: any, file: string)
	local m = { instances = 1, parts = 0, meshParts = 0, assetIds = assetIds(file), zones = {} }
	for _, node in map:GetDescendants() do
		m.instances += 1
		m.parts += if node:IsA("BasePart") then 1 else 0
		m.meshParts += if node.ClassName == "MeshPart" then 1 else 0
	end
	local zones = map:FindFirstChild("Zones")
	for _, zone in if zones then zones:GetChildren() else {} do
		local parts = 0
		for _, node in zone:GetDescendants() do
			parts += if node:IsA("BasePart") then 1 else 0
		end
		m.zones[zone.Name] = parts
	end
	return m
end

local TOTALS = { "instances", "parts", "meshParts", "assetIds" }

return function(t)
	for _, slug in fs.readDir("games") do
		local dir = `games/{slug}/map`
		for _, name in if fs.isDir(dir) then fs.readDir(dir) else {} do
			if not string.match(name, "%.rbxm$") then
				continue
			end
			t.test(`{slug}/{name} stays under its recorded ceilings`, function()
				local path = `tests/fixtures/budgets/{slug}.json`
				t.expect(fs.isFile(path), `{slug} ships a map but has no {path}`)
				local ceiling = serde.decode("json", fs.readFile(path))[name]
				t.expect(ceiling ~= nil, `{path} has no row for {name}`)
				local file = fs.readFile(`{dir}/{name}`)
				local m = measure(roblox.deserializeModel(file)[1], file)
				print(`ceilings: {slug}/{name} {serde.encode("json", m)}`)
				for _, key in TOTALS do
					local cap = ceiling[key]
					t.expect(m[key] <= cap, `{key} {m[key]} over its ceiling {cap}`)
					t.expect(m[key] > cap / 1.5, `{key} {m[key]} is far under {cap}: lower it`)
				end
				for zone, parts in m.zones do
					local cap = ceiling.zones[zone]
					t.expect(cap ~= nil, `zone {zone} has no ceiling row`)
					t.expect(parts <= cap, `zone {zone}: {parts} parts over its ceiling {cap}`)
				end
				for zone in ceiling.zones do
					t.expect(m.zones[zone] ~= nil, `ceiling row {zone} names no zone`)
				end
			end)
		end
	end

	t.test("the asset id scan counts a repeated id once (the map row covers LZ4 chunks)", function()
		local decal, again = roblox.Instance.new("Decal"), roblox.Instance.new("Decal")
		decal.Texture, again.Texture = "rbxassetid://123", "rbxassetid://123"
		again.Parent = decal
		local file = roblox.serializeModel({ decal })
		t.expect(assetIds(file) == 1, "two decals, one id")
	end)
end
