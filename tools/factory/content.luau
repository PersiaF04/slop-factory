--!strict
-- Content lint (#206): every player-facing text of a game (the spec's strings, which feed UI
-- text and voice lines, and the trailer's captions) must stay within its audience tier.
-- Returns field-path errors such as `name: "Blood Run" needs teen, game is all-ages`.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Audience = require("./audience")
local Plan = require("../trailer/plan")

local Content = {}

Content.WORDS = serde.decode("json", fs.readFile("tools/factory/content.json"))

-- Fields that are never shown to players: ids, enum values (`kind`, a badge's `on`) and colours.
local SKIP = {
	slug = true,
	id = true,
	kind = true,
	on = true,
	template = true,
	audience = true,
	primary = true,
	accent = true,
}

local function collect(value: any, path: string, out: { { path: string, text: string } })
	if type(value) == "string" then
		table.insert(out, { path = path, text = value })
	elseif type(value) == "table" then
		for key, child in value do
			if not SKIP[key] then
				local sub = if type(key) == "number" then `{path}[{key}]` else `{path}.{key}`
				collect(child, if path == "" then tostring(key) else sub, out)
			end
		end
	end
end

-- Every player-facing text with its field path; trailer captions as trailer.shots[i].
function Content.texts(spec: any): { { path: string, text: string } }
	local out = {}
	collect(spec, "", out)
	for index, shot in Plan.build(spec).shots do
		table.insert(out, { path = `trailer.shots[{index}]`, text = shot.text })
	end
	table.sort(out, function(a, b)
		return a.path < b.path
	end)
	return out
end

-- The lowest tier a text needs, and the word that needs it.
function Content.needs(text: string): (string, string?)
	local needed, because = Audience.DEFAULT, nil
	for word in string.gmatch(string.lower(text), "%a+") do
		for tier, words in Content.WORDS do
			if
				type(words) == "table"
				and table.find(words, word)
				and not Audience.allows(needed, tier)
			then
				needed, because = tier, word
			end
		end
	end
	return needed, because
end

function Content.check(spec: any): { string }
	local tier = Audience.of(spec)
	local game = if tier then tier.id else Audience.DEFAULT
	local errors = {}
	for _, entry in Content.texts(spec) do
		local needed, word = Content.needs(entry.text)
		if not Audience.allows(game, needed) then
			table.insert(
				errors,
				`{entry.path}: "{entry.text}" needs {needed} ("{word}"), game is {game}`
			)
		end
	end
	return errors
end

return Content
