--!strict
-- Live config that changes prices, odds and events without republishing. The server reads one
-- DataStore entry (written by `lune run tools/liveops`) and overlays it on the game's defaults.
-- When the store is unreachable or the entry is bad, it keeps the last good values (at first, the
-- defaults), so a broken config can never take a game down.

export type Options = {
	defaults: { [string]: any },
	fetch: () -> any, -- returns the remote table, or errors when unreachable
	validate: ((values: { [string]: any }) -> { string })?, -- errors; empty when valid
}

local RemoteConfig = {}
RemoteConfig.__index = RemoteConfig

export type RemoteConfig = typeof(setmetatable(
	{} :: { options: Options, values: { [string]: any }, source: string },
	RemoteConfig
))

function RemoteConfig.new(options: Options): RemoteConfig
	return setmetatable(
		{ options = options, values = table.clone(options.defaults), source = "defaults" },
		RemoteConfig
	)
end

-- Fetch function for a DataStore entry (pass DataStoreService:GetDataStore(name)).
function RemoteConfig.fromDataStore(store: any, key: string): () -> any
	return function()
		return (store:GetAsync(key))
	end
end

-- Re-reads the remote entry. Keys the defaults lack, and values of the wrong type, are ignored.
function RemoteConfig.refresh(self: RemoteConfig): (boolean, string?)
	local ok, remote = pcall(self.options.fetch)
	if not ok then
		return false, `config unreachable: {remote}`
	elseif type(remote) ~= "table" then
		return false, "config missing"
	end
	local values = table.clone(self.options.defaults)
	for key, value in remote do
		local default = self.options.defaults[key]
		if default ~= nil and type(value) == type(default) then
			values[key] = value
		end
	end
	local errors = if self.options.validate then self.options.validate(values) else {}
	if #errors > 0 then
		return false, `config rejected: {table.concat(errors, "; ")}`
	end
	self.values, self.source = values, "remote"
	return true
end

function RemoteConfig.get(self: RemoteConfig, key: string): any
	assert(self.options.defaults[key] ~= nil, `unknown config key {key}`)
	return self.values[key]
end

return RemoteConfig
