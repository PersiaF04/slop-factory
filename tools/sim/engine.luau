-- Economy simulator (#295): a greedy player buys the cheapest useful goal (zone, egg, rebirth...)
-- as soon as it can, for `days` of play sessions. A template model (models/<template>.luau) owns the
-- genre's rules: `start(config)`, `income(state)` per second, `goals(state)` -> { name, cost, buy }.
-- Reports dead zones (a wait over the rule's limit for the next goal), daily income growth and how
-- long each rebirth takes to pay back the income it reset.
local Engine = {}

function Engine.run(model: any, config: any, rules: any, days: number): any
	local daySeconds = rules.player.sessionsPerDay * rules.player.sessionMinutes * 60
	local state = model.start(config, rules.player)
	local total = days * daySeconds
	local t, report = 0, { deadZones = {}, unlocks = {}, dailyIncome = {}, paybacks = {} }
	local pending: { at: number, income: number }? = nil
	while t < total do
		local rate = model.income(state)
		if pending and rate >= pending.income then
			table.insert(report.paybacks, t - pending.at)
			pending = nil
		end
		local best = nil
		for _, goal in model.goals(state) do
			if not best or goal.cost < best.cost then
				best = goal
			end
		end
		if not best or rate <= 0 then
			table.insert(report.deadZones, { at = t, wait = math.huge, goal = "nothing left" })
			break
		end
		local wait = math.max(0, (best.cost - state.balance) / rate)
		if wait > rules.deadZoneSeconds then
			table.insert(report.deadZones, { at = t, wait = wait, goal = best.name })
		end
		local day = math.floor(t / daySeconds) + 1
		report.dailyIncome[day] = math.max(report.dailyIncome[day] or 0, rate)
		t += wait
		state.balance += wait * rate - best.cost
		if best.rebirth then
			pending = { at = t, income = rate }
		end
		best.buy(state, t)
		table.insert(report.unlocks, { at = t, goal = best.name, cost = best.cost })
	end
	if pending and total - pending.at > rules.rebirthPaybackSeconds then
		table.insert(report.paybacks, math.huge)
	end
	return report
end

-- Rule breaks in a report, as readable strings (empty when the curve is healthy).
function Engine.breaks(report: any, rules: any): { string }
	local out = {}
	for _, zone in report.deadZones do
		local wait = if zone.wait == math.huge then "forever" else `{math.floor(zone.wait)} s`
		table.insert(out, `dead zone at {math.floor(zone.at)} s: {wait} for {zone.goal}`)
	end
	for day = 2, #report.dailyIncome do
		local growth = report.dailyIncome[day] / math.max(report.dailyIncome[day - 1], 1e-9)
		if growth > rules.maxDailyIncomeGrowth then
			table.insert(out, `inflation on day {day}: income x{math.floor(growth)} in a day`)
		end
	end
	for i, seconds in report.paybacks do
		if seconds > rules.rebirthPaybackSeconds then
			table.insert(out, `rebirth {i} does not pay back within one session`)
		end
	end
	return out
end

return Engine
