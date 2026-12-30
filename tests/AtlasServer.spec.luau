-- AtlasServer (#1756 E2): a level starts only when it is open, hands its knobs to the minigame,
-- and its finish is checked on the server's numbers: best stars kept, first clear in full,
-- replays a share, `at` past every cleared level.
local AtlasEpisodes = require("../templates/simulator/src/shared/AtlasEpisodes")
local AtlasServer = require("../templates/simulator/src/server/AtlasServer")
local Config = require("../games/kite-rush/Config")

local atlas = AtlasEpisodes.new(Config.atlas)

local function rig(save: any)
	local w = { clock = 1000, went = {}, paid = {}, pushed = {}, refuse = false }
	w.server = AtlasServer.new({
		atlas = atlas,
		data = function()
			return save
		end,
		go = function(p, id)
			table.insert(w.went, id)
			w.seen = w.server.params(p, id)
			return not w.refuse, if w.refuse then { ok = false, why = "nopad" } else nil
		end,
		pay = function(_, _, trains)
			table.insert(w.paid, trains)
		end,
		push = function(_, payload)
			table.insert(w.pushed, payload)
		end,
		now = function()
			return w.clock
		end,
	})
	-- Start level n, let `dt` seconds pass, finish its run `r`: the Atlas result.
	function w.play(n: number, dt: number, r: any): any
		w.server.start(w, n)
		w.clock += dt
		return w.server.finished(w, atlas.level(n).type, r)
	end
	return w
end

-- A run that meets level n's goal by `beat` (1 just meets it, 3 earns three stars).
local function run(n: number, beat: number): any
	local g = atlas.level(n).goal
	local high = g.better == "high"
	local v = g.target * (if high then 1 + (beat - 1) / 4 else 1 - (beat - 1) * 0.15)
	return { score = 0, metrics = { [g.metric] = if high then math.ceil(v) else math.floor(v) } }
end

return function(t)
	t.test("only open levels start; the bonus cloud opens once the storm is cleared", function()
		local save = { atlas = { at = 11, stars = {} } }
		local w = rig(save)
		t.expect(not w.server.start({}, 13), "past the next level")
		t.expect(not w.server.start({}, 1.5) and not w.server.start({}, "3"), "junk")
		t.expect(w.server.start({}, 12), "the bonus cloud beside the next level")
		t.expect(w.server.start({}, 11) and w.went[2] == atlas.level(11).type, "routed")
		w.refuse = true
		local ok, reply = w.server.start(w, 3)
		t.expect(not ok and reply.why == "nopad", "the GoReply comes back")
		t.expect(w.server.params(w, atlas.level(3).type) == nil, "and nothing is pending")
	end)

	t.test("params hand the level to its own minigame until the run ends or times out", function()
		local w, p = rig({}), {}
		w.server.start(p, 1)
		local id = atlas.level(1).type
		local k = w.server.params(p, id)
		t.expect(k and k.seed == atlas.level(1).seed and k.goal.metric, "seed and goal")
		t.expect(w.server.params(p, "nope") == nil, "another game plays its normal run")
		w.clock += AtlasServer.TTL + 1
		t.expect(w.server.params(p, id) == nil, "a started level waits only TTL")
		t.expect(w.server.finished(p, id, run(1, 3)) == nil, "so a late run is an ordinary one")
	end)

	t.test("a clear pays in full, keeps the best, and a replay pays the share", function()
		local save = {}
		local w = rig(save)
		local r = w.play(1, 100, run(1, 1))
		t.expect(r.stars == 1 and w.paid[1] == atlas.reward(atlas.level(1), 1, 0), "first clear")
		t.expect(save.atlas.at == 2 and save.atlas.stars["1"] == 1, "saved, string-keyed")
		t.expect(w.play(1, 100, run(1, 3)).stars == 3, "three stars")
		r = w.play(1, 100, run(1, 1))
		t.expect(r.best == 3 and save.atlas.stars["1"] == 3, "the best is kept")
		t.expect(w.paid[3] == math.floor(atlas.base(atlas.level(1)) * atlas.REPLAY), "replay")
		t.expect(w.pushed[3].at == 2 and w.pushed[3].result.n == 1, "AtlasSync")
	end)

	t.test("Go may start the run at once; Starfall's hub id is the gust type", function()
		local n, save = 1, {}
		while atlas.level(n).type ~= "gust" do
			n += 1
		end
		save.atlas = { at = n, stars = {} }
		local w = rig(save)
		w.server.start(w, n)
		t.expect(w.seen and w.seen.n == n, "params are ready inside the Go")
		local r = w.server.finished(w, "catch", { score = 0, metrics = { score = 999 } })
		t.expect(r and r.stars == 3 and save.atlas.stars[tostring(n)] == 3, "catch is gust")
	end)

	t.test("unfair or lost runs earn nothing; at skips a bonus cleared early", function()
		local save = { atlas = { at = 11, stars = { ["12"] = 2 } } }
		local w = rig(save) -- level 11 is an obby: a timed goal
		local lost = { score = 0, outcome = "lose", metrics = run(11, 3).metrics }
		t.expect(w.play(11, 200, lost).stars == 0, "lost")
		t.expect(w.play(11, 200, { score = 0, metrics = {} }).stars == 0, "no metric")
		t.expect(w.play(11, 200, { score = 0, metrics = { time = 0 / 0 } }).stars == 0, "NaN")
		t.expect(w.play(11, 1, run(11, 1)).stars == 0, "longer than the level has run")
		t.expect(#w.paid == 0 and save.atlas.at == 11, "nothing paid, nothing moved")
		t.expect(w.play(11, 200, run(11, 1)).stars == 1 and save.atlas.at == 13, "past 12")
	end)
end
