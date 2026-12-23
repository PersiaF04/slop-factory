--!strict
-- Game-pass ownership cache. Ownership is looked up once per player and pass;
-- lookup errors are not cached, so the next check asks again.

export type Lookup = (userId: number, passId: number) -> boolean

local Passes = {}

function Passes.new(userOwnsGamePassAsync: Lookup)
	local cache: { [any]: { [number]: boolean } } = {}
	local self = {}

	function self.owns(player: any, passId: number): boolean
		local owned: { [number]: boolean } = cache[player] or {}
		cache[player] = owned
		if owned[passId] == nil then
			local ok, result = pcall(userOwnsGamePassAsync, player.UserId, passId)
			if not ok then
				return false
			end
			owned[passId] = result == true
		end
		return owned[passId]
	end

	-- Call from PromptGamePassPurchaseFinished when `purchased` is true.
	function self.markOwned(player: any, passId: number)
		cache[player] = cache[player] or {}
		cache[player][passId] = true
	end

	-- Call from PlayerRemoving.
	function self.forget(player: any)
		cache[player] = nil
	end

	return self
end

return Passes
