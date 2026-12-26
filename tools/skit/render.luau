--!strict
-- Skit render (#982 part 8): `lune run tools/skit edit <footage> <voices> [out]`, footage
-- `gameplay.mp4` + `<id>/shot-NN.mp4`, voices `<id>/tracks.json` + mp3s (docs/promote.md#skits).
-- Stages each skit in build/skit-render/<id>/ (the Remotion public dir) and renders the Skit
-- composition to <out>/<id>.mp4. SKIT_RENDER_CMD (JSON array) replaces ["npx", "remotion"].
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local Edit = require("./edit")
local Shotlist = require("./shotlist")

local Render = {}

-- Every shot list of the game, sorted by file name.
function Render.skits(slug: string): { any }
	local dir, skits = `games/{slug}/skits`, {}
	local files = fs.readDir(dir)
	table.sort(files)
	for _, file in files do
		if string.find(file, "%.yaml$") then
			local skit, errors = Shotlist.load(`{dir}/{file}`)
			assert(skit, table.concat(errors, "; "))
			table.insert(skits, skit)
		end
	end
	return skits
end

-- Footage paths a skit needs that aren't in the folder.
function Render.missing(skit: any, footage: string): { string }
	local missing = {}
	for i in skit.shots do
		local clip = Edit.clip(skit, i)
		local path = if clip == Edit.GAMEPLAY
			then `{footage}/{clip}`
			else `{footage}/{skit.id}/{clip}`
		if not fs.isFile(path) then
			table.insert(missing, path)
		end
	end
	return missing
end

function Render.run(footage: string, voices: string, out: string, slug: string): number
	local skits = Render.skits(slug)
	local missing = {}
	for _, skit in skits do
		for _, path in Render.missing(skit, footage) do
			table.insert(missing, path)
		end
	end
	if #missing > 0 then
		print(`missing footage (see tools/skit/render.luau for the layout):`)
		for _, path in missing do
			print(`  {path}`)
		end
		return 1
	end
	local spec = serde.decode("yaml", fs.readFile(`games/{slug}/spec.yaml`))
	local cmd = serde.decode("json", process.env.SKIT_RENDER_CMD or '["npx", "remotion"]')
	local function abs(path: string): string
		return if string.sub(path, 1, 1) == "/" then path else `{process.cwd}/{path}`
	end
	fs.writeDir(out)
	local failed = 0
	for _, skit in skits do
		local stage, voiced = `build/skit-render/{skit.id}`, `{voices}/{skit.id}`
		fs.writeDir(stage)
		local tracks = nil
		if fs.isFile(`{voiced}/tracks.json`) then
			tracks = serde.decode("json", fs.readFile(`{voiced}/tracks.json`))
		else
			print(`{skit.id}: no {voiced}/tracks.json, fixture captions and no voice`)
		end
		local plan = Edit.build(skit, spec, tracks)
		for _, shot in plan.shots do
			local from = if shot.clip == Edit.GAMEPLAY then footage else `{footage}/{skit.id}`
			fs.copy(`{from}/{shot.clip}`, `{stage}/{shot.clip}`, true)
			if shot.voice then
				fs.copy(`{voiced}/{shot.voice}`, `{stage}/{shot.voice}`, true)
			end
		end
		fs.writeFile(`{stage}/plan.json`, serde.encode("json", plan))
		local args = table.clone(cmd)
		local bin = table.remove(args, 1)
		for _, arg in { "render", "src/index.ts", "Skit", abs(`{out}/{skit.id}.mp4`) } do
			table.insert(args, arg)
		end
		table.insert(args, `--props={abs(stage)}/plan.json`)
		table.insert(args, `--public-dir={abs(stage)}`)
		print(`render {skit.id}: {plan.durationInFrames / plan.fps} s`)
		local result = process.spawn(bin, args, { cwd = "tools/trailer", stdio = "inherit" })
		if not result.ok then
			print(`failed {skit.id}`)
			failed += 1
		end
	end
	return if failed > 0 then 1 else 0
end

return Render
