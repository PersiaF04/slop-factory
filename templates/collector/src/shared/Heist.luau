--!strict
-- Server-only steal and defend rules. Session state, never saved: a crash mid-steal leaves
-- the character with its owner. `bases[owner]` holds lock timers; `steals[thief]` holds
-- what the thief carries. The character stays in the victim's save until delivery, which
-- moves it in one step after re-checking it, so a steal can never duplicate or lose one.
-- An optional framework StealShield (the spec's social.stealShield) protects a robbed base.

local Heist = {}

function Heist.new(shield: any?): any
	return { bases = {}, steals = {}, shield = shield }
end

-- Robbed recently: the steal shield keeps everyone out until it runs down.
function Heist.shielded(heist: any, owner: any, now: number): boolean
	return heist.shield ~= nil and heist.shield.protected(owner, now)
end

function Heist.isLocked(heist: any, owner: any, now: number): boolean
	local base = heist.bases[owner]
	return base ~= nil and now < base.lockedUntil
end

-- Defend: lock your base for `lock.seconds`, then wait `lock.cooldown` to lock again.
function Heist.lock(config: any, heist: any, owner: any, now: number): boolean
	local base = heist.bases[owner]
	if base and now < base.readyAt then
		return false
	end
	local lockedUntil = now + config.lock.seconds
	heist.bases[owner] = { lockedUntil = lockedUntil, readyAt = lockedUntil + config.lock.cooldown }
	return true
end

-- Uids of `victim`'s characters being carried off: they earn nothing and can't be moved.
function Heist.carried(heist: any, victim: any): { [string]: boolean }
	local uids = {}
	for _, steal in heist.steals do
		if steal.victim == victim then
			uids[steal.uid] = true
		end
	end
	return uids
end

-- Picks up a placed character from an unlocked base the thief stands in (`distance` is
-- measured by the server from the thief to the victim's base).
function Heist.grab(
	config: any,
	heist: any,
	thief: any,
	victim: any,
	victimData: any,
	uid: string,
	distance: number,
	now: number
): (boolean, string?)
	local item = victimData.inventory[uid]
	if thief == victim or heist.steals[thief] then
		return false, "can't steal now"
	elseif Heist.isLocked(heist, victim, now) then
		return false, "base locked"
	elseif Heist.shielded(heist, victim, now) then
		return false, "base shielded"
	elseif distance > config.steal.range then
		return false, "too far"
	elseif not item or not item.equipped or Heist.carried(heist, victim)[uid] then
		return false, "nothing to grab"
	end
	heist.steals[thief] =
		{ victim = victim, uid = uid, id = item.id, deadline = now + config.steal.seconds }
	return true, nil
end

-- Delivers at the thief's own base (`distance` from it). Returns the thief's new uid.
function Heist.deliver(
	config: any,
	heist: any,
	inventory: any,
	thief: any,
	thiefData: any,
	victimData: any,
	distance: number,
	now: number
): (string?, string?)
	local steal = heist.steals[thief]
	if not steal then
		return nil, "not carrying"
	elseif now <= steal.deadline and distance > config.steal.range then
		return nil, "not home yet"
	end
	heist.steals[thief] = nil
	local item = victimData.inventory[steal.uid]
	if now > steal.deadline or not item or item.id ~= steal.id then
		return nil, "steal failed"
	elseif inventory:count(thiefData) >= inventory.capacity then
		return nil, "storage full"
	end
	inventory:remove(victimData, steal.uid)
	if heist.shield then
		heist.shield.stolen(steal.victim, now)
	end
	return inventory:add(thiefData, steal.id)
end

-- The owner tags a thief carrying one of their characters within `steal.tagRange`
-- (`distance` between the two, measured by the server): it goes straight back.
function Heist.defend(config: any, heist: any, owner: any, thief: any, distance: number): boolean
	local steal = heist.steals[thief]
	if steal and steal.victim == owner and distance <= config.steal.tagRange then
		heist.steals[thief] = nil
		return true
	end
	return false
end

-- The thief died: the character they carried goes back.
function Heist.drop(heist: any, thief: any)
	heist.steals[thief] = nil
end

-- Call when a player leaves: their lock and steals by or from them are called off.
function Heist.forget(heist: any, player: any)
	heist.bases[player] = nil
	if heist.shield then
		heist.shield.forget(player)
	end
	for thief, steal in heist.steals do
		if thief == player or steal.victim == player then
			heist.steals[thief] = nil
		end
	end
end

return Heist
