--!strict
-- Original art models with a placeholder fallback. A game's Config.art maps a collectible or
-- enemy id to the Model asset id `factory art` uploaded. Without an id, or when loading fails,
-- the template's placeholder block is used, so CI, forks and games without art still work.

export type Loader = (assetId: number) -> any -- InsertService:LoadAsset in game (server only)

local Models = {}

function Models.assetId(config: any, id: string): number?
	local assetId = config.art and config.art[id]
	return if type(assetId) == "number" and assetId > 0 then assetId else nil
end

-- The model for `id`: a clone of the loaded asset when there is one, else `placeholder()`.
-- `load` errors are caught; each asset id is loaded at most once (`cache`).
function Models.new(config: any, load: Loader)
	local cache: { [number]: any } = {}
	local self = {}

	function self.make(id: string, placeholder: () -> any): (any, boolean)
		local assetId = Models.assetId(config, id)
		if assetId and cache[assetId] == nil then
			local ok, model = pcall(load, assetId)
			cache[assetId] = if ok and model then model else false
		end
		local model = assetId and cache[assetId]
		if model then
			return model:Clone(), true
		end
		return placeholder(), false
	end

	return self
end

return Models
