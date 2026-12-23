-- Loads a game spec: YAML -> schema check (field-path errors) -> framework validators
-- (collectibles, products, passes) -> cross-field checks. Returns the spec or a list of errors.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Catalogue = require("../../packages/framework/src/Catalogue")
local Collectibles = require("../../packages/framework/src/Collectibles")
local Schema = require("./schema")

local Spec = {}

local function schemaFor(template: string): any
	return serde.decode("json", fs.readFile(`tools/factory/schemas/{template}.schema.json`))
end

function Spec.parse(text: string, template: string): (any, { string })
	local ok, spec = pcall(serde.decode, "yaml", text)
	if not ok then
		return nil, { `(root): invalid YAML: {spec}` }
	end
	local errors = Schema.validate(schemaFor(template), spec)
	if #errors > 0 then
		return nil, errors
	end
	for _, field in { "train", "rebirth", "egg" } do
		if not table.find(spec.currencies, spec[field].currency) then
			table.insert(errors, `{field}.currency: unknown currency {spec[field].currency}`)
		end
	end
	if spec.zones[1].cost ~= 0 then
		table.insert(errors, "zones[1].cost: the first zone must be free")
	end
	local okCollection, collectionError = pcall(Collectibles.new, spec.collection)
	if not okCollection then
		table.insert(errors, `collection: {collectionError}`)
	end
	local okCatalogue, catalogueError = pcall(Catalogue.new, spec.monetization, spec.currencies)
	if not okCatalogue then
		table.insert(errors, `monetization: {catalogueError}`)
	end
	return if #errors == 0 then spec else nil, errors
end

return Spec
