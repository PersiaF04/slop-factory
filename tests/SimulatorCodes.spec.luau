-- Redeem codes (#843): a code matches trimmed and case-insensitively, pays its reward
-- once per save, refuses unknown, expired and used codes, and the RemoteFunction's rate
-- limit constants give five attempts a minute. v4 saves gain `redeemed`.
local Config = require("../templates/simulator/src/shared/Config")
local RateLimit = require("../packages/framework/src/RateLimit")
local Rules = require("../templates/simulator/src/shared/Rules")
local SaveSchema = require("../packages/framework/src/SaveSchema")

local function config()
	return {
		codes = {
			{ code = "LIFTOFF", reward = { currency = "Breeze", amount = 250 } },
			{ code = "TAILWIND", reward = { pet = "gale_moth" } },
			{ code = "OLDY", reward = { currency = "Breeze", amount = 1 }, expires = 100 },
		},
	}
end

local function data()
	return { redeemed = {}, currencies = { Breeze = 0 } }
end

return function(t)
	t.test("a code matches trimmed and case-insensitively and pays once", function()
		local d = data()
		local r = Rules.redeem(config(), d, "  liftoff  ", 50)
		t.expect(r.ok and r.reward.currency == "Breeze" and r.reward.amount == 250, "paid")
		t.expect(d.redeemed.LIFTOFF == true, "marked on the save")
		r = Rules.redeem(config(), d, "LIFTOFF", 50)
		t.expect(not r.ok, "the same code refuses twice")
	end)

	t.test("unknown, expired and non-string input refuse politely", function()
		local d = data()
		t.expect(not Rules.redeem(config(), d, "NOPE", 50).ok, "unknown code")
		t.expect(not Rules.redeem(config(), d, "oldy", 200).ok, "expired code")
		t.expect(Rules.redeem(config(), d, "oldy", 50).ok, "not yet expired")
		t.expect(not Rules.redeem(config(), {}, 42, 50).ok, "non-string input")
	end)

	t.test("the RemoteFunction's rate limit gives five attempts a minute", function()
		t.expect(Rules.CODE_ATTEMPTS == 5 and Rules.CODE_WINDOW == 60, "5 attempts a minute")
		local clock = { t = 0 }
		local limit = RateLimit.new(Rules.CODE_ATTEMPTS, 1 / Rules.CODE_WINDOW, function()
			return clock.t
		end)
		for _ = 1, 5 do
			t.expect(limit:allow("p"), "attempt allowed")
		end
		t.expect(not limit:allow("p"), "sixth attempt refused")
		clock.t = 60
		t.expect(limit:allow("p"), "one token back after a minute")
	end)

	t.test("the HUD has the strings the Codes row needs", function()
		for _, key in { "redeem", "codeBox", "codeHint", "codeWait", "codeOops" } do
			t.expect(Rules.HUD_TEXT[key] ~= nil, `HUD_TEXT.{key}`)
		end
	end)

	t.test("a v3 save migrates to v4 with an empty redeemed set", function()
		local schema = SaveSchema.new({
			version = 4,
			defaults = Rules.defaults(Config),
			migrations = Rules.migrations,
		})
		local d =
			schema:load({ _version = 3, currencies = {}, zones = {}, inventory = {}, nextUid = 0 })
		t.expect(d ~= nil and d.redeemed ~= nil, "redeemed added by the v4 migration")
	end)
end
