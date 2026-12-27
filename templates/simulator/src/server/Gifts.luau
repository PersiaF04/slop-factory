-- Playtime gifts (#888, spec `playtime`): each player's session clock starts on join; a
-- ClaimGift(slot) intent pays an open slot once (Rules.claimGift) through `deps.pay`, then
-- GiftSync sends { started, claimed } again. Leaving ends the session: the next starts over.
local Gifts = {}

export type Deps = {
	now: () -> number, -- server seconds, the clock the HUD counts against
	publish: (player: any, state: any) -> (),
	pay: (player: any, reward: any) -> boolean,
}

-- What the HUD gets: the session start and the claimed slots as a sorted list (a remote drops
-- a sparse table, so never { [3] = true }). The server mirrors it to the GiftsStarted and
-- GiftsClaimed ("1,3") player attributes too, which a late-starting client can still read.
function Gifts.view(session: any): { started: number, claimed: { number } }
	local claimed = {}
	for slot in session.claimed do
		table.insert(claimed, slot)
	end
	table.sort(claimed)
	return { started = session.started, claimed = claimed }
end

-- Pays one gift for real (`deps`: economy, inventory, currency, now, gain(player, data),
-- progress(player, data, kind, n), spin(player, data), synced(player, data)). A boost adds its
-- minutes on top of what is left, never cutting a longer one short. False when nothing landed.
function Gifts.pay(deps: any, player: any, data: any, reward: any): boolean
	if reward.trains then
		local gain = deps.gain(player, data) * reward.trains
		local grant = { currency = deps.currency, amount = gain, reason = "Gameplay" }
		if not deps.economy:apply(player, data, grant) then
			return false
		end
		deps.progress(player, data, "earn", gain)
	elseif reward.currency then
		local grant = { currency = reward.currency, amount = reward.amount, reason = "Gameplay" }
		return (deps.economy:apply(player, data, grant))
	elseif reward.boost then
		data.questBoosts = data.questBoosts or {}
		local left = math.max(deps.now(), data.questBoosts[reward.boost] or 0)
		data.questBoosts[reward.boost] = left + reward.minutes * 60
	elseif reward.spin then
		for _ = 1, reward.spin do
			deps.spin(player, data)
		end
	elseif reward.pet then -- a full inventory keeps the slot open until there's room
		local added = deps.inventory:add(data, reward.pet)
		deps.synced(player, data)
		return added ~= nil
	end
	return true
end

function Gifts.new(config: any, rules: any, deps: Deps)
	local sessions: { [any]: any } = {}
	local self = {}

	function self.join(player: any)
		sessions[player] = rules.giftSession(deps.now())
		deps.publish(player, Gifts.view(sessions[player]))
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
		deps.publish(player, Gifts.view(session))
		return true
	end

	function self.leave(player: any)
		sessions[player] = nil
	end

	return self
end

return Gifts
