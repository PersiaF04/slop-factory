--!strict
-- Server-side badge awards. Each badge is awarded at most once per player: a badge recorded
-- in the player's save (`data.badges`) is never asked for again, an award already in flight
-- is not repeated, and a failed call is not recorded, so the next milestone check retries.

export type Service = {
	userHasBadge: (userId: number, badgeId: number) -> boolean,
	awardBadge: (userId: number, badgeId: number) -> boolean,
}

local Badges = {}

-- `ids` maps a badge name from the spec (e.g. "firstRebirth") to its Roblox badge id.
function Badges.new(ids: { [string]: number }, service: Service)
	local inFlight: { [any]: { [string]: boolean } } = {}
	local self = {}

	-- Awards `name` to `player` unless their save already has it. Returns true once the
	-- player has the badge (newly or already held on Roblox), false if it must be retried.
	function self.award(player: any, data: { [string]: any }, name: string): boolean
		local badgeId = ids[name]
		assert(badgeId, `unknown badge "{name}"`)
		data.badges = data.badges or {}
		if data.badges[name] then
			return true
		end
		local pending: { [string]: boolean } = inFlight[player] or {}
		inFlight[player] = pending
		if pending[name] then
			return false
		end
		pending[name] = true
		local ok, has = pcall(service.userHasBadge, player.UserId, badgeId)
		if ok and not has then
			ok, has = pcall(service.awardBadge, player.UserId, badgeId)
		end
		pending[name] = nil
		if ok and has then
			data.badges[name] = true
			return true
		end
		return false
	end

	-- Call from PlayerRemoving.
	function self.forget(player: any)
		inFlight[player] = nil
	end

	return self
end

return Badges
