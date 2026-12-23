local process = require("@lune/process")
local Cli = require("./cli")

local command, err = Cli.parse(process.args)
if not command then
	print(err)
	process.exit(2)
end
print(`{command.name}: not implemented yet ({command.spec})`)
process.exit(1)
