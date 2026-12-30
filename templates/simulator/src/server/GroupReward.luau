--!strict
-- GroupReward (#1211): the group card's server half. ClaimGroupReward (a rate-limited
-- RemoteFunction) asks whether the player is a member, pcall'd with retries, and
-- CodeDesk.claimGroup decides; "GroupClaimed" tells the card it was paid, with no traffic.
local GroupReward = {}

GroupReward.TRIES = 3 -- IsInGroup tries before the reply says Roblox didn't answer
GroupReward.ATTEMPTS, GroupReward.WINDOW = 3, 30 -- claim taps a window, per player

export type Options = {
	spec: any, -- Config.social.groupReward: { currency, amount }
	groupId: number, -- CodeDesk.groupId
	desk: any, -- shared/CodeDesk
	remotes: any, -- the Remotes folder
	Instance: any,
	groups: any, -- GroupService
	data: (any) -> any?, -- saves.get
	economy: any,
	analytics: any,
	RateLimit: any, -- framework RateLimit
	wait: (number) -> (),
}

function GroupReward.mount(o: Options)
	local limiter = o.RateLimit.new(GroupReward.ATTEMPTS, 1 / GroupReward.WINDOW)
	-- IsInGroup caches a session's answer: a "no" asks GroupService, so a new member can claim.
	local function fresh(player: any): boolean
		for _, group in o.groups:GetGroupsAsync(player.UserId) do
			if group.Id == o.groupId then
				return true
			end
		end
		return false
	end
	local function member(player: any): boolean?
		for attempt = 1, GroupReward.TRIES do
			local ok, inGroup = pcall(player.IsInGroup, player, o.groupId)
			if ok and not inGroup then
				ok, inGroup = pcall(fresh, player)
			end
			if ok then
				return inGroup == true
			elseif attempt < GroupReward.TRIES then
				o.wait(attempt)
			end
		end
		return nil
	end
	local claim = o.Instance.new("RemoteFunction")
	claim.Name, claim.Parent = "ClaimGroupReward", o.remotes
	claim.OnServerInvoke = function(player: any)
		local data = o.data(player)
		if not data or not limiter:allow(player.UserId) then -- keyed so PlayerRemoving frees it
			return { ok = false, kind = "slow" }
		elseif data.groupClaimed then
			return { ok = false, kind = "claimed" } -- no lookup for a paid save
		end
		local inGroup = member(player)
		data = o.data(player) -- the lookup yields: the player may have left
		if not data then
			return { ok = false, kind = "oops" }
		end
		local result = o.desk.claimGroup(o.spec, data, inGroup) -- re-checks the flag, no yield
		local reward = result.reward
		if result.ok then
			local c, n = reward.currency, reward.amount
			o.economy:apply(player, data, { currency = c, amount = n, reason = "GroupReward" })
			o.analytics.economy(player, "Source", c, n, o.economy:balance(data, c), "GroupReward")
			o.analytics.custom(player, "GroupRewardClaimed", 1)
			player:SetAttribute("GroupClaimed", true)
		elseif result.kind == "notMember" then
			o.analytics.custom(player, "GroupRewardNotMember", 1)
		end
		return { ok = result.ok, kind = result.kind, reward = reward }
	end
	return {
		limiter = limiter, -- init forgets the leaving player's UserId (remoteLimiters)
		join = function(player: any, data: any)
			player:SetAttribute("GroupClaimed", data.groupClaimed == true)
		end,
	}
end

return table.freeze(GroupReward)
