local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Art = require("./art/import")
local Assets = require("./assets")
local Calendar = require("../trailer/calendar")
local Manifest = require("./art/manifest")
local Market = require("./market")
local Cli = require("./cli")
local Approve = require("./ideas/approve")
local Generate = require("./generate")
local Ideas = require("./ideas")
local Spec = require("./spec")
local Starter = require("./starter")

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

if command.name == "approve" then
	local notes, approved = Approve.main(command.spec, Ideas.FOLDER, "games")
	print(table.concat(notes, "\n"))
	process.exit(if approved then 0 else 1)
end

if command.name == "init" then
	if not fs.isFile(`tools/factory/schemas/{command.template}.schema.json`) then
		print(`unknown template {command.template}\n{Cli.USAGE}`)
		process.exit(2)
	end
	local path, problem = Starter.write(command.template, command.spec, "games")
	print(path and `wrote {path}: replace every TODO, then run 'validate'` or problem)
	process.exit(if path then 0 else 1)
end

if command.name == "market" then
	local brief, problems = Market.load(command.spec)
	if not brief then
		print(`{command.spec} is invalid:\n  {table.concat(problems, "\n  ")}`)
		process.exit(1)
	end
	local status, _, line = Market.staleness(brief, os.date("!%Y-%m-%d"))
	print(line)
	process.exit(if status == "fail" then 1 else 0)
end

if command.name == "promo" then
	command.template = tostring(serde.decode("yaml", fs.readFile(command.spec)).template)
end
local spec, errors = Spec.parse(fs.readFile(command.spec), command.template)
if not spec then
	print(`{command.spec} is invalid:\n  {table.concat(errors, "\n  ")}`)
	process.exit(1)
end
-- A starter spec's TODO names validate but must be replaced before a game is built from it.
local todos = Starter.todos(serde.decode("yaml", fs.readFile(command.spec)))
if #todos > 0 and (command.name == "validate" or command.name == "new") then
	for _, path in todos do
		print(`still a TODO: {path}`)
	end
	process.exit(1)
end
if command.name == "assets" then
	local ids = Assets.make(spec, process.env, net.request)
	fs.writeFile(command.spec, Assets.writeBack(fs.readFile(command.spec), ids))
	print(`wrote asset ids to {command.spec}; run 'new' to regenerate the game`)
elseif command.name == "art" then
	local folder = (string.match(command.spec, "^(.*)/[^/]+$") or ".") .. "/art"
	if command.init then
		if fs.isFile(`{folder}/art.yaml`) then
			print(`{folder}/art.yaml already exists; edit it instead`)
			process.exit(1)
		end
		fs.writeDir(folder)
		fs.writeFile(`{folder}/art.yaml`, Manifest.starter(spec))
		print(`wrote {folder}/art.yaml: export each listed model from Blender (docs/art.md)`)
		process.exit(0)
	end
	if not fs.isFile(`{folder}/art.yaml`) then
		print(
			`no {folder}/art.yaml yet: run 'lune run tools/factory art {command.template} {command.spec} -- --init' and see docs/art.md`
		)
		process.exit(1)
	end
	local models, problems = Manifest.parse(fs.readFile(`{folder}/art.yaml`), spec)
	local upload, reason = Art.uploader(process.env, net.request)
	if not models or not upload then
		print(
			if models
				then reason
				else `{folder}/art.yaml is invalid:\n  {table.concat(problems, "\n  ")}`
		)
		process.exit(1)
	end
	local ids = Art.run(spec.slug, models, spec.art, function(file)
		return fs.readFile(`{folder}/{file}`)
	end, upload :: any)
	fs.writeFile(command.spec, Art.writeBack(fs.readFile(command.spec), ids))
	print(`wrote art ids to {command.spec}; run 'new' to regenerate the game`)
elseif command.name == "promo" then
	local dir = `out/promo/{spec.slug}`
	local slots = Calendar.build(spec)
	fs.writeDir(dir)
	fs.writeFile(`{dir}/calendar.json`, serde.encode("json", slots, true))
	fs.writeFile(`{dir}/checklist.md`, Calendar.checklist(spec, slots))
	print(`wrote {#slots} scheduled posts to {dir}/calendar.json and checklist.md`)
elseif command.name == "new" then
	local folder = string.match(command.spec, "^(.*)/[^/]+$") or "."
	for name, content in Generate.files(command.template, spec, command.spec) do
		fs.writeFile(`{folder}/{name}`, content)
		print(`wrote {folder}/{name}`)
	end
else
	print(`{command.spec} is valid`)
end
