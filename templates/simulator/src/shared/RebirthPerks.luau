--!strict
-- Rebirth perks ladder (#976): milestone perks at rebirth counts, from the spec's
-- `rebirth.perks`. Entries are `{ at = n, ...effects }` for a single milestone and
-- `{ every = n, after = n, titles = {...} }` for a repeating title. Pure rules over a
-- rebirth count: the server applies the totals and the Rebirth card lists the ladder.
local RebirthPerks = {}

export type Entry = {
	at: number?,
	every: number?,
	after: number?,
	slot: number?,
	autoTrain: number?,
	luck: number?,
	trail: boolean?,
	spin: number?,
	golden: number?,
	title: string?,
	titles: { string }?,
}

export type Totals = {
	slot: number,
	autoTrain: number,
	luck: number,
	trail: boolean,
	spin: number,
	golden: number,
	title: string?,
}

local EFFECTS = {
	slot = true,
	autoTrain = true,
	luck = true,
	trail = true,
	spin = true,
	golden = true,
	title = true,
}

-- The perks active at `rebirths`: single milestones stack (`golden` multiplies), the title
-- is the latest `at` milestone's or the `every` list's rotating pick.
function RebirthPerks.at(spec: any, rebirths: number): Totals
	local total: Totals =
		{ slot = 0, autoTrain = 0, luck = 0, trail = false, spin = 0, golden = 1, title = nil }
	for _, perk in spec.perks or {} do
		if perk.at and rebirths >= perk.at then
			total.slot += perk.slot or 0
			total.autoTrain += perk.autoTrain or 0
			total.luck += perk.luck or 0
			total.trail = total.trail or perk.trail == true
			total.spin += perk.spin or 0
			total.golden *= perk.golden or 1
			if perk.title then
				total.title = perk.title
			end
		elseif perk.every and perk.titles then
			local after = perk.after or 0
			if rebirths >= after + perk.every then
				local count = (rebirths - after) // perk.every
				total.title = perk.titles[(count - 1) % #perk.titles + 1]
			end
		end
	end
	return total
end

-- The next milestone for the card's ladder (`nil` once every `at` perk is earned).
function RebirthPerks.next(spec: any, rebirths: number): (number?, Entry?)
	local bestAt, bestPerk
	for _, perk in spec.perks or {} do
		if perk.at and perk.at > rebirths and (bestAt == nil or perk.at < bestAt) then
			bestAt, bestPerk = perk.at, perk
		end
	end
	return bestAt, bestPerk
end

-- What is wrong with a `rebirth.perks` spec list (empty when it is fine): every entry has
-- `at` or `every`; `at` entries carry at least one effect; `every` entries rotate titles.
function RebirthPerks.validate(perks: any): { string }
	local errors = {}
	for index, perk in perks or {} do
		local path = `perks[{index}]`
		if perk.at == nil and perk.every == nil then
			table.insert(errors, `{path}: needs an at or every`)
		end
		if perk.at ~= nil and (type(perk.at) ~= "number" or perk.at <= 0 or perk.at % 1 ~= 0) then
			table.insert(errors, `{path}.at: a positive integer`)
		end
		if perk.every ~= nil then
			if type(perk.every) ~= "number" or perk.every <= 0 or perk.every % 1 ~= 0 then
				table.insert(errors, `{path}.every: a positive integer`)
			end
			if type(perk.titles) ~= "table" or #perk.titles == 0 then
				table.insert(errors, `{path}.titles: a non-empty list`)
			end
		end
		local effects = 0
		for key in perk do
			if key ~= "at" and key ~= "every" and key ~= "after" and key ~= "titles" then
				if not EFFECTS[key] then
					table.insert(errors, `{path}.{key}: unknown effect`)
				end
				effects += 1
			end
		end
		if perk.at ~= nil and effects == 0 then
			table.insert(errors, `{path}: a milestone needs at least one effect`)
		end
	end
	return errors
end

return RebirthPerks
