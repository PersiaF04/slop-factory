-- Argument parsing for the factory CLI. Commands are filled in by #8.

local Cli = {}

Cli.USAGE = "usage: lune run tools/factory <new|validate> <spec.yaml>"

export type Command = { name: string, spec: string }

function Cli.parse(args: { string }): (Command?, string?)
	local name, spec = args[1], args[2]
	if name ~= "new" and name ~= "validate" then
		return nil, Cli.USAGE
	end
	if spec == nil or not string.match(spec, "%.ya?ml$") then
		return nil, "expected a .yaml spec file\n" .. Cli.USAGE
	end
	return { name = name, spec = spec }, nil
end

return Cli
