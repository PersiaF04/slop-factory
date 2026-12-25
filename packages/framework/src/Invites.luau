--!strict
-- Invite reward on first join. The referrer comes from Roblox join data on the server
-- (player:GetJoinData().ReferredByPlayerId after a SocialService:PromptGameInvite), never from
-- a client. The check runs once per save: the first join marks `data.invite`, so a player
-- earns the invitee reward at most once and a later invite or rejoin pays nothing.
-- Games adopting this on live saves must migrate `invite = { by = 0 }` into existing data.

local Economy = require("./Economy")

export type Options = {
	economy: Economy.Economy,
	currency: string,
	inviteeReward: number,
	inviterReward: number,
	-- Most inviter rewards one save can ever earn, so alt accounts can't farm it.
	maxInviterRewards: number,
	-- Referrer's (player, data) if they are in this server, else nil (no inviter reward).
	findPlayer: (userId: number) -> (any, any),
}

local Invites = {}

function Invites.new(options: Options)
	local self = {}

	local function grant(owner: any, data: any, amount: number)
		if amount > 0 then
			options.economy:apply(
				owner,
				data,
				{ currency = options.currency, amount = amount, reason = "Invite" }
			)
		end
	end

	-- Call once the player's save is loaded. Returns true when invite rewards were paid.
	function self.onJoin(player: any, userId: number, data: any, referrerId: number?): boolean
		if data.invite ~= nil then
			return false -- not the first join
		end
		local valid = type(referrerId) == "number" and referrerId > 0 and referrerId ~= userId
		data.invite = { by = if valid then referrerId else 0 }
		if not valid then
			return false
		end
		grant(player, data, options.inviteeReward)
		local inviter, inviterData = options.findPlayer(referrerId :: number)
		local paid = inviterData and inviterData.invitesRewarded or 0
		if inviter and inviterData and paid < options.maxInviterRewards then
			inviterData.invitesRewarded = paid + 1
			grant(inviter, inviterData, options.inviterReward)
		end
		return true
	end

	return self
end

return Invites
