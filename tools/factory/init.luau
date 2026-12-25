local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local Assets = require("./assets")
local Cli = require("./cli")
local Generate = require("./generate")
local Ideas = require("./ideas")
local Spec = require("./spec")

local command, err = Cli.parse(process.args)
if not command then
	print(err)
	process.exit(2)
end
assert(command, err)
if command.name == "ideas" then
	print(table.concat(Ideas.main(command.spec, command.report, Ideas.FOLDER), "\n"))
	process.exit(0)
end

local spec, errors = Spec.parse(fs.readFile(command.spec), command.template)
if not spec then
	print(`{command.spec} is invalid:\n  {table.concat(errors, "\n  ")}`)
	process.exit(1)
end
if command.name == "assets" then
	local ids = Assets.make(spec, process.env, net.request)
	fs.writeFile(command.spec, Assets.writeBack(fs.readFile(command.spec), ids))
	print(`wrote asset ids to {command.spec}; run 'new' to regenerate the game`)
elseif command.name == "new" then
	local folder = string.match(command.spec, "^(.*)/[^/]+$") or "."
	for name, content in Generate.files(command.template, spec, command.spec) do
		fs.writeFile(`{folder}/{name}`, content)
		print(`wrote {folder}/{name}`)
	end
else
	print(`{command.spec} is valid`)
end
