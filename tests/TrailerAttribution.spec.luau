-- Clip attribution (#205 part 7): a code per platform and variant, and a deep link once live.
local Attribution = require("../tools/trailer/attribution")
local Export = require("../tools/trailer/export")
local Spec = require("../tools/factory/spec")
local fs = require("@lune/fs")

return function(t)
	local spec = assert(Spec.parse(fs.readFile("games/kite-rush/spec.yaml"), "simulator"))

	t.test("codes name the platform and variant and parse back", function()
		local code = Attribution.code("tiktok", "kite-rush-1-hook-payoff-a")
		t.expect(code == "clip:tiktok:kite-rush-1-hook-payoff-a", code)
		local platform, variant = Attribution.parse(code)
		t.expect(platform == "tiktok" and variant == "kite-rush-1-hook-payoff-a")
		for _, junk in { "", "clip:tiktok", "invite:abc", "clip:tik tok:x", 42 } do
			t.expect(Attribution.parse(junk :: any) == nil, tostring(junk))
		end
	end)

	t.test("every exported post has its own code; no link before a live place", function()
		-- Kite Rush now has a live place, so drop it to test the before-launch captions.
		local draft = table.clone(spec)
		draft.publish = nil
		local seen = {}
		for platform, posts in Export.manifests(draft) do
			for _, post in posts do
				local where, variant = Attribution.parse(post.code)
				t.expect(where == platform and `{variant}.mp4` == post.file, post.code)
				t.expect(not seen[post.code], `duplicate {post.code}`)
				seen[post.code] = true
				t.expect(post.link == nil and not string.find(post.caption, "http", 1, true))
			end
		end
	end)

	t.test("with a live place the caption carries a deep link with the code", function()
		local live = table.clone(spec)
		live.publish = { universeId = 1, devPlaceId = 2, livePlaceId = 345 }
		local post = Export.manifests(live).reels[1]
		local want = "https://www.roblox.com/games/start?placeId=345"
			.. "&launchData=clip%3Areels%3Akite-rush-1-hook-payoff-a"
		t.expect(post.link == want, post.link)
		t.expect(string.find(post.caption, want, 1, true), post.caption)
		t.expect(string.find(post.caption, 'Search "Kite Rush" on Roblox', 1, true))
	end)
end
