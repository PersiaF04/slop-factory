local Accessibility = require("../packages/framework/src/Accessibility")
local Style = require("../packages/framework/src/Style")
local Spring = require("../packages/framework/src/Spring")
local RewardFx = require("../packages/framework/src/RewardFx")

local RARITIES = {
	{ name = "Common", weight = 70 },
	{ name = "Rare", weight = 25 },
	{ name = "Legendary", weight = 5 },
}

return function(t)
	t.test("rank follows the spec's rarity order", function()
		t.expect(RewardFx.rank(RARITIES, "Common") == 1)
		t.expect(RewardFx.rank(RARITIES, "Legendary") == 3)
		t.expect(RewardFx.rank(RARITIES, "MadeUp") == nil, "unknown rarity has no rank")
	end)

	t.test("only rarer-than-common pulls are toast-worthy", function()
		t.expect(not RewardFx.isToastWorthy(RARITIES, "Common"))
		t.expect(RewardFx.isToastWorthy(RARITIES, "Rare"))
		t.expect(RewardFx.isToastWorthy(RARITIES, "Legendary"))
		t.expect(not RewardFx.isToastWorthy(RARITIES, "MadeUp"), "unknown rarity never toasts")
	end)

	t.test("reveals slow down as rarity climbs", function()
		t.expect(RewardFx.revealSeconds(RARITIES, "Common") == 0)
		t.expect(RewardFx.revealSeconds(RARITIES, "Rare") == 0.6)
		t.expect(RewardFx.revealSeconds(RARITIES, "Legendary") == 1.2)
		t.expect(RewardFx.revealSeconds(RARITIES, "MadeUp") == 0)
	end)

	t.test("colours step up the rarity ladder", function()
		t.expect(RewardFx.rarityColour(RARITIES, "Common") == RewardFx.RANK_COLOURS[1])
		t.expect(RewardFx.rarityColour(RARITIES, "Legendary") == RewardFx.RANK_COLOURS[3])
		local many = {
			{ name = "a" },
			{ name = "b" },
			{ name = "c" },
			{ name = "d" },
			{ name = "e" },
			{ name = "f" },
		}
		t.expect(RewardFx.rarityColour(many, "e") == RewardFx.RANK_COLOURS[5], "the million's hue")
		t.expect(RewardFx.rarityColour(many, "f") == RewardFx.RANK_COLOURS[5], "clamped at the top")
	end)

	t.test("pop text signs gains and spends", function()
		t.expect(RewardFx.popText(25, "Cash") == "+25 Cash")
		t.expect(RewardFx.popText(-10, "Cash") == "-10 Cash")
	end)

	t.test("the counter eases and lands exactly, never jumping", function()
		t.expect(RewardFx.counterValue(0, 100, 0) == 0)
		t.expect(RewardFx.counterValue(0, 100, 1) == 100)
		local mid = RewardFx.counterValue(0, 100, 0.5)
		t.expect(mid > 50, "eased past halfway")
		t.expect(RewardFx.counterValue(100, 0, 1) == 0, "counts down too")
	end)

	t.test("at most MAX_VISIBLE rewards show at once", function()
		local queue = { "a", "b", "c", "d", "e" }
		t.expect(#RewardFx.take(queue) == 3)
		t.expect(#RewardFx.take(queue, 2) == 2)
		t.expect(#RewardFx.take({ "a" }) == 1)
	end)

	t.test("toasts fire for rare pulls only, to every client", function()
		local fired = {}
		local remote = {
			FireAllClients = function(_, event)
				table.insert(fired, event)
			end,
		}
		local pull = { player = "Alex", item = "Toastronaut", rarity = "Common" }
		t.expect(not RewardFx.toast(remote, RARITIES, pull) and #fired == 0)
		t.expect(
			RewardFx.toast(
				remote,
				RARITIES,
				{ player = "Alex", item = "Toastronaut", rarity = "Legendary" }
			)
		)
		t.expect(#fired == 1 and fired[1].item == "Toastronaut")
		t.expect(
			RewardFx.toastText("Alex", "Toastronaut", "Legendary")
				== "Alex pulled Legendary Toastronaut!"
		)
	end)

	t.test("motion presets exist and the bar spring never overshoots", function()
		for _, name in { "pop", "panel", "bar", "toast" } do
			local m = Style.MOTION[name]
			t.expect(m and m.damping > 0 and m.frequency > 0, name)
		end
		local bar = Style.MOTION.bar
		local s = Spring.new(0, bar.damping, bar.frequency)
		local last = 0
		for _ = 1, 200 do
			Spring.step(s, 1, 1 / 60)
			t.expect(s.position <= 1 and s.position >= last, `bar at {s.position}`)
			last = s.position
		end
	end)

	t.test("a burst of retargets counts up to the last total, never backwards", function()
		local counter = RewardFx.counter(0)
		local shown, totals = {}, { 10, 25, 40 }
		for frame = 1, 120 do
			-- three coin pickups land within the first 0.2 s
			local total = totals[math.min(3, math.ceil(frame / 4))]
			table.insert(shown, RewardFx.counterStep(counter, total, 1 / 60))
		end
		for i = 2, #shown do
			t.expect(shown[i] >= shown[i - 1], `stepped back at frame {i}`)
		end
		t.expect(shown[1] < 10 and shown[#shown] == 40, `ends on {shown[#shown]}`)
	end)

	t.test("reduced motion shows the total at once", function()
		local settings = Accessibility.defaults()
		settings.reducedMotion = true
		t.expect(RewardFx.counterStep(RewardFx.counter(0), 500, 1 / 60, settings) == 500)
	end)

	t.test(
		"a roller eases to each new target, retargets from what it shows, snaps at 0 s",
		function()
			local roll = RewardFx.roller(0)
			t.expect(RewardFx.roll(roll, 0, 0, 0.6) == 0, "nothing to roll")
			t.expect(RewardFx.roll(roll, 100, 1, 0.6) == 0, "starts from the shown value")
			local mid = RewardFx.roll(roll, 100, 1.3, 0.6)
			t.expect(mid > 0 and mid < 100, `visibly counting at half time: {mid}`)
			t.expect(RewardFx.roll(roll, 40, 1.3, 0.6) == mid, "a new target starts where it shows")
			t.expect(RewardFx.roll(roll, 40, 2, 0.6) == 40, "ends exactly on the target")
			t.expect(RewardFx.roll(RewardFx.roller(5), 90, 0, 0) == 90, "reduced motion snaps")
		end
	)
end
