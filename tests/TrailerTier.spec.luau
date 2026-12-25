local Audience = require("../tools/factory/audience")
local Clips = require("../tools/trailer/clips")
local Content = require("../tools/factory/content")
local Export = require("../tools/trailer/export")
local Laugh = require("../tools/trailer/laugh")
local Spec = require("../tools/factory/spec")
local Tier = require("../tools/trailer/tier")
local fs = require("@lune/fs")

return function(t)
	local base = assert(Spec.parse(fs.readFile("games/kite-rush/spec.yaml"), "simulator"))
	local function at(audience: string?): any
		local spec = table.clone(base)
		spec.audience = audience
		return spec
	end

	t.test("every audience tier has promo rules and a setting on every platform", function()
		for _, tier in Audience.TIERS do
			local promo = Tier.PROMO[tier.id]
			t.expect(promo and promo.judge and promo.unsafe, tier.id)
			for _, line in promo.hooks do
				local needed = Content.needs(line)
				t.expect(Audience.allows(tier.id, needed), `{tier.id} hook "{line}" needs {needed}`)
			end
		end
		for platform in Export.PLATFORMS do
			local setting = Tier.PLATFORM[platform]
			t.expect(setting and setting.everyone and setting.adults, platform)
		end
	end)

	t.test("stock hooks follow the tier; the default stays all-ages", function()
		local function challenge(spec: any): string
			local clips = Clips.build(spec)
			return clips[#clips].plan.shots[1].text
		end
		t.expect(challenge(at(nil)) == "Can you do this?")
		t.expect(challenge(at("teen")) == Tier.PROMO.teen.hooks.challenge)
		t.expect(challenge(at("mature")) == Tier.PROMO.mature.hooks.challenge)
	end)

	t.test("manifests carry the audience setting; adult clips are flagged 18+", function()
		local kids = Export.manifests(at(nil))
		local post = kids.shorts[1]
		t.expect(post.audience.tier == "all-ages" and not post.audience.adultsOnly)
		t.expect(
			post.audience.madeForKids == false and post.audience.setting == "made for kids: no"
		)
		t.expect(not string.find(post.caption, "18+", 1, true))
		local adults = Export.manifests(at("mature"))
		for platform, posts in adults do
			for _, adult in posts do
				t.expect(adult.audience.adultsOnly and adult.audience.minAge == 18, platform)
				t.expect(adult.audience.setting == Tier.PLATFORM[platform].adults, platform)
				t.expect(string.find(adult.caption, Tier.PROMO.mature.caption, 1, true), platform)
			end
		end
	end)

	t.test("the laugh judge scores for the tier's audience", function()
		local kids = Laugh.request(at(nil), {}).system
		t.expect(
			string.find(kids, "9-14 year olds", 1, true) and string.find(kids, "scary for kids")
		)
		local teen = Laugh.request(at("teen"), {}).system
		t.expect(string.find(teen, Tier.PROMO.teen.judge, 1, true) ~= nil, teen)
		t.expect(not pcall(Tier.of, at("toddler")), "unknown tiers fail loudly")
	end)
end
