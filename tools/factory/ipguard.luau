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

-- One error per blocked match, naming the field and the entry it is too close to.
function IpGuard.check(spec: any, blocklist: { string }): { string }
	local found, errors = {}, {}
	strings(spec, "", found)
	for _, field in found do
		for _, run in runs(field.text) do
			for _, entry in blocklist do
				if near(run, entry) then
					table.insert(
						errors,
						`{field.path}: "{field.text}" is too close to "{entry}" (IP guard)`
					)
				end
			end
		end
	end
	table.sort(errors)
	return errors
end

return IpGuard
