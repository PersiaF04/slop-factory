-- Rules.goals' index row (#1756): the 10 Hz goal rail no longer scans every spec
-- collectible per call — it counts the held set against a per-config id set. This scripted
-- session proves the queue is byte-identical to the recount it replaced after every
-- mutation, including the same-tick and in-place edges a keyed cache would serve stale.

local Config = require("../templates/simulator/src/shared/Config")
local Rules = require("../templates/simulator/src/shared/Rules")

-- The recount as it ran before the change: every spec row, every call.
local function recount(pets: { [any]: any }): (number, number)
	local found, total = 0, #Config.collection.collectibles
	for _, pet in Config.collection.collectibles do
		found += if pets[pet.id] then 1 else 0
	end
	return found, total
end

-- The queue serialized row by row: id, text, progress and the count behind it.
local function snapshot(queue: { any }): string
	local rows = {}
	for _, goal in queue do
		table.insert(
			rows,
			`{goal.id}|{goal.text}|{goal.progress}|{goal.have or ""}|{goal.need or ""}`
		)
	end
	return table.concat(rows, "\n")
end

return function(t)
	t.test("the index row matches a fresh recount after every scripted mutation", function()
		local seen =
			{ balance = 0, rebirths = 0, unlocked = {}, pets = {}, hatched = 0, upgrade = 0 }
		local ids = {}
		for _, pet in Config.collection.collectibles do
			table.insert(ids, pet.id)
		end
		local function check(label: string)
			local queue = Rules.goals(Config, seen)
			local found, total = recount(seen.pets)
			local index = queue[#queue]
			if found < total then
				t.expect(index.id == "index", `{label}: last row is the index goal`)
				t.expect(
					index.text == string.format(Rules.GOAL_TEXT.index, found, total)
						and index.progress == found / total,
					`{label}: {index.text}`
				)
			else
				t.expect(index.id ~= "index", `{label}: full index leaves no index goal`)
			end
			-- The 10 Hz rail: repeat calls between mutations must be byte-identical.
			t.expect(
				snapshot(Rules.goals(Config, seen)) == snapshot(queue),
				`{label}: repeat tick drifted`
			)
		end

		check("before any hatch") -- the empty-inventory early-out
		seen.pets[ids[1]], seen.hatched = true, 1
		check("first hatch")
		seen.pets[ids[1]], seen.hatched = true, 2 -- a duplicate hatch: same key, more items
		check("duplicate hatch")
		seen.pets[ids[2]], seen.hatched = true, 3
		check("second species, same tick") -- mutated and read without a yield
		-- A 1-for-1 trade: a spec critter out, an event critter in. The set changes in
		-- place while `hatched` and the table identity both stay the same — a cache
		-- keyed on either would serve the stale found=2 here; the recount must read 1.
		seen.pets[ids[1]] = nil
		seen.pets.event_only = true
		check("trade swap at constant count")
		seen.pets[ids[3]], seen.hatched = true, 4
		check("hatch after trade")
		seen.pets[ids[4]] = false -- a falsy entry: the old lookup skipped it, so must this
		check("falsy entry")
		seen.pets[ids[1]], seen.pets[ids[4]] = true, true -- all four spec ids held
		check("index completes")
	end)

	t.test("repeat calls share the memoized id set without mutating it", function()
		local seen = { balance = 0, rebirths = 0, unlocked = {}, pets = {}, hatched = 0 }
		seen.pets[Config.collection.collectibles[1].id] = true
		local first = snapshot(Rules.goals(Config, seen))
		for _ = 1, 20 do
			t.expect(snapshot(Rules.goals(Config, seen)) == first, "memoized row drifted")
		end
	end)
end
