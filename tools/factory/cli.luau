-- Argument parsing for the factory CLI.

local Cli = {}

<<<<<<< HEAD
Cli.USAGE = "usage: lune run tools/factory <new|validate|assets> <template> <spec.yaml>\n"
	.. "       lune run tools/factory ideas <trends.yaml> [report.json]"
=======
Cli.USAGE = "usage: lune run tools/factory <new|validate|assets|art> <template> <spec.yaml>"
>>>>>>> claude/ideas-command

-- For `ideas`, spec is the trends file and report the kill/keep job's output, if any.
export type Command = { name: string, template: string, spec: string, report: string? }

function Cli.parse(args: { string }): (Command?, string?)
	local name, template, spec = args[1], args[2], args[3]
<<<<<<< HEAD
	if name == "ideas" then
		if template == nil or not string.match(template, "%.ya?ml$") then
			return nil, Cli.USAGE
		end
		return { name = name, template = "", spec = template, report = spec }, nil
	end
	if not table.find({ "new", "validate", "assets" }, name) or template == nil then
=======
	if not table.find({ "new", "validate", "assets", "art" }, name) or template == nil then
>>>>>>> claude/ideas-command
		return nil, Cli.USAGE
	end
	if spec == nil or not string.match(spec, "%.ya?ml$") then
		return nil, "expected a .yaml spec file\n" .. Cli.USAGE
	end
	return { name = name, template = template, spec = spec }, nil
end

return Cli
