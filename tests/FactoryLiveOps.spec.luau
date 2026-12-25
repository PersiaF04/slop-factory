local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Spec = require("../tools/factory/spec")

local function parse(game: string, template: string, liveops: any): (any, string)
	local spec = serde.decode("yaml", fs.readFile(`games/{game}/spec.yaml`))
	spec.liveops = liveops
	local parsed, errors = Spec.parse(serde.encode("yaml", spec), template)
	return parsed, table.concat(errors, "\n")
end

return function(t)
	t.test("without a liveops block: first currency, 7 rising rewards, 0 UTC, no events", function()
		local spec, errors = parse("kite-rush", "simulator", nil)
		t.expect(spec ~= nil, errors)
		local streak = spec.liveops.streak
		t.expect(streak.currency == "Breeze" and streak.resetHour == 0 and #streak.rewards == 7)
		for day = 2, 7 do
			t.expect(streak.rewards[day] > streak.rewards[day - 1], "rewards rise")
		end
		t.expect(#spec.liveops.events == 0)
		local obby = parse("lantern-climb", "obby", nil)
		t.expect(obby.liveops.streak == nil, "no currency, no default streak")
	end)

	t.test("a spec's own streak and events are kept", function()
		local spec, errors = parse("kite-rush", "simulator", {
			streak = { currency = "Gems", rewards = { 1, 2 }, resetHour = 5, pause = true },
			events = { { id = "frost", startsAt = 10, endsAt = 20, boost = 1 } },
		})
		t.expect(spec ~= nil, errors)
		t.expect(spec.liveops.streak.currency == "Gems" and spec.liveops.events[1].id == "frost")
		t.expect(spec.liveops.streak.pause == true, "a paused streak is kept")
	end)

	t.test("errors name the liveops field", function()
		for expected, liveops in
			{
				["liveops.streak.currency: unknown currency Gold"] = {
					streak = { currency = "Gold", rewards = { 1 } },
				},
				["liveops.streak.resetHour: must be <= 23"] = {
					streak = { rewards = { 1 }, resetHour = 24 },
				},
				["liveops.events[1] (x): endsAt must be after startsAt"] = {
					events = { { id = "x", startsAt = 20, endsAt = 10 } },
				},
				["liveops.events[1].colour: is not allowed"] = {
					events = { { id = "x", startsAt = 1, endsAt = 2, colour = "red" } },
				},
			}
		do
			local _, errors = parse("kite-rush", "simulator", liveops)
			t.expect(
				string.find(errors, expected, 1, true),
				`expected "{expected}", got:\n{errors}`
			)
		end
	end)
end
