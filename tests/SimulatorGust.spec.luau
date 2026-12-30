-- Gust Riding rules (#852 lane A): the gust schedule and how the server judges a pull.
local fs = require("@lune/fs")
local Gust = require("../templates/simulator/src/shared/Gust")
local Spec = require("../tools/factory/spec")

return function(t)
	local seed = 42
	local T = Gust.TUNING

	t.test("every machine computes the same gusts, one per slot, drifting inside it", function()
		local last = -math.huge
		for n = 0, 200 do
			local at = Gust.at(n, seed)
			t.expect(at == Gust.at(n, seed), "deterministic")
			t.expect(at >= n * T.period and at < (n + T.spread) * T.period, "inside its slot")
			t.expect(at > last, "in order")
			last = at
		end
		t.expect(Gust.at(5, seed) ~= Gust.at(5, seed + 1), "another server, another rhythm")
		local drifts, distinct = {}, 0
		for n = 0, 20 do
			local drift = Gust.at(n, seed) - n * T.period
			if not drifts[drift] then
				drifts[drift], distinct = true, distinct + 1
			end
		end
		t.expect(distinct > 5, "not a metronome")
	end)

	t.test("nearest finds the closest gust either side of a slot boundary", function()
		local g = Gust.at(10, seed)
		t.expect(Gust.nearest(g, seed) == g, "on the gust")
		t.expect(Gust.nearest(g + 0.1, seed) == g and Gust.nearest(g - 0.1, seed) == g, "near it")
		local nextG = Gust.at(11, seed)
		t.expect(Gust.nearest(nextG - 0.05, seed) == nextG, "the next slot's gust when closer")
	end)

	local function pull(state: any, holdAt: number, releaseAt: number): any
		Gust.hold(state, holdAt)
		return Gust.release(state, releaseAt, seed)
	end

	t.test("releasing on a gust is a Perfect Pull: x3, building by one to x10", function()
		local state = Gust.new()
		local mults = {}
		for n = 1, 10 do
			local g = Gust.at(n * 3, seed)
			local p = pull(state, g - 1, g + 0.1)
			t.expect(p.pays and p.perfect, `perfect {n}`)
			table.insert(mults, p.mult)
		end
		t.expect(table.concat(mults, ",") == "3,4,5,6,7,8,9,10,10,10", table.concat(mults, ","))
	end)

	t.test("the window is the tuning's, later than it is early", function()
		local g = Gust.at(50, seed)
		t.expect(pull(Gust.new(), g - 1, g - T.early).perfect, "early edge")
		t.expect(pull(Gust.new(), g - 1, g + T.late).perfect, "late edge")
		t.expect(not pull(Gust.new(), g - 1, g - T.early - 0.05).perfect, "too early")
		t.expect(not pull(Gust.new(), g - 1, g + T.late + 0.05).perfect, "too late")
	end)

	t.test("a missed timing still pays x1 and drops the combo", function()
		local state = Gust.new()
		local g = Gust.at(20, seed)
		pull(state, g - 1, g)
		pull(state, g + 2, Gust.at(21, seed))
		t.expect(state.combo == 2, "two Perfects")
		local miss = pull(state, g + 4, Gust.at(22, seed) + 1)
		t.expect(miss.pays and not miss.perfect and miss.mult == 1, "x1, never a fail")
		t.expect(miss.combo == 0 and state.combo == 0, "combo dropped")
	end)

	t.test(
		"a release without a hold, or after a twitch, pays nothing and keeps the combo",
		function()
			local state = Gust.new()
			local g = Gust.at(30, seed)
			pull(state, g - 1, g)
			local bare = Gust.release(state, Gust.at(31, seed), seed)
			t.expect(not bare.pays and bare.mult == 0, "no hold, no pay")
			local again = Gust.release(state, Gust.at(31, seed), seed)
			t.expect(not again.pays, "one release per hold")
			local twitch = pull(state, Gust.at(32, seed) - T.minHold / 2, Gust.at(32, seed))
			t.expect(not twitch.pays and state.combo == 1, "too short; the combo stands")
		end
	)

	t.test("each gust pays one pull, so mashing can't beat timing", function()
		local state, g = Gust.new(), Gust.at(40, seed)
		local paid = 0
		for i = 0, 7 do -- eight quick pulls released just before the gust's Perfect window
			local at = g - 0.9 + i * 0.08
			t.expect(Gust.nearest(at, seed) == g and at < g - T.early, "judged against g, a miss")
			paid += pull(state, at - T.minHold, at).mult
		end
		t.expect(paid == 1, `mashing one gust pays x1 once, got {paid}`)
		t.expect(
			not pull(state, g - 0.5, g).pays,
			"a Perfect after a miss on the same gust: nothing"
		)
		local nextG = Gust.at(41, seed)
		t.expect(pull(state, nextG - 1, nextG).mult == 3, "the next gust pays a Perfect")
	end)

	t.test("cue counts down to the next gust and lights the Perfect window (#852 B)", function()
		local tune = Gust.TUNING
		for n = 3, 40 do
			local at = Gust.at(n, seed)
			local before = Gust.cue(at - 0.6, seed)
			t.expect(before.next == at and not before.perfect, `gust {n}: not yet`)
			t.expect(before.progress > 0 and before.progress < 1, `gust {n}: on the way`)
			t.expect(Gust.cue(at - tune.early + 1e-9, seed).perfect, `gust {n}: early edge`)
			t.expect(Gust.cue(at + tune.late - 1e-9, seed).perfect, `gust {n}: late edge`)
			local after = Gust.cue(at + 0.01, seed)
			t.expect(after.next == Gust.at(n + 1, seed), `gust {n}: then the next one`)
			-- The cue and the server's judge agree on every release time.
			for _, dt in { -0.3, -0.2, 0, 0.3, 0.5 } do
				local state = Gust.new()
				Gust.hold(state, at + dt - 1)
				local judged = Gust.release(state, at + dt, seed)
				t.expect(judged.perfect == Gust.cue(at + dt, seed).perfect, `gust {n} at {dt}`)
			end
		end
	end)

	t.test(
		"a gust's ribbon sweeps in, is overhead as it passes, and never overlaps (#852 B)",
		function()
			local half = T.period * (1 - T.spread) / 2
			for n = 3, 60 do
				local at = Gust.at(n, seed)
				t.expect(Gust.ribbon(at, seed) == 0, `gust {n}: overhead on the gust`)
				t.expect(Gust.ribbon(at - half / 2, seed) == -0.5, `gust {n}: coming in`)
				t.expect(Gust.ribbon(at + half / 2, seed) == 0.5, `gust {n}: leaving`)
				t.expect(Gust.ribbon(at + half, seed) == 1, `gust {n}: the late edge`)
				-- Between two gusts the sky is clear, or shows one ribbon on its way: never both.
				local gap, nextAt = Gust.at(n + 1, seed) - at, Gust.at(n + 1, seed)
				t.expect(gap >= 2 * half, `gust {n}: the next one is at least two half-sweeps away`)
				for step = 0, 20 do
					local now = at + gap * step / 20
					local phase = Gust.ribbon(now, seed)
					local near = if now - at <= nextAt - now then at else nextAt
					t.expect(
						phase == nil or math.abs(phase * half - (now - near)) < 1e-9,
						`{n}.{step}`
					)
				end
			end
		end
	)

	t.test("the client draws the ribbon locally and drops it on a low-end frame rate", function()
		-- The ribbon moved to client/GustView with the pull (#1756 split).
		local client = fs.readFile("templates/simulator/src/client/GustView.luau")
		local function has(text: string)
			t.expect(client:find(text, 1, true) ~= nil, text)
		end
		has('local ribbon = Instance.new("Part")')
		has("Gust.ribbon(workspace:GetServerTimeNow(), seed)") -- the server clock, like the judge
		has("not Device.read(fps).lowEnd")
		has("ribbon.Parent = nil")
	end)

	t.test(
		"the wind burst's rim widens with the streak to the cap, off with reduced motion",
		function()
			local last = Gust.edge(1, false)
			t.expect(
				last ~= nil and math.abs(last.width - 0.02) < 1e-9,
				"a thin rim at the first Perfect"
			)
			for combo = 2, 12 do
				local edge = Gust.edge(combo, false)
				t.expect(
					edge and edge.width >= last.width and edge.seconds >= last.seconds,
					`{combo}`
				)
				last = edge
			end
			t.expect(math.abs(last.width - 0.06) < 1e-9, "widest at the cap, and no wider")
			t.expect(Gust.edge(5, true) == nil, "reduced motion: no rim")
			-- The Perfect burst moved to client/GustView (#1756 split).
			local client = fs.readFile("templates/simulator/src/client/GustView.luau")
			t.expect(
				client:find("Gust.edge(combo, not motion.enabled())", 1, true) ~= nil,
				"wired to the Motion gate: reduced motion or Effects: Lite (#1146)"
			)
		end
	)

	-- Kite Rush turned Gust Riding off on 2026-12-26 (Persia: hold-to-pull read as a chore),
	-- so the spec check turns it on in a copy of Kite Rush's spec instead.
	t.test("spec train.gust is a boolean switch; the sample has it off", function()
		local text = string.gsub(
			fs.readFile("games/kite-rush/spec.yaml"),
			"train: { currency: Breeze, base: 1, cooldown: 0.2 }",
			"train: { currency: Breeze, base: 1, cooldown: 0.2, gust: true }"
		)
		local spec, errors = Spec.parse(text, "simulator")
		t.expect(spec and spec.train.gust == true, table.concat(errors or {}, "\n"))
		local bad = string.gsub(text, "gust: true", "gust: often")
		local _, badErrors = Spec.parse(bad, "simulator")
		t.expect(badErrors and #badErrors > 0, "train.gust must be a boolean")
		t.expect(
			require("../templates/simulator/src/shared/Config").train.gust == false,
			"sample off"
		)
	end)

	t.test("the server judges pulls on its own clock and pays mult Train taps", function()
		-- GustServer (#1756): the seed and the pull remotes moved with the block.
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
			.. fs.readFile("templates/simulator/src/server/GustServer.luau")
		local function has(text: string)
			t.expect(server:find(text, 1, true) ~= nil, text)
		end
		has("if Config.train.gust then")
		has('workspace:SetAttribute("GustSeed", seed)')
		-- No arguments in either schema: the client sends intents, never a time or a result.
		has('remote("PullStart", {}, function(player)')
		has('remote("PullRelease", {}, function(player, data)')
		has("Gust.hold(pulls[player], workspace:GetServerTimeNow())")
		has("Gust.release(pulls[player] or Gust.new(), workspace:GetServerTimeNow(), seed)")
		has("tapTrain(player, data, pull.mult)")
		-- EconomyServer (#1756): the tap's gain moved with the economy plumbing.
		has("local gain = eco.gainOf(player, data, combo) * (taps or 1)")
		has("pulls[player] = nil")
	end)

	t.test(
		"the client holds to pull: PullStart on press, PullRelease on let-go (#852 B)",
		function()
			-- Train's tap stays in init; the pull moved to client/GustView (#1756 split).
			local init = fs.readFile("templates/simulator/src/client/init.client.luau")
			local client = fs.readFile("templates/simulator/src/client/GustView.luau")
			local function has(text: string)
				t.expect(client:find(text, 1, true) ~= nil, text)
			end
			t.expect(
				init:find(
					"if not Config.train.gust then -- Gust Riding pulls instead (below)",
					1,
					true
				),
				"tap"
			)
			t.expect(init:find("require(script.GustView).mount(env)", 1, true) ~= nil, "mounted")
			has("trainButton.MouseButton1Down:Connect(function()\n\t\tpull(true)")
			has("trainButton.MouseButton1Up:Connect(function()\n\t\tpull(false)")
			has("trainButton.MouseLeave:Connect(") -- a thumb sliding off still lets go
			has("pull(state == Enum.UserInputState.Begin)") -- E and ButtonL2 hold on desktop and pad
			has("Gust.cue(workspace:GetServerTimeNow(), seed)") -- the server's clock, as it judges
			has("(start :: RemoteEvent):FireServer()") -- intents only: no time, no result
			has("(release :: RemoteEvent):FireServer()")
		end
	)

	t.test(
		"a Perfect burst names the mult the server pays and climbs in pitch to the cap",
		function()
			local state, pitch = Gust.new(), 0
			for n = 1, 12 do
				local at = Gust.at(n, seed)
				Gust.hold(state, at - 1)
				local paid = Gust.release(state, at, seed)
				local burst = Gust.burst(paid.combo)
				t.expect(
					burst.mult == paid.mult,
					`combo {paid.combo}: x{burst.mult} vs x{paid.mult}`
				)
				t.expect((burst.kind == "wow") == (paid.mult == Gust.TUNING.maxMult), `kind at {n}`)
				local capped = paid.mult == Gust.TUNING.maxMult and burst.pitch == pitch
				t.expect(burst.pitch > pitch or capped, `pitch rises until the cap ({n})`)
				pitch = burst.pitch
			end
			t.expect(Gust.burst(1).pitch == 1, "the first Perfect plays the preset's pitch")
			t.expect(math.abs(pitch - 2 ^ 0.5) < 1e-9, "half an octave up at the cap")
			local feedback = fs.readFile("packages/framework/src/Feedback.luau")
			t.expect(feedback:find("plan.speed * (o.pitch or 1)", 1, true) ~= nil, "Feedback pitch")
			local init = fs.readFile("templates/simulator/src/client/init.client.luau")
			t.expect(init:find("require(script.GustView).burst(env)", 1, true) ~= nil, "mounted")
			local client = fs.readFile("templates/simulator/src/client/GustView.luau")
			for _, text in
				{
					'player:GetAttributeChangedSignal("GustCombo"):Connect(function()',
					"if combo > perfects then",
					"pitch = burst.pitch",
					'Feedback.play(gui, "Perfect", burst.kind, opts)',
				}
			do
				t.expect(client:find(text, 1, true) ~= nil, text)
			end
		end
	)
end
