local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

return function(t)
	t.test("render:series renders each plan to <id>.mp4 and skips up-to-date ones", function()
		local dir = "build/test-render-series"
		local clips, out = `{dir}/clips`, `{dir}/out`
		fs.writeDir(clips)
		-- The stub stands in for remotion: it writes the output file named in its arguments.
		fs.writeFile(
			`{dir}/stub.js`,
			'const a=process.argv.slice(2);require("fs").writeFileSync(a[a.indexOf("Trailer")+1],"v");'
		)
		local index = { { id = "x-1-a" }, { id = "x-1-b" } }
		fs.writeFile(`{clips}/index.json`, serde.encode("json", index))
		for _, entry in index do
			fs.writeFile(`{clips}/{entry.id}.json`, "{}")
		end
		local env = {}
		local cwd = process.spawn("pwd", {}).stdout:gsub("%s+$", "")
		env.RENDER_SERIES_CMD = serde.encode("json", { "node", `{cwd}/{dir}/stub.js` })
		local function run(...)
			local args = { "tools/trailer/render-series.ts", ... }
			return process.spawn("node", args, { env = env })
		end
		local first = run(clips, out)
		t.expect(first.ok, first.stdout .. first.stderr)
		t.expect(fs.isFile(`{out}/x-1-a.mp4`) and fs.isFile(`{out}/x-1-b.mp4`), first.stdout)
		local second = run(clips, out)
		t.expect(second.ok and not string.find(second.stdout, "render x-1", 1, true), second.stdout)
		t.expect(string.find(second.stdout, "skip x-1-a: up to date", 1, true), second.stdout)
		fs.removeFile(`{out}/x-1-b.mp4`)
		local only = run(clips, out, "--only=x-1-b")
		t.expect(only.ok and fs.isFile(`{out}/x-1-b.mp4`), only.stdout .. only.stderr)
		t.expect(not string.find(only.stdout, "x-1-a", 1, true), only.stdout)
		-- --force re-renders clips whose video is already up to date (#600).
		local forced = run(clips, out, "--force")
		t.expect(forced.ok and string.find(forced.stdout, "render x-1-a", 1, true), forced.stdout)
		fs.removeDir(dir)
	end)
end
