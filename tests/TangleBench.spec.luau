-- Tangle pairing bench (#1756): the 1 Hz pairing tick used to scan every pair of free
-- players — O(#free^2) distance evaluations a second. Tangle.luau now buckets free
-- players on `reach`-sized cells (server/SpatialGrid.luau) and probes the 3x3x3
-- neighbourhood instead: same pairs (test 1), flat evaluation count (test 2).
local Tangle = require("../templates/simulator/src/server/Tangle")
local TangleDuel = require("../templates/simulator/src/shared/TangleDuel")

local SPEC = { reach = 6, period = 1, window = 3, cooldown = 30, bonus = 5 }
local PLAYERS, TICKS, BUDGET_MS = 40, 200, 1

local function makeTangle(players: { any }, where: { any })
	local sent, evals = {}, { n = 0 }
	local rules = setmetatable({
		tangles = function(...) -- count the shipped path's distance evaluations
			evals.n += 1
			return TangleDuel.tangles(...)
		end,
	}, { __index = TangleDuel })
	local function noop() end
	local tangle = Tangle.new(SPEC, rules, {
		players = function()
			return players
		end,
		at = function(p)
			return where[p]
		end,
		gain = function()
			return 1
		end,
		pay = noop,
		publish = function(p, state)
			sent[#sent + 1] = { who = p.UserId, state = state }
		end,
		enter = function()
			return false
		end,
		advance = noop,
		hub = function()
			return nil
		end,
	})
	return tangle, sent, evals
end

local function crowd(count: number, atOf: any)
	local players, where = {}, {}
	for i = 1, count do
		local p = { UserId = i }
		players[i], where[p] = p, atOf(i)
	end
	return players, where
end

return function(t)
	t.test("the grid pairs the same players the all-pairs scan did", function()
		-- Twenty pairs share 15-stud-spaced spots, each within reach only of its mate:
		-- the pairs are (1,2), (3,4), ... A pass after the cooldown re-finds them.
		local players, where = crowd(PLAYERS, function(i)
			local spot = (i + 1) // 2
			return { x = (spot % 10) * 15, y = i % 2, z = (spot // 10) * 15 }
		end)
		local tangle, sent = makeTangle(players, where)
		for _, now in { 0, 40 } do -- tick, cooldown, then tangle again
			table.clear(sent)
			tangle.tick(now)
			local got = {}
			for _, m in sent do
				if m.state.state == "start" then
					local a, b = math.min(m.who, m.state.with), math.max(m.who, m.state.with)
					got[a .. ":" .. b] = true
				end
			end
			for i = 1, PLAYERS, 2 do
				t.expect(got[`{i}:{i + 1}`] == true, `pair {i},{i + 1} at {now}`)
			end
		end
	end)

	t.test("the 1 Hz tick stays flat where the all-pairs scan grew quadratically", function()
		-- A 24-stud-spaced meadow, nobody within reach: the common case the old scan
		-- still spent n*(n-1)/2 distance evaluations a tick on.
		for _, count in { PLAYERS, PLAYERS * 2 } do
			local players, where = crowd(count, function(i)
				return { x = (i % 8) * 24, y = 0, z = (i // 8) * 24 }
			end)
			local tangle, _, evals = makeTangle(players, where)
			local ms = {}
			for i = 1, TICKS + 15 do -- 15 warm-up ticks, then measure
				evals.n = 0
				local started = os.clock()
				tangle.tick(i)
				if i > 15 then
					ms[#ms + 1] = (os.clock() - started) * 1000
				end
			end
			table.sort(ms)
			local p95 = ms[math.ceil(#ms * 0.95)]
			print(
				`tangle bench: {count}p p50 {ms[#ms // 2]} ms p95 {p95} ms;`
					.. ` evals new {evals.n}, all-pairs would be {count * (count - 1) / 2}`
			)
			t.expect(evals.n <= count, `grid evaluated {evals.n} pairs at {count}p`)
			t.expect(p95 <= BUDGET_MS, `{count}p p95 {p95} ms over the {BUDGET_MS} ms budget`)
		end
	end)
end
