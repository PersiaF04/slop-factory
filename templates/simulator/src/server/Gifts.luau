-- Playtime gifts (#888, spec `playtime`): each player's session clock starts on join; a
-- ClaimGift(slot) intent pays an open slot once (Rules.claimGift) through `deps.pay`, then
-- GiftSync sends { started, claimed } again. Leaving ends the session: the next starts over.
local Gifts = {}

export type Deps = {
	now: () -> number, -- server seconds, the clock the HUD counts against
	publish: (player: any, state: any) -> (),
	pay: (player: any, reward: any) -> boolean,
}

function Gifts.new(config: any, rules: any, deps: Deps)
	local sessions: { [any]: any } = {}
	local self = {}

	function self.join(player: any)
		sessions[player] = rules.giftSession(deps.now())
		deps.publish(player, sessions[player])
	end

	function self.claim(player: any, slot: number): boolean
		local session = sessions[player]
		local reward = session and rules.claimGift(config, session, slot, deps.now())
		if not reward then
			return false
		end
		if not deps.pay(player, reward) then
			session.claimed[slot] = nil -- nothing landed (no save yet): the slot stays open
			return false
		end
		deps.publish(player, session)
		return true
	end

	function self.leave(player: any)
		sessions[player] = nil
	end

	return self
end

return Gifts
