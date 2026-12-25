local Export = require("../tools/trailer/export")
local Spec = require("../tools/factory/spec")
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

return function(t)
	local text = fs.readFile("games/kite-rush/spec.yaml")
	local spec = assert(Spec.parse(text, "simulator"))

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
end
