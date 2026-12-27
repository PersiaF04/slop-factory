-- CodeDesk (#1211): every server reply reads through one translatable table, and the group
-- reward pays a member of the game's group once per save.
local CodeDesk = require("../templates/simulator/src/shared/CodeDesk")
local Rules = require("../templates/simulator/src/shared/Rules")

local function config()
	return {
		codes = {
			{ code = "LIFTOFF", reward = { currency = "Breeze", amount = 250 } },
			{ code = "OLDY", reward = { currency = "Breeze", amount = 1 }, expires = 100 },
		},
		collection = { collectibles = { { id = "gale_moth", name = "Gale Moth" } } },
	}
end

return function(t)
	t.test("every Rules.redeem outcome has a kind the panel reads, not raw text", function()
		local data = { redeemed = {} }
		local cases = {
			{ Rules.redeem(config(), data, "liftoff", 50), "ok", "buy" },
			{ Rules.redeem(config(), data, "LIFTOFF", 50), "used", "close" },
			{ Rules.redeem(config(), data, "nope", 50), "unknown", "close" },
			{ Rules.redeem(config(), data, "oldy", 200), "expired", "close" },
		}
		for _, case in cases do
			local v = CodeDesk.verdict(case[1])
			t.expect(v.kind == case[2] and v.tone == case[3], case[2])
			t.expect(v.text == (CodeDesk.TEXT :: any)[case[2]], `{case[2]}: its own line`)
		end
		t.expect(CodeDesk.verdict(cases[1][1]).reward.amount == 250, "the reward rides along")
	end)

	t.test("a filtered echo names the code; junk replies read as try again", function()
		local v = CodeDesk.verdict({ ok = true, kind = "ok", code = "LIFTOFF" })
		t.expect(v.ok and v.text == "LIFTOFF accepted!")
		for _, junk in { nil, 42, "ok", {}, { ok = true, kind = "prize" }, { kind = "title" } } do
			local w = CodeDesk.verdict(junk)
			t.expect(not w.ok and w.kind == "oops" and w.text == CodeDesk.TEXT.oops)
		end
		t.expect(not CodeDesk.verdict({ ok = true, kind = "used" }).ok, "only ok and joined pay")
		for kind in CodeDesk.KINDS do -- every kind has a plain line, with no stray format
			local line = (CodeDesk.TEXT :: any)[kind]
			t.expect(type(line) == "string" and not string.find(line, "%", 1, true), kind)
		end
	end)

	t.test("the box keeps a tidy, capped code; a prize names currency and critters", function()
		t.expect(
			CodeDesk.clean("  lift off!  ") == "LIFTOFF" and CodeDesk.clean("k_r-2") == "K_R-2"
		)
		t.expect(#CodeDesk.clean(string.rep("a", 40)) == CodeDesk.MAX_LEN)
		t.expect(CodeDesk.clean(nil) == "" and CodeDesk.clean(7) == "")
		t.expect(CodeDesk.prize(config(), { currency = "Gems", amount = 50 }) == "+50 Gems")
		t.expect(CodeDesk.prize(config(), { pet = "gale_moth" }) == "Gale Moth")
		t.expect(CodeDesk.prize(config(), nil) == nil and CodeDesk.prize(config(), {}) == nil)
	end)

	t.test("the group is the spec's, else the owning group's, else none", function()
		t.expect(CodeDesk.groupId({ groupId = 77 }, "User", 5) == 77)
		t.expect(CodeDesk.groupId({ currency = "Gems" }, "Group", 123) == 123)
		t.expect(CodeDesk.groupId({ currency = "Gems" }, "User", 123) == nil)
		t.expect(CodeDesk.groupId(nil, "Group", 123) == nil, "no reward, no card")
	end)

	t.test("the group reward pays a member once and never a guess", function()
		local spec, data = { currency = "Gems", amount = 50 }, {} -- busy: no answer, no pay
		t.expect(CodeDesk.claimGroup(spec, data, nil).kind == "busy" and not data.groupClaimed)
		t.expect(CodeDesk.claimGroup(spec, data, false).kind == "notMember")
		local r = CodeDesk.claimGroup(spec, data, true)
		t.expect(
			r.ok and r.reward.currency == "Gems" and r.reward.amount == 50 and data.groupClaimed
		)
		t.expect(CodeDesk.claimGroup(spec, data, true).kind == "claimed", "once per save")
		t.expect(CodeDesk.verdict(r).ok and CodeDesk.verdict(r).text == CodeDesk.TEXT.joined)
	end)
end
