--!strict
-- `factory approve <draft-slug>`: re-checks an idea draft against today's games (schema, the
-- distinctness gate, the IP guard and the content lint), then moves it to games/<slug>/ and
-- generates the game. A refused draft stays where it was.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Budget = require("../budget")
local Content = require("../content")
local Distinct = require("../distinct")
local Generate = require("../generate")
local IpGuard = require("../ipguard")
local Spec = require("../spec")

local Approve = {}

local BLOCKLIST = IpGuard.parse(fs.readFile("tools/factory/ip-blocklist.txt"))
local FORMS = IpGuard.parseForms(fs.readFile("tools/factory/ip-forms.txt"))

-- The draft's spec, or nil and every gate's errors. games: slug -> spec of games/ today.
function Approve.check(text: string, games: { [string]: any }): (any, { string })
	local template = string.match(text, "\ntemplate:%s*([%w_]+)") or ""
	local spec, errors = Spec.parse(text, template)
	if not spec then
		return nil, errors
	end
	errors = IpGuard.check(spec, BLOCKLIST)
	table.move(IpGuard.forms(spec, FORMS), 1, math.huge, #errors + 1, errors)
	table.move(Content.check(spec), 1, math.huge, #errors + 1, errors)
	local slugs = {}
	for slug in games do
		table.insert(slugs, slug)
	end
	table.sort(slugs)
	for _, slug in slugs do
		local score = Distinct.score(spec, games[slug])
		if slug == spec.slug then
			table.insert(errors, `slug: games/{slug} already exists`)
		elseif score >= Distinct.LIMIT then
			table.insert(errors, `{math.floor(score * 100)}% like {slug}; make it more distinct`)
		end
	end
	return if #errors == 0 then spec else nil, errors
end

-- Approves drafts/<slug> into gamesFolder; returns the notes and whether it was approved.
-- Refused while factory.yaml's cadence limit of published games still lack a kill or scale
-- verdict (retros: the records folder, default docs/retros).
function Approve.main(
	slug: string,
	drafts: string,
	gamesFolder: string,
	retros: string?
): ({ string }, boolean)
	local draft = `{drafts}/{slug}/spec.yaml`
	if not fs.isFile(draft) then
		return { `no draft {draft}` }, false
	end
	local games = {}
	for _, name in fs.readDir(gamesFolder) do
		local path = `{gamesFolder}/{name}/spec.yaml`
		if fs.isFile(path) then
			games[name] = serde.decode("yaml", fs.readFile(path))
		end
	end
	-- The review header told the owner to move it by hand; approve does that, so drop it.
	local text = string.gsub(fs.readFile(draft), "^# Draft by factory ideas[^\n]*\n#[^\n]*\n", "")
	local spec, errors = Approve.check(text, games)
	if not spec then
		table.insert(errors, 1, `{draft} stays a draft:`)
		return errors, false
	end
	local waiting = Budget.inIteration(games, Budget.retros(retros))
	if #waiting >= Budget.maxLive() then
		return {
			`{draft} stays a draft:`,
			`{#waiting} published games still iterating (limit {Budget.maxLive()}): `
				.. `{table.concat(waiting, ", ")}; give each a kill or scale verdict first`,
		},
			false
	end
	local folder = `{gamesFolder}/{spec.slug}`
	fs.writeDir(folder)
	fs.writeFile(`{folder}/spec.yaml`, text)
	local notes = { `moved {draft} to {folder}/spec.yaml` }
	for name, content in Generate.files(spec.template, spec, `{folder}/spec.yaml`) do
		fs.writeFile(`{folder}/{name}`, content)
		table.insert(notes, `wrote {folder}/{name}`)
	end
	fs.removeDir(`{drafts}/{slug}`)
	return notes, true
end

return Approve
