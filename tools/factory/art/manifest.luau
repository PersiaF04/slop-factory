-- Reads a game's art manifest (games/<slug>/art/art.yaml), made with the Blender models:
--   models:
--     - { id: <collectible or enemy id>, file: <name>.fbx, scale: 1, colours: ["#rrggbb", ...] }
-- Every id must name a collectible or enemy in the game's spec; files are FBX inside art/.
-- Returns the entries or a list of field-named errors, like Spec.parse.
local serde = require("@lune/serde")

local Manifest = {}

-- Ids in a spec that can have a model: its collectibles and its enemies.
function Manifest.modelIds(spec: any): { [string]: boolean }
	local ids = {}
	for _, list in { spec.collection and spec.collection.collectibles or {}, spec.enemies or {} } do
		for _, entry in list do
			ids[entry.id] = true
		end
	end
	return ids
end

function Manifest.parse(text: string, spec: any): (any, { string })
	local ok, manifest = pcall(serde.decode, "yaml", text)
	if not ok or type(manifest) ~= "table" or type(manifest.models) ~= "table" then
		return nil, { "(root): expected a models list" }
	end
	local errors, seen, known = {}, {}, Manifest.modelIds(spec)
	for index, model in manifest.models do
		local function fail(field: string, message: string)
			table.insert(errors, `models[{index}].{field}: {message}`)
		end
		if type(model.id) ~= "string" or not known[model.id] then
			fail("id", `unknown collectible or enemy {model.id}`)
		elseif seen[model.id] then
			fail("id", `duplicate {model.id}`)
		end
		seen[model.id] = true
		if type(model.file) ~= "string" or not string.match(model.file, "^[%w_%-]+%.fbx$") then
			fail("file", "must be a .fbx file name inside art/")
		end
		if type(model.scale) ~= "number" or model.scale <= 0 or model.scale > 100 then
			fail("scale", "must be > 0 and <= 100")
		end
		for slot, colour in model.colours or {} do
			if type(colour) ~= "string" or not string.match(colour, "^#%x%x%x%x%x%x$") then
				fail(`colours[{slot}]`, "must be #rrggbb")
			end
		end
	end
	return if #errors == 0 then manifest.models else nil, errors
end

return Manifest
