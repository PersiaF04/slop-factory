--!strict
-- Validates decoded YAML/JSON against a JSON Schema subset: type, required, properties,
-- additionalProperties (false only), items, enum, minimum, maximum, exclusiveMinimum,
-- minItems, maxItems, minLength, maxLength, and the extension keyword x-luaPattern (a Lua string pattern).
-- Every error starts with the field path, e.g. "zones[2].cost: must be >= 0".

local Schema = {}

local function isArray(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	local count = 0
	for _ in value do
		count += 1
	end
	return count == #value
end

local function hasType(value: any, expected: string): boolean
	if expected == "object" then
		return type(value) == "table" and (next(value) == nil or not isArray(value))
	elseif expected == "array" then
		return isArray(value)
	elseif expected == "integer" then
		return type(value) == "number" and value % 1 == 0
	end
	return type(value) == expected
end

local function check(schema: any, value: any, path: string, errors: { string })
	local function fail(message: string)
		table.insert(errors, `{if path == "" then "(root)" else path}: {message}`)
	end
	if schema.type and not hasType(value, schema.type) then
		return fail(`expected {schema.type}`)
	end
	if schema.enum and not table.find(schema.enum, value) then
		return fail(`must be one of {table.concat(schema.enum, ", ")}`)
	end
	if type(value) == "number" then
		if schema.minimum and value < schema.minimum then
			fail(`must be >= {schema.minimum}`)
		end
		if schema.exclusiveMinimum and value <= schema.exclusiveMinimum then
			fail(`must be > {schema.exclusiveMinimum}`)
		end
		if schema.maximum and value > schema.maximum then
			fail(`must be <= {schema.maximum}`)
		end
	elseif type(value) == "string" then
		if schema.minLength and #value < schema.minLength then
			fail(`must have at least {schema.minLength} characters`)
		end
		if schema.maxLength and #value > schema.maxLength then
			fail(`allows at most {schema.maxLength} characters`)
		end
		if schema["x-luaPattern"] and not string.match(value, schema["x-luaPattern"]) then
			fail("has an invalid format")
		end
	elseif type(value) == "table" then
		if schema.minItems and #value < schema.minItems then
			fail(`needs at least {schema.minItems} items`)
		end
		if schema.maxItems and #value > schema.maxItems then
			fail(`allows at most {schema.maxItems} items`)
		end
		if schema.items then
			for index, item in ipairs(value) do
				check(schema.items, item, `{path}[{index}]`, errors)
			end
		end
		local prefix = if path == "" then "" else path .. "."
		for _, key in schema.required or {} do
			if value[key] == nil then
				table.insert(errors, `{prefix}{key}: is required`)
			end
		end
		for key, inner in value do
			local property = schema.properties and schema.properties[key]
			if property then
				check(property, inner, prefix .. tostring(key), errors)
			elseif schema.additionalProperties == false and type(key) == "string" then
				table.insert(errors, `{prefix}{key}: is not allowed`)
			end
		end
	end
	return nil
end

-- Returns a sorted list of errors; empty when `value` matches `schema`.
function Schema.validate(schema: any, value: any): { string }
	local errors = {}
	check(schema, value, "", errors)
	table.sort(errors)
	return errors
end

return Schema
