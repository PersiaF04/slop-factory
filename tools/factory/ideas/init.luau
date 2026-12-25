--!strict
-- `factory ideas`: ranks templates (rank.luau), drafts a spec per hook (draft.luau) and keeps
-- only drafts that pass the spec schema and the distinctness gate against every game and every
-- earlier draft. Drafts go to games/_drafts/ for the owner to approve; nothing is published.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Budget = require("../budget")
local Distinct = require("../distinct")
local Draft = require("./draft")
local Market = require("../market")
local Rank = require("./rank")
local Spec = require("../spec")

local Ideas = {}

Ideas.FOLDER = "games/_drafts"

-- games: slug -> spec for games/; market: the brief, if any. A hook built on one of its saturated
-- loops is skipped unless its uniqueMechanic says the twist. Returns the drafts in rank order
-- and a note per skipped hook.
function Ideas.run(
	trends: any,
	report: any?,
	games: { [string]: any },
	market: any?
): ({ any }, { string })
	local slugs, templates, bases = {}, {}, {}
	for slug, spec in games do
		table.insert(slugs, slug)
		templates[slug] = spec.template
	end
	table.sort(slugs)
	for _, slug in slugs do
		bases[templates[slug]] = bases[templates[slug]] or games[slug]
	end
	local drafts, notes, known = {}, {}, table.clone(games)
	for _, pick in Rank.pick(trends, report, templates, market) do
		for _, hook in pick.hooks do
			local base = bases[pick.template]
			local loop = market and Market.saturated(market, hook.mechanic)
			local draft = base and not loop and Draft.make(base, hook.mechanic)
			-- The spec trace: which brief and heat it was drafted against, for the dashboard.
			local heat = market and Market.heat(market, pick.template)
			if draft and heat then
				draft.market = { as_of = market.as_of, heat = heat }
			end
			local problem = if loop
				then `built on the saturated loop "{loop}": say the twist (but, instead, ...)`
				elseif base then nil
				else "no game to start from"
			if draft then
				problem = select(2, Spec.parse(serde.encode("yaml", draft), pick.template))[1]
				for _, slug in slugs do
					local score = Distinct.score(draft, known[slug])
					if not problem and (slug == draft.slug or score >= Distinct.LIMIT) then
						problem = `{math.floor(score * 100)}% like {slug}`
					end
				end
			end
			if problem then
				table.insert(notes, `skipped {pick.template} "{hook.mechanic}": {problem}`)
			else
				table.insert(drafts, draft)
				table.insert(slugs, draft.slug)
				known[draft.slug] = draft
			end
		end
	end
	return drafts, notes
end

-- Reads trends YAML, an optional report JSON, the market brief (when it exists) and games/;
-- writes each draft; returns the notes, budget warnings first (budget.luau). An invalid brief
-- stops it with the brief's errors.
function Ideas.main(
	trendsPath: string,
	reportPath: string?,
	folder: string,
	marketPath: string?
): { string }
	local brief = marketPath or Market.PATH
	local market = nil
	if fs.isFile(brief) then
		local errors
		market, errors = Market.load(brief)
		if not market then
			return { `{brief} is invalid:`, table.unpack(errors) }
		end
	end
	local games = {}
	for _, slug in fs.readDir("games") do
		local path = `games/{slug}/spec.yaml`
		if fs.isFile(path) then
			games[slug] = serde.decode("yaml", fs.readFile(path))
		end
	end
	local report = reportPath and serde.decode("json", fs.readFile(reportPath))
	local drafts, notes =
		Ideas.run(serde.decode("yaml", fs.readFile(trendsPath)), report, games, market)
	local warnings = Budget.warnings(Budget.retros(), Budget.caps(), market)
	table.move(notes, 1, #notes, #warnings + 1, warnings)
	notes = warnings
	for _, draft in drafts do
		fs.writeDir(`{folder}/{draft.slug}`)
		local header = `# Draft by factory ideas: review it, move it to games/{draft.slug}/, then run\n`
			.. `#   lune run tools/factory new {draft.template} games/{draft.slug}/spec.yaml\n`
		fs.writeFile(`{folder}/{draft.slug}/spec.yaml`, header .. serde.encode("yaml", draft))
		table.insert(notes, `wrote {folder}/{draft.slug}/spec.yaml`)
	end
	return notes
end

return Ideas
