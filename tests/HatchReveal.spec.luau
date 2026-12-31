-- HatchReveal (#1140): the hatch reveal's pure beats (rarer eggs wobble longer and faster,
-- Fast Hatch halves it, reduced motion shows the critter at once), skip and the multi-hatch
-- grid on phones.
local HatchReveal = require("../templates/simulator/src/shared/HatchReveal")
local Motion = require("../templates/simulator/src/client/ui/Motion")

local function phases(beats): string
	local names = {}
	for _, b in beats do
		table.insert(names, b.phase)
	end
	return table.concat(names, ",")
end

local function last(beats): number
	return beats[#beats].at
end

return function(t)
	t.test("hatch presets are Motion presets with their own names", function()
		for name, p in Motion.HATCH do
			t.expect(p.time > 0 and p.time <= 2, `{name} runs {p.time} s`)
			t.expect(Motion.PRESET[name] == nil and Motion.WORLD[name] == nil, `{name} is unique`)
		end
		t.expect(Motion.HATCH.burst.from == 0.4 and Motion.HATCH.burst.scale == 1, "burst pops")
	end)

	t.test("the full reveal runs every beat in order", function()
		local beats = HatchReveal.timeline(Motion.HATCH, 1, 5, {})
		t.expect(phases(beats) == "enter,anticipate,wobble,tear,reveal,hold,dismiss", phases(beats))
		for i = 2, #beats do
			t.expect(beats[i].at == beats[i - 1].at + beats[i - 1].seconds, `beat {i} follows`)
		end
	end)

	t.test(
		"the rarest possible hatch starts with a 3-2-1 countdown; gated motion skips it",
		function()
			local epic = HatchReveal.timeline(Motion.HATCH, 5, 5, { epic = true })
			t.expect(phases(epic) == "countdown,enter,anticipate,wobble,tear,reveal,hold,dismiss")
			t.expect(epic[1].seconds == HatchReveal.COUNTDOWN, "the countdown's length")
			local common = HatchReveal.timeline(Motion.HATCH, 1, 5, {})
			t.expect(not common[1].phase:find("countdown", 1, true), "common: no countdown")
			local gated = HatchReveal.timeline(Motion.HATCH, 5, 5, { epic = true, gated = true })
			t.expect(phases(gated) == "reveal,hold,dismiss", "reduced motion stays immediate")
		end
	)

	t.test("wobbles shorten each swing, and rarer eggs rock more", function()
		local common = HatchReveal.wobbles(0.16, 1, 5)
		local rarest = HatchReveal.wobbles(0.16, 5, 5)
		t.expect(#common == HatchReveal.WOBBLE.min and #rarest == HatchReveal.WOBBLE.max, "count")
		for i = 2, #rarest do
			t.expect(rarest[i] < rarest[i - 1], `swing {i} is quicker`)
		end
		t.expect(#HatchReveal.wobbles(0.16, 1, 1) == HatchReveal.WOBBLE.min, "one tier: no nan")
		local slow = last(HatchReveal.timeline(Motion.HATCH, 5, 5, {}))
		t.expect(slow > last(HatchReveal.timeline(Motion.HATCH, 1, 5, {})), "rarer lasts longer")
	end)

	t.test(
		"Fast Hatch halves it; reduced motion shows the critter at once, still readable",
		function()
			local full = HatchReveal.timeline(Motion.HATCH, 3, 5, {})
			local fast = HatchReveal.timeline(Motion.HATCH, 3, 5, { fast = true })
			t.expect(math.abs(last(fast) - last(full) / 2) < 1e-9, "half as long")
			local gated = HatchReveal.timeline(Motion.HATCH, 3, 5, { gated = true })
			t.expect(phases(gated) == "reveal,hold,dismiss", phases(gated))
			t.expect(gated[1].at == 0 and gated[2].seconds >= Motion.HATCH.linger.time, "held")
		end
	)

	t.test("a tap skips to the reveal, a second tap dismisses", function()
		local beats = HatchReveal.timeline(Motion.HATCH, 2, 5, {})
		local reveal = HatchReveal.skip(beats, 0.1)
		t.expect(HatchReveal.phaseAt(beats, reveal).phase == "reveal", "jumps to the critter")
		local gone = HatchReveal.skip(beats, reveal + 0.05)
		t.expect(HatchReveal.phaseAt(beats, gone).phase == "dismiss", "then away")
		t.expect(HatchReveal.phaseAt(beats, -1).phase == "enter", "before the start")
	end)

	t.test("grids fit a 390px phone: 3 wide portrait, 5 wide landscape, 9 at most", function()
		t.expect(select(1, HatchReveal.grid(1, true)) == 1, "one alone")
		local c, r = HatchReveal.grid(3, true)
		t.expect(c == 3 and r == 1, `portrait trio {c}x{r}`)
		c, r = HatchReveal.grid(8, false)
		t.expect(c == 5 and r == 2, `landscape eight {c}x{r}`)
		c, r = HatchReveal.grid(40, true)
		t.expect(c * r == HatchReveal.GRID.max, `capped {c}x{r}`)
	end)

	t.test("the rarest is featured; Auto Hatch stays a toast", function()
		t.expect(HatchReveal.feature({ 1, 3, 2, 3 }) == 2, "rarest, first among equals")
		t.expect(HatchReveal.mode(1, true) == "toast" and HatchReveal.mode(1, false) == "single")
		t.expect(HatchReveal.mode(3, false) == "grid", "a trio shares one card")
	end)

	t.test("the backlog is bounded and hands out a card at a time", function()
		local q, batch = HatchReveal.queue(), {}
		for i = 1, HatchReveal.BACKLOG + 2 do
			batch[i] = i
		end
		local spill = q.push(batch)
		t.expect(#spill == 2 and q.size() == HatchReveal.BACKLOG, "overflow spills to toasts")
		local card = q.take()
		t.expect(#card == HatchReveal.GRID.max and card[1] == 1, "oldest first, one card")
		t.expect(q.size() == HatchReveal.BACKLOG - HatchReveal.GRID.max, "the rest wait")
	end)
end
