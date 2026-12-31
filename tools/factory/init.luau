local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local stdio = require("@lune/stdio")
local task = require("@lune/task")
local Art = require("./art/import")
local ArtPrompts = require("./art/prompts")
local Assets = require("./assets")
local Calendar = require("../trailer/calendar")
local Manifest = require("./art/manifest")
local Market = require("./market")
local Query = require("../analytics/query")
local Retro = require("./retro")
local Cli = require("./cli")
local Approve = require("./ideas/approve")
local Distinct = require("./distinct")
local Generate = require("./generate")
local Ideas = require("./ideas")
local Spec = require("./spec")
local Standout = require("./standout")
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

if command.name == "standout" then
	local path = `games/{command.spec}/spec.yaml`
	if not fs.isFile(path) then
		print(`no game {path}`)
		process.exit(1)
	end
	local text, why =
		Standout.draft(serde.decode("yaml", fs.readFile(path)), (Retro.loadAll())[command.spec])
	print(text or why)
	process.exit(if text then 0 else 1)
end

if command.name == "distinct" then
	local games = {}
	for _, slug in fs.readDir(command.spec) do
		local path = `{command.spec}/{slug}/spec.yaml`
		if fs.isFile(path) then
			games[slug] = serde.decode("yaml", fs.readFile(path))
		end
	end
	print(table.concat(Distinct.report(games), "\n"))
	local errors = Distinct.check(games)
	for _, line in errors do
		print(`FAIL {line}`)
	end
	process.exit(if #errors == 0 then 0 else 1)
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

if command.name == "retro" then
	-- Pulls D1/D7 and ARPDAU for yesterday when the key and a universe exist; asks for the rest.
	local spec = serde.decode("yaml", fs.readFile(`games/{command.spec}/spec.yaml`))
	local key, universe =
		process.env.ROBLOX_OPEN_CLOUD_KEY, spec.publish and spec.publish.universeId
	local pulled = nil
	if key and key ~= "" and universe then
		pulled = Query.fetch(
			tostring(universe),
			os.date("!%Y-%m-%d", os.time() - 86400) :: string,
			key,
			function(request)
				local response = net.request({
					url = request.url,
					method = request.method,
					headers = request.headers,
					body = serde.encode("json", request.body),
				})
				local ok, body = pcall(serde.decode, "json", response.body)
				return {
					ok = response.ok,
					status = response.statusCode,
					body = if ok then body else nil,
				}
			end
		)
	else
		print("no ROBLOX_OPEN_CLOUD_KEY or publish.universeId: enter the numbers by hand")
	end
	local piped: { string }? = nil -- answers piped in, one per line, when stdin is no terminal
	local record, problems = Retro.draft(spec, Market.load(), pulled, function(field)
		local ok, answer = pcall(stdio.prompt, "text", field)
		if ok and not piped then
			return answer
		end
		piped = piped or string.split(stdio.readToEnd(), "\n")
		return table.remove(piped :: { string }, 1)
	end)
	local text = serde.encode("yaml", record)
	if #problems > 0 then
		print(`{text}\ninvalid:\n  {table.concat(problems, "\n  ")}`)
		process.exit(1)
	elseif command.dryRun then
		print(text)
	else
		fs.writeDir(Retro.DIR)
		fs.writeFile(`{Retro.DIR}/{command.spec}.yaml`, text)
		fs.writeFile(`{Retro.DIR}/README.md`, Retro.board((Retro.loadAll())))
		print(`wrote {Retro.DIR}/{command.spec}.yaml and the scoreboard`)
	end
	process.exit(0)
end

if command.prompts then
	local folder = `games/{command.spec}`
	if not fs.isFile(`{folder}/spec.yaml`) then
		print(`no game {folder}/spec.yaml`)
		process.exit(1)
	end
	local text = fs.readFile(`{folder}/spec.yaml`)
	local template = tostring(serde.decode("yaml", text).template)
	local spec, problems = Spec.parse(text, template)
	if not spec then
		print(`{folder}/spec.yaml is invalid:\n  {table.concat(problems, "\n  ")}`)
		process.exit(1)
	end
	local doc = ArtPrompts.build(template, spec)
	for _, piece in doc.pieces do
		local unit = if piece.tool == "image" then "px" else "studs"
		print(
			`{piece.anchor} [{piece.tool}, {table.concat(piece.size, "x")} {unit}] {piece.prompt}`
		)
	end
	fs.writeFile(`{folder}/art.prompts.json`, ArtPrompts.json(doc))
	print(`wrote {folder}/art.prompts.json: {#doc.pieces} pieces (docs/art-kits.md)`)
	process.exit(0)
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
	local store = (string.match(command.spec, "^(.*)/[^/]+$") or ".") .. "/art/store/"
	local ids = Assets.make(spec, process.env, net.request, function(key)
		return if fs.isFile(`{store}{key}.png`) then fs.readFile(`{store}{key}.png`) else nil
	end, task.wait)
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
