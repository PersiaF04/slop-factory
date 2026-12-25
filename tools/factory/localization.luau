--!strict
-- Localization table from a game spec: every player-facing string (each `name` field, at any
-- depth) becomes a row keyed by its English source, which is what Roblox automatic translation
-- matches. Hand-written overrides come from the spec's `translations` map:
--   translations: { "Glowbean": { es: "Frijol brillante" } }
-- The CSV is Roblox's LocalizationTable format, which Rojo builds into a LocalizationTable.
local Localization = {}

local FIELDS = { name = true }

local function collect(value: any, out: { [string]: boolean })
	if type(value) ~= "table" then
		return
	end
	for key, child in value do
		if FIELDS[key] and type(child) == "string" and child ~= "" then
			out[child] = true
		elseif key ~= "translations" then
			collect(child, out)
		end
	end
end

-- Sorted, unique player-facing source strings of a spec.
function Localization.sources(spec: any): { string }
	local found = {}
	collect(spec, found)
	local list = {}
	for source in found do
		table.insert(list, source)
	end
	table.sort(list)
	return list
end

local function cell(text: string): string
	if string.find(text, '[,"\r\n]') then
		return '"' .. string.gsub(text, '"', '""') .. '"'
	end
	return text
end

-- The CSV text plus errors for overrides that name no source string (typos) or bad locales.
function Localization.csv(spec: any): (string, { string })
	local sources, errors = Localization.sources(spec), {}
	local overrides = spec.translations or {}
	local known, locales = {}, {}
	for _, source in sources do
		known[source] = true
	end
	for source, byLocale in overrides do
		if not known[source] then
			table.insert(errors, `translations.{source}: not a player-facing string in this spec`)
			continue
		end
		for locale in byLocale do
			if not string.match(locale, "^%l%l$") and not string.match(locale, "^%l%l%-%u%u$") then
				table.insert(
					errors,
					`translations.{source}.{locale}: not a locale like es or pt-BR`
				)
			elseif not table.find(locales, locale) then
				table.insert(locales, locale)
			end
		end
	end
	table.sort(locales)
	table.sort(errors)
	local lines =
		{ table.concat({ "Key", "Source", "Context", "Example", table.unpack(locales) }, ",") }
	for _, source in sources do
		local row = { "", cell(source), "", "" }
		for _, locale in locales do
			table.insert(row, cell((overrides[source] or {})[locale] or ""))
		end
		table.insert(lines, table.concat(row, ","))
	end
	return table.concat(lines, "\n") .. "\n", errors
end

-- Hard-coded UI text in client source: `Text = "..."` (also .Text, PlaceholderText) whose
-- literal, with `{...}` interpolations removed, still contains a letter. Returns line numbers.
function Localization.hardcoded(source: string): { number }
	local lines, number = {}, 0
	for line in string.gmatch(source .. "\n", "(.-)\n") do
		number += 1
		local quote, literal = string.match(line, 'Text%s*=%s*(["`])(.-)%1')
		if quote and string.find((string.gsub(literal, "%b{}", "")), "%a") then
			table.insert(lines, number)
		end
	end
	return lines
end

return Localization
