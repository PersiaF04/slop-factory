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

local OPEN_STUDS = 10 -- a pad's 7-stud square plus a step of wiggle
local LEAVE_STUDS = 24 -- walking this far out closes the tray

-- The state machine: d = { tray, fx, send(uid, padId), ghost(pad, card, ok) or
-- ghost(nil) }. pad rows carry { id, x, z } plateau-local; the mount turns them world.
function DefencePlacement.new(d: any, pads: { any })
	local c: any = { pad = nil, cards = {}, towers = {}, items = {} }
	local function bail()
		c.pad = nil
		d.ghost(nil)
		d.tray.hide()
	end
	local function paint()
		if c.pad then
			local card = c.cards[d.tray.index]
			d.ghost(c.pad, card, DefencePlacement.free(c.pad.id, c.towers))
		end
	end
	local function open(pad: any)
		c.pad = pad
		c.cards = DefencePlacement.cards(c.items, d.fx)
		d.tray.show(c.cards)
		paint()
	end
	d.tray.onPick = function()
		paint()
	end
	function d.tray.confirm()
		if c.pad and DefencePlacement.free(c.pad.id, c.towers) then
			local uid = d.tray.selected()
			if uid then
				d.send(uid, c.pad.id)
			end
		end
		bail()
	end
	d.tray.cancel = bail
	function c.setItems(items: any)
		c.items = items or {}
		if c.pad then
			open(c.pad)
		end
	end
	function c.setState(state: any)
		c.towers = state and state.towers or {}
		paint()
	end
	-- Called every step with the character's plateau-local x, z: opens on a pad, closes
	-- far away, stays open in between so the player can read the tray.
	function c.step(x: number, z: number)
		if c.pad then
			if (x - c.pad.x) ^ 2 + (z - c.pad.z) ^ 2 > LEAVE_STUDS * LEAVE_STUDS then
				bail()
			end
		else
			local pad = DefencePlacement.near(pads, x, z, OPEN_STUDS)
			if pad then
				open(pad)
			end
		end
	end
	-- A tap on a pad part from the overview opens the same tray.
	function c.tap(padId: number)
		for _, p in pads do
			if p.id == padId then
				open(p)
			end
		end
	end
	c.bail = bail
	return c
end

return DefencePlacement
