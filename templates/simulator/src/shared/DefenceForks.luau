--!strict
-- Critter Defence tier-3 forks and targeting (#1756 D1). At level FORK_LEVEL a tower picks one
-- of its species' two forks, if the player's Warden level has opened forks; a fork reshapes
-- the species table (multipliers on dps and range, plus its own mechanic), and the pick is
-- for the rest of the run. Each tower also aims by a mode the player cycles: First (nearest
-- the Anchor), Strongest (most hull) or Closest (nearest the pad). Pure, so the server (D2),
-- the upgrade sheet (D3) and specs share one set of numbers.
local DefenceForks = {}

DefenceForks.FORK_LEVEL = 3 -- the upgrade that asks for a fork
DefenceForks.WARDEN_FORKS = 2 -- Warden level that opens forks (minigame XP)
DefenceForks.SELL = 0.7 -- share of spent in-run Breeze a sale refunds
DefenceForks.MODES = { "first", "strongest", "closest" }

-- Two forks per species: `dps` and `range` multiply the species table; the rest are the
-- fork's own mechanic, which D2 applies (`radius` on a slow makes it hit every drone near the
-- target; `shred` strips armour for `shredFor` s; `chain` and `falloff` replace the bolt's).
DefenceForks.FORKS = {
	gale_moth = {
		cyclone = { dps = 0.8, range = 1.15, radius = 6, slow = 0.4 },
		needle = { dps = 2.2, range = 1, shred = 2, shredFor = 3 },
	},
	thunder_ray = {
		storm = { dps = 0.9, range = 1, chain = 5, falloff = 0.7 },
		lance = { dps = 2.4, range = 1.1, chain = 1 },
	},
	puff_sprite = {
		cloud = { dps = 0.9, range = 1, radius = 4.5 },
		pop = { dps = 1.7, range = 1, radius = 2, stun = 0.3 },
	},
	leaf_glider = {
		far = { dps = 1.2, range = 1.6 },
		volley = { dps = 0.7, range = 0.9, shots = 3 },
	},
}

-- The upgrade sheet's words for each fork (fork ids are unique across species).
DefenceForks.TEXT = {
	cyclone = { "Cyclone", "Slows every drone near the target" },
	needle = { "Needle Gust", "One drone, armour shredded" },
	storm = { "Storm Web", "The bolt jumps to five drones" },
	lance = { "Sky Lance", "One huge bolt, no jumps" },
	cloud = { "Big Puff", "A wider burst" },
	pop = { "Pop Pop", "Smaller, harder bursts that stagger" },
	far = { "Far Leaf", "Sees nearly the whole board" },
	volley = { "Leaf Volley", "Three leaves at three drones" },
}

-- The fork choice is open: the tower reached FORK_LEVEL, has no fork yet, and Warden allows it.
function DefenceForks.open(level: number, fork: string?, warden: number): boolean
	return level >= DefenceForks.FORK_LEVEL and fork == nil and warden >= DefenceForks.WARDEN_FORKS
end

-- A species table with fork `fork` applied (a copy; the base table is never touched). Nil
-- fork, or one that isn't the species', gives the base table back unchanged.
function DefenceForks.tower(
	base: { [string]: any },
	towerId: string,
	fork: string?
): { [string]: any }
	local species = DefenceForks.FORKS[towerId]
	local f = species and fork and species[fork]
	if not f then
		return base
	end
	local out = table.clone(base)
	for key, value in f do
		if key == "dps" or key == "range" then
			out[key] = base[key] * value
		else
			out[key] = value
		end
	end
	out.fork = fork
	return out
end

-- The next targeting mode after `mode` (the tower's tap-to-cycle chip).
function DefenceForks.nextMode(mode: string): string
	local i = table.find(DefenceForks.MODES, mode) or 0
	return DefenceForks.MODES[i % #DefenceForks.MODES + 1]
end

-- The drone a tower aims at from `pack` (drones in range, each with `dist` and `hp`), skipping
-- those it can't see; `left(enemy)` is path studs to the Anchor. Ties fall to First.
function DefenceForks.pick(
	mode: string,
	pack: { any },
	sees: (any) -> boolean,
	left: (any) -> number
): any?
	local best, bestKey, bestLeft = nil, math.huge, math.huge
	for _, enemy in pack do
		if sees(enemy) then
			local l = left(enemy)
			local key = if mode == "strongest"
				then -enemy.hp
				elseif mode == "closest" then enemy.dist
				else l
			if key < bestKey or (key == bestKey and l < bestLeft) then
				best, bestKey, bestLeft = enemy, key, l
			end
		end
	end
	return best
end

-- In-run Breeze a sale returns from everything spent on the tower.
function DefenceForks.refund(spent: number): number
	return math.floor(spent * DefenceForks.SELL)
end

return table.freeze(DefenceForks)
