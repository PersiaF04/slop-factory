-- Sky Rings on the server (#852 lane D): passes judged by kite reach from the character, and one
-- shower per trail, paid on the last ring or when the trail closes.
local Rings = require("../templates/simulator/src/server/Rings")
local RingsTutor = require("../templates/simulator/src/client/RingsTutor")
local SkyRings = require("../templates/simulator/src/shared/SkyRings")
local Tutorials = require("../templates/simulator/src/shared/Tutorials")

local SPEC = { every = 60, open = 20, count = 2, radius = 8, pay = 10, full = 2, rare = 0.5 }
local ANCHOR = { x = 100, y = 0, z = -50 }

local function make()
	local paid, where = {}, {}
	local rings = Rings.new(SPEC, 7, SkyRings, {
		anchor = function()
			return ANCHOR
		end,
		at = function(player)
			return where[player]
		end,
		gain = function()
			return 3
		end,
		pay = function(player, breeze, rare)
			table.insert(paid, { player = player, breeze = breeze, rare = rare })
			return { { currency = "Breeze", amount = breeze } }
		end,
		roll = function()
			return 0.25
		end,
	})
	-- Stands `player` right under ring `i` of trail `n`, `off` studs past kite reach.
	local function under(player: any, n: number, i: number, off: number)
		local spot = SkyRings.spot(SPEC, ANCHOR, n, i, 7)
		where[player] = { x = spot.x, y = spot.y - SkyRings.SKY.reach - off, z = spot.z }
	end
	return rings, paid, under
end

return function(t)
	t.test("rings sit above the anchor inside the sky box", function()
		local s, lift = SkyRings.SKY.span, SkyRings.SKY.lift
		for i = 1, SPEC.count do
			local spot = SkyRings.spot(SPEC, ANCHOR, 3, i, 7)
			local mid = ANCHOR.x + SkyRings.SKY.ahead -- #1756: the box sits `ahead` east of the pad
			t.expect(math.abs(spot.x - mid) <= s.x and math.abs(spot.z - ANCHOR.z) <= s.z)
			t.expect(math.abs(spot.y - lift) <= s.y, "around the lift height")
		end
	end)

	t.test("a pass needs a character, an open trail and the ring within reach", function()
		local rings, paid, under = make()
		local ana = { Name = "ana" }
		t.expect(select(2, rings.pass(ana, 1, 1)) == "no character")
		under(ana, 1, 1, 0)
		t.expect(select(2, rings.pass(ana, 30, 1)) == "no trail is open")
		under(ana, 1, 1, SPEC.radius + 1)
		t.expect(select(2, rings.pass(ana, 61, 1)) == "missed the ring", "too far below")
		under(ana, 1, 1, SPEC.radius)
		t.expect(rings.pass(ana, 61, 1) == true and #paid == 0, "within reach, not paid yet")
	end)

	t.test("the last ring pays the full shower at once, and only once", function()
		local rings, paid, under = make()
		local ana = { Name = "ana" }
		under(ana, 1, 1, 0)
		rings.pass(ana, 61, 1)
		under(ana, 1, 2, 0)
		t.expect(rings.pass(ana, 62, 2) == true)
		t.expect(#paid == 1 and paid[1].breeze == 2 * 10 * 3 * 2 and paid[1].rare, "x full, rare")
		rings.tick(90)
		t.expect(#paid == 1, "the closing tick pays nothing more")
	end)

	t.test("a trail that closes part-way pays what was passed on the next tick", function()
		local rings, paid, under = make()
		local ana = { Name = "ana" }
		under(ana, 1, 1, 0)
		rings.pass(ana, 61, 1)
		rings.tick(70)
		t.expect(#paid == 0, "still open")
		rings.tick(81)
		t.expect(#paid == 1 and paid[1].breeze == 30 and not paid[1].rare, "1 ring x 10 x 3")
		rings.tick(82)
		t.expect(#paid == 1, "once")
	end)

	t.test("a first guided run widens the rings, finishes and cards", function()
		local rings, paid, under = make()
		local ana = { Name = "ana" }
		local save = { tutorials = {} }
		local api = Tutorials.new({
			save = function()
				return save
			end,
			push = function() end,
		})
		local sent = {}
		rings.wire(api, function(_, score)
			return { id = "rings", score = score, rewards = {} }
		end, function(player, result)
			sent[player] = result
		end)
		local offs = { SPEC.radius * 1.2, SPEC.radius * 1.2 } -- even the entry ring forgives
		for i = 1, SPEC.count do
			under(ana, 1, i, offs[i])
			t.expect(rings.pass(ana, 60 + i, i), `guided ring {i}`)
		end
		t.expect(save.tutorials.rings == true, "Tutorials.finish saved the guided run")
		t.expect(sent[ana] and sent[ana].score == SPEC.count, "the result card's score")
		t.expect(sent[ana].rewards[1].currency == "Breeze", "the paid shower rides the card")
		t.expect(#paid == 1, "the full trail paid once")
		local step = { id = "first", text = "Fly through the first ring" }
		t.expect(RingsTutor.line(step, "touch") == "Drag to look through the ring")
		t.expect(RingsTutor.line(step, "gamepad") == "Tilt the right stick toward the ring")
		t.expect(RingsTutor.line(step, "keyboard") == "Right-drag toward the ring")
	end)

	-- #1756 bug 5: a veteran's run ends on the card too, not only the guided first trail.
	t.test("a non-guided run's settle still sends the result card", function()
		local rings, _, under = make()
		local ana = { Name = "ana" }
		local sent = {}
		rings.wire(nil, function(_, score)
			return { id = "rings", score = score, rewards = {} }
		end, function(player, result)
			sent[player] = result
		end)
		under(ana, 1, 1, 0)
		rings.pass(ana, 61, 1)
		rings.tick(81) -- the trail closed with ring 1 passed
		t.expect(sent[ana] and sent[ana].score == 1, "the closing settle sends the card")
		t.expect(sent[ana].rewards[1].currency == "Breeze", "the paid shower rides the card")
	end)
end
