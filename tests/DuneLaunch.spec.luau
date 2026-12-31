-- Spice-Breeze launch readiness (#1017): the real live window at its five edges.
local Config = require("../games/kite-rush/Config")
local Economy = require("../packages/framework/src/Economy")
local EventKites = require("../templates/simulator/src/shared/EventKites")
local Rules = require("../templates/simulator/src/shared/Rules")
local SandPortal = require("../templates/simulator/src/server/SandPortal")

local VIEW = Rules.eventView(Config, "dune")
local EVENT = Config.events[1]
local LIVE = Config.publish.livePlaceId
local DUNE = Config.publish.eventPlaceIds.dune
local START, ENDS = EVENT.starts, EVENT.ends
local MID = START + 25 * 3600 + 70 -- Sat 19:01:10 UTC: the Wurm is erupting

local function on(at: number, place: number?): boolean
	return Rules.event(VIEW, at, place or LIVE)
end

return function(t)
	t.test("the real window and Wurm clock align to the half hour", function()
		t.expect(START == 1800640800 and ENDS == 1800900000, "Fri 18:00 to Mon 18:00 UTC")
		t.expect(START % 1800 == 0 and ENDS % 1800 == 0, "both edges sit on the Wurm clock")
		t.expect(Rules.eventPlaceId(Config, "dune") == DUNE and DUNE ~= LIVE, "a separate place")
	end)

	t.test("hub Spice, the Wurm schedule and kites obey the five live-clock points", function()
		local economy, data = Economy.new(Config.currencies), Rules.defaults(Config)
		data.currencies.Spice = 100000
		for _, point in
			{
				{ "one minute before", START - 60, false },
				{ "the start", START, true },
				{ "mid-weekend", MID, true },
				{ "the end", ENDS, false },
				{ "one minute after", ENDS + 60, false },
			}
		do
			local label, at, want = point[1], point[2], point[3]
			t.expect(on(at) == want, `{label}: hub event {tostring(want)}`)
			t.expect(Rules.eventStatic(VIEW, "perTap", at, LIVE) == (if want then 1 else 0), label)
		end
		t.expect(on(ENDS + 60, DUNE), "the dune place itself remains always-on once entered")
		local phase, left = Rules.wurm(EVENT, START)
		t.expect(phase == "rumble" and left == 60, "launch starts with the 60 s rumble")
		phase, left = Rules.wurm(EVENT, MID)
		t.expect(phase == "erupt" and left == 170, `mid-weekend eruption: {phase}`)
		t.expect(Rules.wurm(EVENT, ENDS) == "rumble", "the raw clock continues at the end")
		t.expect(not EventKites.buy(VIEW, economy, "p", data, "thopter", on(START - 60)))
		t.expect(EventKites.buy(VIEW, economy, "p", data, "thopter", on(START)), "sold at launch")
		t.expect(EventKites.buy(VIEW, economy, "p", data, "skiff", on(MID)), "sold mid-weekend")
		t.expect(not EventKites.buy(VIEW, economy, "p", data, "wurm_rider", on(ENDS)))
		t.expect(EventKites.equip(VIEW, data, "thopter") and EventKites.bonus(VIEW, data) == 0.5)
	end)

	t.test("the hub portal shows and teleports only while the real window runs", function()
		local cf = setmetatable({}, {
			__mul = function(a)
				return a
			end,
		})
		local function any()
			return cf
		end
		local function connect()
			return { Connect = function() end }
		end
		local rbx = {
			Instance = {
				new = function()
					return { Triggered = connect(), Touched = connect() }
				end,
			},
			Vector3 = { new = any },
			CFrame = { new = any, Angles = any },
			Color3 = { fromRGB = any },
			Enum = { Material = {}, PartType = {}, KeyCode = {} },
		}
		local hops, clock, at, wantHops = {}, 0, START, 0
		local portal = SandPortal.start(
			{
				rbx = rbx,
				on = function()
					return on(at)
				end,
				placeId = DUNE,
				teleport = function(id, player)
					table.insert(hops, `{player}:{id}`)
				end,
				playerOf = function()
					return nil
				end,
			},
			cf,
			"hub",
			Rules.DUNE_TEXT,
			function()
				return clock
			end
		)
		for i, point in
			{
				{ START - 60, false },
				{ START, true },
				{ MID, true },
				{ ENDS, false },
				{ ENDS + 60, false },
			}
		do
			at = point[1]
			portal.refresh()
			t.expect((portal.model.Parent ~= nil) == point[2], `visibility at {point[1]}`)
			clock += 6
			portal.hop(`p{i}`)
			wantHops += if point[2] then 1 else 0
			t.expect(#hops == wantHops, `hop at {point[1]}`)
		end
	end)
end
