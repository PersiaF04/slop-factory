--!strict
-- Defense game feel (#295): what the client plays (framework Feedback) for the change between
-- two server match snapshots, so every effect follows a server-confirmed result. Pure.

local Feel = {}

local function cleared(snapshot: any): boolean
	return snapshot.wave > 0 and (snapshot.pending or 0) == 0 and next(snapshot.enemies) == nil
end

-- Events between `before` and `after` for the player with id `me`: { action, kind, spot?,
-- amount? }. Place and Upgrade are this player's towers; WaveCleared pays a pop of the cash
-- gained and is a wow on boss waves; Leak is the funny fail when lives drop.
function Feel.events(config: any, before: any, after: any, me: string): { any }
	local events = {}
	if before.result or after.wave < before.wave then -- a new match reuses tower uids
		before = { wave = 0, lives = 0, cash = {}, towers = {}, enemies = {} }
	end
	for uid, tower in after.towers do
		local old = before.towers[uid]
		if tower.owner == me and not old then
			table.insert(events, { action = "Place", kind = "reward", spot = tower.spot })
		elseif tower.owner == me and tower.level > old.level then
			table.insert(events, { action = "Upgrade", kind = "reward", spot = tower.spot })
		end
	end
	if after.lives < before.lives and before.lives > 0 then
		table.insert(
			events,
			{ action = "Leak", kind = "fail", amount = after.lives - before.lives }
		)
	end
	if cleared(after) and (after.wave ~= before.wave or not cleared(before)) then
		local boss = after.wave % config.waves.bossEvery == 0
		local gained = (after.cash[me] or 0) - (before.cash[me] or 0)
		local kind = if boss or after.result == "won" then "wow" else "reward"
		table.insert(events, { action = "WaveCleared", kind = kind, amount = gained })
	end
	return events
end

return Feel
