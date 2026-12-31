-- Tempest launch readiness (#981): the real clock at the first live window's five edges.
local Config = require("../games/kite-rush/Config")
local Economy = require("../packages/framework/src/Economy")
local EventKites = require("../templates/simulator/src/shared/EventKites")
local Patchwork = require("../templates/simulator/src/server/Patchwork")
local Raid = require("../templates/simulator/src/server/Raid")
local Rules = require("../templates/simulator/src/shared/Rules")

local LIVE = Config.publish.livePlaceId
local START, ENDS = Config.event.starts, Config.event.ends
local MID = START + 25 * 3600 + 60 -- Sat 19:01 UTC: the hourly raid is on

local function raidState(raid: any, at: number): any
	return raid.state(at)
end

return function(t)
	t.test("the live place keeps the real window, unlike the Dev override", function()
		t.expect(LIVE ~= Config.publish.devPlaceId, "the live place id is not Dev")
		t.expect(START == 1799431200 and ENDS == 1799690400, "Fri 18:00 to Mon 18:00 UTC")
		t.expect(START % 3600 == 0 and ENDS % 3600 == 0, "both edges sit on the raid hour")
		t.expect(Patchwork.CHECK <= 1, "the live flips within a second, not up to 30 s late")
	end)

	t.test("the map transform and Static follow the five live-clock points", function()
		local applied, reverted = 0, 0
		local watch = Patchwork.watch(Config, Rules, LIVE, {
			nodes = function()
				return { { name = "Hub", at = { x = 0, y = 0, z = 0 } } }
			end,
			apply = function()
				applied += 1
				return function()
					reverted += 1
				end
			end,
		})
		local points = {
			{ "one minute before", START - 60, false },
			{ "the start", START, true },
			{ "mid-weekend", MID, true },
			{ "the end", ENDS, false },
			{ "one minute after", ENDS + 60, false },
		}
		for _, point in points do
			local at, want = point[2], point[3]
			watch.tick(at)
			t.expect((Rules.event(Config, at, LIVE)) == want, `{point[1]}: event {tostring(want)}`)
			t.expect(
				Rules.eventStatic(Config, "perTap", at, LIVE) == (if want then 1 else 0),
				point[1]
			)
		end
		t.expect(applied == 1 and reverted == 1 and not watch.on(), "applied once, reverted once")
	end)

	t.test(
		"the live raid opens on the hour, warns for 300 s, and stops outside the window",
		function()
			local raid = Raid.new(Config, Rules, {
				players = function()
					return {}
				end,
				pay = function() end,
				income = function()
					return 0
				end,
				placeId = LIVE,
			})
			t.expect(raidState(raid, START - 60).phase == "off", "no pre-launch warning in live")
			t.expect(
				raidState(raid, START).phase == "on" and raidState(raid, START).left == 180,
				"start raid"
			)
			local state = raidState(raid, MID)
			t.expect(state.phase == "on" and state.left == 120, `mid-weekend raid: {state.phase}`)
			local warnAt = START + 26 * 3600 - 60
			state = raidState(raid, warnAt)
			t.expect(state.phase == "warn" and state.left == 60, "the next raid's 300 s warning")
			t.expect(
				raidState(raid, ENDS - 60).phase == "off",
				"no false warning for a raid the end cancels"
			)
			t.expect(raidState(raid, ENDS).phase == "off", "no raid exactly at the end")
			t.expect(raidState(raid, ENDS + 60).phase == "off", "no raid after the end")
		end
	)

	t.test("event kites sell only in-window and owned kites keep flying after it", function()
		local economy, data = Economy.new(Config.currencies), Rules.defaults(Config)
		data.currencies.Static = 100000
		local function on(at: number): boolean
			return Rules.event(Config, at, LIVE)
		end
		t.expect(
			not EventKites.buy(Config, economy, "p", data, "hammer", on(START - 60)),
			"no pre-sale"
		)
		t.expect(EventKites.buy(Config, economy, "p", data, "hammer", on(START)), "sold at launch")
		t.expect(EventKites.equip(Config, data, "hammer"), "equipped during the event")
		t.expect(EventKites.buy(Config, economy, "p", data, "frisbee", on(MID)), "sold mid-weekend")
		t.expect(data.eventKite == "hammer" and EventKites.bonus(Config, data) == 1, "mid-flight")
		t.expect(
			not EventKites.buy(Config, economy, "p", data, "cloak", on(ENDS)),
			"no sale at end"
		)
		t.expect(
			not EventKites.buy(Config, economy, "p", data, "cloak", on(ENDS + 60)),
			"no sale after"
		)
		t.expect(
			EventKites.owns(data, "hammer") and data.eventKite == "hammer",
			"the hammer is kept"
		)
		t.expect(EventKites.bonus(Config, data) == 1, "its x2 bonus remains after the event")
		for _, point in
			{
				{ START - 60, false },
				{ START, true },
				{ MID, true },
				{ ENDS, false },
				{ ENDS + 60, false },
			}
		do
			local rows = EventKites.shown(Config, { "hammer" }, on(point[1]))
			t.expect(rows.hammer == true, `hammer row at {point[1]}`)
			t.expect((rows.frisbee == true) == point[2], `sale rows at {point[1]}`)
		end
	end)
end
