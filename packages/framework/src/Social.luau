--!strict
-- The spec's `social` block on a server: friend bonus ("friend" multiplier source) and invite
-- rewards, each off unless configured. A save from before invites gets the migration default
-- `invite = { by = 0 }`: only a new save earns the invitee reward, once, from Roblox join data.

local FriendBonus = require("./FriendBonus")
local Invites = require("./Invites")

export type Options = {
	social: any?, -- Config.social
	economy: any,
	players: any, -- the Players service: GetPlayers, GetPlayerByUserId
	data: (player: any) -> any, -- a loaded save, or nil
	spawn: ((fn: any, ...any) -> ())?, -- default task.spawn (tests run inline)
	-- (player, friends counted for the bonus): after each join's lookups and each leave, for
	-- every player whose count may have moved, so the server can publish what it pays.
	onFriends: ((player: any, count: number) -> ())?,
}

local Social = {}

local function isFriends(a: any, b: any): boolean
	local ok, result = pcall(a.IsFriendsWith, a, b.UserId)
	return ok and result == true
end

function Social.new(options: Options)
	local social = options.social or {}
	local friendSpec, inviteSpec = social.friendBonus, social.invites
	local friends = friendSpec
		and FriendBonus.new({
			perFriend = friendSpec.perFriend,
			maxFriends = friendSpec.maxFriends,
			isFriends = isFriends,
		})
	local invites = inviteSpec
		and Invites.new({
			economy = options.economy,
			currency = inviteSpec.currency,
			inviteeReward = inviteSpec.inviteeReward,
			inviterReward = inviteSpec.inviterReward,
			maxInviterRewards = inviteSpec.maxInviterRewards,
			findPlayer = function(userId: number)
				local player = options.players:GetPlayerByUserId(userId)
				return player, player and options.data(player)
			end,
		})
	local spawn: (fn: any, ...any) -> () = options.spawn
		or function(fn: any, ...)
			task.spawn(fn, ...)
		end
	local self = {}
	local function publish(list: { any }, skip: any?)
		if friends and options.onFriends then
			for _, p in list do
				if p ~= skip then
					options.onFriends(p, friends.count(p))
				end
			end
		end
	end

	-- Call once the save is loaded; `returning` is the template's has-progress check.
	-- Returns true when invite rewards were paid. Friend lookups yield, so they run apart.
	function self.join(player: any, data: any, returning: boolean): boolean
		if friends then
			spawn(function()
				local here = options.players:GetPlayers()
				friends.join(player, here)
				publish(here)
			end)
		end
		if not invites then
			return false
		end
		if returning and data.invite == nil then
			data.invite = { by = 0 }
		end
		local ok, joinData = pcall(player.GetJoinData, player)
		local referrer = if ok and type(joinData) == "table"
			then joinData.ReferredByPlayerId
			else nil
		return invites.onJoin(player, player.UserId, data, referrer)
	end

	function self.leave(player: any)
		if friends then
			friends.leave(player)
			publish(options.players:GetPlayers(), player)
		end
	end

	-- Friends in the server the bonus counts (before its maxFriends cap; 0 when off).
	function self.count(player: any): number
		return if friends then friends.count(player) else 0
	end

	-- The "friend" multiplier bonus (0 when the block has no friendBonus).
	function self.bonus(player: any): number
		return if friends then friends.bonus(player) else 0
	end

	return self
end

return Social
