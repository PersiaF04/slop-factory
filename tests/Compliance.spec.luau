-- Kite Rush beta compliance gate (#1566): every Robux product's grant is fixed or policy-gated,
-- the store hides cleanly with nothing on sale, no player-facing text sends players off
-- Roblox, and any future ad asks PolicyService first. docs/kite-rush/maturity.md has the rest.
local fs = require("@lune/fs")
local Config = require("../games/kite-rush/Config")
local Rules = require("../templates/simulator/src/shared/Rules")
local Store = require("../templates/simulator/src/shared/Store")

-- What each product grant action gives. A new action must be added here, which means
-- deciding whether it is a paid random item and, if it is, gating it on RandomPolicy.
local FIXED = { boost = true, crate = true, raidRevive = true, skipHurricane = true }
-- ProductsServer's api name (#1756) sits in the gate expression the Spin remote runs.
local GATED = { extraSpin = "Rules.spinIsPaid(Config) and products.policy.restricted(player)" }

-- Off-platform links or asks a player could see (rbxasset:// and rbxassetid:// are Roblox's).
local OFF = { "https?://", "www%.", "%.com%f[%W]", "%.gg%f[%W]", "discord", "youtube", "tiktok" }
local OFF_WORDS = { "twitter", "instagram", "patreon", "paypal", "cash ?app", "venmo", "telegram" }

local function sources(dir: string, out: { [string]: string })
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			sources(path, out)
		elseif string.sub(name, -5) == ".luau" then
			out[path] = fs.readFile(path)
		end
	end
	return out
end

local function offPlatform(text: string): string?
	local lower = string.lower(text)
	for _, list in { OFF, OFF_WORDS } do
		for _, pattern in list do
			if string.find(lower, pattern) then
				return pattern
			end
		end
	end
	return nil
end

return function(t)
	local server = fs.readFile("templates/simulator/src/server/init.server.luau")
	local code = sources("templates/simulator/src", {})
	sources("games/kite-rush/client", code)
	sources("games/kite-rush/shared", code)

	t.test("every live product's grant is fixed or gated on PolicyService", function()
		for _, product in Config.monetization.products do
			local action = product.grant.action
			if product.id ~= 0 and action then
				local gate = GATED[action]
				t.expect(FIXED[action] or gate, `{product.name}: decide whether {action} is random`)
				t.expect(not gate or string.find(server, gate, 1, true), `{product.name}: ungated`)
			end
		end
		t.expect(Rules.spinIsPaid(Config), "Extra Spin is on sale, so the gate above is live")
		t.expect(string.find(server, "end, fixed)", 1, true), "the Spin remote passes the gate")
	end)

	t.test("with nothing on sale the store, its hero and the paid spin all vanish", function()
		local bare = table.clone(Config) :: any
		bare.monetization = { products = {}, passes = {} }
		t.expect(#Store.entries(bare) == 0 and #Store.shelves(bare) == 0, "no cards, no shelves")
		t.expect(Store.hero(bare, {}) == nil, "no hero banner")
		t.expect(not Rules.spinIsPaid(bare), "no Extra Spin button")
		for _, currency in Config.currencies do
			t.expect(not Rules.isPaid(bare, currency), `{currency} is not paid`)
		end
		for _, e in Store.entries(Config) do
			t.expect(e.live or not Store.canPrompt(e, false), `{e.name}: pending never prompts`)
		end
	end)

	t.test("no player-facing text sends players off Roblox", function()
		for line, row in string.split(fs.readFile("games/kite-rush/Localization.csv"), "\n") do
			local hit = offPlatform(row)
			t.expect(hit == nil, `Localization.csv:{line} matches {hit}`)
		end
		for path, source in code do
			for line, text in string.split(source, "\n") do
				local body = string.gsub(text, "%-%-.*$", "") -- comments never reach players
				for literal in string.gmatch(body, '"([^"]*)"') do
					local hit = offPlatform(literal)
					t.expect(hit == nil, `{path}:{line} "{literal}" matches {hit}`)
				end
			end
		end
	end)

	t.test("the gate catches a link and an off-platform ask, not Roblox's own assets", function()
		t.expect(offPlatform("Join our Discord!") and offPlatform("see https://x.co"))
		t.expect(offPlatform("Follow me on TikTok") and offPlatform("example.com/free"))
		t.expect(not offPlatform("rbxassetid://12345") and not offPlatform("Combo comet"))
	end)

	t.test("any ad is shown only where PolicyService allows ads", function()
		for path, source in code do
			local ads = string.find(source, "AdService", 1, true)
				or string.find(source, "RewardedAd", 1, true)
			t.expect(not ads or string.find(source, "AreAdsAllowed", 1, true), `{path}: ungated ad`)
		end
	end)
end
