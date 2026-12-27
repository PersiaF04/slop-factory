-- Zone gates' pure rules (#1193): which zones get a gate, where gates stand, a gate's card for
-- one player, and which gates just opened. The plan fits every Kite Rush gate on its hub.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local MapKit = require("../packages/framework/src/MapKit")
local IslandDress = require("../templates/simulator/src/server/IslandDress")
local Landmarks = require("../templates/simulator/src/server/Landmarks")
local ZoneGates = require("../templates/simulator/src/shared/ZoneGates")

local ZONES = {
	{ id = "meadow", name = "Meadow", cost = 0 },
	{ id = "cliffs", name = "Windy Cliffs", cost = 5000 },
	{ id = "aurora", name = "Toaster Galaxy", cost = 3.6e9, rebirths = 100 },
}
local function abbreviate(n: number): string
	return if n >= 1e9 then `{n / 1e9}B` else tostring(n)
end

return function(t)
	t.test("every paid zone gets a gate, in spec order", function()
		local zones = ZoneGates.zones({ zones = ZONES })
		t.expect(#zones == 2 and zones[1].id == "cliffs" and zones[2].id == "aurora")
		t.expect(#ZoneGates.zones({}) == 0)
	end)

	t.test("gates face their islands, step off scenery and lanes, and stay apart", function()
		local headings = { { zone = "a", angle = 0 }, { zone = "b", angle = 0.01 } }
		local blocked = { { x = 100, z = 0, ex = 4, ez = 4 } } -- a stall on the east heading
		local spots = ZoneGates.plan({ x = 0, z = 0 }, 100, headings, blocked, {})
		t.expect(#spots == 2, `{#spots} placed`)
		for i, s in spots do
			t.expect(math.abs(math.sqrt(s.x ^ 2 + s.z ^ 2) - 100) < 1e-6, "on the ring")
			t.expect(math.abs(s.x - 100) >= 4 + ZoneGates.CLEAR or math.abs(s.z) >= 14, "clear")
			t.expect(math.abs(s.angle) <= math.rad(ZoneGates.SWEEP) + 1e-9, "near its heading")
			for j = i + 1, #spots do
				t.expect((spots[j].x - s.x) ^ 2 + (spots[j].z - s.z) ^ 2 >= ZoneGates.APART ^ 2)
			end
		end
		local lane = ZoneGates.plan({ x = 0, z = 0 }, 100, { headings[1] }, {}, { 0 })[1]
		t.expect(math.abs(lane.angle) * 100 >= ZoneGates.CLEAR * 2, "off the path's lane")
		local walled = { { x = 0, z = 0, ex = 500, ez = 500 } }
		t.expect(#ZoneGates.plan({ x = 0, z = 0 }, 100, headings, walled, {}) == 0, "left out")
	end)

	t.test("a gate's card reads open, ready, short of rebirths or short of currency", function()
		local cliffs, aurora = ZONES[2], ZONES[3]
		local open = { open = true, balance = 0, rebirths = 0 }
		t.expect(ZoneGates.state(cliffs, open) == "open")
		local card = ZoneGates.card(cliffs, "open", open, "Breeze", abbreviate)
		t.expect(card.action == ZoneGates.TEXT.travel and not card.locked and card.needs == nil)
		local rich = { open = false, balance = 9000, rebirths = 0 }
		t.expect(ZoneGates.state(cliffs, rich) == "ready")
		card = ZoneGates.card(cliffs, "ready", rich, "Breeze", abbreviate)
		t.expect(card.price == "5000 Breeze" and card.action == ZoneGates.TEXT.unlock)
		t.expect(card.locked and card.title == "Windy Cliffs")
		local poor = { open = false, balance = 1000, rebirths = 200 }
		t.expect(ZoneGates.state(cliffs, poor) == "short")
		t.expect(
			ZoneGates.card(cliffs, "short", poor, "Breeze", abbreviate).needs == "Need 4000 more"
		)
		t.expect(
			ZoneGates.state(aurora, { open = false, balance = 1e12, rebirths = 5 }) == "rebirths"
		)
		card = ZoneGates.card(aurora, "rebirths", poor, "Breeze", abbreviate)
		t.expect(card.needs == "Needs 100 rebirths" and card.price == "3.6B Breeze")
	end)

	t.test("only gates that opened since the last view burst; the first view is quiet", function()
		t.expect(#ZoneGates.opened(nil, { cliffs = true }) == 0)
		local opened = ZoneGates.opened(
			{ cliffs = true },
			{ cliffs = true, peak = true, reef = false }
		)
		t.expect(#opened == 1 and opened[1] == "peak")
	end)

	t.test(
		"every Kite Rush gate fits on the hub's rim, clear of its scenery and windmills",
		function()
			local map =
				roblox.deserializeModel(fs.readFile("games/kite-rush/map/KiteRushMap.rbxm"))[1]
			IslandDress.dress(map.Zones, roblox, MapKit, "kite-rush", { { x = 500, z = 500 } }) -- windmills
			local hub = map.Zones["1_Meadow_Hub"]
			local discs = IslandDress.discs(hub)
			local c = discs[1]
			local blocked = Landmarks.blocked(hub, c.top)
			local headings = {}
			for i = 1, 13 do -- the hub's 13 paid zones, spread round like the islands
				table.insert(headings, { zone = `z{i}`, angle = i * 2 * math.pi / 13 })
			end
			local ring = c.radius * ZoneGates.RING
			local spots = ZoneGates.plan(
				c,
				ring,
				headings,
				blocked,
				{ 0, math.pi / 2, math.pi, -math.pi / 2 }
			)
			t.expect(#spots == 13, `{#spots} of 13 gates fit`)
		end
	)
end
