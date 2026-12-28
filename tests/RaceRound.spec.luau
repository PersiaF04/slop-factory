-- RaceRound (#1862 R2): ready opens a FILL-second lobby, bots fill to RACERS at the
-- 3-2-1, positions feed the loop, and finishers card through deps.finish.
local RaceLoop = require("../templates/simulator/src/shared/RaceLoop")
local RaceRound = require("../templates/simulator/src/server/RaceRound")
local RaceSync = require("../templates/simulator/src/shared/RaceSync")
local RaceTrack = require("../templates/simulator/src/shared/RaceTrack")
local RaceTracks = require("../templates/simulator/src/shared/RaceTracks")

local S, track = RaceTrack, RaceTracks[1]

local function rig()
	local pushes, speeds, finishes = {}, {}, {}
	local round = RaceRound.new({
		S = S,
		track = track,
		hub = {
			begin = function(p)
				return p ~= "busy"
			end,
		},
		sync = function(lobbyMap, field, phase, extra)
			local loop = field and field.loop
			for p in lobbyMap do
				local more = RaceSync.fields(
					loop,
					"meadow",
					field and #field.racers or 0,
					loop and loop.racer(p),
					extra
				)
				more.phase = phase
				table.insert(pushes, more)
			end
		end,
		start = function(lobbyMap)
			local loop, racers = RaceLoop.new(S, track), {}
			for p in lobbyMap do
				table.insert(racers, p)
				loop.join(p)
			end
			while #racers < RaceRound.RACERS do
				local bot = {}
				table.insert(racers, bot)
				loop.join(bot, bot)
			end
			return { loop = loop, racers = racers }
		end,
		pos = function(_, r)
			return S.checkpoint(track, r.run.next) -- everyone flies the tube each tick
		end,
		speed = function(p, m)
			speeds[p] = m
		end,
		finish = function(p, run)
			finishes[p] = run
			return { place = run.place, time = run.time }
		end,
	})
	return round, pushes, speeds, finishes
end

return function(t)
	t.test("ready fills the lobby, 3-2-1 starts, everyone cards", function()
		local round, pushes, speeds, finishes = rig()
		t.expect(round.ready("busy", 0) == false, "the hub vetoes a busy player")
		t.expect(round.boost("a", 0) == false, "no race, no boost")
		t.expect(round.ready("a", 0) and round.ready("b", 1), "both ready")
		t.expect(pushes[1].countdown == RaceRound.FILL, "fill countdown")
		round.tick(15, 0.1)
		round.tick(18, 0.1) -- fill → count → racing
		t.expect(pushes[#pushes].phase == "racing" and pushes[#pushes].of == 4, "bots fill to four")
		for i = 1, S.CHECKPOINTS * S.LAPS + 2 do
			round.tick(18 + i * 0.1, 0.1)
		end
		t.expect(finishes.a and finishes.b, "both finish")
		t.expect(pushes[#pushes].result and speeds.a == 1, "the card, the speed reset")
		round.leave("a")
	end)
end
