-- Cinema (#1216): the server holds a player still for a cutscene beat, sends it once, and
-- frees them when it ends, when they skip or when they leave.
local Cinema = require("../templates/simulator/src/server/Cinema")
local Cutscene = require("../templates/simulator/src/shared/Cutscene")

local function rig()
	local w = { fired = {}, logs = {}, timers = {}, clock = 0, roots = {} }
	w.cinema = Cinema.new({
		beats = Cutscene,
		fire = function(player, id, anchor, length)
			table.insert(w.fired, { player = player, id = id, anchor = anchor, length = length })
		end,
		root = function(player)
			return w.roots[player]
		end,
		delay = function(seconds, fn)
			table.insert(w.timers, { at = w.clock + seconds, fn = fn })
		end,
		now = function()
			return w.clock
		end,
		log = function(_, name, value)
			table.insert(w.logs, `{name}={value}`)
		end,
	})
	function w.run(to: number) -- advance the clock, firing due timers
		w.clock = to
		for _, timer in table.clone(w.timers) do
			if timer.at <= to and not timer.ran then
				timer.ran = true
				timer.fn()
			end
		end
	end
	return w
end

return function(t)
	t.test("a beat anchors each player, fires once and frees them when it ends", function()
		local w = rig()
		local a, b = "ann", "bo"
		w.roots[a], w.roots[b] = { Anchored = false }, { Anchored = true } -- bo was anchored
		t.expect(w.cinema.play({ a, b }, "keep", { 0, 260, 300 }) == 2)
		t.expect(w.roots[a].Anchored and w.cinema.held(a) and w.cinema.held(b))
		t.expect(#w.fired == 2 and w.fired[1].length == Cutscene.BEATS.keep.length)
		t.expect(w.cinema.play({ a }, "breach", {}) == 0, "never a beat over a beat")
		w.run(5.5)
		t.expect(not w.roots[a].Anchored and not w.cinema.held(a), "freed on time")
		t.expect(w.roots[b].Anchored, "a root anchored before stays anchored")
		t.expect(
			table.find(w.logs, "Cutscene_keep=1") and table.find(w.logs, "CutsceneWatched_keep=5.5")
		)
	end)
	t.test("a skip frees them early, and the old timer never ends a later beat", function()
		local w = rig()
		local a = "ann"
		w.roots[a] = { Anchored = false }
		w.cinema.play({ a }, "rebirth", {})
		w.run(1.25)
		w.cinema.done(a, true)
		t.expect(not w.roots[a].Anchored and table.find(w.logs, "CutsceneSkipped_rebirth=1.2"))
		w.cinema.play({ a }, "keep", {})
		w.run(4.1) -- the rebirth's timer is due, the keep's is not
		t.expect(w.roots[a].Anchored and w.cinema.held(a), "still in the keep")
		w.cinema.left(a)
		t.expect(not w.roots[a].Anchored and not w.cinema.held(a), "freed on leaving")
	end)
	t.test("unknown beats and players without a character", function()
		local w = rig()
		t.expect(w.cinema.play({ "ann" }, "nope", {}) == 0 and #w.fired == 0)
		t.expect(w.cinema.play({ "cy" }, "breach", {}) == 1, "still sent, nothing to anchor")
		w.cinema.done("cy", false)
		w.cinema.done("cy", true) -- twice: no hold left, nothing logged
		t.expect(not w.cinema.held("cy") and #w.logs == 2)
	end)
	t.test("a log that throws never keeps a player held (every rebirth froze, 12-27)", function()
		local w = rig()
		local roots: any = w.roots
		roots.ann = { Anchored = false }
		local strict = Cinema.new({
			beats = Cutscene,
			fire = function() end,
			root = function(player)
				return roots[player]
			end,
			delay = function(seconds, fn)
				table.insert(w.timers, { at = w.clock + seconds, fn = fn })
			end,
			now = function()
				return w.clock
			end,
			log = function(_, name)
				error(`undocumented event {name}`) -- Analytics.custom's assert
			end,
		})
		t.expect(strict.play({ "ann" }, "rebirth", {}) == 1 and roots.ann.Anchored)
		w.run(10)
		t.expect(not roots.ann.Anchored and not strict.held("ann"), "the timer still frees")
		strict.play({ "ann" }, "rebirth", {})
		strict.done("ann", true)
		t.expect(not roots.ann.Anchored and not strict.held("ann"), "and so does a skip")
	end)
	t.test("init.server plays every beat and frees on CutsceneDone and on leaving", function()
		local init = require("@lune/fs").readFile("templates/simulator/src/server/init.server.luau")
		for _, wired in
			{
				'cinema.play(Players:GetPlayers(), "keep"',
				'cinema.play({ player }, "rebirth"',
				"cutscene = cinema.play,", -- the dune place's breach (DunePlace.spec)
				'remote("CutsceneDone", { "boolean" }',
				"Players.PlayerRemoving:Connect(cinema.left)",
			}
		do
			t.expect(string.find(init, wired, 1, true), wired)
		end
		for id in Cutscene.BEATS do
			t.expect(string.find(init, `"{id}"`, 1, true) or id == "breach", id)
		end
	end)
end
