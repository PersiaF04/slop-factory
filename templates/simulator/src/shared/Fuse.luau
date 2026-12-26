--!strict
-- Fuse machine (#888): `fuse.count` duplicates of one critter fuse into a rarer `form` and pay
-- `fuse.shards` Wind Shards (the Enchant altar's sink). Pure rules over the save's
-- `inventory` (uid -> { id, equipped, form? }); the server calls them.
--
-- Contract: remote `FuseCritter` carries a list of `fuse.count` uids, all the same critter id;
-- the server consumes them, sets `.form` on a kept uid (the critter id never changes — a
-- form is a finish, like Workshop.SHINY is to a part), and pays `fuse.shards` of the
-- `Shards` currency. `form` multiplies the critter's power by the form's `power`.

local Fuse = {}

Fuse.FORMS = { "golden", "storm_charged" }

Fuse.TEXT = {
	title = "Fuse Machine",
	need = "Fuse %d of a kind",
	fused = "%s is now %s!",
	shards = "+%d Wind Shards",
}

-- What is wrong with a `fuse:` spec block (empty when it is fine): at least two in, a shard
-- payout, unique forms in known ids whose chances total 1, each with a power above 1.
-- `context` is the whole spec: `shards` pays `Shards`, so that currency must exist, and
-- `count` duplicates must fit in `inventory.capacity`.
function Fuse.validate(spec: any, context: any): { string }
	local errors = {}
	if type(spec.count) ~= "number" or spec.count < 2 then
		table.insert(errors, "count: needs a number of at least 2")
	elseif context and context.inventory and spec.count > context.inventory.capacity then
		table.insert(errors, "count: more than inventory capacity")
	end
	if type(spec.shards) ~= "number" or spec.shards < 0 then
		table.insert(errors, "shards: needs a number at least 0")
	elseif spec.shards > 0 and context and not table.find(context.currencies or {}, "Shards") then
		table.insert(errors, "shards: pays Shards, which is not in currencies")
	end
	local ids, chances = {}, 0
	for index, form in spec.forms or {} do
		local path = `forms[{index}]`
		if ids[form.id] then
			table.insert(errors, `{path}.id: duplicate {form.id}`)
		elseif not table.find(Fuse.FORMS, form.id) then
			table.insert(errors, `{path}.id: unknown {form.id}`)
		end
		ids[form.id] = true
		if type(form.chance) ~= "number" or form.chance <= 0 or form.chance > 1 then
			table.insert(errors, `{path}.chance: needs a number above 0 and at most 1`)
		elseif chances >= 1 then
			table.insert(errors, `{path}.chance: unreachable — earlier chances already total 1`)
		else
			chances += form.chance
		end
		if type(form.power) ~= "number" or form.power <= 1 then
			table.insert(errors, `{path}.power: needs a number above 1`)
		end
		if type(form.name) ~= "string" or #form.name == 0 then
			table.insert(errors, `{path}.name: needs text`)
		end
	end
	if #errors == 0 and math.abs(chances - 1) > 1e-6 then
		table.insert(errors, "forms: chances must add to 1")
	end
	return errors
end

-- Duplicates a player can fuse: critter id -> how many full sets of `fuse.count` they own
-- (form-finished critters count too — a Golden can climb to Storm-Charged).
function Fuse.fuseable(spec: any, data: any): { [string]: number }
	local owned = {}
	for _, item in data.inventory or {} do
		owned[item.id] = (owned[item.id] or 0) + 1
	end
	local sets = {}
	for id, count in owned do
		local n = math.floor(count / spec.count)
		if n > 0 then
			sets[id] = n
		end
	end
	return sets
end

-- Which form a fuse lands: the `chance` weights over spec.forms; `random` is the server's
-- injected die so the pick is deterministic in specs.
function Fuse.form(spec: any, random: () -> number): string
	local roll, mark = random(), 0
	for _, form in spec.forms do
		mark += form.chance
		if roll <= mark then
			return form.id
		end
	end
	return spec.forms[#spec.forms].id -- rounding drift lands on the rarest
end

-- One fuse's power for a critter of `base`: the form multiplies it.
function Fuse.power(spec: any, formId: string, base: number): number
	for _, form in spec.forms do
		if form.id == formId then
			return base * form.power
		end
	end
	return base
end

return Fuse
