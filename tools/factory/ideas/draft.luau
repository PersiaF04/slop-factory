--!strict
-- `factory ideas`, step 2: turn a hook into a draft spec. Starts from an existing game of the
-- same template (a known-valid loop), then makes it its own: invented names for the game and
-- for everything with an id, a new theme, the hook as uniqueMechanic, and loop numbers moved.
-- Seeded from the hook text, so the same inputs always draft the same spec.
local Draft = {}

local SYLLABLES = { "ba", "do", "fi", "ka", "lu", "me", "no", "pi", "ro", "su", "ta", "vo", "ze" }

-- Small LCG: deterministic across machines, unlike math.random.
local function rng(text: string): () -> number
	local state = 7
	for index = 1, #text do
		state = (state * 31 + string.byte(text, index)) % 2147483647
	end
	return function()
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
end

local function word(roll: () -> number): string
	local parts = {}
	for _ = 1, 2 + math.floor(roll() * 2) do
		table.insert(parts, SYLLABLES[1 + math.floor(roll() * #SYLLABLES)])
	end
	local text = table.concat(parts)
	return string.upper(string.sub(text, 1, 1)) .. string.sub(text, 2)
end

local function colour(roll: () -> number): string
	return string.format("#%06x", math.floor(roll() * 0xffffff))
end

-- Names items that have an id and scales numbers of 2 or more (never ids) down by `factor`:
-- shrinking keeps schema maximums and cross-field order (costs rising, lasts < every). Whole
-- numbers stay whole, decimals keep two places; rates, chances and 0/1 stay as they are.
local function remake(value: any, key: any, roll: () -> number, factor: number): any
	if type(value) == "number" and key ~= "id" and value >= 2 then
		local scaled = value * factor
		return if value % 1 == 0
			then math.floor(scaled + 0.5)
			else tonumber(string.format("%.2f", scaled))
	elseif type(value) ~= "table" then
		return value
	end
	-- Sorted keys: names are drawn in the same order on every machine.
	local keys = {}
	for childKey in value do
		table.insert(keys, childKey)
	end
	table.sort(keys, function(a, b)
		return tostring(a) < tostring(b)
	end)
	local copy = {}
	for _, childKey in keys do
		local child = value[childKey]
		-- Pass perks and grants are tuned against framework limits, and island heights and
		-- gravity are structural (#977: y must stay 2000+), so they keep their numbers.
		copy[childKey] = remake(
			child,
			childKey,
			roll,
			if childKey == "monetization" or childKey == "island" then 1 else factor
		)
	end
	if type(value.id) == "string" and type(value.name) == "string" then
		copy.name = `{word(roll)} {word(roll)}`
	end
	return copy
end

function Draft.make(base: any, mechanic: string): any
	local roll = rng(mechanic)
	local spec = remake(base, nil, roll, 0.5 + roll() * 0.2)
	spec.name = `{word(roll)} {word(roll)}`
	spec.slug = string.lower((string.gsub(spec.name, " ", "-")))
	spec.uniqueMechanic = mechanic
	spec.theme = { primary = colour(roll), accent = colour(roll) }
	spec.publish, spec.assets = nil, nil
	return spec
end

return Draft
