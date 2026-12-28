--!strict
-- The Critter Defence placement helpers (#1611 redesign, placement-UX lane): the pure
-- pieces of the pad/tray flow — turning the inventory into tray cards, the pad
-- occupancy check the server runs too, and nearest-pad picking. The state machine and
-- the Roblox mount land stacked.
local DefencePlacement = {}

-- items → tray cards: equipped critters whose species is one of the four towers.
function DefencePlacement.cards(items: any, fx: any): { any }
	local out = {}
	for uid, item in items or {} do
		local pet = item.equipped and fx.pet(item.id)
		if pet and fx.towers[item.id] then
			table.insert(out, {
				uid = uid,
				id = item.id,
				name = pet.name,
				level = fx.level(item),
				cost = fx.cost(item.id, item.power or pet.bonus or 0),
			})
		end
	end
	table.sort(out, function(a, b)
		return a.cost < b.cost
	end)
	return out
end

-- A pad is free while no tower row owns it — the server's same check on DefencePlace.
-- DefenceSync tower rows carry `pad` (see DefenceRun's payload), not `padId`.
function DefencePlacement.free(padId: number, towers: any): boolean
	for _, t in towers or {} do
		if t.pad == padId then
			return false
		end
	end
	return true
end

-- The nearest pad within `reach` studs of a plateau-local point, or nil.
function DefencePlacement.near(pads: { any }, x: number, z: number, reach: number): any
	local best, bd = nil, reach
	for _, p in pads do
		local d2 = (p.x - x) ^ 2 + (p.z - z) ^ 2
		if d2 <= bd * bd then
			best, bd = p, math.sqrt(d2)
		end
	end
	return best
end

return DefencePlacement
