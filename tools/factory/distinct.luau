--!strict
-- Distinctness gate (docs/decisions.md): Roblox penalises near-identical experiences, so a pair
-- of games scoring LIMIT or more fails; ship one of them as a mode of the other instead. Titles
-- and asset sets are checked on their own too (growth rec 1): a pair whose title words or asset
-- ids overlap LIMIT or more fails even when the loops differ. `report` lists every pair's parts.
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

-- Lowercase title words of three letters or more.
local function titleWords(spec: any): { [string]: boolean }
	local words = {}
	for word in string.gmatch(string.lower(tostring(spec.name or "")), "%a%a%a+") do
		words[word] = true
	end
	return words
end

-- Every asset id or path a spec's `assets` block names (nil when it has none).
local function assetSet(spec: any): { [string]: boolean }?
	if type(spec.assets) ~= "table" then
		return nil
	end
	local tokens = { loop = {}, words = {} }
	collect(spec.assets, "", tokens)
	local set = {}
	for token in tokens.loop do
		set[string.match(token, "=(.*)$") or token] = true
	end
	for token in tokens.words do
		if string.find(token, "=", 1, true) then
			set[string.match(token, "=(.*)$")] = true
		end
	end
	return if next(set) then set else nil
end

export type Parts = { loop: number, words: number, title: number, assets: number? }

-- Each similarity on its own, 0 to 1; assets only when both specs name some.
function Distinct.parts(a: any, b: any): Parts
	local fa, fb = features(a), features(b)
	local sa, sb = assetSet(a), assetSet(b)
	return {
		loop = jaccard(fa.loop, fb.loop),
		words = jaccard(fa.words, fb.words),
		title = if next(titleWords(a)) and next(titleWords(b))
			then jaccard(titleWords(a), titleWords(b))
			else 0,
		assets = if sa and sb then jaccard(sa, sb) else nil,
	}
end

-- Mean of the loop and words similarities, 0 to 1.
function Distinct.score(a: any, b: any): number
	local parts = Distinct.parts(a, b)
	return (parts.loop + parts.words) / 2
end

local function sortedSlugs(games: { [string]: any }): { string }
	local slugs = {}
	for slug in games do
		table.insert(slugs, slug)
	end
	table.sort(slugs)
	return slugs
end

local function pct(value: number?): string
	return if value then `{math.floor(value * 100)}%` else "n/a"
end

-- One line per pair, most alike first: the score and each part.
function Distinct.report(games: { [string]: any }): { string }
	local rows = {}
	local slugs = sortedSlugs(games)
	for i, first in slugs do
		for j = i + 1, #slugs do
			local p = Distinct.parts(games[first], games[slugs[j]])
			local score = (p.loop + p.words) / 2
			local text = `{first} ~ {slugs[j]}: {pct(score)} (loop {pct(p.loop)}, words {pct(
				p.words
			)}, ` .. `title {pct(p.title)}, assets {pct(p.assets)})`
			table.insert(rows, { score = score, text = text })
		end
	end
	table.sort(rows, function(x, y)
		return if x.score == y.score then x.text < y.text else x.score > y.score
	end)
	local out = {}
	for _, row in rows do
		table.insert(out, row.text)
	end
	return out
end

-- Returns one error per pair of games at or past LIMIT, sorted by slug.
function Distinct.check(games: { [string]: any }): { string }
	local slugs = sortedSlugs(games)
	local errors = {}
	for i, first in slugs do
		for j = i + 1, #slugs do
			local second = slugs[j]
			local parts = Distinct.parts(games[first], games[second])
			local score = (parts.loop + parts.words) / 2
			if parts.title >= Distinct.LIMIT then
				table.insert(errors, `{second}: title {pct(parts.title)} like {first}'s; rename it`)
			end
			if (parts.assets or 0) >= Distinct.LIMIT then
				local shared = pct(parts.assets)
				table.insert(errors, `{second}: assets {shared} shared with {first}; make its own`)
			end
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
