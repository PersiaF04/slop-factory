--!strict
-- Server-only steal and defend rules. Session state, never saved: a crash mid-steal leaves
-- the character with its owner. `bases[owner]` holds lock timers; `steals[thief]` holds
-- what the thief carries. The character stays in the victim's save while it is carried.

local Heist = {}

function Heist.new(): any
	return { bases = {}, steals = {} }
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
	elseif distance > config.steal.range then
		return false, "too far"
	elseif not item or not item.equipped or Heist.carried(heist, victim)[uid] then
		return false, "nothing to grab"
	end
	heist.steals[thief] =
		{ victim = victim, uid = uid, id = item.id, deadline = now + config.steal.seconds }
	return true, nil
end

return Heist
