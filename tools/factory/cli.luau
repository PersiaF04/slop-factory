-- Argument parsing for the factory CLI.

local Cli = {}

Cli.USAGE = "usage: lune run tools/factory <new|validate|assets|art> <template> <spec.yaml>\n"
	.. "       lune run tools/factory art <template> <spec.yaml> -- --init\n"
	.. "       lune run tools/factory art <slug>\n"
	.. "       lune run tools/factory ideas <trends.yaml> [report.json]"
	.. "\n       lune run tools/factory promo plan <spec.yaml>"
	.. "\n       lune run tools/factory market [market.yaml]"
	.. "\n       lune run tools/factory distinct"
	.. "\n       lune run tools/factory standout <slug>"
	.. "\n       lune run tools/factory init <template> <slug>"
	.. "\n       lune run tools/factory approve <draft-slug>"
	.. "\n       lune run tools/factory retro <slug> [-- --dry-run]"

-- For `ideas`, spec is the trends file and report the kill/keep job's output, if any.
-- For `art`, init asks for a starter art.yaml instead of an upload.
export type Command = {
	name: string,
	template: string,
	spec: string,
	report: string?,
	init: boolean?,
	dryRun: boolean?,
	prompts: boolean?,
}

function Cli.parse(args: { string }): (Command?, string?)
	local name, template, spec = args[1], args[2], args[3]
	if name == "ideas" then
		if template == nil or not string.match(template, "%.ya?ml$") then
			return nil, Cli.USAGE
		end
		return { name = name, template = "", spec = template, report = spec }, nil
	end
	-- `init` writes games/<slug>/spec.yaml; slugs are lowercase words joined by dashes.
	if name == "init" then
		if template == nil or spec == nil or not string.match(spec, "^[a-z0-9]+[a-z0-9%-]*$") then
			return nil, Cli.USAGE
		end
		return { name = name, template = template, spec = spec }, nil
	end
	-- `approve` moves games/_drafts/<slug> into games/; spec is the draft's slug.
	if name == "approve" then
		if
			template == nil
			or spec ~= nil
			or not string.match(template, "^[a-z0-9]+[a-z0-9%-]*$")
		then
			return nil, Cli.USAGE
		end
		return { name = name, template = "", spec = template }, nil
	end
	-- `retro` writes docs/retros/<slug>.yaml; --dry-run prints it instead.
	if name == "retro" then
		local dry = spec == "--dry-run"
		if
			template == nil
			or (spec ~= nil and not dry)
			or not string.match(template, "^[a-z0-9]+[a-z0-9%-]*$")
		then
			return nil, Cli.USAGE
		end
		return { name = name, template = "", spec = template, dryRun = dry }, nil
	end
	-- `standout` prints a Standout Games nomination draft for games/<slug> (a scale verdict).
	if name == "standout" then
		if
			template == nil
			or spec ~= nil
			or not string.match(template, "^[a-z0-9]+[a-z0-9%-]*$")
		then
			return nil, Cli.USAGE
		end
		return { name = name, template = "", spec = template }, nil
	end
	-- `distinct` prints every pair of games' similarity and fails on a near-duplicate.
	if name == "distinct" then
		return if template == nil then { name = name, template = "", spec = "games" } else nil,
			if template == nil then nil else Cli.USAGE
	end
	-- `market` checks the brief's staleness; spec is the brief, defaulting to the repo's.
	if name == "market" then
		local brief = template or "docs/market/market.yaml"
		if not string.match(brief, "%.ya?ml$") then
			return nil, Cli.USAGE
		end
		return { name = name, template = "", spec = brief }, nil
	end
	-- `art <slug>` lists games/<slug>'s art-kit pieces and writes its art.prompts.json (#756).
	if name == "art" and spec == nil and string.match(template or "", "^[a-z0-9]+[a-z0-9%-]*$") then
		return { name = name, template = "", spec = template :: string, prompts = true }, nil
	end
	-- `promo plan` reads the template from the spec itself.
	if name == "promo" then
		template = if template == "plan" then "" else nil
	end
	if not table.find({ "new", "validate", "assets", "art", "promo" }, name) or template == nil then
		return nil, Cli.USAGE
	end
	if spec == nil or not string.match(spec, "%.ya?ml$") then
		return nil, "expected a .yaml spec file\n" .. Cli.USAGE
	end
	if args[4] ~= nil and not (name == "art" and args[4] == "--init") then
		return nil, Cli.USAGE
	end
	return { name = name, template = template, spec = spec, init = args[4] == "--init" }, nil
end

return Cli
