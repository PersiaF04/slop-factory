--!strict
-- Versioned save data: defaults, step-by-step migrations and reconcile.
-- Saved tables carry `_version`; data saved before versioning counts as version 1.

export type Data = { [string]: any }
export type Options = {
	version: number,
	defaults: Data,
	-- migrations[n] turns version n data into version n + 1 (may mutate and return it).
	migrations: { [number]: (data: Data) -> Data }?,
}

local SaveSchema = {}
SaveSchema.__index = SaveSchema

export type SaveSchema = typeof(setmetatable({} :: Options, SaveSchema))

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, inner in value do
		copy[key] = deepCopy(inner)
	end
	return copy
end

function SaveSchema.new(options: Options): SaveSchema
	for from = 1, options.version - 1 do
		assert(options.migrations and options.migrations[from], `missing migration from v{from}`)
	end
	return setmetatable(options, SaveSchema)
end

-- A fresh save at the current version.
function SaveSchema.fresh(self: SaveSchema): Data
	local data = deepCopy(self.defaults)
	data._version = self.version
	return data
end

-- Fills keys missing from `data` (recursively, for nested tables) with copies of the defaults.
local function reconcile(data: Data, defaults: Data)
	for key, default in defaults do
		local value = data[key]
		if value == nil then
			data[key] = deepCopy(default)
		elseif type(value) == "table" and type(default) == "table" then
			reconcile(value, default)
		end
	end
end

-- Brings loaded data up to the current version. Returns nil and a reason for data saved
-- by a newer build, which must not be loaded (saving it would lose fields).
function SaveSchema.load(self: SaveSchema, data: Data): (Data?, string?)
	local version = data._version or 1
	if version > self.version then
		return nil, `save is v{version}, this server understands up to v{self.version}`
	end
	while version < self.version do
		data = (self.migrations :: any)[version](data)
		version += 1
		data._version = version
	end
	reconcile(data, self.defaults)
	return data, nil
end

return SaveSchema
