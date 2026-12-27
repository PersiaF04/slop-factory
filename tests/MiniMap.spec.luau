-- MiniMap (#1200): the minimap card's north-up projection, the compass strip's tape and ticks,
-- the nearest thermals and chests, the objective zone and its distance label.
local MiniMap = require("../templates/simulator/src/shared/MiniMap")

local function near(a: number?, b: number): boolean
	return a ~= nil and math.abs(a - b) < 1e-9
end

return function(t)
	t.test("bearings are degrees clockwise from north (-Z)", function()
		t.expect(near(MiniMap.bearing(0, -10), 0), "north")
		t.expect(near(MiniMap.bearing(10, 0), 90), "east")
		t.expect(near(MiniMap.bearing(0, 10), 180), "south")
		t.expect(near(MiniMap.bearing(-10, 0), 270), "west")
		t.expect(MiniMap.bearing(0, 0) == 0, "no offset, no NaN")
	end)

	t.test("the card is north-up with the player in the middle, zone pads to scale", function()
		local R = MiniMap.RANGE
		local u, v, pinned = MiniMap.project(0, 0)
		t.expect(near(u, 0.5) and near(v, 0.5) and not pinned, "the player")
		u, v = MiniMap.project(R / 2, -R)
		t.expect(near(u, 0.75) and near(v, 0), "east and north is up-right, the rim at RANGE")
		u, v = MiniMap.project(R * 2.5, 0)
		t.expect(u == nil and v == nil, "past RANGE a thermal or chest is off the card")
		u, v, pinned = MiniMap.project(R * 4, 0, true)
		t.expect(pinned and near(u, 1 - MiniMap.EDGE) and near(v, 0.5), "the objective pins")
		u, v, pinned = MiniMap.project(-R * 3, R * 3, true)
		t.expect(pinned and near(u, MiniMap.EDGE) and near(v, 1 - MiniMap.EDGE), "on its bearing")
		local w
		u, v, w = MiniMap.area(100, 0, 40, 200)
		t.expect(near(u, 0.75) and near(v, 0.5) and near(w, 0.2), "half 40 of range 200")
	end)

	t.test("the strip centres the heading and pins the objective to its ends", function()
		t.expect(near(MiniMap.tape(90, 90, 150), 0.5), "dead ahead is the middle")
		t.expect(near(MiniMap.tape(15, 345, 150), 0.5 + 30 / 150), "wraps through north")
		t.expect(MiniMap.tape(180, 0, 150) == nil, "behind you is off the strip")
		t.expect(MiniMap.tape(200, 0, 150, true) == 0, "pinned left when it is behind-left")
		t.expect(MiniMap.tape(120, 0, 150, true) == 1, "pinned right when it is behind-right")
	end)

	t.test("ticks every 15 degrees, letters on the cardinals, left to right", function()
		local ticks = MiniMap.ticks(0, 150)
		t.expect(#ticks == 11, `-75..75 holds 11 ticks, got {#ticks}`)
		t.expect(ticks[6].label == MiniMap.TEXT.north and near(ticks[6].t, 0.5), "N mid-strip")
		t.expect(ticks[1].t < ticks[2].t and ticks[1].label == nil, "sorted, plain ticks")
		local east = MiniMap.ticks(90, 150)
		t.expect(east[6].label == MiniMap.TEXT.east, "facing east")
	end)

	t.test("the nearest pins in range, nearest first, at most n", function()
		local pins = { { x = 50, z = 0 }, { x = 10, z = 0 }, { x = 500, z = 0 }, { x = 0, z = 30 } }
		local got = MiniMap.nearest(pins, 0, 0, 2, 240)
		t.expect(#got == 2 and got[1] == pins[2] and got[2] == pins[4], "the two nearest")
		t.expect(#MiniMap.nearest(pins, 0, 0, 9, 240) == 3, "the far one is out of range")
		t.expect(#MiniMap.nearest({}, 0, 0, 3, 240) == 0, "none")
	end)

	t.test("the objective is the first paid zone not open yet", function()
		local zones = { { id = "a", cost = 0 }, { id = "b", cost = 10 }, { id = "c", cost = 99 } }
		local open = { b = true }
		local function isOpen(id)
			return open[id] == true
		end
		t.expect(MiniMap.objective(zones, isOpen).id == "c", "b is open, so c")
		open.c = true
		t.expect(MiniMap.objective(zones, isOpen) == nil, "all open: no objective")
	end)

	t.test("the distance reads whole studs, then thousands", function()
		t.expect(MiniMap.distance(84.6) == "85 studs", MiniMap.distance(84.6))
		t.expect(MiniMap.distance(1234) == "1.2K studs", MiniMap.distance(1234))
		t.expect(MiniMap.distance(3000) == "3K studs", MiniMap.distance(3000))
		t.expect(MiniMap.distance(-4) == "0 studs", "never negative")
	end)
	t.test("a world snapshot becomes the card's view or the strip's", function()
		local w = {
			x = 0,
			z = 0,
			look = { x = 0, z = -1 }, -- facing north
			zones = { { x = 0, z = 0, half = 40, name = "Meadow" }, { x = 200, z = 0, half = 40 } },
			thermals = { { x = 0, z = -60 }, { x = 0, z = 60 } },
			chests = { { x = 30, z = -30, ready = true }, { x = 9000, z = 0 } },
			objective = { id = "c", name = "Storm Peak", x = 1000, z = 0 },
		}
		local card = MiniMap.view(w, false)
		t.expect(card.heading == 0 and card.zones[1].here and not card.zones[2].here, "zones")
		t.expect(#card.thermals == 2 and #card.chests == 1 and card.chests[1].ready, "in range")
		local o = card.objective
		t.expect(o.id == "c" and near(o.u, 1 - MiniMap.EDGE) and o.text == "1K studs", "pinned")
		t.expect(card.zones[1].name == "Meadow" and o.name == "Storm Peak", "the card's names")
		local strip = MiniMap.view(w, true)
		t.expect(#strip.zones == 0 and #strip.ticks == 11, "the strip has ticks, no pads")
		t.expect(#strip.thermals == 1 and near(strip.thermals[1], 0.5), "the one behind is off")
		t.expect(strip.chests[1].t > 0.5 and strip.objective.t == 1, "NE right of N; pinned")
	end)
end
