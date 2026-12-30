--!strict
-- Bonus for playing with friends: `perFriend` for each friend in the same server, counting at
-- most `maxFriends`, so the bonus is capped no matter how many friends join. Feeds the "friend"
-- source of a Multipliers stack. Friendship lookups yield on Roblox, so they run once per pair
-- on join and are cached until either player leaves.

export type Options = {
	perFriend: number,
	maxFriends: number,
	-- (a, b) -> are they friends? On Roblox: a:IsFriendsWith(b.UserId), wrapped in pcall.
	isFriends: (a: any, b: any) -> boolean,
}

local FriendBonus = {}

function FriendBonus.new(options: Options)
	assert(options.perFriend >= 0 and options.maxFriends >= 0, "friend bonus must not be negative")
	local friends: { [any]: { [any]: true } } = {}
	-- The lookups are spawned (Social): PlayerRemoving can land before a deferred join
	-- runs. Leave is terminal — a player object never rejoins — so a late join must not
	-- resurrect a departed player as a co-present friend of whoever is still here.
	local gone: { [any]: true } = {}
	local NONE: { [any]: true } = {}
	local self = {}

	-- Call from PlayerAdded with everyone already in the server.
	function self.join(player: any, others: { any })
		if gone[player] then
			return
		end
		friends[player] = friends[player] or {}
		for _, other in others do
			if other ~= player and friends[other] and options.isFriends(player, other) then
				-- The lookup yields: either player may have left meanwhile.
				if friends[player] and friends[other] then
					friends[player][other], friends[other][player] = true, true
				end
			end
		end
	end

	-- Call from PlayerRemoving.
	function self.leave(player: any)
		gone[player] = true
		for other in pairs(friends[player] or NONE) do
			friends[other][player] = nil
		end
		friends[player] = nil
	end

	function self.count(player: any): number
		local n = 0
		for _ in pairs(friends[player] or NONE) do
			n += 1
		end
		return n
	end

	-- Bonus for the "friend" multiplier source: perFriend * min(friends, maxFriends).
	function self.bonus(player: any): number
		return options.perFriend * math.min(self.count(player), options.maxFriends)
	end

	return self
end

return FriendBonus
