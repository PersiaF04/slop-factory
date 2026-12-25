--!strict
-- A shipped game's results record (#487): docs/retros/<slug>.yaml holds its template, the
-- genre heat at launch, ad spend and cost per player, D1/D7 retention, average session, Robux
-- per visit, the onboarding funnel step (docs/analytics.md) where most players dropped, and
-- the verdict, plus `factory_change`: at least one change to the factory it led to. Errors name
-- the field, like the spec and market checks.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Schema = require("./schema")

local Retro = {}

Retro.DIR = "docs/retros"
Retro.SCHEMA = serde.decode("json", fs.readFile("tools/factory/retro.schema.json"))

-- A factory_change target: a template, a genre benchmark, the market brief or the #295 bar.
local function isFactoryPart(target: string): boolean
	local template = string.match(target, "^templates/([%w_]+)$")
	local genre = string.match(target, "^docs/benchmarks/([%w_]+)%.yaml$")
	return target == "bar"
		or target == "docs/market/market.yaml" and fs.isFile(target)
		or template ~= nil and fs.isDir(target)
		or genre ~= nil and fs.isFile(target)
end

-- Schema errors, then cross-field ones: the template exists, the slug matches the file name
-- (when given), D7 retention is never above D1 and every factory_change targets the factory.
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
	for index, item in record.factory_change do
		if not isFactoryPart(item.target) then
			local want =
				"templates/<name>, docs/benchmarks/<genre>.yaml, docs/market/market.yaml or bar"
			table.insert(errors, `factory_change[{index}].target: {item.target} is not {want}`)
		end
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
	-- One lesson for the factory (more can be added to the file by hand).
	local target, change, ref =
		ask("factory_change.target"), ask("factory_change.change"), ask("factory_change.ref")
	record.factory_change = if target
			or change
			or ref
		then { { target = target, change = change, ref = ref } }
		else {}
	return record, Retro.check(record, spec.slug)
end

local function pct(x: number): string
	return `{math.floor(x * 1000 + 0.5) / 10}%`
end

-- The trend line per template: D7 retention of its first game against its latest.
local function trend(games: { any }): string
	if #games < 2 then
		return "one game, no trend yet"
	end
	local first, last = games[1].d7_retention, games[#games].d7_retention
	local word = if last > first
		then "getting closer"
		elseif last < first then "drifting away"
		else "flat"
	return `D7 {pct(first)} -> {pct(last)} over {#games} games: {word}`
end

-- docs/retros/README.md: every game in launch order with its verdict and key numbers, then
-- the trend per template ("are the hits getting closer?").
function Retro.board(records: { [string]: any }): string
	local list = {}
	for _, record in records do
		table.insert(list, record)
	end
	table.sort(list, function(a, b)
		return if a.launched == b.launched then a.slug < b.slug else a.launched < b.launched
	end)
	local lines = {
		"# Retro scoreboard\n",
		"Generated by `lune run tools/factory/retroboard`; do not edit. One row per `docs/retros/<slug>.yaml` (#487).\n",
		"| Game | Template | Launched | Verdict | D1 | D7 | Session (min) | Robux/visit | Cost/player | Dropped at |",
		"| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |",
	}
	local byTemplate, names = {}, {}
	for _, r in list do
		table.insert(
			lines,
			`| \`{r.slug}\` | {r.template} | {r.launched} | {r.verdict} | {pct(r.d1_retention)} | {pct(
				r.d7_retention
			)} | {r.avg_session_minutes} | {r.robux_per_visit} | \${r.cost_per_player_usd} | {r.drop_step} |`
		)
		if not byTemplate[r.template] then
			byTemplate[r.template] = {}
			table.insert(names, r.template)
		end
		table.insert(byTemplate[r.template], r)
	end
	if #list == 0 then
		table.insert(lines, "| _no shipped games yet_ | | | | | | | | | |")
	end
	table.sort(names)
	table.insert(lines, "\n## Trend per template\n")
	for _, name in names do
		table.insert(lines, `- **{name}**: {trend(byTemplate[name])}`)
	end
	if #names == 0 then
		table.insert(lines, "No trend until a game ships.")
	end
	return table.concat(lines, "\n") .. "\n"
end

return Retro
