-- `lune run tools/skit edit` (#982 part 8): a footage folder + voice files -> one render
-- per skit, offline. A stub stands in for remotion and writes the args it got into the
-- MP4 path; missing footage stops everything before a render.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local Render = require("../tools/skit/render")
local Voices = require("../tools/skit/voices")

local DIR = "build/test-skit-render"
local IDS = { "hatch-heroes", "map-broke", "walk-kite", "weather-boss" }

local function run(footage: string, voices: string, out: string): number
	process.env.SKIT_RENDER_CMD = serde.encode("json", { "node", `{process.cwd}/{DIR}/stub.js` })
	local code = Render.run(footage, voices, out, "kite-rush")
	process.env.SKIT_RENDER_CMD = nil
	return code
end

return function(t)
	t.test("edit renders every Kite Rush skit from footage and voices", function()
		local footage, voices, out = `{DIR}/footage`, `{DIR}/voices`, `{DIR}/out`
		fs.writeDir(`{footage}/walk-kite`)
		fs.writeFile(
			`{DIR}/stub.js`,
			'const a=process.argv.slice(2);require("fs").writeFileSync(a[a.indexOf("Skit")+1],a.join("\\n"));'
		)
		local missing = Render.missing(Render.skits("kite-rush")[3], footage)
		t.expect(missing[#missing] == `{footage}/gameplay.mp4`, table.concat(missing, " "))
		t.expect(missing[1] == `{footage}/walk-kite/shot-01.mp4`, missing[1])
		t.expect(run(footage, voices, out) == 1, "missing footage fails")
		t.expect(not fs.isDir(out), "nothing renders while footage is missing")

		fs.writeFile(`{footage}/gameplay.mp4`, "g")
		for _, id in IDS do
			fs.writeDir(`{footage}/{id}`)
			for i = 1, 9 do
				fs.writeFile(string.format("%s/%s/shot-%02d.mp4", footage, id, i), "v")
			end
		end
		-- walk-kite has voices: tracks.json with an mp3 per shot.
		local skit = serde.decode("yaml", fs.readFile("games/kite-rush/skits/walk-kite.yaml"))
		local tracks = Voices.render(skit, nil, function() end)
		fs.writeDir(`{voices}/walk-kite`)
		for i, track in tracks do
			track.file = `shot-{i}.mp3`
			fs.writeFile(`{voices}/walk-kite/shot-{i}.mp3`, "mp3")
		end
		fs.writeFile(`{voices}/walk-kite/tracks.json`, Voices.encode(tracks))

		t.expect(run(footage, voices, out) == 0)
		for _, id in IDS do
			local args = fs.isFile(`{out}/{id}.mp4`) and fs.readFile(`{out}/{id}.mp4`) or ""
			t.expect(
				string.find(args, `--props={process.cwd}/build/skit-render/{id}/plan.json`, 1, true),
				id
			)
			t.expect(string.find(args, "--public-dir=", 1, true), args)
		end
		local stage = "build/skit-render/walk-kite"
		local plan = serde.decode("json", fs.readFile(`{stage}/plan.json`))
		t.expect(plan.shots[1].voice == "shot-1.mp3" and fs.isFile(`{stage}/shot-1.mp3`))
		t.expect(fs.isFile(`{stage}/shot-01.mp4`) and fs.isFile(`{stage}/gameplay.mp4`))
		local silent = serde.decode("json", fs.readFile("build/skit-render/map-broke/plan.json"))
		t.expect(silent.shots[1].voice == nil, "unvoiced skits render silent")
		fs.removeDir(DIR)
	end)
end
