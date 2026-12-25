local Clips = require("../tools/trailer/clips")
local Export = require("../tools/trailer/export")
local Spec = require("../tools/factory/spec")
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

return function(t)
	local text = fs.readFile("games/kite-rush/spec.yaml")
	local spec = assert(Spec.parse(text, "simulator"))

	-- CI renders one series clip to `<variant id>.mp4` and expects post to find it (#330).
	t.test("every series variant's props file has a manifest file", function()
		local files = {}
		for _, post in Export.manifests(spec).tiktok do
			files[post.file] = true
		end
		local count = 0
		for n, clip in Clips.build(spec) do
			for _, variant in Clips.variants(spec, clip, n) do
				count += 1
				t.expect(files[`{variant.id}.mp4`], `no manifest file for {variant.id}`)
			end
		end
		t.expect(count >= 15, `only {count} variants`)
	end)

	t.test("every platform gets every variant with a disclosed, in-limit post", function()
		local manifests = Export.manifests(spec)
		for platform, rules in Export.PLATFORMS do
			local posts = manifests[platform]
			t.expect(#posts >= 15 and #posts % 3 == 0, `{platform}: {#posts}`)
			for _, post in posts do
				t.expect(post.aiGenerated == true, `{platform} {post.file} lacks the AI flag`)
				t.expect(
					#post.title <= rules.titleChars
						and string.find(post.title, "Kite Rush", 1, true)
				)
				t.expect(
					string.find(post.caption, 'Search "Kite Rush" on Roblox', 1, true),
					post.caption
				)
				t.expect(post.hashtags[1] == "#kiterush" and table.find(post.hashtags, rules.tag))
				for _, tag in post.hashtags do
					t.expect(string.match(tag, "^#%w+$"), `bad hashtag {tag}`)
				end
			end
		end
		t.expect(manifests.tiktok[1].file == "kite-rush-1-hook-payoff-a.mp4")
		t.expect(#manifests.tiktok[1].hashtags == 2, "no duplicate #roblox on TikTok")
	end)

	t.test("the cover frame is inside the payoff shot", function()
		local post = Export.manifests(spec).shorts[1]
		t.expect(post.cover == 75, `cover {post.cover}`) -- the 2 s hook ends at frame 60
	end)

	t.test("the export CLI writes one manifest per platform", function()
		local dir = "build/test-promo"
		local result = process.spawn(
			"lune",
			{ "run", "tools/trailer/export", "games/kite-rush/spec.yaml", dir }
		)
		t.expect(result.ok, result.stdout .. result.stderr)
		for platform in Export.PLATFORMS do
			local manifest =
				serde.decode("json", fs.readFile(`{dir}/kite-rush/{platform}/manifest.json`))
			t.expect(manifest.platform == platform and #manifest.posts > 0)
		end
		fs.removeDir(dir)
	end)

	t.test("after a laugh test, only the kept clips' variants are exported", function()
		local dir = "build/test-laugh"
		fs.writeDir(`{dir}/kite-rush`)
		fs.writeFile(
			`{dir}/kite-rush/laugh.json`,
			serde.encode("json", { keep = { "kite-rush-3-reveal" } })
		)
		local result = process.spawn(
			"lune",
			{ "run", "tools/trailer/export", "games/kite-rush/spec.yaml", dir }
		)
		local posts =
			serde.decode("json", fs.readFile(`{dir}/kite-rush/shorts/manifest.json`)).posts
		fs.removeDir(dir)
		t.expect(
			result.ok and #posts == 3 and posts[1].file == "kite-rush-3-reveal-a.mp4",
			result.stdout
		)
		local judged = process.spawn(
			"lune",
			{ "run", "tools/trailer/judge", "games/kite-rush/spec.yaml", dir },
			{
				env = { ANTHROPIC_API_KEY = "" },
			}
		)
		t.expect(
			judged.ok and string.find(judged.stdout, "nothing cut", 1, true) and not fs.isDir(dir)
		)
	end)

	t.test("a paid series carries the Ad overlay, #ad and the paid-partnership flag", function()
		local paid = Spec.parse(fs.readFile("games/kite-rush/spec.yaml"), "simulator")
		paid.promo.paid = true
		for n, clip in Clips.build(paid) do
			for _, variant in Clips.variants(paid, clip, n) do
				t.expect(variant.plan.ad == "Ad", `{variant.id}: the renderer draws the Ad badge`)
			end
		end
		for platform, posts in Export.manifests(paid) do
			for _, post in posts do
				t.expect(post.paidPartnership and post.overlay == "Ad", `{platform} {post.file}`)
				t.expect(post.hashtags[1] == "#ad" and string.find(post.caption, "^#ad Paid"))
				t.expect(
					#Export.compliance(post, true) == 0,
					table.concat(Export.compliance(post, true), "; ")
				)
			end
		end
	end)

	t.test("compliance refuses an unmarked post once the series is paid", function()
		local spec = Spec.parse(fs.readFile("games/kite-rush/spec.yaml"), "simulator")
		local post = Export.manifests(spec).shorts[1]
		t.expect(not post.paidPartnership and post.overlay == nil, "organic posts carry no Ad")
		t.expect(#Export.compliance(post, false) == 0, "an organic post may go out")
		local problems = Export.compliance(post, true)
		t.expect(#problems == 3, table.concat(problems, "; "))
		t.expect(string.find(problems[2], "without the in-video Ad overlay", 1, true), problems[2])
	end)
end
