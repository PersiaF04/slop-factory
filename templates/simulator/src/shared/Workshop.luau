--!strict
-- Kite Workshop (#852 lane F): a kite is crafted from one part per slot. Pure rules over the
-- save's `parts` (part id -> count owned) and `kites` (crafted kites); the server calls them.

local Workshop = {}

Workshop.SLOTS = { "sail", "frame", "tail", "charm" }

-- A shiny part's save id is its part id plus this mark, which a part id can never hold, so a
-- shiny counts apart from its plain twin in `parts` and names itself in a kite's `parts`.
Workshop.SHINY = "*"

export type Part = { id: string, name: string, slot: string, rarity: string, bonus: number }
export type Kite = { parts: { [string]: string }, bonus: number, flown: boolean? }

-- What is wrong with a `workshop:` spec block (empty when it is fine): ids unique, each part in a
-- known slot and rarity with a positive bonus, every slot with a valid part, and a drop chance.
function Workshop.validate(spec: any, rarities: { string }): { string }
	local errors, ids, filled = {}, {}, {}
	for index, part in spec.parts or {} do
		local path = `parts[{index}]`
		if ids[part.id] then
			table.insert(errors, `{path}.id: duplicate {part.id}`)
		elseif not table.find(Workshop.SLOTS, part.slot) then
			table.insert(errors, `{path}.slot: unknown {part.slot}`)
		elseif not table.find(rarities, part.rarity) then
			table.insert(errors, `{path}.rarity: unknown {part.rarity}`)
		elseif type(part.bonus) ~= "number" or part.bonus <= 0 then
			table.insert(errors, `{path}.bonus: needs a positive number`)
		else
			filled[part.slot] = true
		end
		ids[part.id] = true
	end
	if type(spec.dropChance) ~= "number" or spec.dropChance <= 0 or spec.dropChance > 1 then
		table.insert(errors, "dropChance: needs a number above 0 and at most 1")
	end
	local shiny = spec.shiny
	if shiny then
		if type(shiny.chance) ~= "number" or shiny.chance <= 0 or shiny.chance > 1 then
			table.insert(errors, "shiny.chance: needs a number above 0 and at most 1")
		end
		if type(shiny.mult) ~= "number" or shiny.mult <= 1 then
			table.insert(errors, "shiny.mult: needs a number above 1")
		end
		if #(shiny.rarities or {}) == 0 then
			table.insert(errors, "shiny.rarities: needs at least one rarity")
		end
		for _, rarity in shiny.rarities or {} do
			if not table.find(rarities, rarity) then
				table.insert(errors, `shiny.rarities: unknown {rarity}`)
			end
		end
	end
	for _, slot in Workshop.SLOTS do
		if not filled[slot] then
			table.insert(errors, `parts: no {slot} part`)
		end
	end
	return errors
end

-- The part a Perfect Pull drops (#852), or nil: `chance` (0-1) is rolled against the spec's
-- `dropChance`, then `pick` (0-1) chooses a part weighted by its rarity's collection weight.
function Workshop.drop(
	spec: any,
	weights: { [string]: number },
	chance: number,
	pick: number
): Part?
	if chance >= spec.dropChance then
		return nil
	end
	local total = 0
	for _, part in spec.parts do
		total += weights[part.rarity] or 0
	end
	local at = pick * total
	for _, part in spec.parts do
		at -= weights[part.rarity] or 0
		if at < 0 then
			return part
		end
	end
	return nil
end

-- Whether a dropped `part` comes shiny: its rarity is one of the spec's `shiny.rarities` and
-- `roll` (0-1) lands under `shiny.chance`. Never without a `shiny:` block.
function Workshop.isShiny(spec: any, part: Part, roll: number): boolean
	local shiny = spec.shiny
	return shiny ~= nil and table.find(shiny.rarities, part.rarity) ~= nil and roll < shiny.chance
end

-- Crafts a kite from `pick` (slot -> part id) when each slot names an owned part that fits it.
-- A refused craft spends nothing. The kite's bonus is its parts' sum, a shiny part's (an id
-- ending in Workshop.SHINY) times `shiny.mult`. Returns it, or nil and why.
function Workshop.craft(spec: any, data: any, pick: { [string]: string }): (Kite?, string?)
	local owned, bonus, byId: { [string]: Part } = data.parts or {}, 0, {}
	for _, part in spec.parts do
		byId[part.id] = part
	end
	for _, slot in Workshop.SLOTS do
		local id = pick[slot] or ""
		local plain = string.gsub(id, "%" .. Workshop.SHINY .. "$", "")
		local shiny = plain ~= id
		local part: Part? = byId[plain]
		if not part then
			return nil, `no {slot} chosen`
		elseif part.slot ~= slot then
			return nil, `{part.id} is not a {slot}`
		elseif shiny and not (spec.shiny and table.find(spec.shiny.rarities, part.rarity)) then
			return nil, `{part.id} has no shiny`
		elseif (owned[id] or 0) < 1 then
			return nil, `no {id} owned`
		else
			bonus += if shiny then part.bonus * spec.shiny.mult else part.bonus
		end
	end
	local parts = {}
	for _, slot in Workshop.SLOTS do
		owned[pick[slot]] -= 1
		parts[slot] = pick[slot]
	end
	local kite = { parts = parts, bonus = bonus }
	data.parts, data.kites = owned, data.kites or {}
	table.insert(data.kites, kite)
	return kite, nil
end

-- Flies the save's kite number `index` (only one at a time); false when there is no such kite.
function Workshop.fly(data: any, index: number): boolean
	local kites = data.kites or {}
	if not kites[index] then
		return false
	end
	for i, kite in kites do
		kite.flown = if i == index then true else nil
	end
	return true
end

-- The flown kite's bonus, the `kite` source of the train gain stack (0 with none flown).
function Workshop.flown(data: any): number
	for _, kite in data.kites or {} do
		if kite.flown then
			return kite.bonus
		end
	end
	return 0
end

export type Owned = { id: string, part: Part, count: number, shiny: boolean }

-- The Workshop card's parts list (#852): each owned save id with its part, count and whether
-- it is shiny (only for the spec's `shiny.rarities`), in spec order, a shiny after its twin.
function Workshop.owned(spec: any, owned: { [string]: number }): { Owned }
	local rows: { Owned }, shiny = {}, spec.shiny
	for _, part in spec.parts do
		local ids = { part.id }
		if shiny and table.find(shiny.rarities, part.rarity) then
			table.insert(ids, part.id .. Workshop.SHINY)
		end
		for _, id in ids do
			local count = owned[id] or 0
			if count > 0 then
				table.insert(rows, { id = id, part = part, count = count, shiny = id ~= part.id })
			end
		end
	end
	return rows
end

-- The card's craft: per slot, the owned part worth the most in a kite (a shiny one's bonus
-- times `shiny.mult`). Returns the pick (slot -> save id, as Workshop.craft takes it) and its
-- bonus, or nil, 0 and the first slot with no part owned.
function Workshop.best(
	spec: any,
	owned: { [string]: number }
): ({ [string]: string }?, number, string?)
	local pick: { [string]: string }, value: { [string]: number } = {}, {}
	for _, row in Workshop.owned(spec, owned) do
		local bonus = if row.shiny then row.part.bonus * spec.shiny.mult else row.part.bonus
		if bonus > (value[row.part.slot] or 0) then
			pick[row.part.slot], value[row.part.slot] = row.id, bonus
		end
	end
	local total = 0
	for _, slot in Workshop.SLOTS do
		if not pick[slot] then
			return nil, 0, slot
		end
		total += value[slot]
	end
	return pick, total, nil
end

return Workshop
