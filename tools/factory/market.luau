--!strict
-- The market brief (#294): docs/market/market.yaml says how hot each genre is (heat 1-5 with
-- the date of its evidence), which mechanics are rising and which loops are saturated, as of a
-- date. `factory ideas` reads it to rank and refuse drafts. Genres and mechanics only: the
-- brief never names a game to copy. Errors name the field, like the spec checks.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Schema = require("./schema")

local Market = {}

Market.PATH = "docs/market/market.yaml"
Market.SCHEMA = serde.decode("json", fs.readFile("tools/factory/market.schema.json"))

-- Schema errors, then cross-field ones: one entry per genre, no evidence dated after `as_of`,
-- and no mechanic both rising and saturated.
function Market.check(brief: any): { string }
	local errors = Schema.validate(Market.SCHEMA, brief)
	if #errors > 0 then
		return errors
	end
	local seen = {}
	for i, entry in brief.genres do
		if seen[entry.genre] then
			table.insert(errors, `genres[{i}].genre: {entry.genre} is listed twice`)
		end
		seen[entry.genre] = true
		-- ISO dates compare as strings.
		if entry.evidence_date > brief.as_of then
			table.insert(errors, `genres[{i}].evidence_date: is after as_of {brief.as_of}`)
		end
	end
	for i, mechanic in brief.rising_mechanics do
		for _, loop in brief.saturated_loops do
			if string.lower(mechanic) == string.lower(loop) then
				table.insert(errors, `rising_mechanics[{i}]: {mechanic} is also saturated`)
			end
		end
	end
	return errors
end

-- Reads and checks a brief; returns it, or nil and the errors.
function Market.load(path: string?): (any, { string })
	local brief = serde.decode("yaml", fs.readFile(path or Market.PATH))
	local errors = Market.check(brief)
	return if #errors == 0 then brief else nil, errors
end

-- A genre's heat, or nil when the brief does not rate it.
function Market.heat(brief: any, genre: string): number?
	for _, entry in brief.genres do
		if entry.genre == genre then
			return entry.heat
		end
	end
	return nil
end

return Market
