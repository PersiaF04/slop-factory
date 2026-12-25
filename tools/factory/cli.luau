-- Argument parsing for the factory CLI.

local Cli = {}

Cli.USAGE = "usage: lune run tools/factory <new|validate|assets|art> <template> <spec.yaml>"

export type Command = { name: string, template: string, spec: string }

function Cli.parse(args: { string }): (Command?, string?)
	local name, template, spec = args[1], args[2], args[3]
	if not table.find({ "new", "validate", "assets", "art" }, name) or template == nil then
		return nil, Cli.USAGE
	end
	if spec == nil or not string.match(spec, "%.ya?ml$") then
		return nil, "expected a .yaml spec file\n" .. Cli.USAGE
	end
	return { name = name, template = template, spec = spec }, nil
end

return Cli
