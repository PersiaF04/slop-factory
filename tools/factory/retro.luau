--!strict
-- A shipped game's results record (#487): docs/retros/<slug>.yaml holds its template, the
-- genre heat at launch, ad spend and cost per player, D1/D7 retention, average session, Robux
-- per visit, the onboarding funnel step (docs/analytics.md) where most players dropped, and
-- the verdict. Errors name the field, like the spec and market checks.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Schema = require("./schema")

local Retro = {}

Retro.DIR = "docs/retros"
Retro.SCHEMA = serde.decode("json", fs.readFile("tools/factory/retro.schema.json"))

-- Schema errors, then cross-field ones: the template exists, the slug matches the file name
-- (when given) and D7 retention is never above D1.
function Retro.check(record: any, slug: string?): { string }
	local errors = Schema.validate(Retro.SCHEMA, record)
	if #errors > 0 then
		return errors
	end
	if not fs.isDir(`templates/{record.template}`) then
		table.insert(errors, `template: unknown template {record.template}`)
	end
	if slug and record.slug ~= slug then
		table.insert(errors, `slug: {record.slug} does not match the file name {slug}`)
	end
	if record.d7_retention > record.d1_retention then
		table.insert(errors, "d7_retention: is above d1_retention")
	end
	return errors
end

-- Reads and checks every `<slug>.yaml` in `dir`; returns the records by slug and the errors,
-- each prefixed with its file.
function Retro.loadAll(dir: string?): ({ [string]: any }, { string })
	local root = dir or Retro.DIR
	local records, errors = {}, {}
	if not fs.isDir(root) then
		return records, errors
	end
	for _, file in fs.readDir(root) do
		local slug = string.match(file, "^(.+)%.yaml$")
		if slug then
			local record = serde.decode("yaml", fs.readFile(`{root}/{file}`))
			local found = Retro.check(record, slug)
			for _, message in found do
				table.insert(errors, `{file}: {message}`)
			end
			records[slug] = if #found == 0 then record else nil
		end
	end
	return records, errors
end

-- Fields filled before asking: the template from the spec, heat from the market brief, and
-- D1/D7 and Robux per visit (ARPDAU stands in) from Open Cloud analytics when pulled.
Retro.ASKED = {
	"launched",
	"ad_spend_usd",
	"cost_per_player_usd",
	"d1_retention",
	"d7_retention",
	"avg_session_minutes",
	"robux_per_visit",
	"drop_step",
	"verdict",
}

-- Builds a record for `factory retro`: `pulled` is Query.fetch's result (or nil without a
-- key) and `ask(field)` the manual-entry prompt for every field still unknown.
function Retro.draft(
	spec: any,
	market: any,
	pulled: any?,
	ask: (field: string) -> string?
): (any, { string })
	local record: any = { slug = spec.slug, template = spec.template }
	for _, entry in (market and market.genres) or {} do
		if entry.genre == spec.template then
			record.heat_at_launch = entry.heat
		end
	end
	local got = pulled or {}
	record.d1_retention, record.d7_retention, record.robux_per_visit = got.d1, got.d7, got.arpdau
	for _, field in Retro.ASKED do
		if record[field] == nil then
			local answer = ask(field)
			local kind = Retro.SCHEMA.properties[field].type
			record[field] = if kind == "number" then tonumber(answer) else answer
		end
	end
	return record, Retro.check(record, spec.slug)
end

return Retro
