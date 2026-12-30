-- Bench timing (#1756): a per-tick p95 that one noisy stretch of a shared CI runner can't
-- decide. Lune has no CPU-time clock (os.clock is a monotonic wall clock), so the noise is
-- outvoted instead: every round starts from a collected heap (another spec's garbage isn't
-- this bench's GC work), the first round is a discarded warm-up, and the result is the
-- median of the other rounds' p50 and p95. Budgets stay as they are.
local BenchTiming = {}
BenchTiming.ROUNDS = 5 -- measured rounds, after the warm-up round

local function median(values: { number }): number
	table.sort(values)
	return values[math.ceil(#values / 2)]
end

-- Times `tick(i)` for `ticks` calls a round (i counts on across rounds). Returns the median
-- round's p50 and p95 in ms, and every measured round's p95 for the log line.
function BenchTiming.run(ticks: number, tick: (number) -> ()): (number, number, { number })
	local p50s, p95s, i = {}, {}, 0
	for round = 0, BenchTiming.ROUNDS do
		-- Lune's Luau runs a full collect; Roblox's std allows only "count", and this file never
		-- ships to Roblox.
		-- selene: allow(incorrect_standard_library_use, must_use)
		collectgarbage("collect")
		local ms = table.create(ticks)
		for n = 1, ticks do
			i += 1
			local started = os.clock()
			tick(i)
			ms[n] = (os.clock() - started) * 1000
		end
		if round > 0 then
			table.sort(ms)
			table.insert(p50s, ms[ticks // 2])
			table.insert(p95s, ms[math.ceil(ticks * 0.95)])
		end
	end
	local rounds = table.clone(p95s)
	return median(p50s), median(p95s), rounds
end

return BenchTiming
