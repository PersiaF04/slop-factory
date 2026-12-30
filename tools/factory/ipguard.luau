--!strict
-- IP guard (docs/decisions.md): anime-inspired, never anime-derived. Every string in a spec
-- (names, units, moves, places, voice lines, captions) is checked word run by word run against
-- tools/factory/ip-blocklist.txt, ignoring case, spaces and punctuation, and allowing a typo or
-- two in longer entries so "Kame Hamehaa" still fails.
local IpGuard = {}

-- Lowercase letters and digits only: "Yu-Gi-Oh" and "yu gi oh" both become "yugioh".
local function squash(text: string): string
	return (string.gsub(string.lower(text), "[^%w]", ""))
end

function IpGuard.parse(text: string): { string }
	local entries = {}
	for line in string.gmatch(text, "[^\n]+") do
		if not string.match(line, "^%s*#") then
			for entry in string.gmatch(line, "[^,]+") do
				local key = squash(entry)
				if key ~= "" then
					table.insert(entries, key)
				end
			end
		end
	end
	return entries
end

local function distance(a: string, b: string, limit: number): number
	if math.abs(#a - #b) > limit then
		return limit + 1
	end
	local previous = {}
	for j = 0, #b do
		previous[j] = j
	end
	for i = 1, #a do
		local current = { [0] = i }
		for j = 1, #b do
			local cost = if string.byte(a, i) == string.byte(b, j) then 0 else 1
			current[j] = math.min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
		end
		previous = current
	end
	return previous[#b]
end

-- Short entries must match exactly; 5+ letters allow one edit, 9+ allow two.
local function near(candidate: string, entry: string): boolean
	local limit = if #entry >= 9 then 2 elseif #entry >= 5 then 1 else 0
	return distance(candidate, entry, limit) <= limit
end

-- Runs of one to four consecutive words, squashed.
local function runs(text: string): { string }
	local words, out = {}, {}
	for word in string.gmatch(text, "[%w']+") do
		table.insert(words, squash(word))
	end
	for i = 1, #words do
		local joined = ""
		for j = i, math.min(i + 3, #words) do
			joined ..= words[j]
			table.insert(out, joined)
		end
	end
	return out
end

local function strings(value: any, path: string, out: { { path: string, text: string } })
	if type(value) == "table" then
		for key, inner in value do
			if not (path == "" and (key == "publish" or key == "assets")) then
				strings(inner, if path == "" then tostring(key) else `{path}.{key}`, out)
			end
		end
	elseif type(value) == "string" then
		table.insert(out, { path = path, text = value })
	end
end

-- Squashed word runs checked against the same blocklist always match the same
-- entries, and callers re-check overlapping text (Cast.generate re-rolls against
-- one blocklist, spec fields repeat phrases), so memoize the hits per run. Weak
-- keys let the cache die with its blocklist; the count guard drops it if a
-- caller mutates the blocklist in place between checks.
type RunCache = { count: number, hits: { [string]: { string } } }
local memo = setmetatable({} :: { [{ string }]: RunCache }, { __mode = "k" })

local function matches(run: string, blocklist: { string }): { string }
	local cache = memo[blocklist]
	if cache == nil or cache.count ~= #blocklist then
		cache = { count = #blocklist, hits = {} }
		memo[blocklist] = cache
	end
	local hits = cache.hits[run]
	if hits == nil then
		hits = {}
		for _, entry in blocklist do
			if near(run, entry) then
				table.insert(hits, entry)
			end
		end
		cache.hits[run] = hits
	end
	return hits
end

-- One error per blocked match, naming the field and the entry it is too close to.
function IpGuard.check(spec: any, blocklist: { string }): { string }
	local found, errors = {}, {}
	strings(spec, "", found)
	for _, field in found do
		for _, run in runs(field.text) do
			for _, entry in matches(run, blocklist) do
				table.insert(
					errors,
					`{field.path}: "{field.text}" is too close to "{entry}" (IP guard)`
				)
			end
		end
	end
	table.sort(errors)
	return errors
end

export type Form = { name: string, hair: string, aura: string }

-- Form recipes from tools/factory/ip-forms.txt.
function IpGuard.parseForms(text: string): { Form }
	local forms = {}
	for line in string.gmatch(text, "[^\n]+") do
		local name, hair, aura = string.match(line, "^([^#:]+):%s*hair (#%x+),%s*aura (#%x+)")
		if name and hair and aura then
			table.insert(forms, { name = name, hair = hair, aura = aura })
		end
	end
	return forms
end

local function rgb(hex: string): (number, number, number)
	local value = tonumber(string.sub(hex, 2, 7), 16) or 0
	return value // 65536, value // 256 % 256, value % 256
end

-- Colours closer than this (straight-line RGB distance, 0-441) count as the same.
IpGuard.COLOUR_DISTANCE = 80

local function close(a: string, b: string): boolean
	local r1, g1, b1 = rgb(a)
	local r2, g2, b2 = rgb(b)
	return math.sqrt((r1 - r2) ^ 2 + (g1 - g2) ^ 2 + (b1 - b2) ^ 2) < IpGuard.COLOUR_DISTANCE
end

local function palettes(value: any, path: string, out: { { path: string, palette: any } })
	if type(value) ~= "table" then
		return
	end
	local palette = value.palette
	if
		type(palette) == "table"
		and type(palette.hair) == "string"
		and type(palette.aura) == "string"
	then
		table.insert(out, { path = `{path}.palette`, palette = palette })
	end
	for key, inner in value do
		palettes(inner, if path == "" then tostring(key) else `{path}.{key}`, out)
	end
end

-- One error per palette (any table with `palette.hair` and `palette.aura`, such as a
-- transformation tier) whose hair and aura are both near a known form's recipe.
function IpGuard.forms(spec: any, forms: { Form }): { string }
	local found, errors = {}, {}
	palettes(spec, "", found)
	for _, entry in found do
		for _, form in forms do
			if close(entry.palette.hair, form.hair) and close(entry.palette.aura, form.aura) then
				table.insert(
					errors,
					`{entry.path}: hair and aura too close to the {form.name} (IP guard)`
				)
			end
		end
	end
	table.sort(errors)
	return errors
end

return IpGuard
