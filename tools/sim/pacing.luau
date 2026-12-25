-- The engagement report's sim-checked pacing rules (tools/sim/engagement.luau) applied to an
-- economy report: R03/R03b, the longest wait between unlocks in minutes 0-10 and 10-30 (a gap
-- counts in the window it starts in, the first one from spawn), and R08, the first rebirth
-- between 20 and 40 active minutes. Returns "<rule id>: <what broke>" lines.
local Engagement = require("./engagement")

local Pacing = {}

Pacing.RULES = Engagement.load()

local function gapRule(out: { string }, rule: any, unlocks: { any }, from: number, to: number)
	local prev, worst, at = 0, 0, 0
	for _, unlock in unlocks do
		if prev >= from and prev < to and unlock.at - prev > worst then
			worst, at = unlock.at - prev, prev
		end
		prev = unlock.at
		if prev >= to then
			break
		end
	end
	if worst > rule.threshold then
		local text = `{math.floor(worst)} s gap from {math.floor(at)} s (limit {rule.threshold} s)`
		table.insert(out, `{rule.id}: {text}`)
	end
end

function Pacing.check(report: any, template: string): { string }
	local out = {}
	for _, rule in Engagement.forGenre(Pacing.RULES, template, "sim") do
		if rule.id == "R03_unlock_gap_first10" then
			gapRule(out, rule, report.unlocks, 0, 600)
		elseif rule.id == "R03b_unlock_gap_first30" then
			gapRule(out, rule, report.unlocks, 600, 1800)
		elseif rule.id == "R08_first_rebirth_time" then
			local at = report.firstRebirth and tonumber(string.match(report.firstRebirth, "^%d+"))
			local low, high = rule.threshold[1], rule.threshold[2]
			if not at then
				table.insert(out, `{rule.id}: no rebirth in the run (window {low}-{high} min)`)
			elseif at < low * 60 or at > high * 60 then
				local text = `first rebirth at {at // 60} min (window {low}-{high} min)`
				table.insert(out, `{rule.id}: {text}`)
			end
		end
	end
	return out
end

return Pacing
