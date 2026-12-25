--!strict
-- Distinctness gate (docs/decisions.md): Roblox penalises near-identical experiences, so a pair
-- of games scoring LIMIT or more fails; ship one of them as a mode of the other instead.
local Distinct = {}
Distinct.LIMIT = 0.5

-- Identity and plumbing, not gameplay: a renamed copy must still look like a copy.
-- The comedy brief is writing flavour, not the loop, so it never makes two games look alike.
local SKIP =
	{ name = true, slug = true, saveVersion = true, publish = true, assets = true, comedy = true }

type Features = { loop: { [string]: boolean }, words: { [string]: boolean } }

-- Each scalar leaf becomes "path=value" (array indices dropped, so order doesn't hide a copy):
-- numbers and flags go to `loop`, strings to `words` with their lowercase words, so a reskin
-- that renames everything still shares its loop and a reworded copy still shares vocabulary.
local function collect(value: any, path: string, tokens: Features)
	if type(value) == "table" then
		for key, inner in value do
			local skip = (path == "" and SKIP[key]) or (key == "id" and type(inner) == "number")
			if not skip then
				local child = if type(key) == "number" then path else `{path}.{key}`
				collect(inner, child, tokens)
			end
		end
		return
	end
	if type(value) ~= "string" then
		tokens.loop[`{path}={value}`] = true
		return
	end
	tokens.words[`{path}={value}`] = true
	for word in string.gmatch(string.lower(value), "%a%a%a+") do
		tokens.words[word] = true
	end
end

local function features(spec: any): Features
	local tokens = { loop = {}, words = {} }
	collect(spec, "", tokens)
	tokens.loop[`template={spec.template}`] = true
	return tokens
end

-- Jaccard similarity of two token sets, 0 (nothing shared) to 1 (identical).
local function jaccard(fa: { [string]: boolean }, fb: { [string]: boolean }): number
	local shared, total = 0, 0
	for token in fa do
		total += 1
		shared += if fb[token] then 1 else 0
	end
	for token in fb do
		total += if fa[token] then 0 else 1
	end
	return if total == 0 then 1 else shared / total
end

-- Mean of the loop and words similarities, 0 to 1.
function Distinct.score(a: any, b: any): number
	local fa, fb = features(a), features(b)
	return (jaccard(fa.loop, fb.loop) + jaccard(fa.words, fb.words)) / 2
end

-- Returns one error per pair of games at or past LIMIT, sorted by slug.
function Distinct.check(games: { [string]: any }): { string }
	local slugs = {}
	for slug in games do
		table.insert(slugs, slug)
	end
	table.sort(slugs)
	local errors = {}
	for i, first in slugs do
		for j = i + 1, #slugs do
			local second = slugs[j]
			local score = Distinct.score(games[first], games[second])
			if score >= Distinct.LIMIT then
				table.insert(
					errors,
					`{second}: {math.floor(score * 100)}% like {first} (limit {Distinct.LIMIT * 100}%); `
						.. `ship it as a mode of {first} instead`
				)
			end
		end
	end
	return errors
end

return Distinct
